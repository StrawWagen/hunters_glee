-- Where a charged tau cannon beam hits. Embers thrown off the surface and a quick yellow flash, after HL2's jeep gauss impact
-- Fullbright embers settle on the surface and glow there a while, standing in for a hot decal
-- local fx = EffectData()
-- fx:SetOrigin( hitPos )
-- fx:SetNormal( hitNormal )
-- fx:SetScale( chargeLevel ) -- 1 to 20, more embers and a bigger flash
-- fx:SetFlags( 1 ) -- hit the world, leaves a glow flat on the wall
-- util.Effect( "eff_huntersglee_tauimpact", fx )

local emberGravity = Vector( 0, 0, -600 )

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

    if hitWorld then
        -- 3D emitter, so the glow lies flat on the wall instead of turning to face the camera
        local wallEmitter = ParticleEmitter( pos, true )
        local flashLong = wallEmitter:Add( "hunters_glee/tau/impact_glow", pos + normal )
        local rotate = math.Rand( 0, 360 )
        if flashLong then
            local ang = normal:Angle()
            ang:RotateAroundAxis( normal, rotate )

            flashLong:SetAngles( ang )
            flashLong:SetDieTime( 1 + chargeLevel * 0.5 )
            flashLong:SetStartAlpha( 50 )
            flashLong:SetEndAlpha( 0 )
            flashLong:SetStartSize( 15 + chargeLevel * 2 )
            flashLong:SetEndSize( 15 + chargeLevel * 1 )
            flashLong:SetLighting( false )

        end
        local flashsShort = wallEmitter:Add( "hunters_glee/tau/impact_glow", pos + normal )
        if flashsShort then
            local ang = normal:Angle()
            ang:RotateAroundAxis( normal, rotate )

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

    local decal = chargeLevel < 5 and "SmallScorch" or "Scorch"
    util.Decal( decal, pos, pos + -normal * 100 )

end

function EFFECT:Think()
    return false

end

function EFFECT:Render()
end
