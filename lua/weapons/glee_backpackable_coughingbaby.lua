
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
    language.Add( "glee_backpackable_coughingbaby", SWEP.PrintName )

end

SWEP.Purpose = "It's coughing."
SWEP.Instructions = "Hold PRIMARY to rock it.\nHold RELOAD to place it."

SWEP.CarryEntClass = "glee_coughing_baby"

-- Maxwell's, needs tuning in game
SWEP.HeldModelPos, SWEP.HeldModelAng = terminator_Extras.glee_Carrying.SCKToLocal( Vector( 2.168, 1, 4.393 ), Angle( 16.07, 90, -73.677 ) )
SWEP.HeldModelScale = 0.5

SWEP.WorldModelHandPos, SWEP.WorldModelHandAng = terminator_Extras.glee_Carrying.SCKToLocal( Vector( -0.644, 8.807, 0 ), Angle( 90, -4.545, -8.801 ) )
SWEP.WorldModelHandScale = 0.824

SWEP.WorldModelBackPos = Vector( 4, -2, 0 )
SWEP.WorldModelBackAng = Angle( 0, 90, 90 )
SWEP.WorldModelBackScale = 0.824

SWEP.Primary.Automatic = true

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

local rockRate = 5 -- radians per second, one swing side to side and back is about 1.25s
local rockEaseRate = 8 -- per second, of exponential easing in and out of rocking
local rockSway = 2 -- units, side to side
local rockLift = 1 -- units, up at each end of the swing
local rockRoll = 8 -- degrees

-- the base's offset and placing sink, then the rock on top
function SWEP:GetViewModelPosition( pos, ang )
    pos, ang = BaseClass.GetViewModelPosition( self, pos, ang )

    local target = self:GetRocking() and 1 or 0
    local amount = self.glee_RockAmount or 0
    amount = amount + ( target - amount ) * ( 1 - math.exp( -rockEaseRate * RealFrameTime() ) )
    self.glee_RockAmount = amount

    local swing = math.sin( RealTime() * rockRate ) * amount
    pos = pos + ang:Right() * swing * rockSway + ang:Up() * math.abs( swing ) * rockLift

    ang = Angle( ang.p, ang.y, ang.r )
    ang:RotateAroundAxis( ang:Forward(), swing * rockRoll )

    return pos, ang

end
