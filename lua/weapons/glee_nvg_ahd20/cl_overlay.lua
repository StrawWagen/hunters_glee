-- The audio goggles' overlay, included by cl_init.lua.
-- a screen stuck to the wearer's face: a square on every sound heard, a box round it, and how far off it was.
-- under all of that, the ground map the survey has built, and the wheel can trade the whole picture for that
-- map alone, seen from above.
-- drawn from DrawGleeVision in cl_init.lua, inside the goggles' own picture and before the vignette

local haptic = SWEP.Haptic
local contacts = haptic.contacts
local retiredFade = haptic.retiredFade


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


-- The display pass ----------------------------------------------------------
-- the lens is a display, not a window: what was gathered in the world is stamped onto the screen once, at
-- the pixels it first landed on, and kept there while it lives. moving the wearer or the view does not drag
-- a blip around the lens, so a marker stays put instead of sliding with the camera.

local displayEvery = 0.1 -- seconds between passes
local displayAt = 0
local drawnDir = Vector() -- scratch, a contact's bearing

local function refreshContacts()
    for _, contact in pairs( contacts ) do
        -- only a blip that has never landed is projected; once stamped it keeps its pixels
        if not contact.stamped then
            local distance = haptic.lensOf( contact.pos, drawnDir )

            if distance then
                local x, y = faceToScreen( drawnDir )
                if x then
                    contact.displayX, contact.displayY = x, y
                    contact.stamped = true

                end
            end
        end
    end
end


-- The contacts ---------------------------------------------------------------
-- a square exactly where the sound was heard, and a box round it. sound goes through walls, so the box is
-- brackets, always: it got here through whatever was in the way. the square is the place itself.

local boxPad = 5 -- round the square, each side
local boxLine = 2
local bracketShare = 0.3 -- of the box's shorter side, how long each bracket's arm is
local bracketMax = 14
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

local function drawContact( contact, scale, screenW, screenH )
    local fade = retiredFade( contact )
    if fade <= 0 then return end

    -- where the last pass put it; one the pass missed is not drawn
    local x, y = contact.displayX, contact.displayY
    if not x then return end

    local color = style:Color( deviceRole )

    local size = cellsToPx( hitSize * ( contact.size or 1 ) )
    local half = size * 0.5

    local kickX, kickY = catchKickOffset( contact, scale )
    local midX, midY = x + kickX, y + kickY

    -- an off screen box isn't drawn: it's nine rects every frame for pixels nobody can see, and with a crowd
    -- of sounds that's enough unrendered weight to stutter the frame. the square sits at x, not midX, so it
    -- is tested on its own too
    local reach = half + boxPad * scale + 1 -- +1: the box's corners round to whole pixels one either way
    local boxOff = midX + reach < 0 or midX - reach > screenW or midY + reach < 0 or midY - reach > screenH
    local squareOff = x + half < 0 or x - half > screenW or y + half < 0 or y - half > screenH
    if boxOff and squareOff then return end

    surface.SetDrawColor( color.r, color.g, color.b, color.a * squareAlpha * fade )
    surface.DrawRect( math.floor( x - half ), math.floor( y - half ), size, size )

    contact.shownFrame = FrameNumber()

    -- each edge rounded on its own, so the box lands whole on its pixels instead of its far edges twitching
    local x0 = math.Round( midX - reach )
    local y0 = math.Round( midY - reach )
    local w = math.Round( midX + reach ) - x0
    local h = math.Round( midY + reach ) - y0
    local line = wholePixels( boxLine * scale )
    local arm = math.max( line, math.floor( math.min( bracketMax * scale, math.min( w, h ) * bracketShare ) ) )

    surface.SetDrawColor( color.r, color.g, color.b, color.a * hudAlpha * fade )
    drawBrackets( x0, y0, w, h, line, arm )

end

local function drawContacts( scale )
    local screenW, screenH = ScrW(), ScrH()

    for _, contact in pairs( contacts ) do
        drawContact( contact, scale, screenW, screenH )

    end
end


-- The contacts from above ----------------------------------------------------
-- the same sound blips on the Top Down plan: a sound is a place in the world, so it is put back through the
-- plan's own floor axes and rides with the map as the wearer turns, instead of staying put on the screen as
-- the lens' stamps do. same square and brackets, sized from the sound's own size so a blast out-reads a step

-- the same square as on the lens, measured in lens cells, so a loud sound reads as big on the plan as it does
-- in front of the wearer
local function drawTopDownContacts( scale )
    local screenW, screenH = ScrW(), ScrH()
    local color = style:Color( deviceRole )
    local margin = 64

    for _, contact in pairs( contacts ) do
        local fade = retiredFade( contact )
        if fade > 0 then
            local x, y = haptic.mapOnPlan( contact.pos )
            local size = cellsToPx( hitSize * ( contact.size or 1 ) )
            local half = size * 0.5
            local reach = half + boxPad * scale + 1

            if x + reach >= -margin and x - reach <= screenW + margin
                and y + reach >= -margin and y - reach <= screenH + margin then
                surface.SetDrawColor( color.r, color.g, color.b, color.a * 0.75 * fade )
                surface.DrawRect( math.floor( x - half ), math.floor( y - half ), size, size )

                local x0 = math.Round( x - reach )
                local y0 = math.Round( y - reach )
                local w = math.Round( x + reach ) - x0
                local h = math.Round( y + reach ) - y0
                local line = wholePixels( boxLine * scale )
                local arm = math.max( line, math.floor( math.min( bracketMax * scale, math.min( w, h ) * bracketShare ) ) )

                surface.SetDrawColor( color.r, color.g, color.b, color.a * hudAlpha * fade )
                drawBrackets( x0, y0, w, h, line, arm )

            end
        end
    end
end


-- Top Down -------------------------------------------------------------------
-- the wheel's switch: the survey's dots and nothing else, on black, seen from straight above and turned with
-- the wearer. any key pressed while it's up puts it away, except the ones that move them, so the plan can be
-- read while walking: the client asks the server to clear the switch, and stops drawing at once, so the way
-- out doesn't wait on the round trip.

local topArmTime = 0.3 -- seconds after it comes up before a key counts, so a press at the pick can't close it
local topArmedAt = 0
local topDismissed = false

-- true while the map should be drawn. also where the arm and dismiss state move on
local function topDownShowing( wep )
    if not wep:GetTopDown() then
        -- cleared by the wheel or by us, so the next time it comes up starts fresh
        topDismissed = false
        topArmedAt = 0
        return false

    end

    if topDismissed then return false end

    if topArmedAt == 0 then topArmedAt = CurTime() + topArmTime end
    return true

end

-- the keys that move the wearer: walking while the plan is up leaves it up. KeyPress hands over the engine's
-- IN_ buttons rather than key codes - this is how the gamemode reads its own movement keys - so those come
-- first, the codes after them for anything that reports those instead, and the binds catch a remapped
-- keyboard. a key coming back up counts as one of them too: letting go of w is still walking, and the engine
-- sends that as -forward, not as a new press
local movingBinds = {
    [ "+forward" ] = true,
    [ "+back" ] = true,
    [ "+moveleft" ] = true,
    [ "+moveright" ] = true,
    [ "+speed" ] = true, -- shift
    [ "+walk" ] = true, -- the same slow walk under its own name
    [ "+duck" ] = true, -- crouch, ctrl or wherever else it was put
    [ "+jump" ] = true, -- space: hopping in place while reading the plan is still standing on it
}

local movingKeys = {
    [ IN_FORWARD ] = true,
    [ IN_BACK ] = true,
    [ IN_MOVELEFT ] = true,
    [ IN_MOVERIGHT ] = true,
    [ IN_JUMP ] = true, -- space: hopping in place while reading the plan is still standing on it
    [ IN_DUCK ] = true, -- crouch, ctrl or wherever else it was put
    [ IN_SPEED ] = true, -- shift
    [ IN_WALK ] = true, -- the same slow walk under its own name

    -- and the key codes themselves, for anything that hands those over instead
    [ KEY_W ] = true,
    [ KEY_A ] = true,
    [ KEY_S ] = true,
    [ KEY_D ] = true,
    [ KEY_SPACE ] = true,
    [ KEY_LSHIFT ] = true,
    [ KEY_RSHIFT ] = true,
    [ KEY_LCONTROL ] = true,
    [ KEY_RCONTROL ] = true,
    [ KEY_C ] = true, -- crouch, for players who put it there
}

-- the names those keys can also come back as, for a layout whose codes are not the ones above
local movingNames = {
    w = true, a = true, s = true, d = true,
    space = true, shift = true, ctrl = true, control = true,
    lshift = true, rshift = true, lctrl = true, rctrl = true,
}

-- a raw key is one of them if it's a code above, its name is, or whatever key one of the moving binds sits on
local function movingKey( key )
    if movingKeys[key] then return true end

    local name = input.GetKeyName( key )
    if not name then return false end
    name = string.lower( name )
    if movingNames[name] then return true end

    for bind in pairs( movingBinds ) do
        local bound = input.LookupBinding( bind, true )
        if bound and string.lower( bound ) == name then return true end

    end

    return false

end

-- what the wearer is holding down this instant, whatever the key event claimed: while a move is down the plan
-- stays up, so a key that slipped past the lists above still can't close it
local function movementHeld( ply )
    return ply:KeyDown( IN_FORWARD ) or ply:KeyDown( IN_BACK )
        or ply:KeyDown( IN_MOVELEFT ) or ply:KeyDown( IN_MOVERIGHT )
        or ply:KeyDown( IN_JUMP ) or ply:KeyDown( IN_DUCK ) or ply:KeyDown( IN_SPEED )

end

-- a key, any key but those: a bound one or a raw one, keyboard or mouse, both hooks end up here
local function pressTopDownAway( ply, wep )
    if topDismissed or not IsValid( wep ) or not wep.GetTopDown then return end
    if not wep:GetTopDown() or not wep:IsGleeSeeing( ply ) then return end
    if CurTime() < topArmedAt then return end
    if movementHeld( ply ) then return end

    topDismissed = true
    net.Start( "glee_ahd20_topoff" )
        net.WriteEntity( wep )
    net.SendToServer()

end

hook.Add( "KeyPress", "glee_ahd20_topdown", function( ply, key )
    if ply ~= LocalPlayer() then return end
    if movingKey( key ) then return end

    pressTopDownAway( ply, ply:GetActiveWeapon() )

end )

hook.Add( "PlayerBindPress", "glee_ahd20_topdown", function( ply, bind, pressed )
    if not pressed or ply ~= LocalPlayer() then return end
    -- a command starting with - is a key coming back up, not going down: movement sends both, and only the
    -- press is a press
    if string.sub( bind, 1, 1 ) == "-" then return end
    if movingBinds[ bind ] then return end

    pressTopDownAway( ply, ply:GetActiveWeapon() )

end )


-- Drawing it all -------------------------------------------------------------

-- every frame they're down
local function drawOverlay( wep, wearer )
    if not wep:IsGleeSeeing( wearer ) then return end

    setView()

    -- the only place anything is read off the world: the lens and both maps hold their pixels
    local now = CurTime()
    -- a new plane set is projected at once rather than waiting for the pass: the covered dots are already
    -- gone with the commit, and leaving the planes to the next pass blinked them off for up to a tenth of a second
    if now >= displayAt or haptic.planesStale() then
        displayAt = now + displayEvery
        refreshContacts()
        haptic.sampleScreen()

    end

    local scale = style:ScaledExact( 1 )

    -- straight ahead: the reference every square's size is measured against
    local axisX, axisY = projectDirection( 1, 0, 0 )
    measureCell( axisX, axisY )

    -- the wheel's Top Down: the survey's dots from above, on black, with the sound blips over them
    if topDownShowing( wep ) then
        haptic.drawGroundTop( scale, wep:GleeFlipOffset() )
        drawTopDownContacts( scale )
        return

    end

    -- the floor of the picture, so it goes under everything else
    if wep:GetGroundBlips() then haptic.drawGround( scale ) end

    drawContacts( scale )

end


-- What the other files use --------------------------------------------------

haptic.drawOverlay = drawOverlay
haptic.screen = screen
