
-- Coal's dust, see glee_christmas_coal
-- Scale 1 for a knock, smaller for the trickle it gives off on its own, fewer and shorter lived puffs

local maxPuffs = 10
local puffDrift = Vector( 4, 4, 0 )

function EFFECT:Init( data )
    local origin = data:GetOrigin()
    local scale = data:GetScale()
    local emitter = ParticleEmitter( origin )

    for _ = 1, math.ceil( maxPuffs * scale ) do
        local puff = emitter:Add( "particle/particle_smokegrenade1", origin )

        local vel = VectorRand()
        vel.z = vel.z * 0.5
        vel:Normalize()
        puff:SetVelocity( vel * math.Rand( 5, 25 ) )

        puff:SetDieTime( math.Rand( 10, 15 ) * scale )
        puff:SetColor( 30, 30, 30 )
        puff:SetStartAlpha( 255 )
        puff:SetEndAlpha( 0 )
        puff:SetStartSize( 5 )
        puff:SetEndSize( 100 * scale )
        puff:SetRoll( math.Rand( -360, 360 ) )
        puff:SetRollDelta( math.Rand( -2, 2 ) )
        puff:SetAirResistance( 10 )
        puff:SetGravity( puffDrift )
        puff:SetCollide( false )

    end

    emitter:Finish()

end

function EFFECT:Think()
    return false

end

function EFFECT:Render()
end
