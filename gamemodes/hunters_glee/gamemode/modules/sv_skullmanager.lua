
local GAMEMODE = GAMEMODE or GM

function GM:SpawnASkull( pos, ang, termSkull, persistParent )
    local skull = ents.Create( "termhunt_skull_pickup" )
    if not IsValid( skull ) then return end
    if IsValid( persistParent ) then -- something died to make this skull, it will persist thru rounds
        skull.persistentSkull = true
        skull:StartBleeding( persistParent:GetBloodColor() )

        local mdlScale = persistParent:GetModelScale()
        if mdlScale >= terminator_Extras.MDLSCALE_LARGE then
            local skullWorth = mdlScale
            if persistParent.glee_SkullWorthMul then
                skullWorth = skullWorth * persistParent.glee_SkullWorthMul

            end
            local spawnHealth = persistParent.SpawnHealth
            if spawnHealth > 10000 then
                skullWorth = skullWorth * 2

            elseif spawnHealth > 5000 then
                skullWorth = skullWorth * 1.5

            end
            skullWorth = math.floor( skullWorth )
            skull:SetSkulls( skullWorth )

        end
        if persistParent.glee_SkullWorth then
            skull:SetSkulls( math.max( skull:GetSkulls(), persistParent.glee_SkullWorth ) )

        end
    end

    skull:SetPos( pos )
    skull:SetAngles( ang )
    if termSkull == true then
        skull:SetIsTerminatorSkull( true )

    end

    skull:Spawn()

    timer.Simple( 0, function()
        if not IsValid( skull ) then return end
        if not IsValid( persistParent ) then return end
        skull:GetPhysicsObject():SetVelocity( persistParent:GetVelocity() )

    end )

    return skull

end

--[[---------------------------------------------------------
    GM:MarkSkullFromDeath
    @desc Makes a just spawned skull look like it came out of something that died.
        Players who saw it happen, and the killer, get the "something died here" hints.
    @param skull: The skull, call this right after GM:SpawnASkull.
    @param killer: Optional, whatever made the kill.
---------------------------------------------------------]]
function GM:MarkSkullFromDeath( skull, killer )
    skull.fromSomethingWitnessable = true
    skull.nextPickup = CurTime() + 1

    if IsValid( killer ) then
        skull.killersCreationID = killer:GetCreationID()

    end
end

--[[---------------------------------------------------------
    GM:HandleRagdollSkulling
    @desc Puts a skull pickup in the ragdoll's head, if it has one.
    @param ragdoll: The body to skull.
    @param skullWorth: Optional, how many skulls it's worth. 1 if nil.
---------------------------------------------------------]]
function GM:HandleRagdollSkulling( ragdoll, skullWorth )
    local canSkull = glee_RagdollHasASkull( ragdoll )
    if not canSkull then return end

    local skull = GAMEMODE:SpawnASkull( ragdoll:GetPos(), Angle( 0, 0, 0 ), nil )
    if not skull then return end
    if not skull:AttachToRagdollsSkull( ragdoll ) then SafeRemoveEntity( skull ) return end

    if skullWorth then
        skull:SetSkulls( skullWorth )

    end
end

local spawnableStates = {
    [GAMEMODE.ROUND_ACTIVE] = true,
    [GAMEMODE.ROUND_LIMBO] = true,
}

local function spawnTermSkull( died, dmg, _ )
    if not spawnableStates[GAMEMODE:RoundState()] then return end

    if died.glee_NeverDropSkull then return end

    if not died.glee_AlwaysDropSkull then
        local maxHealth = died:GetMaxHealth()
        if died.IsFodder and maxHealth <= terminator_Extras.healthDefault then -- fodder bots drop less
            local rand = math.Rand( 0, 0.85 )
            local ratio = maxHealth / terminator_Extras.healthDefault
            if rand > ratio then return end

        end
    end

    local newSkull = GAMEMODE:SpawnASkull( died:GetShootPos(), died:GetAimVector():Angle(), died.DoMetallicDamage, died )
    GAMEMODE:MarkSkullFromDeath( newSkull, dmg and dmg:GetAttacker() )

    hook.Run( "glee_skullontermdeath", newSkull, died, dmg )

end

hook.Add( "OnTerminatorKilledRagdoll", "glee_dropterminatorskulls", spawnTermSkull )

hook.Add( "OnTerminatorKilledDissolve", "glee_dropterminatorskulls", spawnTermSkull )

hook.Add( "OnTerminatorKilledScripted", "glee_dropterminatorskulls", spawnTermSkull )

hook.Add( "PlayerDeath", "glee_dropplayerskulls", function( died, _, attacker )
    if GAMEMODE:RoundState() ~= GAMEMODE.ROUND_ACTIVE then return end
    if attacker == died then return end
    local newSkull = GAMEMODE:SpawnASkull( died:GetShootPos(), died:GetAimVector():Angle(), nil, died )
    GAMEMODE:MarkSkullFromDeath( newSkull )
    newSkull:SetOwnerSteamID64( died:SteamID64() )

    hook.Run( "glee_playerdroppedskull", died, newSkull )

end )

GM.persistentSkulls = {}

-- skulls from dead players/terms stick around
hook.Add( "PreCleanupMap", "glee_savepersistentskulls", function()
    table.Empty( GAMEMODE.persistentSkulls )

    for _, skull in ipairs( ents.FindByClass( "termhunt_skull_pickup" ) ) do
        if not skull.persistentSkull then continue end
        local skullTbl = {}
        skullTbl.pos = skull:GetPos()
        skullTbl.ang = skull:GetAngles()
        skullTbl.persist = true
        skullTbl.termSkull = skull:GetIsTerminatorSkull()
        skullTbl.ownerSteamID64 = skull:GetOwnerSteamID64()
        skullTbl.skulls = skull:GetSkulls()

        table.insert( GAMEMODE.persistentSkulls, skullTbl )

    end
end )

hook.Add( "huntersglee_round_into_active", "glee_loadpersistentskulls", function()
    -- restore skulls when hunt starts ( no cheeky skulls when setting up! )
    for i, skullTbl in pairs( GAMEMODE.persistentSkulls ) do
        local timerName = "glee_persistent_skullrespawn_" .. i
        timer.Create( timerName, 1, 0, function()
            if terminator_Extras.posIsInterruptingAlive( skullTbl.pos ) then return end -- wait!

            local skull = ents.Create( "termhunt_skull_pickup" )
            if not IsValid( skull ) then timer.Remove( timerName ) return end
            if skullTbl.persist then
                skull.persistentSkull = true

            end
            skull:SetOwnerSteamID64( skullTbl.ownerSteamID64 )
            skull:SetSkulls( skullTbl.skulls )
            skull:SetPos( skullTbl.pos )
            skull:SetAngles( skullTbl.ang )
            if skullTbl.termSkull == true then
                skull:SetIsTerminatorSkull( true )

            end

            skull:Spawn()
            timer.Simple( 0, function()
                if not IsValid( skull ) then return end
                skull:GetPhysicsObject():EnableMotion( false )

            end )

            timer.Remove( timerName )

        end )
    end

    -- skull props!
    for _, skullProp in ipairs( ents.FindByModel( "models/Gibs/HGIBS.mdl" ) ) do
        local class = skullProp:GetClass()
        local goodClass = class == "prop_physics" or class == "prop_dynamic" or class == "gib"
        if not goodClass then continue end
        local skull = GAMEMODE:SpawnASkull( skullProp:GetPos(), skullProp:GetAngles() )

        if not IsValid( skull ) then continue end
        skull:SetColor( skullProp:GetColor() )
        skull:SetMaterial( skullProp:GetMaterial() )

        --debugoverlay.Cross( skullProp:GetPos(), 100, 60, color_white, true )

        SafeRemoveEntity( skullProp )

    end

    -- a body, with a skull...?
    for _, skullRagdoll in ipairs( ents.FindByClass( "prop_ragdoll" ) ) do
        GAMEMODE:HandleRagdollSkulling( skullRagdoll )

    end
end )

local nextSkullSpawnCheck = 0
local offsetFromGround = Vector( 0, 0, 25 )
-- placedalready INTENTIONALLY persists thru rounds
local placedAlready = {}
local mapSkullCount = 4

hook.Add( "glee_sv_validgmthink_active", "glee_addskulljobs", function()
    if nextSkullSpawnCheck > CurTime() then return end

    local skulls = ents.FindByClass( "termhunt_skull_pickup" )
    if #skulls >= mapSkullCount then nextSkullSpawnCheck = CurTime() + GAMEMODE:ScaledGenericSpawnerRate( 15 ) return end

    local skullJob = {}
    skullJob.jobsName = "skull"

    -- spawn reliably around the terminators, but rarely around players
    if math.random( 1, 100 ) < 15 then
        local livePly = GAMEMODE:anAlivePlayer()
        if not IsValid( livePly ) then return end
        skullJob.posFindingOrigin = livePly:GetPos()
        skullJob.spawnRadius = 4000

    else
        local randomHunter = GAMEMODE:aRandomHunter()
        if not IsValid( randomHunter ) then return end
        skullJob.posFindingOrigin = randomHunter:GetPos()
        skullJob.spawnRadius = 2000

    end

    skullJob.originIsDefinitive = false
    skullJob.sortForNearest = false
    skullJob.placedAlready = placedAlready
    skullJob.areaFilteringFunction = function( currJob, area )
        if area:IsBlocked() then return end
        if area:IsUnderwater() then return end
        -- dont place skulls in spots twice per session!
        if currJob.placedAlready[area:GetID()] then return end
        return true

    end
    skullJob.hideFromPlayers = true
    skullJob.posDerivingFunc = function( _, area )
        local points = { area:GetRandomPoint() + offsetFromGround }
        for _, spot in ipairs( area:GetHidingSpots( 1 ) ) do
            table.insert( points, spot + offsetFromGround )

        end
        return points

    end
    skullJob.maxPositionsForScoring = 800
    skullJob.posScoringBudget = 2000
    skullJob.posScoringFunction = function( _, toCheckPos, budget )
        -- get nook score, the more nooked the point is, the bigger the score.
        local nookScore = terminator_Extras.GetNookScore( toCheckPos )

        budget = budget + - 1
        return nookScore

    end
    skullJob.onPosFoundFunction = function( _, bestPosition )
        local angle = VectorRand()
        angle.z = 0
        angle = angle:Angle()
        local chance = 1
        if GAMEMODE:ClassIsInSpawnPool( "terminator_nextbot_snail" ) then
            chance = 15

        end
        local rareTermSkull = math.random( 1, 100 ) <= chance
        local skull = GAMEMODE:SpawnASkull( bestPosition, angle, rareTermSkull )
        if not IsValid( skull ) then return false end

        skull:DropToFloor()
        hook.Run( "glee_procskulls_skullspawned", skull )

        -- remove skulls really far away from players
        -- keeps people discovering skulls
        -- only do for procedural ones to keep the strategy of other skull types!
        local timerName = "glee_proceduralskulls_removestale_" .. skull:GetCreationID()
        timer.Create( timerName, 120, 0, function()
            if not IsValid( skull ) then timer.Remove( timerName ) return end
            local skullsPos = skull:GetPos()
            if bit.band( util.PointContents( skullsPos ), CONTENTS_WATER ) ~= 0 then SafeRemoveEntity( skull ) timer.Remove( timerName ) return end
            local nearest, distSqr = GAMEMODE:nearestAlivePlayer( skullsPos )
            if not IsValid( nearest ) then SafeRemoveEntity( skull ) timer.Remove( timerName ) return end
            if distSqr > 5000^2 then SafeRemoveEntity( skull ) timer.Remove( timerName ) return end

        end )

        return true

    end

    GAMEMODE:addProceduralSpawnJob( skullJob )
    --print( "ADDED" )
    --PrintTable( skullJob )

    nextSkullSpawnCheck = CurTime() + GAMEMODE:ScaledGenericSpawnerRate( 20 )

    if mapSkullCount <= 4 and navmesh.GetNavAreaCount() > 4000 then
        mapSkullCount = 8

    end
end )

local function postPlaced( bestPosition )
    local placedArea = GAMEMODE:getNearestNav( bestPosition, 500 )
    if placedArea and placedArea.IsValid and placedArea:IsValid() then
        placedAlready[placedArea:GetID()] = true
        for _, area in ipairs( placedArea:GetAdjacentAreas() ) do
            placedAlready[area:GetID()] = true

        end
    end
end

hook.Add( "glee_procskulls_skullspawned", "tracklastskull", function( skull )
    postPlaced( skull:GetPos() )

end )

-- rare procedural skulls get nailed to a nearby wall
-- shoot it or pull the nail to get it, see termhunt_weapon_hammer

local nailedChanceMin = 15
local nailedChanceMax = 50
local nailedMaxChanceDifficulty = 100
local nailSinkDist = 5 -- how far off the wall the nail's origin sits, like the hammer's

local wallDirections = {
    Vector( 1, 0, 0 ),
    Vector( 0.5, 0.5, 0 ),
    Vector( 0, 1, 0 ),
    Vector( -0.5, 0.5, 0 ),
    Vector( -1, 0, 0 ),
    Vector( -0.5, -0.5, 0 ),
    Vector( 0, -1, 0 ),
    Vector( 0.5, -0.5, 0 ),
}

hook.Add( "glee_procskulls_skullspawned", "glee_nailskulltowall", function( skull )
    local chance = math.Remap( GAMEMODE:GetBumpedDifficulty(), 0, nailedMaxChanceDifficulty, nailedChanceMin, nailedChanceMax )
    chance = math.Clamp( chance, nailedChanceMin, nailedChanceMax )
    if math.random( 1, 100 ) > chance then return end

    local offsetted = skull:WorldSpaceCenter() + VectorRand():GetNormalized() * math.random( 50, 350 )
    if not util.IsInWorld( offsetted ) then return end

    local _, hits = terminator_Extras.GetNookScore( offsetted, nil, wallDirections )
    local nearestFraction = 1
    for fraction in pairs( hits ) do
        if fraction < nearestFraction then
            nearestFraction = fraction

        end
    end
    if nearestFraction >= 1 then return end -- nothing in range

    local wallTrace = hits[nearestFraction]
    local hitPos = wallTrace.HitPos
    local hitNormal = wallTrace.HitNormal

    -- skulls spawn at a random yaw, so measure the rotated box's reach toward the wall
    local toWallLocal = skull:WorldToLocal( skull:GetPos() - hitNormal )
    local mins, maxs = skull:OBBMins(), skull:OBBMaxs()
    local reach = 0
    for _, axis in ipairs( { "x", "y", "z" } ) do
        reach = reach + math.max( toWallLocal[axis] * mins[axis], toWallLocal[axis] * maxs[axis] )

    end
    skull:SetPos( hitPos + hitNormal * reach )

    local nailPos = skull:WorldToLocal( hitPos + hitNormal * nailSinkDist )
    local nailAng = skull:WorldToLocalAngles( ( -hitNormal ):Angle() )
    MakeNail( skull, game.GetWorld(), 0, 0, 50000, nailPos, nailAng ) -- see termhunt_weapon_hammer

end )

local nextCalculate = 0

local function checkSkulls()
    if nextCalculate > CurTime() then return end
    -- calc roughly once per tick
    nextCalculate = CurTime() + 0.05
    if GAMEMODE:RoundState() ~= GAMEMODE.ROUND_ACTIVE then return end
    if #player.GetAll() <= 1 then return end

    -- wait until the skull has finished setting up
    timer.Simple( 0, function()
        local winner, tieBroken = GAMEMODE:calculateWinner()
        SetGlobalEntity( "glee_Winner", winner )
        SetGlobalBool( "glee_WinnerTied", tieBroken )

    end )
end

hook.Add( "huntersglee_giveskulls", "glee_broadcastnewfinestprey", checkSkulls )

hook.Add( "huntersglee_round_into_active", "glee_broadcastnewfinestprey", checkSkulls )


hook.Add( "PlayerDeath", "glee_winnerdropsskulls", function( victim )
    local winner = GetGlobalEntity( "glee_Winner" )

    if not IsValid( winner ) then return end
    if winner ~= victim then return end

    if #player.GetAll() <= 1 then return end
    if GAMEMODE:RoundState() ~= GAMEMODE.ROUND_ACTIVE then return end

    local theirSkulls = victim:GetSkulls()
    local skullsToDrop = theirSkulls / 10

    skullsToDrop = math.floor( skullsToDrop )

    if skullsToDrop <= 0 then return end

    victim:GivePlayerSkulls( -skullsToDrop )
    local sIfMultiple = ""
    if skullsToDrop > 1 then
        sIfMultiple = "s"

    end
    huntersGlee_Notify( { victim }, {
        text = "You've died with too many skulls.",
        description = "Dropping " .. skullsToDrop .. " extra skull" .. sIfMultiple .. "...",
        kind = "bad",
        time = 5,
        style = "soulthought"
    } )

    while skullsToDrop > 0 do
        skullsToDrop = skullsToDrop + -1
        local droppedSkull = ents.Create( "termhunt_skull_pickup" )
        droppedSkull:SetPos( victim:GetPos() + vector_up * 25 )
        droppedSkull:SetAngles( AngleRand() )
        droppedSkull:Spawn()

        if IsValid( droppedSkull:GetPhysicsObject() ) then
            droppedSkull:GetPhysicsObject():SetVelocity( victim:GetVelocity() + ( VectorRand() * math.random( 10, 30 ) ) )

        end
    end
end )

hook.Add( "glee_plypickedupskull", "glee_skullpickupsinkillfeed", function( picker )
    local inflic = "glee_skullpickup"
    if not GAMEMODE.SendDeathNotice then return end
    GAMEMODE:SendDeathNotice( picker, inflic, nil, 0 )
    GAMEMODE:LearnLesson( picker, "PickedUpSkull" )

end )

hook.Add( "glee_plypickedupskull", "glee_skullpickupnotice", function( picker, skull )
    huntersGlee_Notify( { picker }, {
        text = { alive = "Skulls +{num}" },
        icon = { alive = "vgui/hud/deadshopicon_transparent.png" },
        addNum = skull:GetScore(),
        time = 5,
    } )
end )

local notActiveHintCooldown = 1

hook.Add( "glee_blockskullpickup", "glee_pickupwhenactive", function( picker )
    if GAMEMODE:RoundState() == GAMEMODE.ROUND_ACTIVE then return end

    -- asked every tick they touch a skull, every repeat would flash the notice
    if ( picker.glee_NextSkullNotActiveHint or 0 ) < CurTime() then
        picker.glee_NextSkullNotActiveHint = CurTime() + notActiveHintCooldown
        huntersGlee_Notify( { picker }, {
            text = "SKULL CANNOT BE OBTAINED",
            description = "Repoulsive energy detected.\nPicking it up would mean serious harm.",
            kind = "bad",
            time = notActiveHintCooldown
        } )

    end
    return true

end )

hook.Add( "OnEntityCreated", "glee_detectotherskulls", function( ent )
    if GAMEMODE:RoundState() ~= GAMEMODE.ROUND_ACTIVE then return end
    local class = ent:GetClass()

    if class == "termhunt_skull_pickup" then return end -- erm
    if class == "glee_lightning" then return end

    -- need to timer.simple all ents ugh
    -- no model on the first tick they're created
    timer.Simple( 0, function()
        if GAMEMODE:RoundState() ~= GAMEMODE.ROUND_ACTIVE then return end
        if not IsValid( ent ) then return end
        if ent:IsWeapon() then return end
        if ent:GetModel() ~= "models/gibs/hgibs.mdl" then return end

        -- make barnacles not OP
        if class == "gib" and math.random( 1, 100 ) < 60 then SafeRemoveEntity( ent ) return end

        GAMEMODE:SpawnASkull( ent:GetPos(), ent:GetAngles() )
        SafeRemoveEntity( ent )

    end )
end )

hook.Add( "huntersglee_givenskulls", "glee_giveskullthrower", function( ply )
    if ply:GetSkulls() <= 0 then return end

    if ply:HasWeapon( "glee_throwable_skull" ) then return end

    ply:Give( "glee_throwable_skull", false )

end )

hook.Add( "PlayerSpawn", "glee_giveskullthrower", function( ply )
    if ply:GetSkulls() <= 0 then return end

    if ply:HasWeapon( "glee_throwable_skull" ) then return end

    ply:Give( "glee_throwable_skull", false )

end )
