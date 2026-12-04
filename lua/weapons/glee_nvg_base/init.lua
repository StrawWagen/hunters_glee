AddCSLuaFile( "shared.lua" )
AddCSLuaFile( "cl_init.lua" )
AddCSLuaFile( "cl_vignette.lua" )
include( "shared.lua" )

DEFINE_BASECLASS( "glee_wearable_base" )

--[[---------------------------------------------------------
    SWEP:OwnerChanged
    @desc Handed straight to a player, bought or spawnmenu given, they come flipped down.
    Give equips right as it creates, so that's how it's told apart.
    Picked up off the ground, they're flipped up, found ones shouldn't blind whoever grabs them.
--]]---------------------------------------------------------
function SWEP:OwnerChanged()
    self:SetDown( CurTime() - self:GetCreationTime() <= 0.1 )
    BaseClass.OwnerChanged( self )

end

--[[---------------------------------------------------------
    SWEP:OnGleeAction
    @desc One of GetGleeActions' keys, in shared.lua, glee_actions has checked it's offered.
    Goggles with more handle theirs, then hand the rest to this.
    @param ply: Who picked it.
    @param key: Which action.
    @return: True if it was handled.
--]]---------------------------------------------------------
function SWEP:OnGleeAction( ply, key )
    if key ~= "flip" then return BaseClass.OnGleeAction( self, ply, key ) end

    self:SetDown( not self:GetDown() )

    return true

end

--[[---------------------------------------------------------
    SWEP:OnDownChanged
    @desc NetworkVarNotify on Down, see shared.lua. Runs on every SetDown, changed or not.
    Dropped goggles flip up with no owner, those stay quiet.
--]]---------------------------------------------------------
function SWEP:OnDownChanged( _name, old, new )
    if old == new then return end

    local owner = self:GetOwner()
    if not IsValid( owner ) then return end

    local snd = new and self.GleeNVGOnSound or self.GleeNVGOffSound
    owner:EmitSound( snd, 60, math.random( 95, 105 ), 0.8 )

end
