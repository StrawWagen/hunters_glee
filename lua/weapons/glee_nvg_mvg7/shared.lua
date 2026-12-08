
-- Motion vision. Only what moves shows up, down a tube, everything else is black.
-- Its wheel picks how wide the tube is, the wider, the more something has to stand out to show up.
-- The motion camera is cl_init.lua, picking a width is init.lua, the rest is glee_nvg_base.

SWEP.Base = "glee_nvg_base"
DEFINE_BASECLASS( "glee_nvg_base" )

SWEP.PrintName = "MVG-7 Motion Vision"
SWEP.Category = "Hunter's Glee"
SWEP.SubCategory = "Vision Augments"
SWEP.Author = "ye + Straw W Wagen"
SWEP.Spawnable = true
SWEP.WorldModel = "models/glee/nvg/nvg_rhd20.mdl" -- the RHD-20's model, on purpose

if CLIENT then
    terminator_Extras.glee_CL_SetupSwep( SWEP, "glee_nvg_mvg7", "materials/vgui/hud/glee_nvg_mvg7.png" )

end

SWEP.GleeNVG = {
    -- the same light as the haptic goggles
    lamp = 0.6,
    lampColor = Color( 70, 70, 100 ),
    lampFarZ = 2500,
    -- the goggles hum while they're down, the same loop the haptic radar runs on
    runSound = "sound/hunters_glee/nvg/motiontracker_noise_loop.wav",
}

-- lag = seconds back the frame it's compared against is. longer, slow movers show up more, and leave a ghost behind
-- afterglow = seconds what changed keeps glowing as it fades, about
-- grain = brightness of the static over it all, out of 1
SWEP.Motion = {
    lag = 0.1,
    afterglow = 0.4,
    grain = 0.25,
}

-- how wide the tube is, picked from the wheel
-- vignette = the tube, see glee_nvg_base's vignette
-- threshold = changes smaller than this, out of 1, are dropped. higher, and dark things on dark walls stop showing up
-- gain = what's left is multiplied by this
-- a change of threshold + 1 / gain comes out white, keep that higher on wider tubes
SWEP.Fovs = {
    { name = "Wide", vignette = { start = 0.8, finish = 1 }, threshold = 0.3, gain = 12 },
    { name = "Medium", vignette = { start = 0.6, finish = 0.8 }, threshold = 0.15, gain = 8 },
    { name = "Narrow", vignette = { start = 0.5, finish = 0.6 }, threshold = 0.04, gain = 6 }, -- like looking down a telescope
}

function SWEP:SetupDataTables()
    BaseClass.SetupDataTables( self )

    self:NetworkVar( "Int", "Fov" ) -- index into SWEP.Fovs

end

--[[---------------------------------------------------------
    SWEP:CurrentFov
    @desc The picked entry of SWEP.Fovs, or the first while the index hasn't arrived yet.
    @return: The entry.
--]]---------------------------------------------------------
function SWEP:CurrentFov()
    return self.Fovs[self:GetFov()] or self.Fovs[1]

end

--[[---------------------------------------------------------
    SWEP:CurrentVignette
    @desc The picked width's tube, see glee_nvg_base.
    @return: The picked entry's vignette.
--]]---------------------------------------------------------
function SWEP:CurrentVignette()
    return self:CurrentFov().vignette

end

--[[---------------------------------------------------------
    SWEP:GetGleeActions
    @desc The goggles' own, then the width. Its key is handled by OnGleeAction in init.lua.
    @return: The list of actions.
--]]---------------------------------------------------------
function SWEP:GetGleeActions()
    local actions = BaseClass.GetGleeActions( self )
    local nextFov = self.Fovs[self:NextIndex( self.Fovs, self:GetFov() )]

    table.insert( actions, {
        key = "fov",
        label = "FOV: " .. self:CurrentFov().name,
        hoveredLabel = "Next:\nFOV: " .. nextFov.name,
    } )

    return actions

end

function SWEP:Initialize()
    BaseClass.Initialize( self )

    -- server only, it's networked, the client would be writing over what the server is already sending it
    if not SERVER then return end

    -- narrow by name, so reordering the list keeps it
    self:SetFov( self:IndexByName( self.Fovs, "Narrow" ) )
end
