AddCSLuaFile()

-- the strider, calm, it leaves unarmed players and citizens alone, like the ones in hl2's opening
-- anyone armed is a threat all the same, and zombies are still prey
-- it's glee_strider with one flag, see isTarget in brutalcombine/strider/sv_striderenemies.lua
ENT.Type = "ai"
ENT.Base = "glee_strider"

ENT.PrintName = "Strider, Calm"
ENT.Author = "StrawWagen"
ENT.Purpose = "A strider that only fights the armed"
ENT.Spawnable = true
ENT.AdminOnly = true
ENT.Category = "Hunter's Glee"

ENT.glee_StriderCalm = true

if CLIENT then
    terminator_Extras.glee_CL_SetupSent( ENT, "npc_strider_calm", "materials/entities/npc_strider_calm.png" )

end
