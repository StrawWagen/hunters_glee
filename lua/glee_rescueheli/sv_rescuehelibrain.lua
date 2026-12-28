-- the rescue heli's brain, tasks, run by terminator-hunter's task runner, see its terminator_sharedbrain/sv_tasks.lua
-- rescue_handler reads who needs saving, and who needs shooting, every think, then one movement_ task flies it
-- start at movement_handler, it picks someone up, or looks for someone to, until it's time to go
-- enemies, steering, looking around and leaving are every flier's, see terminator-hunter's entities/terminator_bigflier_base.lua
--
-- its class's MyTasks, saving this file reaches the heli that's out, see Tasks.Refresh at the bottom
local rescueHeli = terminator_Extras.glee_RescueHeli
local gleeVehicles = terminator_Extras.gleeVehicles

local tasks = rescueHeli.Tasks or {}
rescueHeli.Tasks = tasks
table.Empty( tasks )

local debugging = rescueHeli.Debugging

local heli_RopeOriginOffset = Vector( -7.1, 50.8, -40.5 )

local function heliManageRope( self, state )
    local rapelling = IsValid( self.glee_RappelRopeStartProp )

    -- still rescuing, valid target too
    if not state.leaving and IsValid( state.currentRescueTarget ) then
        local nextRappelRope = state.nextRappelRope or 0
        if not rapelling and CurTime() >= nextRappelRope then
            local distToRescue = self:GetPos():Distance( state.currentRescueTarget:GetPos() )
            if distToRescue < glee_RappelSettings.ropeDropFromVehicleLength then
                state.nextRappelRope = CurTime() + 5
                DropRappelRopeFromVehicle( self, heli_RopeOriginOffset )

            end
        end
    -- lost our target, rescued everyone, basically time to leave
    elseif rapelling then
        RemoveRappelRopeFromVehicle( self )

    end
end

local function heliManageAngering( self, state )
    -- or nothing on the map would ever calm down
    if not self.RescuesPlayers then return end
    if CurTime() < state.nextAngerEverything then return end
    state.nextAngerEverything = CurTime() + 10

    rescueHeli.AngerEverything()

end

--[[------------------------------------
    Its missiles
--------------------------------------]]

local friendsHoldFireWithin = 1250

-- someone it likes, alive, near enough to get caught in it
local function friendsAround( self, enemy )
    for _, thing in ipairs( self:EveryoneWithin( enemy:GetPos(), friendsHoldFireWithin ) ) do
        if thing ~= enemy and thing:Health() > 0 and self:Disposition( thing ) == D_LI then return true end

    end
    return false

end

local function heliManageMissileAttacking( self, state, enemy )
    if CurTime() < state.nextMissileFire then return end
    if enemy:Health() <= 0 then return end

    -- worth it first, then whether it's safe
    if not self:WorthABigShot( enemy ) then return end
    if friendsAround( self, enemy ) then return end

    local missiles = state.missiles
    if not missiles or #missiles == 0 then return end
    for _, missile in ipairs( missiles ) do
        if not IsValid( missile ) then continue end
        if not IsValid( missile:GetParent() ) then continue end
        if not terminator_Extras.PosCanSeeComplex( missile:GetPos(), enemy:GetPos(), { self, missile } ) then continue end

        local missilesPreUnparentedPos = missile:GetPos()
        missile:SetParent( NULL )
        missile:SetPos( missilesPreUnparentedPos )
        missile:SetCollisionGroup( COLLISION_GROUP_PROJECTILE )

        local dirToEnemy = terminator_Extras.dirToPos( missilesPreUnparentedPos, enemy:GetPos() )
        missile:SetAngles( dirToEnemy:Angle() )

        terminator_Extras.ParentedDetailFallOff( self, missile )

        missile:MissileActivate()
        state.nextMissileFire = CurTime() + 15
        break

    end
end

local vecUp400 = Vector( 0, 0, 400 )
local vecUp200 = Vector( 0, 0, 200 )

local function heliLookForFlares( self, state )
    local myPos = self:GetPos()
    local flares = {}
    local allFlares = ents.FindByClass( "termhunt_flare" )
    local allSignalFlares = ents.FindByClass( "termhunt_signalflare" )
    terminator_Extras.tableAdd( flares, allFlares )
    terminator_Extras.tableAdd( flares, allSignalFlares )

    if #flares > 0 then
        local positions = {}
        for _, flare in ipairs( flares ) do
            positions[flare] = flare:GetPos()

        end
        table.sort( flares, function( a, b )
            return myPos:Distance( positions[a] ) < myPos:Distance( positions[b] )

        end )
        for i = 1, math.min( #flares, 5 ) do
            local flare = flares[i]
            if not IsValid( flare ) then continue end
            if not self:Visible( flare ) then continue end
            state.lastSawAFlarePos = positions[flare] + vecUp200

            if debugging:GetBool() then
                debugoverlay.Line( myPos, state.lastSawAFlarePos, 1, Color( 255, 0, 255 ), true )

            end
            return

        end
    end
end

--[[------------------------------------
    Reading the rescue
--------------------------------------]]

-- picks who to go get, on the state
--   currentRescueTarget, nil when there's nobody it can get to
--   lastSawARescueTargetPos, where the last one was
local function heliManageRescueTarget( self, state )
    -- nobody to go get, it still checks out flares
    if not self.RescuesPlayers or self:IgnoringPlayers() then
        state.currentRescueTarget = nil
        state.lastSwitchRescueTarget = 0
        state.lastSawARescueTargetPos = nil
        return

    end

    local rescueTarget = state.currentRescueTarget
    local lastSwitchRescueTarget = state.lastSwitchRescueTarget or 0
    local myPos = self:GetPos()

    local validRescueTarget = IsValid( rescueTarget ) and rescueTarget:Alive()
    local visibleRescueTarget = validRescueTarget and self:Visible( rescueTarget )
    local oldValidSpeedyRescueTarget = validRescueTarget and ( CurTime() - lastSwitchRescueTarget ) > 20 and rescueTarget:GetVelocity():Length() >= 400
    local trySwitchRescueTarget = not validRescueTarget or not visibleRescueTarget or oldValidSpeedyRescueTarget
    local obscuredRescueTarget = validRescueTarget and not visibleRescueTarget and myPos:Distance( rescueTarget:GetPos() ) > 3500
    local rescuedRescueTarget = validRescueTarget and gleeVehicles.IsRiding( rescueTarget, self )
    local badRescueTarget = not validRescueTarget or obscuredRescueTarget or rescuedRescueTarget

    if validRescueTarget and visibleRescueTarget then
        state.lastSawARescueTargetPos = rescueTarget:GetPos()

    end
    if badRescueTarget then
        state.currentRescueTarget = nil
        state.lastSwitchRescueTarget = 0

    end
    if not trySwitchRescueTarget then return end

    local closest
    local closestDist = math.huge
    for _, ply in player.Iterator() do
        if not ply:Alive() then continue end
        if rescueHeli.WontRescue( self, ply ) then continue end
        local plysPos = ply:GetShootPos()
        local dist = myPos:Distance( plysPos )
        if dist > closestDist then continue end
        if not terminator_Extras.PosCanSeeComplex( myPos, plysPos, self ) then continue end
        if gleeVehicles.IsRiding( ply, self ) then continue end

        closest = ply
        closestDist = dist

    end
    if not closest then return end
    state.currentRescueTarget = closest
    state.lastSwitchRescueTarget = CurTime()

end

tasks.rescue_handler = {
    StartsOnInitialize = true,
    BehaveUpdatePriority = function( self )
        local state = self.glee_RescueHeliState
        -- keep everyone's standing current; divine_chosen can be gained or lost mid round
        for _, ply in player.Iterator() do
            rescueHeli.UpdatePlayerRelationship( self, ply )

        end
        heliManageRescueTarget( self, state )
        heliManageRope( self, state )
        heliManageAngering( self, state )

    end,
    -- whoever its gun's after, its nose follows the gun, and its missiles go where its nose points
    -- nobody, and it's the brain's own pick, the gun gets told
    PickEnemy = function( self )
        local gunsEnemy = self:GetEnemy()
        if not IsValid( gunsEnemy ) or not self:CouldBeEnemy( gunsEnemy ) then return end
        if self:Visible( gunsEnemy ) then return gunsEnemy end

    end,
    EnemiesRead = function( self )
        -- one its gun can't see is one it's not shooting at
        local gunsEnemy = self:GetEnemy()
        if IsValid( gunsEnemy ) then
            local ignored = gunsEnemy:IsPlayer() and self:IgnoringPlayers()
            if ignored or not self:Visible( gunsEnemy ) then self:SetEnemy( NULL ) end

        end

        local enemy = self:GetBrainEnemy()
        if not IsValid( enemy ) or not self.IsSeeEnemy then return end

        if enemy.ReallyAnger and not enemy:IsAngry() then
            enemy:ReallyAnger( 30 )

        end
        rescueHeli.MakeFeudWith( self, enemy )

        local toEnemy = ( enemy:GetPos() - self:GetPos() ):GetNormalized()
        if self:GetForward():Dot( toEnemy ) <= 0.97 then return end
        heliManageMissileAttacking( self, self.glee_RescueHeliState, enemy )

    end,
}

--[[------------------------------------
    Time to go
--------------------------------------]]

local function announceLeaving( text )
    huntersGlee_AnnounceDramatic( player.GetAll(), 502, 5, text )

end

-- whether there's anyone it'd take, and whether any of them aren't aboard yet
local function whoNeedsRescuing( self )
    local someoneRescuable = false
    for _, ply in player.Iterator() do
        if not ply:Alive() then continue end
        if rescueHeli.WontRescue( self, ply ) then continue end
        someoneRescuable = true
        if not gleeVehicles.IsRiding( ply, self ) then return true, true end

    end
    return someoneRescuable, false

end

-- too hurt to stay, or shot down before it could go
function rescueHeli.Scramble( heli )
    if not heli.RescuesPlayers then return end

    local state = heli.glee_RescueHeliState
    if state.leaving then return end
    state.leaving = true
    announceLeaving( "Rescue op SCRAMBLED, too much resistance!" )

end

-- tells everyone why it's going, nil when it isn't
local function reasonToLeave( self, state )
    if not self.RescuesPlayers then return end

    if CurTime() > state.giveUpAndRunAwayTime then
        announceLeaving( "Rescue is leaving, it's been here too long..." )
        if GAMEMODE.IsReallyHuntersGlee then
            GAMEMODE:SendMusic( "tracks/heliLateLeave" )

        end
        return "been here too long"

    end
    if self:Health() < self:GetMaxHealth() * 0.5 then
        rescueHeli.Scramble( self )
        return "too much resistance"

    end

    -- it's not here for anyone, so it stays till its time's up
    if self:IgnoringPlayers() then return end

    local someoneRescuable, someoneLeft = whoNeedsRescuing( self )
    if not someoneRescuable then
        announceLeaving( "Rescue is departing!\nThere's nobody left to save..." )
        return "nobody left to save"

    end
    if not someoneLeft then
        announceLeaving( "Rescue is departing!\nAll souls aboard!" )
        local function isAboard( ply )
            return gleeVehicles.IsRiding( ply, self )

        end
        if GAMEMODE.IsReallyHuntersGlee and GAMEMODE:IsBoonable( isAboard ) then
            GAMEMODE:SendMusic( "tracks/heliLeaveAllSoulsBoonSoon" )

        end
        return "all souls aboard"

    end
    if gleeVehicles.AllSeatsFull( self ) then
        announceLeaving( "Rescue is pulling out!\nIt's full..." )
        return "full"

    end
end

-- every movement task but leaving asks this first
local function timeToGo( self, data )
    local state = self.glee_RescueHeliState
    local reason = reasonToLeave( self, state )
    if not reason then return end
    state.leaving = true
    self:TaskFailInto( data, "movement_leave", nil, reason )
    return true

end

--[[------------------------------------
    Flying
--------------------------------------]]

tasks.movement_handler = {
    StartsOnInitialize = true,
    OnStart = function( self, data )
        if IsValid( self.glee_RescueHeliState.currentRescueTarget ) then
            self:TaskCompleteInto( data, "movement_pickup", nil, "someone to pick up" )

        else
            self:TaskCompleteInto( data, "movement_search", nil, "nobody to pick up" )

        end
    end,
}

-- over them, still while they're on the rope
tasks.movement_pickup = {
    BehaveUpdateMotion = function( self, data )
        if timeToGo( self, data ) then return end

        local rescueTarget = self.glee_RescueHeliState.currentRescueTarget
        if not IsValid( rescueTarget ) then
            self:TaskCompleteInto( data, "movement_handler", nil, "lost them, or they're aboard" )

        elseif rescueTarget:GetNWEntity( "glee_RappelSourceEnt", NULL ) == self then
            self:DebugDoing( "pickup_waitForRappel" )
            self:FlyTo( self:GetPos() )

        else
            self:DebugDoing( "pickup_approach" )
            local rescueTargetsPos = rescueTarget:GetPos()
            local floorOfRescueTarget = terminator_Extras.getFloorTr( rescueTargetsPos ).HitPos
            local goal = floorOfRescueTarget + vecUp400

            -- go way above them if they're on the ground, just a bit above if they're high up
            goal.z = math.max( goal.z, rescueTargetsPos.z + 200 )
            self:FlyTo( goal )

        end
    end,
}

-- somewhere someone could be, low, and never the same way twice, so it sees round things
local function lowOver( pos )
    return pos + vecUp200 + VectorRand() * 200

end

-- the flare that called it
-- OR where it last saw someone
-- OR a flare someone shot up since
-- OR a sound, or it wanders
tasks.movement_search = {
    BehaveUpdateMotion = function( self, data )
        if timeToGo( self, data ) then return end

        local state = self.glee_RescueHeliState
        if IsValid( state.currentRescueTarget ) then
            self:TaskCompleteInto( data, "movement_pickup", nil, "found someone" )
            return

        end

        if state.originalRescuePos then
            self:DebugDoing( "search_flyToFlare" )
            local calledTo = state.originalRescuePos
            local gaveUp = self:FlyTo( calledTo )
            if gaveUp or self:HasLookedAt( calledTo, 3000 ) then state.originalRescuePos = nil end
            return

        end

        heliLookForFlares( self, state )

        if state.lastSawARescueTargetPos then
            self:DebugDoing( "search_lastSeen" )
            local lastSaw = state.lastSawARescueTargetPos
            local gaveUp = self:FlyTo( lowOver( lastSaw ) )
            if gaveUp or self:HasLookedAt( lastSaw ) then state.lastSawARescueTargetPos = nil end

        elseif state.lastSawAFlarePos then
            self:DebugDoing( "search_lastFlare" )
            local flarePos = state.lastSawAFlarePos
            local gaveUp = self:FlyTo( lowOver( flarePos ) )
            if gaveUp or self:HasLookedAt( flarePos ) then state.lastSawAFlarePos = nil end

        else
            local pos, lead = self:NextLead()
            self:DebugDoing( "search_" .. lead )
            local goal = lead == "wander" and pos or lowOver( pos )
            self:LeadChecked( pos, lead, self:FlyTo( goal ) )

        end
    end,
}

terminator_Extras.Tasks.Refresh()
