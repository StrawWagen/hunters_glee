terminator_Extras = terminator_Extras or {}

-- the strider's brain, it heads for a carrot through spots its legs can hold it at
-- the carrot is the gunship's lesson, the hunt moves it every decide, it's never reached
-- every few hops it looks at the lattice points around it, and takes the cheapest one that's supported
-- greedy, so a deep enough dead end traps it, that's what the A* layer will be for
-- how high it stands is which spot it picks, its support caps it, what it needs picks within that
-- its support is the world's footholds plus its own feet, an anchored one lets it reach spots the world alone wouldn't hold it at
-- it picks as if any planted foot could be impaled, anchoring costs, so it leans toward spots that need less, then it waits for the ones it took
-- with no carrot, or close to it, it settles, onto the best height around it
-- a shove it sees coming, it digs its feet in for, see strider.ExpectForce, one it doesn't throws it, then it digs in, see strider.ApplyKick
-- it builds momentum where the going's firm and open, careful where it isn't, how angry it is caps how far it lets go
-- the body moves itself, from the forces on it, see sv_striderbody.lua, this decides where to and how fast
--
-- the hunt drives it, through SetCarrot, SetCrouchToSee, SetLook, SetUrgency, SetPace, SetWary, SetUnderfoot, SetStabTarget, SetWeave and SetWeak, see sv_striderhunt.lua, its guns through ExpectForce
-- the first strider out runs the glee_strider_onestrider_exists hook, the last one gone glee_strider_nostriders_exist, see Who's out
-- start reading at strider.Think, at the bottom, each block above it builds toward it
-- glee_test_strider spawns one where you're looking, glee_strider_goto sends every strider there, until the hunt has somewhere better
local strider = terminator_Extras.glee_Strider or {}
terminator_Extras.glee_Strider = strider

local support = terminator_Extras.glee_StriderSupport
local legs = terminator_Extras.glee_StriderLegs
local footholds = terminator_Extras.glee_StriderFootholds
local body = terminator_Extras.glee_StriderBody
local guns = terminator_Extras.glee_StriderGuns
local solid = terminator_Extras.glee_StriderSolid
local timing = terminator_Extras.glee_StriderTiming
local cfg = terminator_Extras.glee_StriderCfg
local speedCfg = cfg.Speed
local routeCfg = cfg.Route
local landingCfg = cfg.Landing
local peekCfg = cfg.Peek
local bodyCfg = cfg.Body
local surfaceCfg = cfg.Surface
local costCfg = cfg.Cost
local footholdCfg = cfg.Foothold
local kickCfg = cfg.Kick
local stabCfg = cfg.Stab

strider.Debugging = CreateConVar( "huntersglee_debug_strider", "0", { FCVAR_NONE }, "Draw the strider's body, legs and carrot?" )

-- clearance for the body moving between spots, under the support check's, so it fits through what that passed
local moveHull = Vector( 40, 40, 30 )

local worldUp = Vector( 0, 0, 1 )

--[[------------------------------------
    Speed
--------------------------------------]]

-- how fast it goes careful, and flat out, by its pace
local function speedRange( state )
    local pace = state.pace
    return Lerp( pace, speedCfg.walkSpeed, speedCfg.moveSpeed ), Lerp( pace, speedCfg.moveSpeed, speedCfg.runSpeed )

end

local function speedAt( state, momentum )
    local careful, flatOut = speedRange( state )
    return Lerp( momentum, careful, flatOut )

end

-- how much gravity presses it into a support with this up, 1 on flat ground, 0 on a wall or ceiling
local function pressedInto( up )
    return math.max( -up:Dot( physenv.GetGravity():GetNormalized() ), 0 )

end

--[[------------------------------------
    Where it looks
    the spots a pick weighs, every lattice spot close by, and with a carrot, a fan scattered out ahead
--------------------------------------]]

-- lookAheadSeconds, at speed it also looks ahead, spots only a few cells out, it re-picked every few thinks, and every greedy zig-zag bled its momentum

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

-- every distance out to lookCellsOut, not just the furthest
-- a wall holds it in a band ~100 deep, hops of only 3 cells could step clean over it
local hopOffsets = {}
for cells = 1, routeCfg.lookCellsOut do addRing( hopOffsets, cells ) end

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

-- the spots it weighs with a carrot, offsets from here, where it stands, snap them, see support.SnapToLattice
-- the glee helicopter's lessons, not its code
-- close, every lattice spot around it, the grid serves small moves in 3D perfectly
-- further, a fan of places scattered across its support, aimed halfway between where it's going and where it wants to be
--   the first tight on that, each next one wider, so a pick always has some of both, a hard cone could come up empty, and froze it
--   slow, it's scattered all around, the bias fades in with its real speed across, not how much it means to go
--   across, not through every height, scattered in 3D most of it landed up in the air or under the floor, and it crawled on the near grid
--   the height of each is the picker's, see pickNextNode, which takes every place to the height it wants there, so it follows slopes too
-- and always the spot straight toward the carrot, in 3D, the fan alone would never line up with it, and the spot it's already headed for, so it doesn't change its mind every pick
-- seed scatters the fan, see fanSeed
-- returns the offsets, and how far the fan's bias has faded in, 0 to 1
local function carrotOffsets( state, here, seed )
    local offsets = {}
    for k, offset in ipairs( hopOffsets ) do offsets[k] = offset end

    local toCarrot = state.carrot - here
    local carrotDist = toCarrot:Length()
    if carrotDist < 1 then return offsets, 0 end
    toCarrot:Div( carrotDist )

    local near = footholds.Cell * routeCfg.lookCellsOut
    local up = state.supportUp
    local velocity = legs.Across( state.velocity, up )
    local speed = velocity:Length()
    local range = math.max( speed * routeCfg.lookAheadSeconds, near * 2 )

    offsets[#offsets + 1] = toCarrot * math.min( range, carrotDist )
    if state.node then offsets[#offsets + 1] = state.node.pos - here end

    -- with the carrot straight up or down, and standing still, there's no way to aim, it scatters all round
    local aim = toCarrot - up * toCarrot:Dot( up )
    if aim:LengthSqr() > 0.0001 then aim:Normalize() end
    if speed > 1 then aim:Add( velocity / speed ) end
    if aim:LengthSqr() > 0.0001 then aim:Normalize() end
    local careful, flatOut = speedRange( state )
    local bias = math.Clamp( ( speed - careful ) / ( flatOut - careful ), 0, 1 )

    for i = 1, routeCfg.spotsPerLook do
        local s = seed + i
        local way = Vector( scattered( "glee_strider_x", s ) * 2 - 1, scattered( "glee_strider_y", s ) * 2 - 1, scattered( "glee_strider_z", s ) * 2 - 1 )
        way:Sub( up * way:Dot( up ) )
        way:Mul( Lerp( bias, 2, i / routeCfg.spotsPerLook ) )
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

-- how tall it stands by choice, uncrouched, taller the angrier or more hurt it is, half angry it's where its legs still have room to bend
-- angrier than that it looms, its legs working stretched
local function standingHeight( state )
    local comfort = legs.ComfortHeight()
    local urgency = state.urgency
    if urgency < 0.5 then return comfort - bodyCfg.calmBelowComfort * ( 1 - urgency * 2 ) end
    return math.min( comfort + bodyCfg.angryAboveComfort * ( urgency * 2 - 1 ), bodyCfg.highestHeight )

end

-- the height it wants at a spot, within what the support there can hold
-- looming, as tall as it's held, see standingHeight
-- wary, lower the more it means to go, nothing to fear, it strides through tall at any speed, see strider.SetWary
-- braced for a shove, as low, see strider.ExpectForce
-- weaving down, as low, see strider.SetWeave
-- and low enough its ball gun sees who it's aiming at, see Height as a weapon
local function wantedHeight( node, state )
    local crouch = math.max( state.momentum * state.wary, state.brace, state.weaving and 1 or 0 )
    return math.min( node.maxHeight, Lerp( crouch, standingHeight( state ), bodyCfg.lowestHeight + bodyCfg.runningHeightAboveLowest ), state.peekHeight or math.huge )

end

-- how far out it wants its feet, between its natural stance and as wide as the legs reach
-- bracing, wider the harder gravity levers it off, the weaker its support, the harder it's about to land, or be shoved, and striding, wider with momentum
-- never all the way, widestBraceShare, homes at the very edge leave a foot no slack, the moment the body moves the trailing one's overstretched
local function wantedSpread( state, plan, spot )
    local natural = legs.NaturalSpread( plan.height )
    local widest = math.max( legs.MaxSpread( plan ), natural )
    -- striding wide never goes past where the legs still bend
    natural = math.min( natural * plan.gait.stanceWidth, widest )
    local brace = math.Clamp( math.max( 1 - plan.up.z, 1 - spot.score, spot.brace or 0, state.brace ), 0, 1 )
    return Lerp( brace * routeCfg.widestBraceShare, natural, widest )

end

-- the body at a spot, for the legs to plan their feet around, see legs.Think, pinned is set once the body's turned
-- spot, pos, up, height and score, a node is one, and brace, 0 to 1, how hard it's about to land, see Landing
-- gait, legs.Gait's, at how fast it means to go, never how fast it is, slow steps hold it back and it'd never get going
local function planAt( state, spot, gait )
    -- every foot up at once is a bound, off a wall it's a fall
    if pressedInto( spot.up ) < bodyCfg.allFeetUpPressedIn then
        gait.feetLiftedAtOnce = math.min( gait.feetLiftedAtOnce, #legs.Defs - 1 )

    end
    local plan = {
        pos = spot.pos,
        up = spot.up,
        height = spot.height,
        velocity = state.velocity,
        gait = gait,
        forward = state.wantForward,
        facingUp = state.wantUp,
    }
    plan.spread = wantedSpread( state, plan, spot )
    return plan

end

-- the spot it's headed for, pulled back toward the body until it's at most this far ahead across its up
-- that's where the body will be as the feet land, at a run the spot it's headed for is far past it
-- planned around the spot, the feet reached for resting spots out of their range, and every one stepped constantly
local function nearerThan( myPos, node, most )
    local toNode = node.pos - myPos
    local across = legs.Across( toNode, node.up ):Length()
    if across <= most then return node end
    return { pos = myPos + toNode * ( most / across ), up = node.up, height = node.height, score = node.score, brace = node.brace }

end

--[[------------------------------------
    What it asks of its feet
    a planted foot can anchor, see sv_striderlegs.lua's Anchoring, and an anchored one holds it where the world alone wouldn't
--------------------------------------]]

-- its planted feet, anchored exactly as anchors has them, for support.Assess
-- hipOffsets, [leg] = its hip from the body's middle, nil keeps each foot's own
local function feetAnchored( feet, anchors, hipOffsets )
    local out = {}
    for k, foot in ipairs( feet ) do
        local hipOffset = hipOffsets and hipOffsets[foot.leg] or foot.hipOffset
        out[k] = { leg = foot.leg, pos = foot.pos, normal = foot.normal, entry = foot.entry, anchor = anchors[foot.leg] or 0, hipOffset = hipOffset }

    end
    return out

end

local noOffset = Vector( 0, 0, 0 )

-- each hip from the body's middle, turned the way it means to face, as the legs plan around it at a spot, see legs.PlannedHip
-- a spot it weighs, it's still turning toward that, the way it's turned now would reach from hips it won't have there
local function plannedHipOffsets( state )
    local facing = { pos = noOffset, forward = state.wantForward, facingUp = state.wantUp }
    local offsets = {}
    for i, def in ipairs( legs.Defs ) do
        offsets[i] = legs.PlannedHip( def, facing )

    end
    return offsets

end

-- a foot's anchor, by its digit in feetToAnchor's count
local levels = { [0] = 0, legs.Grip, legs.Impale }

-- the cheapest anchoring of its feet that holds it at node, the strongest hold breaking ties, see legs.AnchorCfg
-- a foot already anchored that hard costs nothing, it's there
-- returns node as they'd hold it, { [leg] = legs.Grip or legs.Impale }, and what that costs
-- the spots it weighs were picked with every foot impaled, so there's always an answer
-- a trailing foot can't reach the spot ahead, so it's never part of it, it's never anchored only to be dragged
-- hipOffsets, from plannedHipOffsets
local function feetToAnchor( node, feet, hipOffsets )
    local bestHeld, bestAnchors, bestCost
    local assessed = 0
    -- every foot none, gripping or impaled, counted in threes
    for combo = 0, 3 ^ #feet - 1 do
        local anchors, cost = {}, 0
        local rest = combo
        for _, foot in ipairs( feet ) do
            local anchor = levels[rest % 3]
            rest = math.floor( rest / 3 )
            if anchor > 0 then
                anchors[foot.leg] = anchor
                if foot.anchor < anchor then cost = cost + legs.AnchorCfg( anchor ).cost end

            end
        end

        if bestCost and cost > bestCost then continue end

        assessed = assessed + 1
        local held = support.Assess( node, feetAnchored( feet, anchors, hipOffsets ) )
        if not support.IsStandable( held ) then continue end
        if bestCost and cost == bestCost and held.score <= bestHeld.score then continue end

        bestHeld, bestAnchors, bestCost = held, anchors, cost

    end
    if timing.On then timing.Work( "feetToAnchor", assessed ) end
    return bestHeld, bestAnchors, bestCost

end
feetToAnchor = timing.Wrap( "feetToAnchor", feetToAnchor, function( _, feet ) return #feet .. " feet" end )

local allImpaled = setmetatable( {}, { __index = function() return legs.Impale end } )

--[[------------------------------------
    Picking where to go
--------------------------------------]]

-- the lattice spot it's standing at, every question about the ground under it asks about this one
-- above the height it'd stand at by choice, it's asked as if it stood there, see standingHeight
-- the spot nearest the body, mid bound, was up where the legs barely reach the floor, so it read as no support
-- and its footing, its runway, and every spot it picked from there, all failed at once
-- height, off what's holding it along up, nil when nothing's in reach
local function groundSpot( state, pos, up, height )
    local above = height and math.max( height - standingHeight( state ), 0 ) or 0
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

-- what a spot costs, past how far the ground under it is from the carrot, see Route in sh_stridercfg.lua
-- crouching is a choice it barely minds, standing taller than it wants is what costs
-- the same both ways, 200 units of progress paid for 200 too tall, and at speed it ran with its head in the air
-- a weak surface costs nothing at a full hold, nor past it, anchored feet hold past 1, rewarding that paid it to stay by them, and they never had a reason to step
-- not over its feet is a nudge, a pick makes ~200 of progress, so it leans toward standing over them without ever refusing a wall

-- carrot, nil when it's settling
-- from the ground under the spot, not the spot, so standing tall costs nothing on the way
-- from the spot, every unit taller was a unit further from a carrot on the floor, and it squatted over every one
local function spotCost( state, node, carrot )
    local cost = 0
    if carrot then
        cost = cost + ( node.pos - node.up * node.height ):Distance( carrot )

    end
    local over = node.height - wantedHeight( node, state )
    cost = cost + ( over > 0 and over * routeCfg.tooTallCostPerUnit or -over * routeCfg.tooLowCostPerUnit )
    cost = cost + math.max( 1 - node.score, 0 ) * routeCfg.weakSurfaceCost
    cost = cost + ( 1 - node.over ) * routeCfg.notOverFeetCost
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

-- a spot is a place, at the height it wants there, as groundSpot is for where it stands
-- too tall, it's taken down, further on was always worth standing taller for, and it ran with its head in the air
-- too low to stand at all, it's taken up, the fan lies flat, so going uphill its places are in the slope
-- low but standable stays, crouching is its choice, see spotCost
-- returns the lattice point to weigh instead of spot, nil to weigh spot, raw is its node
local function placedSpot( raw, spot, state )
    if not raw.up or raw.height == math.huge then return end

    local over = raw.height - wantedHeight( raw, state )
    if over > footholds.Cell * 0.5 or raw.height < bodyCfg.lowestHeight then
        return support.SnapToLattice( spot - raw.up * over )

    end
end

-- a pick's own GetNode and hull trace, timed apart from everyone else's, the work is spots that weren't scored yet
local pickGetNode = timing.Wrap( "pick GetNode", function( pos )
    if timing.On and not support.nodeCache[support.NodeKey( pos )] then timing.Work( "pick GetNode", 1 ) end
    return support.GetNode( pos )

end )
local pickTrace = timing.Wrap( "pick trace", util.TraceHull )

-- the cheapest supported spot around it that it can get to, anchoring included, nil when there's none, or they're still building
-- carrot, nil to settle, then where it is counts too, so it stays put once it's settled
-- the cheapest gripPricedSpots are priced with what anchoring them costs too, each is a few support.Assess, every way its feet could anchor
-- feet, from legs.Holds
-- candidates, a table to note every spot it weighed in, only when debugging
-- returns the spot as its feet would hold it, and how hard each has to anchor for that
local function pickNextNode( ent, state, carrot, feet, candidates )
    local myPos = ent:GetPos()
    local here = state.groundSpot
    -- any planted foot could be impaled by the time it moves, so a spot one anchor makes reachable is one it can pick
    local hipOffsets = plannedHipOffsets( state )
    local couldHold = feetAnchored( feet, allImpaled, hipOffsets )
    -- { raw, cost }, cheapest first
    local shortlist = {}

    local offsets = settleOffsets
    if carrot then offsets, state.fanBias = carrotOffsets( state, here, state.fanSeed or fanSeed() ) end

    -- scattered spots can snap onto the same one
    local weighed = {}
    state.weighedCount = 0
    for _, offset in ipairs( offsets ) do
        local spot = support.SnapToLattice( here + offset )
        local key = support.NodeKey( spot )
        if weighed[key] then continue end
        weighed[key] = true

        local raw = pickGetNode( spot )
        if not raw then continue end

        local moved = placedSpot( raw, spot, state )
        if moved then
            local movedKey = support.NodeKey( moved )
            local movedNode = not weighed[movedKey] and pickGetNode( moved )
            if movedNode then
                weighed[movedKey] = true
                raw = movedNode

            end
        end
        state.weighedCount = state.weighedCount + 1
        local node = support.Assess( raw, couldHold )

        local standable, why = support.IsStandable( node )
        if not standable then
            noteCandidate( candidates, node.pos, rejectedColor, why )
            continue

        end

        local cost = spotCost( state, node, carrot )
        local full = #shortlist == routeCfg.gripPricedSpots
        if full and cost >= shortlist[routeCfg.gripPricedSpots].cost then
            noteCandidate( candidates, node.pos, candidateColor, string.format( "%d", cost ) )
            continue

        end

        moveTrData.start = myPos
        moveTrData.endpos = node.pos
        pickTrace( moveTrData )
        if trResult.Hit then
            noteCandidate( candidates, node.pos, rejectedColor, string.format( "%d, path blocked", cost ) )
            continue

        end

        if full then
            local dropped = table.remove( shortlist )
            noteCandidate( candidates, dropped.raw.pos, candidateColor, string.format( "%d", dropped.cost ) )

        end
        local slot = #shortlist + 1
        while slot > 1 and shortlist[slot - 1].cost > cost do slot = slot - 1 end
        table.insert( shortlist, slot, { raw = raw, cost = cost } )

    end

    local best, bestAnchors, bestCost
    for _, listed in ipairs( shortlist ) do
        local held, anchors, anchorCost = feetToAnchor( listed.raw, feet, hipOffsets )
        local cost = spotCost( state, held, carrot ) + anchorCost
        if bestCost and cost >= bestCost then
            noteCandidate( candidates, held.pos, candidateColor, string.format( "%d, anchoring %d", cost, table.Count( anchors ) ) )
            continue

        end
        if best then noteCandidate( candidates, best.pos, candidateColor, string.format( "%d, anchoring %d", bestCost, table.Count( bestAnchors ) ) ) end
        best, bestAnchors, bestCost = held, anchors, cost

    end
    if timing.On then timing.Work( "pickNextNode", state.weighedCount ) end
    if not best then return end

    noteCandidate( candidates, best.pos, pickedColor, string.format( "took %d, anchoring %d", bestCost, table.Count( bestAnchors ) ) )
    return best, bestAnchors

end
pickNextNode = timing.Wrap( "pickNextNode", pickNextNode )

--[[------------------------------------
    Scoring ahead
    a spot's support is worked out the first time anything asks about it, and a pick asks about a hundred at once, that hitched
    the next pick is from the spot it's headed for, so on the way there it scores what that pick will ask about, a little each think
    it can't know exactly, it arrives a little off, faster or slower, but most spots still land on the same lattice points
--------------------------------------]]

-- after a pick, what the next one will weigh, from node, the spot it just took, toward carrot, nil settling
local function queueWarming( state, node, carrot )
    local here = groundSpot( state, node.pos, node.up, node.height )
    state.warmFrom = here
    state.warming = carrot and carrotOffsets( state, here, state.fanSeed ) or settleOffsets
    state.warmed = 0

end

-- scores the next few of the queued spots, and where each is taken to its height, see placedSpot
local function warmUp( state )
    local offsets = state.warming
    if not offsets then return end

    local giveUpAt = SysTime() + costCfg.scoringSecondsPerThink
    local i = state.warmed
    while i < #offsets and SysTime() < giveUpAt do
        i = i + 1
        local spot = support.SnapToLattice( state.warmFrom + offsets[i] )
        local raw = support.GetNode( spot )
        local moved = raw and placedSpot( raw, spot, state )
        if moved then support.GetNode( moved ) end

    end
    state.warmed = i
    if i >= #offsets then state.warming = nil end

end
warmUp = timing.Wrap( "warmUp", warmUp )

--[[------------------------------------
    Momentum
    how much it's let itself go, 0 to 1, its speed and its gait both come from it, see legs.Gait
    it isn't a mode, it builds over a couple of seconds while everything's in its favour, and bleeds fast when anything isn't
    firm footing under it, firm footing ahead for as far as it'd take to stop, heading straight
    the carrot's never a place to stop at, the hunt moves it on, so it never slows for it, only planting stops it
    firm is how strongly it's held, any surface, a slope doesn't weaken its footing, it makes stopping harder or easier
    the faster it goes the further ahead it looks, so it never builds more than it has room to stop from
    how angry it is caps it, calm it only ever strides, only angry or hurt does it truly go all out
--------------------------------------]]

-- 0 to 1, how firm the footing at node is, how strongly it's held there, from barely holding to as well as a floor
-- not which way up faces, an 18 degree slope cut its runway, and a wall never let it build at all
local function firmness( node )
    if not node or not node.up or not node.maxHeight then return 0 end
    return math.Clamp( ( node.score - surfaceCfg.leastHold ) / ( 1 - surfaceCfg.leastHold ), 0, 1 )

end

-- how far along dir it stays firm, out to range, spot by spot from pos, the spot it's standing at, see groundSpot
local function runwayClear( pos, dir, range )
    local hop = footholds.Cell * routeCfg.lookCellsOut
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
    local momentum = state.momentum
    -- flattened to the world instead of its support, going up a wall read as standing still
    local up = state.supportUp
    local velocity = legs.Across( state.velocity, up )
    local speed = velocity:Length()
    local node = state.node
    local why = state.momentumWhy

    local favour = 0
    if node and speed > 1 then
        local myPos = ent:GetPos()
        local dir = velocity / speed
        -- a little past the speed it's at, or it could never have room to build
        -- downhill gravity's with it, it needs more room, uphill it needs less
        local downhill = dir:Dot( physenv.GetGravity():GetNormalized() )
        local stopScale = math.max( 1 + downhill * speedCfg.downhillStopRoom, speedCfg.leastStopRoom )
        local stopDist = speedAt( state, math.min( momentum + 0.15, 1 ) ) * speedCfg.stopSeconds * stopScale

        local now = CurTime()
        if now >= ( state.nextRunway or 0 ) then
            state.nextRunway = now + speedCfg.clearAheadCheckSeconds
            state.runway = runwayClear( state.groundSpot, dir, stopDist )

        end

        local toNode = node.pos - myPos
        toNode:Sub( up * toNode:Dot( up ) )
        toNode:Normalize()

        why.footing = firmness( standing )
        why.runway = math.Clamp( ( state.runway or 0 ) / stopDist, 0, 1 )
        why.straight = math.Clamp( ( dir:Dot( toNode ) - 0.5 ) / 0.5, 0, 1 )
        favour = why.footing * why.runway * why.straight

    else
        table.Empty( why )

    end

    local allowed = favour * Lerp( state.urgency, speedCfg.calmMostMomentum, 1 )
    if allowed > momentum then
        momentum = math.min( allowed, momentum + speedCfg.momentumGainPerSecond * dt )

    else
        momentum = math.max( allowed, momentum - speedCfg.momentumLossPerSecond * dt )

    end
    state.momentum = momentum

end

--[[------------------------------------
    Landing
    in the air it can't steer, so where it comes down is already decided, the arc says where
    the feet go there, not to the next spot, and land as the body does, all of them at once
    the harder it's coming down, the wider it reaches, arms out, and the deeper it crouches, ready to take it
    the springs do the catching, see sv_striderbody.lua
--------------------------------------]]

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
    local catch = math.min( legs.ComfortHeight(), ( height or legs.ComfortHeight() ) - 10 )
    local reachDown = gravity:GetNormalized() * catch

    local from = myPos + reachDown
    for t = landingCfg.lookStepSeconds, landingCfg.lookAheadSeconds, landingCfg.lookStepSeconds do
        local to = myPos + velocity * t + gravity * ( 0.5 * t * t ) + reachDown
        arcTrData.start = from
        arcTrData.endpos = to
        util.TraceLine( arcTrData )
        if arcTrResult.Hit and not arcTrResult.StartSolid then
            local hitTime = t - landingCfg.lookStepSeconds * ( 1 - arcTrResult.Fraction )
            local normal = arcTrResult.HitNormal
            local into = -( velocity + gravity * hitTime ):Dot( normal )
            return {
                pos = arcTrResult.HitPos - reachDown,
                up = normal,
                height = catch,
                time = now + hitTime,
                brace = math.Clamp( ( into - landingCfg.softLandingSpeed ) / ( landingCfg.hardLandingSpeed - landingCfg.softLandingSpeed ), 0, 1 ),
            }

        end
        from = to

    end
end

-- the body coming down at touchdown, for the legs, the feet reach for it, all at once, landing as it does
local function landingPlan( state, touchdown, now )
    local spot = { pos = touchdown.pos, up = touchdown.up, height = touchdown.height, score = 1, brace = touchdown.brace }
    local plan = planAt( state, spot, legs.Gait( speedAt( state, state.momentum ) ) )
    plan.landing = true
    local gait = plan.gait
    -- every step lands as the body does, however far it reaches
    local landIn = math.Clamp( touchdown.time - now, landingCfg.soonestReachSeconds, landingCfg.latestReachSeconds )
    gait.shortestStepSeconds, gait.longestStepSeconds = landIn, landIn
    gait.feetLiftedAtOnce = #legs.Defs
    return plan

end

-- how crouched it shows, braced for the landing, see StandHeight
local function landingCrouch( touchdown )
    return Lerp( touchdown.brace, touchdown.height, bodyCfg.lowestHeight + landingCfg.deepestCrouchAboveLowest )

end

-- in the air, where it comes down, once a flight, and again if it's still up well past then
-- measured, its height when it left, or now
local function updateTouchdown( state, myPos, measured, now )
    if state.held > 0 then
        state.touchdown = nil

    elseif now >= ( state.nextTouchdown or 0 ) and ( not state.touchdown or now > state.touchdown.time + landingCfg.lookStepSeconds * 2 ) then
        state.touchdown = predictTouchdown( myPos, state.velocity, measured, now )
        -- an arc that meets nothing, it's still falling, it looks again, but not every think
        state.nextTouchdown = now + 0.25

    end
end

--[[------------------------------------
    Bracing for a shove
    what it's expecting crouches it and spreads its feet, see wantedHeight and wantedSpread
    and digs in the feet that'd slide, see strider.ExpectForce
--------------------------------------]]

-- every shove in state.forces, summed, nil when there's none
local function sumForces( forces )
    if not next( forces ) then return end
    local force = Vector( 0, 0, 0 )
    for _, shove in pairs( forces ) do force:Add( shove ) end
    return force

end

-- the anchors the spot needs, and the feet it impales against what it's expecting
-- a foot the shove presses into its surface holds by itself, any other would slide, so it comes down hard into it
-- only for a shove harder than the springs take, a landing's softLandingSpeed, under that it only crouches and spreads for it
-- any shove at all dug every foot in, a kick's brace easing off kept it re-impaling until it was gone, rooted
local function wantAnchors( ent, state, force, feet )
    if not force then
        legs.WantAnchors( ent, state.pickAnchors )
        return

    end

    local wanted = {}
    for leg, anchor in pairs( state.pickAnchors ) do wanted[leg] = anchor end
    local digsIn = force:Length() > landingCfg.softLandingSpeed
    local impaling = 0
    for _, foot in ipairs( feet ) do
        if digsIn and foot.normal:Dot( force ) >= 0 then
            wanted[foot.leg] = legs.Impale
            impaling = impaling + 1

        end
    end
    -- a shove that wants more in than would slide gets the next closest to sliding too
    local least = 0
    for _, count in pairs( state.leastImpaled ) do least = math.max( least, count ) end
    if impaling < least then
        local rest = {}
        for _, foot in ipairs( feet ) do
            if wanted[foot.leg] ~= legs.Impale then rest[#rest + 1] = foot end

        end
        table.sort( rest, function( a, b ) return a.normal:Dot( force ) > b.normal:Dot( force ) end )
        for i = 1, math.min( least - impaling, #rest ) do wanted[rest[i].leg] = legs.Impale end

    end
    -- one on its way down to impale isn't planted, it's still wanted, or it'd be called off mid stab
    local now = CurTime()
    for i = 1, #legs.Defs do
        if legs.IsImpaleStep( ent, i ) and legs.IsStepping( ent, i, now ) then wanted[i] = legs.Impale end

    end
    legs.WantAnchors( ent, wanted )

end

--[[------------------------------------
    Kicks
    a shove it didn't see coming, a blast, or its cannon's shot, see strider.ApplyKick
    only the hardest since the last think lands, a blast reaches its body and every piece of it at once
    then it braces, as for a shove a share of the kick's, easing off
    while it does, it's still taking the kick, any feet it impales come down one at a time, see plan.kicked in legs.Think
--------------------------------------]]

local function takeKick( ent, state, now )
    local kick = state.kick
    if kick then
        state.kick = nil
        state.velocity:Add( kick.push )
        body.Kick( state, kick.at - ent:GetPos(), kick.rock )

        -- a lighter kick right after a hard one doesn't cut its brace short
        local brace = kick.push * Lerp( state.weak, kickCfg.braceShare, kickCfg.weakBraceShare )
        local bracing = state.forces.kicked
        if not bracing or brace:LengthSqr() >= bracing:LengthSqr() then state.kickBraceFrom = { force = brace, time = now, seconds = kick.braceSeconds } end

    end

    local from = state.kickBraceFrom
    if not from then return end
    local left = 1 - ( now - from.time ) / from.seconds
    if left <= 0 then
        state.kickBraceFrom = nil
        strider.ExpectForce( ent, "kicked", nil )
        return

    end
    strider.ExpectForce( ent, "kicked", from.force * left )

end

--[[---
    strider.ImpaledFeet
    @desc How many of its feet are impaled, driven all the way in.
    @param ent Entity
    @return number
---]]
function strider.ImpaledFeet( ent )
    local now = CurTime()
    local count = 0
    for i = 1, #legs.Defs do
        if legs.AnchorOf( ent, i, now ) == legs.Impale then count = count + 1 end

    end
    return count

end

-- whether it holds still for its feet to anchor, for the spot it's heading to, or a shove it's braced for
-- a foot the spot needs lifting instead won't be holding it there at all, so it drops the spot, to pick again from scratch
-- unless it's lifting to come down on it, that's an impale on its way
local function waitingOnFeet( ent, state, force, feet, now )
    if not state.node then return false end

    local waiting = false
    for leg, anchor in pairs( legs.WantedAnchors( ent ) ) do
        if legs.AnchorOf( ent, leg, now ) >= anchor then continue end
        local lifted = legs.IsDangling( ent, leg ) or legs.IsStepping( ent, leg, now ) and not legs.IsImpaleStep( ent, leg )
        if lifted and state.pickAnchors[leg] then
            state.node = nil
            state.pickAnchors = {}
            state.nextSettle, state.nextPick = 0, 0
            wantAnchors( ent, state, force, feet )
            return false

        end
        waiting = true

    end
    return waiting

end

--[[------------------------------------
    Height as a weapon
    the engine strider's most menacing trick, it crouches until its gun sees under cover
    with something to aim at its ball gun can't see, it looks down through the heights it could crouch to, and caps the height it wants at the tallest that sees them
    a cap on what it wants, not a height it has to reach, every spot still has to hold it there
    the gun barely aims past level, so it's for peeking under, never for seeing over
    the spots it picks aren't priced by sight, that's a trace for each of ~100 a pick, so it only looks straight down under itself
--------------------------------------]]

-- crouched to see them, it holds that for holdSeconds
-- crouched, it sees them, so the next look said it didn't need to, and it stood back up, and lost them, twice a second

-- the tallest height under height, along up, the ball gun sees state.crouchToSee from, nil when it already does, or no height would
local function peekHeight( ent, state, height )
    local target = state.crouchToSee
    if not target or not height then return end

    local up = state.supportUp
    local gun = ent:LocalToWorld( guns.BallGunPivot )
    for h = height, bodyCfg.lowestHeight, -peekCfg.crouchStep do
        if terminator_Extras.PosCanSee( gun - up * ( height - h ), target, MASK_SOLID_BRUSHONLY ) then
            if h == height then return end
            return h

        end
    end
end

-- now and then, the height it crouches to, to see state.crouchToSee, held a while once it does
-- measured, its height now
local function updatePeek( ent, state, measured, now )
    if now < ( state.nextPeek or 0 ) then return end
    state.nextPeek = now + peekCfg.checkSeconds
    local peek = peekHeight( ent, state, measured )
    if peek then
        state.peekHeight = peek
        state.peekHoldUntil = now + peekCfg.holdSeconds

    elseif not state.crouchToSee or now >= ( state.peekHoldUntil or 0 ) then
        state.peekHeight = nil

    end
end

--[[------------------------------------
    Debugging
--------------------------------------]]

local white = Color( 255, 255, 255, 40 )
local cyan = Color( 0, 255, 255 )
local grey = Color( 140, 140, 140 )
local orange = Color( 255, 150, 0 )

-- the body, where it's headed and why, the carrot, and how high it is against how high it wants to be
local function drawBrain( ent, state, standing, height, duration )
    local myPos = ent:GetPos()
    local mins, maxs = ent:GetCollisionBounds()
    debugoverlay.BoxAngles( myPos, mins, maxs, ent:GetAngles(), duration, white )
    debugoverlay.Axis( myPos, ent:GetAngles(), 40, duration, true )
    -- where it means to face, the body's axis is sprung toward it
    debugoverlay.Line( myPos, myPos + state.wantForward * 120, duration, orange, true )
    debugoverlay.Line( myPos, myPos + state.wantUp * 60, duration, orange, true )

    -- one stack of lines above the body, each its own line, so they never overlap however it's turned
    local textPos = myPos + Vector( 0, 0, 90 )
    local standingText = standing and string.format( "max %d, score %.2f, over its feet %.2f", standing.maxHeight or 0, standing.score, standing.over or 0 ) or "no support built yet"
    local peek = state.peekHeight and string.format( ", crouching to %d to see them", state.peekHeight ) or ""
    debugoverlay.EntityTextAtPosition( textPos, 0, string.format( "height %d%s, standing %s", height, peek, standingText ), duration )

    -- across and along its support's up, as the springs and momentum measure it
    local velocity = state.velocity
    local up = state.supportUp
    local alongUp = velocity:Dot( up )
    local across = legs.Across( velocity, up ):Length()
    local carried = state.wantedSpeed and string.format( "feet carry it at %d of %d", state.wantedSpeed, speedAt( state, state.momentum ) ) or "in the air"
    if state.wantedSpeed and state.slowedBy then carried = carried .. ", slowed by " .. state.slowedBy end
    debugoverlay.EntityTextAtPosition( textPos, 1, string.format( "speed %d across, %d up, %s, held by %d", across, alongUp, carried, state.held ), duration )

    -- what's letting it build momentum, and what's holding it back, each 0 to 1, they multiply
    local why = state.momentumWhy
    debugoverlay.EntityTextAtPosition( textPos, 2, string.format( "momentum %.2f of %.2f, urgency %.2f, pace %.2f, weak %.2f", state.momentum, Lerp( state.urgency, speedCfg.calmMostMomentum, 1 ), state.urgency, state.pace, state.weak ), duration )
    debugoverlay.EntityTextAtPosition( textPos, 3, string.format( "footing %.2f runway %.2f straight %.2f",
        why.footing or 0, why.runway or 0, why.straight or 0 ), duration )

    -- how much the fan's leaning on where it's going, 0 scattered all round, and how many spots the last pick weighed, built ones
    debugoverlay.EntityTextAtPosition( textPos, 4, string.format( "fan bias %.2f, weighed %d", state.fanBias or 0, state.weighedCount or 0 ), duration )

    -- weaving down, and whether its feet are holding it still
    debugoverlay.EntityTextAtPosition( textPos, 5, ( state.weaving and "weaving down" or "weaving up" ) .. ( state.waitingOnFeet and ", waiting on its feet" or "" ), duration )

    local node = state.node
    if node then
        debugoverlay.Line( myPos, node.pos, duration, cyan, true )
        debugoverlay.Line( node.pos, node.pos - node.up * node.height, duration, grey, true )
        debugoverlay.Text( node.pos + Vector( 0, 0, 40 ), string.format( "next, height %d of max %d, wants %d, score %.2f, over its feet %.2f", node.height, node.maxHeight, wantedHeight( node, state ), node.score, node.over ), duration, false )

    end

    for _, candidate in ipairs( state.candidates or {} ) do
        debugoverlay.Cross( candidate.pos, 6, duration, candidate.color, true )
        debugoverlay.Text( candidate.pos, candidate.text, duration, false )

    end

    if state.carrot then
        debugoverlay.Sphere( state.carrot, 24, duration, cyan, true )
        debugoverlay.Line( myPos, state.carrot, duration, grey, true )

    end

    -- in the air, where it'll be caught, and how hard
    local touchdown = state.touchdown
    if touchdown then
        debugoverlay.Line( myPos, touchdown.pos, duration, orange, true )
        debugoverlay.Cross( touchdown.pos, 20, duration, orange, true )
        debugoverlay.Text( touchdown.pos, string.format( "touchdown in %.2f, brace %.2f", touchdown.time - CurTime(), touchdown.brace ), duration, false )

    end
end

--[[------------------------------------
    Who's out
    the terminator's, what only matters while a strider's out hooks in on the first and out on the last, so it costs nothing otherwise
    hook.Add( "glee_strider_onestrider_exists", ... ) and "glee_strider_nostriders_exist"
--------------------------------------]]

strider.Out = strider.Out or {} -- [ent] = true, every strider out
strider.OutCount = strider.OutCount or 0 -- as of the last count, kept through autorefresh so it doesn't run the hooks again

local function countOut()
    local count = 0
    for ent in pairs( strider.Out ) do
        if IsValid( ent ) then
            count = count + 1

        else
            strider.Out[ent] = nil

        end
    end

    local old = strider.OutCount
    strider.OutCount = count
    if count > 0 and old == 0 then
        hook.Run( "glee_strider_onestrider_exists" )

    elseif count == 0 and old > 0 then
        hook.Run( "glee_strider_nostriders_exist" )

    end
end

--[[------------------------------------
    Setup
--------------------------------------]]

--[[---
    strider.Setup
    @desc Gives a glee_strider its brain and legs, call once from its Initialize.
    @param ent Entity
---]]
function strider.Setup( ent )
    local state = ent.glee_StriderState or {}
    ent.glee_StriderState = state
    -- run again on one that has a brain, it only adds what's missing, so this file autorefreshes onto striders already out
    local fresh = {
        velocity = Vector( 0, 0, 0 ),
        momentum = 0, -- see Momentum
        momentumWhy = {}, -- what let it build momentum last think, for drawBrain
        urgency = 0, -- see strider.SetUrgency
        pace = 0, -- see strider.SetPace
        wary = 0, -- see strider.SetWary
        weaving = false, -- see strider.SetWeave
        weak = 0, -- see strider.SetWeak
        held = 0, -- how many feet are holding it up, see body.Held
        supportUp = Vector( 0, 0, 1 ), -- the way what's holding it pushes, as of the last think
        kickedFrom = {}, -- [leg] = the start of the last step it kicked off, see the body's pushedOff
        looks = {}, -- [name] = what it wants to face, see strider.SetLook
        forces = {}, -- [name] = a shove it's expecting, see strider.ExpectForce, kicked is a kick's brace, see Kicks
        leastImpaled = {}, -- [name] = how many feet it impales for that shove at least
        underfootPrey = {}, -- see strider.SetUnderfoot
        underfootSpare = {},
        brace = 0, -- 0 to 1, how hard it's bracing for them all
        pickAnchors = {}, -- [leg] = legs.Grip or legs.Impale, what the spot it's heading for needs of its feet
        spin = Vector( 0, 0, 0 ), -- radians a second, the body's, see body.Turn
        wantSpin = Vector( 0, 0, 0 ), -- how fast where it means to face is turning
        landing = {}, -- [leg] = the start of the step it's waiting to land, see the orientation's landings
        heardFeet = {}, -- [leg] = which step it last made each sound for, see Hearing its legs
    }
    for key, value in pairs( fresh ) do
        if state[key] == nil then state[key] = value end

    end
    -- which way its body points, and where it means to face, see body.Turn
    if not state.forward then
        state.forward, state.up = ent:GetForward(), ent:GetUp()
        state.wantForward, state.wantUp = ent:GetForward(), ent:GetUp()

    end
    legs.Setup( ent )
    solid.Setup( ent )
    strider.Out[ent] = true
    ent:CallOnRemove( "glee_striderout", function( removed )
        strider.Out[removed] = nil
        -- it's still valid this tick
        timer.Simple( 0, countOut )

    end )
    countOut()

end

for _, ent in ipairs( legs.All() ) do strider.Setup( ent ) end

--[[------------------------------------
    What the hunt sets
    see sv_striderhunt.lua, it sets these every decide
--------------------------------------]]

--[[---
    strider.SetCarrot
    @desc What it walks toward, set it again every decide, it's never reached, close to it, it settles over it.
        nil plants it, it settles where it is.
    @param ent Entity
    @param pos Vector or nil, anywhere, it walks the ground nearest it
---]]
function strider.SetCarrot( ent, pos )
    ent.glee_StriderState.carrot = pos

end

--[[---
    strider.SetUrgency
    @desc How angry or hurt it is, how far it lets its momentum build, see the Momentum block, and how tall it stands, see standingHeight.
    @param ent Entity
    @param urgency number, 0 calm, it only strides, to 1, it goes all out wherever the going allows
---]]
function strider.SetUrgency( ent, urgency )
    ent.glee_StriderState.urgency = math.Clamp( urgency, 0, 1 )

end

--[[---
    strider.SetPace
    @desc Which of its speeds it moves at, the terminator's, at ease it walks and moves, hurt or raging it moves and runs.
    @param ent Entity
    @param pace number, 0 walk to move, to 1 move to run, momentum picks within that
---]]
function strider.SetPace( ent, pace )
    ent.glee_StriderState.pace = math.Clamp( pace, 0, 1 )

end

--[[---
    strider.SetWary
    @desc How much what's around it can hurt it, wary, it crouches to run, at ease, it strides through tall.
    @param ent Entity
    @param wary number, 0 nothing to fear, to 1
---]]
function strider.SetWary( ent, wary )
    ent.glee_StriderState.wary = math.Clamp( wary, 0, 1 )

end

--[[---
    strider.SetWeave
    @desc Bob and weave, down it crouches as low as it runs, up it stands as tall as it would. The hunt flips it on a rhythm.
        A flip picks again at once, it doesn't wait to get where it was going.
    @param ent Entity
    @param down bool
---]]
function strider.SetWeave( ent, down )
    local state = ent.glee_StriderState
    if state.weaving ~= down then state.repickNow = true end
    state.weaving = down

end

--[[---
    strider.SetWeak
    @desc How spent its legs are. Weak, its springs go soft, a lifted foot's hip sags hard, landings jolt it, and kicks throw it, it rocks on every step.
        Each of those has a weak value beside its own in cfg.Body, and cfg.Kick's weakBraceShare.
    @param ent Entity
    @param weak number, 0 sound, to 1 barely holding itself up
---]]
function strider.SetWeak( ent, weak )
    ent.glee_StriderState.weak = math.Clamp( weak, 0, 1 )

end

--[[---
    strider.SetUnderfoot
    @desc Who it'd step on, and who it'd step round, see Underfoot. Its legs hit everyone alike, this is only where its feet go.
    @param ent Entity
    @param prey table, of entities, a foothold on them is cheaper, and it stabs down onto them
    @param spare table, of entities, a foothold on them is dearer, as much as it's steady, empty, it doesn't care
---]]
function strider.SetUnderfoot( ent, prey, spare )
    local state = ent.glee_StriderState
    state.underfootPrey, state.underfootSpare = prey, spare

end

--[[---
    strider.SetStabTarget
    @desc Who to skewer, the nearest foot stabs down on them, again and again, see Skewering in sv_striderlegs.lua.
    @param ent Entity
    @param target Entity or nil, nil stops
---]]
function strider.SetStabTarget( ent, target )
    ent.glee_StriderState.stabTarget = target

end

--[[---
    strider.SetCrouchToSee
    @desc Who it crouches until its ball gun sees, see Height as a weapon. Where the ball gun points is its own, which way it faces is SetLook's.
    @param ent Entity
    @param pos Vector or nil
---]]
function strider.SetCrouchToSee( ent, pos )
    ent.glee_StriderState.crouchToSee = pos

end

--[[---
    strider.SetLook
    @desc Something it wants to face, by name. Every want pulls at once, see What it wants to face in sv_striderorientation.lua.
    @param ent Entity
    @param name string, setting it again replaces it
    @param want table or nil, nil drops it
        axis, Vector, body local, unit, the part of the body that turns toward pos, Vector( 1, 0, 0 ) is its front
        pos, Vector, what it turns toward
        weight, number, turnCfg.gentleTurnRate or turnCfg.strongTurnRate
        turret, number or nil, 0 to 1, how much of it turns like a turret instead of straight there, see turretPull in sv_striderorientation.lua
        pitchUp, pitchDown, numbers, degrees from level its turret part looks, needed with turret
---]]
function strider.SetLook( ent, name, want )
    ent.glee_StriderState.looks[name] = want

end

--[[---
    strider.ExpectForce
    @desc A shove it sees coming, by name, it digs its feet in for it until it's dropped. Every one counts at once.
    @param ent Entity
    @param name string, setting it again replaces it
    @param force Vector or nil, world, how fast it'll throw the body, nil drops it
    @param leastImpaled number or nil, it impales at least this many feet for it, even ones the shove presses into, that'd hold by themselves
---]]
function strider.ExpectForce( ent, name, force, leastImpaled )
    local state = ent.glee_StriderState
    state.forces[name] = force
    state.leastImpaled[name] = force and leastImpaled or nil

end

--[[---
    strider.ApplyKick
    @desc A shove it didn't see coming, it's thrown, and spun about the point kicked, then braces a while, see Kicks.
    @param ent Entity
    @param kick table, a new one, it's kept
        at, Vector, world, the point kicked
        push, Vector, world, how fast the body's thrown
        rock, Vector, world, how fast the point's thrown, only its part across from the body's middle spins it, see body.Kick
        braceSeconds, number, how long it braces after, easing off
---]]
function strider.ApplyKick( ent, kick )
    local state = ent.glee_StriderState
    local was = state.kick
    if was and was.push:LengthSqr() >= kick.push:LengthSqr() then return end
    state.kick = kick

end

--[[------------------------------------
    Underfoot
    who its feet go for and round, the hunt says who, see strider.SetUnderfoot, the feet weigh it, see footholdCost in sv_striderlegs.lua
    it steps round who it'd spare only as much as it's steady, staggering, or coming down, it steps where it must
--------------------------------------]]

-- how steady it stands, 0 to 1, the support under it, nothing while it's thrown or landing
local function steadiness( state, standing )
    if state.kickBraceFrom or state.touchdown then return 0 end
    return standing and standing.score or 0

end

-- every one of them, as a box a foothold's on them inside, costing cost
local function addBoxes( boxes, things, cost, prey )
    local margin = Vector( stabCfg.underfootMargin, stabCfg.underfootMargin, stabCfg.underfootMargin )
    for _, thing in ipairs( things ) do
        if not IsValid( thing ) then continue end
        local mins, maxs = thing:WorldSpaceAABB()
        boxes[#boxes + 1] = { mins = mins - margin, maxs = maxs + margin, cost = cost, prey = prey }

    end
end

-- the plan's underfoot, see legs.Think
local function underfoot( state, standing )
    local boxes = {}
    addBoxes( boxes, state.underfootPrey, stabCfg.onPreyCost, true )
    local spareCost = stabCfg.onAllyCost * steadiness( state, standing )
    if spareCost > 0 then addBoxes( boxes, state.underfootSpare, spareCost, false ) end
    return boxes

end

--[[------------------------------------
    Hearing its legs
    a foot whooshes as it starts to stab in, steps as hard as it hit, and creaks held overstretched
    once each a step, what they sound like is in sh_stridercfg.lua
--------------------------------------]]

local function footfalls( ent, state, now )
    for i, def in ipairs( legs.Defs ) do
        local heard = state.heardFeet[i] or {}
        state.heardFeet[i] = heard
        if legs.IsDangling( ent, i ) then
            heard.stepping = nil
            continue

        end

        local start = legs.StepStart( ent, i )
        local to, stab = legs.StepTarget( ent, i )
        if legs.IsStepping( ent, i, now ) then
            heard.stepping = start
            -- a step with no stab never gets there, it glances in
            local duration = legs.StepDurationOf( ent, i )
            local length = stab:Length()
            if heard.whooshed ~= start and legs.SinceStepStart( ent, i, now ) / duration >= legs.StabStart( length, duration ) then
                heard.whooshed = start
                strider.StabFX( ent, to - stab, length )

            end
            continue

        end

        if heard.stepping == start then
            heard.stepping = nil
            strider.FootstepFX( ent, to, legs.FootNormal( ent, i ), legs.LandSpeed( ent, i ) )

        end
        if heard.creaked ~= start and legs.HipPos( ent, def ):Distance( to ) > def.reach * footholdCfg.tooStretched then
            heard.creaked = start
            strider.CreakFX( ent, to )

        end
    end
end

--[[------------------------------------
    Thinking
--------------------------------------]]

-- standing over the carrot, close across what holds it, and no further out from it than the legs hold the body
-- across, so standing tall over it counts, and the reach, so standing under one on the ceiling doesn't
local function closeToCarrot( state, pos )
    local up = state.supportUp
    local offset = pos - state.carrot
    local out = offset:Dot( up )
    if out < -routeCfg.settleWithin or out > bodyCfg.highestHeight + routeCfg.settleWithin then return false end

    offset:Sub( up * out )
    return offset:Length() < routeCfg.settleWithin

end

--[[---
    strider.Think
    @desc One think, picks its next spot when it's reached the last, moves the body, then the legs.
    @param ent Entity
---]]
function strider.Think( ent )
    local state = ent.glee_StriderState
    local dt = costCfg.thinkSeconds
    local myPos = ent:GetPos()
    local now = CurTime()
    state.held = body.Held( ent, now )
    local feetNow = legs.Holds( ent, now )
    takeKick( ent, state, now )

    -- a shove it's expecting crouches it and spreads its feet as a landing that hard would, before it picks
    local force = sumForces( state.forces )
    state.brace = math.Clamp( ( force and force:Length() or 0 ) / landingCfg.hardLandingSpeed, 0, 1 )

    -- how high it is, and over which spot, along the last think's up, what holds it only turns a little in one
    local measured = support.MeasureHeight( myPos, state.supportUp )
    state.groundSpot = groundSpot( state, myPos, state.supportUp, measured )
    updatePeek( ent, state, measured, now )
    updateTouchdown( state, myPos, measured, now )

    -- keeps the footholds ahead of it building, before it needs them
    -- and as far as it looks ahead at speed
    footholds.Request( myPos, support.MaxReach + math.max( footholds.Cell * routeCfg.lookCellsOut * 2, state.velocity:Length() * routeCfg.lookAheadSeconds + footholds.Cell * routeCfg.lookCellsOut ) )

    -- close to the carrot it settles over it, it's still there for when the hunt moves it on
    local carrot = state.carrot
    if carrot and closeToCarrot( state, myPos ) then carrot = nil end

    local node = state.node
    -- at speed it covers more than routeCfg.arrivedWithin a think, it could pass clean through and turn round for it
    local arriveWithin = math.max( routeCfg.arrivedWithin, state.velocity:Length() * dt * 1.5 )
    local arrived = not node or myPos:Distance( node.pos ) < arriveWithin
    -- mid bound, flying over it counts, it can't steer up there, it'd only come down and turn back for it
    if not arrived and state.held == 0 then
        local toNode = node.pos - myPos
        toNode:Sub( node.up * toNode:Dot( node.up ) )
        arrived = toNode:Length() < arriveWithin

    end
    local settling = not carrot and now >= ( state.nextSettle or 0 )
    -- a pick that found nothing tries again shortly, not every think, it weighs ~100 spots
    local heading = carrot and now >= ( state.nextPick or 0 )
    -- what it's weighing on changed under it, it doesn't wait to get where it was going, see strider.SetWeave
    local repick = state.repickNow
    if repick or arrived and ( heading or settling ) then
        state.repickNow = nil
        if settling then state.nextSettle = now + routeCfg.settleCheckSeconds end
        state.candidates = strider.Debugging:GetBool() and {} or nil
        local anchors
        node, anchors = pickNextNode( ent, state, carrot, feetNow, state.candidates )
        state.node = node
        if not node then state.nextPick = now + routeCfg.failedLookRetrySeconds end
        -- where it set off for it from, the springs hold it to the line between, see body.Move
        state.nodeFrom = myPos
        state.pickAnchors = anchors or {}

        state.fanSeed = fanSeed()
        if node then queueWarming( state, node, carrot ) end

    else
        -- not on a think that already picked, that's the hitch it's spreading out
        warmUp( state )

    end

    wantAnchors( ent, state, force, feetNow )

    local waiting = waitingOnFeet( ent, state, force, feetNow, now )
    state.waitingOnFeet = waiting -- for drawBrain
    node = state.node

    -- the support it's standing on, and its real height, not the height of the spot
    local standingNode = support.GetNode( state.groundSpot )
    local standing = standingNode and support.Assess( standingNode, feetNow )
    local supportUp = standing and standing.up or worldUp
    state.supportUp = supportUp
    local height = math.min( measured or bodyCfg.highestHeight, bodyCfg.highestHeight )
    local touchdown = state.touchdown
    -- in the air, it shows how crouched it'll catch itself, before it does
    local shownHeight = touchdown and landingCrouch( touchdown ) or height
    if math.abs( ent:GetStandHeight() - shownHeight ) > 2 then
        ent:SetStandHeight( shownHeight )

    end

    -- the feet go where it'll be as they land, toward where it's headed, in the air that's where it comes down
    -- a soft landing is just the springs, a bound of a gallop, its feet keep their own steps
    -- every bound landing them all at once with the body put them back in step, and the gallop pronked
    local drive = speedAt( state, state.momentum )
    local plan
    if touchdown and touchdown.brace > 0 then
        plan = landingPlan( state, touchdown, now )

    elseif node then
        local gait = legs.Gait( drive )
        plan = planAt( state, nearerThan( myPos, node, drive * gait.planAheadSeconds ), gait )

    else
        -- nowhere to go
        plan = planAt( state, { pos = myPos, up = supportUp, height = height, score = standing and standing.score or 1 }, legs.Gait( 0 ) )

    end
    plan.homes = legs.Homes( plan )

    -- how quick it really is, its springs bounce from it, not from how much it means to go
    -- only past the fastest it ever goes calm, calm it strides, it never bounds
    -- and only as much as gravity presses it into its support, a bound off a wall is a fall, off a ceiling worse
    local velocity = state.velocity
    local speedAcross = legs.Across( velocity, supportUp ):Length()
    local calmTop = speedAt( state, speedCfg.calmMostMomentum )
    local _, flatOut = speedRange( state )
    local pressedIn = pressedInto( supportUp )
    -- waiting on its feet, it still crouches toward its spot's height, a brace's, a weave's
    -- rising waits, a foot going in could be left overstretched
    local waitingDrop = waiting and node and math.min( node.height - height, 0 ) or 0
    local footPush = body.Move( ent, state, {
        up = supportUp,
        gait = plan.gait,
        drive = drive,
        bounce = math.Clamp( ( speedAcross - calmTop ) / ( flatOut - calmTop ), 0, 1 ) * pressedIn,
        dt = dt,
        waiting = waiting,
        waitingDrop = waitingDrop,
    } )
    body.Turn( ent, state, { up = supportUp, plan = plan, footPush = footPush, dt = dt } )
    plan.pinned = state.pinned
    plan.kicked = state.kickBraceFrom ~= nil
    plan.underfoot = underfoot( state, standing )
    local stabTarget = state.stabTarget
    plan.stabTarget = IsValid( stabTarget ) and stabTarget:Health() > 0 and stabTarget or nil
    updateMomentum( ent, state, standing, dt )
    legs.Think( ent, plan )
    footfalls( ent, state, now )
    solid.Think( ent, dt )

    if strider.Debugging:GetBool() then
        -- one think and a hair, drawn for two, every label left a ghost a step behind as it moved
        drawBrain( ent, state, standing, height, dt * 1.05 )
        if standingNode then support.DrawHold( standingNode, feetNow, dt * 1.05 ) end

    end

    if footholds.Debugging:GetBool() and now > ( state.nextFootholdDraw or 0 ) then
        state.nextFootholdDraw = now + 1
        footholds.DebugDraw( myPos, support.MaxReach, 1 )

    end
end
strider.Think = timing.Wrap( "strider.Think", strider.Think )

--[[------------------------------------
    Testing
--------------------------------------]]

concommand.Add( "glee_test_strider", function( ply )
    if not IsValid( ply ) or not ply:IsAdmin() then return end
    -- as the spawn menu does it
    scripted_ents.Get( "glee_strider" ):SpawnFunction( ply, ply:GetEyeTrace(), "glee_strider" )

end )

-- glee_strider_goto 1, to send them there angry, running
-- the carrot stays there until the hunt has somewhere better
concommand.Add( "glee_strider_goto", function( ply, _, args )
    if not IsValid( ply ) or not ply:IsAdmin() then return end
    local tr = ply:GetEyeTrace()
    local urgency = tonumber( args[1] ) or 0
    for _, ent in ipairs( legs.All() ) do
        strider.SetCarrot( ent, tr.HitPos )
        strider.SetUrgency( ent, urgency )
        strider.SetPace( ent, urgency )

    end
end )
