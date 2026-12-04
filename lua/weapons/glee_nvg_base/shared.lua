
-- Night vision goggles, worn on the eyes while carried, see glee_wearable_base.
-- Bought in the shop, see glee_shopitems/sh_default_items.lua.
-- Hold left click with them out for a wheel, flipping them down or up is on it.
-- Models and sounds come from Neosun's Cooler Nightvision, workshop 3425531829, copied into
-- models/glee/nvg, materials/models/glee/nvg and sound/hunters_glee/nvg, so only glee is needed.
-- The .mdl files had their internal name and texture folder paths repointed there.
--
-- Each goggle sets its own SWEP.GleeNVG, how its vision looks, see below.
-- The vision is cl_init.lua, what left click offers is below, what picking one does is init.lua.
--
-- Each goggle file has to set these on its own table, the spawnmenu reads that and not the base's:
-- SWEP.PrintName, SWEP.Category = "Hunter's Glee", SWEP.SubCategory = "Vision Augments", SWEP.Spawnable = true,
-- SWEP.WorldModel, SWEP.GleeNVG

SWEP.Base = "glee_wearable_base"
DEFINE_BASECLASS( "glee_wearable_base" )

SWEP.PrintName = "Vision Augments"
SWEP.Category = "Hunter's Glee"
SWEP.Spawnable = false
SWEP.DrawCrosshair = true

SWEP.WorldModel = "models/glee/nvg/nvg_gpnvg.mdl"
SWEP.GleeWearSlot = "eyes"
SWEP.WornOnAttachment = {
    { attachment = "eyes", pos = Vector( -4, 0, -2 ) },
}

SWEP.GleeNVGOnSound = "hunters_glee/nvg/nvg_on_1.wav"
SWEP.GleeNVGOffSound = "hunters_glee/nvg/nvg_off_1.wav"

-- SWEP.GleeNVG, the vision, every field optional:
-- lamp = brightness of a light from the eyes, only the wearer sees it, lights pitch black. nil for none
-- lampColor = colour of that light, white if nil
-- lampFarZ = how far that light reaches
-- gain = the picture is multiplied by this, bigger blows lit areas out sooner. nil skips the colour pass
-- saturation = 0 turns the picture grey, 1 keeps the map's colours, above 1 makes them stronger
-- bloom = glare around bright spots
-- tint = the picture is then multiplied by this, black stays black and white becomes this colour
-- vignette = { start = , finish = , aspect = , roundness = }, a tube, round or a rounded square, or a border round the screen, darkens the edges, see drawVignette in cl_vignette.lua and CurrentVignette below
-- runSound = a loop that hums while they're down, see WantsRunSound in cl_init.lua for humming only some of that time
-- runSoundVolume = how loud that hum is, 0.35 if nil
SWEP.GleeNVG = {}

-- goggles with a picture of their own define SWEP:DrawGleeVision( wearer ), clientside
-- it's drawn over the picture after the tint, before the vignette. see glee_nvg_t7

-- goggles that draw into the world itself define SWEP:DrawGleeWorld( wearer ), clientside
-- it's drawn after everything else in the world, so it's in the picture the vision starts from. see glee_nvg_t7_deep


--[[---------------------------------------------------------
    SWEP:CurrentVignette
    @desc The vignette drawn this frame. Goggles with a setting for it override this, see glee_nvg_t7.
    @return: A table shaped like GleeNVG.vignette, or nil for none.
--]]---------------------------------------------------------
function SWEP:CurrentVignette()
    return self.GleeNVG.vignette

end

--[[---------------------------------------------------------
    SWEP:NextIndex
    @desc What picking a setting steps it to. Rounds to the first after the last.
    @param list: The settings.
    @param index: Where it is now.
    @return: The index after index in list.
--]]---------------------------------------------------------
function SWEP:NextIndex( list, index )
    return index % #list + 1

end

--[[---------------------------------------------------------
    SWEP:IndexByName
    @desc Where a setting starts, by name, so reordering the list keeps it.
    @param list: Entries with a name field.
    @param name: The name to find.
    @return: Its index in list, or 1 if there's no entry by that name.
--]]---------------------------------------------------------
function SWEP:IndexByName( list, name )
    for index, entry in ipairs( list ) do
        if entry.name == name then return index end

    end
    return 1

end

function SWEP:SetupDataTables()
    self:NetworkVar( "Bool", "Down" ) -- flipped down over the eyes, seeing through them

    -- the click plays on every flip, from the wheel or from coming handed over already down
    if SERVER then self:NetworkVarNotify( "Down", self.OnDownChanged ) end

end

--[[---------------------------------------------------------
    SWEP:GetGleeActions
    @desc What left click offers. Flipping first, then the wearable's. Keys are handled by OnGleeAction in init.lua.
    Goggles with more add theirs to this, see glee_nvg_pvs14.
    Built as it's asked for, so the labels are current.
    @return: The list of actions.
--]]---------------------------------------------------------
function SWEP:GetGleeActions()
    local actions = BaseClass.GetGleeActions( self )
    table.insert( actions, 1, { key = "flip", label = self:GetDown() and "Flip up" or "Flip down" } )

    return actions

end
