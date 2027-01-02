-- Prototype physgun, a skull weapon. Lifts light things, fires heavy nails.
-- Based on "Accurate HL2 Beta Physgun SWEP" by Matsilagi, its models, textures, sounds and icons.
-- https://steamcommunity.com/sharedfiles/filedetails/?id=3843273692
-- The beta physgun is Valve's, from Half-Life 2.

SWEP.Base           = "weapon_base"
SWEP.Category       = "Hunter's Glee"
SWEP.Spawnable      = true
SWEP.AdminOnly      = false
SWEP.PrintName      = "[REPLACE ONCE NAME IS FINALIZED]"
SWEP.Author         = ""
SWEP.Instructions   = "Lift light things, hold use to turn them. Fire nails, hold to rev. Reload on a nail to rip it out."

SWEP.ViewModel      = "models/glee/physgun_beta/c_physgun_beta.mdl"
SWEP.WorldModel     = "models/glee/physgun_beta/w_physgun_beta.mdl"
SWEP.ViewModelFOV   = 57
SWEP.UseHands       = true
SWEP.HoldType       = "physgun"

SWEP.Slot           = 4
SWEP.SlotPos        = 3
SWEP.Weight         = 15
SWEP.DrawAmmo       = true
SWEP.DrawCrosshair  = true
SWEP.AutoSwitchTo   = true
SWEP.AutoSwitchFrom = true

SWEP.Primary.ClipSize      = -1
SWEP.Primary.DefaultClip   = 20
SWEP.Primary.Automatic     = true
SWEP.Primary.Ammo          = "GLEE_STRONG_NAILS" -- not the Nailer's, those are cheap

SWEP.Secondary.ClipSize    = -1
SWEP.Secondary.DefaultClip = -1
SWEP.Secondary.Automatic   = true
SWEP.Secondary.Ammo        = "none"

-- the beam
SWEP.GrabRange       = 600
SWEP.MinHoldDistance = 60
SWEP.MaxLiftMass     = 80 -- kg, counting whatever's attached. the gravity gun manages 250
SWEP.MaxHoldSpeed    = 300
SWEP.RipRange        = 600
SWEP.RipTime         = 0.45 -- the beam strains this long before the nail gives

-- the nails
local tapDelay      = 0.6  -- between taps, slower than the barrage so revving is worth it
local revAfter      = 0.25 -- held longer than this, it's not a tap
local revTime       = 1.6
local barrageDelay  = 0.25
local nailSpeed     = 2500
local nailSpread    = 0.012 -- under a degree
SWEP.RevAfter = revAfter
SWEP.RevTime  = revTime

local spinUpSound   = "npc/attack_helicopter/aheli_charge_up.wav"
local spinDownSound = "vehicles/airboat/fan_motor_shut_off1.wav"
local onSound       = "hunters_glee/physgun_beta/physgun_on.wav"
local offSound      = "hunters_glee/physgun_beta/physgun_off.wav"
local fireSound     = "weapons/crossbow/fire1.wav"
local emptySound    = "weapons/pistol/pistol_empty.wav"

function SWEP:SetupDataTables()
    self:NetworkVar( "Float", "RevStart" ) -- when secondary went down, 0 when it's up
    self:NetworkVar( "Bool", "Revving" )
    self:NetworkVar( "Bool", "BeamActive" )
    self:NetworkVar( "Entity", "HeldEnt" )
    self:NetworkVar( "Vector", "HeldOffset" ) -- where the beam has it, local to it
    self:NetworkVar( "Entity", "RipNail" )
    self:NetworkVar( "Float", "RipAt" )

end

function SWEP:Initialize()
    self:SetHoldType( self.HoldType )

end

function SWEP:RevFraction()
    if not self:GetRevving() then return 0 end

    return math.Clamp( ( CurTime() - self:GetRevStart() - revAfter ) / revTime, 0, 1 )

end

function SWEP:NailCount()
    local owner = self:GetOwner()
    if not IsValid( owner ) or not owner:IsPlayer() then return 0 end

    return owner:GetAmmoCount( self.Primary.Ammo )

end

function SWEP:PlayAnim( act )
    self:SendWeaponAnim( act )

    local owner = self:GetOwner()
    local vm = IsValid( owner ) and owner:IsPlayer() and owner:GetViewModel()
    self.glee_nextIdle = CurTime() + ( IsValid( vm ) and vm:SequenceDuration() or 1 )

end

-- while it's holding something, use turns that and nothing else
function SWEP:OwnsUseKey()
    return IsValid( self:GetHeldEnt() )

end

-- Nails -----------------------------------------------------------------

function SWEP:SpawnNail( owner )
    if not SERVER then return end

    local aim = ( owner:GetAimVector() + VectorRand() * nailSpread ):GetNormalized()
    local nail = ents.Create( "glee_prototype_nail" )
    if not IsValid( nail ) then return end

    nail:SetPos( owner:GetShootPos() )
    nail:SetAngles( aim:Angle() )
    nail:Spawn()
    nail:Launch( owner, aim * nailSpeed )

end

-- false when there's nothing to fire
function SWEP:FireNail()
    local owner = self:GetOwner()

    if self:NailCount() <= 0 then
        if IsFirstTimePredicted() then
            self:EmitSound( emptySound, 60, 100, 1, CHAN_ITEM )

        end
        return false

    end

    self:TakePrimaryAmmo( 1 )
    self:PlayAnim( ACT_VM_SECONDARYATTACK )
    owner:SetAnimation( PLAYER_ATTACK1 )

    if IsFirstTimePredicted() then
        self:EmitSound( fireSound, 80, 125, 1, CHAN_WEAPON )
        local yaw = util.SharedRandom( "glee_prototype_physgun_punch", -0.7, 0.7 )
        owner:ViewPunch( Angle( -1.5, yaw, 0 ) )

    end

    if SERVER then
        owner:SetNW2Bool( "glee_protophys_fired", true )
        self:SpawnNail( owner )

    end

    return true

end

function SWEP:StopRevving()
    local wasRevving = self:GetRevving()
    self:SetRevStart( 0 )
    self:SetRevving( false )

    if not wasRevving then return end
    self:StopSound( spinUpSound )

    if IsFirstTimePredicted() then
        self:EmitSound( spinDownSound, 75, 130, 1, CHAN_STATIC )

    end
end

-- a tap is one nail, fired on release. holding just revs up into the barrage
function SWEP:NailThink( owner )
    local cur = CurTime()

    if not owner:KeyDown( IN_ATTACK2 ) then
        if self:GetRevStart() == 0 then return end

        local tapped = not self:GetRevving()
        self:StopRevving()
        if not tapped or cur < self:GetNextSecondaryFire() then return end

        self:SetNextSecondaryFire( cur + tapDelay )
        self:FireNail() -- clicks if there's none
        return

    end

    if self:GetRevStart() == 0 then
        self:SetRevStart( cur )
        return

    end

    local heldFor = cur - self:GetRevStart()
    if heldFor < revAfter then return end

    if not self:GetRevving() then
        self:SetRevving( true )
        if IsFirstTimePredicted() then
            self:EmitSound( spinUpSound, 95, 120, 1, CHAN_STATIC )

        end
        if SERVER then
            sound.EmitHint( SOUND_COMBAT, owner:GetShootPos(), 2500, 1, owner )

        end
    end

    if heldFor < revAfter + revTime then return end
    if cur < self:GetNextSecondaryFire() then return end
    if self:NailCount() <= 0 then return end -- empty, it just spins

    self:SetNextSecondaryFire( cur + barrageDelay )
    self:FireNail()

end

-- Everything else -------------------------------------------------------

function SWEP:BeamThink( owner )
    local wantsBeam = owner:KeyDown( IN_ATTACK ) and not IsValid( self:GetRipNail() )

    if wantsBeam ~= self:GetBeamActive() then
        self:SetBeamActive( wantsBeam )
        if IsFirstTimePredicted() then
            self:EmitSound( wantsBeam and onSound or offSound, 70, 100, 0.45, CHAN_ITEM )

        end
    end
end

function SWEP:AnimThink()
    local active = self:GetBeamActive() or self:GetRevving() or IsValid( self:GetRipNail() )
    local changed = active ~= self.glee_animActive

    if not changed and CurTime() < ( self.glee_nextIdle or 0 ) then return end

    self.glee_animActive = active
    self:PlayAnim( active and ACT_VM_RELOAD or ACT_VM_IDLE ) -- the model's hold_idle is ACT_VM_RELOAD

end

function SWEP:Think()
    local owner = self:GetOwner()
    if not IsValid( owner ) or not owner:IsPlayer() then return end
    if CLIENT and game.SinglePlayer() then return end -- nothing's predicted there, the server does it all

    self:NailThink( owner )
    self:BeamThink( owner )

    if SERVER then
        self:ServerThink( owner )

    end

    self:AnimThink()

end

-- players are handled in Think, this is for bots that pick it up
function SWEP:PrimaryAttack()
    local owner = self:GetOwner()
    if not IsValid( owner ) or owner:IsPlayer() then return end

    self:SetNextPrimaryFire( CurTime() + tapDelay )
    self:EmitSound( fireSound, 80, 125, 1, CHAN_WEAPON )
    self:SpawnNail( owner )

end

function SWEP:SecondaryAttack()
end

function SWEP:Reload() -- ripping nails out is in ServerThink
end

function SWEP:Deploy()
    self:PlayAnim( ACT_VM_DRAW )
    self.glee_animActive = false
    self:SetNextSecondaryFire( CurTime() + 0.5 )
    return true

end

function SWEP:StopEverything()
    self:StopRevving()
    self:SetBeamActive( false )
    self:SetRipNail( NULL )

    if SERVER then
        self:DropHeld()

    else
        self:StopLoopSounds()

    end
end

function SWEP:Holster()
    self:StopEverything()
    return true

end

function SWEP:OnDrop()
    self:StopEverything()

end

function SWEP:OwnerChanged()
    self:StopEverything()

end

function SWEP:OnRemove()
    self:StopEverything()

end

AddCSLuaFile( "cl_draw.lua" )
if CLIENT then
    include( "cl_draw.lua" )

else
    include( "sv_beam.lua" )

end
