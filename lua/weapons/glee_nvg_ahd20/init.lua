AddCSLuaFile( "shared.lua" )
AddCSLuaFile( "cl_init.lua" )
AddCSLuaFile( "cl_listen.lua" )
AddCSLuaFile( "cl_planes.lua" )
AddCSLuaFile( "cl_ground.lua" )
AddCSLuaFile( "cl_overlay.lua" )
include( "shared.lua" )

util.AddNetworkString( "glee_ahd20_sound" ) -- what the server hears, sent to the wearer
util.AddNetworkString( "glee_ahd20_topoff" ) -- the wearer pressing any key while the map is up
include( "sv_listen.lua" )
include( "sv_ground.lua" )

DEFINE_BASECLASS( "glee_nvg_base" )

-- the goggles' keys, see GetGleeActions in shared.lua, glee_actions has checked it's offered
-- the settings live on the weapon, so they stay with the goggles if thrown. the ears have no key: wearing the
-- goggles is hearing through them, and nothing turns them off
function SWEP:OnGleeAction( ply, key )
    if key == "ground" then
        local on = not self:GetGroundOn()
        self:SetGroundOn( on )
        ply:EmitSound( on and "buttons/button17.wav" or "buttons/button16.wav", 55, 130, 0.6 )

    elseif key == "blips" then
        local on = not self:GetGroundBlips()
        self:SetGroundBlips( on )
        ply:EmitSound( on and "buttons/button17.wav" or "buttons/button16.wav", 55, 100, 0.6 )

    elseif key == "topdown" then
        local on = not self:GetTopDown()
        self:SetTopDown( on )
        ply:EmitSound( on and "buttons/button17.wav" or "buttons/button16.wav", 55, 95, 0.6 )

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

-- the way out: any key pressed while the map is up asks for it to be put away, see cl_overlay.lua
-- the client can't write the networked switch itself, so the server does, and only for the pair it wears
if SERVER then
    net.Receive( "glee_ahd20_topoff", function( _, ply )
        local wep = net.ReadEntity()
        if not IsValid( wep ) or wep:GetClass() ~= "glee_nvg_ahd20" then return end
        if wep:GetOwner() ~= ply then return end

        wep:SetTopDown( false )

    end )
end
