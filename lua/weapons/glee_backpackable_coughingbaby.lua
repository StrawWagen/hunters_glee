--[[
    How you carry a glee_coughing_baby.

    Hold PRIMARY to rock it, the baby reads that to calm down, see GetCryScoreRate.
    The rest is the viewmodel, clientside only.
    Rocking sways the arms, more shakily the more scared you are.
    Coughing kicks the arms and puffs out of its mouth, whenever the baby's LastCough changes.
    The server block just below is the rocking flag, the viewmodel blocks follow it.
]]

AddCSLuaFile()

DEFINE_BASECLASS( "glee_backpackable_base" )

SWEP.Base = "glee_backpackable_base"

SWEP.PrintName = "Coughing Baby"
SWEP.Slot = 1
SWEP.SlotPos = 8
SWEP.DrawCrosshair = false

SWEP.Category = "Hunter's Glee"
SWEP.Spawnable = true

if CLIENT then
    terminator_Extras.glee_CL_SetupSwep( SWEP, "glee_backpackable_coughingbaby", "materials/entities/glee_coughing_baby.png" )

end

SWEP.Purpose = "It's coughing."
SWEP.Instructions = "Hold PRIMARY to rock it.\nHold RELOAD to place it."

SWEP.CarryEntClass = "glee_coughing_baby"

-- upper arms swung in towards each other, palms facing in
SWEP.ViewModelBoneMods = terminator_Extras.glee_Carrying.ElitesBoneMods( -15, -80.047, 71.204 )

SWEP.HeldModelPos, SWEP.HeldModelAng = terminator_Extras.glee_Carrying.SCKToLocal( Vector( 2.168, 2, 3.393 ), Angle( -5, -90, 0 ) )
SWEP.HeldModelScale = 1

SWEP.WorldModelHandPos, SWEP.WorldModelHandAng = terminator_Extras.glee_Carrying.SCKToLocal( Vector( -0.644, 8.807, 0 ), Angle( 90, -4.545, -8.801 ) )
SWEP.WorldModelHandScale = 0.824

SWEP.WorldModelBackPos = Vector( 4, -2, 0 )
SWEP.WorldModelBackAng = Angle( 0, 90, 90 )
SWEP.WorldModelBackScale = 0.824

SWEP.SpeedModifier = -15
SWEP.PlaceAng = Angle( -90, -90, 0 ) -- turns the model within its placement, upright and facing the same way as the placer

SWEP.Primary.Automatic = true


-- Rocking, the flag the baby reads ---------------------------------------------

function SWEP:SetupDataTables()
    BaseClass.SetupDataTables( self )

    -- primary's held, it calms the baby faster, see glee_coughing_baby's GetCryScoreRate
    self:NetworkVar( "Bool", "Rocking" )

end

function SWEP:Think()
    BaseClass.Think( self )

    if not SERVER then return end

    local owner = self:GetOwner()
    if not IsValid( owner ) then return end

    self:SetRocking( owner:KeyDown( IN_ATTACK ) )

end


if not CLIENT then return end

-- Rocking, the viewmodel side of it
-- Calm, it's a slow lazy sway, each swing a little different.
-- Stressed, from a high heart rate or panic, it turns quick, uneven and shaky.

local rockRateCalm = 4 -- radians per second, one swing side to side and back is about 1.6s
local rockRateFrantic = 8 -- at full stress, about 0.6s
local rockEaseRate = 6 -- per second, of exponential easing in and out of rocking
local rockSway = 2 -- units, side to side
local rockLift = 1 -- units, up at each end of the swing
local rockBounce = 0.8 -- units, extra up and down twice a swing, at full stress
local rockRoll = 3 -- degrees
local rockYaw = 2 -- degrees, the arms arc around the body
local rockRollLag = 0.7 -- radians, the baby's weight trails behind the arms

-- each half swing picks its own size and tempo, stress widens the spread
local swingSizeSpread = 0.25
local swingSizeSpreadFrantic = 0.45
local swingTempoSpread = 0.12
local swingTempoSpreadFrantic = 0.35
local swingSizeEaseRate = 5 -- per second, so a new size never pops in

local jitterRate = 20 -- new shake targets per second
local jitterEaseRate = 30 -- per second, how hard it chases them
local jitterMove = 0.35 -- units, at full stress
local jitterTurn = 1.5 -- degrees, at full stress

local stressBPMSpan = 100 -- bpm above GM.CalmBPM, for full stress
local stressPanicFull = 75 -- panic, where sh_panic starts the soft screams
local stressEaseRate = 1.5 -- per second, heart rate and panic only network every so often

local function getStress( owner )
    local calmBPM = GAMEMODE.CalmBPM or 80 -- nil outside Hunter's Glee
    local bpmStress = ( owner:GetNWInt( "termHuntPlyBPM", 0 ) - calmBPM ) / stressBPMSpan
    local panicStress = owner:GetNWFloat( "huntersglee_panic", 0 ) / stressPanicFull

    return math.Clamp( math.max( bpmStress, panicStress ), 0, 1 )

end

local function easeTowards( current, target, rate, dt )
    return current + ( target - current ) * ( 1 - math.exp( -rate * dt ) )

end

function SWEP:ApplyRock( pos, ang )
    local owner = self:GetOwner()
    if not IsValid( owner ) then return pos, ang end

    local dt = RealFrameTime()
    local now = RealTime()

    local amount = easeTowards( self.glee_RockAmount or 0, self:GetRocking() and 1 or 0, rockEaseRate, dt )
    self.glee_RockAmount = amount
    if amount < 0.001 then return pos, ang end

    local stress = easeTowards( self.glee_RockStress or 0, getStress( owner ), stressEaseRate, dt )
    self.glee_RockStress = stress

    -- new half swing, pick its size and tempo
    local phase = self.glee_RockPhase or 0
    local halfSwing = math.floor( phase / math.pi )
    if halfSwing ~= self.glee_RockHalfSwing then
        self.glee_RockHalfSwing = halfSwing

        local sizeSpread = Lerp( stress, swingSizeSpread, swingSizeSpreadFrantic )
        local tempoSpread = Lerp( stress, swingTempoSpread, swingTempoSpreadFrantic )
        self.glee_RockSizeTarget = 1 + math.Rand( -sizeSpread, sizeSpread * 0.5 )
        self.glee_RockTempo = 1 + math.Rand( -tempoSpread, tempoSpread )

    end

    local rate = Lerp( stress, rockRateCalm, rockRateFrantic ) * self.glee_RockTempo
    phase = phase + rate * dt
    self.glee_RockPhase = phase

    local size = easeTowards( self.glee_RockSize or 1, self.glee_RockSizeTarget, swingSizeEaseRate, dt )
    self.glee_RockSize = size

    -- shake, chasing a new random target every so often
    if ( self.glee_RockNextJitter or 0 ) < now then
        self.glee_RockNextJitter = now + ( 1 / jitterRate ) * math.Rand( 0.5, 1.5 )
        self.glee_RockJitterTargetX = math.Rand( -1, 1 )
        self.glee_RockJitterTargetZ = math.Rand( -1, 1 )
        self.glee_RockJitterTargetRoll = math.Rand( -1, 1 )

    end
    local jitterX = easeTowards( self.glee_RockJitterX or 0, self.glee_RockJitterTargetX, jitterEaseRate, dt )
    local jitterZ = easeTowards( self.glee_RockJitterZ or 0, self.glee_RockJitterTargetZ, jitterEaseRate, dt )
    local jitterRoll = easeTowards( self.glee_RockJitterRoll or 0, self.glee_RockJitterTargetRoll, jitterEaseRate, dt )
    self.glee_RockJitterX = jitterX
    self.glee_RockJitterZ = jitterZ
    self.glee_RockJitterRoll = jitterRoll

    local jitterAmount = stress * stress * amount -- calm hands stay steady, only real fear shakes
    local swingAmount = size * amount

    local swing = math.sin( phase ) * swingAmount
    local swingLagged = math.sin( phase - rockRollLag ) * swingAmount
    local bounce = math.sin( phase * 2 ) * stress * amount

    local right = ang:Right()
    local up = ang:Up()
    local forward = ang:Forward()

    local side = swing * rockSway + jitterX * jitterMove * jitterAmount
    local lift = swing * swing * rockLift + bounce * rockBounce + jitterZ * jitterMove * jitterAmount
    pos = pos + right * side + up * lift

    ang = Angle( ang.p, ang.y, ang.r )
    ang:RotateAroundAxis( forward, swingLagged * rockRoll + jitterRoll * jitterTurn * jitterAmount )
    ang:RotateAroundAxis( up, swing * rockYaw )

    return pos, ang

end


-- Coughing, the viewmodel side of it
-- The baby coughs serverside, its LastCough says when.
-- Each cough kicks the arms down, and puffs out of the mouth.
-- The puffs are drawn in the viewmodel pass, world particles would miss the mouth, the viewmodel has its own fov.

local coughMouthPos = Vector( 3, 0, 3.5 ) -- local to the held model
local coughMouthDir = Vector( 1, 0, 0 ) -- local too, which way the mouth faces
local coughFreshness = 0.25 -- seconds, anything older was coughed while it was put away

local coughKickLength = 0.4 -- seconds, down and settled again
local coughKickPeak = 0.06 -- seconds until it's at its furthest
local coughKickDown = 0.8 -- units
local coughKickRandom = 0.4 -- units, side to side and up and down, keep under coughKickDown so it's always a drop
local coughKickTurn = 2 -- degrees, random pitch and roll

local puffGravity = Vector( 0, 0, 10 )
local spitGravity = Vector( 0, 0, -300 )

-- the breath, a few soft puffs
local puffCount = { min = 2, max = 4 }
local puffSpeed = { min = 15, max = 35 } -- along the mouth's direction
local puffScatter = 5
local puffDieTime = { min = 0.3, max = 0.5 }
local puffStartSize = { min = 1, max = 2 }
local puffEndSize = { min = 2, max = 4 }
local puffRollDelta = 2
local puffColor = Color( 230, 230, 220 )
local puffAirResistance = 100

-- the spit, a few specks that fall
local spitCount = { min = 0, max = 2 }
local spitSpeed = { min = 30, max = 60 }
local spitScatter = 10
local spitDieTime = { min = 0.2, max = 0.4 }
local spitStartSize = { min = 0.1, max = 0.2 }
local spitColor = Color( 220, 210, 150 )

function SWEP:GetCoughMouth( held )
    local pos = held:LocalToWorld( coughMouthPos * self.HeldModelScale )
    local dir = Vector( coughMouthDir )
    dir:Rotate( held:GetAngles() )

    return pos, dir

end

function SWEP:CoughPuff( held )
    local owner = self:GetOwner()
    local pos, dir = self:GetCoughMouth( held )

    -- carried along with them, or they'd trail behind every step
    local ownerVel = IsValid( owner ) and owner:GetVelocity() or Vector( 0, 0, 0 )

    local emitter = self.glee_CoughEmitter
    if not emitter then
        emitter = ParticleEmitter( pos )
        emitter:SetNoDraw( true ) -- drawn by PostDrawViewModel
        self.glee_CoughEmitter = emitter

    end
    emitter:SetPos( pos )

    for _ = 1, math.random( puffCount.min, puffCount.max ) do
        local puff = emitter:Add( "particle/particle_smokegrenade1", pos )
        if puff then
            puff:SetVelocity( ownerVel + dir * math.Rand( puffSpeed.min, puffSpeed.max ) + VectorRand() * puffScatter )
            puff:SetDieTime( math.Rand( puffDieTime.min, puffDieTime.max ) )
            puff:SetStartAlpha( 255 )
            puff:SetEndAlpha( 0 )
            puff:SetStartSize( math.Rand( puffStartSize.min, puffStartSize.max ) )
            puff:SetEndSize( math.Rand( puffEndSize.min, puffEndSize.max ) )
            puff:SetRoll( math.Rand( 0, 360 ) )
            puff:SetRollDelta( math.Rand( -puffRollDelta, puffRollDelta ) )
            puff:SetColor( puffColor.r, puffColor.g, puffColor.b )
            puff:SetAirResistance( puffAirResistance )
            puff:SetGravity( puffGravity )
            puff:SetLighting( true )

        end
    end

    for _ = 1, math.random( spitCount.min, spitCount.max ) do
        local spit = emitter:Add( "effects/fleck_cement" .. math.random( 1, 2 ), pos )
        if spit then
            spit:SetVelocity( ownerVel + dir * math.Rand( spitSpeed.min, spitSpeed.max ) + VectorRand() * spitScatter )
            spit:SetDieTime( math.Rand( spitDieTime.min, spitDieTime.max ) )
            spit:SetStartAlpha( 255 )
            spit:SetEndAlpha( 255 )
            spit:SetStartSize( math.Rand( spitStartSize.min, spitStartSize.max ) )
            spit:SetEndSize( 0 )
            spit:SetColor( spitColor.r, spitColor.g, spitColor.b )
            spit:SetGravity( spitGravity )
            spit:SetLighting( true )

        end
    end
end

function SWEP:StartCoughKick()
    self.glee_CoughKickAt = RealTime()
    self.glee_CoughKickSide = math.Rand( -1, 1 )
    self.glee_CoughKickLift = math.Rand( -1, 1 )
    self.glee_CoughKickPitch = math.Rand( -1, 1 )
    self.glee_CoughKickRoll = math.Rand( -1, 1 )

end

function SWEP:ApplyCoughKick( pos, ang )
    if not self.glee_CoughKickAt then return pos, ang end

    local since = RealTime() - self.glee_CoughKickAt
    if since >= coughKickLength then return pos, ang end

    -- snaps out to 1 at the peak, then eases back
    local peaks = since / coughKickPeak
    local strength = peaks * math.exp( 1 - peaks )

    local side = self.glee_CoughKickSide * coughKickRandom
    local lift = self.glee_CoughKickLift * coughKickRandom - coughKickDown
    pos = pos + ang:Right() * side * strength + ang:Up() * lift * strength

    ang = Angle( ang.p, ang.y, ang.r )
    ang:RotateAroundAxis( ang:Right(), self.glee_CoughKickPitch * coughKickTurn * strength )
    ang:RotateAroundAxis( ang:Forward(), self.glee_CoughKickRoll * coughKickTurn * strength )

    return pos, ang

end


-- The viewmodel, rocking and coughing together

-- the base's offset and placing sink, then the rock and cough on top
function SWEP:GetViewModelPosition( pos, ang )
    pos, ang = BaseClass.GetViewModelPosition( self, pos, ang )
    pos, ang = self:ApplyRock( pos, ang )

    return self:ApplyCoughKick( pos, ang )

end

-- after the base, so the held model's already placed this frame
function SWEP:PostDrawViewModel( vm )
    BaseClass.PostDrawViewModel( self, vm )

    local baby = self:GetCarriedEnt()
    if IsValid( baby ) and IsValid( self.MyHeldModel ) then
        local coughedAt = baby:GetLastCough()
        if coughedAt ~= self.glee_LastCoughSeen then
            self.glee_LastCoughSeen = coughedAt
            if CurTime() - coughedAt < coughFreshness then
                self:StartCoughKick()
                self:CoughPuff( self.MyHeldModel )

            end
        end
    end

    -- even with the baby gone, so the last puffs finish
    if self.glee_CoughEmitter then
        self.glee_CoughEmitter:Draw()

    end
end

function SWEP:OnRemove()
    BaseClass.OnRemove( self )

    if self.glee_CoughEmitter then
        self.glee_CoughEmitter:Finish()
        self.glee_CoughEmitter = nil

    end
end
