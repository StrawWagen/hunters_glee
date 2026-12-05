--[[
    glee_voicebox — extends glee_hudbox

    A box holding a name and an icon, that moves with how loud someone is talking.
    The voice feed's box, see cl_voicefeed.lua.

        local box = vgui.Create( "glee_voicebox", parent )
        box:SetFont( "notice" )
        box:SetText( ply:Nick() )
        box:SetIcon( icon, draw.GetFontHeight( box:GetResolvedFont() ) )
        box:AutoSize()

        -- every frame
        box:SetLoudness( 0.5 )

        -- a word landing
        box:Thump()

    Louder swells the backdrop and shakes what's on it, a thump swells it further for a moment.
    The panel is bigger than the backdrop at rest, that room is what it swells into.
    GetSwellRoom says how much, to line the resting backdrop up with other boxes.
]]

-- looked up when called, see glee_panel.lua for why not baseclass.Get
local function baseClass()
    return vgui.GetControlTable( "glee_hudbox" )

end


-- 1080p pixels, scaled by the style
local SWELL_X = 10
local SWELL_Y = 3 -- half the default laneSpacing, so swollen neighbours just touch
local JITTER = 2 -- how far the name shakes, at full loudness

local THUMP_TIME = 0.25 -- seconds a thump takes to die down
local THUMP_SWELL = 0.6 -- of the full swell, added on top of the loudness's
local BLINK_TIME = 0.08 -- seconds the backdrop shows chosen, at the start of a thump

local PANEL = {}

PANEL.Init = function( self )
    self._loudness = 0
    self._thumpAt = -math.huge

    self._icon = nil
    self._iconTall = 0

end

-- 0 to 1, smoothing it is the caller's
PANEL.SetLoudness = function( self, loudness )
    self._loudness = loudness

end

PANEL.Thump = function( self )
    self._thumpAt = CurTime()

end

-- An icon from glee_hud/cl_icons.lua, tall pixels high, at the right of the text. nil for none.
-- Baking it is the caller's, outside of Paint
PANEL.SetIcon = function( self, icon, tall )
    self._icon = icon
    self._iconTall = icon and tall or 0

end

PANEL.GetTextPadding = function( self )
    return self._textPadding or self:Style():Metric( "blockPadding" )

end

-- The room on each side, left and right then above and below
PANEL.GetSwellRoom = function( self )
    local style = self:Style()
    return style:Scaled( SWELL_X ), style:Scaled( SWELL_Y )

end


-- Measuring -----------------------------------------------------------------

local function hasText( self )
    return self._text ~= nil and #self._text > 0

end

local function iconWidth( self )
    return self._iconTall * self._icon:Aspect()

end

PANEL.GetContentWidth = function( self )
    self:SyncWrap()
    local roomX = self:GetSwellRoom()

    local inside = 0
    if self._icon then
        inside = iconWidth( self )

    end
    if hasText( self ) then
        inside = inside + terminator_Extras.glee_HudHelpers.MeasureText( self._text, self:GetResolvedFont() )

    end
    if self._icon and hasText( self ) then
        inside = inside + self:GetTextPadding()

    end

    return inside + self:GetTextPadding() * 4 + roomX * 2

end

PANEL.GetContentHeight = function( self )
    local _, roomY = self:GetSwellRoom()

    local inside = self._iconTall
    if hasText( self ) then
        inside = math.max( inside, draw.GetFontHeight( self:GetResolvedFont() ) )

    end

    return inside + self:GetTextPadding() * 2 + roomY * 2

end

-- glee_panel's skips a panel with no text, an icon alone still needs sizing
PANEL.AutoSize = function( self )
    self:SetSize( self:GetContentWidth(), self:GetContentHeight() )

end


-- Paint ---------------------------------------------------------------------

-- 1 the moment it lands, 0 once it's died down
local function thumpLeft( self )
    return math.max( 0, 1 - ( CurTime() - self._thumpAt ) / THUMP_TIME )

end

-- a blink every word is a strobe, for anyone who'd rather not
PANEL.GetVisualState = function( self )
    local blinking = CurTime() - self._thumpAt < BLINK_TIME
    if blinking and terminator_Extras.glee_FlashingLightsOn() then return "chosen" end

    return baseClass().GetVisualState( self )

end

-- glee_panel's, with the backdrop inset by whatever room the swell isn't using
PANEL.Paint = function( self, w, h )
    local fade = self:GetFade()
    if fade <= 0 then return end

    local style = self:Style()
    local roomX, roomY = self:GetSwellRoom()
    local swell = math.min( 1, self._loudness + thumpLeft( self ) * THUMP_SWELL )
    local insetX = roomX * ( 1 - swell )
    local insetY = roomY * ( 1 - swell )

    style:Background( insetX, insetY, w - insetX * 2, h - insetY * 2, self._backdrop, self._cornerRadius, fade, self:GetVisualState(), self, self._hudBlur )

    local contentColor = style:Color( self:GetContentColor() )
    local drawContent  = self._drawContent
    drawContent.r = contentColor.r
    drawContent.g = contentColor.g
    drawContent.b = contentColor.b
    drawContent.a = math.floor( contentColor.a * fade )

    self:PaintContent( w, h, drawContent )

end

-- right aligned, like the notice feed, shaken by the loudness
PANEL.PaintContent = function( self, w, h, contentColor )
    local roomX = self:GetSwellRoom()
    local shake = self:Style():Scaled( JITTER ) * self._loudness
    local x = w - roomX - self:GetTextPadding() * 2 + math.Rand( -shake, shake )
    local y = h * 0.5 + math.Rand( -shake, shake )

    if self._icon then
        local iconWide = iconWidth( self )
        self._icon:Draw( x - iconWide, y - self._iconTall * 0.5, iconWide, self._iconTall, contentColor )
        x = x - iconWide - self:GetTextPadding()

    end

    self:SyncWrap()
    if not hasText( self ) then return end

    draw.SimpleText( self._text, self:GetResolvedFont(), x, y, contentColor, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER )

end

vgui.Register( "glee_voicebox", PANEL, "glee_hudbox" )
