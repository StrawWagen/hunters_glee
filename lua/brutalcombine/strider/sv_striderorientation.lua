-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
terminator_Extras = terminator_Extras or {}

-- which way the strider's body points, any way at all, up at someone above it, upside down under an overhang
-- it has two, where it means to face, and where its body really is
-- what it wants turns where it means to face, every want is a direction and a weight, and they all pull at once
-- its legs drag that turn, and push back on a leg coming through the body, see The legs' say
-- held feet spring the body toward where it means to face, a landing, a lifted foot and its feet's push kick it off
-- nothing holding it, it keeps whatever spin it had, and it can't steer
-- forward and up vectors throughout, Euler angles break near upside down
--
-- body.Turn( ent, state, turn ) once a think, after body.Move, the hunt's wants come in through strider.SetLook
-- body.Kick( state, lever, velocity ) to kick the body off where it means to face
local body = terminator_Extras.glee_StriderBody
local legs = terminator_Extras.glee_StriderLegs
local cfg = terminator_Extras.glee_StriderCfg
local timing = terminator_Extras.glee_StriderTiming
local bodyCfg = cfg.Body
local turnCfg = cfg.Turn

--[[------------------------------------
    Turning vectors
--------------------------------------]]

-- v turned about unit axis by angle radians, a new vector
local function rotated( v, axis, angle )
    local c, s = math.cos( angle ), math.sin( angle )
    local out = v * c
    out:Add( axis:Cross( v ) * s )
    out:Add( axis * ( axis:Dot( v ) * ( 1 - c ) ) )
    return out

end

-- forward and up turned by spin, radians a second, for dt, kept square to each other
local function turned( forward, up, spin, dt )
    local rate = spin:Length()
    if rate < 0.000001 then return forward, up end

    local axis = spin / rate
    forward = rotated( forward, axis, rate * dt )
    forward:Normalize()
    up = rotated( up, axis, rate * dt )
    up:Sub( forward * up:Dot( forward ) )
    up:Normalize()
    return forward, up

end

-- a body local offset, in the world, with the body facing forward and up, a new vector
local function toWorld( v, forward, up )
    local out = forward * v.x
    out:Add( up:Cross( forward ) * v.y )
    out:Add( up * v.z )
    return out

end

--[[------------------------------------
    What it wants to face
    every want turns one of the body's own axes toward a direction, by its weight, for every radian it's off
    they all add into one turn, so a light one gives way to a heavy one, and two light ones meet halfway
    the hunt's come in through strider.SetLook, the rest are the body's own, see ownWants
--------------------------------------]]

-- it never turns faster than fastestTurn, every want pulling the same way would spin it round in a think

-- adds the pull turning axis toward dir to rate, weight for every radian it's off
-- other is any axis of the body square to axis, a dead opposite dir turns about the two's cross
local function pull( rate, axis, dir, weight, other )
    if weight <= 0 then return end
    local off = math.acos( math.Clamp( axis:Dot( dir ), -1, 1 ) )
    if off <= 0 then return end

    local about = axis:Cross( dir )
    if about:LengthSqr() < 0.000001 then about = axis:Cross( other ) end
    about:Normalize()
    rate:Add( about * ( off * weight ) )

end

-- adds the pull turning axis toward dir like a turret, yaw about turret.up, then pitch across it, weight for every radian off each way
-- pulled straight there, the quickest way round to someone behind and below was a somersault, nose down through underneath them
-- its pitch is held want.pitchUp and want.pitchDown degrees from level, its anims are made for looking level
-- turret.spinAbout, how fast it's already turning about up, straight behind either way's as near, it keeps turning the way it is
local function turretPull( rate, axis, dir, want, turret )
    local up = turret.up
    local axisFlat = axis - up * axis:Dot( up )
    local dirFlat = dir - up * dir:Dot( up )
    local axisFlatLen, dirFlatLen = axisFlat:Length(), dirFlat:Length()
    -- pointing along up there's no level to turn it round in
    if axisFlatLen < 0.01 or dirFlatLen < 0.01 then return end
    axisFlat:Div( axisFlatLen )
    dirFlat:Div( dirFlatLen )

    local yaw = math.atan2( up:Dot( axisFlat:Cross( dirFlat ) ), axisFlat:Dot( dirFlat ) )
    local behind = math.pi - math.rad( turnCfg.behindTieDegrees )
    if math.abs( yaw ) > behind and turret.spinAbout * yaw < 0 then
        yaw = yaw - math.pi * 2 * ( yaw > 0 and 1 or -1 )

    end
    rate:Add( up * ( yaw * want.weight ) )

    local level = math.asin( math.Clamp( dir:Dot( up ), -1, 1 ) )
    level = math.Clamp( level, -math.rad( want.pitchDown ), math.rad( want.pitchUp ) )
    local pitch = level - math.asin( math.Clamp( axis:Dot( up ), -1, 1 ) )
    rate:Add( axisFlat:Cross( up ) * ( pitch * want.weight ) )

end

-- the body's own wants, from what it's on and where it's going
local function ownWants( state, rate, supportUp, forward, up )
    local light = turnCfg.gentleTurnRate
    local sky = -physenv.GetGravity():GetNormalized()

    -- facing where it's going, across its support
    local velocity = legs.Across( state.velocity, supportUp )
    local speed = velocity:Length()
    if speed > 1 then
        pull( rate, forward, velocity / speed, light * math.min( speed / turnCfg.faceTravelFromSpeed, 1 ), up )

    end

    -- facing the wall it's on, a little, the footholds' up pulling hard stared up the wall
    local wall = 1 - math.abs( supportUp:Dot( sky ) )
    pull( rate, forward, -supportUp, light * wall, up )

    -- upright, on a floor, half as much on a wall, not at all under a ceiling
    -- looking at something, it never pulls its nose back down, the ball gun barely reaches past level, so the body has to tip up to it
    -- pulling against the look, it only got ~80% of the way up to someone above it
    local onTop = supportUp:Dot( sky )
    local upright = Vector( 0, 0, 0 )
    pull( upright, up, sky, light * ( 1 + onTop ) * 0.5, forward )
    if next( state.looks ) and forward:Dot( sky ) > 0 then
        -- only what turns about its front is left, its roll
        upright = forward * upright:Dot( forward )

    end
    rate:Add( upright )
    -- upside down, hanging from feet above it
    pull( rate, up, supportUp, light * math.max( -onTop, 0 ), forward )

end

-- how fast its wants turn where it means to face, radians a second, about the vector's own axis
local function wantedTurn( ent, state, supportUp )
    local forward, up = state.wantForward, state.wantUp
    local center = ent:GetPos()
    local rate = Vector( 0, 0, 0 )
    local turret = { up = supportUp, spinAbout = state.wantSpin:Dot( supportUp ) }
    for _, want in pairs( state.looks ) do
        local dir = want.pos - center
        if dir:LengthSqr() < 1 then continue end
        dir:Normalize()

        local axis = toWorld( want.axis, forward, up )
        local other = math.abs( axis:Dot( up ) ) < 0.9 and up or forward
        local calm = want.turret or 0
        pull( rate, axis, dir, want.weight * ( 1 - calm ), other )
        if calm > 0 then
            turretPull( rate, axis, dir, { weight = want.weight * calm, pitchUp = want.pitchUp, pitchDown = want.pitchDown }, turret )

        end
    end
    ownWants( state, rate, supportUp, forward, up )
    return rate

end

--[[------------------------------------
    The legs' say
    turning any way swings the hips off the planted feet, and twists the legs round, so it drags
    so turning around on a wall is hard work, the legs have to shuffle round
    the hips are only ~50 from the middle, a big pitch barely stretches a leg, but it twists them round as much as a yaw
    and a leg mustn't run through the body, the hips are on its underside, so a foot up past them would
    neither is a rule, the drag slows the turn, a leg coming through the body pushes it back
--------------------------------------]]

-- it can always try to turn any way, stretched legs only make it slow
-- a foot behind its resting spot never quite stops it, a foot with nowhere better to step would hold it forever

-- 1 while every planted foot sits round the body where its home does, down to 0 as turning about axis leaves one footBehindDegrees behind
-- against the home it steps to, so stepping there frees it
-- against the model's rest foot, a wide stance's home sat past footBehindDegrees from it, and the foot stepped in place forever
-- the home's round the body at the plan, the foot round the body now, so walking somewhere isn't twist
-- returns the slack, and the leg furthest behind, nil when none is
local function twistSlack( ent, axis, plan )
    local now = CurTime()
    local center = ent:GetPos()
    local slack, pinnedBy = 1, nil
    for i in ipairs( legs.Defs ) do
        if not body.Holding( ent, i, now ) then continue end

        local rests = plan.homes[i] - plan.pos
        rests:Sub( axis * rests:Dot( axis ) )
        local sits = legs.PlantedFoot( ent, i, now ) - center
        sits:Sub( axis * sits:Dot( axis ) )
        if rests:LengthSqr() < 1 or sits:LengthSqr() < 1 then continue end

        -- how far round it sits from where it rests, the way the body's turning, behind is positive
        local behind = -math.deg( math.atan2( rests:Cross( sits ):Dot( axis ), rests:Dot( sits ) ) )
        local footSlack = 1 - behind / turnCfg.footBehindDegrees
        if behind > 0 and footSlack < slack then slack, pinnedBy = footSlack, i end

    end
    return slack, pinnedBy

end

-- how fast it can turn about axis, turnCfg.slowestStretchedTurn or slowestFootBehindTurn to 1, the same as moving, for the hips swinging round it
-- returns that, and { leg, slack, full } when a foot left behind is what's holding it back, for the legs to step first
-- full, it's held back as far as it goes, see Pinning a turn in sv_striderlegs.lua
-- plan, the brain's, its homes are where the feet would rest
local function turnFactor( ent, axis, plan )
    local center = ent:GetPos()
    local stretch = body.FootSlack( ent, plan.gait.leavingFootHoldsBackAtStretch, function( _, hip )
        local swing = axis:Cross( hip - center )
        if swing:LengthSqr() < 1 then return end
        swing:Normalize()
        return swing

    end )
    stretch = math.Clamp( stretch, turnCfg.slowestStretchedTurn, 1 )
    local twist, pinnedBy = twistSlack( ent, axis, plan )
    local full = twist <= turnCfg.slowestFootBehindTurn
    twist = math.max( twist, turnCfg.slowestFootBehindTurn )
    local pinned = pinnedBy and twist < stretch and { leg = pinnedBy, slack = twist, full = full } or nil
    return math.min( stretch, twist ), pinned

end

-- a leg heading back toward the body past legThroughBodyFraction is coming through it, and pushes back as hard as strongTurnRate
-- standing, the feet are ~0.6 out, one crossed far under the body still ~0.3

-- adds every held leg's push back to rate, turning the body until the leg points back out of it
local function legsInTheWay( ent, state, rate )
    local now = CurTime()
    local center = ent:GetPos()
    for i, def in ipairs( legs.Defs ) do
        if not body.Holding( ent, i, now ) then continue end

        -- its hip with the body where it means to face
        local out = toWorld( def.hip, state.wantForward, state.wantUp )
        local toFoot = legs.PlantedFoot( ent, i, now ) - ( center + out )
        toFoot:Normalize()
        out:Normalize()
        local along = toFoot:Dot( out )
        if along >= turnCfg.legThroughBodyFraction then continue end

        local about = out:Cross( toFoot )
        if about:LengthSqr() < 0.000001 then continue end
        about:Normalize()
        rate:Add( about * ( ( turnCfg.legThroughBodyFraction - along ) * turnCfg.strongTurnRate ) )

    end
end

--[[------------------------------------
    Steering
    where it means to face, turned by its wants, as fast as its legs let it
    the foot holding the turn back is noted, state.pinned, for the legs to step first
--------------------------------------]]

-- turns where it means to face, held, nothing held it can't steer
local function steer( ent, state, turn )
    state.pinned = nil
    if state.held == 0 then
        state.wantSpin:Zero()
        return

    end

    local rate = wantedTurn( ent, state, turn.up )
    local speed = rate:Length()
    if speed > 0.001 then
        local axis = rate / speed
        local factor, pinned = turnFactor( ent, axis, turn.plan )
        rate:Mul( factor )
        -- the turn its wants ask for, before the legs slow it, the pinned foot steps ahead of that
        if pinned then pinned.axis, pinned.speed = axis, speed end
        state.pinned = pinned

    end
    legsInTheWay( ent, state, rate )
    speed = rate:Length()
    if speed > turnCfg.fastestTurn then rate:Mul( turnCfg.fastestTurn / speed ) end

    state.wantSpin = rate
    state.wantForward, state.wantUp = turned( state.wantForward, state.wantUp, rate, turn.dt )

end

--[[------------------------------------
    The body on its legs
    each held foot is a spring and damper at its hip, holding it where the hip would be with the body where it means to face
    stiff along its support's up, the leg takes the weight, soft across it, a leg pivots on its foot
    a lifted foot's hip loses what it was holding up, and sags under gravity, onto the other two
    a foot landing kicks its hip up off its support, the far side dips, then the springs ring it back
    its feet speeding it up, slowing it or turning it, its weight lags on the springs, the hips toward the push rise
    so it squats taking off, dips stopping, rolls out of a turn, and its feet catching the cannon's shove lift its nose
    the hind's hip is closest in, so it tips furthest, and slowest
    only its turning, The legs as springs carry its height
--------------------------------------]]

-- sidewaysStiffness is softer than hipStiffness, held as stiff across, its hips ~30 under its middle held its pitch so hard nothing sagged
-- a landing kicks its hip up by how fast the foot hit, see legs.LandSpeed
--   a walking step's stab hits at ~800, an impale ~2000, a jolt through the body, a running foot glancing in, its swing's speed

-- how hard the body is to turn, from how far out its hips are
local inertia = 0
for _, def in ipairs( legs.Defs ) do inertia = inertia + def.hip:LengthSqr() end

--[[---
    body.Kick
    @desc Kicks a point on the body, on top of how it's already turning. Held, it rings back to where it means to face.
    @param state table, the brain's
    @param lever Vector, world, from the body's middle to the point kicked
    @param velocity Vector, world, how fast that point starts moving, only its part across lever turns it
---]]
function body.Kick( state, lever, velocity )
    state.spin:Add( lever:Cross( velocity ) / lever:LengthSqr() )

end

-- every foot it's seen lift, landing, kicks its hip up off its support once, by how hard it stabbed in
-- state.landing, [leg] = the start of the step it's waiting for that foot to land from
local function landings( ent, state, supportUp, now )
    for i, def in ipairs( legs.Defs ) do
        if legs.IsDangling( ent, i ) then
            state.landing[i] = nil
            continue

        end

        local start = legs.StepStart( ent, i )
        if legs.IsStepping( ent, i, now ) then
            state.landing[i] = start

        elseif state.landing[i] == start then
            state.landing[i] = nil
            local kick = legs.LandSpeed( ent, i ) * Lerp( state.weak, bodyCfg.landingBump, bodyCfg.weakLandingBump )
            -- across its support, the part along it can't lift it
            local lever = toWorld( def.hip, state.forward, state.up )
            lever:Sub( supportUp * lever:Dot( supportUp ) )
            if lever:LengthSqr() > 1 then
                body.Kick( state, lever, supportUp * kick )

            end
        end
    end
end

-- turns the body, sprung toward where it means to face by its held feet
local function ride( ent, state, turn )
    local spin = state.spin
    local dt = turn.dt
    if state.held == 0 then
        spin:Mul( math.exp( -bodyCfg.airSpinDrag * dt ) )

    else
        local now = CurTime()
        local supportUp = turn.up
        landings( ent, state, supportUp, now )

        local accel = turn.footPush:Cross( supportUp ) * bodyCfg.pushTilt
        -- weak, a lifted foot's hip drops, and the others barely catch it, see strider.SetWeak
        local weak = state.weak
        local sagging = physenv.GetGravity():GetNormalized() * Lerp( weak, bodyCfg.liftedFootWeight, bodyCfg.weakLiftedFootWeight )
        local hipStiffness = Lerp( weak, bodyCfg.hipStiffness, bodyCfg.weakHipStiffness )
        local hipDamping = Lerp( weak, bodyCfg.hipDamping, bodyCfg.weakHipDamping )
        local sidewaysStiffness = Lerp( weak, bodyCfg.sidewaysStiffness, bodyCfg.weakSidewaysStiffness )
        local sidewaysDamping = Lerp( weak, bodyCfg.sidewaysDamping, bodyCfg.weakSidewaysDamping )
        -- the hips are held toward where they'd be, damped on how much faster they move than that
        local slip = spin - state.wantSpin
        for i, def in ipairs( legs.Defs ) do
            local lever = toWorld( def.hip, state.forward, state.up )
            local force = sagging
            if body.Holding( ent, i, now ) then
                local off = lever - toWorld( def.hip, state.wantForward, state.wantUp )
                local moving = slip:Cross( lever )
                local offUp = supportUp * off:Dot( supportUp )
                local movingUp = supportUp * moving:Dot( supportUp )
                force = offUp * -hipStiffness - movingUp * hipDamping
                force:Sub( ( off - offUp ) * sidewaysStiffness + ( moving - movingUp ) * sidewaysDamping )

            end
            accel:Add( lever:Cross( force ) / inertia )

        end
        spin:Add( accel * dt )

    end
    state.forward, state.up = turned( state.forward, state.up, spin, dt )

end

--[[---
    body.Turn
    @desc One think of the body turning, after body.Move, see the top of this file.
    @param ent Entity
    @param state table, the brain's, reads held, velocity, looks, landing and weak, writes wantForward, wantUp, wantSpin, forward, up, spin, and pinned, see turnFactor
        pinned also carries axis and speed, the turn its wants ask for before the legs slow it
    @param turn table
        up, Vector, its support's up
        plan, table, the legs', its gait and homes, see legs.Think
        footPush, Vector, how fast its feet changed its velocity across, per second, from body.Move
        dt, number, seconds since the last
---]]
function body.Turn( ent, state, turn )
    steer( ent, state, turn )
    ride( ent, state, turn )
    ent:SetAngles( state.forward:AngleEx( state.up ) )

end
body.Turn = timing.Wrap( "body.Turn", body.Turn )
