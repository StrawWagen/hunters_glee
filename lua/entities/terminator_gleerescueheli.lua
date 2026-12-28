AddCSLuaFile()

-- the rescue heli, an npc_helicopter that picks players up, and escapes them through the sky
-- on terminator-hunter's big flier base, the same one as brutal_combine_units' gunship and dropship
-- its brain's lua/glee_rescueheli/sv_rescuehelibrain.lua, who it likes is in sv_rescuehelistanding.lua
-- spawn it with terminator_Extras.glee_RescueHeli.Spawn, or rescueHeli.Call for the whole countdown
ENT.Base = "terminator_bigflier_base"

ENT.PrintName = "The Rescue Heli"
ENT.Author = "StrawWagen"
ENT.Spawnable = false -- the NPC tab, not the entities one
ENT.AdminOnly = true
ENT.Category = "Terminator Nextbot"
ENT.SubCategory = "Hunter's Glee"

-- shared, the spawn menu spawns this, then it's made the class
ENT.EngineClass = "npc_helicopter"

terminator_Extras.RegisterNPC( "terminator_gleerescueheli", ENT )

if CLIENT then return end

local rescueHeli = terminator_Extras.glee_RescueHeli
local gleeVehicles = terminator_Extras.gleeVehicles
local navigator = terminator_Extras.bigFliersNavigator

ENT.Term_NPCCLASS = CLASS_COMBINE_GUNSHIP -- npc_helicopter's own, it's befriended by hand, see sv_rescuehelistanding.lua
ENT.MyTasks = rescueHeli.Tasks
-- it's got riders, so it tries for longer before it counts as gone
ENT.LeaveStuckSeconds = 14
-- false and it never goes after anyone, and never leaves, see terminator_gleerescueheli_norescue.lua
ENT.RescuesPlayers = true

-- args.targetPos, it's already up where it enters the map, and goes there first
-- without one it's the spawn menu's, on the ground, it comes in from the sky to there, args.towardDir's the way it'd rather come from
function ENT:BigVehicleSetup( args )
    local targetPos = args.targetPos
    if not targetPos then
        local groundPos = self:GetPos()
        local cfg = rescueHeli.SkyCorridorCfg
        targetPos = navigator.LiftedPos( groundPos, cfg )
        self:SetPos( ( navigator.SkyEntry( groundPos, cfg, args.towardDir ) ) )

    end
    rescueHeli.Setup( self, targetPos )

end

function ENT:WayOut()
    return rescueHeli.SkyCorridorCfg, self.glee_RescueHeliState.arrivedFromPos, self

end

-- everyone aboard escapes, then it's removed
function ENT:LeftTheMap()
    gleeVehicles.Depart( self )

end
