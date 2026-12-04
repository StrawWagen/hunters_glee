AddCSLuaFile()

-- A lump of coal, for the naughty, see glee_christmas_present
-- Hang around it and you get black lung, see sv_blacklung.lua
-- The dust it puffs is just for show

ENT.Type = "anim"
ENT.Base = "base_anim"

ENT.PrintName = "Coal"
ENT.Author = "StrawWagen"
ENT.Spawnable = true
ENT.AdminOnly = false
ENT.Category = "Hunter's Glee"

if not SERVER then return end

local blackLung = include( "sv_blacklung.lua" ) -- nil in sandbox

local coalModels = {
    "models/props_wasteland/rockgranite03b.mdl",
    "models/props_wasteland/rockgranite03a.mdl",
}

local coalMat = "models/props_debris/plasterwall009d"
local coalColor = Color( 100, 100, 100 )

local knockedDust = 1 -- dust effect scale, when it's knocked around or picked up
local idleDust = 0.4 -- the trickle it gives off on its own
local idleDustDelay = { 2, 8 }

function ENT:Initialize()
    self:SetModel( coalModels[math.random( 1, #coalModels )] )
    self:SetMaterial( coalMat )
    self:SetColor( coalColor )

    self:PhysicsInit( SOLID_VPHYSICS )
    self:SetMoveType( MOVETYPE_VPHYSICS )
    self:SetSolid( SOLID_VPHYSICS )
    self:SetUseType( SIMPLE_USE )

    local phys = self:GetPhysicsObject()
    if IsValid( phys ) then
        phys:Wake()
        phys:SetMass( 10 )

    end

    self.nextDust = 0

    if blackLung then
        GAMEMODE:AddInfectionSource( self, blackLung )

    end
end

function ENT:Dust( scale )
    if CurTime() < self.nextDust then return end
    self.nextDust = CurTime() + 0.2

    local effect = EffectData()
    effect:SetOrigin( self:WorldSpaceCenter() )
    effect:SetScale( scale )
    util.Effect( "glee_christmas_coaldust", effect )

end

function ENT:Use( user )
    self:Dust( knockedDust )

    if not user:IsPlayer() then return end
    user:PickupObject( self )

end

function ENT:PhysicsCollide( colData )
    if colData.Speed < 25 then return end
    self:Dust( knockedDust )

end

function ENT:Think()
    self:Dust( idleDust )
    self:NextThink( CurTime() + math.Rand( idleDustDelay[1], idleDustDelay[2] ) )
    return true

end
