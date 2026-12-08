AddCSLuaFile()

-- the strider's body, its brain, legs and anims are in lua/brutalcombine/strider/, start at autorun/sh_brutalcombine.lua
-- an npc, like the heavy turret, so npcs and hunters take sides on it, on the combine team like the gunship
-- it has none of an npc's own movement or schedules, its brain does all of that
ENT.Type = "ai"
ENT.Base = "base_ai"

ENT.PrintName = "Strider"
ENT.Author = "StrawWagen"
ENT.Purpose = "Holds itself up on three legs, wherever it goes, and hunts"
ENT.Spawnable = true
ENT.AdminOnly = true
ENT.Category = "Hunter's Glee"
-- base_ai's DrawTranslucent draws the model a second time
ENT.RenderGroup = RENDERGROUP_OPAQUE

ENT.Model = "models/combine_strider.mdl"

-- the gunship's team, so the combine hunters are its friends, and every other team its enemy
ENT.isTerminatorHunterChummy = "combine"

-- the origin is at the body, every bone is set clientside from there, see brutalcombine/strider/cl_striderbones.lua
local bodyMins = Vector( -60, -50, -40 )
local bodyMaxs = Vector( 60, 50, 40 )

function ENT:SetupDataTables()
    terminator_Extras.glee_StriderLegs.SetupDataTables( self )
    terminator_Extras.glee_StriderGuns.SetupDataTables( self )
    -- how likely a hip sparks as its foot lifts or lands, see the hunt's hurtCues
    self:NetworkVar( "Float", "SparkChance" )

end

if CLIENT then
    terminator_Extras.glee_CL_SetupSent( ENT, "glee_strider", "materials/entities/glee_strider.png" )

    function ENT:Initialize()
        terminator_Extras.glee_StriderBones.Setup( self )

    end

    local cubeSides = {
        Vector( 1, 0, 0 ),
        Vector( -1, 0, 0 ),
        Vector( 0, 1, 0 ),
        Vector( 0, -1, 0 ),
        Vector( 0, 0, 1 ),
        Vector( 0, 0, -1 ),
    }

    -- lit from the body, the model's own lighting point hangs below its origin, where the legs reach
    -- crouched low, that point went under the floor, and it drew in shadow
    -- render.SetLightingOrigin didn't move it, so the lighting is sampled here by hand, like glee_shield's
    function ENT:Draw( flags )
        local center = self:GetPos()
        render.SuppressEngineLighting( true )
        for index, side in ipairs( cubeSides ) do
            local light = render.ComputeLighting( center, side ) + render.ComputeDynamicLighting( center, side )
            render.SetModelLighting( index - 1, light.x, light.y, light.z )

        end

        self:DrawModel( flags )
        render.SuppressEngineLighting( false )

    end

    return

end

function ENT:SpawnFunction( ply, tr, className )
    if not tr.Hit then return end

    local ent = ents.Create( className )
    ent:SetPos( tr.HitPos + tr.HitNormal * terminator_Extras.glee_StriderCfg.Body.spawnHeight )
    ent:SetAngles( Angle( 0, ply:EyeAngles().y, 0 ) )
    ent:Spawn()
    return ent

end

local aiDisabled = GetConVar( "ai_disabled" )
local vecZero = Vector( 0, 0, 0 )

function ENT:Initialize()
    self:SetModel( self.Model )
    self:SetSolid( SOLID_BBOX )
    self:SetCollisionBounds( bodyMins, bodyMaxs )
    -- the brain moves it, through spots the body fits, and drops it when no foot's holding it, see its Moving the body
    self:SetMoveType( MOVETYPE_NOCLIP )

    self:CapabilitiesClear()
    self:SetNPCClass( CLASS_COMBINE )
    -- npcs stop thinking when no player can see them, it'd stand frozen wherever nobody's looking
    self:SetKeyValue( "spawnflags", SF_NPC_ALWAYSTHINK )
    self:SetBloodColor( BLOOD_COLOR_MECH )

    terminator_Extras.glee_Strider.Setup( self )
    terminator_Extras.glee_StriderHunt.Setup( self )

    -- an npc's own think runs at the engine's rate, the brain's steps are timed to its own interval, like the gunship's
    local timerName = "glee_striderthink_" .. self:GetCreationID()
    timer.Create( timerName, terminator_Extras.glee_StriderCfg.Cost.thinkSeconds, 0, function()
        if not IsValid( self ) then
            timer.Remove( timerName )
            return

        end
        if self:Health() <= 0 then return end
        -- ai_disabled freezes it where it is, as it does every npc, noclip would carry it on at its last velocity
        if aiDisabled:GetBool() then
            self:SetLocalVelocity( vecZero )
            return

        end

        -- what it wants, then the body and legs getting it there
        ProtectedCall( terminator_Extras.glee_StriderHunt.Think, self )
        ProtectedCall( terminator_Extras.glee_Strider.Think, self )

    end )
end

-- base_ai's wanders
function ENT:SelectSchedule()
end

-- base_ai's leaves its health alone, see brutalcombine/strider/sv_striderstanding.lua
function ENT:OnTakeDamage( dmg )
    terminator_Extras.glee_StriderHunt.TakeDamage( self, dmg )

end

-- what it hears, see terminator_Extras.RegisterListener
function ENT:SaveSoundHint( source, valuable, emitter )
    terminator_Extras.glee_StriderHunt.Heard( self, source, valuable, emitter )

end
