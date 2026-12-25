AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Giftbox"
ENT.Category = "Hunter's Glee"
ENT.Author = "Boomertaters"
ENT.Spawnable = true
ENT.AdminOnly = false

-- spawned by the gamemode's christmas module, see sv_glee_christmas.lua, and under glee_christmas_tree

local skinCount = 5 -- the box and ribbon models share giftbox, giftbox_skin2..5

function ENT:SetupDataTables()
    self:NetworkVar( "Int", "RibbonSkin" )

end

if CLIENT then
    ENT.MyExtraModels = {
        {
            model = "models/glee/glee_christmas/glee_christmas_present_ribbon.mdl",
            initialize = function( present, ribbon )
                ribbon:SetSkin( present:GetRibbonSkin() )

            end,
        },
    }

    -- drawn by hand, not attached
    -- attached ribbons got left at the map's origin, when their present was dormant or hadn't drawn yet
    function ENT:Draw( flags )
        self:DrawModel( flags )
        terminator_Extras.DrawMyExtraModels( self, self.MyExtraModels, flags )

    end

    return

end

function ENT:Initialize()
    self:SetModel( "models/glee/glee_christmas/glee_christmas_present.mdl" )
    self:SetSkin( math.random( 0, skinCount - 1 ) )
    self:SetRibbonSkin( math.random( 0, skinCount - 1 ) )
    self:PhysicsInit( SOLID_VPHYSICS )
    self:SetMoveType( MOVETYPE_VPHYSICS )
    self:SetSolid( SOLID_VPHYSICS )
    self:SetUseType( CONTINUOUS_USE )

    local phys = self:GetPhysicsObject()
    if IsValid( phys ) then
        phys:Wake()

    end
end

function ENT:OnTakeDamage( dmgInfo )
    self:TakePhysicsDamage( dmgInfo )

end

function ENT:Use( user )
    if not IsValid( user ) or not user:IsPlayer() then return end
    if user:Health() <= 0 or user:GetEyeTrace().Entity ~= self then return end

    local progress = generic_WaitForProgressBar( user, "glee_christmas_present_open", 0.1, 5 )

    if progress > 0 and progress < 100 and progress ~= self.lastProgress then
        self:HandleShake()
        self.lastProgress = progress

    end

    if progress < 100 then return end

    self:OpenBox( user )

end

function ENT:HandleShake()
    if ( self.glee_NextShake or 0 ) > CurTime() then return end
    self.glee_NextShake = CurTime() + 0.27

    self:EmitSound( "physics/cardboard/cardboard_box_impact_soft" .. math.random( 1, 3 ) .. ".wav", math.random( 95, 105 ) )

    local phys = self:GetPhysicsObject()
    if IsValid( phys ) then
        phys:ApplyForceCenter( VectorRand() * 50 )
        phys:AddAngleVelocity( VectorRand() * 250 )

    end
end

-- Naughty presents --------------------------------------------------------------
-- the guilty get punished instead of loot
-- odds climb from punishGuilt.min to punishGuilt.max days of persistent guilt, then hold
-- severity keeps climbing past that, up to severityGuilt.max, see pickPunishment
local punishGuilt = { min = 25, max = 50 }
local punishChance = { min = 0.01, max = 0.75 }
local severityGuilt = { min = 25, max = 100 }

local function getGuilt( opener )
    if not GAMEMODE.GetPersistentGuilt then return 0 end -- sandbox
    return GAMEMODE:GetPersistentGuilt( opener )

end

local function getPunishChance( guilt )
    if guilt < punishGuilt.min then return 0 end

    guilt = math.min( guilt, punishGuilt.max )
    return math.Remap( guilt, punishGuilt.min, punishGuilt.max, punishChance.min, punishChance.max )

end

PrecacheParticleSystem( "fire_large_01" )

-- mirrors glee_infernal_persecutors' SpawnANpc, minus the summoner, nobody gets guilt relief
local function summonInfernal( class, pos )
    local offset = VectorRand()
    offset.z = 0
    offset:Normalize()
    offset = offset * math.random( 10, 40 )
    local spawnPos = pos + offset + Vector( 0, 0, 10 )

    util.Decal( "Scorch", spawnPos, spawnPos + Vector( 0, 0, -50 ) )

    local npc = ents.Create( class )
    if not IsValid( npc ) then return end

    npc:SetPos( spawnPos )
    npc:SetAngles( Angle( 0, math.random( -180, 180 ), 0 ) )
    npc:Spawn()

    GAMEMODE:RegisterAsSpawnedHunter( npc )

end

local infernalFireLifetime = 3 -- about as long as the persecutors' burns

local function infernalBurst( pos )
    terminator_Extras.DoPFXAtPos( "fire_large_01", pos, infernalFireLifetime )
    sound.Play( "ambient/fire/gascan_ignite1.wav", pos, 90, 75 )

end

local hecklerCount = { min = 3, max = 5 }
local lightningPowa = 4
local manhackCount = 5
local manhackLifetime = 240 -- same as the manhack crate's
local beartrapCount = 8
local beartrapRingRadius = 55 -- tight enough that any step out snaps one
local glandBurnTime = 30 -- longer than it takes to blow, so it can't burn out and leave a dud
local glandPileCount = 10
local coalCount = { min = 1, max = 6 } -- by severity, they're big lumps
local upOffset = Vector( 0, 0, 20 )

local function spawnGland( pos )
    local bomb = ents.Create( "termhunt_bombbig" )
    if not IsValid( bomb ) then return end

    bomb:SetPos( pos + upOffset )
    bomb:SetAngles( AngleRand() )
    bomb:Spawn()

    return bomb

end

-- weight.min is how likely it is at severityGuilt.min, weight.max at severityGuilt.max
-- minGuilt, optional, it's never picked at or below this many days of guilt
-- punish gets ( pos, opener, severity ), severity is 0 to 1, see pickPunishment
local punishments = {
    { -- a ring of beartraps, around the opener's feet
        weight = { min = 4, max = 1 },
        punish = function( _, opener )
            local center = opener:GetPos() + upOffset
            local yawOffset = math.Rand( 0, 360 )
            for i = 1, beartrapCount do
                local yaw = yawOffset + ( i / beartrapCount ) * 360
                local offset = Angle( 0, yaw, 0 ):Forward() * beartrapRingRadius
                local trap = GAMEMODE:SpawnABearTrap( center + offset )
                if IsValid( trap ) then
                    trap.glee_GuiltFreeInflictor = true

                end
            end
        end,
    },
    { -- a coughing baby, handed straight to them if they've got room
        weight = { min = 3, max = 1 },
        punish = function( pos, opener )
            local baby = ents.Create( "glee_coughing_baby" )
            if not IsValid( baby ) then return end

            baby:SetPos( pos + upOffset )
            baby:Spawn()

            local carrying = terminator_Extras.glee_Carrying
            if carrying.HasRoomFor( opener, "glee_backpackable_coughingbaby" ) then
                carrying.Carry( opener, baby )

            end
        end,
    },
    { -- coal, black lung if they hang around it, a pile of it for the very naughty
        weight = { min = 4, max = 2 },
        punish = function( pos, _, severity )
            local count = math.Round( Lerp( severity, coalCount.min, coalCount.max ) )
            for _ = 1, count do
                local coal = ents.Create( "glee_christmas_coal" )
                if not IsValid( coal ) then return end

                coal:SetPos( pos + upOffset )
                coal:SetAngles( AngleRand() )
                coal:Spawn()

                -- scatter the pile so the lumps don't spawn inside eachother
                local phys = coal:GetPhysicsObject()
                if count > 1 and IsValid( phys ) then
                    phys:SetVelocity( VectorRand() * 100 + Vector( 0, 0, 150 ) )

                end
            end
        end,
    },
    { -- manhacks
        weight = { min = 4, max = 2 },
        punish = function( pos )
            for _ = 1, manhackCount do
                local offset = VectorRand() * 20
                offset.z = math.abs( offset.z )

                local manhack = ents.Create( "npc_manhack" )
                manhack:SetPos( pos + upOffset + offset )
                manhack:SetAngles( AngleRand() )
                manhack:Spawn()

                manhack:SetLagCompensated( true )
                SafeRemoveEntityDelayed( manhack, manhackLifetime )

            end
        end,
    },
    { -- lightning
        weight = { min = 2, max = 3 },
        minGuilt = 50,
        punish = function( pos )
            local lightning = ents.Create( "glee_lightning" )
            lightning:SetPos( pos )
            lightning:SetPowa( lightningPowa )
            lightning:Spawn()

        end,
    },
    { -- a pack of hecklers
        weight = { min = 2, max = 3 },
        punish = function( pos )
            infernalBurst( pos )
            for _ = 1, math.random( hecklerCount.min, hecklerCount.max ) do
                summonInfernal( "terminator_nextbot_infernalskeleton", pos )

            end
        end,
    },
    { -- tnt
        weight = { min = 1, max = 4 },
        punish = function( pos )
            local tnt = ents.Create( "glee_timed_tnt" )
            if not IsValid( tnt ) then return end

            tnt:SetPos( pos + upOffset )
            tnt:SetAngles( Angle( 0, math.random( -180, 180 ), 0 ) )
            tnt:Spawn()

        end,
    },
    { -- a big gland bomb, already burning, it goes off once the fire's eaten through its health
        weight = { min = 1, max = 3 },
        punish = function( pos )
            local bomb = spawnGland( pos )
            if not IsValid( bomb ) then return end

            bomb:Ignite( glandBurnTime )

        end,
    },
    { -- a whole box of them, scattered, not burning, very rare
        weight = { min = 0.1, max = 0.5 },
        minGuilt = 35, -- VERY_GUILTY, see sh_guilt.lua
        punish = function( pos )
            for _ = 1, glandPileCount do
                local bomb = spawnGland( pos )
                if not IsValid( bomb ) then return end

                local phys = bomb:GetPhysicsObject()
                if IsValid( phys ) then
                    phys:SetVelocity( VectorRand() * 200 + Vector( 0, 0, 250 ) )

                end
            end
        end,
    },
    { -- a rumbler
        weight = { min = 0.5, max = 3 },
        punish = function( pos )
            infernalBurst( pos )
            summonInfernal( "terminator_nextbot_infernalskeleton_large", pos )

        end,
    },
    { -- a sentinel
        weight = { min = 0, max = 2 },
        punish = function( pos )
            infernalBurst( pos )
            summonInfernal( "terminator_nextbot_infernalskeleton_big", pos )

        end,
    },
}

-- returns the punishment, and the severity it's punishing at
local function pickPunishment( guilt )
    local severity = math.Clamp( math.Remap( guilt, severityGuilt.min, severityGuilt.max, 0, 1 ), 0, 1 )

    local weights = {}
    local totalWeight = 0
    for i, punishment in ipairs( punishments ) do
        local tooInnocent = punishment.minGuilt and guilt <= punishment.minGuilt
        weights[i] = tooInnocent and 0 or Lerp( severity, punishment.weight.min, punishment.weight.max )
        totalWeight = totalWeight + weights[i]

    end

    local roll = math.Rand( 0, totalWeight )
    for i, punishment in ipairs( punishments ) do
        if weights[i] <= 0 then continue end -- a roll of exactly 0 would land on it
        roll = roll - weights[i]
        if roll <= 0 then return punishment, severity end

    end

    return punishments[#punishments], severity

end

local naughtyNotifyDist = 750 -- the living within this hear who it was

local function notifyNaughty( opener, pos )
    local nearby = {}
    local ghosts = {}
    local notifyDistSqr = naughtyNotifyDist ^ 2
    for _, ply in ipairs( player.GetAll() ) do
        if ply == opener then continue end

        if ply:Health() <= 0 then
            table.insert( ghosts, ply )

        elseif ply:GetPos():DistToSqr( pos ) < notifyDistSqr then
            table.insert( nearby, ply )

        end
    end

    huntersGlee_Notify( { opener }, {
        text = { alive = "NAUGHTY ENERGY DETECTED" },
        description = "You are naughty, consider becoming nice",
        kind = "alert",
        time = 8,
    } )
    huntersGlee_Notify( nearby, {
        text = { alive = "NAUGHTY ENERGY DETECTED" },
        description = "Source: " .. opener:Nick() .. "\nSuggested action: do not let them open gifts.",
        kind = "alert",
        time = 8,
    } )
    huntersGlee_Notify( ghosts, {
        text = opener:Nick() .. "'s naughty deeds,\nhave gotten them a fitting gift...",
        style = "soulthought",
    } )

end
-- ------------------------------------------------------------------------------

function ENT:OpenBox( opener )
    generic_KillProgressBar( opener, "glee_christmas_present_open" )

    local effect = EffectData()
    effect:SetOrigin( self:GetPos() )
    util.Effect( "glee_christmas_sparkles", effect )

    local guilt = getGuilt( opener )
    if math.Rand( 0, 1 ) < getPunishChance( guilt ) then
        local punishment, severity = pickPunishment( guilt )
        punishment.punish( self:GetPos(), opener, severity )
        notifyNaughty( opener, self:GetPos() )

        SafeRemoveEntity( self )
        return

    end

    for _ = 1, math.random( 1, 2 ) do
        local supply = ents.Create( "glee_christmas_present_loot" )
        if IsValid( supply ) then
            supply:SetPos( self:GetPos() + Vector( 0, 0, 20 ) )
            supply:Spawn()

            local phys = supply:GetPhysicsObject()
            if IsValid( phys ) then
                phys:SetVelocity( VectorRand() * 200 + Vector( 0, 0, 300 ) )

            end
        end
    end

    SafeRemoveEntity( self )

end
