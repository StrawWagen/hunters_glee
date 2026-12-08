-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
-- where the strider's feet want to be, and how it steps there
-- the body at a plan is where its hips will be, the stance how wide its feet go, a home where each foot would rest
-- the gait is how it steps, from how fast it means to go
-- sv_striderlegs.lua picks the footholds and decides the steps, from these
local legs = terminator_Extras.glee_StriderLegs
local footholds = terminator_Extras.glee_StriderFootholds
local cfg = terminator_Extras.glee_StriderCfg
local timing = terminator_Extras.glee_StriderTiming
local gaitCfg = cfg.Gait
local bodyCfg = cfg.Body
local footholdCfg = cfg.Foothold

--[[------------------------------------
    The body at a plan
    the hips ride the body, which can point any way, see sv_striderorientation.lua
    the homes sit on its support, which can be a wall
    both are worked out here, in the same place, so a leg's home is always measured from its own hip
--------------------------------------]]

--[[---
    legs.PlannedHip
    @desc Where this leg's hip will be with the body at the plan, facing where it means to, the same frame its home's in.
    @param def table
    @param plan table, see legs.Think
    @return Vector
---]]
function legs.PlannedHip( def, plan )
    local forward, up = plan.forward, plan.facingUp
    local hip = forward * def.hip.x
    hip:Add( up:Cross( forward ) * def.hip.y )
    hip:Add( up * def.hip.z )
    hip:Add( plan.pos )
    return hip

end

--[[---
    legs.Outward
    @desc Which way is out from the body for a leg, across up, so a foot's side of the body can be read.
        ( foot - center ):Dot( outward ) / clear is 1 once the foot's clear, 0 under the body's middle, below 0 once its leg's crossed under the body.
    @param center Vector, the body
    @param hip Vector, the leg's, with the body at center
    @param up Vector, the support's
    @return Vector or nil outward, nil when the hip's on the up axis and has no side
    @return number clear
---]]
function legs.Outward( center, hip, up )
    local outward = hip - center
    outward:Sub( up * outward:Dot( up ) )
    local hipOut = outward:Length()
    if hipOut < 1 then return nil, 1 end
    outward:Div( hipOut )
    return outward, hipOut + footholdCfg.clearOfBodyDistance

end

-- how far above the support's surface hip is, along up, with the body at the plan
local function hipDepth( hip, plan )
    local surface = plan.pos - plan.up * plan.height
    return ( hip - surface ):Dot( plan.up )

end

-- the stance's frame at a plan, up is the support's, forward is where the body means to face, flattened across it
-- the stance turns with the body, so turning around on a wall is hard work, the legs have to rearrange
-- where it means to face, not where it does, so a turn moves the homes first, and the feet step ahead of it
-- with the body's own front, feet only stepped once the turn had dragged them behind, and it pinned itself at a crawl
-- facing straight into or away from what it's on, there's no front left once it's flattened, so it's the body's own up flattened
-- upright against a wall, that's up the wall, a pitch toward something it aimed at flipped it, and put the hind up the wall
local function legFrame( plan )
    local up = plan.up
    local forward = Vector( plan.forward )
    forward:Sub( up * forward:Dot( up ) )
    if forward:LengthSqr() < 0.04 then
        forward = Vector( plan.facingUp )
        forward:Sub( up * forward:Dot( up ) )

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
    return 1 + math.Clamp( ( bodyCfg.standingTall - height ) / bodyCfg.standingTall, 0, 1 ) * bodyCfg.crouchedStanceWidening

end

-- the tallest it stands on a flat floor, natural stance, every leg still bent to comfortableStretch
-- standing as tall as the legs reach leaves them straight, any move overstretches one, and every step is a reaction
local function tallestComfortable()
    for height = bodyCfg.highestHeight, bodyCfg.lowestHeight, -5 do
        local bent = true
        for _, def in ipairs( legs.Defs ) do
            local below = height + def.hip.z
            local across = def.stance:Length() * legs.NaturalSpread( height )
            if math.sqrt( below * below + across * across ) > def.reach * footholdCfg.comfortableStretch then
                bent = false
                break

            end
        end
        if bent then return height end

    end
    return bodyCfg.lowestHeight

end

-- what it was last worked out from, it's only worked out again when one of them's tuned
local comfortFrom = {}
local comfortHeight

--[[---
    legs.ComfortHeight
    @desc The tallest it stands on a flat floor, with every leg still room to bend.
    @return number
---]]
function legs.ComfortHeight()
    local lowest, highest, stretch = bodyCfg.lowestHeight, bodyCfg.highestHeight, footholdCfg.comfortableStretch
    local tall, widening = bodyCfg.standingTall, bodyCfg.crouchedStanceWidening
    if comfortHeight and comfortFrom[1] == lowest and comfortFrom[2] == highest and comfortFrom[3] == stretch
        and comfortFrom[4] == tall and comfortFrom[5] == widening then
        return comfortHeight

    end
    comfortFrom[1], comfortFrom[2], comfortFrom[3], comfortFrom[4], comfortFrom[5] = lowest, highest, stretch, tall, widening
    comfortHeight = tallestComfortable()
    return comfortHeight

end

--[[---
    legs.MaxSpread
    @desc The widest the feet can spread with the body at this plan, every leg still bent to comfortableStretch, from its own hip.
    @param plan table, pos, up, height, forward and facingUp, see legs.Think
    @return number, times each leg's stance, 0 when a hip's too high for its foot to reach the surface at all
---]]
function legs.MaxSpread( plan )
    local widest = math.huge
    for _, def in ipairs( legs.Defs ) do
        local depth = hipDepth( legs.PlannedHip( def, plan ), plan )
        local across = math.sqrt( math.max( ( def.reach * footholdCfg.comfortableStretch ) ^ 2 - depth * depth, 0 ) )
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

-- the plane's home moved onto the real surface along up, keeping how far out it is, unchanged when there's none, or it's inside it
-- along the leg alone, a far foot's home under a tilted plane met the floor short, under the body, and it never reached out
local function ontoSurface( home, hip, def, plan )
    local depth = hipDepth( hip, plan )
    homeTrData.start = home + plan.up * depth
    homeTrData.endpos = home - plan.up * def.reach
    footholds.LegTrace( homeTrData )
    if homeTrResult.Hit and not homeTrResult.StartSolid then return homeTrResult.HitPos end
    return home

end

--[[---
    legs.HomePos
    @desc Where a foot would rest with the body at the plan, out by its stance, on the real surface under that, and short of it if the leg meets something first.
        With momentum it's led along the body's velocity, the foot lands ahead of where it'll be needed.
        The plane across up only exists on a flat floor or wall, at a corner it's imaginary, and a home on it can float in the air or sit inside the wall.
    @param def table
    @param plan table, see legs.Think
    @return Vector
---]]
function legs.HomePos( def, plan )
    local forward, left = legFrame( plan )
    local hip = legs.PlannedHip( def, plan )
    local home = hip - plan.up * hipDepth( hip, plan )
    home:Add( forward * ( def.stance.x * plan.spread ) )
    home:Add( left * ( def.stance.y * plan.spread ) )

    local lead = plan.velocity * plan.gait.landAheadSeconds
    lead:Sub( plan.up * lead:Dot( plan.up ) )
    local leadLimit = def.reach * footholdCfg.mostLandAheadOfReach
    if lead:LengthSqr() > leadLimit * leadLimit then
        lead:Normalize()
        lead:Mul( leadLimit )

    end
    home:Add( lead )
    home = ontoSurface( home, hip, def, plan )

    local toHome = home - hip
    toHome:Normalize()
    homeTrData.start = hip
    homeTrData.endpos = hip + toHome * def.reach
    footholds.LegTrace( homeTrData )
    if homeTrResult.Hit and not homeTrResult.StartSolid then return homeTrResult.HitPos end
    return home

end

--[[---
    legs.Homes
    @desc Every foot's home at the plan, worked out once a think, each is a trace. The turn and the steps both read these, see plan.homes in legs.Think.
    @param plan table, see legs.Think
    @return table, [leg] = Vector
---]]
function legs.Homes( plan )
    local homes = {}
    for i, def in ipairs( legs.Defs ) do
        homes[i] = legs.HomePos( def, plan )

    end
    return homes

end
legs.Homes = timing.Wrap( "legs.Homes", legs.Homes )

--[[------------------------------------
    Gait
    how it steps, from how fast it means to go, its numbers are Gait in sh_stridercfg.lua
    nothing here is a mode, every number slides between the speeds it's given
    standing with nowhere to go, it takes its time, every step a slow high impale
    walking it's careful, short steps, one foot at a time, braking as soon as a foot it's leaving loses room to bend
    running it strides, lands ahead of where it'll need the foot, lifts two at once and flies over part of a step
    leaving the ground between steps isn't the gait's, it's the body's springs, see sv_striderbody.lua
    from how fast it really went, slow steps held it back, so it stayed slow, and never got up to speed
--------------------------------------]]

--[[---
    legs.Gait
    @desc How the legs step at this speed, every row of Gait in sh_stridercfg.lua at it, see GaitSpeeds there.
    @param speed number, how fast it means to go, units a second, 0 with nowhere to go
    @return table, a new one, each of Gait's rows
---]]
function legs.Gait( speed )
    local speeds = cfg.GaitSpeeds
    -- which two speeds it's between, and how far from the first, held past the ends
    local below, above, along = 1, 1, 0
    if speed >= speeds[#speeds] then
        below, above = #speeds, #speeds

    elseif speed > speeds[1] then
        above = 2
        while speeds[above] <= speed do above = above + 1 end
        below = above - 1
        along = ( speed - speeds[below] ) / ( speeds[above] - speeds[below] )

    end

    local gait = {}
    for name, row in pairs( gaitCfg ) do
        gait[name] = Lerp( along, row[below], row[above] )

    end
    gait.feetLiftedAtOnce = math.Round( gait.feetLiftedAtOnce )
    return gait

end
