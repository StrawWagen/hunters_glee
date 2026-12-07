-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
-- the strider's steps, when each foot steps, and where it lands
-- feet are placed for where the body is about to be, not where it was
-- each leg's home is worked out at the spot the brain is heading to, see sv_striderstance.lua, a foot that wouldn't hold it there steps first
-- it lands on a foothold, the same ones support was scored from, then a live trace lands it on props too
-- how it steps, short and careful or long and striding, is the plan's gait, from the brain's momentum
-- the brain asks for feet anchored, see Anchoring, and the foot holding a turn back steps first, see Pinning a turn
-- what the legs do to the body, holding, dragging, throwing it, is in sv_striderbody.lua
--
-- legs.Setup( ent ) once, legs.Think( ent, plan ) every think
-- the plan is where the body's about to be, its blocks build up to Think, at the bottom
local legs = terminator_Extras.glee_StriderLegs

local footholds = terminator_Extras.glee_StriderFootholds
local support = terminator_Extras.glee_StriderSupport
local cfg = terminator_Extras.glee_StriderCfg
local footholdCfg = cfg.Foothold

legs.Debugging = CreateConVar( "huntersglee_debug_striderlegs", "0", { FCVAR_NONE }, "Draw the strider's legs, where they want to be, why they did or didn't step, and where they looked?" )

-- while debugging, what each leg did this think, drawn at the end of it
-- [leg] = { why = string, need = number or nil, search = { { spot, blockedAt or chosen } }, retargetFrom = Vector or nil }
local seen

local hipPos = legs.HipPos
local plannedHip = legs.PlannedHip

--[[------------------------------------
    Picking footholds
--------------------------------------]]

local gathered = {}

-- while debugging, the leg being searched for logs each foothold it tried here, see Debugging
local searchLog

-- only the cheapest footholdsChecked are traced to, a window's frames can block a lot of a wall, the floor below has to stay in reach
local trResult = {}
local trData = {
    start = Vector( 0, 0, 0 ),
    endpos = Vector( 0, 0, 0 ),
    output = trResult,
}

-- what a foot costs on top of its distance from home, each only a nudge, it'll still go there when nothing else will do
-- above its hip, per its reach up, the hind hurts to put there
-- past comfortableStretch, growing to overstretchCost at tooStretched
--   found to the edge of reach and priced on home alone, a foot landed at 0.97, the body moved a few units, it was overstretched, and it stepped to the next spot along the edge, forever
-- across the body from its own hip, underBodyCost under the body's middle, twice it fully across, see legs.Outward
--   weighed from the body at the plan alone, the hind stepped past where the body was, toward where it was headed, and its leg ran through the body until it caught up

-- what footholdCost weighs a spot against, one leg, with the body at the plan and as it is now, set by pricingFor
-- one table, refilled every search, it's priced for every foothold in reach
local pricing = {}

local function pricingFor( ent, def, plan, home, hipThen )
    pricing.def, pricing.home, pricing.hipThen = def, home, hipThen

    local outward, clear = legs.Outward( plan.pos, hipThen, plan.up )
    pricing.thenOut, pricing.thenClear = outward, clear
    pricing.thenCenter = outward and plan.pos:Dot( outward )

    -- reaching for a landing, the body now is mid air, nowhere near where it'll stand on them
    outward, clear = nil, 1
    if not plan.landing then
        local center = ent:GetPos()
        outward, clear = legs.Outward( center, hipPos( ent, def ), plan.up )
        pricing.nowCenter = outward and center:Dot( outward )

    end
    pricing.nowOut, pricing.nowClear = outward, clear
    return pricing

end

-- 0 clear of the body, 1 under its middle, 2 fully across, from one body, see legs.Outward
local function crossed( outward, center, clear, spot )
    if not outward then return 0 end
    return math.Clamp( 1 - ( spot:Dot( outward ) - center ) / clear, 0, 2 )

end

-- what a foot costs on spot, for the leg price is for, see pricingFor
-- every choice between two spots goes through this, a planted foot is priced the same as where it'd step
-- weighed on distance alone, a painless spot a bit further from home lost, and closing in pulled the hind back up
local function footholdCost( price, spot, normal )
    local def, hipThen = price.def, price.hipThen
    local cost = support.FootholdPrice( spot:Distance( price.home ), normal.z )
    cost = cost + math.max( spot.z - hipThen.z, 0 ) / def.reach * ( footholdCfg.aboveHipCost[def.name] or 0 )

    local stretch = spot:Distance( hipThen ) / def.reach
    if stretch > footholdCfg.comfortableStretch then
        local past = ( stretch - footholdCfg.comfortableStretch ) / ( footholdCfg.tooStretched - footholdCfg.comfortableStretch )
        cost = cost + past * past * footholdCfg.overstretchCost

    end

    -- as the body is now, and where it's headed, whichever has it more across
    local across = math.max(
        crossed( price.thenOut, price.thenCenter, price.thenClear, spot ),
        crossed( price.nowOut, price.nowCenter, price.nowClear, spot )
    )
    return cost + across * footholdCfg.underBodyCost

end

-- the best foothold for the leg price is for, near home, with nothing between it and the hip
-- it has to be in reach from hipNow, and from where the hip's about to be
-- returns the spot, its surface normal, and its cost
-- every foothold in reach is priced, only the cheapest footholdsChecked are kept, cheapest first, and only those become Vectors
-- kept as numbers, the foothold's start in gathered, and its cost
local cheapestAt = {}
local cheapestCost = {}
local spotScratch = Vector( 0, 0, 0 )
local normalScratch = Vector( 0, 0, 0 )

local function findFoothold( ent, price, hipNow )
    local def, hipThen = price.def, price.hipThen
    local reach = def.reach * footholdCfg.tooStretched
    local reachSqr = reach * reach
    local count = footholds.Gather( hipThen, footholdCfg.tooFolded, reach, gathered )
    if count == 0 then return end

    local hx, hy, hz = hipNow.x, hipNow.y, hipNow.z
    local kept = 0
    for i = 0, count - 1 do
        local k = i * 6
        local x, y, z = gathered[k + 1], gathered[k + 2], gathered[k + 3]
        local dx, dy, dz = x - hx, y - hy, z - hz
        if dx * dx + dy * dy + dz * dz > reachSqr then continue end

        spotScratch:SetUnpacked( x, y, z )
        normalScratch:SetUnpacked( gathered[k + 4], gathered[k + 5], gathered[k + 6] )
        local cost = footholdCost( price, spotScratch, normalScratch )
        if kept == footholdCfg.footholdsChecked and cost >= cheapestCost[kept] then continue end

        -- full up, it takes the dearest's slot, then slides up past every dearer one
        local slot = math.min( kept + 1, footholdCfg.footholdsChecked )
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
    once it stabs it's committed, moved mid stab it'd swipe sideways
    a running step has no stab, it commits for the last of its step anyway, or it'd swipe sideways as it lands
--------------------------------------]]


-- 0 at the start of foot i's step, 1 once it's committed
local function closingProgress( ent, i, now )
    local duration = legs.StepDurationOf( ent, i )
    local _, stab = legs.StepTarget( ent, i )
    local commit = math.min( legs.StabStart( stab:Length(), duration ), 1 - footholdCfg.lockedLastShare )
    return legs.SinceStepStart( ent, i, now ) / duration / commit

end

local function closeIn( ent, i, def, plan, home, now )
    local progress = closingProgress( ent, i, now )
    if progress >= 1 then return end

    local hipThen = plannedHip( def, plan )
    local price = pricingFor( ent, def, plan, home, hipThen )
    local spot, normal, cost = findFoothold( ent, price, reachingFrom( ent, def, plan, hipThen ) )
    if not spot then
        if seen then seen[i].why = "stepping, nothing closer" end
        return

    end

    local to = legs.StepTarget( ent, i )
    if spot:Distance( to ) > footholdCfg.changeLandingDistance * ( 1 - progress ) then
        if seen then seen[i].why = "stepping, better spot out of range" end
        return

    end
    if cost > footholdCost( price, to, legs.FootNormal( ent, i ) ) - footholdCfg.changeLandingSavings then return end

    if seen then
        seen[i].why = "closed in"
        seen[i].retargetFrom = to

    end
    legs.Retarget( ent, i, spot, normal )

end

--[[------------------------------------
    Taking off mid step
    a foot stepping as the body leaves the ground set out on a swing for ground the body's leaving
    calm, that swing took over a second, the body fell through its path, and the leg folded up under it
    so it reaches for the landing instead, from wherever it is, once a flight, timed to land with the body
--------------------------------------]]

-- starts foot i on a step for the landing, from where it is mid swing, nothing if there's nowhere to land
local function reachForLanding( ent, i, def, plan, home, now )
    local hipThen = plannedHip( def, plan )
    local spot, normal = findFoothold( ent, pricingFor( ent, def, plan, home, hipThen ), reachingFrom( ent, def, plan, hipThen ) )
    if not spot then return end

    local step = {
        from = legs.FootPos( ent, i, now ),
        planted = false,
        fromAnchor = 0,
        anchor = 0,
        spot = spot,
        normal = normal,
        plan = plan,
        now = now,
    }
    legs.PlanSwing( ent, i, step )
    legs.SetStep( ent, i, step )

end

--[[------------------------------------
    Anchoring
    the brain says which feet need anchoring, and how hard, see legs.WantAnchors
    gripping, a wanted foot that's landed presses in, floor, wall or ceiling, it holds harder, see support.Assess
    impaled, it has to step for it, a long hard stab onto where it stands, see legs.SwingPoint
    while it's wanted it's an anchor, it only steps if it must, the spot ahead needs it where it is
    once it isn't wanted it's a normal foot again, its next step pulls it out first, slower out of an impale, see legs.PlanSwing
    only ever strategic, gripping every foot that pushed off anchored it mid sprint, a pushing foot holds by pressing in
--------------------------------------]]

-- it only grips once it's been landed gripAfterLandedSeconds, so a foot that's about to step on doesn't grip for nothing

--[[---
    legs.WantAnchors
    @desc Which feet the body needs anchored, and how hard, for where it's heading and what it's bracing for.
        The rest let go the next time they step.
    @param ent Entity
    @param wanted table, { [leg] = legs.Grip or legs.Impale }
---]]
function legs.WantAnchors( ent, wanted )
    ent.glee_StriderWantAnchors = wanted

end

--[[---
    legs.WantedAnchors
    @desc The feet last asked for anchored, see WantAnchors.
    @param ent Entity
    @return table, { [leg] = legs.Grip or legs.Impale }, never changed
---]]
function legs.WantedAnchors( ent )
    return ent.glee_StriderWantAnchors

end

local function wantedAnchor( ent, i )
    return legs.WantedAnchors( ent )[i] or 0

end

--[[------------------------------------
    What holds the body
--------------------------------------]]

--[[---
    legs.Holds
    @desc The feet holding the body up right now, for support.Assess, planted ones only.
    @param ent Entity
    @param now number
    @return table, { leg, pos, normal, entry, anchor } each, a new one
        entry, its spike axis dot into its surface, 1 straight in, see legs.AnchorHolds
        anchor, from legs.AnchorOf
---]]
function legs.Holds( ent, now )
    local feet = {}
    for i, def in ipairs( legs.Defs ) do
        local foot = legs.PlantedFoot( ent, i, now )
        if not foot then continue end
        local normal = legs.FootNormal( ent, i )
        local hip = hipPos( ent, def )
        local entry = -legs.SpikeAxis( hip, foot, legs.KneePole( ent, hip ), def ):Dot( normal )
        feet[#feet + 1] = { leg = i, pos = foot, normal = normal, entry = entry, anchor = legs.AnchorOf( ent, i, now ) }

    end
    return feet

end

--[[------------------------------------
    Debugging
--------------------------------------]]

-- left, right, hind
local legColors = { Color( 80, 160, 255 ), Color( 255, 90, 90 ), Color( 255, 220, 60 ) }
local white = Color( 255, 255, 255 )
local grey = Color( 140, 140, 140 )
local orange = Color( 255, 150, 0 )
local red = Color( 255, 0, 0 )
local green = Color( 0, 255, 0 )
local cyan = Color( 0, 255, 255 )

-- a leg drawn from its hip to its knee to its foot, white with room to bend, orange past comfortableStretch, red overstretched
local function drawLeg( ent, def, foot, duration )
    local hip = hipPos( ent, def )
    local knee, reached = legs.SolveKnee( hip, foot, legs.KneePole( ent, hip ), def.thigh, def.shin )

    local stretch = hip:Distance( foot ) / def.reach
    local color = stretch > footholdCfg.tooStretched and red or stretch > footholdCfg.comfortableStretch and orange or white
    debugoverlay.Line( hip, knee, duration, color, true )
    debugoverlay.Line( knee, reached, duration, color, true )
    if reached:DistToSqr( foot ) > 4 then
        debugoverlay.Line( reached, foot, duration, red, true )

    end
    return stretch

end

-- everything seen recorded this think, and the plan it was working to
local function drawSeen( ent, plan, aims, now, duration )
    -- the plan, the body there, down to its surface
    local surface = plan.pos - plan.up * plan.height
    debugoverlay.Cross( plan.pos, 12, duration, white, true )
    debugoverlay.Line( plan.pos, surface, duration, grey, true )
    -- down at the surface, the brain labels the spot itself
    debugoverlay.Text( surface, string.format( "plan, height %d, spread %.2f, step %d", plan.height, plan.spread, plan.gait.stepWhenThisFarFromRestingSpot ), duration, false )

    for i, def in ipairs( legs.Defs ) do
        local info = seen[i]
        local color = legColors[i]

        -- where it steps to, from where its hip will be, a pinned foot's is led round the turn
        local home = aims[i]
        debugoverlay.Line( plannedHip( def, plan ), home, duration, grey, true )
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
            local progress = closingProgress( ent, i, now )
            if progress < 1 then
                debugoverlay.Sphere( legs.StepTarget( ent, i ), footholdCfg.changeLandingDistance * ( 1 - progress ), duration, color, true )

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
    Setup
--------------------------------------]]

--[[---
    legs.Setup
    @desc Gives ent its legs, every foot dangling, they find footholds over the next few thinks.
        Run again on one that has them, it only adds what's missing, so this file autorefreshes onto striders already out.
    @param ent Entity
---]]
function legs.Setup( ent )
    if not ent.glee_StriderFeetSet then
        ent.glee_StriderFeetSet = true
        legs.SetupFeet( ent )

    end
    ent.glee_StriderNextTry = ent.glee_StriderNextTry or { 0, 0, 0 }
    ent.glee_StriderWantAnchors = ent.glee_StriderWantAnchors or {} -- see legs.WantAnchors
    ent.glee_StriderStepLanding = ent.glee_StriderStepLanding or {} -- [leg] = its step is for a landing, see Taking off mid step
    ent.glee_StriderStepLead = ent.glee_StriderStepLead or {} -- [leg] = the pin it stepped to free, false if none, see Pinning a turn

end

for _, ent in ipairs( legs.All() ) do legs.Setup( ent ) end

--[[------------------------------------
    Pinning a turn
    the foot sat furthest round behind its home holds the whole turn back, see the orientation's twistSlack
    it's ranked by how hard it's holding the turn back, not how far it is from home, so it goes before feet that only want to
    held back as far as it goes, it must step, anchored or not
    it steps ahead of its home, where the turn's taking it, so it isn't pinned again a moment later
--------------------------------------]]

-- how badly foot i needs to step to free the turn, 0 when it isn't the one holding it, past 1 it steps
local function pinNeed( plan, i )
    local pinned = plan.pinned
    if not pinned or pinned.leg ~= i then return 0 end
    return ( 1 - pinned.slack ) * 2

end

-- home led round the turn pin asks for, as far as that turn goes in a step
-- never more than a step from home, or it'd land, and step straight back
local function ledHome( home, plan, pin )
    local out = home - plan.pos
    local tangent = pin.axis:Cross( out )
    local radius = tangent:Length()
    if radius < 1 then return home end

    local gait = plan.gait
    local lead = math.min( pin.speed * gait.longestStepSeconds * radius, gait.stepWhenThisFarFromRestingSpot )
    tangent:Mul( lead / radius )
    return home + tangent

end

-- where each foot steps to, its home, led round the turn for the pinned foot, and for one stepping to free a pin
local function stepAims( ent, plan, now )
    local aims = {}
    local stepLead = ent.glee_StriderStepLead
    for i, home in ipairs( plan.homes ) do
        local pin = stepLead[i]
        if not legs.IsStepping( ent, i, now ) then
            pin = plan.pinned and plan.pinned.leg == i and plan.pinned

        end
        aims[i] = pin and ledHome( home, plan, pin ) or home

    end
    return aims

end

--[[------------------------------------
    Why a foot steps
    need is how badly, past 1 it steps
    one that must step goes before any that's only far from home, and needn't land anywhere cheaper than it is
    a hurried one is quick and low about it, it's overstretched, folded or dangling, see legs.PlanSwing
--------------------------------------]]

-- the body coming toward a foot out of reach, outOfReachKeptAtSpeed or faster, is coming down to it, it isn't lost
local function closingOn( hip, foot, velocity )
    local toFoot = foot - hip
    toFoot:Normalize()
    return toFoot:Dot( velocity ) > footholdCfg.outOfReachKeptAtSpeed

end

-- how badly foot i needs to step, and why, and grips it if it's wanted gripping and it's settled
-- foot, where it's planted, nil dangling, hipDist, from its hip
-- returns need, why, mustStep, hurried, and inPlace, it steps where it stands, to impale it
local function weighFoot( ent, i, plan, home, now, foot, hip, hipDist )
    if not foot then return 2, "dangling", true, true end

    local def = legs.Defs[i]
    local overstretched = hipDist > def.reach * footholdCfg.tooStretched
    -- mid bound, it landed ahead of the body, which is coming down onto it
    if overstretched and closingOn( hip, foot, plan.velocity ) then return 0, "reaching" end
    if overstretched then return 3, "overstretched", true, true end
    if hipDist < footholdCfg.tooFolded then return 3, "folded", true, true end

    local pinned = pinNeed( plan, i )
    -- holding the turn back, it goes, anchored or not, a foot that's stepping holds nothing
    if pinned > 1 then return pinned, "pinning the turn", plan.pinned.full end

    local want = wantedAnchor( ent, i )
    local anchor = legs.AnchorOf( ent, i, now )
    if want == 0 then
        return foot:Distance( home ) / plan.gait.stepWhenThisFarFromRestingSpot, anchor > 0 and "anchored, not needed" or "planted"

    end

    -- wanted, it holds where it is, a wanted foot only being reluctant stepped anyway, and the body waited on it forever
    if anchor >= want then return 0, "anchored" end
    if want == legs.Grip then
        local landedFor = legs.SinceStepStart( ent, i, now ) - legs.StepDurationOf( ent, i )
        if landedFor <= footholdCfg.gripAfterLandedSeconds then return 0, "planted, gripping" end
        legs.SetGripping( ent, i, true )
        return 0, "anchored"

    end
    -- landing, its steps are the body's, it impales once it's down
    if plan.landing then return 0, "planted, impaling once it's landed" end
    -- it has to come down on where it stands
    return 3, "impaling", true, false, true

end

--[[------------------------------------
    Stepping
--------------------------------------]]

-- one think of stepping, see legs.Think
-- aims, [leg] = where each foot steps to, see stepAims
local function stepLegs( ent, plan, aims, now )
    local gait = plan.gait
    local nextTry = ent.glee_StriderNextTry
    local stepLanding = ent.glee_StriderStepLanding
    local stepLead = ent.glee_StriderStepLead

    local closingIn = now >= ( ent.glee_StriderNextCloseIn or 0 )
    if closingIn then ent.glee_StriderNextCloseIn = now + footholdCfg.changeLandingSeconds end

    -- with a foot in the air, one nearly due follows it, once the last to lift is far enough through its step
    -- so the feet lift and land one after another, a gallop, all at once in the same think it pronked
    local youngest
    for i = 1, #legs.Defs do
        if legs.IsStepping( ent, i, now ) and not legs.IsDangling( ent, i ) then
            local through = legs.SinceStepStart( ent, i, now ) / legs.StepDurationOf( ent, i )
            youngest = math.min( youngest or through, through )

        end
    end
    local dueAt = 1
    if youngest and youngest >= gait.followAfterShare then dueAt = gait.stepWithOthersAtNeed end

    -- feet planted and in reach, holding the body up, as body.Held counts them
    local holding = 0
    local worstLeg, worstNeed, worstMust, worstHurried, worstHolds, worstInPlace = nil, dueAt, false, false, false, false

    for i, def in ipairs( legs.Defs ) do
        if legs.IsStepping( ent, i, now ) then
            if seen then seen[i].why = "stepping" end
            if plan.landing and not stepLanding[i] and not legs.IsDangling( ent, i ) then
                -- tried once, a foot with nowhere to land keeps the swing it has
                stepLanding[i] = true
                stepLead[i] = false
                searchLog = seen and seen[i].search
                reachForLanding( ent, i, def, plan, aims[i], now )
                searchLog = nil
                if seen then seen[i].why = "took off mid step" end

            -- an impale is set on where it was wanted, a better spot nearby isn't what it's for
            elseif closingIn and not legs.IsDangling( ent, i ) and not legs.IsImpaleStep( ent, i ) then
                searchLog = seen and seen[i].search
                closeIn( ent, i, def, plan, aims[i], now )
                searchLog = nil

            end
            continue

        end

        -- counted before anything skips it, a foot waiting to look again still holds
        local foot = legs.FootPos( ent, i, now )
        local hip = hipPos( ent, def )
        local hipDist = foot and hip:Distance( foot )
        local holds = foot ~= nil and hipDist <= def.reach
        if holds then holding = holding + 1 end

        if now < nextTry[i] then
            if seen then seen[i].why = "waiting to look again" end
            continue

        end

        -- far from its home, not its aim, a pinned foot led round the turn would want to step on that alone
        local need, why, mustStep, hurried, inPlace = weighFoot( ent, i, plan, plan.homes[i], now, foot, hip, hipDist )
        mustStep, hurried, inPlace = mustStep or false, hurried or false, inPlace or false
        if seen then seen[i].why, seen[i].need = why, need end

        -- a foot that must step goes before one that's only far from home
        -- and of those, one holding nothing first, it's free to go, one still holding might have to wait for it
        local freer = mustStep and not holds and worstHolds
        local sameRank = mustStep == worstMust and ( not mustStep or holds == worstHolds )
        if need > dueAt and ( mustStep and not worstMust or freer or sameRank and need > worstNeed ) then
            worstLeg, worstNeed, worstMust, worstHurried, worstHolds, worstInPlace = i, need, mustStep, hurried, holds, inPlace

        end
    end

    if not worstLeg then return end
    -- it lifts only while enough feet stay down to hold it, a foot holding nothing costs nothing to lift
    -- counted in feet, not in time, a step can take anything from a fraction of a second to over one
    -- a cap on feet in the air, with one more when any was overstretched, let a second lift under a long step, and one foot held it
    -- only a foot that's holding waits, one holding nothing has to go, or the feet left behind never catch up
    if worstHolds and holding - 1 < #legs.Defs - gait.feetLiftedAtOnce then
        if seen then seen[worstLeg].why = seen[worstLeg].why .. ", others stepping" end
        return

    end

    local def = legs.Defs[worstLeg]
    local hipNow = hipPos( ent, def )
    local foot = legs.FootPos( ent, worstLeg, now )
    local spot, normal, cost, price
    if worstInPlace then
        spot, normal = foot, legs.FootNormal( ent, worstLeg )

    else
        local hipThen = plannedHip( def, plan )
        searchLog = seen and seen[worstLeg].search
        price = pricingFor( ent, def, plan, aims[worstLeg], hipThen )
        spot, normal, cost = findFoothold( ent, price, reachingFrom( ent, def, plan, hipThen ) )
        searchLog = nil

    end

    -- a foot steps only if it lands cheaper than where it stands, priced the same way
    -- one that's only far from home, meaningfully cheaper, or it re-steps forever toward a home with no footholds near it, and the other legs never get a turn
    -- one that must step, any cheaper, without that, a pinned foot stepped to where it stood, still pinned, forever
    local gain = worstMust and 0 or gait.leastSavingsToStep
    local better = worstInPlace or spot and ( not foot or cost < footholdCost( price, foot, legs.FootNormal( ent, worstLeg ) ) - gain )
    if better then
        local step = {
            -- a dangling foot just reaches
            from = foot,
            planted = foot ~= nil,
            -- anchored, its step pulls it out first, see legs.PlanSwing
            fromAnchor = legs.AnchorOf( ent, worstLeg, now ),
            spot = spot,
            normal = normal,
            plan = plan,
            now = now,
            -- landing it's timed to the body instead
            hurried = worstHurried and not plan.landing,
            -- wanted anchored, it stabs in for it, a dangling foot just reaches, landing it's timed to the body, they anchor where they land after
            anchor = ( foot ~= nil and not plan.landing ) and wantedAnchor( ent, worstLeg ) or 0,
        }
        legs.PlanSwing( ent, worstLeg, step )
        legs.SetStep( ent, worstLeg, step )
        stepLanding[worstLeg] = plan.landing or false
        -- closing in, it keeps aiming ahead of the turn it stepped to free
        stepLead[worstLeg] = plan.pinned and plan.pinned.leg == worstLeg and plan.pinned or false
        if seen then seen[worstLeg].why = "stepped" end
        return

    end

    nextTry[worstLeg] = now + footholdCfg.retrySeconds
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
        forward, Vector, where it means to face, the hips and homes sit round that, see legs.PlannedHip
        facingUp, Vector, its up where it means to face
        homes, table, [leg] = where each foot would rest there, see legs.Homes
        pinned, table or nil, { leg, slack, full, axis, speed }, the foot holding this think's turn back, see Pinning a turn
---]]
function legs.Think( ent, plan )
    local now = CurTime()
    seen = legs.Debugging:GetBool() and { { search = {} }, { search = {} }, { search = {} } } or nil

    local aims = stepAims( ent, plan, now )
    stepLegs( ent, plan, aims, now )

    if seen then
        drawSeen( ent, plan, aims, now, 0.1 )
        seen = nil

    end
end
