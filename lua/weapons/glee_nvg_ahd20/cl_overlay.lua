-- The audio goggles' overlay, included by cl_init.lua.
-- a screen stuck to the wearer's face: a square on every sound heard, a box round it, and how far off it was.
-- under all of that, the ground map the survey has built. the settings sit along the bottom.
-- drawn from DrawGleeVision in cl_init.lua, inside the goggles' own picture and before the vignette

local haptic = SWEP.Haptic
local contacts = haptic.contacts
local retiredFade = haptic.retiredFade
local radarRunning = haptic.radarRunning


-- How much of the way to close this frame, to follow something at perSecond whatever the framerate
local function followShare( perSecond )
    return 1 - math.exp( -perSecond * FrameTime() )

end


local style = terminator_Extras.glee_Style( "hl2" )

-- all of it is the style's text colour
-- how faint each part is lives here, as a share of the role's own alpha, so a style's palette carries over whole
local deviceRole = "text"

-- two strengths for the whole overlay: the squares, and everything else
-- the squares are fainter, where they overlap they add up, and a crowd of them outshone the box
local hudAlpha = 0.6 -- the boxes and the text
local squareAlpha = 0.18 -- a sound's square

-- every size here is in 1080p pixels, times the style's scale, but the squares', which are in grid cells

-- n pixels, rounded to whole ones, never under one
local function wholePixels( n )
    return math.max( 1, math.Round( n ) )

end


-- Where things land on screen ------------------------------------------------
-- everything is local to the eyes, and the screen is stuck to them, so a direction goes straight onto it
-- never out into the world and back with ToScreen, floats at map coordinates come back a hundredth of a pixel off
-- whenever you move, and that's enough to flip which pixel the text rounds to, it jiggled

-- filled every frame by setView, and read by cl_ground.lua for the map's own marks
local screen = { midX = 0, midY = 0, focal = 1, w = 0, h = 0 }

local function setView()
    local view = render.GetViewSetup()

    screen.midX = view.x + view.width * 0.5
    screen.midY = view.y + view.height * 0.5
    screen.focal = view.width * 0.5 / math.tan( math.rad( view.fov * 0.5 ) )
    screen.w, screen.h = ScrW(), ScrH()

end

-- a direction local to the eyes, as three numbers, to where it lands on screen. nil if it's behind
-- off screen ones still project, and a line that stops at the edge reads as a gap
local function projectDirection( ahead, leftward, upward )
    if ahead <= 0.01 then return end

    return screen.midX - screen.focal * leftward / ahead, screen.midY - screen.focal * upward / ahead

end

-- the same, for a unit direction in the eyes' own axes
local function faceToScreen( localDir )
    return projectDirection( localDir:Unpack() )

end

-- the squares are sized in lens cells: a fixed grid across the front 90 degrees, so they keep their
-- proportions whatever the view's own fov is
local cellsAcrossFront = 32
local lensCell = 2 / cellsAcrossFront
local cellPx = 1
local cellProbe = Vector()

local function measureCell( centerX, centerY )
    cellProbe:SetUnpacked( 1, lensCell, 0 )
    local x, y = faceToScreen( cellProbe )
    cellPx = math.sqrt( ( x - centerX ) ^ 2 + ( y - centerY ) ^ 2 )

end

-- n cells across, in whole pixels, never under one
local function cellsToPx( cells )
    return wholePixels( cells * cellPx )

end


-- The contacts ---------------------------------------------------------------
-- a square exactly where the sound was heard, and a box round it. sound goes through walls, so the box is
-- brackets, always: it got here through whatever was in the way. the square is the place itself.

local boxPad = 5 -- round the square, each side
local boxLine = 2
local bracketShare = 0.3 -- of the box's shorter side, how long each bracket's arm is
local bracketMax = 14
-- per second, how quickly the box follows its square
-- high enough that a box stays on its world point while the wearer walks and turns, low enough that a
-- sound that lands a step away glides there instead of flickering
local boxEase = 30
local hitSize = 0.25 -- in grid cells, across the square

-- newly caught, the box is knocked once and settles
-- once per catch, never per sound. a box flickering with every footstep is a photosensitivity risk
local catchKick = 4
local catchDecay = 10 -- per second

-- the box's corners, each an arm along the top or bottom and one down the side
local function drawBrackets( x, y, w, h, line, arm )
    local right, bottom = x + w - line, y + h - line

    surface.DrawRect( x, y, arm, line )
    surface.DrawRect( x, y, line, arm )
    surface.DrawRect( x + w - arm, y, arm, line )
    surface.DrawRect( right, y, line, arm )
    surface.DrawRect( x, bottom, arm, line )
    surface.DrawRect( x, y + h - arm, line, arm )
    surface.DrawRect( x + w - arm, bottom, arm, line )
    surface.DrawRect( right, y + h - arm, line, arm )

end

-- how far the catch kick throws the box right now, a fresh way on each catch
local function catchKickOffset( contact, scale )
    if contact.kickedAt ~= contact.beepedAt then
        contact.kickedAt = contact.beepedAt
        local way = math.Rand( 0, math.pi * 2 )
        contact.kickX, contact.kickY = math.cos( way ), math.sin( way )

    end

    local kick = catchKick * scale * math.exp( -( CurTime() - contact.beepedAt ) * catchDecay )
    return contact.kickX * kick, contact.kickY * kick

end

-- scratch, the last contact's bearing, so it isn't made new for every one
local drawnDir = Vector()

local function drawContact( contact, scale )
    local fade, live = retiredFade( contact )
    if fade <= 0 then return end

    local color = style:Color( deviceRole )

    -- projected from where the sound was heard, every frame, so walking or turning carries the square
    -- across the screen with the world instead of leaving it stuck where it first appeared
    local distance = haptic.lensOf( contact.pos, drawnDir )
    contact.drawnDistance = distance -- for its label, see drawDistances

    local x, y
    if live and distance then x, y = faceToScreen( drawnDir ) end

    -- not drawn last frame, the ears were off or it was off screen, so it snaps rather than glides in from stale
    local frame = FrameNumber()
    local drawnLastFrame = contact.boxFrame == frame - 1

    local size = cellsToPx( hitSize * ( contact.size or 1 ) )
    local half = size * 0.5

    if x then
        surface.SetDrawColor( color.r, color.g, color.b, color.a * squareAlpha * fade )
        surface.DrawRect( math.floor( x - half ), math.floor( y - half ), size, size )

        if drawnLastFrame and contact.drawnX then
            local share = followShare( boxEase )
            contact.drawnX = Lerp( share, contact.drawnX, x )
            contact.drawnY = Lerp( share, contact.drawnY, y )

        else
            contact.drawnX, contact.drawnY = x, y

        end

    elseif not contact.drawnX or not drawnLastFrame then
        return

    end

    contact.boxFrame = frame

    local kickX, kickY = catchKickOffset( contact, scale )
    local midX, midY = contact.drawnX + kickX, contact.drawnY + kickY

    -- each edge rounded on its own, so a gliding box slides whole instead of its far edges twitching
    local reach = half + boxPad * scale
    local x0 = math.Round( midX - reach )
    local y0 = math.Round( midY - reach )
    local w = math.Round( midX + reach ) - x0
    local h = math.Round( midY + reach ) - y0
    local line = wholePixels( boxLine * scale )
    local arm = math.max( line, math.floor( math.min( bracketMax * scale, math.min( w, h ) * bracketShare ) ) )

    surface.SetDrawColor( color.r, color.g, color.b, color.a * hudAlpha * fade )
    drawBrackets( x0, y0, w, h, line, arm )

    -- for its distance, see drawDistances
    -- the drawn box's middle, so the label moves with it
    contact.boxCenterX, contact.boxCenterY, contact.boxFade = x0 + w * 0.5, y0 + h * 0.5, fade
    contact.boxBottom = y0 + h

end

local function drawContacts( scale )
    for _, contact in pairs( contacts ) do
        drawContact( contact, scale )

    end
end


-- The text -------------------------------------------------------------------
-- the settings along the bottom, and how far off each sound was under its box
-- the settings and the distances, same colour, same faintness, no shadow
-- side by side, a line along the bottom

local textFont = "small"
local textGap = 12 -- off the screen's edge
local textSeparator = "     "
local textColor = Color( 0, 0, 0 ) -- scratch, the role's colour is copied in each time

-- the row's pieces, measured, kept and written over
local pieceW, pieceH = {}, {}

-- pieces[1] to pieces[count], the whole row's width and height
local function measureRow( pieces, count, stacked )
    local totalW, totalH = 0, 0
    for i = 1, count do
        local w, h = style:Measure( pieces[i], textFont )
        pieceW[i], pieceH[i] = w, h
        if stacked then
            totalW, totalH = math.max( totalW, w ), totalH + h

        else
            totalW, totalH = totalW + w, math.max( totalH, h )

        end
    end

    if not stacked and count > 1 then
        totalW = totalW + style:Measure( textSeparator, textFont ) * ( count - 1 )

    end
    return totalW, totalH

end

-- the row measureRow just measured, centred on x, top at y
-- alphas[i] is each piece's share of the faintness, nil for all of it
-- each piece's left edge goes in startX[i], its bottom right corner in endX[i], endY[i]
local startX, endX, endY = {}, {}, {}

local function drawRow( pieces, count, stacked, totalW, x, y, alphas )
    local color = style:Color( deviceRole )
    local font = style:Font( textFont )
    local gap = not stacked and style:Measure( textSeparator, textFont ) or 0
    -- text only lands on whole pixels, so it's snapped here, before the ends are kept
    -- left to draw.SimpleText, it rounds its own way, and the lines off the ends jiggle against it
    local left = math.Round( x - totalW * 0.5 )
    y = math.Round( y )

    for i = 1, count do
        local w, h = pieceW[i], pieceH[i]
        local pieceX = stacked and math.Round( x - w * 0.5 ) or left

        textColor:SetUnpacked( color.r, color.g, color.b, color.a * hudAlpha * ( alphas and alphas[i] or 1 ) )
        draw.SimpleText( pieces[i], font, pieceX, y, textColor )
        startX[i], endX[i], endY[i] = pieceX, pieceX + w, y + h

        if stacked then
            y = y + h

        else
            left = left + w + gap

        end
    end
end


-- The settings ---------------------------------------------------------------
-- along the bottom, the wheel's settings with their names in full

local earsOff = { "EARS: OFF" }

-- centred on x, along the bottom of the screen
local function drawReadout( pieces, x, scale )
    local totalW, totalH = measureRow( pieces, #pieces, false )
    local y = ScrH() - totalH - textGap * scale
    drawRow( pieces, #pieces, false, totalW, x, y )

end


-- The distances --------------------------------------------------------------
-- under each box, how far off its sound was, in units. the loud sound that was heard from across the map
-- reads its number, so the two together say where it was: this bearing, this far

local distanceGap = 4 -- under the box, in 1080p pixels

local function drawDistances( scale )
    local frame = FrameNumber()
    local color = style:Color( deviceRole )
    local font = style:Font( textFont )

    for _, contact in pairs( contacts ) do
        local distance = contact.drawnDistance or contact.distance
        if contact.boxFrame == frame and distance then
            local label = math.floor( distance ) .. "u"
            local w = style:Measure( label, textFont )
            -- text only lands on whole pixels, snapped the same way drawRow does it
            local x = math.Round( contact.boxCenterX - w * 0.5 )
            local y = math.Round( contact.boxBottom + distanceGap * scale )

            textColor:SetUnpacked( color.r, color.g, color.b, color.a * hudAlpha * contact.boxFade )
            draw.SimpleText( label, font, x, y, textColor )

        end
    end
end


-- Drawing it all -------------------------------------------------------------

-- every frame they're down. flipped down with the ears off, only says so, where the settings would be
local function drawOverlay( wep, wearer )
    if not wep:IsGleeSeeing( wearer ) then return end

    setView()

    local scale = style:ScaledExact( 1 )

    -- straight ahead: the reference every square's size is measured against
    local axisX, axisY = projectDirection( 1, 0, 0 )
    measureCell( axisX, axisY )

    -- the floor of the picture, so it goes under everything else
    if wep:GetGroundBlips() then haptic.drawGround( scale ) end

    if not radarRunning( wep, wearer ) then
        drawReadout( earsOff, axisX, scale )
        return

    end

    drawContacts( scale )
    drawDistances( scale )

end


-- What the other files use --------------------------------------------------

haptic.drawOverlay = drawOverlay
haptic.screen = screen
