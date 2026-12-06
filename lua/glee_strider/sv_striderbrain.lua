terminator_Extras = terminator_Extras or {}

-- the strider's brain, for now just a walker, it heads for a goal through spots its legs can hold it at
-- every few hops it looks at the lattice points around it, and takes the cheapest one that's supported
-- greedy, so a deep enough dead end traps it, that's what the A* layer will be for
-- how high it stands is which spot it picks, its support caps it, what it needs picks within that
-- its support is the world's footholds plus its own feet, an impaled one lets it reach spots the world alone wouldn't hold it at
-- it picks as if any planted foot could be impaled, then impales only the fewest the spot it took needs, and waits for them
-- with no goal it still settles, onto the best height around it
--
-- glee_test_strider spawns one where you're looking, glee_strider_goto sends every strider there
local strider = terminator_Extras.glee_Strider or {}
terminator_Extras.glee_Strider = strider

local support = terminator_Extras.glee_StriderSupport
local legs = terminator_Extras.glee_StriderLegs
local footholds = terminator_Extras.glee_StriderFootholds

strider.Debugging = CreateConVar( "huntersglee_debug_strider", "0", { FCVAR_NONE }, "Draw the strider's body, legs and goal?" )

strider.ThinkInterval = 0.05

strider.Speed = 200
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
local heightCost = 1 -- per unit off the height it wants there
-- at score 0, nothing at a full score, nor past it
-- impaled feet hold past 1, rewarding that paid it to stay by them, and they never had a reason to step
local weakSupportCost = 400
local revisitCost = 250 -- per time it's already been there, so it wanders out of shallow dead ends

-- the body stays upright, facing forward, it only tilts a little
local supportLean = 0.2 -- of the way to its support's up
local maxAimPitch = 12 -- degrees, nose up or down towards what it's aiming at
local turnSpeed = 3
-- how fast its velocity eases onto the next spot's, per second, so the path between lattice spots curves
local moveEase = 4

-- clearance for the body moving between spots, under the support check's, so it fits through what that passed
local moveHull = Vector( 40, 40, 30 )

local worldUp = Vector( 0, 0, 1 )

-- every distance out to hopCells, not just the furthest
-- a wall holds it in a band ~100 deep, hops of only 3 cells could step clean over it
local hopOffsets = {}
for cells = 1, hopCells do
    local hop = footholds.Cell * cells
    for x = -1, 1 do
        for y = -1, 1 do
            for z = -1, 1 do
                if x == 0 and y == 0 and z == 0 then continue end
                hopOffsets[#hopOffsets + 1] = Vector( x * hop, y * hop, z * hop )

            end
        end
    end
end

--[[------------------------------------
    What it wants
    how high it stands and how wide are preferences, its needs pick them, within what its support and legs allow
--------------------------------------]]

-- the height it wants at a spot, within what the support there can hold
-- looming, as tall as it's held, but only so tall its legs still have room to bend
local function wantedHeight( node )
    return math.min( node.maxHeight, legs.ComfortHeight )

end

-- bracing as hard as it can only goes this much of the way to as wide as the legs reach
-- homes at the very edge leave a foot no slack, the moment the body moves the trailing one's overstretched
local maxBrace = 0.6

-- how far out it wants its feet, between its natural stance and as wide as the legs reach
-- for now the only need is bracing, wider the harder gravity levers it off, or the weaker its support
local function wantedSpread( ent, plan, score )
    local natural = legs.NaturalSpread( plan.height )
    local widest = math.max( legs.MaxSpread( ent, plan ), natural )
    local brace = math.Clamp( math.max( 1 - plan.up.z, 1 - score ), 0, 1 )
    return Lerp( brace * maxBrace, natural, widest )

end

-- the body at pos, for the legs to plan their feet around, see legs.Think
local function planAt( ent, pos, up, height, score )
    local plan = { pos = pos, up = up, height = height }
    plan.spread = wantedSpread( ent, plan, score )
    return plan

end

--[[------------------------------------
    Picking where to go
--------------------------------------]]

local trResult = {}
local moveTrData = {
    start = Vector( 0, 0, 0 ),
    endpos = Vector( 0, 0, 0 ),
    mins = -moveHull,
    maxs = moveHull,
    mask = MASK_SOLID_BRUSHONLY,
    output = trResult,
}

local function spotCost( state, node )
    local cost = 0
    if state.goal then
        cost = cost + node.pos:Distance( state.goal )
        cost = cost + ( state.visits[support.NodeKey( node.pos )] or 0 ) * revisitCost

    end
    cost = cost + math.abs( node.height - wantedHeight( node ) ) * heightCost
    cost = cost + math.max( 1 - node.score, 0 ) * weakSupportCost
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

local allImpaled = setmetatable( {}, { __index = function() return true end } )

-- the cheapest supported spot around it that it can get to, nil when there's none, or they're still building
-- with no goal, where it is counts too, so it stays put once it's settled
-- candidates, a table to note every spot it weighed in, only when debugging
-- returns the spot as its feet would hold it, and which of them it has to impale for that
local function pickNextNode( ent, state, candidates )
    local myPos = ent:GetPos()
    local here = support.SnapToLattice( myPos )
    local feet = legs.Holds( ent, CurTime() )
    -- any planted foot could be impaled by the time it moves, so a spot one anchor makes reachable is one it can pick
    local couldHold = feetImpaling( feet, allImpaled )
    local best, bestCost

    for _, offset in ipairs( state.goal and hopOffsets or settleOffsets ) do
        local raw = support.GetNode( here + offset )
        if not raw then continue end
        local node = support.Assess( raw, couldHold )

        local standable, why = support.IsStandable( node )
        if not standable then
            noteCandidate( candidates, node.pos, rejectedColor, why )
            continue

        end

        local cost = spotCost( state, node )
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
        best, bestCost = raw, cost

    end

    if not best then return end

    -- all of them impaled is what it was picked on, so there's always an answer
    local held, impaled = feetToImpale( best, feet )
    noteCandidate( candidates, best.pos, pickedColor, string.format( "took %d, impaling %d", bestCost, table.Count( impaled ) ) )
    return held, impaled

end

--[[------------------------------------
    Moving the body
--------------------------------------]]

-- faces what it's aiming at, or the way it's moving, upright but for a little lean and pitch
local function steerBody( ent, state, moveDir, supportUp, dt )
    local myAng = ent:GetAngles()
    local facing = state.aimPos and state.aimPos - ent:GetPos() or moveDir
    local flat = Vector( facing.x, facing.y, 0 )
    local yaw = flat:LengthSqr() > 1 and flat:Angle().y or myAng.y

    local up = worldUp * ( 1 - supportLean ) + supportUp * supportLean
    up:Normalize()
    local forward = Angle( 0, yaw, 0 ):Forward()
    forward:Sub( up * forward:Dot( up ) )
    forward:Normalize()

    local wanted = forward:AngleEx( up )
    if state.aimPos then
        wanted.p = wanted.p + math.Clamp( math.NormalizeAngle( facing:Angle().p ), -maxAimPitch, maxAimPitch )

    end

    -- turning swings the hips off the planted feet, they drag on it
    local yawLeft = math.NormalizeAngle( wanted.y - myAng.y )
    local turnFactor = math.abs( yawLeft ) > 1 and legs.TurnFactor( ent, yawLeft > 0 and 1 or -1 ) or 1
    ent:SetAngles( LerpAngle( math.min( dt * turnSpeed * turnFactor, 1 ), myAng, wanted ) )

end

-- the spots are on a 35 unit lattice, eased velocity keeps that grid out of how it moves
-- waiting, it holds still where it is
local function moveBody( ent, state, supportUp, dt, waiting )
    local node = state.node
    local wanted = Vector( 0, 0, 0 )
    if node and not waiting then
        local toNode = node.pos - ent:GetPos()
        local dist = toNode:Length()
        local dir = toNode / math.max( dist, 0.001 )
        local speed = strider.Speed * legs.SpeedFactor( ent, dir )
        wanted = dir * math.min( speed, dist / dt )

    end

    -- one spawned before an autorefresh has no velocity yet
    local velocity = LerpVector( 1 - math.exp( -dt * moveEase ), state.velocity or wanted, wanted )
    state.velocity = velocity
    ent:SetLocalVelocity( velocity )
    steerBody( ent, state, velocity, supportUp, dt )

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
    table.Empty( state.visits )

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

local white = Color( 255, 255, 255, 40 )
local cyan = Color( 0, 255, 255 )
local grey = Color( 140, 140, 140 )

-- the body, where it's headed and why, the goal, and how high it is against how high it wants to be
local function drawBrain( ent, state, standing, height, duration )
    local myPos = ent:GetPos()
    local mins, maxs = ent:GetCollisionBounds()
    debugoverlay.BoxAngles( myPos, mins, maxs, ent:GetAngles(), duration, white )
    debugoverlay.Axis( myPos, ent:GetAngles(), 40, duration, true )

    local standingText = standing and string.format( "max %d, score %.2f", standing.maxHeight or 0, standing.score ) or "no support built yet"
    debugoverlay.Text( myPos + Vector( 0, 0, 70 ), string.format( "height %d, %s", height, standingText ), duration, false )

    local node = state.node
    if node then
        debugoverlay.Line( myPos, node.pos, duration, cyan, true )
        debugoverlay.Line( node.pos, node.pos - node.up * node.height, duration, grey, true )
        debugoverlay.Text( node.pos + Vector( 0, 0, 40 ), string.format( "next, height %d of max %d, wants %d, score %.2f", node.height, node.maxHeight, wantedHeight( node ), node.score ), duration, false )

    end

    for _, candidate in ipairs( state.candidates or {} ) do
        debugoverlay.Cross( candidate.pos, 6, duration, candidate.color, true )
        debugoverlay.Text( candidate.pos, candidate.text, duration, false )

    end

    if state.goal then
        debugoverlay.Sphere( state.goal, 24, duration, cyan, true )
        debugoverlay.Line( myPos, state.goal, duration, grey, true )

    end
end

--[[---
    strider.Think
    @desc One think, picks its next spot when it's reached the last, moves the body, then the legs.
    @param ent Entity
---]]
function strider.Think( ent )
    local state = ent.glee_StriderState
    local dt = strider.ThinkInterval
    local myPos = ent:GetPos()

    -- keeps the footholds ahead of it building, before it needs them
    footholds.Request( myPos, support.MaxReach + footholds.Cell * hopCells * 2 )

    local goal = state.goal
    if goal and reachedGoal( state, myPos ) then
        strider.SetGoal( ent, nil )
        goal = nil

    end

    local now = CurTime()
    local node = state.node
    local arrived = not node or myPos:Distance( node.pos ) < arrivedDist
    local settling = not goal and now >= ( state.nextSettle or 0 )
    if arrived and ( goal or settling ) then
        if settling then state.nextSettle = now + settleInterval end
        state.candidates = strider.Debugging:GetBool() and {} or nil
        local impaled
        node, impaled = pickNextNode( ent, state, state.candidates )
        state.node = node
        legs.WantImpaled( ent, impaled or {} )
        if node and goal then
            local key = support.NodeKey( node.pos )
            state.visits[key] = ( state.visits[key] or 0 ) + 1

        end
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

    -- where it stands now, the real height, not the height of the lattice spot it's nearest
    local standingNode = support.GetNode( support.SnapToLattice( myPos ) )
    local feetNow = legs.Holds( ent, now )
    local standing = standingNode and support.Assess( standingNode, feetNow )
    local supportUp = standing and standing.up or worldUp
    local height = math.min( support.MeasureHeight( myPos, supportUp ) or legs.MaxHeight, legs.MaxHeight )
    if math.abs( ent:GetStandHeight() - height ) > 2 then
        ent:SetStandHeight( height )

    end

    moveBody( ent, state, supportUp, dt, waiting )

    -- the feet go where it's headed, not where it is
    local plan
    if node then
        plan = planAt( ent, node.pos, node.up, node.height, node.score )

    else
        plan = planAt( ent, myPos, supportUp, height, standing and standing.score or 1 )

    end
    legs.Think( ent, plan )

    if strider.Debugging:GetBool() then
        drawBrain( ent, state, standing, height, dt * 2 )
        if standingNode then support.DrawHold( standingNode, feetNow, dt * 2 ) end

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

concommand.Add( "glee_strider_goto", function( ply )
    if not IsValid( ply ) or not ply:IsAdmin() then return end
    local tr = ply:GetEyeTrace()
    for _, ent in ipairs( ents.FindByClass( "glee_strider" ) ) do
        strider.SetGoal( ent, tr.HitPos, tr.HitNormal )
        strider.SetAim( ent, tr.HitPos )

    end
end )
