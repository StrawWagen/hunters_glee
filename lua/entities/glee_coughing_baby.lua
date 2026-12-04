-- credit to https://steamcommunity.com/sharedfiles/filedetails/?id=3393889422 for the og addon

--[[
    A baby that coughs, rolls about, and cries when it's left alone.
    Carried with glee_backpackable_coughingbaby.

    Its cry score climbs while it's loose, and holding it calms it, see GetCryScoreRate.
    Upset, it cries once a period, the period stretching as it ages, see CryPeriodForAge.
    Each cry panics everyone nearby at its loudest, and runs glee_coughingbaby_cried( baby ) then.
    Every hit runs glee_coughingbaby_hurt( baby, attacker ), the killing one too.
    Dying runs glee_coughingbaby_died( baby, attacker, soul ), before it bursts, see glee_coughing_baby_soul.

    The Coughing Baby bargain hooks all three, see sh_default_bargains.lua.
    It also reads glee_BornAt, CurTime when the baby was made, to keep the haunting on the baby's cry schedule.

    Server blocks run Coughing, Health, Crying, Dying, all driven from Think at their bottom.
    The cry is heard through the clientside block after them.
]]

AddCSLuaFile()

ENT.Base = "base_gmodentity"
ENT.Type = "anim"

ENT.PrintName = "Coughing Baby"
ENT.Author = "Hockernusious"
ENT.Category = "Hunter's Glee"
ENT.Spawnable = true
ENT.AdminSpawnable = true

if CLIENT then
    terminator_Extras.glee_CL_SetupSent( ENT, "glee_coughing_baby", "materials/entities/glee_coughing_baby.png" )

end

local glee_Carrying = terminator_Extras.glee_Carrying

glee_Carrying.MakeCarryable( ENT, "glee_backpackable_coughingbaby" )
ENT.GleeActions = { glee_Carrying.PickUpAction } -- lifted with use, see ENT:Use, then reload carries it


-- Crying, what the bargain reads too -----------------------------------------

-- played once per cry, see UpdateCrySound
ENT.CrySound = "hunters_glee/babycrysoundeveryoneknows.mp3"
ENT.CryDuration = 10 -- the mp3's length
ENT.CryPeakDelay = 5 -- seconds in, when the mp3's loudest, the panic hits then

local firstCryPeriod = 20
local lastCryPeriod = 90
local cryPeriodRampTime = 600 -- seconds alive, until it's down to one cry every lastCryPeriod

-- seconds between cries, for a baby this many seconds old
-- the bargain keeps the haunting on the same schedule, after the baby's gone
function ENT.CryPeriodForAge( age )
    return Lerp( math.Clamp( age / cryPeriodRampTime, 0, 1 ), firstCryPeriod, lastCryPeriod )

end

function ENT:SetupDataTables()
    self:NetworkVar( "Float", "CryingUntil" ) -- CurTime, see UpdateCrySound
    self:NetworkVar( "Bool", "Upset" ) -- cry score's at upsetCryScore, the sad loop plays, see UpdateCrySound
    self:NetworkVar( "Float", "LastCough" ) -- CurTime, the carrier's viewmodel puffs on it, see glee_backpackable_coughingbaby

end


-- Tuning ---------------------------------------------------------------------

local babyModel = "models/props_c17/doll01.mdl"
local babyScale = 1.5

local maxHealth = 50
local regenInterval = 10 -- seconds per point of health
local onBackDamageMul = 0.25

-- cry score, per second
local cryScoreLoose = 1
local cryScoreOnBack = 0.1
local cryScoreInHands = -1
local cryScoreRocked = -3 -- instead of InHands

local rockedCoughQuiet = 6 -- seconds without a cough, after it stops being rocked

local cryScoreMax = 20
local upsetCryScore = 10 -- at or above this, it cries

local cryPanic = 25
local cryPanicRadius = 700
local cryHearRadius = 2000 -- for the hunters, the alerter ignores sounds from glee_ classes

-- "the baby's sad right now", under the cries, ducked while one plays
local sadLoopSound = "ambient/voices/crying_loop1.wav"
local sadPitch = 140
local sadDuckFade = 0.5 -- seconds


-- Sounds and gibs ------------------------------------------------------------

local coughSounds = {
    "ambient/voices/cough1.wav",
    "ambient/voices/cough2.wav",
    "ambient/voices/cough3.wav",
    "ambient/voices/cough4.wav",
}

local vecDown = Vector( 0, 0, -1 )

local bloodDecals = {
    "Blood",
    "BloodDecal",
    "BloodSplat",
    "BloodSplatLarge",
    "BloodSplatSmall",
}

local yellowBloodDecals = {
    "YellowBlood",
    "YellowBloodSplatter",
    "YellowBloodSpurt",
}

local painSounds = {
    "npc/headcrab_poison/ph_pain1.wav",
    "npc/headcrab_poison/ph_pain2.wav",
    "npc/headcrab_poison/ph_pain3.wav",
    "npc/headcrab_poison/ph_wallpain1.wav",
    "npc/headcrab_poison/ph_wallpain2.wav",
    "npc/headcrab_poison/ph_wallpain3.wav",
}

local vomitSounds = {
    "ambient/levels/canals/toxic_slime_gurgle2.wav",
    "ambient/levels/canals/toxic_slime_gurgle3.wav",
    "ambient/levels/canals/toxic_slime_gurgle4.wav",
    "ambient/levels/canals/toxic_slime_gurgle5.wav",
    "ambient/levels/canals/toxic_slime_gurgle6.wav",
    "ambient/levels/canals/toxic_slime_gurgle7.wav",
    "ambient/levels/canals/toxic_slime_gurgle8.wav",
}

local chunkModels = {
    "models/props_junk/watermelon01_chunk02b.mdl",
    "models/props_junk/watermelon01_chunk02c.mdl",
}

local skullGib = "models/Gibs/HGIBS.mdl"
local spineGib = "models/Gibs/HGIBS_spine.mdl"


-- shared, or the client's traces miss it, and use can't find it, see THE_SLOP_HOLE.md "Scaled entities"
function ENT:Initialize()
    self:SetModel( babyModel )
    self:PhysicsInit( SOLID_VPHYSICS )
    self:SetSolid( SOLID_VPHYSICS )
    self:SetModelScale( babyScale, 0.000001 )

    if not SERVER then return end

    self:SetMoveType( MOVETYPE_VPHYSICS )
    self:SetUseType( SIMPLE_USE )

    local phys = self:GetPhysicsObject()
    if IsValid( phys ) then
        phys:Wake()

    end

    self:SetMaxHealth( maxHealth )
    self:SetHealth( maxHealth )

    local now = CurTime()
    self.glee_BornAt = now
    self.glee_LastThink = now
    self.glee_NextCough = now + math.random( 2, 5 )
    self.glee_NextRegen = now + regenInterval
    self.glee_NextCry = now
    self.glee_CryScore = cryScoreMax -- a new baby wants holding

end


-- Lifting --------------------------------------------------------------------

-- scripted entities don't get the engine's +use lift, see THE_SLOP_HOLE.md "Carryable entities"
function ENT:Use( user )
    if not user:IsPlayer() then return end
    if user:Health() <= 0 then return end

    if user:IsPlayerHolding() then
        user:DropObject()

    else
        user:PickupObject( self )

    end
end


-- How it's carried -----------------------------------------------------------

-- carried weapons are always glee_backpackable_coughingbaby, or its twin
function ENT:IsOnBack()
    local wep = glee_Carrying.GetCarrierWeapon( self )
    return IsValid( wep ) and wep:GetOnBack()

end

function ENT:IsBeingRocked()
    local wep = glee_Carrying.GetCarrierWeapon( self )
    return IsValid( wep ) and not wep:GetOnBack() and wep:GetRocking()

end


-- Coughing -------------------------------------------------------------------

function ENT:RollAbout()
    local phys = self:GetPhysicsObject()
    if not IsValid( phys ) then return end

    phys:ApplyForceCenter( Vector( math.random( -200, 200 ), math.random( -200, 200 ), math.random( 50, 150 ) ) )

end

-- no filter, the baby gets splattered too
function ENT:SprayDecals( decals, count )
    local center = self:WorldSpaceCenter()

    for _ = 1, count do
        local decalEnd = center + ( vecDown * 100 ) + ( VectorRand() * 75 )
        util.Decal( decals[math.random( #decals )], center, decalEnd )

    end
end

function ENT:Vomit()
    self:EmitSound( vomitSounds[math.random( #vomitSounds )], 75, math.random( 90, 110 ) )
    self:RollAbout()

    self:SprayDecals( yellowBloodDecals, math.random( 50, 100 ) )

    local effectData = EffectData()
    effectData:SetOrigin( self:GetPos() )
    util.Effect( "BloodImpact", effectData )

end

function ENT:CoughThink()
    if self:IsBeingRocked() then
        self.glee_NextCough = math.max( self.glee_NextCough, CurTime() + rockedCoughQuiet )

    end

    if CurTime() > self.glee_NextCough then
        self:EmitSound( coughSounds[math.random( #coughSounds )] )
        self:RollAbout()
        self:SetLastCough( CurTime() )

        self.glee_NextCough = CurTime() + math.Rand( 0.5, 3 )

    elseif math.random( 0, 10000 ) == 1 then
        self:Vomit()

    end
end


-- Health ---------------------------------------------------------------------

function ENT:RegenThink()
    if CurTime() < self.glee_NextRegen then return end
    self.glee_NextRegen = CurTime() + regenInterval

    self:SetHealth( math.min( self:Health() + 1, self:GetMaxHealth() ) )

end

function ENT:OnTakeDamage( dmgInfo )
    if self:Health() <= 0 then return end -- already bursting, see Die

    self:TakePhysicsDamage( dmgInfo )

    local damage = dmgInfo:GetDamage()
    if self:IsOnBack() then
        damage = damage * onBackDamageMul

    end

    -- health's a whole number, SetHealth would round every hit up a point
    -- so what's left under a point carries over to the next hit
    damage = damage + ( self.glee_DamageCarry or 0 )
    local wholeDamage = math.floor( damage )
    self.glee_DamageCarry = damage - wholeDamage

    self:SetHealth( self:Health() - wholeDamage )
    self:RollAbout()

    -- run even when the hit's too small to take health yet
    -- so the bargain panics a parent for every hit, that's intended
    hook.Run( "glee_coughingbaby_hurt", self, dmgInfo:GetAttacker() )

    self:SprayDecals( bloodDecals, math.random( 5, 10 ) )

    if self:Health() <= 0 then
        self:Die( dmgInfo:GetAttacker() )
        return

    end

    self:EmitSound( painSounds[math.random( #painSounds )], 75, math.random( 90, 110 ) )

    local effectData = EffectData()
    effectData:SetOrigin( self:GetPos() )
    util.Effect( "BloodImpact", effectData )

end


-- Crying ---------------------------------------------------------------------

-- per second, how fast it's getting upset, negative while it's calming down
function ENT:GetCryScoreRate()
    local wep = glee_Carrying.GetCarrierWeapon( self )
    if not IsValid( wep ) then return cryScoreLoose end
    if wep:GetOnBack() then return cryScoreOnBack end
    if self:IsBeingRocked() then return cryScoreRocked end

    return cryScoreInHands

end

function ENT:Cry()
    local now = CurTime()
    self.glee_NextCry = now + self.CryPeriodForAge( now - self.glee_BornAt )
    self:SetCryingUntil( now + self.CryDuration )

    sound.EmitHint( SOUND_COMBAT, self:GetPos(), cryHearRadius, self.CryDuration, self )

    self.glee_CryPeakAt = now + self.CryPeakDelay

end

-- at the cry's loudest
function ENT:CryPeakThink()
    if not self.glee_CryPeakAt then return end
    if CurTime() < self.glee_CryPeakAt then return end

    self.glee_CryPeakAt = nil

    -- the gamemode's, there's no panic outside it
    if GAMEMODE.PanicSource then
        GAMEMODE:PanicSource( self:WorldSpaceCenter(), cryPanic, cryPanicRadius )

    end

    hook.Run( "glee_coughingbaby_cried", self )

end

function ENT:CryThink( dt )
    self:CryPeakThink()

    self.glee_CryScore = math.Clamp( self.glee_CryScore + self:GetCryScoreRate() * dt, 0, cryScoreMax )

    local upset = self.glee_CryScore >= upsetCryScore
    self:SetUpset( upset )

    if not upset then return end
    if CurTime() < self.glee_NextCry then return end

    self:Cry()

end


-- Dying ----------------------------------------------------------------------

-- returns the soul, NULL if it couldn't be made
function ENT:SpawnSoul()
    local soul = ents.Create( "glee_coughing_baby_soul" )
    if not IsValid( soul ) then return soul end

    soul:SetModel( babyModel )
    soul:SetModelScale( babyScale, 0 )
    soul:SetPos( self:GetPos() + Vector( 0, 0, 10 ) )
    soul:Spawn()

    return soul

end

-- gibs, and gone
function ENT:Explode()
    local effectData = EffectData()
    effectData:SetOrigin( self:GetPos() )
    util.Effect( "BloodImpact", effectData, true, true )

    local specialGibs = 0
    for _ = 1, math.random( 4, 16 ) do
        local gib = ents.Create( "prop_physics" )
        if not IsValid( gib ) then continue end

        local special = specialGibs < 2 and math.random( 1, 8 ) == 1
        if special then
            gib:SetModel( math.random( 1, 2 ) == 1 and skullGib or spineGib )
            gib:SetModelScale( 0.5, 0 )
            specialGibs = specialGibs + 1

        else
            gib:SetModel( chunkModels[math.random( #chunkModels )] )

        end

        gib:SetPos( self:GetPos() )
        gib:SetAngles( AngleRand() )
        gib:Spawn()
        gib:Activate()

        local phys = gib:GetPhysicsObject()
        if IsValid( phys ) then
            phys:ApplyForceCenter( Vector( math.random( -100, 100 ), math.random( -100, 100 ), math.random( 100, 200 ) ) )

        end

        gib:AddCallback( "PhysicsCollide", function( _, data )
            util.Decal( bloodDecals[math.random( #bloodDecals )], data.HitPos + data.HitNormal, data.HitPos - data.HitNormal )

        end )
    end

    self:Remove()

end

-- only from health running out
-- being removed isn't dying, escaping with it on your back removes it, so does cleanup
function ENT:Die( attacker )
    local soul = self:SpawnSoul()
    hook.Run( "glee_coughingbaby_died", self, attacker, soul )
    self:Explode()

end


-- Think ----------------------------------------------------------------------

function ENT:Think()
    if CLIENT then
        self:UpdateCrySound()
        return

    end

    local now = CurTime()
    local dt = now - self.glee_LastThink
    self.glee_LastThink = now

    self:CoughThink()
    self:CryThink( dt )
    self:RegenThink()

    self:NextThink( now )
    return true

end


-- Hearing the cry, clientside ------------------------------------------------

-- clientside, so everyone in earshot hears it, not just whoever was when it started
if CLIENT then
    function ENT:StopCrySound()
        if self.glee_CrySound then
            self.glee_CrySound:Stop()

        end
        self.glee_CrySound = nil

    end

    function ENT:StopSadSound()
        if self.glee_SadSound then
            self.glee_SadSound:Stop()

        end
        self.glee_SadSound = nil

    end

    function ENT:UpdateCrySound()
        local cryingUntil = self:GetCryingUntil()
        local crying = CurTime() < cryingUntil

        -- once per cry, it'd restart when the mp3 ends a hair before CryingUntil
        if not crying then
            self:StopCrySound()

        elseif self.glee_CryHeardFor ~= cryingUntil then
            self.glee_CryHeardFor = cryingUntil
            self:StopCrySound()
            self.glee_CrySound = CreateSound( self, self.CrySound )
            self.glee_CrySound:SetSoundLevel( 80 )
            self.glee_CrySound:Play()

        end

        if not self:GetUpset() then
            self:StopSadSound()
            return

        end

        -- restarted when the engine cuts it, like leaving the PVS
        if not ( self.glee_SadSound and self.glee_SadSound:IsPlaying() ) then
            self:StopSadSound()
            self.glee_SadSound = CreateSound( self, sadLoopSound )
            self.glee_SadSound:SetSoundLevel( 80 )
            self.glee_SadSound:PlayEx( crying and 0 or 1, sadPitch )
            self.glee_SadDucked = crying

        end

        -- only on change, every call restarts the fade
        if self.glee_SadDucked ~= crying then
            self.glee_SadDucked = crying
            self.glee_SadSound:ChangeVolume( crying and 0 or 1, sadDuckFade )

        end
    end

    function ENT:OnRemove()
        self:StopCrySound()
        self:StopSadSound()

    end
end


-- Spawning around the map ----------------------------------------------------

if not SERVER then return end

hook.Add( "InitPostEntity", "glee_coughing_baby_spawning", function()
    if not GAMEMODE.IsReallyHuntersGlee then return end

    local maxCount = 1
    if math.random( 0, 100 ) <= 5 then
        maxCount = math.random( 15, 25 )

    end

    GAMEMODE:RandomlySpawnEntTbl( "glee_coughing_baby", {
        maxCount = maxCount,
        chance = math.Rand( 0.3, 0.9 ),
        minAreaSize = 25,
    } )
end )
