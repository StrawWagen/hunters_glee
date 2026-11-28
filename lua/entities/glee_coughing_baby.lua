-- credit to https://steamcommunity.com/sharedfiles/filedetails/?id=3393889422 for the og addon

--[[
    A baby that coughs, rolls about, and cries when it's left alone.
    Carried with glee_backpackable_coughingbaby.

    Its cry score climbs while it's loose, and holding it calms it, see GetCryScoreRate.
    Upset, it cries once a period, the period stretching as it ages, see CryPeriodForAge.
    Each cry panics everyone nearby, and runs glee_coughingbaby_cried( baby ).
    Dying runs glee_coughingbaby_died( baby, attacker ), before it bursts.

    The Coughing Baby bargain hooks both, see sh_default_bargains.lua.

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

local glee_Carrying = terminator_Extras.glee_Carrying

glee_Carrying.MakeCarryable( ENT, "glee_backpackable_coughingbaby" )
ENT.GleeActions = { glee_Carrying.PickUpAction }


-- Crying, what the bargain reads too -----------------------------------------

-- a loop, it's played for CryDuration then stopped, see UpdateCrySound
ENT.CrySound = "ambient/voices/crying_loop1.wav"
ENT.CryDuration = 3

local firstCryPeriod = 5
local lastCryPeriod = 60
local cryPeriodRampTime = 600 -- seconds alive, until it's down to one cry every lastCryPeriod

-- seconds between cries, for a baby this many seconds old
-- the bargain keeps the haunting on the same schedule, after the baby's gone
function ENT.CryPeriodForAge( age )
    return Lerp( math.Clamp( age / cryPeriodRampTime, 0, 1 ), firstCryPeriod, lastCryPeriod )

end

function ENT:SetupDataTables()
    self:NetworkVar( "Float", "CryingUntil" ) -- CurTime, see UpdateCrySound

end


-- Tuning ---------------------------------------------------------------------

local babyModel = "models/props_c17/doll01.mdl"
local babyScale = 1.5 -- the soul's too

local maxHealth = 50
local regenInterval = 10 -- seconds per point of health
local onBackDamageMul = 0.25

-- cry score, per second
local cryScoreLoose = 1
local cryScoreOnBack = 0.1
local cryScoreInHands = -1
local cryScoreRocked = -3 -- instead of InHands

local cryScoreMax = 20
local upsetCryScore = 10 -- at or above this, it cries

local cryPitch = 140
local cryPanic = 25
local cryPanicRadius = 700
local cryHearRadius = 2000 -- for the hunters, the alerter ignores sounds from glee_ classes

local soulLifetime = 10 -- its cry's a loop too, it'd never stop


-- Sounds and gibs ------------------------------------------------------------

local coughSounds = {
    "ambient/voices/cough1.wav",
    "ambient/voices/cough2.wav",
    "ambient/voices/cough3.wav",
    "ambient/voices/cough4.wav",
}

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

local soulColor = Color( 52, 133, 132, 100 )


function ENT:Initialize()
    if not SERVER then return end

    self:SetModel( babyModel )
    self:PhysicsInit( SOLID_VPHYSICS )
    self:SetMoveType( MOVETYPE_VPHYSICS )
    self:SetSolid( SOLID_VPHYSICS )
    self:SetModelScale( babyScale, 0 )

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


-- Coughing -------------------------------------------------------------------

function ENT:RollAbout()
    local phys = self:GetPhysicsObject()
    if not IsValid( phys ) then return end

    phys:ApplyForceCenter( Vector( math.random( -200, 200 ), math.random( -200, 200 ), math.random( 50, 150 ) ) )

end

function ENT:Vomit()
    self:EmitSound( vomitSounds[math.random( #vomitSounds )], 75, math.random( 90, 110 ) )
    self:RollAbout()

    local radius = 50
    for _ = 1, math.random( 50, 100 ) do
        local decalPos = self:GetPos() + Vector( math.random( -radius, radius ), math.random( -radius, radius ), 0 )
        util.Decal( yellowBloodDecals[math.random( #yellowBloodDecals )], decalPos + Vector( 0, 0, 10 ), decalPos - Vector( 0, 0, 10 ) )

    end

    local effectData = EffectData()
    effectData:SetOrigin( self:GetPos() )
    util.Effect( "BloodImpact", effectData )

end

function ENT:CoughThink()
    if CurTime() > self.glee_NextCough then
        self:EmitSound( coughSounds[math.random( #coughSounds )] )
        self:RollAbout()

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

-- carried weapons are always glee_backpackable_coughingbaby, or its twin
function ENT:IsOnBack()
    local wep = glee_Carrying.GetCarrierWeapon( self )
    return IsValid( wep ) and wep:GetOnBack()

end

function ENT:OnTakeDamage( dmgInfo )
    if self:Health() <= 0 then return end -- already bursting, see Die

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

    for _ = 1, math.random( 5, 10 ) do
        local decalPos = self:GetPos() + Vector( math.random( -50, 50 ), math.random( -50, 50 ), 0 )
        util.Decal( bloodDecals[math.random( #bloodDecals )], decalPos + Vector( 0, 0, 10 ), decalPos - Vector( 0, 0, 10 ) )

    end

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
    if wep:GetRocking() then return cryScoreRocked end

    return cryScoreInHands

end

function ENT:Cry()
    local now = CurTime()
    self.glee_NextCry = now + self.CryPeriodForAge( now - self.glee_BornAt )
    self:SetCryingUntil( now + self.CryDuration )

    sound.EmitHint( SOUND_COMBAT, self:GetPos(), cryHearRadius, self.CryDuration, self )

    -- the gamemode's, there's no panic outside it
    if GAMEMODE.PanicSource then
        GAMEMODE:PanicSource( self:WorldSpaceCenter(), cryPanic, cryPanicRadius )

    end

    hook.Run( "glee_coughingbaby_cried", self )

end

function ENT:CryThink( dt )
    self.glee_CryScore = math.Clamp( self.glee_CryScore + self:GetCryScoreRate() * dt, 0, cryScoreMax )

    if self.glee_CryScore < upsetCryScore then return end
    if CurTime() < self.glee_NextCry then return end

    self:Cry()

end


-- Dying ----------------------------------------------------------------------

function ENT:SpawnSoul()
    local soul = ents.Create( "prop_physics" )
    if not IsValid( soul ) then return end

    soul:SetModel( babyModel )
    soul:SetPos( self:GetPos() + Vector( 0, 0, 10 ) )
    soul:SetRenderMode( RENDERMODE_TRANSALPHA )
    soul:SetColor( soulColor )
    soul:SetModelScale( babyScale, 0 )
    soul:Spawn()
    soul:Activate()

    soul:SetCollisionGroup( COLLISION_GROUP_WORLD )
    local phys = soul:GetPhysicsObject()
    if IsValid( phys ) then
        phys:EnableGravity( false )
        phys:SetMass( 1 )
        phys:ApplyForceCenter( Vector( math.random( -100, 100 ), math.random( -100, 100 ), math.random( -100, 100 ) ) )

    end

    local crySound = self.CrySound
    soul:EmitSound( crySound, 75, 100 )
    soul:SetRenderFX( kRenderFxHologram )

    timer.Simple( soulLifetime, function()
        if not IsValid( soul ) then return end
        soul:StopSound( crySound )
        soul:Remove()

    end )
end

-- gibs, a soul, and gone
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

    self:SpawnSoul()
    self:Remove()

end

-- only from health running out
-- being removed isn't dying, escaping with it on your back removes it, so does cleanup
function ENT:Die( attacker )
    hook.Run( "glee_coughingbaby_died", self, attacker )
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

    -- every tick
    function ENT:UpdateCrySound()
        if CurTime() >= self:GetCryingUntil() then
            self:StopCrySound()
            return

        end
        if self.glee_CrySound and self.glee_CrySound:IsPlaying() then return end

        self:StopCrySound()
        self.glee_CrySound = CreateSound( self, self.CrySound )
        self.glee_CrySound:SetSoundLevel( 80 )
        self.glee_CrySound:PlayEx( 1, cryPitch )

    end

    function ENT:OnRemove()
        self:StopCrySound()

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
