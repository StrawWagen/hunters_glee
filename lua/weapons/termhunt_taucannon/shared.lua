
local GAMEMODE = GAMEMODE or GM

-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=2885673816
-- had to completely cleanup the code, what a mess

SWEP.Base                		= "weapon_base"
SWEP.Category            		= "Hunter's Glee"
SWEP.Spawnable           		= true
SWEP.AdminOnly 					= false
SWEP.UseHands 					= true

SWEP.ViewModel 					= "models/weapons/TauMmod/c_gauss.mdl"
SWEP.WorldModel 				= "models/weapons/TauMmod/w_gauss.mdl"

SWEP.Primary.Sound 				= "weapons/gauss/fire1.wav"
SWEP.Primary.ClipSize    		= -1
SWEP.Primary.DefaultClip 		= 100
SWEP.Primary.Automatic   		= true
SWEP.Primary.Ammo               = "Uranium_235"

SWEP.Secondary.ClipSize  		= -1
SWEP.Secondary.Delay            = 3
SWEP.Secondary.DefaultClip 		= -1
SWEP.Secondary.Automatic        = true
SWEP.Secondary.Ammo             = ""


SWEP.PrintName    	= "TAU CANNON"
SWEP.Author       	= "Dnjido + StrawWagen"
SWEP.Instructions 	= "Charge up for massive damage! But don't let it overcharge!"
SWEP.ViewModelFOV 	= 58
SWEP.Slot         	= 4

SWEP.HoldType       = "ar2"


SWEP.DrawCrosshair = true

SWEP.Weight = 25

SWEP.AutoSwitchTo = true
SWEP.AutoSwitchFrom = false

if CLIENT then
    terminator_Extras.glee_CL_SetupSwep( SWEP, "termhunt_taucannon", "materials/entities/termhunt_taucannon.png" )

    function SWEP:CustomAmmoDisplay()
        local owner = self:GetOwner()
        if not IsValid( owner ) then return end
        local ammo = owner:GetAmmoCount( self:GetPrimaryAmmoType() )
        return {
            Draw = true,
            PrimaryClip = ammo
        }
    end
    function SWEP:HintPostStack()
        local owner = self:GetOwner()

        if self:Clip1() <= 0 and owner:GetAmmoCount( self.Primary.Ammo ) <= 0 then return true, "You need to purchase a refill in the shop...\nIt's EMPTY!" end

        if not owner:GetNW2Bool( "glee_taucannon_primaryfired", false ) then return true, "PRIMARY ATTACK to... attack..." end
        if not owner:GetNW2Bool( "glee_taucannon_secondaryfired", false ) then return true, "Hold SECONDARY ATTACK to charge the tau cannon.\nDon't let it overcharge!" end

    end
end

local max_Charge = 20
local charge_SlowdownThresh = 10
SWEP.MaxCharge = max_Charge -- cl_chargeglow.lua reads these too
SWEP.ChargeSlowdownThresh = charge_SlowdownThresh
local gauss_Dmg = 75
local gauss_HullSize = 2

function SWEP:SetupDataTables()
    self:NetworkVar( "Int", 0, "ChargeLevel" )

end

function SWEP:Deploy()
    self:EmitSound( "hunters_glee/weapons/gauss/gauss_deploy.wav" )

    return true

end

function SWEP:Holster( switchingTo )
    -- charge can't be banked across a weapon switch, that'd dodge the overcharge
    -- no switchingTo means a strip or removal, so don't fire then
    if SERVER and self:GetChargeLevel() > 0 then
        if IsValid( switchingTo ) then
            self:DumpCharge()

        else
            self:SetChargeLevel( 0 )

        end
    end

    self:KillSound()
    return true

end

function SWEP:Initialize()
    self.nextSprintTime = 0
    self:SetChargeLevel( 0 )
    self:SetHoldType( self.HoldType )

end

local instaKillBlacklist = {
    ["prop_vehicle_apc"] = true,
    ["npc_helicopter"] = true,
    ["npc_combinegunship"] = true,
}

-- Beam, what others see and hear ----------------------------------------

-- near miss sounds, for anyone the beam passes close to
-- other clients never run FireBullets, so the server has to tell them
local flybySounds = {
    "weapons/gauss/fire1.wav",
}
local flybyBulletors = {
    "weapons/fx/nearmiss/bulletltor03.wav",
    "weapons/fx/nearmiss/bulletltor04.wav",
    "weapons/fx/nearmiss/bulletltor14.wav",
    "weapons/fx/nearmiss/bulletltor06.wav",
}
local flybyRadius = 150

local function beamFlyby( shooter, start, hitPos, chargeLevel )
    local radius = flybyRadius + chargeLevel * 10

    for _, ply in player.Iterator() do
        if ply == shooter then continue end

        local earPos = ply:EyePos()
        local dist, nearest, distAlong = util.DistanceToLine( start, hitPos, earPos )
        if dist > radius then continue end
        if distAlong <= 0 then continue end -- behind the muzzle, the beam never passed them

        local occluded = util.TraceLine( {
            start = nearest,
            endpos = earPos,
            mask = MASK_SOLID_BRUSHONLY,
        } ).Hit
        if occluded then continue end

        local filter = RecipientFilter()
        filter:AddPlayer( ply )

        local closeness = 1 - dist / radius
        local snd = flybySounds[math.random( #flybySounds )]
        EmitSound( snd, nearest, 0, CHAN_STATIC, 0.25 + closeness * 0.5, 75 + chargeLevel, SND_NOFLAGS, math.random( 140, 180 ) - chargeLevel, 0, filter )

        local sndBulletor = flybyBulletors[math.random( #flybyBulletors )]
        EmitSound( sndBulletor, nearest, 0, CHAN_ITEM, 0.1 + closeness * 0.5, 75 + chargeLevel, SND_NOFLAGS, math.random( 180, 200 ) - chargeLevel, 0, filter )

    end
end

-- sent from the server so everyone sees one impact, the shooter included
local function beamImpact( hitPos, hitNormal, chargeLevel, hitWorld )
    local impactData = EffectData()
    impactData:SetOrigin( hitPos )
    impactData:SetNormal( hitNormal )
    impactData:SetScale( chargeLevel )
    impactData:SetFlags( hitWorld and 1 or 0 )
    util.Effect( "eff_huntersglee_tauimpact", impactData, true, true )

end

-- Firing and handling ---------------------------------------------------

function SWEP:DumpCharge()
    local owner = self:GetOwner()

    local chargeLevel = self:GetChargeLevel()
    if chargeLevel <= 0 then return end

    local validOwner = IsValid( owner )

    if SERVER and validOwner then
        owner:SetNW2Bool( "glee_taucannon_secondaryfired", true )

    end

    self:KillSound()
    local lvl = 75 + chargeLevel * 0.5

    self:EmitSound( self.Primary.Sound, lvl, 100 + -chargeLevel )
    self:SendWeaponAnim( ACT_VM_SECONDARYATTACK )

    local bullet = {}

    local needsSplode
    if SERVER and chargeLevel >= charge_SlowdownThresh then
        needsSplode = true

    end

    -- every bullet in the volley shares one line, so only the first one's trace is kept
    local beamStart, beamEnd, beamNormal, beamHitSky, beamHitWorld
    bullet.Callback = function( _attacker, trace, dmginfo )
        if not beamEnd then
            beamStart = trace.StartPos
            beamEnd = trace.HitPos
            beamNormal = trace.HitNormal
            beamHitSky = trace.HitSky
            beamHitWorld = trace.HitWorld

        end

        if needsSplode then
            local attacker = IsValid( owner ) and owner or self
            terminator_Extras.GleeFancySplode( trace.HitPos + trace.HitNormal * 10, 10 * chargeLevel, 8 * chargeLevel, attacker, self )

        end

        dmginfo:SetDamageType( bit.bor( DMG_AIRBOAT, DMG_BLAST ) )
        local effectdata = EffectData()
        for _ = 0, max_Charge, chargeLevel * max_Charge do
            effectdata:SetNormal( trace.HitNormal )
            effectdata:SetOrigin( trace.HitPos )
            util.Effect( "StunstickImpact", effectdata )

        end

        if not SERVER then return end

        local class = trace.Entity:GetClass()
        if chargeLevel == max_Charge then
            terminator_Extras.DoPFXAtPos( "glee_taucannon_explosion", trace.HitPos )
            hook.Run( "glee_taucannon_overchargehit", trace.Entity, self )

            if not instaKillBlacklist[class] then
                trace.Entity:SetHealth( 0 )
                trace.Entity.glee_LastSetHealthReason = "glee_taucannon_overcharge_instantkill"

            end
        end
    end

    local hullSizeMul = 1
    hullSizeMul = hullSizeMul + chargeLevel / 2

    local num = 1 + chargeLevel / 4
    local damage = gauss_Dmg * ( chargeLevel^1.1 )
    local dir = validOwner and owner:GetAimVector() or self:GetForward()
    local start = validOwner and owner:GetShootPos() or ( self:GetPos() + dir * 25 )

    bullet.Num      = num
    bullet.Dir      = dir
    bullet.Src      = start
    bullet.Force    = 500 + chargeLevel * 5
    bullet.Spread   = Vector( 0, 0, 0 )
    bullet.HullSize = gauss_HullSize
    bullet.Damage   = damage
    bullet.Tracer	= 0 -- drawn below, so the width can follow the charge
    bullet.Attacker = owner
    self:FireBullets( bullet )

    if beamEnd then
        -- the shooter predicts their own beam, and the server's util.Effect skips them while they do
        -- prediction reruns the same shot, so only its first run draws
        if SERVER or IsFirstTimePredicted() then
            local beamData = EffectData()
            beamData:SetStart( beamStart )
            beamData:SetOrigin( beamEnd )
            beamData:SetEntity( self )
            beamData:SetAttachment( 1 )
            beamData:SetScale( chargeLevel )
            util.Effect( "eff_huntersglee_taubeam", beamData )

        end

        if SERVER then
            beamFlyby( owner, beamStart, beamEnd, chargeLevel )

            if not beamHitSky then
                beamImpact( beamEnd, beamNormal, chargeLevel, beamHitWorld )

            end
        end
    end

    if validOwner then
        local forceDir = -dir
        if owner:OnGround() then
            if owner:Crouching() then
                forceDir = forceDir + Vector( 0, 0, -1 )

            else
                forceDir = forceDir + Vector( 0, 0, 0.01 )

            end
            forceDir:Normalize()

        end

        local force
        if chargeLevel >= charge_SlowdownThresh then
            force = 250 + chargeLevel * 100

        else
            force = chargeLevel * 100

        end
        owner:SetVelocity( forceDir * force )

        if GAMEMODE.GivePanic then
            local panic = chargeLevel
            if not owner:OnGround() then
                panic = panic * 4

            end
            GAMEMODE:GivePanic( owner, panic )

        end
    else
        self:GetPhysicsObject():ApplyForceCenter( -dir * chargeLevel * 1000 )

    end

    if chargeLevel >= charge_SlowdownThresh then
        self:EmitSound( "weapons/physcannon/superphys_launch4.wav", 90, 140 + -chargeLevel, 1, CHAN_STATIC )

    end

    self:SetChargeLevel( 0 )

end

function SWEP:KillSound() -- you NEED to call this in all the places where it's called. DO NOT TRUST LOOPING SOUNDS!
    if self.chargeSound and self.chargeSound:IsPlaying() then
        self.chargeSound:Stop()

    end
    self.chargeSound = nil
    if self.overchargeSound and self.overchargeSound:IsPlaying() then
        self.overchargeSound:Stop()

    end
    self.overchargeSound = nil
end

function SWEP:Think()
    local owner = self:GetOwner()
    if not IsValid( owner ) then return end

    local chargeLevel = self:GetChargeLevel()

    local vel = owner:GetVelocity():Length()
    local crouchspeed = owner:GetWalkSpeed() * owner:GetCrouchedWalkSpeed()
    local CHARGING = owner:KeyDown( IN_ATTACK2 )
    if not owner:KeyDown( IN_ATTACK ) and not CHARGING then
        local STARTING_SPRINTING = owner:KeyDown( IN_SPEED ) and vel >= crouchspeed and owner:OnGround() and CurTime() > self.nextSprintTime
        if STARTING_SPRINTING then
            self:SendWeaponAnim( ACT_VM_SPRINT_IDLE )
            self.nextSprintTime = CurTime() + 1
            self.nextInspect = CurTime() + 1

        end
        local DONE_SPRINTING = owner:KeyReleased( IN_SPEED ) or ( owner:KeyDown( IN_SPEED ) and vel < crouchspeed ) or ( owner:KeyDown( IN_SPEED ) and not owner:OnGround() )
        if DONE_SPRINTING then
            self.nextInspect = CurTime() + 0.25
            self:SendWeaponAnim( ACT_VM_IDLE )

        end
    end

    if owner:IsPlayer() and CHARGING and chargeLevel > 0 then
        if not self.chargeSound then -- first think, create the sound
            local chargeSound = CreateSound( owner, "hunters_glee/weapons/gauss/chargeloop.wav" )
            self.chargeSound = chargeSound
            self:CallOnRemove( "gleetau_chargeSound", function() -- ALWAYS KILL THE SOUND WHEN GUN GOES AWAY
                if chargeSound and chargeSound:IsPlaying() then
                    chargeSound:Stop()

                end
            end )

        else -- ok next think, chargesound is created
            if not self.chargeSound:IsPlaying() then -- otherwise stopsound would break the sound, small one tho since the sound is cleaned up when charging stops
                self.chargeSound:Play()

            end
            if chargeLevel < max_Charge then -- and manage pitch
                local pitch = 100 + 15 * chargeLevel
                if chargeLevel > charge_SlowdownThresh then
                    local remainder = chargeLevel - charge_SlowdownThresh
                    pitch = pitch + -30 * remainder

                end
                self.chargeSound:ChangePitch( pitch, 0 )

            end
        end
        if not self.overchargeSound then -- overcharging warning sound
            local overchargeSound = CreateSound( owner, "ambient/levels/labs/teleport_malfunctioning.wav" )
            self.overchargeSound = overchargeSound
            self:CallOnRemove( "gleetau_overchargeSound", function() -- ALWAYS MAKE SURE LOOPING SOUNDS WILL BE KILLED
                if overchargeSound and overchargeSound:IsPlaying() then
                    overchargeSound:Stop()

                end
            end )

        elseif chargeLevel > charge_SlowdownThresh then -- decrease the pitch the more it overcharges
            if not self.overchargeSound:IsPlaying() then -- stopsound WILL be called somehow
                self.overchargeSound:Play()

            end
            local pitch = 100 + 15 * ( chargeLevel - charge_SlowdownThresh ) -- high pitch to low
            local volume = 0.5 + ( chargeLevel - charge_SlowdownThresh ) * 0.05 -- low volume to high
            self.overchargeSound:ChangePitch( pitch, 0 )
            self.overchargeSound:ChangeVolume( volume, 0 )

            if SERVER then -- just makes bots react to scary weapon
                local eyeTr = owner:GetEyeTrace()
                sound.EmitHint( SOUND_DANGER, eyeTr.HitPos, 50 + chargeLevel * 25, 1 )
                if GAMEMODE.PanicSource then
                    GAMEMODE:PanicSource( eyeTr.HitPos, 15, 200 )

                end
                local aimEnt = eyeTr.Entity
                if IsValid( aimEnt ) and aimEnt.ReallyAnger then
                    aimEnt:ReallyAnger( chargeLevel * 0.5 )

                end
            end
        end
    end
    if SERVER and self.chargeSound and chargeLevel == 0 then
        self:KillSound()

    end

    if owner:IsPlayer() and owner:KeyReleased( IN_ATTACK2 ) and chargeLevel ~= 0 and IsFirstTimePredicted() then
        self:DumpCharge()

    end
end

function SWEP:Reload()
    local nextInspect = self.nextInspect or 0
    if nextInspect > CurTime() then return end

    self.nextInspect = CurTime() + 1

    self:DefaultReload( ACT_VM_RELOAD )
    local owner = self:GetOwner()
    if owner:KeyPressed( IN_RELOAD ) then
        self:SendWeaponAnim( ACT_VM_IDLE_DEPLOYED_1 )
        timer.Create( "ts", 0.5, 1, function()
            if not IsValid( self ) then return end
            self:EmitSound( "hunters_glee/weapons/gauss/gauss_fidget.wav" )

        end )
    end
end

function SWEP:PrimaryAttack()
    local owner = self:GetOwner()
    if not IsValid( owner ) then return end

    self:SetNextPrimaryFire( CurTime() + 0.2 )
    self:SetNextSecondaryFire( CurTime() + 1 )
    self.nextInspect = CurTime() + 1

    local canFire = not owner:IsPlayer() or owner:GetAmmoCount( self.Primary.Ammo ) > 0
    if not canFire then return end

    self:EmitSound( self.Primary.Sound )
    self:SendWeaponAnim( ACT_VM_PRIMARYATTACK )
    owner:SetAnimation( PLAYER_ATTACK1 )
    if owner.RemoveAmmo then
        owner:RemoveAmmo( 1, self.Primary.Ammo )

    end

    if SERVER then
        owner:SetNW2Bool( "glee_taucannon_primaryfired", true )

    end

    local bullet = {}

    bullet.Num = 1
    bullet.Dir = owner:GetAimVector()
    bullet.Src = owner:GetShootPos()
    bullet.Force = 100
    bullet.Spread = Vector( 0, 0, 0 )
    bullet.HullSize = 1
    bullet.Damage = 20
    bullet.Tracer		= 1
    bullet.TracerName		= "HL1GaussBeam_GMOD"
    bullet.Attacker = owner

    local beamStart, beamEnd
    bullet.Callback = function( _, trace, dmginfo )
        beamStart = trace.StartPos
        beamEnd = trace.HitPos

        local hitEnt = trace.Entity
        if not hitEnt.isGleeRescueHeli then
            dmginfo:SetDamageType( bit.bor( DMG_AIRBOAT, DMG_BLAST ) )

        end
        if trace.Normal:Dot( trace.HitNormal ) < 0.5 then
            timer.Simple( 0, function()
                if not IsValid( self ) then return end
                local newOwner = self:GetOwner()
                if not IsValid( self ) or not IsValid( owner ) or newOwner ~= owner then return end
                local effectdata = EffectData()
                effectdata:SetNormal( trace.HitNormal )
                effectdata:SetOrigin( trace.HitPos )
                util.Effect( "StunstickImpact", effectdata )

                local bulletCallback = {}

                bulletCallback.Callback = function( _, trace2, dmgInfo2 )
                    local hitEnt2 = trace2.Entity
                    if hitEnt2.isGleeRescueHeli then return end
                    dmgInfo2:SetDamageType( bit.bor( DMG_AIRBOAT, DMG_BLAST ) )

                end

                bulletCallback.Num = 1
                -- reflect the aim direction off the surface we hit
                local aimDir = owner:GetAimVector()
                local hitNormal = trace.HitNormal
                bulletCallback.Dir = aimDir - 2 * aimDir:Dot( hitNormal ) * hitNormal
                bulletCallback.Src = trace.HitPos
                bulletCallback.Force = 100
                bulletCallback.Spread = Vector( 0.01, 0.01, 0 )
                bulletCallback.HullSize = gauss_HullSize
                bulletCallback.Damage = gauss_Dmg
                bulletCallback.Tracer		= 0
                bulletCallback.Attacker = owner
                self:FireBullets( bulletCallback )

            end )

        else
            local effectdata = EffectData()
            effectdata:SetNormal( trace.HitNormal )
            effectdata:SetOrigin( trace.HitPos )
            util.Effect( "StunstickImpact", effectdata )

        end
    end

    self:FireBullets( bullet )

    if SERVER and beamEnd then
        beamFlyby( owner, beamStart, beamEnd, 1 )

    end
end

-- always drop tau cannon and trigger DumpCharge on death
hook.Add( "DoPlayerDeath", "glee_taucannon_drop", function( ply )
    if ply.DropWeaponKeepAmmo then return end -- let glee weapon dropper do its thing

    local weapon = ply:GetActiveWeapon()

    if not IsValid( weapon ) or weapon:GetClass() ~= "termhunt_taucannon" then return end

    if weapon:GetChargeLevel() <= 0 then return end

    ply:DropWeapon( weapon )
    timer.Simple( 30, function()
        if not IsValid( weapon ) then return end
        local newOwner = weapon:GetOwner()
        if IsValid( newOwner ) then return end
        SafeRemoveEntity( weapon )

    end )
end )

function SWEP:OnDrop()
    if self:GetChargeLevel() > 0 then
        self:DumpCharge()

    end
    self:KillSound()
    self:SetChargeLevel( 0 )

end

function SWEP:OwnerChanged()
    self:KillSound()

end

function SWEP:OnRemove()
    self:KillSound()

end

function SWEP:DoImpactEffect()
    return true

end

function SWEP:FireAnimationEvent()
    return true

end

function SWEP:Explode() -- YOU LET IT OVERCHARGE!
    local owner = self:GetOwner()
    if not IsValid( owner ) then return end

    self:KillSound()
    self:EmitSound( "ambient/levels/labs/electric_explosion3.wav", 90, 80, 1, CHAN_STATIC )
    self:EmitSound( "ambient/levels/labs/electric_explosion4.wav", 90, 120, 1, CHAN_STATIC )
    self:SendWeaponAnim( ACT_VM_SECONDARYATTACK )

    local effectdata = EffectData()
    effectdata:SetOrigin( owner:GetPos() )
    effectdata:SetScale( 1 )
    util.Effect( "Explosion", effectdata )

    if not SERVER then return end

    util.BlastDamage( self, owner, owner:WorldSpaceCenter(), 500, 1000 )

    local dmginfo = DamageInfo()
    dmginfo:SetDamage( 1000 )
    dmginfo:SetAttacker( owner )
    dmginfo:SetInflictor( self )
    dmginfo:SetDamageType( bit.bor( DMG_BLAST, DMG_AIRBOAT ) )
    owner:TakeDamageInfo( dmginfo )

    if owner.DropWeaponKeepAmmo then
        owner:DropWeaponKeepAmmo( self )

    else
        owner:DropWeapon( self )

    end
end

function SWEP:SecondaryAttack()
    if not IsFirstTimePredicted() then return end
    self.nextInspect = CurTime() + 1
    local owner = self:GetOwner()
    if owner.RemoveAmmo and self:Ammo1() ~= 0 then
        local chargeLevel = self:GetChargeLevel()
        if chargeLevel < max_Charge then
            chargeLevel = chargeLevel + 1
            self:SetChargeLevel( chargeLevel )
            if SERVER and owner.RemoveAmmo then
                owner:RemoveAmmo( 1, self.Primary.Ammo )

            end
        else
            if SERVER then
                self:DumpCharge()
                self:Explode()

            end
            return

        end
        local add = 0.2
        if chargeLevel > charge_SlowdownThresh then
            local overThresh = ( chargeLevel - charge_SlowdownThresh )
            if GAMEMODE.GivePanic then
                GAMEMODE:GivePanic( owner, overThresh^1.5 )

            end
            add = add + overThresh * 0.1

        end
        self:SetNextSecondaryFire( CurTime() + add )
        self:SetNextPrimaryFire( CurTime() + add + 0.5 )
        if SERVER then
            self:SendWeaponAnim( ACT_VM_PULLBACK )
            local amp = chargeLevel
            local fre = max_Charge - chargeLevel
            local dur = add * 2
            local rad = 100 + chargeLevel * 50
            util.ScreenShake( owner:WorldSpaceCenter(), amp, fre, dur, rad, true )

        end
    end
end

AddCSLuaFile( "cl_chargeglow.lua" )
if CLIENT then
    include( "cl_chargeglow.lua" )

end

if not SERVER then return end
if not GAMEMODE.RandomlySpawnEntTbl then return end

GAMEMODE:RandomlySpawnEntTbl( "termhunt_taucannon", {
    maxCount = 1,
    chance = math.Rand( 0, 1 ),
    radius = math.random( 1000, 10000 ),
} )
