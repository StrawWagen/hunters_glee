-- all credit goes to the garrys gift people! https://steamcommunity.com/sharedfiles/filedetails/?id=3627597099&searchtext=garrys+gift

local colors = {
    Color( 6, 255, 193 ),
    Color( 255, 6, 110 ),
    Color( 6, 122, 255 ),
    Color( 238, 255, 6 )
}

function EFFECT:Init( data )
    local vOffset = data:GetOrigin()
    self.Position = vOffset

    local emitter = ParticleEmitter( vOffset )

    local flash = emitter:Add( "particle/particle_glow_04_additive", vOffset )
    flash:SetDieTime( math.Rand( 3, 4 ) )
    local flashColor = colors[math.random( #colors )]
    flash:SetColor( flashColor.r, flashColor.g, flashColor.b )
    flash:SetStartSize( 30 )
    flash:SetEndSize( 0 )

    for _ = 1, 90 do
        local sparkle = emitter:Add( "particle/particle_glow_04_additive", vOffset )
        local vel = VectorRand()
        vel:Normalize()
        vel = vel * math.Rand( 90, 200 )
        sparkle:SetVelocity( vel )
        sparkle:SetDieTime( math.Rand( 1, 2 ) )
        local c = colors[math.random( #colors )]
        sparkle:SetColor( c.r, c.g, c.b )
        sparkle:SetStartAlpha( 255 )
        sparkle:SetEndAlpha( 0 )
        sparkle:SetStartSize( 1 )
        sparkle:SetEndSize( 3 )
        sparkle:SetRoll( math.Rand( -360, 360 ) )
        sparkle:SetRollDelta( math.Rand( -1, 1 ) * 2 )
        sparkle:SetAirResistance( 170 )
        sparkle:SetGravity( Vector( 0, 0, 10 ) )
        sparkle:SetCollide( false )

    end

    emitter:Finish()

end

function EFFECT:Render()
end
