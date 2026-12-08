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
--   footholds are flattened onto the plane across up, and binned by angle around the body
--   it's supported if some turn of the body puts a foothold under each leg, legs are 120 degrees apart
--   a pole fills one bin, so it never holds, at any turn
--   how high it can be held there is a lever, the further from what's holding it, the harder gravity pulls it off
--   a floor holds it tall, a wall makes it hug, a ceiling makes it cling
--   and whether its weight's over its feet, a nudge for the brain, not part of whether it holds, see Over its feet
local support = terminator_Extras.glee_StriderSupport or {}
terminator_Extras.glee_StriderSupport = support

local footholds = terminator_Extras.glee_StriderFootholds
local legs = terminator_Extras.glee_StriderLegs
local timing = terminator_Extras.glee_StriderTiming
local cfg = terminator_Extras.glee_StriderCfg
local surfaceCfg = cfg.Surface
local bodyCfg = cfg.Body
local footholdCfg = cfg.Foothold

support.Debugging = CreateConVar( "huntersglee_debug_stridersupport", "0", { FCVAR_NONE }, "Draw the strider's support scores, on the spots it considers?" )

-- footholds this far from the body count, closer and the legs are folded up, further and the shortest can't reach
-- measured from the body, not each hip, the hips are ~50 off it, its own planted feet are from their hips, see footReaches
support.MinReach = footholdCfg.tooFolded
support.MaxReach = math.huge
for _, def in ipairs( legs.Defs ) do
    support.MaxReach = math.min( support.MaxReach, def.reach * footholdCfg.tooStretched )

end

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

-- how much a foothold holds is one curve over how its surface faces, so floor to wall to ceiling is seamless
--[[---
    support.FootholdWeight
    @desc How much a foothold facing this way can hold, 1 for a floor, down to surfaceCfg.ceilingHold for a ceiling.
    @param normalZ number, the surface normal's z
    @return number
---]]
function support.FootholdWeight( normalZ )
    if normalZ >= 0 then
        return surfaceCfg.wallHold + ( surfaceCfg.floorHold - surfaceCfg.wallHold ) * normalZ

    end
    return surfaceCfg.wallHold + ( surfaceCfg.wallHold - surfaceCfg.ceilingHold ) * normalZ

end

local footholdWeight = support.FootholdWeight

-- with weakFootholdCost 200, a ceiling has to be 150 closer than a floor to win, a wall 50
--[[---
    support.FootholdPrice
    @desc What a foothold costs a foot, so the cheapest is where it goes. Its distance, with weaker surfaces costing more.
        The support's bins and the feet both rank with this, so the support scores where the feet would really land.
    @param dist number, from wherever the foot's measured from
    @param normalZ number, the surface normal's z
    @return number
---]]
function support.FootholdPrice( dist, normalZ )
    return dist + ( 1 - footholdWeight( normalZ ) ) * surfaceCfg.weakFootholdCost

end

local footholdPrice = support.FootholdPrice

-- how far past its lowest a spot can hold it is score * gripStrength / how hard gravity levers it off
-- on a flat floor gravity pushes it into its grip, there's no lever, and only the legs limit it
-- tuned so a wall holds it ~270 off, a ceiling ~210, and a 20 degree slope about full height
-- ceilingPullScale is gravity pulling straight off a ceiling, against sideways off a wall, bigger and a ceiling makes it cling closer
-- leastHold decides if it holds at all, a ceiling only hang scores ceilingHold
--[[---
    support.HeightLimit
    @desc How high off its support a grip this strong, facing up this way, can hold the body.
    @param score number, the support's, 0 to 1
    @param up Vector, the support's up
    @return number, between bodyCfg.lowestHeight and bodyCfg.highestHeight
---]]
function support.HeightLimit( score, up )
    local sideways = math.sqrt( math.max( 1 - up.z * up.z, 0 ) )
    local lever = sideways + math.max( -up.z, 0 ) * surfaceCfg.ceilingPullScale
    if lever < 0.001 then return bodyCfg.highestHeight end

    return math.min( bodyCfg.lowestHeight + score * surfaceCfg.gripStrength / lever, bodyCfg.highestHeight )

end

--[[------------------------------------
    Scoring a spot
--------------------------------------]]

local gathered = {}
local gatheredDist = {} -- how far each in gathered is from the spot, by its number
local binBest = {} -- foothold index of each bin's cheapest, and its runner up
local binSecond = {}
local binBestPrice = {}
local binSecondPrice = {}
local binNormalZ = {} -- the surface normal's z of the foothold each bin took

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
    footholds.LegTrace( trData )
    return not trResult.Hit

end

-- which bin around the body a point falls in, from where it lands flattened onto the plane across up
-- nil when it's too near the up axis to trust
local function binOf( flatU, flatV )
    if flatU * flatU + flatV * flatV < minFlatDist * minFlatDist then return end

    local angle = math_atan2( flatV, flatU ) % twoPi
    return math_min( math_floor( angle / twoPi * binCount ), binCount - 1 ) + 1

end

-- best weight of the two bins starting at b, wrapping
local function sector( bins, b )
    return math_max( bins[b % binCount + 1], bins[( b + 1 ) % binCount + 1] )

end

-- the best turn of the body, scored by its weakest leg
local function scoreBins( bins )
    local score = 0
    for turn = 0, legSpacing - 1 do
        local weakestLeg = math_min( sector( bins, turn ), sector( bins, turn + legSpacing ), sector( bins, turn + legSpacing * 2 ) )
        score = math_max( score, weakestLeg )

    end
    return score

end

-- height is to the nearest surface holding it, a trace straight down up, and the footholds its legs would stand on, see evaluate
-- at a corner up points out of it diagonally, straight down up alone would measure to an imaginary plane past both surfaces
-- to the nearest foothold of any surface, a wall or an overhang beside it read as what it stood over, and the gap under a bridge read too low to go through
local heightGathered = {}
local heightRange = bodyCfg.highestHeight + 100

-- straight down up, it lands between footholds, where the nearest foothold is only near
-- returns the squared distance to what it hit, heightRange's if nothing, and whether it hit
local function traceUnder( pos, up )
    trData.start = pos
    trData.endpos = pos - up * heightRange
    footholds.LegTrace( trData )
    if trResult.Hit then return pos:DistToSqr( trResult.HitPos ), true end
    return heightRange * heightRange, false

end

-- the nearest of count footholds in list on the support's side of pos, when one's nearer than nearestSqr
-- returns the squared distance, whether one was, and its surface normal's z when it was
local function nearestUnder( pos, up, list, count, nearestSqr )
    local px, py, pz = pos.x, pos.y, pos.z
    local ux, uy, uz = up.x, up.y, up.z
    local nearer = false
    local normalZ
    for i = 0, count - 1 do
        local k = i * 6
        local dx, dy, dz = px - list[k + 1], py - list[k + 2], pz - list[k + 3]
        if dx * ux + dy * uy + dz * uz <= 0 then continue end

        local distSqr = dx * dx + dy * dy + dz * dz
        if distSqr < nearestSqr then
            nearestSqr = distSqr
            nearer = true
            normalZ = list[k + 6]

        end
    end
    return nearestSqr, nearer, normalZ

end

--[[---
    support.MeasureHeight
    @desc How far pos is from what holds it, as the spot it's at measures it, so it agrees with every spot it weighs.
        Where that spot has nothing holding it, mid bound, or it's still building, the nearest surface on the support's side.
    @param pos Vector
    @param up Vector
    @return number or nil, nil when there's nothing within reach of bodyCfg.highestHeight
---]]
function support.MeasureHeight( pos, up )
    local node = support.GetNode( support.SnapToLattice( pos ) )
    if node and node.up and node.height < math.huge then
        return node.height + ( pos - node.pos ):Dot( up )

    end

    local nearestSqr, hit = traceUnder( pos, up )
    -- only out to what the trace found, nothing further can be nearer
    local count = footholds.Gather( pos, 0, math_sqrt( nearestSqr ), heightGathered )
    local nearer
    nearestSqr, nearer = nearestUnder( pos, up, heightGathered, count, nearestSqr )

    if not hit and not nearer then return end
    return math_sqrt( nearestSqr )

end
support.MeasureHeight = timing.Wrap( "support.MeasureHeight", support.MeasureHeight )

--[[------------------------------------
    Over its feet
    is its weight over its feet, does gravity through the body land inside some three it could stand on
    a nudge toward spots it stands over, it doesn't decide whether a spot holds, the bins do
    on a flat floor, centred, it's always over them, legs 120 degrees apart can't leave a gap past 180
    so it's slopes, ledges and leaning out that read less, a wall never reads over its feet at all
--------------------------------------]]

-- 0 to 1, how far inside the triangle a, b, c the line along gravity through p falls, all plain numbers
-- each edge's inward side, flat across gravity, is gravity crossed with the edge, aimed at the third corner
local function overTriangle( gx, gy, gz, px, py, pz, ax, ay, az, bx, by, bz, cx, cy, cz )
    local inset = math.huge
    for _ = 1, 3 do
        local ex, ey, ez = bx - ax, by - ay, bz - az
        local nx, ny, nz = gy * ez - gz * ey, gz * ex - gx * ez, gx * ey - gy * ex
        local length = math_sqrt( nx * nx + ny * ny + nz * nz )
        local third = ( cx - ax ) * nx + ( cy - ay ) * ny + ( cz - az ) * nz
        -- the feet stand in a line, flat across gravity, up a wall, it's over nothing
        if length < 0.001 or math.abs( third ) < length then return 0 end

        local side = ( ( px - ax ) * nx + ( py - ay ) * ny + ( pz - az ) * nz ) / length
        if third < 0 then side = -side end
        inset = math_min( inset, side )

        ax, ay, az, bx, by, bz, cx, cy, cz = bx, by, bz, cx, cy, cz, ax, ay, az

    end
    return math.Clamp( inset / surfaceCfg.overFeetMargin, 0, 1 )

end

-- the best any turn of the body does, its three legs each on a filled bin of its sector
-- bins says which hold anything, spots is x, y, z for each bin
local function overFeet( pos, bins, spots )
    local gravity = physenv.GetGravity()
    if gravity:LengthSqr() < 0.0001 then return 1 end
    gravity:Normalize()
    local gx, gy, gz = gravity.x, gravity.y, gravity.z
    local px, py, pz = pos.x, pos.y, pos.z

    local best = 0
    for turn = 0, legSpacing - 1 do
        for i = 0, 1 do
            local b1 = ( turn + i ) % binCount + 1
            if bins[b1] <= 0 then continue end
            local o1 = ( b1 - 1 ) * 3

            for j = 0, 1 do
                local b2 = ( turn + legSpacing + j ) % binCount + 1
                if bins[b2] <= 0 then continue end
                local o2 = ( b2 - 1 ) * 3

                for k = 0, 1 do
                    local b3 = ( turn + legSpacing * 2 + k ) % binCount + 1
                    if bins[b3] <= 0 then continue end
                    local o3 = ( b3 - 1 ) * 3

                    best = math_max( best, overTriangle( gx, gy, gz, px, py, pz,
                        spots[o1 + 1], spots[o1 + 2], spots[o1 + 3],
                        spots[o2 + 1], spots[o2 + 2], spots[o2 + 3],
                        spots[o3 + 1], spots[o3 + 2], spots[o3 + 3] ) )
                    if best >= 1 then return 1 end

                end
            end
        end
    end
    return best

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
    if timing.On then timing.Work( "evaluate", count ) end
    if count < 3 then return node end

    -- up, the way the footholds push, heavier ones push harder, so a floor outvotes a ceiling
    local px, py, pz = pos.x, pos.y, pos.z
    local ux, uy, uz = 0, 0, 0
    for i = 0, count - 1 do
        local k = i * 6
        local dx, dy, dz = px - gathered[k + 1], py - gathered[k + 2], pz - gathered[k + 3]
        local dist = math_sqrt( dx * dx + dy * dy + dz * dz )
        gatheredDist[i + 1] = dist
        local weight = footholdWeight( gathered[k + 6] ) / dist
        ux, uy, uz = ux + dx * weight, uy + dy * weight, uz + dz * weight

    end
    local up = Vector( ux, uy, uz )
    if up:LengthSqr() < 0.0001 then return node end -- pushed evenly from every side, no up
    up:Normalize()
    node.up = up

    -- a flat basis across up, to measure angles around the body in
    local across = math.abs( up.z ) < 0.9 and Vector( 0, 0, 1 ) or Vector( 1, 0, 0 )
    local basisU = across:Cross( up )
    basisU:Normalize()
    local basisV = up:Cross( basisU )

    local bins = {}
    for b = 1, binCount do
        bins[b] = 0
        binBest[b] = nil
        binSecond[b] = nil
        binBestPrice[b] = math.huge
        binSecondPrice[b] = math.huge

    end

    -- the basis as plain numbers, a Vector's fields cost an engine call each, and every foothold in reach reads them
    local bux, buy, buz = basisU.x, basisU.y, basisU.z
    local bvx, bvy, bvz = basisV.x, basisV.y, basisV.z
    for i = 1, count do
        local k = ( i - 1 ) * 6
        local rx, ry, rz = gathered[k + 1] - px, gathered[k + 2] - py, gathered[k + 3] - pz
        local b = binOf( rx * bux + ry * buy + rz * buz, rx * bvx + ry * bvy + rz * bvz )
        if not b then continue end

        -- ranked as a foot would pick, weighed on weight alone, uneven grass a degree flatter won every bin
        -- the flattest patches anywhere in reach, far off past a rise, both traces clipped the ground, and open grass read weak
        local price = footholdPrice( gatheredDist[i], gathered[k + 6] )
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
    local spots = {} -- x, y, z of each bin's foothold, for overFeet
    for b = 1, binCount do
        local best = binBest[b]
        if not best then continue end

        if not legCanReach( pos, best ) then
            best = binSecond[b]
            if best and not legCanReach( pos, best ) then best = nil end
            if not best and blockedAt then blockedAt[b] = Vector( trResult.HitPos ) end

        end
        if best then
            local k = ( best - 1 ) * 6
            bins[b] = footholdWeight( gathered[k + 6] )
            local o = ( b - 1 ) * 3
            spots[o + 1], spots[o + 2], spots[o + 3] = gathered[k + 1], gathered[k + 2], gathered[k + 3]
            binNormalZ[b] = gathered[k + 6]

        end
    end

    -- height, to the nearest of what holds it, straight down up, or a foothold one of the bins took
    -- the bins rank as the feet do, a ceiling or a wall only wins one where it's what really holds it
    -- the body being squashed against something beside it is the hull's question, blocked
    local nearestSqr, hit = traceUnder( pos, up )
    local fromZ = hit and trResult.HitNormal.z or nil -- which way it faces, for the debug labels
    local held = false
    for b = 1, binCount do
        if bins[b] <= 0 then continue end
        local o = ( b - 1 ) * 3
        local dx, dy, dz = px - spots[o + 1], py - spots[o + 2], pz - spots[o + 3]
        if dx * up.x + dy * up.y + dz * up.z <= 0 then continue end

        local distSqr = dx * dx + dy * dy + dz * dz
        if distSqr < nearestSqr then
            nearestSqr = distSqr
            held = true
            fromZ = binNormalZ[b]

        end
    end
    node.height = ( hit or held ) and math_sqrt( nearestSqr ) or math.huge
    node.heightFromZ = fromZ

    -- kept, so Assess can add the strider's own feet to them
    node.bins = bins
    node.spots = spots
    node.basisU, node.basisV = basisU, basisV
    node.blockedAt = blockedAt

    local score = scoreBins( bins )
    node.score = score
    node.maxHeight = support.HeightLimit( score, up )
    node.over = overFeet( pos, bins, spots )

    return node

end
evaluate = timing.Wrap( "evaluate", evaluate )

--[[------------------------------------
    Asking
--------------------------------------]]

--[[---
    support.GetNode
    @desc The support at a lattice point, worked out the first time it's asked for, then cached.
        node.score, 0 to 1, how well three legs hold it there.
        node.up, the way it'd stand, nil when nothing's in reach.
        node.height, to the nearest surface holding it.
        node.maxHeight, the highest off that surface its support can hold it, nil when nothing's in reach.
        node.over, 0 to 1, how surely its weight's over its feet there, nil when nothing's in reach, see Over its feet.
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
        local color = node.blocked and Color( 0, 0, 255 ) or Color( 255 * ( 1 - node.score ), 255 * node.score, 0 )
        debugoverlay.Cross( pos, 8, 5, color, true )

    end

    return node

end

local heldBins = {}
local heldSpots = {}

-- whether foot reaches from its own hip, with the body at pos, and how far that is
-- the world's footholds reach from the body's middle, a foot from its hip, the way body.Held counts it
-- from the middle, feet holding the body read out of range, and its support swung as they crossed the line
local function footReaches( foot, pos )
    local dist = foot.pos:Distance( pos + foot.hipOffset )
    return dist >= support.MinReach and dist <= legs.Defs[foot.leg].reach * footholdCfg.tooStretched, dist

end

-- fills out with node's bins, and outSpots with their footholds, its feet laid over them, fromFeet[b] true where a foot filled one
-- returns whether any foot added anything
local function holdBins( node, feet, out, outSpots, fromFeet )
    local bins, spots = node.bins, node.spots
    for b = 1, binCount do out[b] = bins[b] end
    for n = 1, binCount * 3 do outSpots[n] = spots[n] end

    local pos = node.pos
    local added = false
    for _, foot in ipairs( feet ) do
        if not footReaches( foot, pos ) then continue end

        local rel = foot.pos - pos
        local b = binOf( rel:Dot( node.basisU ), rel:Dot( node.basisV ) )
        if not b then continue end

        -- anchored, it holds on any surface, it doesn't need gravity pushing it in like a foothold does, so long as it went in near straight
        local weight = footholdWeight( foot.normal.z )
        if foot.anchor > 0 then weight = legs.AnchorHolds( foot.anchor, foot.entry, weight ) end
        if weight > out[b] then
            out[b] = weight
            local o = ( b - 1 ) * 3
            local footPos = foot.pos
            outSpots[o + 1], outSpots[o + 2], outSpots[o + 3] = footPos.x, footPos.y, footPos.z
            added = true
            if fromFeet then fromFeet[b] = true end

        end
    end
    return added

end

--[[---
    support.Assess
    @desc A node as one strider would be held there, the world's footholds plus its own planted feet.
        A foot gripping or impaled holds harder than any foothold, so where its feet are is part of where it can go.
    @param node table, from GetNode, shared by every strider, never changed
    @param feet table or nil, from legs.Holds
    @return table, the node itself when its feet add nothing, otherwise a copy, with score, maxHeight and over from them too
        score can pass 1, anchored feet hold better than the world can
---]]
function support.Assess( node, feet )
    if not node.bins or not feet then return node end
    if not holdBins( node, feet, heldBins, heldSpots ) then return node end

    local score = scoreBins( heldBins )
    return {
        pos = node.pos,
        up = node.up,
        height = node.height,
        heightFromZ = node.heightFromZ,
        score = score,
        maxHeight = support.HeightLimit( score, node.up ),
        over = overFeet( node.pos, heldBins, heldSpots ),
    }
end
support.Assess = timing.Wrap( "support.Assess", support.Assess )

-- for the debug labels
local function surfaceKind( normalZ )
    if not normalZ then return "?" end
    if normalZ > 0.7 then return "floor" end
    if normalZ < -0.7 then return "ceiling" end
    return "wall"

end

--[[---
    support.IsStandable
    @desc Can the body be held at this node, enough support, and no further off it than that support can hold.
    @param node table, from GetNode or Assess
    @return bool
    @return string or nil, why not, for debugging
---]]
function support.IsStandable( node )
    if node.blocked then return false, "blocked" end
    if node.score < surfaceCfg.leastHold then return false, "weak" end
    if node.height < bodyCfg.lowestHeight then return false, string.format( "too low, %d to a %s", node.height, surfaceKind( node.heightFromZ ) ) end
    if node.height > node.maxHeight then return false, "too high" end
    return true

end

local drawBins = {}
local drawSpots = {}
local drawFromFeet = {}
local upColor = Color( 255, 255, 255 )
local feetColor = Color( 0, 255, 255 )
local footColor = Color( 255, 0, 255 )
local outOfRangeColor = Color( 120, 120, 120 )
local blockedColor = Color( 255, 0, 0 )

--[[---
    support.DrawHold
    @desc Draws why a node holds or doesn't, for debugging.
        A spoke per bin, across up, as long and as green as what fills it, cyan where its own feet do, red stubs where nothing does.
        Each foot gets a line, magenta when it counts, grey when it's out of range.
        A red line to where a bin's traces were blocked, when huntersglee_debug_stridersupport was on as the node was scored.
        Score fails when every turn of three legs, 4 bins apart, lands one on a red stub.
        Under the body, how far its weight's over its feet, see Over its feet.
    @param node table, from GetNode
    @param feet table or nil, from legs.Holds
    @param duration number
---]]
function support.DrawHold( node, feet, duration )
    if not node.bins then
        debugoverlay.Text( node.pos, node.blocked and "hold: blocked" or "hold: too few footholds, or no up", duration, false )
        return

    end

    table.Empty( drawFromFeet )
    holdBins( node, feet or {}, drawBins, drawSpots, drawFromFeet )

    local pos = node.pos
    for b = 1, binCount do
        local angle = ( b - 0.5 ) / binCount * twoPi
        local dir = node.basisU * math.cos( angle ) + node.basisV * math.sin( angle )
        local weight = drawBins[b]
        local color = drawFromFeet[b] and feetColor or Color( 255 * ( 1 - math_min( weight, 1 ) ), 255 * math_min( weight, 1 ), 0 )
        local tip = pos + dir * ( 20 + math_min( weight, 1.5 ) * 100 )
        debugoverlay.Line( pos, tip, duration, color, true )
        debugoverlay.Text( tip, string.format( "%.2f", weight ), duration, false )

    end
    debugoverlay.Line( pos, pos + node.up * 80, duration, upColor, true )
    debugoverlay.Text( pos - node.up * 30, string.format( "over its feet %.2f", overFeet( pos, drawBins, drawSpots ) ), duration, false )
    for _, hit in pairs( node.blockedAt or {} ) do
        debugoverlay.Line( pos, hit, duration, blockedColor, true )

    end

    for _, foot in ipairs( feet or {} ) do
        local counts, dist = footReaches( foot, pos )
        debugoverlay.Line( pos, foot.pos, duration, counts and footColor or outOfRangeColor, true )
        debugoverlay.Text( foot.pos, string.format( "%s %d from its hip", counts and "counts" or "out of range", dist ), duration, false )

    end
end
