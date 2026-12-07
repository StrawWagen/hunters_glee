AddCSLuaFile( "shared.lua" )
AddCSLuaFile( "cl_init.lua" )
AddCSLuaFile( "cl_listen.lua" )
AddCSLuaFile( "cl_ground.lua" )
AddCSLuaFile( "cl_overlay.lua" )
include( "shared.lua" )

util.AddNetworkString( "glee_ahd20_sound" ) -- what the server hears, sent to the wearer
include( "sv_listen.lua" )
include( "sv_ground.lua" )

DEFINE_BASECLASS( "glee_nvg_base" )

-- the ears' keys, see GetGleeActions in shared.lua, glee_actions has checked it's offered
-- the ears' settings live on the weapon, so they stay with the goggles if thrown
function SWEP:OnGleeAction( ply, key )
    if key == "listen" then
        local on = not self:GetListenOn()
        self:SetListenOn( on )
        ply:EmitSound( on and "buttons/button17.wav" or "buttons/button16.wav", 55, 120, 0.6 )

    elseif key == "ground" then
        local on = not self:GetGroundOn()
        self:SetGroundOn( on )
        ply:EmitSound( on and "buttons/button17.wav" or "buttons/button16.wav", 55, 130, 0.6 )

    elseif key == "blips" then
        local on = not self:GetGroundBlips()
        self:SetGroundBlips( on )
        ply:EmitSound( on and "buttons/button17.wav" or "buttons/button16.wav", 55, 100, 0.6 )

    elseif key == "clear" then
        -- the map lives on the weapon, so wiping it is a step on a count every wearer reads
        self:SetGroundClear( self:GetGroundClear() + 1 )
        self.AhdGroundMarks = nil
        self.AhdGroundSky = nil
        self.AhdGroundCells = nil
        ply:EmitSound( "buttons/button16.wav", 55, 85, 0.6 )

    else
        return BaseClass.OnGleeAction( self, ply, key )

    end

    return true

end
