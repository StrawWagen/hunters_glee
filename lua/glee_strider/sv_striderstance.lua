-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
-- where the strider's feet want to be, and how it steps there
-- the body at a plan is where its hips will be, the stance how wide its feet go, a home where each foot would rest
-- the gait is how it steps, from how much momentum it's built up
-- sv_striderlegs.lua picks the footholds and decides the steps, from these
local legs = terminator_Extras.glee_StriderLegs

local worldUp = Vector( 0, 0, 1 )

--[[------------------------------------
    The body at a plan
    the hips ride the body, which stays upright, facing where it aims
    the homes sit on its support, which can be a wall
    both are worked out here, in the same place, so a leg's home is always measured from its own hip
--------------------------------------]]

--[[---
    legs.HipPos
    @desc Where this leg's hip is now.
    @param ent Entity
    @param def table, from legs.Defs
    @return Vector
---]]
function legs.HipPos( ent, def )
    return ent:LocalToWorld( def.hip )

end

--[[---
    legs.PlannedHip
    @desc Where this leg's hip will be with the body at the plan, the body only moves, it doesn't turn to its support.
    @param ent Entity
    @param def table
    @param plan table, see legs.Think
    @return Vector
---]]
function legs.PlannedHip( ent, def, plan )
    local hip = legs.HipPos( ent, def )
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
legs.BendRoom = 0.82
local bendRoom = legs.BendRoom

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
        local depth = hipDepth( legs.PlannedHip( ent, def, plan ), plan )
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

-- with momentum a foot lands ahead of where it'd rest, by this much of its reach at most
local maxLead = 0.35

--[[---
    legs.HomePos
    @desc Where a foot would rest with the body at the plan, out by its stance, on whatever real surface the leg meets reaching there.
        With momentum it's led along the body's velocity, the foot lands ahead of where it'll be needed.
        The plane across up only exists on a flat floor or wall, at a corner it's imaginary, and a home on it can float in the air or sit inside the wall.
    @param ent Entity
    @param def table
    @param plan table, see legs.Think
    @return Vector
---]]
function legs.HomePos( ent, def, plan )
    local forward, left = legFrame( ent, plan.up )
    local hip = legs.PlannedHip( ent, def, plan )
    local home = hip - plan.up * hipDepth( hip, plan )
    home:Add( forward * ( def.stance.x * plan.spread ) )
    home:Add( left * ( def.stance.y * plan.spread ) )

    local lead = plan.velocity * plan.gait.lead
    lead:Sub( plan.up * lead:Dot( plan.up ) )
    local leadLimit = def.reach * maxLead
    if lead:LengthSqr() > leadLimit * leadLimit then
        lead:Normalize()
        lead:Mul( leadLimit )

    end
    home:Add( lead )

    local toHome = home - hip
    toHome:Normalize()
    homeTrData.start = hip
    homeTrData.endpos = hip + toHome * def.reach
    util.TraceLine( homeTrData )
    if homeTrResult.Hit and not homeTrResult.StartSolid then return homeTrResult.HitPos end
    return home

end

--[[------------------------------------
    Gait
    how it steps, from how much momentum it's built up, see the brain's Momentum block
    nothing here is a mode, every number slides with momentum
    with none it's careful, short steps, one foot at a time, braking as soon as a foot it's leaving loses room to bend
    built up, it strides, lands ahead of where it'll need the foot, lifts two at once and flies over part of a step
    leaving the ground between steps isn't the gait's, it's the body's springs, see sv_striderbody.lua
--------------------------------------]]

--[[---
    legs.Gait
    @desc How the legs step with this much momentum.
    @param momentum number, 0 to 1
    @return table, a new one
        lead, seconds of the body's velocity a foot lands ahead of its home
        stepDistance, how far a planted foot can be from its home before it steps
        minStepGain, how much cheaper a step that isn't urgent has to land, see footholdCost
        spacing, seconds between steps starting, at the soonest
        together, how many feet can be stepping at once
        slackFrom, of a leg's reach, where a foot it's leaving starts holding the body back
        stepDuration, seconds a step takes
        pullOut, seconds pulling an impaled foot out takes
        spread, times the stance it'd otherwise want
---]]
function legs.Gait( momentum )
    local m = math.Clamp( momentum, 0, 1 )
    local stepDistance = Lerp( m, 120, 240 )
    return {
        lead = m * 0.35,
        stepDistance = stepDistance,
        minStepGain = stepDistance * 0.5,
        spacing = legs.StepDuration * 0.3 * ( 1 - m ),
        together = m > 0.6 and 2 or 1,
        slackFrom = Lerp( m, bendRoom, 0.94 ),
        stepDuration = Lerp( m, legs.StepDuration, legs.StepDuration * 0.8 ),
        pullOut = Lerp( m, 0.3, 0.06 ),
        spread = 1 + m * 0.2,
    }
end
