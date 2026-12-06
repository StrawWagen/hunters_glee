terminator_Extras = terminator_Extras or {}

-- how well three legs could hold the body at a spot, the one question the strider's brain asks of the world
-- floors, walls and overhangs go through the same test, there's no climbing mode
--
-- local node = support.GetNode( pos ) -- nil while the footholds around it are still building
-- if node then
--     node = support.Assess( node, legs.Holds( ent, CurTime() ) ) -- with its own feet holding it too
--     if support.IsStandable( node ) then ... end
-- end
--
-- the test, at a spot:
--   up is the way the reachable footholds push, on a floor it's world up, on a wall it's the wall's normal
--   footholds are flattened onto the plane across up, and binned by angle around the body, each bin keeps the one nearest where a foot would rest
--   some turn of the body puts a foothold under each leg, legs are 120 degrees apart, a pole fills one bin, so it never holds
--   then statics, see the Statics block, can those three legs hold it up against gravity, and how surely
--   a floor holds it while it's over its feet, a bare wall or a ceiling only with impaled feet pulling, a ledge or a chimney without
local support = terminator_Extras.glee_StriderSupport or {}
terminator_Extras.glee_StriderSupport = support

local footholds = terminator_Extras.glee_StriderFootholds
local legs = terminator_Extras.glee_StriderLegs

support.Debugging = CreateConVar( "huntersglee_debug_stridersupport", "0", { FCVAR_NONE }, "Draw the strider's support scores, on the spots it considers?" )

-- footholds this far from the body count, closer and the legs are folded up, further and the shortest can't reach
-- measured from the body, not each hip, the hips are ~50 off it
support.MinReach = legs.Folded
support.MaxReach = math.huge
for _, def in ipairs( legs.Defs ) do
    support.MaxReach = math.min( support.MaxReach, def.reach * legs.Overstretched )

end

-- under this score it doesn't hold, it's about to tip, slip, or its legs give
support.MinScore = 0.2

-- how strongly a foothold votes for up, and what it costs a foot, by how its surface faces
-- not how well it holds, statics decides that, see the Statics block
local floorWeight = 1
local wallWeight = 0.75
local ceilingWeight = 0.25

-- clearance for the body itself, at the node
local bodyHull = Vector( 60, 60, 45 )
-- footholds closer than this to the up axis, when flattened, have no angle worth trusting
local minFlatDist = 40

local binCount = 12
-- legs are 4 bins apart, each leg's sector is 2 bins wide, so feet are at least 60 degrees apart
local legSpacing = binCount / 3

local math_floor = math.floor
local math_atan2 = math.atan2
local math_max = math.max
local math_min = math.min
local math_sqrt = math.sqrt
local twoPi = math.pi * 2

-- starts over on autorefresh, so changes to the test show up right away
support.nodeCache = {}

local cell = footholds.Cell

--[[---
    support.NodeKey
    @desc A number naming the lattice point nearest pos, for keying tables by node.
    @param pos Vector
    @return number
---]]
function support.NodeKey( pos )
    local ix = math_floor( pos.x / cell + 0.5 ) + 512
    local iy = math_floor( pos.y / cell + 0.5 ) + 512
    local iz = math_floor( pos.z / cell + 0.5 ) + 512
    return ix + iy * 1024 + iz * 1048576

end

local nodeKey = support.NodeKey

--[[---
    support.SnapToLattice
    @desc The lattice point nearest pos, nodes only exist on it.
    @param pos Vector
    @return Vector, a new one
---]]
function support.SnapToLattice( pos )
    return Vector( math_floor( pos.x / cell + 0.5 ) * cell, math_floor( pos.y / cell + 0.5 ) * cell, math_floor( pos.z / cell + 0.5 ) * cell )

end

--[[---
    support.FootholdWeight
    @desc How much a foothold facing this way is worth, 1 for a floor, down to ceilingWeight for a ceiling.
        It's how hard it votes for up, and what it costs a foot, not whether it holds, statics decides that.
    @param normalZ number, the surface normal's z
    @return number
---]]
function support.FootholdWeight( normalZ )
    if normalZ >= 0 then
        return wallWeight + ( floorWeight - wallWeight ) * normalZ

    end
    return wallWeight + ( wallWeight - ceilingWeight ) * normalZ

end

local footholdWeight = support.FootholdWeight

-- distance a foothold that holds nothing would cost, a ceiling has to be 150 closer than a floor to win, a wall 50
local weakerCost = 200

--[[---
    support.FootholdPrice
    @desc What a foothold costs a foot, so the cheapest is where it goes. Its distance, with weaker surfaces costing more.
        The support's bins and the feet both rank with this, so the support scores where the feet would really land.
    @param dist number, from wherever the foot's measured from
    @param normalZ number, the surface normal's z
    @return number
---]]
function support.FootholdPrice( dist, normalZ )
    return dist + ( 1 - footholdWeight( normalZ ) ) * weakerCost

end

local footholdPrice = support.FootholdPrice

--[[------------------------------------
    Statics
    each leg is a strut, it pushes the body along the line from its foot to the body
    a foot only pushes, and only while that line is within gripAngle of its surface's normal, past that it slips
    an impaled foot pushes or pulls, any way
    it's held where the three can push straight against gravity, the score is how surely
      how far straight against gravity sits inside what they can push, before it tips, or a foot slips
      and how hard the hardest working leg pushes, the further out from a wall, the harder its feet work
    a stance is three slots, a foothold or a foot each, 7 numbers a slot, see slotSize
--------------------------------------]]

-- a foot pushing further off its surface's normal than this slips
local gripAngle = math.rad( 60 )
-- this far inside tipping or slipping holds fully, a natural stance on a floor is about this
local tipComfort = math.rad( 10 )
-- of its weight, the most a leg takes before the stance weakens, a tripod on a floor puts about a third on each
-- a wall, anchored, ~270 off, puts ~1.1 on its pushing foot, at 0.6 every wall spot read weak, and it never left the floor for one
local legStrength = 1

-- x, y, z, its surface's normal, 1 when it's impaled, 0 when it isn't, x is false in an empty slot
local slotSize = 7

local math_abs = math.abs
local math_acos = math.acos
local math_asin = math.asin
local halfPi = math.pi * 0.5

-- straight against gravity, set before each scoring
local againstX, againstY, againstZ = 0, 0, 1

-- the last stance scored, how far it is from tipping or slipping, and its hardest working leg, for DrawHold
local lastMargin, lastStrain = 0, 0

local function aimAgainstGravity()
    local gravity = physenv.GetGravity()
    local length = gravity:Length()
    if length < 0.001 then
        againstX, againstY, againstZ = 0, 0, 1
        return

    end
    againstX, againstY, againstZ = -gravity.x / length, -gravity.y / length, -gravity.z / length

end

local function clampUnit( x )
    return x > 1 and 1 or x < -1 and -1 or x

end

-- how surely the feet in slots s1, s2 and s3 hold a body at px, py, pz, 0 when they don't, can pass 1
-- every number, it's scored dozens of times a spot, and a pick asks about a hundred spots
local function stanceScore( px, py, pz, slots, s1, s2, s3 )
    local o1, o2, o3 = ( s1 - 1 ) * slotSize, ( s2 - 1 ) * slotSize, ( s3 - 1 ) * slotSize

    -- each leg's line, foot to body
    local d1x, d1y, d1z = px - slots[o1 + 1], py - slots[o1 + 2], pz - slots[o1 + 3]
    local d2x, d2y, d2z = px - slots[o2 + 1], py - slots[o2 + 2], pz - slots[o2 + 3]
    local d3x, d3y, d3z = px - slots[o3 + 1], py - slots[o3 + 2], pz - slots[o3 + 3]
    local l1 = math_sqrt( d1x * d1x + d1y * d1y + d1z * d1z )
    local l2 = math_sqrt( d2x * d2x + d2y * d2y + d2z * d2z )
    local l3 = math_sqrt( d3x * d3x + d3y * d3y + d3z * d3z )
    if l1 < 1 or l2 < 1 or l3 < 1 then return 0 end
    d1x, d1y, d1z = d1x / l1, d1y / l1, d1z / l1
    d2x, d2y, d2z = d2x / l2, d2y / l2, d2z / l2
    d3x, d3y, d3z = d3x / l3, d3y / l3, d3z / l3

    -- the face opposite each leg, the plane the other two push in
    local c1x, c1y, c1z = d2y * d3z - d2z * d3y, d2z * d3x - d2x * d3z, d2x * d3y - d2y * d3x
    local c2x, c2y, c2z = d3y * d1z - d3z * d1y, d3z * d1x - d3x * d1z, d3x * d1y - d3y * d1x
    local c3x, c3y, c3z = d1y * d2z - d1z * d2y, d1z * d2x - d1x * d2z, d1x * d2y - d1y * d2x
    local det = d1x * c1x + d1y * c1y + d1z * c1z
    -- all three in one plane, they can't push out of it
    if math_abs( det ) < 0.0001 then return 0 end

    -- how much of its weight each leg takes, negative is pulling
    local a1 = ( againstX * c1x + againstY * c1y + againstZ * c1z ) / det
    local a2 = ( againstX * c2x + againstY * c2y + againstZ * c2z ) / det
    local a3 = ( againstX * c3x + againstY * c3y + againstZ * c3z ) / det
    local strain = math_max( math_abs( a1 ), math_abs( a2 ), math_abs( a3 ) )

    -- a pushing foot tips when against gravity leaves its side of the opposite face, and slips past gripAngle
    -- an impaled one can pull, it never tips or slips
    local margin = halfPi
    local absDet = math_abs( det )
    if slots[o1 + 7] == 0 then
        local tip = math_asin( clampUnit( a1 * absDet / math_sqrt( c1x * c1x + c1y * c1y + c1z * c1z ) ) )
        local slip = gripAngle - math_acos( clampUnit( d1x * slots[o1 + 4] + d1y * slots[o1 + 5] + d1z * slots[o1 + 6] ) )
        margin = math_min( margin, tip, slip )

    end
    if slots[o2 + 7] == 0 then
        local tip = math_asin( clampUnit( a2 * absDet / math_sqrt( c2x * c2x + c2y * c2y + c2z * c2z ) ) )
        local slip = gripAngle - math_acos( clampUnit( d2x * slots[o2 + 4] + d2y * slots[o2 + 5] + d2z * slots[o2 + 6] ) )
        margin = math_min( margin, tip, slip )

    end
    if slots[o3 + 7] == 0 then
        local tip = math_asin( clampUnit( a3 * absDet / math_sqrt( c3x * c3x + c3y * c3y + c3z * c3z ) ) )
        local slip = gripAngle - math_acos( clampUnit( d3x * slots[o3 + 4] + d3y * slots[o3 + 5] + d3z * slots[o3 + 6] ) )
        margin = math_min( margin, tip, slip )

    end

    lastMargin, lastStrain = margin, strain
    return math_max( math_min( margin / tipComfort, legStrength / strain ), 0 )

end

-- the best turn of the body, and the best of each leg's two slots in it
-- returns the score, and its three slots, nil when no turn has a foot for every leg
local function scoreSlots( pos, slots )
    aimAgainstGravity()
    local px, py, pz = pos.x, pos.y, pos.z
    local best, b1, b2, b3 = 0, nil, nil, nil
    for turn = 0, legSpacing - 1 do
        for i = 0, 1 do
            local s1 = ( turn + i ) % binCount + 1
            if not slots[( s1 - 1 ) * slotSize + 1] then continue end

            for j = 0, 1 do
                local s2 = ( turn + legSpacing + j ) % binCount + 1
                if not slots[( s2 - 1 ) * slotSize + 1] then continue end

                for k = 0, 1 do
                    local s3 = ( turn + legSpacing * 2 + k ) % binCount + 1
                    if not slots[( s3 - 1 ) * slotSize + 1] then continue end

                    local score = stanceScore( px, py, pz, slots, s1, s2, s3 )
                    if not b1 or score > best then best, b1, b2, b3 = score, s1, s2, s3 end

                end
            end
        end
    end
    return best, b1, b2, b3

end

local anchoredSlots = {}

-- how surely it'd hold with a foot driven into every slot, any brush takes one
-- a bare wall only holds anchored, and no foot gets up one to anchor unless a spot there is worth heading for
local function scoreAnchored( pos, slots )
    for n = 1, binCount * slotSize do anchoredSlots[n] = slots[n] end
    for b = 1, binCount do
        local o = ( b - 1 ) * slotSize
        if anchoredSlots[o + 1] then anchoredSlots[o + 7] = 1 end

    end
    return ( scoreSlots( pos, anchoredSlots ) )

end

--[[------------------------------------
    Scoring a spot
--------------------------------------]]

local gathered = {}
local binBest = {} -- foothold index of each bin's cheapest, and its runner up
local binSecond = {}
local binBestPrice = {}
local binSecondPrice = {}

local trResult = {}
local trData = {
    start = Vector( 0, 0, 0 ),
    endpos = Vector( 0, 0, 0 ),
    mask = MASK_SOLID_BRUSHONLY,
    output = trResult,
}

local hullData = {
    start = Vector( 0, 0, 0 ),
    endpos = Vector( 0, 0, 0 ),
    mins = -bodyHull,
    maxs = bodyHull,
    mask = MASK_SOLID_BRUSHONLY,
    output = trResult,
}

local reachEnd = Vector( 0, 0, 0 )

-- can a leg get from the body to foothold i, or is a wall in the way
local function legCanReach( pos, i )
    local k = ( i - 1 ) * 6
    -- just off the surface, so the trace doesn't hit the foothold itself
    reachEnd:SetUnpacked( gathered[k + 1] + gathered[k + 4] * 4, gathered[k + 2] + gathered[k + 5] * 4, gathered[k + 3] + gathered[k + 6] * 4 )
    trData.start = pos
    trData.endpos = reachEnd
    util.TraceLine( trData )
    return not trResult.Hit

end

-- which bin around the body a point falls in, from where it lands flattened onto the plane across up
-- nil when it's too near the up axis to trust
local function binOf( flatU, flatV )
    if flatU * flatU + flatV * flatV < minFlatDist * minFlatDist then return end

    local angle = math_atan2( flatV, flatU ) % twoPi
    return math_min( math_floor( angle / twoPi * binCount ), binCount - 1 ) + 1

end

-- each bin's middle, around up, as the basis has it
local binCos, binSin = {}, {}
for b = 1, binCount do
    local angle = ( b - 0.5 ) / binCount * twoPi
    binCos[b], binSin[b] = math.cos( angle ), math.sin( angle )

end

-- how far out from the body a foot rests, flat, standing tall, the legs' average
local restRadius = 0
for _, def in ipairs( legs.Defs ) do
    restRadius = restRadius + Vector( def.rest.x, def.rest.y, 0 ):Length() / #legs.Defs

end

-- height is to the nearest surface on the support's side, a trace straight down up, and the footholds around it
-- at a corner up points out of it diagonally, straight down up alone would measure to an imaginary plane past both surfaces
local heightGathered = {}
local heightRange = legs.MaxHeight + 100

-- straight down up, it lands between footholds, where the nearest foothold is only near
-- returns the squared distance to what it hit, heightRange's if nothing, and whether it hit
local function traceUnder( pos, up )
    trData.start = pos
    trData.endpos = pos - up * heightRange
    util.TraceLine( trData )
    if trResult.Hit then return pos:DistToSqr( trResult.HitPos ), true end
    return heightRange * heightRange, false

end

-- the nearest of count footholds in list on the support's side of pos, when one's nearer than nearestSqr
-- returns the squared distance, and whether one was
local function nearestUnder( pos, up, list, count, nearestSqr )
    local px, py, pz = pos.x, pos.y, pos.z
    local ux, uy, uz = up.x, up.y, up.z
    local nearer = false
    for i = 0, count - 1 do
        local k = i * 6
        local dx, dy, dz = px - list[k + 1], py - list[k + 2], pz - list[k + 3]
        if dx * ux + dy * uy + dz * uz <= 0 then continue end

        local distSqr = dx * dx + dy * dy + dz * dz
        if distSqr < nearestSqr then
            nearestSqr = distSqr
            nearer = true

        end
    end
    return nearestSqr, nearer

end

--[[---
    support.MeasureHeight
    @desc How far pos is from what holds it, the nearest surface on the support's side of it.
    @param pos Vector
    @param up Vector
    @return number or nil, nil when there's nothing within reach of legs.MaxHeight
---]]
function support.MeasureHeight( pos, up )
    local nearestSqr, hit = traceUnder( pos, up )
    -- only out to what the trace found, nothing further can be nearer
    local count = footholds.Gather( pos, 0, math_sqrt( nearestSqr ), heightGathered )
    local nearer
    nearestSqr, nearer = nearestUnder( pos, up, heightGathered, count, nearestSqr )

    if not hit and not nearer then return end
    return math_sqrt( nearestSqr )

end

local function evaluate( pos )
    local node = { pos = pos, score = 0 }

    hullData.start = pos
    hullData.endpos = pos
    util.TraceHull( hullData )
    if trResult.StartSolid then
        node.blocked = true
        return node

    end

    local count = footholds.Gather( pos, support.MinReach, support.MaxReach, gathered )
    if count < 3 then return node end

    -- up, the way the footholds push, heavier ones push harder, so a floor outvotes a ceiling
    local px, py, pz = pos.x, pos.y, pos.z
    local ux, uy, uz = 0, 0, 0
    for i = 0, count - 1 do
        local k = i * 6
        local dx, dy, dz = px - gathered[k + 1], py - gathered[k + 2], pz - gathered[k + 3]
        local weight = footholdWeight( gathered[k + 6] ) / math_sqrt( dx * dx + dy * dy + dz * dz )
        ux, uy, uz = ux + dx * weight, uy + dy * weight, uz + dz * weight

    end
    local up = Vector( ux, uy, uz )
    if up:LengthSqr() < 0.0001 then return node end -- pushed evenly from every side, no up
    up:Normalize()
    node.up = up

    -- as MeasureHeight has it, from the footholds already gathered, a second gather out past them was most of a spot's cost
    -- only those closer than MinReach weren't gathered, past MaxReach is as high as the legs hold it anyway
    local nearestSqr, hit = traceUnder( pos, up )
    local nearer, closer
    nearestSqr, nearer = nearestUnder( pos, up, gathered, count, nearestSqr )
    local closeCount = footholds.Gather( pos, 0, support.MinReach, heightGathered )
    nearestSqr, closer = nearestUnder( pos, up, heightGathered, closeCount, nearestSqr )
    node.height = ( hit or nearer or closer ) and math_sqrt( nearestSqr ) or math.huge

    -- a flat basis across up, to measure angles around the body in
    local across = math.abs( up.z ) < 0.9 and Vector( 0, 0, 1 ) or Vector( 1, 0, 0 )
    local basisU = across:Cross( up )
    basisU:Normalize()
    local basisV = up:Cross( basisU )

    for b = 1, binCount do
        binBest[b] = nil
        binSecond[b] = nil
        binBestPrice[b] = math.huge
        binSecondPrice[b] = math.huge

    end

    -- where a foot would rest in each bin, out on the surface under the body, as far as the stance spreads at this height
    -- ranked from the body, the nearest footholds won, the feet never stand that bunched, and it scored stances they'd never take
    local restHeight = math_min( node.height, legs.MaxHeight )
    local ring = restRadius * legs.NaturalSpread( restHeight )
    local sx, sy, sz = px - up.x * restHeight, py - up.y * restHeight, pz - up.z * restHeight

    -- the basis as plain numbers, a Vector's fields cost an engine call each, and every foothold in reach reads them
    local bux, buy, buz = basisU.x, basisU.y, basisU.z
    local bvx, bvy, bvz = basisV.x, basisV.y, basisV.z
    for i = 1, count do
        local k = ( i - 1 ) * 6
        local fx, fy, fz = gathered[k + 1], gathered[k + 2], gathered[k + 3]
        local rx, ry, rz = fx - px, fy - py, fz - pz
        local b = binOf( rx * bux + ry * buy + rz * buz, rx * bvx + ry * bvy + rz * bvz )
        if not b then continue end

        -- ranked as a foot would pick, weighed on weight alone, uneven grass a degree flatter won every bin
        -- the flattest patches anywhere in reach, far off past a rise, both traces clipped the ground, and open grass read weak
        local c, s = binCos[b] * ring, binSin[b] * ring
        local hx, hy, hz = fx - ( sx + bux * c + bvx * s ), fy - ( sy + buy * c + bvy * s ), fz - ( sz + buz * c + bvz * s )
        local price = footholdPrice( math_sqrt( hx * hx + hy * hy + hz * hz ), gathered[k + 6] )
        if price < binBestPrice[b] then
            binSecond[b], binSecondPrice[b] = binBest[b], binBestPrice[b]
            binBest[b], binBestPrice[b] = i, price

        elseif price < binSecondPrice[b] then
            binSecond[b], binSecondPrice[b] = i, price

        end
    end

    -- only now trace, at most two per bin, a leg can't go through a wall to a floor on the other side
    -- while debugging, where each bin's last trace was blocked, for DrawHold
    local blockedAt = support.Debugging:GetBool() and {} or nil
    local slots = {}
    for b = 1, binCount do
        local o = ( b - 1 ) * slotSize
        slots[o + 1] = false

        local best = binBest[b]
        if not best then continue end

        if not legCanReach( pos, best ) then
            best = binSecond[b]
            if best and not legCanReach( pos, best ) then best = nil end
            if not best and blockedAt then blockedAt[b] = Vector( trResult.HitPos ) end

        end
        if best then
            local k = ( best - 1 ) * 6
            for n = 1, 6 do slots[o + n] = gathered[k + n] end
            slots[o + 7] = 0

        end
    end

    -- kept, so Assess can add the strider's own feet to them
    node.slots = slots
    node.basisU, node.basisV = basisU, basisV
    node.blockedAt = blockedAt
    node.score = scoreSlots( pos, slots )
    node.anchored = scoreAnchored( pos, slots )

    return node

end

--[[------------------------------------
    Asking
--------------------------------------]]


--[[---
    support.GetNode
    @desc The support at a lattice point, worked out the first time it's asked for, then cached.
        node.score, how surely three legs hold it there, 1 is a natural stance on a floor, it can pass 1, see Statics.
        node.anchored, the same, with every foot there driven in.
        node.up, the way it'd stand, nil when nothing's in reach.
        node.height, to the nearest surface holding it.
        node.blocked, true when the body wouldn't fit.
    @param pos Vector, on the lattice, see SnapToLattice
    @return table or nil, nil while the footholds around it are still building
---]]
function support.GetNode( pos )
    local key = nodeKey( pos )
    local cached = support.nodeCache[key]
    if cached then return cached end

    if not footholds.Request( pos, support.MaxReach ) then return end

    local node = evaluate( pos )
    support.nodeCache[key] = node

    if support.Debugging:GetBool() then
        local held = math_min( node.score, 1 )
        local color = node.blocked and Color( 0, 0, 255 ) or Color( 255 * ( 1 - held ), 255 * held, 0 )
        debugoverlay.Cross( pos, 8, 5, color, true )

    end

    return node

end

local heldSlots = {}

-- fills out with node's slots, its feet laid over them, fromFeet[b] true where a foot took one
-- a foot is where it really is, it takes its slot whatever world foothold was there
-- returns whether any foot took one
local function holdSlots( node, feet, out, fromFeet )
    local slots = node.slots
    for n = 1, binCount * slotSize do out[n] = slots[n] end

    local pos = node.pos
    local minSqr, maxSqr = support.MinReach * support.MinReach, support.MaxReach * support.MaxReach
    local added = false
    for _, foot in ipairs( feet ) do
        local rel = foot.pos - pos
        local distSqr = rel:LengthSqr()
        if distSqr < minSqr or distSqr > maxSqr then continue end

        local b = binOf( rel:Dot( node.basisU ), rel:Dot( node.basisV ) )
        if not b then continue end

        local o = ( b - 1 ) * slotSize
        local footPos, normal = foot.pos, foot.normal
        out[o + 1], out[o + 2], out[o + 3] = footPos.x, footPos.y, footPos.z
        out[o + 4], out[o + 5], out[o + 6] = normal.x, normal.y, normal.z
        out[o + 7] = foot.impaled and 1 or 0
        added = true
        if fromFeet then fromFeet[b] = true end

    end
    return added

end

--[[---
    support.Assess
    @desc A node as one strider would be held there, the world's footholds plus its own planted feet.
        A foot it has impaled can pull, so where its feet are is part of where it can go, up a bare wall, or under a ceiling.
    @param node table, from GetNode, shared by every strider, never changed
    @param feet table or nil, from legs.Holds
    @return table, the node itself when none of its feet are in reach, otherwise a copy, with the score from them too
---]]
function support.Assess( node, feet )
    if not node.slots or not feet then return node end
    if not holdSlots( node, feet, heldSlots ) then return node end

    return {
        pos = node.pos,
        up = node.up,
        height = node.height,
        score = scoreSlots( node.pos, heldSlots ),
        anchored = scoreAnchored( node.pos, heldSlots ),
    }
end

--[[---
    support.IsStandable
    @desc Can the body be held at this node, sure enough it won't tip or slip, and within the legs' height.
    @param node table, from GetNode or Assess
    @param anchored bool, with every foot there driven in, see node.anchored
    @return bool
    @return string or nil, why not, for debugging
---]]
function support.IsStandable( node, anchored )
    if node.blocked then return false, "blocked" end
    if ( anchored and node.anchored or node.score ) < support.MinScore then return false, "would fall" end
    if node.height < legs.MinHeight then return false, "too low" end
    if node.height > legs.MaxHeight then return false, "too high" end
    return true

end

local drawSlots = {}
local drawFromFeet = {}
local upColor = Color( 255, 255, 255 )
local slotColor = Color( 140, 140, 140 )
local stanceColor = Color( 0, 255, 0 )
local feetColor = Color( 0, 255, 255 )
local footColor = Color( 255, 0, 255 )
local outOfRangeColor = Color( 120, 120, 120 )
local blockedColor = Color( 255, 0, 0 )

--[[---
    support.DrawHold
    @desc Draws why a node holds or doesn't, for debugging.
        A grey line to each bin's foothold, cyan where its own feet are, a red stub where a bin has none.
        Green to the three of the best stance, labelled with how far it is from tipping or slipping, and its hardest working leg.
        Each foot gets a line, magenta when it counts, grey when it's out of range.
        A red line to where a bin's traces were blocked, when huntersglee_debug_stridersupport was on as the node was scored.
    @param node table, from GetNode
    @param feet table or nil, from legs.Holds
    @param duration number
---]]
function support.DrawHold( node, feet, duration )
    if not node.slots then
        debugoverlay.Text( node.pos, node.blocked and "hold: blocked" or "hold: too few footholds, or no up", duration, false )
        return

    end

    table.Empty( drawFromFeet )
    holdSlots( node, feet or {}, drawSlots, drawFromFeet )

    local pos = node.pos
    for b = 1, binCount do
        local o = ( b - 1 ) * slotSize
        if drawSlots[o + 1] then
            local spot = Vector( drawSlots[o + 1], drawSlots[o + 2], drawSlots[o + 3] )
            debugoverlay.Line( pos, spot, duration, drawFromFeet[b] and feetColor or slotColor, true )

        else
            local dir = node.basisU * binCos[b] + node.basisV * binSin[b]
            debugoverlay.Line( pos, pos + dir * 40, duration, blockedColor, true )

        end
    end

    local score, s1, s2, s3 = scoreSlots( pos, drawSlots )
    if s1 then
        stanceScore( pos.x, pos.y, pos.z, drawSlots, s1, s2, s3 )
        for _, s in ipairs( { s1, s2, s3 } ) do
            local o = ( s - 1 ) * slotSize
            local spot = Vector( drawSlots[o + 1], drawSlots[o + 2], drawSlots[o + 3] )
            debugoverlay.Line( pos, spot, duration, stanceColor, true )

        end
        debugoverlay.Text( pos - node.up * 30, string.format( "hold %.2f, %d degrees from falling, hardest leg %.2f of its weight", score, math.deg( lastMargin ), lastStrain ), duration, false )

    end

    debugoverlay.Line( pos, pos + node.up * 80, duration, upColor, true )
    for _, hit in pairs( node.blockedAt or {} ) do
        debugoverlay.Line( pos, hit, duration, blockedColor, true )

    end

    local minSqr, maxSqr = support.MinReach * support.MinReach, support.MaxReach * support.MaxReach
    for _, foot in ipairs( feet or {} ) do
        local distSqr = pos:DistToSqr( foot.pos )
        local counts = distSqr >= minSqr and distSqr <= maxSqr
        debugoverlay.Line( pos, foot.pos, duration, counts and footColor or outOfRangeColor, true )
        debugoverlay.Text( foot.pos, string.format( "%s %d from hold", counts and "counts" or "out of range", math_sqrt( distSqr ) ), duration, false )

    end
end
