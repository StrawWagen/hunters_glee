-- how a stepping foot moves, shaped and timed once as the step starts, its landing moving later keeps it, see legs.Retarget
-- a step is pull out, swing, stab, see The swing in sh_striderlegs.lua
-- an anchored foot pulls out back along the spike it's in, it stabs in along the spike it lands on, with the body where it means to be
-- how long the stab is comes from how it moves and what it lands on, see stabWanted, walking it's short, running there's none
-- the swing's shape is weighed, how far it folds in toward its hip, and out to either side, so a foot goes around the body, the other legs and the world
-- nothing's refused, every shape blocked, the cheapest still goes
--
-- local step = { from = foot, planted = true, fromAnchor = 0, spot = spot, normal = n, plan = plan, now = now, anchor = 0 }
-- legs.PlanSwing( ent, i, step )
-- legs.SetStep( ent, i, step )
local legs = terminator_Extras.glee_StriderLegs
local cfg = terminator_Extras.glee_StriderCfg
local swingCfg = cfg.Swing
local footholdCfg = cfg.Foothold

local hipPos = legs.HipPos

--[[------------------------------------
    What it weighs
    every cost is for the whole swing, each sample or stretch of it pays its share
--------------------------------------]]

-- how far through the step it looks, past the pull out, a long stab's last few are on it
local samples = { 0.2, 0.35, 0.5, 0.65, 0.8 }
local perSample = 1 / #samples
-- the stretches between them, and from the pull out and to the stab
local perStretch = 1 / ( #samples + 1 )

-- what it weighs, from Swing in sh_stridercfg.lua
-- a foot too close to its own hip folds the leg up, and the drawn knee flips about
--   the hip's ~50 off the body's middle, so bodyRadius alone let a foot sweep right under it
-- a swinging foot keeps up with the body, the gait's pace is only how it steps while it's barely moving
--   footOutpacesBody, slower, each landed behind where it was needed, the body pulled further ahead every step, and it walked off its own feet

--[[------------------------------------
    Legs as lines
    a leg is two segments, hip to knee to foot, knees as legs.KneePole bends them
--------------------------------------]]

-- the closest two segments, p0 to p1, and q0 to q1, come
local function segmentDistance( p0, p1, q0, q1 )
    local d1, d2, r = p1 - p0, q1 - q0, p0 - q0
    local a, e, f = d1:Dot( d1 ), d2:Dot( d2 ), d2:Dot( r )
    local s, t
    if a < 0.0001 and e < 0.0001 then return r:Length() end

    if a < 0.0001 then
        s, t = 0, math.Clamp( f / e, 0, 1 )

    else
        local c = d1:Dot( r )
        if e < 0.0001 then
            s, t = math.Clamp( -c / a, 0, 1 ), 0

        else
            local b = d1:Dot( d2 )
            local denom = a * e - b * b
            s = denom > 0.0001 and math.Clamp( ( b * f - c * e ) / denom, 0, 1 ) or 0
            t = ( b * s + f ) / e
            if t < 0 then
                s, t = math.Clamp( -c / a, 0, 1 ), 0

            elseif t > 1 then
                s, t = math.Clamp( ( b - c ) / a, 0, 1 ), 1

            end
        end
    end
    return ( p0 + d1 * s ):Distance( q0 + d2 * t )

end

-- hip, knee and foot of leg i, as a table, nil when its foot is dangling
local function legLines( ent, i, hip, foot )
    if not foot then return end
    local def = legs.Defs[i]
    local knee = legs.SolveKnee( hip, foot, legs.KneePole( ent, hip ), def.thigh, def.shin )
    return { hip = hip, knee = knee, foot = foot }

end

-- the closest two legs come
local function legDistance( a, b )
    return math.min(
        segmentDistance( a.hip, a.knee, b.hip, b.knee ),
        segmentDistance( a.hip, a.knee, b.knee, b.foot ),
        segmentDistance( a.knee, a.foot, b.hip, b.knee ),
        segmentDistance( a.knee, a.foot, b.knee, b.foot )
    )

end

--[[------------------------------------
    The world around the swing, at each sample
    timed by the plain swing's duration, the others take a little more or less, close enough
--------------------------------------]]

local function sampleWorld( ent, i, step, duration )
    local velocity = step.plan.velocity
    -- in the air nothing holds it up, it falls the whole swing, held its feet carry it straight
    local gravity = step.plan.landing and physenv.GetGravity()
    local body = ent:GetPos()
    local ownHip = hipPos( ent, legs.Defs[i] )
    local around = {}
    for k, s in ipairs( samples ) do
        local t = s * duration
        local ahead = velocity * t
        if gravity then ahead:Add( gravity * ( 0.5 * t * t ) ) end
        local others = {}
        for j, def in ipairs( legs.Defs ) do
            if j == i then continue end
            local lines = legLines( ent, j, hipPos( ent, def ) + ahead, legs.FootPos( ent, j, step.now + t ) )
            if lines then others[#others + 1] = lines end

        end
        around[k] = { body = body + ahead, hip = ownHip + ahead, others = others }

    end
    return around

end

--[[------------------------------------
    The ends
    out back along the spike it's in, in along the spike it lands on
--------------------------------------]]

local trResult = {}
local trData = {
    start = Vector( 0, 0, 0 ),
    endpos = Vector( 0, 0, 0 ),
    mask = MASK_SOLID_BRUSHONLY,
    output = trResult,
}

-- its pull out, from its tip, as deep as it was drawn in, moves step.from there
-- one that wasn't planted, mid swing or dangling, doesn't pull out of anything
local function pullOut( ent, i, step )
    if not step.planted then return Vector( 0, 0, 0 ) end

    local def = legs.Defs[i]
    local hip = hipPos( ent, def )
    local axis = legs.SpikeAxis( hip, step.from, legs.KneePole( ent, hip ), def )
    local depth = step.fromAnchor > 0 and legs.AnchorCfg( step.fromAnchor ).depth or 0
    step.from = step.from + axis * depth
    return axis * -( depth + swingCfg.pullOutPastDepth )

end

-- how far it means to stab in, the longest any of these asks for
-- the gait's, long standing, short walking, none running, a wall or ceiling's, or a wanted anchor's
local function stabWanted( step )
    if step.anchor == legs.Impale then return swingCfg.impaleStabDistance end

    local wall = 1 - math.max( step.normal.z, 0 )
    local length = math.max( step.plan.gait.stabDistance, wall * swingCfg.gripStabDistance )
    -- a dangling foot reaches in along its stab, with none it'd appear on the spot
    if step.anchor == legs.Grip or not step.from then return math.max( length, swingCfg.gripStabDistance ) end
    return length

end

-- its stab, along the spike it'll land with, the body at the plan
-- blocked along that line, under a ceiling, it stabs from as far back as there's room
local function stabIn( i, step )
    local def = legs.Defs[i]
    local plan = step.plan
    local hip = legs.PlannedHip( def, plan )
    local spot, normal = step.spot, step.normal
    local axis = legs.SpikeAxis( hip, spot, legs.KneePoleFor( hip, plan.pos, plan.facingUp ), def )

    local length = stabWanted( step )
    if length <= 0 then return Vector( 0, 0, 0 ) end
    trData.start = spot + normal * 4
    trData.endpos = spot - axis * length
    util.TraceLine( trData )
    if trResult.Hit and not trResult.StartSolid then length = math.max( length * trResult.Fraction, 10 ) end
    return axis * length

end

--[[------------------------------------
    Weighing a swing
--------------------------------------]]

local function timed( step, length )
    local plan = step.plan
    local gait = plan.gait
    local speed, shortest, longest = gait.footSpeed, gait.shortestStepSeconds, gait.longestStepSeconds
    if step.hurried then
        speed, shortest, longest = speed * swingCfg.hurriedSpeedScale, shortest * swingCfg.hurriedTimeScale, longest * swingCfg.hurriedTimeScale

    end
    local duration = math.Clamp( length / speed, shortest, longest )
    -- landing, every foot lands as the body does, see the brain's Landing
    if plan.landing then return duration end

    local velocity = plan.velocity
    local across = legs.Across( velocity, plan.up ):Length()
    local keepUp = across * #legs.Defs / gait.feetLiftedAtOnce * swingCfg.footOutpacesBody
    if keepUp > 0 then duration = math.min( duration, math.max( length / keepUp, swingCfg.quickestStepSeconds ) ) end
    if step.anchor == legs.Impale then duration = math.max( duration, swingCfg.impaleLeastSeconds ) end

    -- coming out of an anchor takes its time on top
    local anchor = step.fromAnchor
    if anchor == legs.Impale then return duration + gait.pullOutSeconds * swingCfg.impalePullOutScale end
    if anchor == legs.Grip then return duration + gait.pullOutSeconds end
    return duration

end

-- how far it folds in, meaning to, a hurried step doesn't take the time to fold high, a long stab winds up higher
local function baseFold( step )
    local fold = step.hurried and swingCfg.hurriedLiftHeight or step.plan.gait.liftHeight
    return Lerp( math.min( step.stab:Length() / swingCfg.impaleStabDistance, 1 ), fold, swingCfg.impaleLiftHeight )

end

-- how fast it's still moving as the swing ends, see legs.SwingPoint
-- the gait's, less the longer its stab, a foot that stabs stops over the spot first
local function stillMoving( step )
    return step.plan.gait.stillMovingAtLanding * ( 1 - math.min( step.stab:Length() / swingCfg.gripStabDistance, 1 ) )

end

-- its points along the way, the hip where it'll be at each, and how long it takes
local function shape( step, swing, candidate, hips )
    swing.shape = candidate.shape
    local points = {}
    local over = step.spot - step.stab
    local last = step.from + step.out
    local length = step.out:Length() + step.stab:Length()
    for k, s in ipairs( samples ) do
        local point = legs.SwingPoint( swing, s, hips[k] )
        points[k] = point
        length = length + last:Distance( point )
        last = point

    end
    length = length + last:Distance( over )
    candidate.points = points
    candidate.duration = timed( step, length )

end

-- what it costs, before the world's traced
local function weigh( ent, i, step, around, candidate, fold )
    local points = candidate.points
    local cost = ( math.abs( candidate.shape.x - fold ) + math.abs( candidate.shape.y ) ) * swingCfg.offPathCostPerUnit

    -- the body and its own hip against every stretch of it, pull out to stab, each as they'll be by that stretch's end
    -- points alone let a long swing pass between two of them, straight through the body, for nothing
    local last = step.from + step.out
    local over = step.spot - step.stab
    for k = 1, #points + 1 do
        local point = points[k] or over
        local at = around[math.min( k, #around )]
        local fromBody = segmentDistance( last, point, at.body, at.body )
        if fromBody < swingCfg.bodyRadius then
            cost = cost + ( 1 - fromBody / swingCfg.bodyRadius ) * swingCfg.nearBodyCost * perStretch

        end
        local fromHip = segmentDistance( last, point, at.hip, at.hip )
        if fromHip < footholdCfg.tooFolded then
            cost = cost + ( 1 - fromHip / footholdCfg.tooFolded ) * swingCfg.nearOwnHipCost * perStretch

        end
        last = point

    end

    for k, point in ipairs( points ) do
        local at = around[k]
        if #at.others > 0 then
            local own = legLines( ent, i, at.hip, point )
            for _, other in ipairs( at.others ) do
                local apart = legDistance( own, other )
                if apart < swingCfg.legGap then
                    cost = cost + ( 1 - apart / swingCfg.legGap ) * swingCfg.legsTouchingCost * perSample

                end
            end
        end
    end
    candidate.cost = cost

end

-- its cost with the world, tracing stops once it can't beat beat
-- from pulled out to where the stab starts, the stab's own line was cut short already, see stabIn
local function traceWorld( step, candidate, beat )
    local total = candidate.cost
    local last = step.from + step.out
    local over = step.spot - step.stab
    local points = candidate.points
    for k = 1, #points + 1 do
        local point = points[k] or over
        trData.start = last
        trData.endpos = point
        util.TraceLine( trData )
        if trResult.Hit then
            total = total + swingCfg.throughWorldCost
            if beat and total >= beat then return total end

        end
        last = point

    end
    return total

end

local function byCost( a, b ) return a.cost < b.cost end

local chosenColor = Color( 0, 255, 0 )
local plainColor = Color( 140, 140, 140 )

local function drawSwing( step, points, color, duration )
    local last = step.from
    local function line( to )
        debugoverlay.Line( last, to, duration, color, true )
        last = to

    end
    line( step.from + step.out )
    for _, point in ipairs( points ) do line( point ) end
    line( step.spot - step.stab )
    line( step.spot )

end

--[[---
    legs.PlanSwing
    @desc How a step should go, its pull out, the cheapest shape of a few around the body, the other legs and the world, its stab, and how long it takes.
        Fills in out, stab, shape and duration on step, for legs.SetStep, and moves from to the tip of an anchored foot.
    @param ent Entity
    @param i number, the leg
    @param step table
        from, Vector or nil, where the foot lifts, nil when it's dangling, it just reaches
        planted, bool, it lifts off a surface, so it pulls out first
        fromAnchor, number, how it's anchored where it lifts, see legs.AnchorOf
        spot, Vector, where it lands
        normal, Vector, the surface it lands on
        plan, table, see legs.Think, its gait times the step, its velocity moves the body along the swing
        now, number
        hurried, bool or nil, overstretched, folded or dangling, it's quick and low, see swingCfg.hurriedSpeedScale
        anchor, number, how it's wanted anchored where it lands, a grip stabs in, legs.Impale folds in high and stabs long, see stabWanted
---]]
function legs.PlanSwing( ent, i, step )
    step.stab = stabIn( i, step )
    if not step.from then
        step.out = Vector( 0, 0, 0 )
        step.shape = Vector( 0, 0, 0 )
        step.duration = timed( step, step.stab:Length() )
        return

    end
    step.out = pullOut( ent, i, step )

    local fold = baseFold( step )
    local splay = math.max( swingCfg.leastSideSwing, step.from:Distance( step.spot ) * swingCfg.sideSwingOfStep )
    local ending = stillMoving( step )
    local candidates = {}
    for _, try in ipairs( swingCfg.liftHeightTries ) do
        for _, side in ipairs( { 0, 1, -1 } ) do
            candidates[#candidates + 1] = { shape = Vector( fold * try, splay * side, ending ) }

        end
    end

    local swing = {
        from = step.from,
        out = step.out,
        to = step.spot,
        stab = step.stab,
        impale = step.anchor == legs.Impale,
        -- how much of it the stab takes depends on this, near enough the straight line's, each candidate's is its own
        duration = timed( step, step.out:Length() + step.from:Distance( step.spot ) + step.stab:Length() ),
    }
    -- the plain swing, with the body still, times where everything else will be
    local plainSwing = candidates[1]
    local stillHip = hipPos( ent, legs.Defs[i] )
    local stillHips = {}
    for k in ipairs( samples ) do stillHips[k] = stillHip end
    shape( step, swing, plainSwing, stillHips )
    local around = sampleWorld( ent, i, step, plainSwing.duration )
    local hips = {}
    for k, at in ipairs( around ) do hips[k] = at.hip end

    for _, candidate in ipairs( candidates ) do
        shape( step, swing, candidate, hips )
        weigh( ent, i, step, around, candidate, fold )

    end

    -- priced first, traced last, only while one can still win, as feet pick footholds
    table.sort( candidates, byCost )
    local best, bestTotal
    for _, candidate in ipairs( candidates ) do
        if bestTotal and candidate.cost >= bestTotal then break end
        local total = traceWorld( step, candidate, bestTotal )
        if not bestTotal or total < bestTotal then best, bestTotal = candidate, total end

    end

    if legs.Debugging:GetBool() then
        local shown = best.duration + 0.2
        drawSwing( step, plainSwing.points, plainColor, shown )
        drawSwing( step, best.points, chosenColor, shown )
        debugoverlay.Text( best.points[3], string.format( "swing %d, %.2fs", bestTotal, best.duration ), shown, false )
        -- where it expected the body along the way, if the body's not there now, it moved after this was planned
        for _, at in ipairs( around ) do
            debugoverlay.Cross( at.body, 10, shown, plainColor, true )

        end

    end

    step.shape = best.shape
    step.duration = best.duration

end
