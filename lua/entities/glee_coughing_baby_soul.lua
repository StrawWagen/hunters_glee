--[[
    A dead coughing baby's soul, spawned by glee_coughing_baby when it dies.

    It cries once as it's born, for everyone nearby.
    Left alone, it drifts off and is gone when that cry ends.
    Given someone to Haunt, it follows them around instead, and only they can see or hear it after that cry.
    The Coughing Baby bargain does that to the parent, and tells it when to Cry again, see sh_default_bargains.lua.

    Each cry runs glee_coughingbaby_soulcried( soul ) at its loudest.
]]

AddCSLuaFile()

ENT.Base = "base_anim"
ENT.Type = "anim"
ENT.RenderGroup = RENDERGROUP_TRANSLUCENT

ENT.PrintName = "Coughing Baby's Soul"
ENT.Author = "Hockernusious"
ENT.Spawnable = false

-- the cry's sound and timing are the baby's
local babyClass = "glee_coughing_baby"

local function babyMember( name )
    return scripted_ents.GetMember( babyClass, name )

end

function ENT:SetupDataTables()
    self:NetworkVar( "Float", "CryingUntil" ) -- CurTime, see UpdateCrySound

end


-- Tuning ---------------------------------------------------------------------

local soulColor = Color( 52, 133, 132, 100 )
local cryPitch = 90 -- lower than the living baby's

local driftSpeed = 100 -- left alone

-- haunting, it circles their head
local orbitRadius = 40
local orbitSpeed = 0.4 -- radians a second, slow enough to drift through their view now and then
local bobHeight = 6
local bobSpeed = 2
local followStrength = 3 -- times the distance to where it wants to be, per second
local maxFollowSpeed = 1500 -- it's a ghost, walls don't stop it

local followInterval = 0.1
local transmitCheckInterval = 1 -- catches players that join late too

local vecZero = Vector( 0, 0, 0 )


-- Setup, the baby sets the model and scale before spawning it ----------------

function ENT:Initialize()
    if not SERVER then return end

    self:SetMoveType( MOVETYPE_NOCLIP )
    self:SetSolid( SOLID_NONE )
    self:DrawShadow( false )

    self:SetRenderMode( RENDERMODE_TRANSALPHA )
    self:SetColor( soulColor )
    self:SetRenderFX( kRenderFxHologram )

    self:SetLocalVelocity( Vector( math.Rand( -1, 1 ), math.Rand( -1, 1 ), math.Rand( -1, 1 ) ) * driftSpeed )

    self.glee_NextTransmitCheck = 0

    self:Cry()
    self.glee_DeathCryEnds = self:GetCryingUntil()

end


if SERVER then
    -- Crying -----------------------------------------------------------------

    function ENT:Cry()
        local now = CurTime()
        self:SetCryingUntil( now + babyMember( "CryDuration" ) )
        self.glee_CryPeakAt = now + babyMember( "CryPeakDelay" )

    end

    function ENT:CryPeakThink()
        if not self.glee_CryPeakAt then return end
        if CurTime() < self.glee_CryPeakAt then return end

        self.glee_CryPeakAt = nil
        hook.Run( "glee_coughingbaby_soulcried", self )

    end


    -- Haunting ---------------------------------------------------------------

    -- for good, it won't vanish after its death cry
    function ENT:Haunt( ply )
        self.glee_Haunting = ply

    end

    function ENT:FollowThink()
        local ply = self.glee_Haunting

        -- they're dead, it lingers
        if ply:Health() <= 0 then
            self:SetLocalVelocity( vecZero )
            return

        end

        local now = CurTime()
        local orbit = now * orbitSpeed
        local eyePos = ply:EyePos()
        local offset = Vector( math.cos( orbit ) * orbitRadius, math.sin( orbit ) * orbitRadius, math.sin( now * bobSpeed ) * bobHeight )

        local vel = ( eyePos + offset - self:GetPos() ) * followStrength
        if vel:Length() > maxFollowSpeed then
            vel = vel:GetNormalized() * maxFollowSpeed

        end
        self:SetLocalVelocity( vel )

        self:SetAngles( Angle( 0, ( eyePos - self:GetPos() ):Angle().y, 0 ) ) -- looking at them

    end

    -- everyone sees its death cry, after that only who it's haunting
    function ENT:TransmitThink()
        if CurTime() < self.glee_NextTransmitCheck then return end
        self.glee_NextTransmitCheck = CurTime() + transmitCheckInterval

        local private = CurTime() >= self.glee_DeathCryEnds
        local haunting = self.glee_Haunting
        for _, ply in ipairs( player.GetAll() ) do
            self:SetPreventTransmit( ply, private and ply ~= haunting )

        end
    end


    -- Think ------------------------------------------------------------------

    function ENT:Think()
        self:CryPeakThink()

        if not IsValid( self.glee_Haunting ) then
            if CurTime() >= self.glee_DeathCryEnds then
                self:Remove()

            end
            return

        end

        self:FollowThink()
        self:TransmitThink()

        self:NextThink( CurTime() + followInterval )
        return true

    end
end


-- Hearing the cry, clientside ------------------------------------------------

if CLIENT then
    function ENT:StopCrySound()
        if self.glee_CrySound then
            self.glee_CrySound:Stop()

        end
        self.glee_CrySound = nil

    end

    -- every frame
    function ENT:UpdateCrySound()
        local cryingUntil = self:GetCryingUntil()
        if CurTime() >= cryingUntil then
            self:StopCrySound()
            return

        end

        -- once per cry, it'd restart when the mp3 ends a hair before CryingUntil
        if self.glee_CryHeardFor == cryingUntil then return end
        self.glee_CryHeardFor = cryingUntil

        self:StopCrySound()
        self.glee_CrySound = CreateSound( self, babyMember( "CrySound" ) )
        self.glee_CrySound:SetSoundLevel( 80 )
        self.glee_CrySound:PlayEx( 1, cryPitch )

    end

    function ENT:Think()
        self:UpdateCrySound()

    end

    function ENT:OnRemove()
        self:StopCrySound()

    end
end
