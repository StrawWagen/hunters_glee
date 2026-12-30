-- Where a charged tau cannon beam hits. Embers thrown off the surface and a quick yellow flash, after HL2's jeep gauss impact
-- Fullbright embers settle on the surface, and the spot it hit is left molten, cooling back to its scorch
-- local fx = EffectData()
-- fx:SetOrigin( hitPos )
-- fx:SetNormal( hitNormal )
-- fx:SetScale( chargeLevel ) -- 1 to 20, more embers and a bigger flash
-- fx:SetFlags( 1 ) -- hit the world, melts the wall
-- util.Effect( "eff_huntersglee_tauimpact", fx )

local emberGravity = Vector( 0, 0, -600 )

-- hl2's own tau decal, redder, and it's gone in 4 seconds
-- the engine fades it, going by these two when it's laid, so they're set to fit the charge each time
local moltenMat = CreateMaterial( "hunters_glee_tau_molten", "UnlitGeneric", {
    ["$basetexture"] = "decals/redglowalpha",
    ["$decal"] = 1,
    ["$translucent"] = 1,
    ["$vertexcolor"] = 1,
    ["$vertexalpha"] = 1,
    ["$color"] = "[1.2 1.35 0.5]", -- orange
    ["$decalfadetime"] = 1, -- before it starts fading
    ["$decalfadeduration"] = 4,
    ["$decalsecondpass"] = 1,
} )
local moltenTextureSize = 64

local wallTr = { mask = MASK_SOLID_BRUSHONLY }

local function melt( pos, normal, chargeLevel )
    wallTr.start = pos + normal
    wallTr.endpos = pos - normal * 100
    local tr = util.TraceLine( wallTr )
    if not tr.Hit or tr.StartSolid or tr.HitSky then return end

    moltenMat:SetFloat( "$decalfadetime", 0.5 + chargeLevel * 0.1 )
    moltenMat:SetFloat( "$decalfadeduration", 2 + chargeLevel * 0.4 )

    -- DecalEx's normal is which way the decal's turned, not the wall's
    local ang = tr.HitNormal:Angle()
    ang:RotateAroundAxis( tr.HitNormal, math.Rand( 0, 360 ) )
    local size = ( 40 + chargeLevel * 5 ) / moltenTextureSize
    util.DecalEx( moltenMat, tr.Entity, tr.HitPos, ang:Right(), color_white, size, size )

end

function EFFECT:Init( data )
    local pos = data:GetOrigin()
    local normal = data:GetNormal()
    local chargeLevel = data:GetScale()
    local hitWorld = data:GetFlags() == 1
    local emitter = ParticleEmitter( pos )

    for _ = 1, math.ceil( 4 + chargeLevel * 0.75 ) do
        local ember = emitter:Add( "effects/fire_embers" .. math.random( 1, 3 ), pos + normal )
        if ember then
            local dir = ( normal + VectorRand() * 0.6 ):GetNormalized()
            ember:SetVelocity( dir * math.Rand( 20, 120 ) )
            ember:SetDieTime( math.Rand( 2, 6 ) )
            ember:SetStartAlpha( 255 )
            ember:SetEndAlpha( 0 )
            ember:SetStartSize( math.Rand( 0.5, 2 ) )
            ember:SetColor( 255, 235, 120 )
            ember:SetRoll( math.Rand( 0, 360 ) )
            ember:SetRollDelta( math.Rand( -5, 5 ) )
            ember:SetAirResistance( 10 )
            ember:SetGravity( emberGravity )
            ember:SetCollide( true )
            ember:SetBounce( 0.1 )
            ember:SetLighting( false )

        end
    end

    local flash = emitter:Add( "effects/yellowflare", pos + normal * 2 )
    if flash then
        flash:SetDieTime( 0.15 )
        flash:SetStartAlpha( 255 )
        flash:SetEndAlpha( 0 )
        flash:SetStartSize( 24 + chargeLevel * 2 )
        flash:SetEndSize( 0 )
        flash:SetRoll( math.Rand( 0, 360 ) )
        flash:SetLighting( false )

    end

    emitter:Finish()

    local decal = chargeLevel < 5 and "SmallScorch" or "Scorch"
    util.Decal( decal, pos, pos + -normal * 100 )

    if hitWorld then
        melt( pos, normal, chargeLevel ) -- over the scorch, so the scorch is what's left

        -- 3D emitter, so the glow lies flat on the wall instead of turning to face the camera
        local wallEmitter = ParticleEmitter( pos, true )
        local flashsShort = wallEmitter:Add( "hunters_glee/tau/impact_glow", pos + normal )
        if flashsShort then
            local ang = normal:Angle()
            ang:RotateAroundAxis( normal, math.Rand( 0, 360 ) )

            flashsShort:SetAngles( ang )
            flashsShort:SetDieTime( 0.5 )
            flashsShort:SetStartAlpha( 255 )
            flashsShort:SetEndAlpha( 0 )
            flashsShort:SetStartSize( 15 + chargeLevel * 2 )
            flashsShort:SetEndSize( 15 + chargeLevel * 1.5 )
            flashsShort:SetLighting( false )

        end

        wallEmitter:Finish()

    end
end

function EFFECT:Think()
    return false

end

function EFFECT:Render()
end
