-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
-- the strider's gait, when each foot steps, and where it lands
-- feet are placed for where the body is about to be, not where it was
-- each leg's home is worked out at the spot the brain is heading to, and a foot that wouldn't hold it there steps first
-- it lands on a foothold, the same ones support was scored from, then a live trace lands it on props too
--
-- legs.Setup( ent ) once, legs.Think( ent, plan ) every think
-- the plan is where the body's about to be, its blocks build up to Think, at the bottom
local legs = terminator_Extras.glee_StriderLegs

local footholds = terminator_Extras.glee_StriderFootholds
local support = terminator_Extras.glee_StriderSupport

legs.Debugging = CreateConVar( "huntersglee_debug_striderlegs", "0", { FCVAR_NONE }, "Draw the strider's legs, where they want to be, why they did or didn't step, and where they looked?" )

-- while debugging, what each leg did this think, drawn at the end of it
-- [leg] = { why = string, need = number or nil, search = { { spot, blockedAt or chosen } }, retargetFrom = Vector or nil }
local seen

-- how far a planted foot can be from its home before it steps
local stepDistance = 120
-- one step starts this long after the last at the soonest, unless it's urgent
local stepSpacing = legs.StepDuration * 0.3
-- a foot that found nowhere to go waits this long before it looks again
local retryDelay = 0.3
-- a step that isn't urgent has to bring the foot at least this much nearer its home
local minStepGain = stepDistance * 0.5

local worldUp = Vector( 0, 0, 1 )

--[[------------------------------------
    The body at a plan
    the hips ride the body, which stays upright, facing where it aims
    the homes sit on its support, which can be a wall
    both are worked out here, in the same place, so a leg's home is always measured from its own hip
--------------------------------------]]

local function hipPos( ent, def )
    return ent:LocalToWorld( def.hip )

end

-- where this leg's hip will be with the body at the plan, the body only moves, it doesn't turn to its support
local function plannedHip( ent, def, plan )
    local hip = hipPos( ent, def )
    hip:Sub( ent:GetPos() )
    hip:Add( plan.pos )
    return hip

end

-- how far above the support's surface hip is, along up, with the body at the plan
local function hipDepth( hip, plan )
    local surface = plan.pos - plan.up * plan.height
    return ( hip - surface ):Dot( plan.up )

end

-- the stance's frame at a plan, up is the support's, forward is the body's yaw flattened across it
-- the stance turns with the body, so turning around on a wall is hard work, the legs have to rearrange
-- the head's pitch never counts, facing away from a wall it was all that was left, and it put the hind up the wall
-- facing straight into or away from a wall, there's no yaw left once it's flattened, so forward is up the wall
local function legFrame( ent, up )
    local forward = Angle( 0, ent:GetAngles().y, 0 ):Forward()
    forward:Sub( up * forward:Dot( up ) )
    if forward:LengthSqr() < 0.04 then
        forward = worldUp - up * up.z

    end
    forward:Normalize()
    return forward, up:Cross( forward )

end

--[[------------------------------------
    Stance
    how wide the feet can go, the brain picks a spread between these
--------------------------------------]]

--[[---
    legs.NaturalSpread
    @desc How far out the feet sit at this height with nothing asking for more, the lower, the wider, as LVS's strider stands.
    @param height number
    @return number, times each leg's stance
---]]
function legs.NaturalSpread( height )
    return 1 + math.Clamp( ( legs.StandingTall - height ) / legs.StandingTall, 0, 1 ) * 0.6

end

-- standing as tall as the legs reach leaves them straight, any move overstretches one, and every step is a reaction
-- a leg at this much of its reach has room to bend, either way
local bendRoom = 0.82

-- the tallest it stands on a flat floor, natural stance, every leg still bent to bendRoom
legs.ComfortHeight = legs.MinHeight
for height = legs.MaxHeight, legs.MinHeight, -5 do
    local bent = true
    for _, def in ipairs( legs.Defs ) do
        local below = height + def.hip.z
        local across = def.stance:Length() * legs.NaturalSpread( height )
        if math.sqrt( below * below + across * across ) > def.reach * bendRoom then
            bent = false
            break

        end
    end
    if bent then
        legs.ComfortHeight = height
        break

    end
end


--[[---
    legs.MaxSpread
    @desc The widest the feet can spread with the body at this plan, every leg still bent to bendRoom, from its own hip.
    @param ent Entity
    @param plan table, pos, up and height, see legs.Think
    @return number, times each leg's stance, 0 when a hip's too high for its foot to reach the surface at all
---]]
function legs.MaxSpread( ent, plan )
    local widest = math.huge
    for _, def in ipairs( legs.Defs ) do
        local depth = hipDepth( plannedHip( ent, def, plan ), plan )
        local across = math.sqrt( math.max( ( def.reach * bendRoom ) ^ 2 - depth * depth, 0 ) )
        widest = math.min( widest, across / def.stance:Length() )

    end
    return widest

end

--[[------------------------------------
    Homes
--------------------------------------]]

local homeTrResult = {}
local homeTrData = {
    start = Vector( 0, 0, 0 ),
    endpos = Vector( 0, 0, 0 ),
    mask = MASK_SOLID_BRUSHONLY,
    output = homeTrResult,
}

-- where a foot would rest with the body at the plan, out by its stance, on whatever real surface the leg meets reaching there
-- the plane across up only exists on a flat floor or wall, at a corner it's imaginary, and a home on it can float in the air or sit inside the wall
local function homePos( ent, def, plan )
    local forward, left = legFrame( ent, plan.up )
    local hip = plannedHip( ent, def, plan )
    local home = hip - plan.up * hipDepth( hip, plan )
    home:Add( forward * ( def.stance.x * plan.spread ) )
    home:Add( left * ( def.stance.y * plan.spread ) )

    local toHome = home - hip
    toHome:Normalize()
    homeTrData.start = hip
    homeTrData.endpos = hip + toHome * def.reach
    util.TraceLine( homeTrData )
    if homeTrResult.Hit and not homeTrResult.StartSolid then return homeTrResult.HitPos end
    return home

end

--[[------------------------------------
    Picking footholds
--------------------------------------]]

local gathered = {}

-- while debugging, the leg being searched for logs each foothold it tried here, see Debugging
local searchLog

-- the cheapest this many are traced to, a window's frames can block a lot of a wall, the floor below has to stay in reach
local maxTries = 16

local trResult = {}
local trData = {
    start = Vector( 0, 0, 0 ),
    endpos = Vector( 0, 0, 0 ),
    output = trResult,
}

-- the hind hurts to put above its hip, it only goes up when nothing else will do
-- cost per its reach above the hip, against the distance from home it's weighed with
local upPain = { left = 0, right = 0, hind = 500 }

-- what a foot costs on spot, for this leg with the body at the plan
-- every choice between two spots goes through this, a planted foot is priced the same as where it'd step
-- weighed on distance alone, a painless spot a bit further from home lost, and closing in pulled the hind back up
local function footholdCost( def, spot, normalZ, home, hipThen )
    local cost = spot:Distance( home )
    -- weaker surfaces cost distance, a ceiling foothold has to be a lot closer to win
    cost = cost + ( 1 - support.FootholdWeight( normalZ ) ) * 200
    cost = cost + math.max( spot.z - hipThen.z, 0 ) / def.reach * ( upPain[def.name] or 0 )
    return cost

end

-- the best foothold for this leg, near home, with nothing between it and the hip
-- it has to be in reach from the hip as it is now, and from where the hip's about to be
-- returns the spot, its surface normal, and its cost
local function findFoothold( ent, def, home, hipNow, hipThen )
    local reach = def.reach * legs.Overstretched
    local reachSqr = reach * reach
    local count = footholds.Gather( hipThen, legs.Folded, reach, gathered )
    if count == 0 then return end

    local candidates = {}
    for i = 0, count - 1 do
        local k = i * 6
        local spot = Vector( gathered[k + 1], gathered[k + 2], gathered[k + 3] )
        if spot:DistToSqr( hipNow ) > reachSqr then continue end

        local cost = footholdCost( def, spot, gathered[k + 6], home, hipThen )
        candidates[#candidates + 1] = { spot = spot, normal = Vector( gathered[k + 4], gathered[k + 5], gathered[k + 6] ), cost = cost }

    end
    table.sort( candidates, function( a, b ) return a.cost < b.cost end )

    for i = 1, math.min( #candidates, maxTries ) do
        local candidate = candidates[i]
        trData.start = hipNow
        trData.endpos = candidate.spot + candidate.normal * 4
        trData.mask = MASK_SOLID_BRUSHONLY
        trData.filter = nil
        util.TraceLine( trData )
        if trResult.Hit then
            if searchLog then searchLog[#searchLog + 1] = { spot = candidate.spot, blockedAt = trResult.HitPos } end
            continue

        end

        -- the footholds are brush only, land on whatever's really there, props included
        trData.start = candidate.spot + candidate.normal * 24
        trData.endpos = candidate.spot - candidate.normal * 24
        trData.mask = MASK_SOLID
        trData.filter = ent
        util.TraceLine( trData )
        local spot, normal = candidate.spot, candidate.normal
        if trResult.Hit and not trResult.StartSolid then
            spot, normal = trResult.HitPos, trResult.HitNormal

        end
        if searchLog then searchLog[#searchLog + 1] = { spot = spot, chosen = true } end
        return spot, normal, candidate.cost

    end
end

--[[------------------------------------
    Closing in
    a stepping foot keeps looking for a better landing as the plan moves
    how far it can still change its mind shrinks to nothing as the step goes on
--------------------------------------]]

local closeInRadius = 150 -- how far the landing can move, at the start of a step
local closeInStop = 0.85 -- of the way through a step, it's committed to where it lands
local closeInMargin = 20 -- a new landing has to be this much nearer home, so it doesn't dither between two
local closeInInterval = 0.1

local function closeIn( ent, i, def, plan, now )
    local progress = legs.SinceStepStart( ent, i, now ) / legs.StepDuration / closeInStop
    if progress >= 1 then return end

    local home = homePos( ent, def, plan )
    local spot, normal = findFoothold( ent, def, home, hipPos( ent, def ), plannedHip( ent, def, plan ) )
    if not spot then
        if seen then seen[i].why = "stepping, nothing closer" end
        return

    end

    local to = legs.StepTarget( ent, i )
    if spot:Distance( to ) > closeInRadius * ( 1 - progress ) then
        if seen then seen[i].why = "stepping, better spot out of range" end
        return

    end
    if spot:Distance( home ) > to:Distance( home ) - closeInMargin then return end

    if seen then
        seen[i].why = "closed in"
        seen[i].retargetFrom = to

    end
    legs.Retarget( ent, i, spot, normal )

end

--[[------------------------------------
    Holding the body back
    the legs carry the body, it only moves or turns as fast as its feet let it
    turning swings the hips away from planted feet, so turning around is hard work, the legs have to shuffle round
--------------------------------------]]

-- never quite stops, a foot with nowhere better to step would hold it still forever
-- crawling, that foot overstretches, and then it steps anywhere, or lets go
local minSpeedFactor = 0.15
-- it can always try to aim any way, the legs only make it slow
local minTurnFactor = 0.25

-- 1 while every foot its hips are moving away from has room to bend, down to 0 as one nears full reach
-- hipMove( i, hip ) is the way hip i is moving, nil when it isn't
local function footSlack( ent, hipMove )
    local now = CurTime()
    local slack = 1
    for i, def in ipairs( legs.Defs ) do
        if legs.IsDangling( ent, i ) then continue end

        -- a stepping foot holds from where it lands
        local foot = legs.IsStepping( ent, i, now ) and legs.StepTarget( ent, i ) or legs.FootPos( ent, i, now )
        if not foot then continue end

        local hip = hipPos( ent, def )
        local move = hipMove( i, hip )
        local fromFoot = hip - foot
        -- moving towards a foot gives it room, only the ones it's leaving behind hold it back
        if not move or fromFoot:Dot( move ) <= 0 then continue end

        local stretch = fromFoot:Length() / def.reach
        slack = math.min( slack, ( legs.Overstretched - stretch ) / ( legs.Overstretched - bendRoom ) )

    end
    return slack

end

--[[---
    legs.SpeedFactor
    @desc How fast the body can move this way, 1 while every foot it's moving away from has room to bend, down as one nears full reach.
    @param ent Entity
    @param moveDir Vector, normalized
    @return number, minSpeedFactor to 1
---]]
function legs.SpeedFactor( ent, moveDir )
    return math.Clamp( footSlack( ent, function() return moveDir end ), minSpeedFactor, 1 )

end

--[[---
    legs.TurnFactor
    @desc How fast the body can turn this way, the same as SpeedFactor, for the hips swinging round it.
    @param ent Entity
    @param turn number, 1 to turn left, -1 right
    @return number, minTurnFactor to 1
---]]
function legs.TurnFactor( ent, turn )
    local center = ent:GetPos()
    local slack = footSlack( ent, function( _, hip )
        local swing = worldUp:Cross( hip - center ) * turn
        if swing:LengthSqr() < 1 then return end
        swing:Normalize()
        return swing

    end )
    return math.Clamp( slack, minTurnFactor, 1 )

end

--[[------------------------------------
    Impaling
    the brain says which feet the spot it's heading for needs impaled, see legs.WantImpaled
    a wanted foot that's landed drives itself in, floor, wall or ceiling, it holds harder, see support.Assess
    while it's wanted it's an anchor, it only steps if it's overstretched or folded, the spot ahead needs it where it is
    once it isn't wanted it's a normal foot again, it just pulls out before it steps
    the taps before it are the steps closing in, until one lands
--------------------------------------]]

-- landed this long, so it's a foot that stayed, not one mid tap
local impaleSettle = 0.2
-- pulling out holds the leg this long before it can step
local pullOutTime = 0.3

--[[---
    legs.WantImpaled
    @desc Which feet the body needs impaled, for where it's heading. The rest aren't, the next time they step.
    @param ent Entity
    @param wanted table, { [leg] = true }
---]]
function legs.WantImpaled( ent, wanted )
    ent.glee_StriderWantImpaled = wanted

end

--[[---
    legs.WantedImpaled
    @desc The feet last asked for impaled, see WantImpaled.
    @param ent Entity
    @return table, { [leg] = true }, never changed
---]]
function legs.WantedImpaled( ent )
    return ent.glee_StriderWantImpaled or {}

end

local function isWanted( ent, i )
    return legs.WantedImpaled( ent )[i] == true

end

--[[---
    legs.Holds
    @desc The feet holding the body up right now, for support.Assess, planted ones only.
    @param ent Entity
    @param now number
    @return table, { leg, pos, normal, impaled } each, a new one
---]]
function legs.Holds( ent, now )
    local feet = {}
    for i = 1, #legs.Defs do
        if legs.IsDangling( ent, i ) or legs.IsStepping( ent, i, now ) then continue end
        feet[#feet + 1] = { leg = i, pos = legs.StepTarget( ent, i ), normal = ent.glee_StriderFootNormals[i], impaled = legs.IsImpaled( ent, i ) }

    end
    return feet

end

--[[------------------------------------
    Debugging
--------------------------------------]]

--[[---
    legs.SolveKnee
    @desc Two bone IK. Where the knee goes for this hip and foot, bent towards pole.
    @param hip Vector
    @param foot Vector
    @param pole Vector, the way the knee should point, needn't be exact or normalized
    @param thigh number
    @param shin number
    @return Vector knee, Vector the foot it can actually reach, short of foot when it's out of reach
---]]
function legs.SolveKnee( hip, foot, pole, thigh, shin )
    local toFoot = foot - hip
    local dist = math.Clamp( toFoot:Length(), math.abs( thigh - shin ) + 1, thigh + shin - 0.01 )
    local dir = toFoot:GetNormalized()

    local along = ( thigh * thigh - shin * shin + dist * dist ) / ( 2 * dist )
    local out = math.sqrt( math.max( thigh * thigh - along * along, 0 ) )

    local bend = pole - dir * pole:Dot( dir )
    bend:Normalize()

    return hip + dir * along + bend * out, hip + dir * dist

end

-- left, right, hind
local legColors = { Color( 80, 160, 255 ), Color( 255, 90, 90 ), Color( 255, 220, 60 ) }
local white = Color( 255, 255, 255 )
local grey = Color( 140, 140, 140 )
local orange = Color( 255, 150, 0 )
local red = Color( 255, 0, 0 )
local green = Color( 0, 255, 0 )
local cyan = Color( 0, 255, 255 )

-- a leg drawn from its hip to its knee to its foot, white with room to bend, orange past bendRoom, red overstretched
local function drawLeg( ent, def, foot, duration )
    local hip = hipPos( ent, def )
    local outward = hip - ent:GetPos()
    outward:Normalize()
    local knee, reached = legs.SolveKnee( hip, foot, ent:GetUp() + outward * 0.5, def.thigh, def.shin )

    local stretch = hip:Distance( foot ) / def.reach
    local color = stretch > legs.Overstretched and red or stretch > bendRoom and orange or white
    debugoverlay.Line( hip, knee, duration, color, true )
    debugoverlay.Line( knee, reached, duration, color, true )
    if reached:DistToSqr( foot ) > 4 then
        debugoverlay.Line( reached, foot, duration, red, true )

    end
    return stretch

end

-- everything seen recorded this think, and the plan it was working to
local function drawSeen( ent, plan, now, duration )
    -- the plan, the body there, down to its surface
    local surface = plan.pos - plan.up * plan.height
    debugoverlay.Cross( plan.pos, 12, duration, white, true )
    debugoverlay.Line( plan.pos, surface, duration, grey, true )
    debugoverlay.Text( plan.pos + plan.up * 24, string.format( "plan, height %d, spread %.2f", plan.height, plan.spread ), duration, false )

    for i, def in ipairs( legs.Defs ) do
        local info = seen[i]
        local color = legColors[i]

        -- where it wants to be, from where its hip will be
        local home = homePos( ent, def, plan )
        debugoverlay.Line( plannedHip( ent, def, plan ), home, duration, grey, true )
        debugoverlay.Cross( home, 16, duration, color, true )

        local foot = legs.FootPos( ent, i, now )
        local stretch = 0
        if foot then
            stretch = drawLeg( ent, def, foot, duration )
            debugoverlay.Line( foot, home, duration, color, true )

        end

        local need = info.need and string.format( ", need %.2f", info.need ) or ""
        debugoverlay.Text( ( foot or hipPos( ent, def ) ) + plan.up * 30, string.format( "%s: %s%s, stretch %.2f", def.name, info.why or "?", need, stretch ), duration, false )

        -- closing in, how far the landing can still move
        if legs.IsStepping( ent, i, now ) and not legs.IsDangling( ent, i ) then
            local progress = legs.SinceStepStart( ent, i, now ) / legs.StepDuration / closeInStop
            if progress < 1 then
                debugoverlay.Sphere( legs.StepTarget( ent, i ), closeInRadius * ( 1 - progress ), duration, color, true )

            end
        end
        if info.retargetFrom then
            debugoverlay.Line( info.retargetFrom, legs.StepTarget( ent, i ), 1, cyan, true )

        end

        -- where it looked, red to where a wall cut a foothold off, green where it settled
        for _, tried in ipairs( info.search ) do
            if tried.chosen then
                debugoverlay.Cross( tried.spot, 12, 1, green, true )

            else
                debugoverlay.Cross( tried.spot, 6, 1, red, true )
                debugoverlay.Line( tried.spot, tried.blockedAt, 1, red, true )

            end
        end
    end
end

--[[------------------------------------
    Stepping
--------------------------------------]]

--[[---
    legs.Setup
    @desc Gives ent its legs, every foot dangling, they find footholds over the next few thinks.
    @param ent Entity
---]]
function legs.Setup( ent )
    ent.glee_StriderFootNormals = { Vector( 0, 0, 1 ), Vector( 0, 0, 1 ), Vector( 0, 0, 1 ) }
    ent.glee_StriderLastStep = 0
    ent.glee_StriderNextTry = { 0, 0, 0 }
    ent.glee_StriderPullOut = { 0, 0, 0 } -- [leg] = when it's out, and free to step
    ent:SetDanglingLegs( 7 )

end


-- one think of stepping, see legs.Think
local function stepLegs( ent, plan, now )
    -- one spawned before an autorefresh has no retry times yet
    local nextTry = ent.glee_StriderNextTry or { 0, 0, 0 }
    ent.glee_StriderNextTry = nextTry
    local pullOut = ent.glee_StriderPullOut or { 0, 0, 0 }
    ent.glee_StriderPullOut = pullOut

    local closingIn = now >= ( ent.glee_StriderNextCloseIn or 0 )
    if closingIn then ent.glee_StriderNextCloseIn = now + closeInInterval end

    local stepping = 0
    local worstLeg, worstNeed = nil, 1
    local urgent = false

    for i, def in ipairs( legs.Defs ) do
        if legs.IsStepping( ent, i, now ) then
            stepping = stepping + 1
            if seen then seen[i].why = "stepping" end
            if closingIn and not legs.IsDangling( ent, i ) then
                searchLog = seen and seen[i].search
                closeIn( ent, i, def, plan, now )
                searchLog = nil

            end
            continue

        end
        -- pulling out is the start of its step, the others wait on it the same
        if now < pullOut[i] then
            stepping = stepping + 1
            if seen then seen[i].why = "pulling out" end
            continue

        end
        if now < nextTry[i] then
            if seen then seen[i].why = "waiting to look again" end
            continue

        end

        -- how badly this foot needs to move, over 1 and it steps
        local need, why
        local foot = legs.FootPos( ent, i, now )
        if not foot then
            need, why = 2, "dangling"

        else
            local hipDist = hipPos( ent, def ):Distance( foot )
            if hipDist > def.reach * legs.Overstretched then
                need, why = 3, "overstretched"
                urgent = true

            elseif hipDist < legs.Folded then
                need, why = 3, "folded"
                urgent = true

            else
                need, why = foot:Distance( homePos( ent, def, plan ) ) / stepDistance, "planted"
                -- a wanted foot only being reluctant stepped anyway, and the body waited on it forever
                local wanted = isWanted( ent, i )
                if wanted then
                    need = 0
                    if legs.IsImpaled( ent, i ) then
                        why = "anchored"

                    elseif legs.SinceStepStart( ent, i, now ) > legs.StepDuration + impaleSettle then
                        legs.SetImpaled( ent, i, true )
                        why = "anchored"

                    else
                        why = "planted, impaling"

                    end
                elseif legs.IsImpaled( ent, i ) then
                    why = "impaled, not needed"

                end

            end
        end
        if seen then seen[i].why, seen[i].need = why, need end

        if need > worstNeed then
            worstLeg, worstNeed = i, need

        end
    end

    if not worstLeg then return end
    if stepping >= ( urgent and 2 or 1 ) then
        if seen then seen[worstLeg].why = seen[worstLeg].why .. ", others stepping" end
        return

    end
    if not urgent and now - ent.glee_StriderLastStep < stepSpacing then
        if seen then seen[worstLeg].why = seen[worstLeg].why .. ", spacing steps" end
        return

    end

    local def = legs.Defs[worstLeg]
    local hipNow = hipPos( ent, def )
    local home = homePos( ent, def, plan )
    searchLog = seen and seen[worstLeg].search
    local spot, normal = findFoothold( ent, def, home, hipNow, plannedHip( ent, def, plan ) )
    searchLog = nil

    -- a foot that's only far from home, still in reach, steps only if it lands meaningfully nearer
    -- otherwise it re-steps forever toward a home with no footholds near it, and the other legs never get a turn
    local foot = legs.FootPos( ent, worstLeg, now )
    local impaled = legs.IsImpaled( ent, worstLeg )
    local nearer = spot and ( not foot or worstNeed >= 3 or spot:Distance( home ) < foot:Distance( home ) - minStepGain )
    if nearer and impaled then
        -- it steps once it's out, wherever's best by then
        legs.SetImpaled( ent, worstLeg, false )
        pullOut[worstLeg] = now + pullOutTime
        ent.glee_StriderLastStep = now
        if seen then seen[worstLeg].why = "pulling out" end
        return

    end
    if nearer then
        legs.SetStep( ent, worstLeg, spot, normal, now )
        ent.glee_StriderLastStep = now
        if seen then seen[worstLeg].why = "stepped" end
        return

    end

    nextTry[worstLeg] = now + retryDelay
    -- nowhere better, a foot that can still reach where it's planted keeps holding
    local why = spot and "nothing nearer home" or "no foothold"
    if foot and hipNow:Distance( foot ) > def.reach then
        legs.SetDangling( ent, worstLeg )
        if seen then seen[worstLeg].why = why .. ", let go" end

    elseif seen then
        seen[worstLeg].why = why .. ", holding"

    end
end

--[[---
    legs.Think
    @desc Starts a step for whichever foot would serve the plan worst, if any needs to, and closes stepping feet in on where they land.
    @param ent Entity
    @param plan table, where the body's about to be
        pos, Vector, the body there
        up, Vector, its support's up there
        height, number, along up, off the surface under it there
        spread, number, how far out the feet go there, times each leg's stance
---]]
function legs.Think( ent, plan )
    local now = CurTime()
    seen = legs.Debugging:GetBool() and { { search = {} }, { search = {} }, { search = {} } } or nil

    stepLegs( ent, plan, now )

    if seen then
        drawSeen( ent, plan, now, 0.1 )
        seen = nil

    end
end
