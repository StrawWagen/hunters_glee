include( "shared.lua" )

DEFINE_BASECLASS( "glee_nvg_base" )

--[[------------------------------------
    The audio goggles. All clientside, only the wearer sees any of it.

    Each file is read top to bottom, in the order they're included:
    cl_listen.lua, every sound near the wearer, and the contacts they leave
    cl_planes.lua, the floor patches the survey's marks have filled in, drawn as planes instead of dots
    cl_ground.lua, the ground survey, the map it builds, and keeping that map on the weapon
    cl_overlay.lua, drawing all of it inside the goggles' picture

    SetupWear, below, runs them while the goggles are worn.
--]]-------------------------------------

-- what the files hand each other, filled as they're included
SWEP.Haptic = {}

include( "cl_listen.lua" )
include( "cl_planes.lua" )
include( "cl_ground.lua" )
include( "cl_overlay.lua" )

local haptic = SWEP.Haptic

-- the flip, the same shift the vignette takes: the picture rides up and down with the goggles
local flipShift = Matrix()
local flipShiftPos = Vector()

-- drawn as part of the goggles' own picture, never the hud: the base calls this from RenderScreenspaceEffects
-- just before the vignette, so everything here stays inside the tube instead of over its edge.
-- see DrawGleeVision in glee_nvg_base's shared.lua
function SWEP:DrawGleeVision( wearer )
    flipShiftPos.y = self:GleeFlipOffset()
    flipShift:SetTranslation( flipShiftPos )

    cam.Start2D()
        cam.IgnoreZ( true ) -- the viewmodel's depth would cut through it, same as the vignette
        cam.PushModelMatrix( flipShift )
            haptic.drawOverlay( self, wearer )
        cam.PopModelMatrix()
        cam.IgnoreZ( false )
    cam.End2D()

end


-- Putting them on ------------------------------------------------------------

function SWEP.SetupWear( wear )
    BaseClass.SetupWear( wear )

    local wearer = wear.wearer

    -- one function, so the scan sound is stopped alongside the radar: otherwise a channel would keep ticking
    -- after the goggles are off
    wear:OnRemove( function()
        haptic.clearRadar()
        haptic.stopScanSound()

    end )

    wear:Hook( "Think", function( wep )
        haptic.radarThink( wep, wearer )
        haptic.groundThink( wep, wearer )

    end )
end
