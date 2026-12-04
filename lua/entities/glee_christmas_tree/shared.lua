AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_gmodentity"
ENT.PrintName = "Christmas Tree"
ENT.Category = "Hunter's Glee"
ENT.Author = "Boomertaters"
ENT.Spawnable = true
ENT.AdminOnly = false

-- spawned by the gamemode's christmas module, see sv_glee_christmas.lua

local presentCountOutsideGlee = 5 -- in Glee, it depends on how close to Christmas it is
local presentRadius = 80

function ENT:Initialize()
    if CLIENT then return end

    self:SetModel( "models/glee/glee_christmas/glee_christmas_tree.mdl" )
    self:PhysicsInit( SOLID_VPHYSICS )
    self:SetMoveType( MOVETYPE_NONE )
    self:SetSolid( SOLID_VPHYSICS )

    local phys = self:GetPhysicsObject()
    if IsValid( phys ) then
        phys:EnableMotion( false )

    end

    self:DropToFloor()
    self:SpawnBoxes()

end

function ENT:SpawnBoxes()
    local presentCount = presentCountOutsideGlee
    if GAMEMODE.GetChristmasTreePresents then
        presentCount = GAMEMODE:GetChristmasTreePresents()

    end

    for i = 0, presentCount - 1 do
        local angle = i * ( math.pi * 2 / presentCount )
        local offset = Vector(
            math.cos( angle ) * presentRadius,
            math.sin( angle ) * presentRadius,
            60
        )

        local box = ents.Create( "glee_christmas_present" )
        if not IsValid( box ) then continue end

        box:SetPos( self:GetPos() + offset )
        box:SetAngles( Angle( 0, math.random( 360 ), 0 ) )
        box:Spawn()

        local phys = box:GetPhysicsObject()
        if IsValid( phys ) then
            phys:Wake()

        end
    end
end
