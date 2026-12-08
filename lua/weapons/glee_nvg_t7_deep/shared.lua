
-- Deep motion vision. The T-7, but anything alive moving nearby shows up through walls too.
-- Drawing them is cl_init.lua, everything else is glee_nvg_t7.

SWEP.Base = "glee_nvg_t7"

SWEP.PrintName = "T-8 Deep Motion Vision"
SWEP.Category = "Hunter's Glee"
SWEP.SubCategory = "Vision Augments"
SWEP.Author = "ye + Straw W Wagen"
SWEP.Spawnable = true
SWEP.WorldModel = "models/glee/nvg/nvg_pvs14.mdl" -- the PVS-14's model, on purpose

if CLIENT then
    terminator_Extras.glee_CL_SetupSwep( SWEP, "glee_nvg_t7_deep", "materials/vgui/hud/glee_nvg_t7.png" )

end

-- how far it sees through walls, by the name of the width in glee_nvg_t7's SWEP.Fovs
-- range = past this, nothing shows through walls
-- fadeFrom = from this far out, they dim, to nothing at range
SWEP.Deep = {
    Wide = { range = 700, fadeFrom = 400 },
    Medium = { range = 800, fadeFrom = 450 },
    Narrow = { range = 900, fadeFrom = 500 },
}
