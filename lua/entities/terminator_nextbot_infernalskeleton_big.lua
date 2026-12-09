AddCSLuaFile()

ENT.Base = "terminator_nextbot_infernalskeleton_large"
DEFINE_BASECLASS( ENT.Base )
ENT.PrintName = "Infernal Sentinel"
ENT.Spawnable = false

ENT.IsEldritch = true
ENT.IsFodder = false
ENT.CoroutineThresh = terminator_Extras.baseCoroutineThresh / 25
ENT.glee_SkullWorthMul = 2
ENT.InfernalSkeletonDeathPcf = "glee_infernal_skeleton_boss_death" -- death charge up

terminator_Extras.RegisterNPC( "terminator_nextbot_infernalskeleton_big", ENT, {
    Weapons = { "weapon_infernalskeleton_fists" },

} )


ENT.Term_BaseMsBetweenSteps = 600
ENT.Term_FootstepMsReductionPerUnitSpeed = 0.5

ENT.Term_FootstepSound = { -- running sounds
    {
        path = "NPC_Strider.Footstep",
        lvl = 78,
        pitch = 90,
    },
    {
        path = "NPC_Strider.Footstep",
        lvl = 78,
        pitch = 90,
    },
}
ENT.Term_FootstepShake = {
    amplitude = 4,
    frequency = 20,
    duration = 0.5,
    radius = 1750,
}

local IdleActivity = ACT_HL2MP_IDLE_ZOMBIE
ENT.IdleActivity = IdleActivity
ENT.IdleActivityTranslations = {
    [ACT_MP_STAND_IDLE]                 = IdleActivity,
    [ACT_MP_WALK]                       = ACT_HL2MP_WALK_ZOMBIE_01,
    [ACT_MP_RUN]                        = ACT_HL2MP_RUN_PANICKED, -- handled by SkeleAngryRunAct
    [ACT_MP_CROUCH_IDLE]                = ACT_HL2MP_IDLE_CROUCH,
    [ACT_MP_CROUCHWALK]                 = ACT_HL2MP_WALK_CROUCH,
    [ACT_MP_ATTACK_STAND_PRIMARYFIRE]   = IdleActivity + 5,
    [ACT_MP_ATTACK_CROUCH_PRIMARYFIRE]  = IdleActivity + 5,
    [ACT_MP_RELOAD_STAND]               = IdleActivity + 6,
    [ACT_MP_RELOAD_CROUCH]              = IdleActivity + 7,
    [ACT_MP_JUMP]                       = ACT_HL2MP_JUMP_FIST,
    [ACT_MP_SWIM]                       = ACT_HL2MP_SWIM,
    [ACT_LAND]                          = ACT_LAND,
}
ENT.term_AnimsWithIdealSpeed = true

-- shares the Ambler's action name, so it replaces that action rather than adding to it
ENT.MySpecialActions = {
    ["Call"] = {
        inBind = IN_RELOAD,
        drawHint = true,
        name = "Call",
        desc = "Scream and intimidate your enemy", -- unused for now
        ratelimit = 8,

        svAction = function( driveController, driver, bot )
            local allPlyFilter = terminator_Extras.recipFilterAllTargetablePlayers()
            bot:EmitSound( "ambient/levels/streetwar/gunship_distant2.wav", 120, 120, 1, CHAN_STATIC, SND_NOFLAGS, 0, allPlyFilter )
            bot:EmitSound( "npc/stalker/go_alert2a.wav", 120, 15, 0.5, CHAN_STATIC, SND_NOFLAGS, 0, allPlyFilter )
            bot:EmitSound( "hunters_glee/169628__dinsfire__male-voice-screaming-loudly.wav", 90, 40, 1, CHAN_STATIC, SND_NOFLAGS, 0, allPlyFilter )
            bot:EmitSound( "npc/combine_gunship/see_enemy.wav", 90, 30, 1, CHAN_STATIC )

            -- Do the gesture, with a slower rate, and dont block movement while it happens
            bot:DoGesture( ACT_GMOD_GESTURE_TAUNT_ZOMBIE, 0.75, false )

            bot:Anger( 8 )

            util.ScreenShake( bot:WorldSpaceCenter(), 10, 20, 5, 2000, true )

        end,
    }
}

if CLIENT then
    function ENT:GetFireEffects()
        return {
            { effect = "glee_infernal_skeleton_boss_fire", isGlee = true },
        }

    end
    return

end

ENT.HealthRegen = 50 -- health regen per interval
ENT.HealthRegenInterval = 1 -- time between health regens

ENT.TakesFallDamage = false
ENT.Sentinel_ExplosionDamageMaxHpFrac = 0.25

ENT.ChargeCrushes = true
ENT.ChargeCrushDmgMinSpeed = 500 -- only the sprint

local shockwaveStartingHeight = 250
local fallHeightPerLandingScale = 200
local maxLandingScale = 4

local explosionStartingHeight = 750
local explosionSizePerFallHeight = 0.25
local startingExplosionSize = 500
local endingExplosionSize = 5000
local explosionDamagePerLandingScale = 150
local explosionEffectScaleMul = 0.75

local regenMinRunSpeedFrac = 0.9

ENT.SimplePathSettings = {
    range = 1600, -- DuelEnemyDist * 2, it charges far faster than it turns
}

-- runs around pits, instead of straight into them
function ENT:SkeleChaseTo( myTbl, pos )
    myTbl.SimplePathTo( self, myTbl, pos, 35, true )

    -- there's a way on foot, so no leaping. the large's handler turns this off too, but a pass late
    if myTbl.IsOnSimplePath( self, myTbl ) then
        myTbl.Term_Leaps = false

    end
end

ENT.MyClassTask = {
    OnDamaged = function( self, data, dmg )
        if data.inOwnBlast and dmg:GetAttacker() == self then return true end

    end,
    DealtGoombaDamage = function( self, data, damage, fallHeight, _dealtTo )
        if fallHeight <= shockwaveStartingHeight then return end
        local myPos = self:GetPos()
        local scale = fallHeight / fallHeightPerLandingScale
        scale = math.Clamp( scale, 0, maxLandingScale )

        local shock = EffectData()
        shock:SetOrigin( myPos )
        shock:SetScale( scale )
        util.Effect( "eff_huntersglee_infernal_landing", shock )

        if fallHeight < explosionStartingHeight then return end

        local dmgRad = fallHeight * explosionSizePerFallHeight
        dmgRad = math.Clamp( dmgRad, startingExplosionSize, endingExplosionSize )

        local dmg = explosionDamagePerLandingScale * scale
        data.inOwnBlast = true
        util.BlastDamage( self, self, self:GetPos(), dmgRad, dmg )
        data.inOwnBlast = nil

        local selfDmg = DamageInfo()
        selfDmg:SetAttacker( game.GetWorld() )
        selfDmg:SetInflictor( game.GetWorld() )
        selfDmg:SetDamageType( DMG_FALL )
        selfDmg:SetDamage( self:GetMaxHealth() * self.Sentinel_ExplosionDamageMaxHpFrac )
        self:TakeDamageInfo( selfDmg )

        local splode = EffectData()
        splode:SetOrigin( myPos )
        splode:SetNormal( Vector( 0, 0, 1 ) )
        splode:SetScale( scale * explosionEffectScaleMul )
        util.Effect( "glee_huge_m9k_splode", splode )

    end,
    BlockHealthRegen = function( self, _data, _regenAmnt )
        if not self:IsOnGround() then return true end
        if self:GetCurrentSpeed() < self.RunSpeed * regenMinRunSpeedFrac then return true end

    end,
    PreventBecomeRagdollOnKilled = function( self, _data )
        self:SetNotSolid( true )
        SafeRemoveEntityDelayed( self, 0.5 ) -- the explosion effect plays from us, it needs us around for a moment
        return true, true

    end,
    OnKilled = function( self, data )
        self:SkeletonDeathFinishFX()

    end,
}

ENT.TERM_MODELSCALE = 1.75 -- inherited CollisionBounds are scaled by this
local standxy = 8
local crouchxy = 7
ENT.CollisionBounds = { Vector( -standxy, -standxy, 0 ), Vector( standxy, standxy, 45 ) } -- this is then scaled by modelscale
ENT.CrouchCollisionBounds = { Vector( -crouchxy, -crouchxy, 0 ), Vector( crouchxy, crouchxy, 30 ) } -- this is then scaled by modelscale
ENT.MyPhysicsMass = 2000

ENT.SpawnHealth = 3500

ENT.FistDamageMul = 10
ENT.FistRangeMul = 1.75
ENT.FistDamageType = bit.bor( DMG_BURN, DMG_CRUSH )
ENT.CloseEnemyDistance = 200
ENT.JumpHeight = 1000
ENT.DefaultStepHeight = 18
ENT.StandingStepHeight = ENT.DefaultStepHeight * 2 -- used in crouch toggle in motionoverrides
ENT.CrouchingStepHeight = ENT.DefaultStepHeight * 1
ENT.StepHeight = ENT.StandingStepHeight

ENT.AccelerationSpeed = 200
ENT.SkeleRunSpeed = 1000
ENT.SkeleAngryRunAct = ACT_HL2MP_RUN_FAST

ENT.IdleLoopingSounds = { "ambient/levels/streetwar/city_riot1.wav", "ambient/levels/citadel/datatransmalevx01.wav" }
ENT.AngryLoopingSounds = { "ambient/fire/fire_big_loop1.wav" }

ENT.infernSkele_IdleSounds = {
    "npc/strider/strider_hunt1.wav",
    "npc/strider/strider_hunt2.wav",
    "npc/strider/strider_hunt3.wav",
    "ambient/levels/citadel/strange_talk1.wav",
    "ambient/levels/citadel/strange_talk8.wav",
    "npc/stalker/breathing3.wav",
    "ambient/levels/citadel/datatransrandom02.wav",
    "ambient/levels/citadel/datatransrandom03.wav",
}

ENT.SkeleDeathAnim = "taunt_zombie_original"
ENT.SkeleDeathAnimRate = 0.35
ENT.SkeleCallInterval = 35
ENT.SkeleRunsAfterEnemySprints = false

function ENT:SkeletonSpotFX()
    self:Term_SpeakSoundNow( "npc/stalker/stalker_alert" .. math.random( 1, 2 ) .. "b.wav", math.random( 25, 35 ), -10 )

end

function ENT:SkeletonChargeFX()
    -- catch any charges that happened without a warning
    local calledRecently = CurTime() - self:GetLastActionTime( "Call" ) < self.SkeleCallInterval
    if IsValid( self:GetEnemy() ) and not calledRecently and self:CanTakeAction( "Call" ) then
        self:TakeAction( "Call" )
        return

    end

    self:Term_SpeakSoundNow( "npc/stalker/stalker_scream" .. math.random( 2, 3 ) .. ".wav", math.random( -10, -5 ) )

end

local igniteBlastDamage = 5
local igniteBlastForce = 50000 -- hurts barely, but throws things
local igniteBlastPlayerSpeed = 700 -- players ignore damage force, this is a velocity in units a second
local igniteBlastLift = Vector( 0, 0, 0.5 )
local igniteBlastBlockedMul = 0.1 -- damage multiplier for things behind walls

local function igniteNearby( pos, radius, time, igniter )
    for _, thing in ipairs( ents.FindInSphere( pos, radius ) ) do
        if not IsValid( thing ) then continue end
        if IsValid( thing:GetParent() ) then continue end
        if not terminator_Extras.glee_IgniteThingSafe( thing, time, igniter, igniter ) then continue end

        local dir = ( thing:WorldSpaceCenter() - pos ):GetNormalized() + igniteBlastLift
        dir:Normalize()

        local damage = igniteBlastDamage
        if not terminator_Extras.PosCanSee( pos, thing:WorldSpaceCenter() ) then
            damage = damage * igniteBlastBlockedMul

        end

        local blast = DamageInfo()
        blast:SetDamage( damage )
        blast:SetDamageType( DMG_BLAST )
        blast:SetDamagePosition( pos )
        blast:SetDamageForce( dir * igniteBlastForce )
        blast:SetAttacker( igniter )
        blast:SetInflictor( igniter )
        thing:TakeDamageInfo( blast )

        if thing:IsPlayer() and thing:Alive() then
            thing:SetVelocity( dir * igniteBlastPlayerSpeed )
            if GAMEMODE.BlameForFallDamage then
                GAMEMODE:BlameForFallDamage( thing, igniter, igniter )

            end
        end
    end
end

function ENT:SkeletonDeathFX()
    local allPlyFilter = terminator_Extras.recipFilterAllTargetablePlayers()
    self:EmitSound( "ambient/levels/streetwar/gunship_distant2.wav", 120, 140, 1, CHAN_STATIC, SND_NOFLAGS, 0, allPlyFilter )
    self:EmitSound( "npc/stalker/go_alert2a.wav", 120, 30, 0.5, CHAN_STATIC, SND_NOFLAGS, 0, allPlyFilter )
    self:EmitSound( "hunters_glee/169628__dinsfire__male-voice-screaming-loudly.wav", 90, 50, 1, CHAN_STATIC, SND_NOFLAGS, 0, allPlyFilter )
    self:EmitSound( "npc/combine_gunship/see_enemy.wav", 90, 40, 1, CHAN_STATIC )
    self:EmitSound( "ambient/levels/citadel/citadel_hit1_adpcm.wav", 90, 50, 1, CHAN_STATIC )

    igniteNearby( self:WorldSpaceCenter(), 200, 1.5, self )

    util.ScreenShake( self:WorldSpaceCenter(), 10, 20, 5, 3000, true )
    util.ScreenShake( self:WorldSpaceCenter(), 100, 20, 5, 1000, true )

    timer.Simple( 1.5, function()
        if not IsValid( self ) then return end
        self:EmitSound( "physics/nearmiss/whoosh_huge1.wav", 100, math.random( 80, 90 ), CHAN_STATIC )
        self:EmitSound( "physics/nearmiss/whoosh_huge1.wav", 100, math.random( 60, 70 ), CHAN_STATIC )
        self:EmitSound( "ambient/levels/citadel/zapper_warmup4.wav", 100, math.random( 80, 90 ), 1, CHAN_STATIC )
        igniteNearby( self:WorldSpaceCenter(), 150, 1.5, self )
        util.ScreenShake( self:WorldSpaceCenter(), 5, 20, 5, 3000, true )

    end )
    timer.Simple( 3, function()
        if not IsValid( self ) then return end
        self:EmitSound( "physics/nearmiss/whoosh_large4.wav", 100, math.random( 50, 60 ), CHAN_STATIC )
        self:EmitSound( "physics/nearmiss/whoosh_large4.wav", 100, math.random( 40, 50 ), CHAN_STATIC )
        igniteNearby( self:WorldSpaceCenter(), 300, 5, self )
        util.ScreenShake( self:WorldSpaceCenter(), 10, 20, 5, 3000, true )

    end )

end

function ENT:SkeletonDeathFinishFX()
    terminator_Extras.StopPFXFromEnt( self.InfernalSkeletonDeathPcf, self )
    terminator_Extras.DoPFXFromEnt( "glee_infernal_skeleton_boss_explosion", self )
    self:EmitSound( "ambient/levels/labs/electric_explosion3.wav", 100, math.random( 80, 90 ), 1, CHAN_STATIC )

    self:EmitSound( "ambient/levels/labs/electric_explosion3.wav", 150, 98, 1, CHAN_STATIC )
    self:EmitSound( "ambient/explosions/explode_6.wav", 110, 140, 0.5, CHAN_STATIC )
    self:EmitSound( "ambient/explosions/explode_9.wav", 120, 60, 1, CHAN_STATIC )
    util.ScreenShake( self:GetPos(), 15, 20, 8, 8000, true )
    util.ScreenShake( self:GetPos(), 50, 20, 4, 2000, true )
    igniteNearby( self:WorldSpaceCenter(), 600, 8, self )

end

function ENT:SkeletonJumpFX( height )
    self:Term_SpeakSoundNow( "npc/stalker/stalker_alert3b.wav", math.random( 0, 30 ) )
    local scale = height / 300
    scale = math.Clamp( scale, 0, 4 )

    local myPos = self:GetPos()

    local shock = EffectData()
    shock:SetOrigin( myPos )
    shock:SetScale( scale )
    util.Effect( "eff_huntersglee_infernal_landing", shock )
    sound.Play( "physics/concrete/concrete_break3.wav", myPos, 85, math.random( 20, 40 ) )

end