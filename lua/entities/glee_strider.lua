AddCSLuaFile()

-- the strider's body, its brain, legs and anims are in lua/glee_strider/, start at autorun/sh_gleestrider.lua
ENT.Type = "anim"
ENT.Base = "base_anim"

ENT.PrintName = "Strider"
ENT.Author = "StrawWagen"
ENT.Purpose = "Holds itself up on three legs, wherever it goes"
ENT.Spawnable = true
ENT.AdminOnly = true
ENT.Category = "Hunter's Glee"

ENT.Model = "models/combine_strider.mdl"

-- the origin is at the body, every bone is set clientside from there, see glee_strider/cl_striderbones.lua
local bodyMins = Vector( -60, -50, -40 )
local bodyMaxs = Vector( 60, 50, 40 )

function ENT:SetupDataTables()
    terminator_Extras.glee_StriderLegs.SetupDataTables( self )

end

if CLIENT then
    terminator_Extras.glee_CL_SetupSent( ENT, "glee_strider", "materials/entities/glee_strider.png" )

    function ENT:Initialize()
        terminator_Extras.glee_StriderBones.Setup( self )

    end

    -- lit from the body, the model's own lighting point hangs below its origin, where the legs reach
    -- crouched low, that point went under the floor, and it drew in shadow
    function ENT:Draw()
        render.SetLightingOrigin( self:GetPos() )
        self:DrawModel()

    end

    return

end

function ENT:SpawnFunction( ply, tr, className )
    if not tr.Hit then return end

    local ent = ents.Create( className )
    ent:SetPos( tr.HitPos + tr.HitNormal * terminator_Extras.glee_Strider.SpawnHeight )
    ent:SetAngles( Angle( 0, ply:EyeAngles().y, 0 ) )
    ent:Spawn()
    return ent

end

function ENT:Initialize()
    self:SetModel( self.Model )
    self:SetSolid( SOLID_BBOX )
    self:SetCollisionBounds( bodyMins, bodyMaxs )
    -- the brain moves it, through spots the body fits, and drops it when no foot's holding it, see its Moving the body
    self:SetMoveType( MOVETYPE_NOCLIP )

    terminator_Extras.glee_Strider.Setup( self )

end

function ENT:Think()
    ProtectedCall( terminator_Extras.glee_Strider.Think, self )
    self:NextThink( CurTime() + terminator_Extras.glee_Strider.ThinkInterval )
    return true

end
