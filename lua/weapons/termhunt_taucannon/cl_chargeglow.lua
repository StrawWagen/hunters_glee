-- Charging glow ---------------------------------------------------------
-- a glow grows on the gun with the charge, and arcs crackle off it once it's overcharging
-- included by shared.lua

local max_Charge = SWEP.MaxCharge
local charge_SlowdownThresh = SWEP.ChargeSlowdownThresh

local glowMat = Material( "sprites/light_glow02_add" )
local glowColor = Color( 255, 220, 80 )
local glowMaxSize = 40
local glowGrowRate = 40 -- size per second, smooths over the charge only ticking up every 0.2s or so
local viewModelScale = 0.5 -- right under the shooter's nose, full size would blind them

local arcColor = Angle( 255, 220, 80 )
local arcFlags = 0
local arcReach = 100 -- at full overcharge

function SWEP:ChargeGlowSize()
    local target = glowMaxSize * self:GetChargeLevel() / max_Charge
    local size = self.glee_chargeGlowSize or 0

    -- snap down, the glow shouldn't outlive the shot
    if target < size then
        size = target

    else
        size = math.Approach( size, target, glowGrowRate * FrameTime() )

    end
    self.glee_chargeGlowSize = size
    return size

end

function SWEP:DrawChargeGlow( pos, scale )
    local size = self:ChargeGlowSize()
    if size <= 0 then return end

    local glowSize = size * scale
    render.SetMaterial( glowMat )
    render.DrawSprite( pos, glowSize, glowSize, glowColor )

end

-- an arc every so often while overcharging, more often the higher it goes
-- returns how far into the overcharge it is, 0 to 1, when it's time for one
function SWEP:ChargeArcDue()
    local chargeLevel = self:GetChargeLevel()
    if chargeLevel <= charge_SlowdownThresh then return end
    if ( self.glee_nextChargeArc or 0 ) > CurTime() then return end

    local overcharge = ( chargeLevel - charge_SlowdownThresh ) / ( max_Charge - charge_SlowdownThresh )
    self.glee_nextChargeArc = CurTime() + Lerp( overcharge, 0.3, 0.05 )
    return overcharge

end

function SWEP:ChargeArc( pos, overcharge )
    local dir = VectorRand():GetNormalized()

    -- every setting set, see eff_term_goodarc
    local fx = EffectData()
        fx:SetOrigin( pos )
        fx:SetStart( pos + dir * arcReach * math.Rand( 0.5, 1 ) * overcharge )
        fx:SetNormal( dir )
        fx:SetScale( 0.15 + overcharge * 0.5 )
        fx:SetMagnitude( 6 ) -- segments
        fx:SetRadius( 4 ) -- jitter
        fx:SetAngles( arcColor )
        fx:SetDamageType( 2 ) -- branches
        fx:SetEntity( NULL )
        fx:SetFlags( arcFlags )
    util.Effect( "eff_term_goodarc", fx )

end

-- viewmodel bones sit where the viewmodel's FOV draws them, world effects need the world's
-- the same squash the engine gives viewmodel attachments
local function viewModelToWorldFOV( pos )
    local view = render.GetViewSetup()
    local factor = math.tan( math.rad( view.fov ) * 0.5 ) / math.tan( math.rad( view.fovviewmodel ) * 0.5 )

    local ang = view.angles
    local forward, right, up = ang:Forward(), ang:Right(), ang:Up()
    local offset = pos - view.origin

    return view.origin + forward * offset:Dot( forward ) + ( right * offset:Dot( right ) + up * offset:Dot( up ) ) * factor

end

-- viewmodel attachments come back corrected to the world's FOV, for tracers
-- drawn in the viewmodel's pass they land off the gun, so the glow sits at a fixed offset instead
-- CREDIT CFC's Ion Cannon for the viewmodel glow, offset and all, https://github.com/CFC-Servers/cfc_pvp_weapons
local viewModelGlowOffset = Vector( 27, -4, -4 )

function SWEP:PreDrawViewModel( vm )
    self:DrawChargeGlow( vm:LocalToWorld( viewModelGlowOffset ), viewModelScale )

end

-- after the draw, so the bones are this frame's
-- the gun draws over the arc where it starts inside the body
function SWEP:ViewModelDrawn( vm )
    local overcharge = self:ChargeArcDue()
    if not overcharge then return end

    local coreBone = vm:LookupBone( "g_spin" )
    if not coreBone then return end

    self:ChargeArc( viewModelToWorldFOV( vm:GetBonePosition( coreBone ) ), overcharge )

end

function SWEP:DrawWorldModel()
    self:DrawModel()

    local attachment = self:GetAttachment( self:LookupAttachment( "muzzle" ) )
    if attachment then
        self:DrawChargeGlow( attachment.Pos, 1 )

    end

    local overcharge = self:ChargeArcDue()
    if not overcharge then return end

    local coreBone = self:LookupBone( "Spinner" )
    if coreBone then
        self:ChargeArc( self:GetBonePosition( coreBone ), overcharge )

    elseif attachment then
        self:ChargeArc( attachment.Pos, overcharge )

    end

end
