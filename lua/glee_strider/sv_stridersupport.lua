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

-- under this score it doesn't hold, a ceiling only hang scores ceilingWeight
support.MinScore = 0.2

-- the lever, how far past legs.MinHeight a spot can hold it is score * gripStrength / how hard gravity levers it off
-- on a flat floor gravity pushes it into its grip, there's no lever, and only the legs limit it
-- tuned so a wall holds it ~270 off, a ceiling ~210, and a 20 degree slope about full height
local gripStrength = 120
-- gravity pulling straight off a ceiling, against how much it pulls sideways off a wall
-- bigger and a ceiling makes it cling closer, never past legs.MinHeight, MinScore is what decides if it holds at all
local pullOffLever = 1

-- how much a foothold holds, by how its surface faces, one curve so floor to wall to ceiling is seamless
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
    @desc How much a foothold facing this way can hold, 1 for a floor, down to ceilingWeight for a ceiling.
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

--[[---
    support.HeightLimit
    @desc How high off its support a grip this strong, facing up this way, can hold the body.
    @param score number, the support's, 0 to 1
    @param up Vector, the support's up
    @return number, between legs.MinHeight and legs.MaxHeight
---]]
function support.HeightLimit( score, up )
    local sideways = math.sqrt( math.max( 1 - up.z * up.z, 0 ) )
    local lever = sideways + math.max( -up.z, 0 ) * pullOffLever
    if lever < 0.001 then return legs.MaxHeight end

    return math.min( legs.MinHeight + score * gripStrength / lever, legs.MaxHeight )

end

--[[------------------------------------
    Scoring a spot
--------------------------------------]]

local gathered = {}
local binBest = {} -- foothold index of each bin's best, and its runner up
local binSecond = {}
local binBestScore = {}
local binSecondScore = {}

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

-- can a leg get from the body to foothold i, or is a wall in the way
local function legCanReach( pos, i )
    local k = ( i - 1 ) * 6
    local spot = Vector( gathered[k + 1], gathered[k + 2], gathered[k + 3] )
    local normal = Vector( gathered[k + 4], gathered[k + 5], gathered[k + 6] )
    trData.start = pos
    trData.endpos = spot + normal * 4
    util.TraceLine( trData )
    return not trResult.Hit

end

-- which bin around the body rel falls in, flattened across up, nil when it's too near the up axis to trust
local function binOf( rel, basisU, basisV )
    local flatU, flatV = rel:Dot( basisU ), rel:Dot( basisV )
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

local heightGathered = {}

--[[---
    support.MeasureHeight
    @desc How far pos is from what holds it, the nearest surface on the support's side of it.
        At a corner up points out of it diagonally, straight down up would measure to an imaginary plane past both surfaces.
    @param pos Vector
    @param up Vector
    @return number or nil, nil when there's nothing within reach of legs.MaxHeight
---]]
function support.MeasureHeight( pos, up )
    local range = legs.MaxHeight + 100
    trData.start = pos
    trData.endpos = pos - up * range
    util.TraceLine( trData )
    local nearestSqr = trResult.Hit and pos:DistToSqr( trResult.HitPos ) or range * range

    -- only out to what the trace found, nothing further can be nearer
    local count = footholds.Gather( pos, 0, math_sqrt( nearestSqr ), heightGathered )
    local px, py, pz = pos.x, pos.y, pos.z
    local found = trResult.Hit
    for i = 0, count - 1 do
        local k = i * 6
        local dx, dy, dz = px - heightGathered[k + 1], py - heightGathered[k + 2], pz - heightGathered[k + 3]
        if dx * up.x + dy * up.y + dz * up.z <= 0 then continue end
        nearestSqr = math_min( nearestSqr, dx * dx + dy * dy + dz * dz )
        found = true

    end

    if not found then return end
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
        binBestScore[b] = -1
        binSecondScore[b] = -1

    end

    for i = 1, count do
        local k = ( i - 1 ) * 6
        local rel = Vector( gathered[k + 1] - px, gathered[k + 2] - py, gathered[k + 3] - pz )
        local b = binOf( rel, basisU, basisV )
        if not b then continue end

        -- heavier first, closer breaks ties, closer is likelier to have a clear line to it
        local rank = footholdWeight( gathered[k + 6] ) - rel:LengthSqr() * 1e-8
        if rank > binBestScore[b] then
            binSecond[b], binSecondScore[b] = binBest[b], binBestScore[b]
            binBest[b], binBestScore[b] = i, rank

        elseif rank > binSecondScore[b] then
            binSecond[b], binSecondScore[b] = i, rank

        end
    end

    -- only now trace, at most two per bin, a leg can't go through a wall to a floor on the other side
    for b = 1, binCount do
        local best = binBest[b]
        if not best then continue end

        if not legCanReach( pos, best ) then
            best = binSecond[b]
            if best and not legCanReach( pos, best ) then best = nil end

        end
        if best then
            bins[b] = footholdWeight( gathered[( best - 1 ) * 6 + 6] )

        end
    end

    -- kept, so Assess can add the strider's own feet to them
    node.bins = bins
    node.basisU, node.basisV = basisU, basisV

    local score = scoreBins( bins )
    node.score = score
    node.maxHeight = support.HeightLimit( score, up )

    node.height = support.MeasureHeight( pos, up ) or math.huge

    return node

end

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

-- how much an impaled foot holds, on any surface, it's anchored, it doesn't need gravity pushing it in like a foothold does
local impaleHold = 1.5

local heldBins = {}

-- fills out with node's bins, its feet laid over them, fromFeet[b] true where a foot filled one
-- returns whether any foot added anything
local function holdBins( node, feet, out, fromFeet )
    local bins = node.bins
    for b = 1, binCount do out[b] = bins[b] end

    local pos = node.pos
    local minSqr, maxSqr = support.MinReach * support.MinReach, support.MaxReach * support.MaxReach
    local added = false
    for _, foot in ipairs( feet ) do
        local rel = foot.pos - pos
        local distSqr = rel:LengthSqr()
        if distSqr < minSqr or distSqr > maxSqr then continue end

        local b = binOf( rel, node.basisU, node.basisV )
        if not b then continue end

        local weight = foot.impaled and impaleHold or footholdWeight( foot.normal.z )
        if weight > out[b] then
            out[b] = weight
            added = true
            if fromFeet then fromFeet[b] = true end

        end
    end
    return added

end

--[[---
    support.Assess
    @desc A node as one strider would be held there, the world's footholds plus its own planted feet.
        A foot it has impaled holds harder than any foothold, so where its feet are is part of where it can go.
    @param node table, from GetNode, shared by every strider, never changed
    @param feet table or nil, from legs.Holds
    @return table, the node itself when its feet add nothing, otherwise a copy, with score and maxHeight from them too
        score can pass 1, impaled feet hold better than the world can
---]]
function support.Assess( node, feet )
    if not node.bins or not feet then return node end
    if not holdBins( node, feet, heldBins ) then return node end

    local score = scoreBins( heldBins )
    return {
        pos = node.pos,
        up = node.up,
        height = node.height,
        score = score,
        maxHeight = support.HeightLimit( score, node.up ),
    }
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
    if node.score < support.MinScore then return false, "weak" end
    if node.height < legs.MinHeight then return false, "too low" end
    if node.height > node.maxHeight then return false, "too high" end
    return true

end

local drawBins = {}
local drawFromFeet = {}
local upColor = Color( 255, 255, 255 )
local feetColor = Color( 0, 255, 255 )
local footColor = Color( 255, 0, 255 )
local outOfRangeColor = Color( 120, 120, 120 )

--[[---
    support.DrawHold
    @desc Draws why a node holds or doesn't, for debugging.
        A spoke per bin, across up, as long and as green as what fills it, cyan where its own feet do, red stubs where nothing does.
        Each foot gets a line, magenta when it counts, grey when it's out of range.
        Score fails when every turn of three legs, 4 bins apart, lands one on a red stub.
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
    holdBins( node, feet or {}, drawBins, drawFromFeet )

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

    local minSqr, maxSqr = support.MinReach * support.MinReach, support.MaxReach * support.MaxReach
    for _, foot in ipairs( feet or {} ) do
        local distSqr = pos:DistToSqr( foot.pos )
        local counts = distSqr >= minSqr and distSqr <= maxSqr
        debugoverlay.Line( pos, foot.pos, duration, counts and footColor or outOfRangeColor, true )
        debugoverlay.Text( foot.pos, string.format( "%s %d from hold", counts and "counts" or "out of range", math_sqrt( distSqr ) ), duration, false )

    end
end
