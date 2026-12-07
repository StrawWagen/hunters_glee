
-- Deep motion vision. The MVG-7, but anything alive moving nearby shows up through walls too.
-- Drawing them is cl_init.lua, everything else is glee_nvg_mvg7.

SWEP.Base = "glee_nvg_mvg7"

SWEP.PrintName = "MVG-8 Deep Motion Vision"
SWEP.Category = "Hunter's Glee"
SWEP.SubCategory = "Vision Augments"
SWEP.Author = "ye + Straw W Wagen"
SWEP.Spawnable = true
SWEP.WorldModel = "models/glee/nvg/nvg_rhd20.mdl" -- the RHD-20's model, on purpose

if CLIENT then
    terminator_Extras.glee_CL_SetupSwep( SWEP, "glee_nvg_mvg8", "materials/vgui/hud/glee_nvg_mvg7.png" )

end

-- range = past this, nothing shows through walls
-- fadeFrom = from this far out, they dim, to nothing at range
SWEP.Deep = {
    range = 900,
    fadeFrom = 500,
}
