
-- The Slop HUD bargain's crosshair, the worst one you've ever seen
-- every minute or two it gets an update, and the patch notes are notifications
-- the longer you've had it the worse it gets, bigger, further off, in colours nobody should pick, shaking, sometimes gone
-- it grows copies of itself, each a whole other crosshair, doing its own thing
-- late in the bargain some of them take up the screen
-- the notes are the settings that changed, written the way counter strike's crosshair console commands are
-- and each change happens as its note shows up, so it gets worse as you read
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local minSecondsBetweenUpdates = 60
local maxSecondsBetweenUpdates = 120
local rampSeconds = 600 -- of having the bargain until it's as bad as it gets
local noteSeconds = 8
local secondsBetweenNotes = 0.4
local maxNotes = 8
local minChanges = 3 -- an update never changes fewer settings than this
local maxRollTries = 20

-- counter strike's own colours for cl_crosshaircolor 0 to 4, 5 is whatever cl_crosshaircolor_r, g and b say
local presetColors = {
    [0] = { 250, 50, 50 },
    [1] = { 50, 250, 50 },
    [2] = { 250, 250, 50 },
    [3] = { 50, 50, 250 },
    [4] = { 50, 250, 250 },
}
local customColor = 5

-- settings are fractions of the screen's height, so it's the same size on any screen

-- { at the start, when it's as bad as it gets }, one is picked between the low and the high
local ramps = {
    sizeLow = { 1 / 40, 1 / 16 }, -- how long the arms are
    sizeHigh = { 1 / 20, 1 / 6 },
    thicknessLow = { 1 / 200, 1 / 80 },
    thicknessHigh = { 1 / 40, 1 / 18 },
}

-- { least, most }
local ranges = {
    gap = { 0, 1 / 25 }, -- how far the arms are from the middle
    offset = { 0, 1 / 10 }, -- how far from where you're really aiming, each way
    sway = { 0, 1 / 30 }, -- how far it wanders around by itself
}

local maxJitter = 1 / 90 -- shaking, every frame

-- the ones that take up the screen
local hugeChance = 0.5 -- at the worst, that a crosshair is one of them
local hugeSize = { 1 / 3, 5 / 8 }
local hugeGap = { 0, 1 / 8 }
local hugeThickness = { 1 / 80, 1 / 12 }
local hugeAlpha = { 40, 120 } -- it'd be a wall otherwise

local maxGhosts = 6
local ghostDelay = { 0.15, 1.5 } -- seconds a late ghost is behind the real one, always
local maxFlickersPerSecond = 0.6 -- chance each second that it's gone for a moment, at the worst
local flickerSeconds = 0.12

local maxLag = 3 -- times how far it trails behind when you turn
local pixelsPerDegree = 1 / 90 -- of the screen's width, what a degree of turning moves it by at lag 1

-- a filled box, or one grown by "grow" pixels on every side for the outline
local function box( x, y, w, h, grow )
    if w <= 0 or h <= 0 then return end

    surface.DrawRect( x - grow, y - grow, w + grow * 2, h + grow * 2 )

end

-- numbered the way cl_crosshairstyle is, from 0
-- minSeverity: how bad it has to be before this one can turn up
-- screen: it takes up the whole screen, whatever size it's given
-- sizeRange: fractions of the screen's height, for the ones where size isn't how long an arm is
-- draw( cx, cy, s, grow ), grow is the outline's thickness, 0 for the crosshair itself
local styles = {
    -- four arms
    {
        minSeverity = 0,
        draw = function( cx, cy, s, grow )
            local size, gap, thick = s.size, s.gap, s.thickness
            box( cx - gap - size, cy - thick / 2, size, thick, grow )
            box( cx + gap, cy - thick / 2, size, thick, grow )
            box( cx - thick / 2, cy - gap - size, thick, size, grow )
            box( cx - thick / 2, cy + gap, thick, size, grow )

        end,
    },

    -- the same, without the top
    {
        minSeverity = 0,
        draw = function( cx, cy, s, grow )
            local size, gap, thick = s.size, s.gap, s.thickness
            box( cx - gap - size, cy - thick / 2, size, thick, grow )
            box( cx + gap, cy - thick / 2, size, thick, grow )
            box( cx - thick / 2, cy + gap, thick, size, grow )

        end,
    },

    -- a square you look through
    {
        minSeverity = 0,
        draw = function( cx, cy, s, grow )
            local half = s.gap + s.size
            local thick = s.thickness
            box( cx - half, cy - half, half * 2, thick, grow )
            box( cx - half, cy + half - thick, half * 2, thick, grow )
            box( cx - half, cy - half, thick, half * 2, grow )
            box( cx + half - thick, cy - half, thick, half * 2, grow )

        end,
    },

    -- a single big one
    {
        minSeverity = 0,
        draw = function( cx, cy, s, grow )
            local size = s.size
            box( cx - size / 2, cy - size / 2, size, size, grow )

        end,
    },

    -- four boxes, out where the corners would be
    {
        minSeverity = 0,
        draw = function( cx, cy, s, grow )
            local size, gap = s.size / 2, s.gap
            box( cx - gap - size, cy - gap - size, size, size, grow )
            box( cx + gap, cy - gap - size, size, size, grow )
            box( cx - gap - size, cy + gap, size, size, grow )
            box( cx + gap, cy + gap, size, size, grow )

        end,
    },

    -- boxes in a diagonal line, both ways
    {
        minSeverity = 0,
        draw = function( cx, cy, s, grow )
            local thick = math.max( s.thickness, 4 )
            local steps = math.Clamp( math.floor( s.size / thick ), 1, 60 )
            local stepLength = s.size / steps -- a huge one spreads its boxes out instead of drawing hundreds
            for step = 0, steps - 1 do
                local offset = s.gap + step * stepLength
                box( cx + offset, cy + offset, thick, thick, grow )
                box( cx - offset - thick, cy + offset, thick, thick, grow )
                box( cx + offset, cy - offset - thick, thick, thick, grow )
                box( cx - offset - thick, cy - offset - thick, thick, thick, grow )

            end
        end,
    },

    -- nine dots, like a shotgun's spread
    {
        minSeverity = 0.1,
        draw = function( cx, cy, s, grow )
            local spacing = s.gap + s.size / 2
            local dotSize = math.max( s.thickness * 2, 6 )
            for across = -1, 1 do
                for down = -1, 1 do
                    box( cx + across * spacing - dotSize / 2, cy + down * spacing - dotSize / 2, dotSize, dotSize, grow )

                end
            end
        end,
    },

    -- rings, round the middle
    {
        minSeverity = 0.15,
        draw = function( cx, cy, s, grow )
            local color = grow > 0 and s.outlineColor or s.drawColor
            local ringCount = math.Clamp( math.floor( s.size / ( s.thickness * 3 ) ), 1, 4 )
            local step = s.size / ringCount
            local lines = math.Clamp( math.floor( s.thickness / 2 ), 1, 2 )
            local extra = math.min( grow, 1 ) -- every line is a whole circle

            for ring = 1, ringCount do
                local radius = math.floor( s.gap + ring * step )
                for line = -extra, lines - 1 + extra do
                    surface.DrawCircle( cx, cy, radius + line, color.r, color.g, color.b, color.a )

                end
            end
        end,
    },

    -- one line across the whole screen, and one down it
    {
        minSeverity = 0.2,
        screen = true,
        draw = function( cx, cy, s, grow )
            local scrw, scrh = ScrW(), ScrH()
            local gap, thick = s.gap, s.thickness
            box( 0, cy - thick / 2, cx - gap, thick, grow )
            box( cx + gap, cy - thick / 2, scrw - cx - gap, thick, grow )
            box( cx - thick / 2, 0, thick, cy - gap, grow )
            box( cx - thick / 2, cy + gap, thick, scrh - cy - gap, grow )

        end,
    },

    -- lines all over the screen, with the middle of it where you aim
    {
        minSeverity = 0.4,
        screen = true,
        sizeRange = { 1 / 10, 1 / 3 },
        draw = function( cx, cy, s, grow )
            local scrw, scrh = ScrW(), ScrH()
            local thick = s.thickness
            local spacing = math.max( s.size, thick * 3, scrw / 48 )

            for across = -math.ceil( cx / spacing ), math.ceil( ( scrw - cx ) / spacing ) do
                box( cx + across * spacing - thick / 2, 0, thick, scrh, grow )

            end

            for down = -math.ceil( cy / spacing ), math.ceil( ( scrh - cy ) / spacing ) do
                box( 0, cy + down * spacing - thick / 2, scrw, thick, grow )

            end
        end,
    },
}

local function drawLayer( s, cx, cy, grow )
    surface.SetDrawColor( grow > 0 and s.outlineColor or s.drawColor )
    styles[s.style + 1].draw( cx, cy, s, grow )

    if s.dot then
        local dotSize = math.max( s.thickness, 4 )
        box( cx - dotSize / 2, cy - dotSize / 2, dotSize, dotSize, grow )

    end
end

-- the real one, and every ghost, are drawn with this
local function drawCrosshair( s, cx, cy )
    if s.outline then drawLayer( s, cx, cy, s.outlinethickness ) end

    drawLayer( s, cx, cy, 0 )

end

local function between( scrh, low, high )
    return math.floor( math.Rand( low, high ) * scrh )

end

local function bothWays( scrh, range )
    return between( scrh, range[1], range[2] ) * shared.RandomSign()

end

-- what a crosshair is drawn with, made from its colour settings, so call it after any of them change
-- they aren't settings themselves
local function refreshColors( look )
    local preset = presetColors[look.color]
    if preset then
        look.drawColor = Color( preset[1], preset[2], preset[3], look.alpha )

    else
        look.drawColor = Color( look.colorr, look.colorg, look.colorb, look.alpha )

    end

    look.outlineColor = Color( 0, 0, 0, look.alpha )

end

-- everything about how a crosshair looks, and nothing about where it is
-- severity is 0 at the start and 1 when it's as bad as it gets
-- allowScreen: whether it can be one that takes up the screen
-- old: the settings it's replacing, a custom colour that isn't in use stays what it was
local function rollLook( scrh, severity, allowScreen, old )
    local function ramped( ramp )
        return Lerp( severity, ramp[1], ramp[2] )

    end

    local huge = allowScreen and math.random() < hugeChance * severity ^ 1.5

    local eligible = {}
    for index, style in ipairs( styles ) do
        if style.minSeverity <= severity and ( allowScreen or not style.screen ) then
            eligible[#eligible + 1] = index

        end
    end

    local styleIndex = eligible[math.random( #eligible )]
    local style = styles[styleIndex]
    local takesScreen = huge or style.screen

    local size, gap, thickness
    if huge then
        size = between( scrh, hugeSize[1], hugeSize[2] )
        gap = between( scrh, hugeGap[1], hugeGap[2] )
        thickness = between( scrh, hugeThickness[1], hugeThickness[2] )

    else
        local sizeRange = style.sizeRange or { ramped( ramps.sizeLow ), ramped( ramps.sizeHigh ) }
        size = between( scrh, sizeRange[1], sizeRange[2] )
        gap = between( scrh, ranges.gap[1], ranges.gap[2] )
        thickness = between( scrh, ramped( ramps.thicknessLow ), ramped( ramps.thicknessHigh ) )

    end

    local colorIndex = severity == 0 and customColor or math.random( 0, customColor )
    local colorR, colorG, colorB
    if colorIndex == customColor then
        if severity == 0 then
            colorR, colorG, colorB = 255, 0, 0 -- red, before it learns

        else
            colorR, colorG, colorB = math.random( 0, 255 ), math.random( 0, 255 ), math.random( 0, 255 )

        end
    else
        colorR = old and old.colorr or math.random( 0, 255 )
        colorG = old and old.colorg or math.random( 0, 255 )
        colorB = old and old.colorb or math.random( 0, 255 )

    end

    local alpha = 255
    if takesScreen then
        alpha = math.random( hugeAlpha[1], hugeAlpha[2] )

    elseif math.random() < 0.3 * severity then
        alpha = math.random( 60, 200 )

    end

    local look = {
        style = styleIndex - 1,
        size = size,
        gap = gap,
        thickness = thickness,
        color = colorIndex,
        colorr = colorR,
        colorg = colorG,
        colorb = colorB,
        alpha = alpha,
        dot = math.random( 2 ) == 1,
        outline = math.random( 2 ) == 1,
        outlinethickness = math.random( 1, 1 + math.floor( severity * 5 ) ),
    }
    refreshColors( look )

    return look
end

-- late: a copy that's behind the real one, where it was a moment ago, and off to one side
-- mirror: where the real one would be if the screen were a mirror, it goes the wrong way
-- pinned: stays where it is, and it's not the middle
-- wander: goes wherever it likes, all over the screen
-- orbit: round the real one
local ghostKinds = { "late", "late", "mirror", "pinned", "wander", "orbit" }

local function rollGhost( scrh, severity, allowScreen )
    local ghost = rollLook( scrh, severity, allowScreen, nil )
    ghost.kind = ghostKinds[math.random( #ghostKinds )]

    local angle = math.Rand( 0, 360 )
    local distance = between( scrh, 1 / 12, 1 / 4 )
    ghost.x = math.cos( math.rad( angle ) ) * distance
    ghost.y = math.sin( math.rad( angle ) ) * distance
    ghost.delay = math.Rand( ghostDelay[1], ghostDelay[2] )

    ghost.pinX = math.Rand( 0.05, 0.95 )
    ghost.pinY = math.Rand( 0.05, 0.95 )

    ghost.wanderFreqX = math.Rand( 0.3, 1.2 ) * shared.RandomSign()
    ghost.wanderFreqY = math.Rand( 0.3, 1.2 ) * shared.RandomSign()
    ghost.wanderPhaseX = math.Rand( 0, math.pi * 2 )
    ghost.wanderPhaseY = math.Rand( 0, math.pi * 2 )
    ghost.wanderAmpX = math.Rand( 0.15, 0.45 )
    ghost.wanderAmpY = math.Rand( 0.15, 0.45 )

    ghost.orbitRadius = between( scrh, 1 / 14, 1 / 5 )
    ghost.orbitSpeed = math.Rand( 1, 3 ) * shared.RandomSign()
    ghost.orbitPhase = math.Rand( 0, math.pi * 2 )

    return ghost
end

local function rollSettings( scrh, severity, old )
    local settings = rollLook( scrh, severity, true, old )

    -- it's honest less and less
    local honest = math.random() < 0.3 * ( 1 - severity )

    local ghostCount = math.floor( severity * maxGhosts + math.Rand( 0, 0.99 ) )
    local ghostList = {}
    for index = 1, ghostCount do
        -- one at most takes up the screen, with the real one that's already a lot
        ghostList[index] = rollGhost( scrh, severity, index == 1 )

    end

    settings.offsetx = honest and 0 or math.floor( bothWays( scrh, ranges.offset ) * severity )
    settings.offsety = honest and 0 or math.floor( bothWays( scrh, ranges.offset ) * severity )
    settings.sway = math.floor( between( scrh, ranges.sway[1], ranges.sway[2] ) * severity )
    settings.lag = math.random( 0, math.floor( maxLag * severity ) )
    settings.ghosts = ghostCount
    settings.ghostList = ghostList -- not a setting, it's what they are

    return settings
end

-- the cvar each setting is written as in the notes
local noteNames = {
    style = "cl_crosshairstyle",
    size = "cl_crosshairsize",
    gap = "cl_crosshairgap",
    thickness = "cl_crosshairthickness",
    color = "cl_crosshaircolor",
    colorr = "cl_crosshaircolor_r",
    colorg = "cl_crosshaircolor_g",
    colorb = "cl_crosshaircolor_b",
    alpha = "cl_crosshairalpha",
    dot = "cl_crosshairdot",
    outline = "cl_crosshair_drawoutline",
    outlinethickness = "cl_crosshair_outlinethickness",
    offsetx = "cl_crosshairoffsetx",
    offsety = "cl_crosshairoffsety",
    sway = "cl_crosshairsway",
    lag = "cl_crosshairlag",
    ghosts = "cl_crosshairghosts",
}

-- the order they're listed in, so the notes always read the same way
local noteOrder = {
    "style", "size", "gap", "thickness", "color", "colorr", "colorg", "colorb", "alpha",
    "dot", "outline", "outlinethickness", "offsetx", "offsety", "sway", "lag", "ghosts",
}

local function noteValue( value )
    if value == true then return 1 end
    if value == false then return 0 end

    return value

end

local function changedSettings( old, new )
    local changed = {}
    for _, name in ipairs( noteOrder ) do
        if new[name] ~= old[name] then changed[#changed + 1] = name end

    end

    return changed

end

local colorSettings = { color = true, colorr = true, colorg = true, colorb = true, alpha = true }

-- one change of an update, put into the settings that are in use
local function landSetting( settings, new, name )
    settings[name] = new[name]

    if name == "ghosts" then settings.ghostList = new.ghostList end
    if colorSettings[name] then refreshColors( settings ) end

end

-- the engine's own crosshair is hidden by sh_slophud.lua, this is the one they see
return function( slop )
    local effect = slop.effect

    local function severityNow()
        return math.Clamp( ( CurTime() - slop.startTime ) / rampSeconds, 0, 1 )

    end

    local settings = rollSettings( ScrH(), 0, nil )
    local version = 0 -- the patch number, one more each update
    local nextUpdate = CurTime() + math.Rand( minSecondsBetweenUpdates, maxSecondsBetweenUpdates )

    local function update()
        local old = settings
        local new, changed

        for _ = 1, maxRollTries do
            new = rollSettings( ScrH(), severityNow(), old )
            changed = changedSettings( old, new )

            if #changed >= minChanges then break end

        end

        if #changed < minChanges then return end

        version = version + 1

        huntersGlee_Notify( nil, { text = "Crosshair update 1.0." .. version, kind = "info", time = noteSeconds } )

        -- every change lands when its note does, so the crosshair gets worse as the patch notes roll out
        -- changes past maxNotes have no note, they land with the last one
        -- settings is changed in place, the notes are all written now, while it still has the old values
        local lastNote = math.min( #changed, maxNotes )
        local ghostsChanged = false

        for index, name in ipairs( changed ) do
            local note = nil
            if index <= lastNote then
                note = noteNames[name] .. " " .. noteValue( old[name] ) .. " -> " .. noteValue( new[name] )

            end

            if name == "ghosts" then ghostsChanged = true end

            effect:Timer( "slop_crosshairnote_" .. index, math.min( index, lastNote ) * secondsBetweenNotes, 1, function()
                landSetting( settings, new, name )

                if note then huntersGlee_Notify( nil, { text = note, kind = "info", time = noteSeconds } ) end

            end )
        end

        -- the ghosts are rolled again every update, even when there's the same number of them
        if not ghostsChanged then
            effect:Timer( "slop_crosshairghosts", lastNote * secondsBetweenNotes, 1, function()
                settings.ghostList = new.ghostList

            end )
        end
    end

    effect:Timer( "slop_crosshairupdate", 1, 0, function()
        if not slop:IsAlive() then return end
        if CurTime() < nextUpdate then return end

        nextUpdate = CurTime() + math.Rand( minSecondsBetweenUpdates, maxSecondsBetweenUpdates )
        update()

    end )

    -- turning drags it along behind, then it catches up
    local lagX = 0
    local lagY = 0
    local lastAngles = nil
    local catchUpPerSecond = 4
    local goneUntil = 0

    -- where the real one has been, so a late ghost can be where it was a moment ago
    -- a ring, the newest is at historyHead, and nothing is made per frame
    local historyCapacity = 1024
    local historyTime = {}
    local historyX = {}
    local historyY = {}
    local historyHead = 0
    local historyCount = 0

    local function remember( x, y )
        historyHead = historyHead % historyCapacity + 1
        historyTime[historyHead] = CurTime()
        historyX[historyHead] = x
        historyY[historyHead] = y
        historyCount = math.min( historyCount + 1, historyCapacity )

    end

    local function whereItWas( secondsAgo )
        local target = CurTime() - secondsAgo
        local after = nil

        for back = 0, historyCount - 1 do
            local index = historyHead - back
            if index < 1 then index = index + historyCapacity end

            if historyTime[index] <= target then
                if not after then return historyX[index], historyY[index] end

                local fraction = ( target - historyTime[index] ) / math.max( historyTime[after] - historyTime[index], 0.0001 )
                return Lerp( fraction, historyX[index], historyX[after] ), Lerp( fraction, historyY[index], historyY[after] )

            end

            after = index

        end

        -- it's older than anything remembered, so the oldest it is
        return historyX[after], historyY[after]

    end

    local function ghostPosition( ghost, cx, cy )
        local scrw, scrh = ScrW(), ScrH()
        local now = CurTime()
        local kind = ghost.kind

        if kind == "late" then
            local x, y = whereItWas( ghost.delay )
            return x + ghost.x, y + ghost.y

        elseif kind == "mirror" then
            return scrw - cx, scrh - cy

        elseif kind == "pinned" then
            return scrw * ghost.pinX, scrh * ghost.pinY

        elseif kind == "wander" then
            return scrw / 2 + math.sin( now * ghost.wanderFreqX + ghost.wanderPhaseX ) * scrw * ghost.wanderAmpX,
                scrh / 2 + math.sin( now * ghost.wanderFreqY + ghost.wanderPhaseY ) * scrh * ghost.wanderAmpY

        end

        local angle = now * ghost.orbitSpeed + ghost.orbitPhase
        return cx + math.cos( angle ) * ghost.orbitRadius, cy + math.sin( angle ) * ghost.orbitRadius

    end

    local function drawAll( scrw, scrh )
        local dt = FrameTime()
        local now = CurTime()
        local angles = slop.owner:EyeAngles()

        if lastAngles then
            local pixels = scrw * pixelsPerDegree * settings.lag
            lagX = lagX + math.AngleDifference( angles.y, lastAngles.y ) * pixels
            lagY = lagY - math.AngleDifference( angles.p, lastAngles.p ) * pixels

        end
        lastAngles = angles

        local keep = 1 - math.min( dt * catchUpPerSecond, 1 )
        lagX = lagX * keep
        lagY = lagY * keep

        local severity = severityNow()

        -- gone for a moment now and then, never if they asked for no flashing
        if now < goneUntil then return end
        if terminator_Extras.glee_FlashingLightsOn() and math.random() < maxFlickersPerSecond * severity * dt then
            goneUntil = now + flickerSeconds
            return

        end

        local shake = maxJitter * scrh * severity
        local cx = scrw / 2 + settings.offsetx + lagX + math.sin( now * 1.3 ) * settings.sway + math.Rand( -shake, shake )
        local cy = scrh / 2 + settings.offsety + lagY + math.cos( now * 1.7 ) * settings.sway + math.Rand( -shake, shake )

        remember( cx, cy )

        for _, ghost in ipairs( settings.ghostList ) do
            local ghostX, ghostY = ghostPosition( ghost, cx, cy )
            drawCrosshair( ghost, ghostX, ghostY )

        end

        drawCrosshair( settings, cx, cy )

    end

    return { Draw = drawAll }

end
