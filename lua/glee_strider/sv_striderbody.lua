-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
terminator_Extras = terminator_Extras or {}

-- the strider's body, the forces on it, and how it moves from them
-- its legs are springs, held, they take its weight, bring its height in step with getting to the spot it's heading for, and carry it across toward it
-- damped hard it plants, quick it bounces, a foot it's leaving kicks off as it lifts, it's thrown, and its landing loads the next bound
-- nothing holding it, gravity has it, and it can't steer
-- the brain decides where it goes and how fast, sv_striderlegs.lua steps, this is what happens to the body in between
--
-- body.Held( ent, now ) for how many feet are holding it, body.Move( ent, state, move ) once a think, from the brain
local body = terminator_Extras.glee_StriderBody or {}
terminator_Extras.glee_StriderBody = body

local legs = terminator_Extras.glee_StriderLegs

local worldUp = Vector( 0, 0, 1 )
local hipPos = legs.HipPos

--[[------------------------------------
    Carrying the body
    the legs carry the body, it only moves or turns as fast as its planted feet let it
    turning swings the hips away from planted feet, so turning around is hard work, the legs have to shuffle round
    a planted foot only holds while its leg reaches it, a stepping one never does
--------------------------------------]]

-- never quite stops, a foot with nowhere better to step would hold it still forever
-- crawling, that foot overstretches, and then it steps anywhere, or lets go
local minSpeedFactor = 0.15
-- it can always try to aim any way, the legs only make it slow
local minTurnFactor = 0.25

-- a foot the body's flown out of reach of holds nothing, until the body comes back down to it
local function reaches( hip, def, foot )
    return hip:DistToSqr( foot ) <= def.reach * def.reach

end

-- 1 while every planted foot its hips are moving away from has room to bend, down to 0 as one nears full reach
-- hipMove( i, hip ) is the way hip i is moving, nil when it isn't
-- slackFrom is where, of a leg's reach, a foot starts holding it back, see legs.Gait
local function footSlack( ent, slackFrom, hipMove )
    local now = CurTime()
    local slack = 1
    for i, def in ipairs( legs.Defs ) do
        local foot = legs.PlantedFoot( ent, i, now )
        if not foot then continue end

        local hip = hipPos( ent, def )
        if not reaches( hip, def, foot ) then continue end
        local move = hipMove( i, hip )
        local fromFoot = hip - foot
        -- moving towards a foot gives it room, only the ones it's leaving behind hold it back
        if not move or fromFoot:Dot( move ) <= 0 then continue end

        local stretch = fromFoot:Length() / def.reach
        slack = math.min( slack, ( legs.Overstretched - stretch ) / ( legs.Overstretched - slackFrom ) )

    end
    return slack

end

-- how fast the body can move this way, minSpeedFactor to 1
local function speedFactor( ent, moveDir, gait )
    return math.Clamp( footSlack( ent, gait.slackFrom, function() return moveDir end ), minSpeedFactor, 1 )

end

-- how fast the body can turn this way, turn 1 left, -1 right, the same as speedFactor, for the hips swinging round it
local function turnFactor( ent, turn, gait )
    local center = ent:GetPos()
    local slack = footSlack( ent, gait.slackFrom, function( _, hip )
        local swing = worldUp:Cross( hip - center ) * turn
        if swing:LengthSqr() < 1 then return end
        swing:Normalize()
        return swing

    end )
    return math.Clamp( slack, minTurnFactor, 1 )

end

--[[---
    body.Held
    @desc How many feet are holding the body up, planted and in reach. None, and it's thrown, or falling.
    @param ent Entity
    @param now number
    @return number
---]]
function body.Held( ent, now )
    local count = 0
    for i, def in ipairs( legs.Defs ) do
        local foot = legs.PlantedFoot( ent, i, now )
        if foot and reaches( hipPos( ent, def ), def, foot ) then count = count + 1 end

    end
    return count

end

--[[------------------------------------
    Steering
    upright, facing what it's aiming at, or the way it's moving, it only tilts a little
--------------------------------------]]

local supportLean = 0.2 -- of the way to its support's up
local maxAimPitch = 12 -- degrees, nose up or down towards what it's aiming at
local turnSpeed = 3

local function steer( ent, state, moveDir, supportUp, gait, dt )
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
    local factor = math.abs( yawLeft ) > 1 and turnFactor( ent, yawLeft > 0 and 1 or -1, gait ) or 1
    ent:SetAngles( LerpAngle( math.min( dt * turnSpeed * factor, 1 ), myAng, wanted ) )

end

--[[------------------------------------
    The legs as springs
    held, the legs take its weight, and spring it along its support's up toward the height it should be at by now
    that's the spot's height, as far as it's come across toward it, not a measured one, near a wall the nearest surface is as often the wall as the floor
    across its support, the feet carry its velocity onto the brain's
    how damped the springs are is how quick it really is, calm they settle it without a bounce, flat out every landing rebounds
    a foot it's leaving kicks it up the moment it lifts, a quick spring carries that, out of reach of them all
    then nothing holds it, gravity brings it down, and the spring catches the landing, loading the next bound
--------------------------------------]]

-- per second squared, along up, a little over a bounce a second
local legStiffness = 56
local criticalDamping = 2 * math.sqrt( legStiffness )
-- of critical, calm it settles without a bounce, flat out every landing rebounds
local plantedDamping = 1
local bouncingDamping = 0.3
-- flat out, how hard a foot it's leaving kicks it up as it lifts, units per second
-- a kick, once a step, a standing push held it up 60 taller the whole time it ran, and it ran standing up
local topKick = 220
-- per second, how fast held feet bring its velocity across onto the brain's
-- the spots are on a 35 unit lattice, this keeps that grid out of how it moves
local footEase = 4

local slideTrResult = {}
local slideTrData = {
    start = Vector( 0, 0, 0 ),
    endpos = Vector( 0, 0, 0 ),
    mask = MASK_SOLID_BRUSHONLY,
    output = slideTrResult,
}

-- it's noclip, so with nothing holding it, it'd fall through the floor, it lands on the first brush it meets instead
local function slideOff( ent, velocity, dt )
    local myPos = ent:GetPos()
    slideTrData.start = myPos
    slideTrData.endpos = myPos + velocity * dt
    slideTrData.mins, slideTrData.maxs = ent:GetCollisionBounds()
    util.TraceHull( slideTrData )
    if not slideTrResult.Hit or slideTrResult.StartSolid then return end

    local into = velocity:Dot( slideTrResult.HitNormal )
    if into < 0 then velocity:Sub( slideTrResult.HitNormal * into ) end

end

-- whether a foot it's leaving behind, moving along moveDir, lifted off since the last think, the moment it pushes off
-- every step it sees is remembered in state.kickedFrom, so each kicks once
local function pushedOff( ent, state, moveDir, now )
    state.kickedFrom = state.kickedFrom or {}
    local kicked = false
    for i, def in ipairs( legs.Defs ) do
        if legs.IsDangling( ent, i ) or not legs.IsStepping( ent, i, now ) then continue end

        local start = now - legs.SinceStepStart( ent, i, now )
        if state.kickedFrom[i] == start then continue end
        state.kickedFrom[i] = start

        local from = legs.FootPos( ent, i, start )
        local hip = hipPos( ent, def )
        if from and ( hip - from ):Dot( moveDir ) > 0 and reaches( hip, def, from ) then kicked = true end

    end
    return kicked

end

-- how high along up it should be by now, the spot's height, as far as it's come across toward it
-- aimed at the spot itself, at speed a spot up on a roof ~500 ahead lifted it there at once, legs straight, and it stalled
-- along the 3D line between, a spot straight below never got any closer, it hung over it
local function heightByNow( from, to, myPos, up )
    local fromTo = to - from
    local total = ( fromTo - up * fromTo:Dot( up ) ):Length()
    local toGo = to - myPos
    local left = ( toGo - up * toGo:Dot( up ) ):Length()
    local t = total < 1 and 1 or math.Clamp( 1 - left / total, 0, 1 )
    return from:Dot( up ) + fromTo:Dot( up ) * t

end

--[[---
    body.Move
    @desc One think of the body moving, from the forces on it, see The legs as springs.
    @param ent Entity
    @param state table, the brain's, reads node, nodeFrom, held, aimPos and velocity, writes velocity, wantedSpeed and kickedFrom
    @param move table
        up, Vector, its support's up
        gait, table, from legs.Gait
        drive, number, how fast the brain wants it going
        bounce, number, 0 to 1, how quick it really is, 0 at a walk, 1 flat out
        dt, number, seconds since the last
        waiting, bool, holding still where it is
---]]
function body.Move( ent, state, move )
    local dt = move.dt
    local up = move.up
    local velocity = Vector( state.velocity )
    -- for drawBrain, what its feet carry it at, against what it's really doing, nil in the air
    state.wantedSpeed = nil

    if state.held == 0 then
        velocity:Add( physenv.GetGravity() * dt )
        slideOff( ent, velocity, dt )

    else
        local alongUp = velocity:Dot( up )
        local across = velocity - up * alongUp
        local wantedAcross = Vector( 0, 0, 0 )
        -- how far it is under where its legs hold it, along up
        local under = 0

        local node = state.node
        if node and not move.waiting then
            local myPos = ent:GetPos()
            local toNode = node.pos - myPos
            under = heightByNow( state.nodeFrom or node.pos, node.pos, myPos, up ) - myPos:Dot( up )
            local toAcross = toNode - up * toNode:Dot( up )
            local dist = toAcross:Length()
            if dist > 0.001 then
                local dir = toAcross / dist
                state.wantedSpeed = math.min( move.drive * speedFactor( ent, dir, move.gait ), dist / dt )
                wantedAcross = dir * state.wantedSpeed
                if pushedOff( ent, state, dir, CurTime() ) then alongUp = alongUp + topKick * move.bounce end

            end
        end

        across = LerpVector( 1 - math.exp( -dt * footEase ), across, wantedAcross )
        local damping = Lerp( move.bounce, plantedDamping, bouncingDamping ) * criticalDamping
        alongUp = alongUp + ( legStiffness * under - damping * alongUp ) * dt
        velocity = across + up * alongUp

    end

    state.velocity = velocity
    ent:SetLocalVelocity( velocity )
    steer( ent, state, velocity, up, move.gait, dt )

end
