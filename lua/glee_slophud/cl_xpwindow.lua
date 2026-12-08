
-- The Windows XP error window the Slop HUD bargain's popups come in
-- one of slop's own images in it, with a red cross beside it, and an X that does something
-- it can have buttons under the picture, and a progress bar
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

local bodyFont = "glee_slop_xp_body"
surface.CreateFont( bodyFont, {
    font = "Tahoma",
    size = 13,
    weight = 400,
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
    black = Color( 0, 0, 0 ),
    buttonBorder = Color( 0, 60, 116 ),
    buttonHoverBorder = Color( 250, 198, 89 ),
    buttonDown = Color( 203, 199, 184 ),
    progressBlock = Color( 54, 199, 35 ),
    detailText = Color( 90, 88, 76 ),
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
    button = buildGradient( Color( 255, 255, 255 ), Color( 214, 210, 197 ), 6 ),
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
local buttonHeight = 23
local buttonPadding = 16 -- either side of a button's text
local buttonGap = 8
local progressHeight = 18
local progressBlockWidth = 8
local progressBlockGap = 2
local detailHeight = 14 + iconGap
local textRoom = 40 -- beside the icon, past the text as it was when the window opened, for it to grow into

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

-- the XP push button
local function drawButton( button, w, h )
    local down = button:IsDown()

    draw.RoundedBox( 3, 0, 0, w, h, colors.buttonBorder )
    if button:IsHovered() or down then
        draw.RoundedBox( 2, 1, 1, w - 2, h - 2, colors.buttonHoverBorder )

    end

    if down then
        draw.RoundedBox( 2, 2, 2, w - 4, h - 4, colors.buttonDown )

    else
        drawGradient( 2, 2, w - 4, h - 4, gradients.button )

    end

    draw.SimpleText( button.xpText, bodyFont, w / 2 + ( down and 1 or 0 ), h / 2 + ( down and 1 or 0 ), colors.black, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER )

end

local function paintFrame( _, w, h, windowTitle )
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

    draw.SimpleText( windowTitle, titleFont, 27, 13, colors.titleShadow, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER )
    draw.SimpleText( windowTitle, titleFont, 26, 12, colors.white, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER )

end

-- fields:
--   material, picWidth, picHeight: the image in the window and how big to draw it, in pixels
--   text: optional, a string or a function returning one, what it says beside the icon when there's no image
--   textSamples: optional, every string text could be, the window is as wide as the widest, instead of the text it opens with
--   title: optional, a string or a function returning one, the title bar's text, "Windows XP — Critical Error" if you leave it out
--   titleSamples: optional, every string title could be, same as textSamples
--   progress: optional, a function returning 0 to 1, it's asked every frame, draws a bar under the rest
--   detail: optional, a function returning a smaller line of text, under the bar. Needs progress
--   detailSamples: optional, every string detail could be, same as textSamples
--   buttons: optional, a list of { text, onClick = function( frame ) }, in a row under the rest
--   onClose: function( frame ), what the X does, it has to close the frame itself
-- returns the frame, sized, and not placed
return function( fields )
    local picW = fields.picWidth or 0
    local picH = fields.picHeight or 0

    local function currentText()
        if isfunction( fields.text ) then return fields.text() end

        return fields.text or ""

    end

    local function currentTitle()
        if isfunction( fields.title ) then return fields.title() end

        return fields.title or title

    end

    -- the widest of the strings, in the font that's set
    local function widest( samples )
        local most = 0
        for _, sample in ipairs( samples ) do
            local width = surface.GetTextSize( sample )
            most = math.max( most, width )

        end

        return most

    end

    surface.SetFont( bodyFont )

    if not fields.material then
        picW = widest( fields.textSamples or { currentText() } ) + textRoom
        picH = iconSize

    end

    local detailW = fields.detail and widest( fields.detailSamples or { fields.detail() } ) + iconGap * 2 or 0

    -- the buttons set the least it can be
    local buttonWidths = {}
    local buttonsW = 0
    for i, def in ipairs( fields.buttons or {} ) do
        buttonWidths[i] = surface.GetTextSize( def.text ) + buttonPadding * 2
        buttonsW = buttonsW + buttonWidths[i] + ( i > 1 and buttonGap or 0 )

    end

    -- the title has the little icon before it, and the X after
    surface.SetFont( titleFont )
    local titleW = widest( fields.titleSamples or { currentTitle() } ) + 27 + closeSize + border * 2 + iconGap

    local bodyW = math.max( iconSize + iconGap * 3 + picW, buttonsW + iconGap * 2, detailW, titleW )

    local frame = vgui.Create( "glee_frame" )
    terminator_Extras.glee_SetPanelStyle( frame, "slop" )
    frame.Paint = function( self, w, h ) paintFrame( self, w, h, currentTitle() ) end
    frame:DockPadding( border, titleHeight, border, border )

    -- a panel stacked under the last, as wide as the window
    local function addRow( height, paint )
        local row = vgui.Create( "DPanel", frame )
        row:SetSize( bodyW, height )
        row:Dock( TOP )
        row.GetContentWidth = function() return bodyW end
        row.Paint = paint or function() end

        return row

    end

    addRow( math.max( picH, iconSize ) + iconGap * 2, function( _, _w, h )
        drawErrorIcon( iconGap, iconGap, iconSize )

        local contentX = iconSize + iconGap * 2
        if fields.material then
            surface.SetDrawColor( 255, 255, 255 )
            surface.SetMaterial( fields.material )
            surface.DrawTexturedRect( contentX, ( h - picH ) / 2, picW, picH )

        else
            draw.SimpleText( currentText(), bodyFont, contentX, h / 2, colors.black, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER )

        end
    end )

    if fields.progress then
        addRow( progressHeight + iconGap, function( _, w )
            local x = iconGap
            local barW = w - iconGap * 2

            surface.SetDrawColor( colors.bevelShadow )
            surface.DrawOutlinedRect( x, 0, barW, progressHeight )
            surface.SetDrawColor( colors.white )
            surface.DrawRect( x + 1, 1, barW - 2, progressHeight - 2 )

            local blockStep = progressBlockWidth + progressBlockGap
            local blocks = math.floor( ( barW - 4 ) / blockStep )
            local filled = math.floor( math.Clamp( fields.progress(), 0, 1 ) * blocks )

            surface.SetDrawColor( colors.progressBlock )
            for block = 0, filled - 1 do
                surface.DrawRect( x + 2 + block * blockStep, 3, progressBlockWidth, progressHeight - 6 )

            end
        end )
    end

    if fields.detail then
        addRow( detailHeight, function()
            draw.SimpleText( fields.detail(), bodyFont, iconGap, 0, colors.detailText, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP )

        end )
    end

    if fields.buttons then
        local row = addRow( buttonHeight + iconGap )

        local x = ( bodyW - buttonsW ) / 2
        for i, def in ipairs( fields.buttons ) do
            local button = vgui.Create( "DButton", row )
            button:SetText( "" )
            button.xpText = def.text
            button:SetSize( buttonWidths[i], buttonHeight )
            button:SetPos( x, 0 )
            button.Paint = drawButton
            function button:DoClick()
                def.onClick( frame )

            end

            x = x + buttonWidths[i] + buttonGap

        end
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
