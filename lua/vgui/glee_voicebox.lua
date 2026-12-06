--[[
    glee_voicebox — extends glee_hudbox

    A box holding some words, and someone's avatar or an icon on their right,
    that moves with how loud someone is talking.
    The voice feed's box, see cl_voicefeed.lua.

        local box = vgui.Create( "glee_voicebox", parent )
        box:SetFont( "medium" )
        box:SetText( ply:Nick() )
        box:SetAvatar( ply )
        box:AutoSize()

        -- or, words on two lines and an icon
        box:SetText( "Speaking..." )
        box:SetDescription( "BROADCASTING" )
        box:SetIcon( icon, draw.GetFontHeight( box:GetResolvedFont() ) )

        -- every frame
        box:SetLoudness( 0.5 )
        local shakeX, shakeY = box:GetShakeOffset()

    Talking swells the backdrop, shakes what's on it, and lights it up to half way.
    Past CRAZY_AT it goes crazy, for the one guy screaming at the top of his lungs.
    The backdrop goes the style's alert red, spills over its neighbours, and the whole box shakes.

    The panel is bigger than the backdrop at rest, that room is what it swells into.
    GetSwellRoom says how much, to line the resting backdrop up with other boxes.
]]

-- 1080p pixels, scaled by the style
local SWELL_X = 10
local SWELL_Y = 3 -- half the default laneSpacing, so swollen neighbours just touch
local SPILL_X = 8 -- more swell, only when crazy
local SPILL_Y = 6 -- over the neighbours
local JITTER = 2 -- how far the words shake, at full loudness
local CRAZY_SHAKE = 8 -- how far the whole box shakes, fully crazy

local CRAZY_AT = 0.9 -- loudness where crazy starts, it ramps in from here to 1 so it doesn't flicker on and off
local TALK_FLASH = 0.5 -- how lit up talking gets, of the way to the chosen backdrop

local AVATAR_RESOLUTION = 64 -- steam's sizes are 32, 64 and 184, drawn at the font's height
local CORNER_STEPS = 6 -- points on each of the avatar's rounded corners

local THROB_SIZE = 0.25 -- of the icon, how much bigger it gets at the top of a throb
local THROB_RATE = 2 -- throbs a second

local PANEL = {}

PANEL.Init = function( self )
    self._loudness = 0

    self._description = nil
    self._descriptionLines = {}
    self._descriptionFont = "noticeDescription" -- as glee_noticebox's

    self._icon = nil
    self._iconTall = 0

    self._avatar = nil
    self._avatarPly = nil
    self._avatarMask = {}

    self._flashColor = Color( 0, 0, 0 )

end

-- 0 to 1, smoothing it is the caller's
PANEL.SetLoudness = function( self, loudness )
    self._loudness = loudness

end

-- 0 below CRAZY_AT, 1 at full loudness
PANEL.GetCrazy = function( self )
    return math.Clamp( ( self._loudness - CRAZY_AT ) / ( 1 - CRAZY_AT ), 0, 1 )

end

-- Where to nudge the box this frame. Moving it, rather than its insides, keeps the backdrop from clipping
PANEL.GetShakeOffset = function( self )
    local shake = self:Style():Scaled( CRAZY_SHAKE ) * self:GetCrazy()
    if shake <= 0 then return 0, 0 end

    return math.Rand( -shake, shake ), math.Rand( -shake, shake )

end

-- Under the text, in a smaller font. \n for more lines, nil or "" for none.
-- Fine to call every frame, it only splits on a change
PANEL.SetDescription = function( self, description )
    if description == "" then description = nil end
    if description == self._description then return end

    self._description = description
    self._descriptionLines = description and string.Explode( "\n", description ) or {}

end

-- A font role, like "small"
PANEL.SetDescriptionFont = function( self, fontRole )
    self._descriptionFont = fontRole

end

-- An icon from glee_hud/cl_icons.lua, tall pixels high, at the right of the words. nil for none.
-- Baking it is the caller's, outside of Paint
PANEL.SetIcon = function( self, icon, tall )
    self._icon = icon
    self._iconTall = icon and tall or 0

end

-- The icon pulses bigger and back, eg while you hold the talk key.
-- Your own voice's volume only reaches us with voice_loopback on, so this stands in for it
PANEL.SetIconThrob = function( self, throbbing )
    self._iconThrob = throbbing

end

-- Their steam avatar, at the right of the words, in place of an icon. NULL or nil for none.
-- Only fetched again when it's someone else, so it's fine to call every frame
PANEL.SetAvatar = function( self, ply )
    if ply == self._avatarPly then return end
    self._avatarPly = ply

    if not IsValid( ply ) then
        if IsValid( self._avatar ) then self._avatar:Remove() end
        self._avatar = nil
        return

    end

    if not IsValid( self._avatar ) then
        -- painted by PaintContent, so it shakes with the words and gets its corners rounded
        self._avatar = vgui.Create( "AvatarImage", self )
        self._avatar:SetMouseInputEnabled( false )
        self._avatar:SetPaintedManually( true )

    end

    self._avatar:SetPlayer( ply, AVATAR_RESOLUTION )

end

-- The room on each side, left and right then above and below
PANEL.GetSwellRoom = function( self )
    local style = self:Style()
    return style:Scaled( SWELL_X + SPILL_X ), style:Scaled( SWELL_Y + SPILL_Y )

end


-- Measuring -----------------------------------------------------------------

local function hasText( self )
    return self._text ~= nil and #self._text > 0

end

local function descriptionFont( self )
    return self:Style():Font( self._descriptionFont )

end

local function textHeight( self )
    if not hasText( self ) then return 0 end

    return draw.GetFontHeight( self:GetResolvedFont() )

end

local function wordsHeight( self )
    return textHeight( self ) + draw.GetFontHeight( descriptionFont( self ) ) * #self._descriptionLines

end

-- the widest of the text and the description's lines
local function wordsWidth( self )
    local measure = terminator_Extras.glee_HudHelpers.MeasureText
    local width = 0

    if hasText( self ) then
        width = measure( self._text, self:GetResolvedFont() )

    end

    local font = descriptionFont( self )
    for _, line in ipairs( self._descriptionLines ) do
        width = math.max( width, measure( line, font ) )

    end

    return width

end

-- the avatar or the icon, wide then tall. The avatar's square, as tall as the text
local function pictureSize( self )
    if IsValid( self._avatar ) then
        local size = draw.GetFontHeight( self:GetResolvedFont() )
        return size, size

    end

    if self._icon then
        return self._iconTall * self._icon:Aspect(), self._iconTall

    end

    return 0, 0

end

PANEL.GetContentWidth = function( self )
    self:SyncWrap()
    local roomX = self:GetSwellRoom()
    local padding = self:GetTextPadding()

    local wordsWide = wordsWidth( self )
    local pictureWide = pictureSize( self )

    local inside = wordsWide + pictureWide
    if wordsWide > 0 and pictureWide > 0 then
        inside = inside + padding

    end

    return inside + padding * 4 + roomX * 2

end

PANEL.GetContentHeight = function( self )
    self:SyncWrap()
    local _, roomY = self:GetSwellRoom()
    local _, pictureTall = pictureSize( self )

    local inside = math.max( wordsHeight( self ), pictureTall )

    return inside + self:GetTextPadding() * 2 + roomY * 2

end

-- glee_panel's skips a panel with no text, a picture alone still needs sizing
PANEL.AutoSize = function( self )
    self:SetSize( self:GetContentWidth(), self:GetContentHeight() )

end


-- Paint ---------------------------------------------------------------------

-- Talking lights the backdrop toward its chosen colour, half way at most.
-- Crazy takes it on into the style's alert red, like a meter peaking, as see through as chosen
local function flashColor( self, style )
    local state = self:GetVisualState()
    local from = style:BackdropColor( self._backdrop, state )
    local lit = style:BackdropColor( self._backdrop, "chosen" )
    local alert = style:Color( "alert" )
    local talk = self._loudness * TALK_FLASH

    -- going from half lit to red, 20 times a second, is a strobe
    local crazy = 0
    if terminator_Extras.glee_FlashingLightsOn() then crazy = self:GetCrazy() end

    local color = self._flashColor
    color.r = Lerp( crazy, Lerp( talk, from.r, lit.r ), alert.r )
    color.g = Lerp( crazy, Lerp( talk, from.g, lit.g ), alert.g )
    color.b = Lerp( crazy, Lerp( talk, from.b, lit.b ), alert.b )
    color.a = Lerp( crazy, Lerp( talk, from.a, lit.a ), lit.a )

    return color

end

-- clockwise from the top right: on the far side across, on the far side down, the angle its curve starts at
local CORNERS = {
    { 1, 0, -90 },
    { 1, 1, 0 },
    { 0, 1, 90 },
    { 0, 0, 180 },
}

-- A square with rounded corners, as a polygon. Into the box's own table, it's every frame
local function avatarMask( self, x, y, size, radius )
    local mask = self._avatarMask
    local across = size - radius * 2

    local i = 0
    for _, corner in ipairs( CORNERS ) do
        local centreX = x + radius + corner[1] * across
        local centreY = y + radius + corner[2] * across

        for step = 0, CORNER_STEPS do
            i = i + 1
            local rad = math.rad( corner[3] + step / CORNER_STEPS * 90 )
            local point = mask[i] or {}
            point.x = centreX + math.cos( rad ) * radius
            point.y = centreY + math.sin( rad ) * radius
            mask[i] = point

        end
    end

    return mask

end

-- Steam draws the avatar, so its corners are cut round with the stencil rather than drawn round
local function paintAvatar( self, x, y, size, alpha )
    local avatar = self._avatar
    avatar:SetPos( x, y )
    avatar:SetSize( size, size )
    avatar:SetAlpha( alpha )

    local radius = math.min( self._cornerRadius or self:Style():Metric( "boxCornerRadius" ), size * 0.5 )
    if radius <= 0 then
        avatar:PaintManual()
        return

    end

    render.ClearStencil()
    render.SetStencilEnable( true )
    render.SetStencilWriteMask( 255 )
    render.SetStencilTestMask( 255 )
    render.SetStencilReferenceValue( 1 )
    render.SetStencilCompareFunction( STENCIL_ALWAYS )
    render.SetStencilPassOperation( STENCIL_REPLACE )
    render.SetStencilFailOperation( STENCIL_KEEP )
    render.SetStencilZFailOperation( STENCIL_KEEP )

    -- the mask only marks the stencil, it isn't seen
    render.OverrideColorWriteEnable( true, false )
    draw.NoTexture()
    surface.SetDrawColor( 255, 255, 255, 255 )
    surface.DrawPoly( avatarMask( self, x, y, size, radius ) )
    render.OverrideColorWriteEnable( false )

    render.SetStencilCompareFunction( STENCIL_EQUAL )
    render.SetStencilPassOperation( STENCIL_KEEP )
    avatar:PaintManual()

    render.SetStencilEnable( false )

end

-- glee_panel's, with the backdrop inset by whatever room the swell isn't using
PANEL.Paint = function( self, w, h )
    local fade = self:GetFade()
    if fade <= 0 then return end

    local style = self:Style()
    local roomX, roomY = self:GetSwellRoom()
    local crazy = self:GetCrazy()
    local insetX = roomX - style:Scaled( SWELL_X ) * self._loudness - style:Scaled( SPILL_X ) * crazy
    local insetY = roomY - style:Scaled( SWELL_Y ) * self._loudness - style:Scaled( SPILL_Y ) * crazy

    style:Background( insetX, insetY, w - insetX * 2, h - insetY * 2, flashColor( self, style ), self._cornerRadius, fade, "idle", self, self._hudBlur )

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
    self:SyncWrap()

    local roomX = self:GetSwellRoom()
    local padding = self:GetTextPadding()
    local shake = self:Style():Scaled( JITTER ) * self._loudness
    local right = w - roomX - padding * 2 + math.Rand( -shake, shake )
    local middle = h * 0.5 + math.Rand( -shake, shake )

    local pictureWide, pictureTall = pictureSize( self )
    if pictureWide > 0 then
        local left = right - pictureWide
        local top = middle - pictureTall * 0.5

        if IsValid( self._avatar ) then
            paintAvatar( self, left, top, pictureWide, math.floor( 255 * self:GetFade() ) )

        else
            -- grows about its centre, over whatever's beside it, the words keep still
            local grow = 1
            if self._iconThrob then
                grow = 1 + THROB_SIZE * ( 0.5 + 0.5 * math.sin( RealTime() * THROB_RATE * math.pi * 2 ) )

            end

            local wide, tall = pictureWide * grow, pictureTall * grow
            self._icon:Draw( right - pictureWide * 0.5 - wide * 0.5, middle - tall * 0.5, wide, tall, contentColor )

        end

        right = left - padding

    end

    local y = middle - wordsHeight( self ) * 0.5
    if hasText( self ) then
        draw.SimpleText( self._text, self:GetResolvedFont(), right, y, contentColor, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP )
        y = y + textHeight( self )

    end

    local font = descriptionFont( self )
    local lineTall = draw.GetFontHeight( font )
    for _, line in ipairs( self._descriptionLines ) do
        draw.SimpleText( line, font, right, y, contentColor, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP )
        y = y + lineTall

    end
end

vgui.Register( "glee_voicebox", PANEL, "glee_hudbox" )
