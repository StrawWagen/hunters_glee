-- Resolution scaling. Everything in glee_hud declares sizes in 1080p pixels and runs
-- them through glee_sizeScaled, so one number looks the same on every monitor

local math_Round = math.Round

local uiScaleVert = ScrH() / 1080
local uiScaleHoris = ScrW() / 1920

--[[------------------------------------
    glee_sizeScaled
    Desc: scales sizes based on screen resolution
    Pass 1080p pixel values; they are scaled to the current resolution.

    Examples:
    - glee_sizeScaled( 400 )           -> 400 * uiScaleHoris (same visual width as 400px at 1080p)
    - glee_sizeScaled( nil, 26 )       -> 26  * uiScaleVert  (same visual height as 26px at 1080p)
    - glee_sizeScaled( 64, 32 )        -> returns both scaled width and height

    Use nil for the axis you don't need.
    Results are whole pixels; for a size whose fraction matters, see glee_sizeScaledExact.
--]]-------------------------------------
function glee_sizeScaled( sizeX, sizeY )
    if sizeX and sizeY then
        return math_Round( sizeX * uiScaleHoris ), math_Round( sizeY * uiScaleVert )

    elseif sizeX then
        return math_Round( sizeX * uiScaleHoris )

    elseif sizeY then
        return math_Round( sizeY * uiScaleVert )

    end
end

-- glee_sizeScaled without the rounding, for a 1080p size that is deliberately fractional.
-- A 2.5px shadow offset rounded to 3 is a different look at 1080p, where nothing scales
function glee_sizeScaledExact( sizeX, sizeY )
    if sizeX and sizeY then
        return sizeX * uiScaleHoris, sizeY * uiScaleVert

    elseif sizeX then
        return sizeX * uiScaleHoris

    elseif sizeY then
        return sizeY * uiScaleVert

    end
end

terminator_Extras = terminator_Extras or {}

-- USED FOR ADDING TO DEFAULT HUD, eg, beating heart element. NOT GUIS
terminator_Extras.defaultHudPaddingFromEdge = glee_sizeScaled( nil, 24.5 ) -- how far to start the faded background
terminator_Extras.defaultHudPaddingFromBottom = glee_sizeScaled( nil, 26 ) -- how far to start the faded background
terminator_Extras.defaultHudTextPaddingFromEdge = glee_sizeScaled( nil, 54 ) -- dead on match for the "health" text
terminator_Extras.defaultHudPaddingFromTop = terminator_Extras.defaultHudPaddingFromBottom * 2 -- where the top left lane starts
terminator_Extras.defaultHudPaddingAboveHealth = terminator_Extras.defaultHudPaddingFromEdge + glee_sizeScaled( 96, nil ) -- from the bottom of the screen, clears the health and ammo

-- RNDX by Srlion, MIT, https://github.com/Srlion/RNDX
-- Kept here, not global, so other addons' copies can't clash. Included once, each include
-- mounts its shaders and makes a new render target
if not terminator_Extras.glee_RNDX then
    terminator_Extras.glee_RNDX = include( "glee_hud/rndx.lua" )
    terminator_Extras.glee_RNDX.SetLegacyGamma( true ) -- or its colours come out lighter than draw.RoundedBox's

end

include( "glee_hud/cl_draw.lua" )
include( "glee_hud/cl_iconbake.lua" )
include( "glee_hud/cl_icons.lua" )
include( "glee_hud/cl_style.lua" ) -- brings the base style, hl2, with it

include( "glee_hud/styles/cl_soulthought.lua" )
include( "glee_hud/styles/cl_god.lua" )
include( "glee_hud/styles/cl_godlydecree.lua" )
include( "glee_hud/styles/cl_slop.lua" )

include( "glee_hud/cl_stylebuild.lua" ) -- builds what's registered above, so after it
include( "glee_hud/cl_stylehandle.lua" )
include( "glee_hud/cl_stylecontext.lua" )
include( "glee_hud/cl_layout.lua" )

include( "glee_hud/cl_playernamecolors.lua" )
