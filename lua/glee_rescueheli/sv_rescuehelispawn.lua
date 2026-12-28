local rescueHeli = terminator_Extras.glee_RescueHeli
local gleeVehicles = terminator_Extras.gleeVehicles
local navigator = terminator_Extras.bigFliersNavigator

-- heli model is from 2293373301, which got it from Codename CURE
local heliModel = "models/glee/combine_helicopter_glee.mdl"
local heliArmModel = "models/props_trainstation/mount_connection001a.mdl"
local heliMissileModel = "models/props_phx/amraam.mdl"

-- no lagspikes pls
util.PrecacheModel( heliModel )
util.PrecacheModel( heliArmModel )
util.PrecacheModel( heliMissileModel )

-- npc_helicopter precaches its own models, gibs and sounds on first Spawn
-- so get that over with during map load, instead of mid round
hook.Add( "InitPostEntity", "glee_rescueheli_warmprecache", function()
    local dummy = ents.Create( "npc_helicopter" )
    if not IsValid( dummy ) then return end

    dummy:Spawn()
    dummy:Remove()

end )

local heli_seatPositions = {
    { pos = Vector( -51.1, 1.1, -19.8 ), ang = Angle( 0, -90, -15 ) },
    { pos = Vector( -51.1, 28.9, -19.8 ), ang = Angle( 0, -90, -15 ) },
    { pos = Vector( -51.1, -26.8, -19.8 ), ang = Angle( 0, -90, -15 ) },
    { pos = Vector( 59.6, -0.4, -48 ), ang = Angle( 0, 90, 15 ) },
    { pos = Vector( 61, 26, -47.4 ), ang = Angle( 15, -0.3, 0 ) },
    { pos = Vector( 61.5, -26.9, -47.6 ), ang = Angle( -15, -179.7, 0 ) },
}

local heli_TryAndRescueDuration = 120
-- try and find people for 2 minutes
-- afterwards we switch to flying towards any skybox we can find, or where we spawned

-- its class's BigVehicleSetup, it's already where it enters the map
function rescueHeli.Setup( heli, targetPos )
    navigator.EnterFrom( heli, heli:GetPos(), targetPos )

    -- the brain's
    local state = {
        originalRescuePos = targetPos,
        arrivedFromPos = heli:GetPos(),
        giveUpAndRunAwayTime = CurTime() + heli_TryAndRescueDuration,
        nextAngerEverything = CurTime() + 10,
        nextMissileFire = 0,
        missiles = {},
    }
    heli.glee_RescueHeliState = state

    heli:Fire( "EnableDeadlyShooting", 1, 0.1 )

    heli.isGleeRescueHeli = true
    heli.glee_NoLagCleanup = true
    heli.DoNotDuplicate = true -- a dupe would have half a state on it
    heli:SetNWBool( "isGleeRescueHeli", true )

    local mins, maxs = heli:GetCollisionBounds()

    heli:SetModel( heliModel )
    heli:SetCollisionBounds( mins, maxs )
    heli:Activate() -- again, it looks up where its gun and spotlight are on the model

    -- missile hardpoint support
    local mountingRight = terminator_Extras.AttachParentedDetail( heli, heliArmModel, Vector( 44.5, -83.2, -17.8 ), Angle( 0, -89.9, 164 ) )
    if IsValid( mountingRight ) then
        local missileRight = ents.Create( "glee_helimissile" )
        missileRight:SetStartsInactive( true )
        missileRight:SetAttacker( heli )
        missileRight:SetInflictor( missileRight )
        missileRight:SetOwner( heli )
        terminator_Extras.AttachParentedDetail( heli, missileRight, Vector( 40.6, -106.3, -31.5 ), Angle( 16, 0, 90 ) )

        table.insert( state.missiles, missileRight )

    end

    local mountingLeft = terminator_Extras.AttachParentedDetail( heli, heliArmModel, Vector( 45, 83.2, -17.9 ), Angle( 0, 89.9, -164 ) )
    if IsValid( mountingLeft ) then
        local missileLeft = ents.Create( "glee_helimissile" )
        missileLeft:SetStartsInactive( true )
        missileLeft:SetAttacker( heli )
        missileLeft:SetInflictor( missileLeft )
        missileLeft:SetOwner( heli )
        terminator_Extras.AttachParentedDetail( heli, missileLeft, Vector( 40.7, 106.3, -31.4 ), Angle( 16, 0, -90 ) )

        table.insert( state.missiles, missileLeft )

    end

    rescueHeli.SetupStanding( heli )
    rescueHeli.SetupCrashing( heli )

    navigator.Attach( heli, rescueHeli.FlightCfg, targetPos )

    heli:SetNWString( "glee_PrettyName", "The Rescue Heli" )

    heli:SetNW2Bool( "glee_IsSpectatable", true )

    gleeVehicles.Setup( heli, {
        seats = heli_seatPositions,
        exitOffset = Vector( 0, 0, -100 ),
        exitText = "Exiting the heli...",
        canBoard = rescueHeli.CanBoard,
        trueEscape = true,
    } )

    hook.Add( "OnNPCKilled", heli, function( self, npc )
        if npc ~= self then return end

        -- they're riding it down, see sv_rescuehelicrash.lua
        if rescueHeli.IsCrashing( self ) then return end

        rescueHeli.Scramble( self )
        gleeVehicles.KillRiders( self )

    end )

    -- one that doesn't rescue is out forever, it can't stop a real one being called
    if heli.RescuesPlayers then terminator_Extras.glee_CurrentRescueHeli = heli end

end

-- heli enters the map at spawnPos, facing targetPos, where it goes first
function rescueHeli.Spawn( spawnPos, targetPos )
    return terminator_Extras.bigVehicleBodies.Spawn( "terminator_gleerescueheli", spawnPos, { targetPos = targetPos } )

end

concommand.Add( "glee_test_rescueheli", function( ply )
    if not ply:IsAdmin() then return end
    local spawnPos = ply:GetPos() + Vector( 0, 0, 50 )
    rescueHeli.Spawn( spawnPos, spawnPos - ply:GetForward() * 500 )

end )
