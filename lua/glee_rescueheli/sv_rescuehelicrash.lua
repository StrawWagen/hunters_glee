-- shot down in the open, the heli spins down to the ground, everyone aboard and on its rope still with it
-- against a wall it just blows up where it is
--
-- the engine only crashes a helicopter toward an info_target_helicopter_crash, and looks for one the moment it dies
-- so every hit that could kill it gets one, gone a tick later if it lived, start at SetupCrashing
local rescueHeli = terminator_Extras.glee_RescueHeli
local gleeVehicles = terminator_Extras.gleeVehicles

local crashSpeed = 1400
local spinSpeed = 260 -- degrees a second
local longestCrash = 10 -- seconds, then it blows up wherever it's got to

local driftSeconds = 1.5 -- it comes down about where it was already headed
local driftRandom = 500
-- the nearest player, or enemy, this close to there pulls it over, this much of the way
local landOnWithin = 2500
local landOnBias = 0.35

local landingBlastRadius = 450
local landingBlastDamage = 150

local spaceMaxs = Vector( rescueHeli.ObstacleHull, rescueHeli.ObstacleHull, 150 ) -- short, it hovers 200 over people
local spaceMins = -spaceMaxs

local function touchesWorld( pos, mins, maxs )
    return util.TraceHull( {
        start = pos,
        endpos = pos,
        mins = mins,
        maxs = maxs,
        mask = MASK_SOLID_BRUSHONLY,
    } ).Hit

end

-- still on its way down
function rescueHeli.IsCrashing( heli )
    local state = heli.glee_RescueHeliState
    return IsValid( state.crashPoint ) and not state.crashLanded

end

local function someoneToLandOn( heli, near )
    local closest
    local closestDist = math.huge
    for _, thing in ipairs( heli:EveryoneWithin( near, landOnWithin ) ) do
        if thing:Health() <= 0 then continue end
        if not thing:IsPlayer() and heli:Disposition( thing ) ~= D_HT then continue end
        if thing:IsPlayer() and heli:IgnoringPlayers() then continue end
        if thing:IsPlayer() and ( gleeVehicles.IsRiding( thing, heli ) or thing:GetNWEntity( "glee_RappelSourceEnt", NULL ) == heli ) then continue end

        local dist = thing:GetPos():Distance2D( near )
        if dist < closestDist then
            closest = thing
            closestDist = dist

        end
    end
    return closest

end

local function pickCrashPos( heli )
    local myPos = heli:GetPos()
    local drift = heli:GetVelocity() * driftSeconds + VectorRand() * driftRandom
    drift.z = 0
    local landAt = terminator_Extras.getFloorTr( myPos + drift ).HitPos

    local someone = someoneToLandOn( heli, landAt )
    if someone then landAt = LerpVector( landOnBias, landAt, someone:GetPos() ) end

    -- past the first thing in the way, or it'd hover over it
    local dir = ( landAt - myPos ):GetNormalized()
    local hitPos = util.TraceLine( {
        start = myPos,
        endpos = landAt + dir * 1000,
        mask = MASK_SOLID_BRUSHONLY,
    } ).HitPos
    return hitPos + dir * 300

end

local function land( heli, state )
    state.crashLanded = true
    hook.Remove( "Tick", heli )

    gleeVehicles.KillRiders( heli )
    util.BlastDamage( heli, heli, heli:GetPos(), landingBlastRadius, landingBlastDamage )
    heli:Fire( "SelfDestruct" ) -- dying already, nothing else hurts it
    SafeRemoveEntityDelayed( heli, 1 )

end

local function startCrashing( heli, state )
    rescueHeli.Scramble( heli )

    state.crashPoint:SetPos( pickCrashPos( heli ) )
    heli:SetSaveValue( "m_flPathMaxSpeed", crashSpeed )

    local mins, maxs = heli:GetCollisionBounds()
    mins = mins * 1.15
    maxs = maxs * 1.15
    local startedAt = CurTime()

    hook.Add( "Tick", heli, function( self )
        self:SetLocalAngularVelocity( Angle( 0, spinSpeed, 0 ) )

        local crashingFor = CurTime() - startedAt
        -- held up by something that isn't the world, someone's head
        local stopped = crashingFor > 1 and self:GetVelocity():Length() < 80
        if stopped or crashingFor > longestCrash or touchesWorld( self:GetPos(), mins, maxs ) then land( self, state ) end

    end )
end

-- its own grenades thrown back do a share of its health, whatever their damage says
local function couldKill( heli, dmgInfo )
    local inflictor = dmgInfo:GetInflictor()
    if IsValid( inflictor ) and inflictor:GetClass() == "grenade_helicopter" then return true end
    return dmgInfo:GetDamage() * 4 >= heli:Health() -- other hooks can still scale it up

end

-- call once, after the heli's state is made
function rescueHeli.SetupCrashing( heli )
    local state = heli.glee_RescueHeliState

    hook.Add( "EntityTakeDamage", heli, function( self, target, dmgInfo )
        if target ~= self then return end
        if IsValid( state.crashPoint ) or self:Health() <= 0 then return end
        if not couldKill( self, dmgInfo ) then return end
        if touchesWorld( self:GetPos(), spaceMins, spaceMaxs ) then return end

        local crashPoint = ents.Create( "info_target_helicopter_crash" )
        if not IsValid( crashPoint ) then return end
        crashPoint:SetPos( self:GetPos() )
        crashPoint:Spawn()
        self:DeleteOnRemove( crashPoint )
        state.crashPoint = crashPoint

        timer.Simple( 0, function()
            if not IsValid( self ) then return end
            if self:Health() > 0 then
                SafeRemoveEntity( crashPoint )
                return

            end
            startCrashing( self, state )

        end )
    end )
end
