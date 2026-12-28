AddCSLuaFile()

-- the rescue heli, but it doesn't rescue anyone, it flies around and fights until it's shot down
-- spawned by right clicking the rescue heli's icon, see autorun/client/cl_gleerescueheli.lua
ENT.Base = "terminator_gleerescueheli"

ENT.Spawnable = false

if CLIENT then return end

ENT.RescuesPlayers = false

-- below the CLIENT return, the menu's icons are the client's list, so it doesn't get one of its own
terminator_Extras.RegisterNPC( "terminator_gleerescueheli_norescue", ENT )
