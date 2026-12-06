terminator_Extras = terminator_Extras or {}

-- the strider's brain, it heads for a goal through spots its legs can hold it at
-- every few hops it looks at the lattice points around it, and takes the cheapest one that's supported
-- greedy, so a deep enough dead end traps it, that's what the A* layer will be for
-- how high it stands is which spot it picks, its support caps it, what it needs picks within that
-- its support is the world's footholds plus its own feet, an impaled one lets it reach spots the world alone wouldn't hold it at
-- it picks as if any planted foot could be impaled, then impales only the fewest the spot it took needs, and waits for them
-- with no goal it still settles, onto the best height around it
-- it builds momentum where the going's firm and open, careful where it isn't, how angry it is caps how far it lets go
-- the body moves itself, from the forces on it, see sv_striderbody.lua, this decides where to and how fast
--
-- glee_test_strider spawns one where you're looking, glee_strider_goto sends every strider there
local strider = terminator_Extras.glee_Strider or {}
terminator_Extras.glee_Strider = strider

local support = terminator_Extras.glee_StriderSupport
local legs = terminator_Extras.glee_StriderLegs
local footholds = terminator_Extras.glee_StriderFootholds
local body = terminator_Extras.glee_StriderBody

strider.Debugging = CreateConVar( "huntersglee_debug_strider", "0", { FCVAR_NONE }, "Draw the strider's body, legs and goal?" )

strider.ThinkInterval = 0.05

-- careful, and flat out, momentum slides it between them
strider.Speed = 200
strider.TopSpeed = 650
-- off the surface it's spawned on, it settles to the height it wants from there
strider.SpawnHeight = 300

-- the spots it considers are up to this many lattice cells out, in every direction, diagonals included
local hopCells = 3
-- this close to the spot it's heading for, it picks the next
local arrivedDist = 30
-- this close to the goal, across the goal's surface, it's there, however high it's standing
local goalReachedDist = 100
-- with no goal, how often it looks for a better height to settle at
local settleInterval = 0.5

-- what a spot costs, past its distance to the goal
local heightCost = 1 -- per unit over the height it wants there
-- per unit under it, crouching is a choice it barely minds, standing taller than it wants is what costs
-- the same both ways, 200 units of progress paid for 200 too tall, and at speed it ran with its head in the air
local lowCost = 0.15
-- at score 0, nothing at a full score, nor past it
-- a surer hold past 1 rewarding it paid it to stay by impaled feet, and they never had a reason to step
local weakSupportCost = 400
local revisitCost = 250 -- per time it's already been there, so it wanders out of shallow dead ends
-- a spot only feet driven in there would hold, it has to stop and anchor, but a bare wall is only ever climbed this way
-- only getting onto one, not every spot of the climb, a cost on each it was never worth leaving the floor for
local anchorCost = 100

-- clearance for the body moving between spots, under the support check's, so it fits through what that passed
local moveHull = Vector( 40, 40, 30 )

local worldUp = Vector( 0, 0, 1 )

-- at speed it also looks this many seconds of its speed ahead
-- spots only a few cells out, it re-picked every few thinks, and every greedy zig-zag bled its momentum
local lookAheadTime = 0.6
-- how many spots it fans out there, each pick
local fanCount = 32

strider.ScatterSeed = CreateConVar( "huntersglee_debug_strider_seed", "0", { FCVAR_NONE }, "Scatter the strider's lookahead from this seed every pick, to repeat what it did? 0 scatters it fresh." )

local function addRing( offsets, cells )
    local hop = footholds.Cell * cells
    for x = -1, 1 do
        for y = -1, 1 do
            for z = -1, 1 do
                if x == 0 and y == 0 and z == 0 then continue end
                offsets[#offsets + 1] = Vector( x * hop, y * hop, z * hop )

            end
        end
    end
end

-- every distance out to hopCells, not just the furthest
-- a wall holds it in a band ~100 deep, hops of only 3 cells could step clean over it
local hopOffsets = {}
for cells = 1, hopCells do addRing( hopOffsets, cells ) end

-- a random number, 0 to 1, the same for the same seed
local function scattered( name, seed )
    return util.SharedRandom( name, 0, 1, seed )

end

-- what the next pick's fan is scattered from, picked a pick early, so its spots can be scored on the way, see Scoring ahead
local function fanSeed()
    local seed = strider.ScatterSeed:GetInt()
    if seed ~= 0 then return seed end
    return math.random( 1, 1000000 )

end

-- the spots it weighs with a goal, offsets from here, where it stands, snap them, see support.SnapToLattice
-- the glee helicopter's lessons, not its code
-- close, every lattice spot around it, the grid serves small moves in 3D perfectly
-- further, a fan of places scattered across its support, aimed halfway between where it's going and where it wants to be
--   the first tight on that, each next one wider, so a pick always has some of both, a hard cone could come up empty, and froze it
--   slow, it's scattered all around, the bias fades in with its real speed across, not how much it means to go
--   across, not through every height, scattered in 3D most of it landed up in the air or under the floor, and it crawled on the near grid
--   the height of each is the picker's, see pickNextNode, which takes every place to the height it wants there, so it follows slopes too
-- and always the spot straight toward the goal, in 3D, the fan alone would never line up with it, and the spot it's already headed for, so it doesn't change its mind every pick
-- seed scatters the fan, see fanSeed
-- returns the offsets, and how far the fan's bias has faded in, 0 to 1
local function goalOffsets( state, here, seed )
    local offsets = {}
    for k, offset in ipairs( hopOffsets ) do offsets[k] = offset end

    local toGoal = state.goal - here
    local goalDist = toGoal:Length()
    if goalDist < 1 then return offsets, 0 end
    toGoal:Div( goalDist )

    local near = footholds.Cell * hopCells
    -- bobbing on its springs isn't going anywhere, only how fast it's crossing counts
    local up = state.supportUp or worldUp
    local velocity = state.velocity - up * state.velocity:Dot( up )
    local speed = velocity:Length()
    local range = math.max( speed * lookAheadTime, near * 2 )

    offsets[#offsets + 1] = toGoal * math.min( range, goalDist )
    if state.node then offsets[#offsets + 1] = state.node.pos - here end

    -- with the goal straight up or down, and standing still, there's no way to aim, it scatters all round
    local aim = toGoal - up * toGoal:Dot( up )
    if aim:LengthSqr() > 0.0001 then aim:Normalize() end
    if speed > 1 then aim:Add( velocity / speed ) end
    if aim:LengthSqr() > 0.0001 then aim:Normalize() end
    local bias = math.Clamp( ( speed - strider.Speed ) / ( strider.TopSpeed - strider.Speed ), 0, 1 )

    for i = 1, fanCount do
        local s = seed + i
        local way = Vector( scattered( "glee_strider_x", s ) * 2 - 1, scattered( "glee_strider_y", s ) * 2 - 1, scattered( "glee_strider_z", s ) * 2 - 1 )
        way:Sub( up * way:Dot( up ) )
        way:Mul( Lerp( bias, 2, i / fanCount ) )
        way:Add( aim )
        if way:LengthSqr() < 0.0001 then continue end
        way:Normalize()
        offsets[#offsets + 1] = way * math.max( range * ( 0.75 + scattered( "glee_strider_dist", s ) * 0.5 ), near )

    end
    return offsets, bias

end

--[[------------------------------------
    What it wants
    how high it stands and how wide are preferences, its needs pick them, within what its support and legs allow
--------------------------------------]]

-- flat out, it runs this low, a sprinter's crouch, the same as its gait it comes in with momentum
local runningHeight = legs.MinHeight + 140

-- the height it wants, anywhere
-- looming, as tall as its legs still have room to bend, and lower the more it means to go
-- what the support there can hold is in its score, standing out from a wall works its feet harder, see support's Statics
local function wantedHeight( momentum )
    return Lerp( momentum, legs.ComfortHeight, runningHeight )

end

-- bracing as hard as it can only goes this much of the way to as wide as the legs reach
-- homes at the very edge leave a foot no slack, the moment the body moves the trailing one's overstretched
local maxBrace = 0.6

-- how far out it wants its feet, between its natural stance and as wide as the legs reach
-- bracing, wider the harder gravity levers it off, the weaker its support, or the harder it's about to land, and striding, wider with momentum
local function wantedSpread( ent, plan, spot )
    local natural = legs.NaturalSpread( plan.height )
    local widest = math.max( legs.MaxSpread( ent, plan ), natural )
    -- striding wide never goes past where the legs still bend
    natural = math.min( natural * plan.gait.spread, widest )
    local brace = math.Clamp( math.max( 1 - plan.up.z, 1 - spot.score, spot.brace or 0 ), 0, 1 )
    return Lerp( brace * maxBrace, natural, widest )

end

-- the body at a spot, for the legs to plan their feet around, see legs.Think
-- spot, pos, up, height and score, a node is one, and brace, 0 to 1, how hard it's about to land, see Landing
local function planAt( ent, state, spot )
    local plan = {
        pos = spot.pos,
        up = spot.up,
        height = spot.height,
        velocity = state.velocity,
        gait = legs.Gait( state.momentum ),
    }
    plan.spread = wantedSpread( ent, plan, spot )
    return plan

end

--[[------------------------------------
    Picking where to go
--------------------------------------]]

-- the lattice spot it's standing at, every question about the ground under it asks about this one
-- above the height it'd stand at by choice, it's asked as if it stood there
-- the spot nearest the body, mid bound, was up where the legs barely reach the floor, so it read as no support
-- and its footing, its runway, and every spot it picked from there, all failed at once
-- height, off what's holding it along up, nil when nothing's in reach
local function groundSpot( pos, up, height )
    local above = height and math.max( height - legs.ComfortHeight, 0 ) or 0
    return support.SnapToLattice( pos - up * above )

end

local trResult = {}
local moveTrData = {
    start = Vector( 0, 0, 0 ),
    endpos = Vector( 0, 0, 0 ),
    mins = -moveHull,
    maxs = moveHull,
    mask = MASK_SOLID_BRUSHONLY,
    output = trResult,
}

-- anchoring, it's held there only once its feet there are driven in, see node.anchored
local function spotCost( state, node, anchoring )
    local cost = ( anchoring and not state.onAnchorGround ) and anchorCost or 0
    if state.goal then
        cost = cost + node.pos:Distance( state.goal )
        cost = cost + ( state.visits[support.NodeKey( node.pos )] or 0 ) * revisitCost

    end
    local over = node.height - wantedHeight( state.momentum )
    cost = cost + ( over > 0 and over * heightCost or -over * lowCost )
    cost = cost + math.max( 1 - ( anchoring and node.anchored or node.score ), 0 ) * weakSupportCost
    return cost

end

local settleOffsets = table.Add( { Vector( 0, 0, 0 ) }, hopOffsets )

local rejectedColor = Color( 255, 60, 60 )
local candidateColor = Color( 255, 220, 60 )
local pickedColor = Color( 0, 255, 0 )

-- the last pick's spots, kept for drawBrain to redraw until the next pick replaces them
-- red with why it can't go there, yellow with what it'd cost, green the one it took
local function noteCandidate( candidates, pos, color, text )
    if not candidates then return end
    candidates[#candidates + 1] = { pos = pos, color = color, text = text }

end

-- its planted feet, with exactly the legs in impaled impaled, for support.Assess
local function feetImpaling( feet, impaled )
    local out = {}
    for k, foot in ipairs( feet ) do
        out[k] = { leg = foot.leg, pos = foot.pos, normal = foot.normal, impaled = impaled[foot.leg] or false }

    end
    return out

end

-- the fewest of its feet it has to impale to be held at node, the strongest hold of those breaking ties
-- returns node as they'd hold it, and { [leg] = true }, nil when not even all of them would do
-- a trailing foot can't reach the spot ahead, so it's never part of it, it's never anchored only to be dragged
local function feetToImpale( node, feet )
    local bestHeld, bestImpaled, bestCount
    for mask = 0, bit.lshift( 1, #feet ) - 1 do
        local impaled, count = {}, 0
        for k, foot in ipairs( feet ) do
            if bit.band( mask, bit.lshift( 1, k - 1 ) ) ~= 0 then
                impaled[foot.leg] = true
                count = count + 1

            end
        end

        if bestCount and count > bestCount then continue end

        local held = support.Assess( node, feetImpaling( feet, impaled ) )
        if not support.IsStandable( held ) then continue end
        if bestCount and count == bestCount and held.score <= bestHeld.score then continue end

        bestHeld, bestImpaled, bestCount = held, impaled, count

    end
    return bestHeld, bestImpaled

end

-- a spot is a place, at the height it wants there, as groundSpot is for where it stands
-- too tall, it's taken down, further on was always worth standing taller for, and it ran with its head in the air
-- too low to stand at all, it's taken up, the fan lies flat, so going uphill its places are in the slope
-- low but standable stays, crouching is its choice, see lowCost
-- returns the lattice point to weigh instead of spot, nil to weigh spot, raw is its node
local function placedSpot( raw, spot, momentum )
    if not raw.up or raw.height == math.huge then return end

    local over = raw.height - wantedHeight( momentum )
    if over > footholds.Cell * 0.5 or raw.height < legs.MinHeight then
        return support.SnapToLattice( spot - raw.up * over )

    end
end

local allImpaled = setmetatable( {}, { __index = function() return true end } )

-- the cheapest supported spot around it that it can get to, nil when there's none, or they're still building
-- with no goal, where it is counts too, so it stays put once it's settled
-- candidates, a table to note every spot it weighed in, only when debugging
-- returns the spot as its feet would hold it, and which of them it has to impale for that
local function pickNextNode( ent, state, candidates )
    local myPos = ent:GetPos()
    local here = state.groundSpot
    local feet = legs.Holds( ent, CurTime() )
    -- any planted foot could be impaled by the time it moves, so a spot one anchor makes reachable is one it can pick
    local couldHold = feetImpaling( feet, allImpaled )
    local best, bestCost, bestAnchoring

    local offsets = settleOffsets
    if state.goal then offsets, state.fanBias = goalOffsets( state, here, state.fanSeed or fanSeed() ) end

    -- scattered spots can snap onto the same one
    local weighed = {}
    state.weighedCount = 0
    for _, offset in ipairs( offsets ) do
        local spot = support.SnapToLattice( here + offset )
        local key = support.NodeKey( spot )
        if weighed[key] then continue end
        weighed[key] = true

        local raw = support.GetNode( spot )
        if not raw then continue end

        local moved = placedSpot( raw, spot, state.momentum )
        if moved then
            local movedKey = support.NodeKey( moved )
            local movedNode = not weighed[movedKey] and support.GetNode( moved )
            if movedNode then
                weighed[movedKey] = true
                raw = movedNode

            end
        end
        state.weighedCount = state.weighedCount + 1
        local node = support.Assess( raw, couldHold )

        -- nothing it stands on now holds it there, but its feet would, once they've got there and driven in
        local standable, why = support.IsStandable( node )
        local anchoring = false
        if not standable then
            anchoring = true
            standable, why = support.IsStandable( node, true )

        end
        if not standable then
            noteCandidate( candidates, node.pos, rejectedColor, why )
            continue

        end

        local cost = spotCost( state, node, anchoring )
        if bestCost and cost >= bestCost then
            noteCandidate( candidates, node.pos, candidateColor, string.format( "%d", cost ) )
            continue

        end

        moveTrData.start = myPos
        moveTrData.endpos = node.pos
        util.TraceHull( moveTrData )
        if trResult.Hit then
            noteCandidate( candidates, node.pos, rejectedColor, string.format( "%d, path blocked", cost ) )
            continue

        end

        if best then noteCandidate( candidates, best.pos, candidateColor, string.format( "%d", bestCost ) ) end
        best, bestCost, bestAnchoring = raw, cost, anchoring

    end

    if not best then return end

    -- anchored there, the feet that land there are driven in at the next pick, from there the planted ones hold the next spot up
    if bestAnchoring then
        noteCandidate( candidates, best.pos, pickedColor, string.format( "took %d, anchoring there", bestCost ) )
        return support.Assess( best, feet ), {}

    end

    -- all of them impaled is what it was picked on, so there's always an answer
    local held, impaled = feetToImpale( best, feet )
    noteCandidate( candidates, best.pos, pickedColor, string.format( "took %d, impaling %d", bestCost, table.Count( impaled ) ) )
    return held, impaled

end

--[[------------------------------------
    Scoring ahead
    a spot's support is worked out the first time anything asks about it, and a pick asks about a hundred at once, that hitched
    the next pick is from the spot it's headed for, so on the way there it scores what that pick will ask about, a little each think
    it can't know exactly, it arrives a little off, faster or slower, but most spots still land on the same lattice points
--------------------------------------]]

-- seconds of scoring a think, per strider
local warmBudget = 0.002

-- after a pick, what the next one will weigh, from node, the spot it just took
local function queueWarming( state, node )
    local here = groundSpot( node.pos, node.up, node.height )
    state.warmFrom = here
    state.warming = state.goal and goalOffsets( state, here, state.fanSeed ) or settleOffsets
    state.warmed = 0

end

-- scores the next few of the queued spots, and where each is taken to its height, see placedSpot
local function warmUp( state )
    local offsets = state.warming
    if not offsets then return end

    local giveUpAt = SysTime() + warmBudget
    local i = state.warmed
    while i < #offsets and SysTime() < giveUpAt do
        i = i + 1
        local spot = support.SnapToLattice( state.warmFrom + offsets[i] )
        local raw = support.GetNode( spot )
        local moved = raw and placedSpot( raw, spot, state.momentum )
        if moved then support.GetNode( moved ) end

    end
    state.warmed = i
    if i >= #offsets then state.warming = nil end

end

--[[------------------------------------
    Momentum
    how much it's let itself go, 0 to 1, its speed and its gait both come from it, see legs.Gait
    it isn't a mode, it builds over a couple of seconds while everything's in its favour, and bleeds fast when anything isn't
    firm footing under it, firm footing ahead for as far as it'd take to stop, heading straight, the goal not inside that
    firm is how strongly it's held, any surface, a slope doesn't weaken its footing, it makes stopping harder or easier
    the faster it goes the further ahead it looks, so it never builds more than it has room to stop from
    how angry it is caps it, calm it only ever strides, only angry or hurt does it truly go all out
--------------------------------------]]

local momentumGain = 0.4 -- per second, everything in its favour, about two and a half seconds to the top
local momentumLoss = 1.5 -- per second, toward what it's allowed now
-- the most it builds calm, long strides, never bounding
local calmMomentum = 0.45
-- seconds of its speed it needs, firm and clear ahead, to stop in, on the flat
local stopTime = 0.9
-- how much more room it needs headed straight down, and less headed straight up, where gravity helps it stop
local slopeStop = 1
local minStopScale = 0.3
-- how often it looks down the way ahead, it's a handful of node lookups
local runwayInterval = 0.25

-- 0 to 1, how firm the footing at node is, how strongly it's held there, from barely holding to as well as a floor
-- not which way up faces, an 18 degree slope cut its runway, and a wall never let it build at all
local function firmness( node )
    if not node or not node.up then return 0 end
    return math.Clamp( ( node.score - support.MinScore ) / ( 1 - support.MinScore ), 0, 1 )

end

local function speedAt( momentum )
    return Lerp( momentum, strider.Speed, strider.TopSpeed )

end

-- how far along dir it stays firm, out to range, spot by spot from pos, the spot it's standing at, see groundSpot
local function runwayClear( pos, dir, range )
    local hop = footholds.Cell * hopCells
    for dist = hop, range, hop do
        local node = support.GetNode( support.SnapToLattice( pos + dir * dist ) )
        if not node or not support.IsStandable( node ) or firmness( node ) < 0.5 then return dist - hop end

    end
    return range

end

-- moves state.momentum toward what everything around it allows
-- standing is the support where it is
-- its feet already hold its speed back, see sv_striderbody.lua, counting them here too was a loop
-- careful steps couldn't keep up, so it stayed careful, until it crept past and leapt to the top
local function updateMomentum( ent, state, standing, dt )
    local momentum = state.momentum or 0
    -- only how fast it's going across its support, bounding, most of what's along up is it pushing off and coming back down
    -- flattened to the world instead, going up a wall read as standing still
    local up = state.supportUp
    local velocity = state.velocity - up * state.velocity:Dot( up )
    local speed = velocity:Length()
    local node = state.node
    local why = state.momentumWhy or {}
    state.momentumWhy = why

    local favour = 0
    if node and speed > 1 then
        local myPos = ent:GetPos()
        local dir = velocity / speed
        -- a little past the speed it's at, or it could never have room to build
        -- downhill gravity's with it, it needs more room, uphill it needs less
        local downhill = dir:Dot( physenv.GetGravity():GetNormalized() )
        local stopScale = math.max( 1 + downhill * slopeStop, minStopScale )
        local stopDist = speedAt( math.min( momentum + 0.15, 1 ) ) * stopTime * stopScale

        local now = CurTime()
        if now >= ( state.nextRunway or 0 ) then
            state.nextRunway = now + runwayInterval
            state.runway = runwayClear( state.groundSpot, dir, stopDist )

        end

        local toNode = node.pos - myPos
        toNode:Sub( up * toNode:Dot( up ) )
        toNode:Normalize()

        why.footing = firmness( standing )
        why.runway = math.Clamp( ( state.runway or 0 ) / stopDist, 0, 1 )
        why.straight = math.Clamp( ( dir:Dot( toNode ) - 0.5 ) / 0.5, 0, 1 )
        why.goal = state.goal and math.Clamp( myPos:Distance( state.goal ) / stopDist - 1, 0, 1 ) or 1
        favour = why.footing * why.runway * why.straight * why.goal

    else
        table.Empty( why )

    end

    local allowed = favour * Lerp( state.urgency or 0, calmMomentum, 1 )
    if allowed > momentum then
        momentum = math.min( allowed, momentum + momentumGain * dt )

    else
        momentum = math.max( allowed, momentum - momentumLoss * dt )

    end
    state.momentum = momentum

end

--[[------------------------------------
    Thinking
--------------------------------------]]

--[[---
    strider.Setup
    @desc Gives a glee_strider its brain and legs, call once from its Initialize.
    @param ent Entity
---]]
function strider.Setup( ent )
    ent.glee_StriderState = {
        visits = {}, -- [nodeKey] = times it's headed there
        velocity = Vector( 0, 0, 0 ),
        momentum = 0, -- see Momentum
        urgency = 0, -- see strider.SetUrgency
        held = 0, -- how many feet are holding it up, see body.Held
        supportUp = Vector( 0, 0, 1 ), -- the way what's holding it pushes, as of the last think
    }
    legs.Setup( ent )

end

--[[---
    strider.SetGoal
    @desc Where it walks to, nil to stay put, it stands over it at whatever height it wants.
    @param ent Entity
    @param pos Vector or nil, on a surface
    @param up Vector, that surface's normal, needed with pos
---]]
function strider.SetGoal( ent, pos, up )
    local state = ent.glee_StriderState
    state.goal = pos
    state.goalUp = pos and up or nil
    state.node = nil
    state.warming = nil -- aimed at the old goal
    table.Empty( state.visits )

end

--[[---
    strider.SetUrgency
    @desc How angry or hurt it is, how far it lets its momentum build, see the Momentum block.
    @param ent Entity
    @param urgency number, 0 calm, it only strides, to 1, it goes all out wherever the going allows
---]]
function strider.SetUrgency( ent, urgency )
    ent.glee_StriderState.urgency = math.Clamp( urgency, 0, 1 )

end

--[[---
    strider.SetAim
    @desc What it faces, and pitches towards, nil to face the way it's moving.
    @param ent Entity
    @param pos Vector or nil
---]]
function strider.SetAim( ent, pos )
    ent.glee_StriderState.aimPos = pos

end

-- standing over the goal, close across its surface, and no further out from it than the legs hold the body
-- across, so standing tall over it counts, and the reach, so standing under a ceiling goal doesn't
-- only for arriving, a path cost from it gives no reason to close in on a wall goal, which it has to, to climb
local function reachedGoal( state, pos )
    local offset = pos - state.goal
    local out = offset:Dot( state.goalUp )
    if out < -goalReachedDist or out > legs.MaxHeight + goalReachedDist then return false end

    offset:Sub( state.goalUp * out )
    return offset:Length() < goalReachedDist

end

--[[------------------------------------
    Landing
    in the air it can't steer, so where it comes down is already decided, the arc says where
    the feet go there, not to the next spot, and land as the body does, all of them at once
    the harder it's coming down, the wider it reaches, arms out, and the deeper it crouches, ready to take it
    the springs do the catching, see sv_striderbody.lua
--------------------------------------]]

-- how far ahead along the arc it looks, and how finely
local arcTime = 2
local arcStep = 0.1
-- coming down this fast into the surface, it braces as wide as it can, and crouches as deep
local hardLanding = 500
-- the deepest it crouches for a landing
local crouchHeight = legs.MinHeight + 60
-- the soonest and latest a step reaching for the landing lands
local minReachTime = 0.15
local maxReachTime = legs.StepDuration * 1.5

local arcTrResult = {}
local arcTrData = {
    start = Vector( 0, 0, 0 ),
    endpos = Vector( 0, 0, 0 ),
    mask = MASK_SOLID_BRUSHONLY,
    output = arcTrResult,
}

-- where it comes down, the arc of the body, traced at the height the legs catch it, under it
-- takes off at height off what held it, it catches about where it left, never higher than it'd stand by choice
-- returns { pos, up, height, time, brace }, the body when it's caught, nil when the arc meets nothing it could land on
-- the arc doesn't change in the air, so once a flight is enough
local function predictTouchdown( myPos, velocity, height, now )
    local gravity = physenv.GetGravity()
    local catch = math.min( legs.ComfortHeight, ( height or legs.ComfortHeight ) - 10 )
    local reachDown = gravity:GetNormalized() * catch

    local from = myPos + reachDown
    for t = arcStep, arcTime, arcStep do
        local to = myPos + velocity * t + gravity * ( 0.5 * t * t ) + reachDown
        arcTrData.start = from
        arcTrData.endpos = to
        util.TraceLine( arcTrData )
        if arcTrResult.Hit and not arcTrResult.StartSolid then
            local hitTime = t - arcStep * ( 1 - arcTrResult.Fraction )
            local normal = arcTrResult.HitNormal
            local into = -( velocity + gravity * hitTime ):Dot( normal )
            return {
                pos = arcTrResult.HitPos - reachDown,
                up = normal,
                height = catch,
                time = now + hitTime,
                brace = math.Clamp( into / hardLanding, 0, 1 ),
            }

        end
        from = to

    end
end

-- the body coming down at touchdown, for the legs, the feet reach for it, all at once, landing as it does
local function landingPlan( ent, state, touchdown, now )
    local plan = planAt( ent, state, { pos = touchdown.pos, up = touchdown.up, height = touchdown.height, score = 1, brace = touchdown.brace } )
    plan.landing = true
    local gait = plan.gait
    gait.stepDuration = math.Clamp( touchdown.time - now, minReachTime, maxReachTime )
    gait.together = #legs.Defs
    gait.spacing = 0
    return plan

end

-- how crouched it shows, braced for the landing, see StandHeight
local function landingCrouch( touchdown )
    return Lerp( touchdown.brace, touchdown.height, crouchHeight )

end

local white = Color( 255, 255, 255, 40 )
local cyan = Color( 0, 255, 255 )
local grey = Color( 140, 140, 140 )
local orange = Color( 255, 150, 0 )

-- the body, where it's headed and why, the goal, and how high it is against how high it wants to be
local function drawBrain( ent, state, standing, height, duration )
    local myPos = ent:GetPos()
    local mins, maxs = ent:GetCollisionBounds()
    debugoverlay.BoxAngles( myPos, mins, maxs, ent:GetAngles(), duration, white )
    debugoverlay.Axis( myPos, ent:GetAngles(), 40, duration, true )

    -- one stack of lines above the body, each its own line, so they never overlap however it's turned
    local textPos = myPos + Vector( 0, 0, 90 )
    local standingText = standing and string.format( "score %.2f", standing.score ) or "no support built yet"
    debugoverlay.EntityTextAtPosition( textPos, 0, string.format( "height %d, standing %s", height, standingText ), duration )

    local velocity = state.velocity
    local across = Vector( velocity.x, velocity.y, 0 ):Length()
    local carried = state.wantedSpeed and string.format( "feet carry it at %d", state.wantedSpeed ) or "in the air"
    debugoverlay.EntityTextAtPosition( textPos, 1, string.format( "speed %d across, %d up, %s, held by %d", across, velocity.z, carried, state.held ), duration )

    -- what's letting it build momentum, and what's holding it back, each 0 to 1, they multiply
    local why = state.momentumWhy or {}
    debugoverlay.EntityTextAtPosition( textPos, 2, string.format( "momentum %.2f of %.2f, urgency %.2f", state.momentum or 0, Lerp( state.urgency or 0, calmMomentum, 1 ), state.urgency or 0 ), duration )
    debugoverlay.EntityTextAtPosition( textPos, 3, string.format( "footing %.2f runway %.2f straight %.2f goal %.2f",
        why.footing or 0, why.runway or 0, why.straight or 0, why.goal or 0 ), duration )

    -- how much the fan's leaning on where it's going, 0 scattered all round, and how many spots the last pick weighed, built ones
    debugoverlay.EntityTextAtPosition( textPos, 4, string.format( "fan bias %.2f, weighed %d", state.fanBias or 0, state.weighedCount or 0 ), duration )

    local node = state.node
    if node then
        debugoverlay.Line( myPos, node.pos, duration, cyan, true )
        debugoverlay.Line( node.pos, node.pos - node.up * node.height, duration, grey, true )
        debugoverlay.Text( node.pos + Vector( 0, 0, 40 ), string.format( "next, height %d, wants %d, score %.2f", node.height, wantedHeight( state.momentum ), node.score ), duration, false )

    end

    for _, candidate in ipairs( state.candidates or {} ) do
        debugoverlay.Cross( candidate.pos, 6, duration, candidate.color, true )
        debugoverlay.Text( candidate.pos, candidate.text, duration, false )

    end

    if state.goal then
        debugoverlay.Sphere( state.goal, 24, duration, cyan, true )
        debugoverlay.Line( myPos, state.goal, duration, grey, true )

    end

    -- in the air, where it'll be caught, and how hard
    local touchdown = state.touchdown
    if touchdown then
        debugoverlay.Line( myPos, touchdown.pos, duration, orange, true )
        debugoverlay.Cross( touchdown.pos, 20, duration, orange, true )
        debugoverlay.Text( touchdown.pos, string.format( "touchdown in %.2f, brace %.2f", touchdown.time - CurTime(), touchdown.brace ), duration, false )

    end
end

--[[---
    strider.Think
    @desc One think, picks its next spot when it's reached the last, moves the body, then the legs.
    @param ent Entity
---]]
function strider.Think( ent )
    local state = ent.glee_StriderState
    -- one spawned before an autorefresh has none yet
    state.momentum = state.momentum or 0
    state.supportUp = state.supportUp or worldUp
    local dt = strider.ThinkInterval
    local myPos = ent:GetPos()
    local now = CurTime()
    state.held = body.Held( ent, now )

    -- how high it is, and over which spot, along the last think's up, what holds it only turns a little in one
    local measured = support.MeasureHeight( myPos, state.supportUp )
    state.groundSpot = groundSpot( myPos, state.supportUp, measured )

    -- in the air, where it comes down, once a flight, and again if it's still up well past then
    if state.held > 0 then
        state.touchdown = nil

    elseif now >= ( state.nextTouchdown or 0 ) and ( not state.touchdown or now > state.touchdown.time + arcStep * 2 ) then
        state.touchdown = predictTouchdown( myPos, state.velocity, measured, now )
        -- an arc that meets nothing, it's still falling, it looks again, but not every think
        state.nextTouchdown = now + 0.25

    end

    -- keeps the footholds ahead of it building, before it needs them
    -- and as far as it looks ahead at speed
    footholds.Request( myPos, support.MaxReach + math.max( footholds.Cell * hopCells * 2, state.velocity:Length() * lookAheadTime + footholds.Cell * hopCells ) )

    local goal = state.goal
    if goal and reachedGoal( state, myPos ) then
        strider.SetGoal( ent, nil )
        goal = nil

    end

    local node = state.node
    -- at speed it covers more than arrivedDist a think, it could pass clean through and turn round for it
    local arriveWithin = math.max( arrivedDist, state.velocity:Length() * dt * 1.5 )
    local arrived = not node or myPos:Distance( node.pos ) < arriveWithin
    -- mid bound, flying over it counts, it can't steer up there, it'd only come down and turn back for it
    if not arrived and state.held == 0 then
        local toNode = node.pos - myPos
        toNode:Sub( node.up * toNode:Dot( node.up ) )
        arrived = toNode:Length() < arriveWithin

    end
    local settling = not goal and now >= ( state.nextSettle or 0 )
    if arrived and ( goal or settling ) then
        if settling then state.nextSettle = now + settleInterval end
        state.candidates = strider.Debugging:GetBool() and {} or nil
        local impaled
        node, impaled = pickNextNode( ent, state, state.candidates )
        state.node = node
        -- where it set off for it from, the springs hold it to the line between, see body.Move
        state.nodeFrom = myPos
        legs.WantImpaled( ent, impaled or {} )
        if node and goal then
            local key = support.NodeKey( node.pos )
            state.visits[key] = ( state.visits[key] or 0 ) + 1

        end

        state.fanSeed = fanSeed()
        if node then queueWarming( state, node ) end

    else
        -- not on a think that already picked, that's the hitch it's spreading out
        warmUp( state )

    end

    -- a spot only impaled feet hold it at, it waits until they're in
    -- one of them lifting instead won't be holding it there at all, so it picks again
    local waiting = false
    if node then
        for leg in pairs( legs.WantedImpaled( ent ) ) do
            if legs.IsImpaled( ent, leg ) then continue end
            if legs.IsDangling( ent, leg ) or legs.IsStepping( ent, leg, now ) then
                node, waiting = nil, false
                state.node = nil
                break

            end
            waiting = true

        end
    end

    -- the support it's standing on, and its real height, not the height of the spot
    local standingNode = support.GetNode( state.groundSpot )
    local feetNow = legs.Holds( ent, now )
    local standing = standingNode and support.Assess( standingNode, feetNow )
    -- where the world alone wouldn't hold it, only anchored feet, it's already on the wall, see anchorCost
    state.onAnchorGround = standingNode ~= nil and not support.IsStandable( standingNode ) and support.IsStandable( standingNode, true )
    local supportUp = standing and standing.up or worldUp
    state.supportUp = supportUp
    local height = math.min( measured or legs.MaxHeight, legs.MaxHeight )
    local touchdown = state.touchdown
    -- in the air, it shows how crouched it'll catch itself, before it does
    local shownHeight = touchdown and landingCrouch( touchdown ) or height
    if math.abs( ent:GetStandHeight() - shownHeight ) > 2 then
        ent:SetStandHeight( shownHeight )

    end

    -- the feet go where it's headed, not where it is, in the air that's where it comes down
    local plan
    if touchdown then
        plan = landingPlan( ent, state, touchdown, now )

    elseif node then
        plan = planAt( ent, state, node )

    else
        plan = planAt( ent, state, { pos = myPos, up = supportUp, height = height, score = standing and standing.score or 1 } )

    end

    -- how quick it really is, its springs bounce from it, not from how much it means to go
    -- only past the fastest it ever goes calm, calm it strides, it never bounds
    -- and only as much as gravity presses it into its support, a bound off a wall is a fall, off a ceiling worse
    local velocity = state.velocity
    local speedAcross = ( velocity - supportUp * velocity:Dot( supportUp ) ):Length()
    local calmTop = speedAt( calmMomentum )
    local pressedIn = math.max( -supportUp:Dot( physenv.GetGravity():GetNormalized() ), 0 )
    body.Move( ent, state, {
        up = supportUp,
        gait = plan.gait,
        drive = speedAt( state.momentum ),
        bounce = math.Clamp( ( speedAcross - calmTop ) / ( strider.TopSpeed - calmTop ), 0, 1 ) * pressedIn,
        dt = dt,
        waiting = waiting,
    } )
    updateMomentum( ent, state, standing, dt )
    legs.Think( ent, plan )

    if strider.Debugging:GetBool() then
        -- one think and a hair, drawn for two, every label left a ghost a step behind as it moved
        drawBrain( ent, state, standing, height, dt * 1.05 )
        if standingNode then support.DrawHold( standingNode, feetNow, dt * 1.05 ) end

    end

    if footholds.Debugging:GetBool() and CurTime() > ( state.nextFootholdDraw or 0 ) then
        state.nextFootholdDraw = CurTime() + 1
        footholds.DebugDraw( myPos, support.MaxReach, 1 )

    end
end

--[[------------------------------------
    Testing
--------------------------------------]]

concommand.Add( "glee_test_strider", function( ply )
    if not IsValid( ply ) or not ply:IsAdmin() then return end
    local ent = ents.Create( "glee_strider" )
    if not IsValid( ent ) then return end

    local tr = ply:GetEyeTrace()
    ent:SetPos( tr.HitPos + tr.HitNormal * strider.SpawnHeight )
    ent:SetAngles( Angle( 0, ply:EyeAngles().y, 0 ) )
    ent:Spawn()

end )

-- glee_strider_goto 1, to send them there angry
concommand.Add( "glee_strider_goto", function( ply, _, args )
    if not IsValid( ply ) or not ply:IsAdmin() then return end
    local tr = ply:GetEyeTrace()
    local urgency = tonumber( args[1] ) or 0
    for _, ent in ipairs( ents.FindByClass( "glee_strider" ) ) do
        strider.SetGoal( ent, tr.HitPos, tr.HitNormal )
        strider.SetAim( ent, tr.HitPos )
        strider.SetUrgency( ent, urgency )

    end
end )
