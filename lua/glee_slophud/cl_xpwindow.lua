
-- The Windows XP error window the Slop HUD bargain's popups come in
-- one of slop's own images in it, with a red cross beside it, and an X that does something
--
-- The window's colours, gradients and the shape of its caption buttons are from
-- Windows XP Classic UI & HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3816955790
-- which draws the look in code, lua/skins/windows_xp.lua
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447

local titleFont = "glee_slop_xp_title"
surface.CreateFont( titleFont, {
    font = "Tahoma",
    size = 13,
    weight = 700,
    antialias = true,
    extended = true,
} )

local colors = {
    frameOuter = Color( 0, 25, 100 ),
    frameBlue = Color( 0, 68, 204 ),
    body = Color( 236, 233, 216 ),
    bevelLight = Color( 255, 255, 255, 230 ),
    bevelShadow = Color( 172, 168, 153 ),
    titleTopBright = Color( 68, 152, 255 ),
    titleInnerHighlight = Color( 58, 130, 255, 180 ),
    titleBottomLine = Color( 0, 30, 110 ),
    titleShadow = Color( 10, 24, 80, 180 ),
    white = Color( 255, 255, 255 ),
    closeBorder = Color( 255, 255, 255, 235 ),
    closeOuterShadow = Color( 95, 15, 15, 220 ),
    closeTopGlint = Color( 255, 185, 175, 210 ),
    closeDown = Color( 176, 38, 38 ),
    dropShadow = Color( 0, 0, 0, 75 ),
}

local function buildGradient( from, to, steps )
    local gradient = {}
    for i = 1, steps do
        local t = ( i - 1 ) / math.max( steps - 1, 1 )
        gradient[i] = Color(
            math.floor( from.r + ( to.r - from.r ) * t + 0.5 ),
            math.floor( from.g + ( to.g - from.g ) * t + 0.5 ),
            math.floor( from.b + ( to.b - from.b ) * t + 0.5 )
        )

    end

    return gradient

end

local gradients = {
    title = buildGradient( Color( 0, 85, 234 ), Color( 0, 45, 150 ), 12 ),
    close = buildGradient( Color( 242, 120, 106 ), Color( 224, 67, 67 ), 6 ),
    closeHover = buildGradient( Color( 255, 145, 132 ), Color( 244, 96, 96 ), 6 ),
}

local function drawGradient( x, y, w, h, gradient )
    local steps = #gradient
    local stepH = h / steps
    for i = 1, steps do
        local top = y + math.floor( ( i - 1 ) * stepH )
        local bottom = i == steps and ( y + h ) or ( y + math.floor( i * stepH ) )
        surface.SetDrawColor( gradient[i] )
        surface.DrawRect( x, top, w, bottom - top )

    end
end

local titleHeight = 26
local border = 3
local title = "Windows XP — Critical Error" -- the other addon's own title for it
local closeSize = 21
local iconSize = 32
local iconGap = 12

-- the error icon, from Windows XP Materials, https://steamcommunity.com/sharedfiles/filedetails/?id=1810918776
local errorIconMat = Material( "hunters_glee/slop/xp/error_icon.png", "smooth" )

local function drawErrorIcon( x, y, size )
    surface.SetDrawColor( 255, 255, 255 )
    surface.SetMaterial( errorIconMat )
    surface.DrawTexturedRect( x, y, size, size )

end

-- the red caption button, hovered or pressed
local function drawCloseButton( button, w, h )
    local bw = math.Clamp( w - 1, 15, 21 )
    local bh = math.Clamp( h - 2, 15, 19 )
    local bx = math.floor( ( w - bw ) * 0.5 )
    local by = math.floor( ( h - bh ) * 0.5 )
    local down = button:IsDown()
    local offset = down and 1 or 0

    draw.RoundedBox( 3, bx, by, bw, bh, colors.closeOuterShadow )
    draw.RoundedBox( 3, bx, by, bw - 1, bh - 1, colors.closeBorder )

    if down then
        draw.RoundedBox( 2, bx + 1, by + 1, bw - 3, bh - 3, colors.closeDown )

    else
        drawGradient( bx + 1, by + 1, bw - 3, bh - 3, button:IsHovered() and gradients.closeHover or gradients.close )
        surface.SetDrawColor( colors.closeTopGlint )
        surface.DrawLine( bx + 2, by + 1, bx + bw - 4, by + 1 )

    end

    local cx = math.floor( bx + bw * 0.5 ) + offset
    local cy = math.floor( by + bh * 0.5 ) + offset
    local r = 4
    surface.SetDrawColor( colors.white )
    surface.DrawLine( cx - r, cy - r, cx + r, cy + r )
    surface.DrawLine( cx - r + 1, cy - r, cx + r, cy + r - 1 )
    surface.DrawLine( cx - r, cy - r + 1, cx + r - 1, cy + r )
    surface.DrawLine( cx + r, cy - r, cx - r, cy + r )
    surface.DrawLine( cx + r - 1, cy - r, cx - r, cy + r - 1 )
    surface.DrawLine( cx + r, cy - r + 1, cx - r + 1, cy + r )

end

local function paintFrame( _, w, h )
    surface.SetDrawColor( colors.dropShadow )
    surface.DrawRect( 2, 2, w, h )

    draw.RoundedBoxEx( 6, 0, 0, w, titleHeight, colors.frameOuter, true, true, false, false )
    surface.SetDrawColor( colors.frameOuter )
    surface.DrawRect( 0, titleHeight, w, h - titleHeight )
    surface.SetDrawColor( colors.frameBlue )
    surface.DrawRect( 1, titleHeight, w - 2, h - titleHeight - 1 )

    surface.SetDrawColor( colors.body )
    surface.DrawRect( border, titleHeight, w - border * 2, h - titleHeight - border )
    surface.SetDrawColor( colors.bevelLight )
    surface.DrawLine( border, titleHeight, w - border - 1, titleHeight )
    surface.DrawLine( border, titleHeight, border, h - border - 1 )
    surface.SetDrawColor( colors.bevelShadow )
    surface.DrawLine( border, h - border - 1, w - border - 1, h - border - 1 )
    surface.DrawLine( w - border - 1, titleHeight, w - border - 1, h - border - 1 )

    drawGradient( 2, 2, w - 4, titleHeight - 2, gradients.title )
    surface.SetDrawColor( colors.titleTopBright )
    surface.DrawLine( 4, 2, w - 5, 2 )
    surface.SetDrawColor( colors.titleInnerHighlight )
    surface.DrawLine( 3, 3, w - 4, 3 )
    surface.SetDrawColor( colors.titleBottomLine )
    surface.DrawLine( 1, titleHeight - 1, w - 2, titleHeight - 1 )

    drawErrorIcon( 6, 5, 16 )

    draw.SimpleText( title, titleFont, 27, 13, colors.titleShadow, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER )
    draw.SimpleText( title, titleFont, 26, 12, colors.white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER )

end

-- fields:
--   material: the image in the window
--   picWidth, picHeight: how big to draw it, in pixels
--   onClose: function( frame ), what the X does, it has to close the frame itself
-- returns the frame, sized, and not placed
return function( fields )
    local picW = fields.picWidth
    local picH = fields.picHeight

    local frame = vgui.Create( "glee_frame" )
    terminator_Extras.glee_SetPanelStyle( frame, "slop" )
    frame.Paint = paintFrame
    frame:DockPadding( border, titleHeight, border, border )

    local pic = vgui.Create( "DPanel", frame )
    local bodyW = iconSize + iconGap * 3 + picW
    pic:SetSize( bodyW, math.max( picH, iconSize ) + iconGap * 2 )
    pic:Dock( TOP )
    pic.GetContentWidth = function() return bodyW end
    pic.Paint = function( _, _w, h )
        drawErrorIcon( iconGap, iconGap, iconSize )

        surface.SetDrawColor( 255, 255, 255 )
        surface.SetMaterial( fields.material )
        surface.DrawTexturedRect( iconSize + iconGap * 2, ( h - picH ) / 2, picW, picH )

    end

    -- the one X, in the title bar
    local titleClose = vgui.Create( "DButton", frame )
    titleClose:SetText( "" )
    titleClose:SetSize( closeSize, closeSize )
    titleClose.Paint = drawCloseButton
    function titleClose:DoClick()
        fields.onClose( frame )

    end

    local frameLayout = frame.PerformLayout
    frame.PerformLayout = function( self, w, h )
        if frameLayout then frameLayout( self, w, h ) end
        titleClose:SetPos( w - border - closeSize - 2, 3 )

    end

    frame:SizeToContents()
    return frame

end
