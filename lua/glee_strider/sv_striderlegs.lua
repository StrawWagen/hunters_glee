-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
-- the strider's steps, when each foot steps, and where it lands
-- feet are placed for where the body is about to be, not where it was
-- each leg's home is worked out at the spot the brain is heading to, see sv_striderstance.lua, a foot that wouldn't hold it there steps first
-- it lands on a foothold, the same ones support was scored from, then a live trace lands it on props too
-- how it steps, short and careful or long and striding, is the plan's gait, from the brain's momentum
-- what the legs do to the body, holding, dragging, throwing it, is in sv_striderbody.lua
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

-- a foot that found nowhere to go waits this long before it looks again
local retryDelay = 0.3

local hipPos = legs.HipPos
local plannedHip = legs.PlannedHip
local bendRoom = legs.BendRoom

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
    local cost = support.FootholdPrice( spot:Distance( home ), normalZ )
    cost = cost + math.max( spot.z - hipThen.z, 0 ) / def.reach * ( upPain[def.name] or 0 )
    return cost

end

-- the best foothold for this leg, near home, with nothing between it and the hip
-- it has to be in reach from the hip as it is now, and from where the hip's about to be
-- returns the spot, its surface normal, and its cost
-- every foothold in reach is priced, only the cheapest maxTries are kept, cheapest first, and only those become Vectors
-- kept as numbers, the foothold's start in gathered, and its cost
local cheapestAt = {}
local cheapestCost = {}
local spotScratch = Vector( 0, 0, 0 )

local function findFoothold( ent, def, home, hipNow, hipThen )
    local reach = def.reach * legs.Overstretched
    local reachSqr = reach * reach
    local count = footholds.Gather( hipThen, legs.Folded, reach, gathered )
    if count == 0 then return end

    local hx, hy, hz = hipNow.x, hipNow.y, hipNow.z
    local kept = 0
    for i = 0, count - 1 do
        local k = i * 6
        local x, y, z = gathered[k + 1], gathered[k + 2], gathered[k + 3]
        local dx, dy, dz = x - hx, y - hy, z - hz
        if dx * dx + dy * dy + dz * dz > reachSqr then continue end

        spotScratch:SetUnpacked( x, y, z )
        local cost = footholdCost( def, spotScratch, gathered[k + 6], home, hipThen )
        if kept == maxTries and cost >= cheapestCost[kept] then continue end

        -- full up, it takes the dearest's slot, then slides up past every dearer one
        local slot = math.min( kept + 1, maxTries )
        kept = slot
        while slot > 1 and cheapestCost[slot - 1] > cost do
            cheapestAt[slot], cheapestCost[slot] = cheapestAt[slot - 1], cheapestCost[slot - 1]
            slot = slot - 1

        end
        cheapestAt[slot], cheapestCost[slot] = k, cost

    end

    for i = 1, kept do
        local k = cheapestAt[i]
        local candidate = {
            spot = Vector( gathered[k + 1], gathered[k + 2], gathered[k + 3] ),
            normal = Vector( gathered[k + 4], gathered[k + 5], gathered[k + 6] ),
            cost = cheapestCost[i],
        }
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

-- the hip a foot reaches from, for findFoothold's hipNow
-- reaching for a landing, it's where the hip will be when it's caught, mid air nothing's in reach of it now
local function reachingFrom( ent, def, plan, hipThen )
    if plan.landing then return hipThen end
    return hipPos( ent, def )

end

--[[------------------------------------
    Closing in
    a stepping foot keeps looking for a better landing as the plan moves
    how far it can still change its mind shrinks to nothing as the step goes on
--------------------------------------]]

local closeInRadius = 150 -- how far the landing can move, at the start of a step
local closeInStop = 0.85 -- of the way through a step, it's committed to where it lands
local closeInMargin = 20 -- a new landing has to cost this much less, so it doesn't dither between two
local closeInInterval = 0.1

local function closeIn( ent, i, def, plan, home, now )
    local progress = legs.SinceStepStart( ent, i, now ) / legs.StepDurationOf( ent, i ) / closeInStop
    if progress >= 1 then return end

    local hipThen = plannedHip( ent, def, plan )
    local spot, normal, cost = findFoothold( ent, def, home, reachingFrom( ent, def, plan, hipThen ), hipThen )
    if not spot then
        if seen then seen[i].why = "stepping, nothing closer" end
        return

    end

    local to = legs.StepTarget( ent, i )
    if spot:Distance( to ) > closeInRadius * ( 1 - progress ) then
        if seen then seen[i].why = "stepping, better spot out of range" end
        return

    end
    if cost > footholdCost( def, to, ent.glee_StriderFootNormals[i].z, home, hipThen ) - closeInMargin then return end

    if seen then
        seen[i].why = "closed in"
        seen[i].retargetFrom = to

    end
    legs.Retarget( ent, i, spot, normal )

end

--[[------------------------------------
    Impaling
    the brain says which feet the spot it's heading for needs impaled, see legs.WantImpaled
    a wanted foot that's landed drives itself in, floor, wall or ceiling, it holds harder, see support.Assess
    while it's wanted it's an anchor, it only steps if it's overstretched or folded, the spot ahead needs it where it is
    once it isn't wanted it's a normal foot again, it just pulls out before it steps
    the taps before it are the steps closing in, until one lands
    only ever strategic, driving in every foot that pushed off anchored it mid sprint, a pushing foot grips by pressing in
--------------------------------------]]

-- landed this long, so it's a foot that stayed, not one mid tap
local impaleSettle = 0.2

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
        local foot = legs.PlantedFoot( ent, i, now )
        if not foot then continue end
        feet[#feet + 1] = { leg = i, pos = foot, normal = ent.glee_StriderFootNormals[i], impaled = legs.IsImpaled( ent, i ) }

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
local function drawSeen( ent, plan, homes, now, duration )
    -- the plan, the body there, down to its surface
    local surface = plan.pos - plan.up * plan.height
    debugoverlay.Cross( plan.pos, 12, duration, white, true )
    debugoverlay.Line( plan.pos, surface, duration, grey, true )
    -- down at the surface, the brain labels the spot itself
    debugoverlay.Text( surface, string.format( "plan, height %d, spread %.2f, step %d", plan.height, plan.spread, plan.gait.stepDistance ), duration, false )

    for i, def in ipairs( legs.Defs ) do
        local info = seen[i]
        local color = legColors[i]

        -- where it wants to be, from where its hip will be
        local home = homes[i]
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
            local progress = legs.SinceStepStart( ent, i, now ) / legs.StepDurationOf( ent, i ) / closeInStop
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

-- this fast toward a foot out of reach, the body's coming down to it, it isn't lost
local closingSpeed = 40

local function closingOn( hip, foot, velocity )
    local toFoot = foot - hip
    toFoot:Normalize()
    return toFoot:Dot( velocity ) > closingSpeed

end

-- one think of stepping, see legs.Think
-- homes, [leg] = where each foot wants to be at the plan, worked out once a think, each is a trace
local function stepLegs( ent, plan, homes, now )
    local gait = plan.gait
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
                closeIn( ent, i, def, plan, homes[i], now )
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
            local hip = hipPos( ent, def )
            local hipDist = hip:Distance( foot )
            if hipDist > def.reach * legs.Overstretched and closingOn( hip, foot, plan.velocity ) then
                -- mid bound, it landed ahead of the body, which is coming down onto it
                need, why = 0, "reaching"

            elseif hipDist > def.reach * legs.Overstretched then
                need, why = 3, "overstretched"
                urgent = true

            elseif hipDist < legs.Folded then
                need, why = 3, "folded"
                urgent = true

            else
                need, why = foot:Distance( homes[i] ) / gait.stepDistance, "planted"
                local landedFor = legs.SinceStepStart( ent, i, now ) - legs.StepDurationOf( ent, i )
                -- a wanted foot only being reluctant stepped anyway, and the body waited on it forever
                local wanted = isWanted( ent, i )
                if wanted then
                    need = 0
                    if legs.IsImpaled( ent, i ) then
                        why = "anchored"

                    elseif landedFor > impaleSettle then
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
    if stepping >= gait.together + ( urgent and 1 or 0 ) then
        if seen then seen[worstLeg].why = seen[worstLeg].why .. ", others stepping" end
        return

    end
    if not urgent and now - ent.glee_StriderLastStep < gait.spacing then
        if seen then seen[worstLeg].why = seen[worstLeg].why .. ", spacing steps" end
        return

    end

    local def = legs.Defs[worstLeg]
    local hipNow = hipPos( ent, def )
    local hipThen = plannedHip( ent, def, plan )
    local home = homes[worstLeg]
    searchLog = seen and seen[worstLeg].search
    local spot, normal, cost = findFoothold( ent, def, home, reachingFrom( ent, def, plan, hipThen ), hipThen )
    searchLog = nil

    -- a foot that's only far from home, still in reach, steps only if it lands meaningfully cheaper, priced the same way it's planted
    -- otherwise it re-steps forever toward a home with no footholds near it, and the other legs never get a turn
    local foot = legs.FootPos( ent, worstLeg, now )
    local better = spot and ( not foot or worstNeed >= 3 or cost < footholdCost( def, foot, ent.glee_StriderFootNormals[worstLeg].z, home, hipThen ) - gait.minStepGain )
    if better and legs.IsImpaled( ent, worstLeg ) then
        -- it steps once it's out, wherever's best by then
        legs.SetImpaled( ent, worstLeg, false )
        pullOut[worstLeg] = now + gait.pullOut
        ent.glee_StriderLastStep = now
        if seen then seen[worstLeg].why = "pulling out" end
        return

    end
    if better then
        legs.SetStep( ent, worstLeg, spot, normal, now, gait.stepDuration )
        ent.glee_StriderLastStep = now
        if seen then seen[worstLeg].why = "stepped" end
        return

    end

    nextTry[worstLeg] = now + retryDelay
    -- nowhere better, a foot that can still reach where it's planted keeps holding
    local why = spot and "nothing better" or "no foothold"
    if foot and hipNow:Distance( foot ) > def.reach and not closingOn( hipNow, foot, plan.velocity ) then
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
        velocity, Vector, the body's, with momentum feet land ahead of their homes along it
        gait, table, how it steps, from legs.Gait
        landing, true when it's the body coming down at the end of a bound, the feet reach from where it'll be caught
---]]
function legs.Think( ent, plan )
    local now = CurTime()
    seen = legs.Debugging:GetBool() and { { search = {} }, { search = {} }, { search = {} } } or nil

    local homes = {}
    for i, def in ipairs( legs.Defs ) do
        homes[i] = legs.HomePos( ent, def, plan )

    end

    stepLegs( ent, plan, homes, now )

    if seen then
        drawSeen( ent, plan, homes, now, 0.1 )
        seen = nil

    end
end
