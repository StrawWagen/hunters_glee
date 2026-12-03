AddCSLuaFile()

-- invisible attacker and inflictor for disease damage, one per infection, see GM:GetInfectionAttacker
-- so the killfeed names the disease, and dying to it isn't a suicide

ENT.Type = "anim"
ENT.Base = "base_anim"

ENT.PrintName   = "Infection"
ENT.Author      = "StrawWagen"
ENT.Spawnable   = false

function ENT:Initialize()
    if not SERVER then return end
    self:SetNotSolid( true )
    self:SetNoDraw( true )
    self:DrawShadow( false )

end

function ENT:Draw() -- invis
end
