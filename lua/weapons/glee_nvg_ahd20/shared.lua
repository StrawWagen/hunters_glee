
-- Audio vision. A dim light from the eyes lights the dark and the colours come up stronger and redder.
-- Instead of rays it listens: every sound near the wearer is marked where it was heard, with how far off it was
-- in units, and louder sounds carry farther. And it surveys the ground ahead of it, leaving a permanent mark on
-- every surface flat enough to stand on, kept on the weapon for whoever wears them next. See cl_listen.lua and
-- cl_ground.lua.
-- Its wheel adds the survey, the map they draw, that map alone from above, and wiping it, to the goggles' own.
-- The rest is glee_nvg_base.

SWEP.Base = "glee_nvg_base"
DEFINE_BASECLASS( "glee_nvg_base" )

SWEP.PrintName = "AHD-20 Audio Vision"
SWEP.Category = "Hunter's Glee"
SWEP.SubCategory = "Vision Augments"
SWEP.Author = "ye + Straw W Wagen"
SWEP.Spawnable = true
SWEP.WorldModel = "models/glee/nvg/nvg_t7.mdl" -- the T7's model, on purpose

if CLIENT then
    terminator_Extras.glee_CL_SetupSwep( SWEP, "glee_nvg_ahd20", "materials/vgui/hud/glee_nvg_ahd20.png" )

end

-- how wide the ground map's grid is: marks snap to it, so a patch of floor is one mark however many rays land
-- there. shared, so the client that finds them and the server that keeps them count the same cells.
-- kept in a local for CellOf below: the engine only sets the global SWEP while this file is loading, so a
-- function that reads SWEP when it's called indexes nil
local markCell = 48
SWEP.MarkCell = markCell

-- the grid cell a position falls in, as a key: marks snap to it, so a patch of floor is one mark however many
-- rays land there
function SWEP.CellOf( pos )
    local cell = markCell -- a shorter name, so the three floors fit one line
    return math.floor( pos.x / cell ) .. ":" .. math.floor( pos.y / cell ) .. ":" .. math.floor( pos.z / cell )

end

SWEP.GleeNVG = {
    lamp = 0.08, -- the eyes' own light, dim: was 0.6 when tuned, now well under a seventh of it
    lampColor = Color( 70, 70, 100 ),
    lampFarZ = 1200, -- a short throw, it only lights what's close
    gain = 1, -- no brightening, just the colour pass below
    saturation = 1.2, -- a touch stronger colours, not the full 1.5
    tint = Color( 230, 230, 255 ),
    vignette = { start = 0.5, finish = 0.95, aspect = "full", roundness = 4 }, -- one tube, a monocular
}

-- the light the player is standing in, down the right of the screen, see glee_nvg_base's cl_init.lua
SWEP.GleeBrightnessMeter = true

-- how far a sound carries isn't a setting: it's the alerter's own range for that sound, see sv_listen.lua
-- loudness is the sound's level times its volume: a footstep is around 75, a rifle around 120

function SWEP:SetupDataTables()
    BaseClass.SetupDataTables( self )

    self:NetworkVar( "Bool", "GroundOn" ) -- the ground survey, see cl_ground.lua
    self:NetworkVar( "Bool", "GroundBlips" ) -- drawing the marks it leaves
    self:NetworkVar( "Bool", "TopDown" ) -- the whole map alone, seen from above, see cl_ground.lua
    self:NetworkVar( "Int", "GroundClear" ) -- stepped every time the map is wiped, see init.lua

end

-- the goggles' own keys, handled by OnGleeAction in init.lua
function SWEP:GetGleeActions()
    local actions = BaseClass.GetGleeActions( self )

    -- each shows its current value, and hovered, the one picking it steps to
    local function setting( key, name, current, upcoming )
        return { key = key, label = name .. ": " .. current, hoveredLabel = "Next:\n" .. name .. ": " .. upcoming }

    end

    table.Add( actions, {
        setting( "ground", "Survey", self:GetGroundOn() and "On" or "Off", self:GetGroundOn() and "Off" or "On" ),
        setting( "topdown", "Top Down", self:GetTopDown() and "On" or "Off", self:GetTopDown() and "Off" or "On" ),
        setting( "blips", "Map", self:GetGroundBlips() and "On" or "Off", self:GetGroundBlips() and "Off" or "On" ),
        { key = "clear", label = "Clear Map", hoveredLabel = "Wipes every\nmark it has found" },
    } )

    return actions

end

function SWEP:Initialize()
    BaseClass.Initialize( self )
    -- on out of the box: a wearer who has never opened the wheel should still get the survey and its map.
    -- server only, since the values are networked and the client would be writing over what the server is
    -- already sending it
    if SERVER then
        self:SetGroundOn( true )
        self:SetGroundBlips( true )

    end
end
