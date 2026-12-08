--[[
    glee_wheel, a radial menu. Extends glee_panel.

        local wheel = vgui.Create( "glee_wheel" )
        wheel:SetSize( 600, 600 )
        wheel:SetItems( {
            { label = "Wave" },
            { label = "Supplies", icon = Material( "..." ) },
        } )
        function wheel:OnItemSelected( item, index ) end

        -- optional, polled every STATUS_POLL_INTERVAL for the items on the page
        function wheel:GetItemStatus( item, index )
            return canPick, cooldownEnd, cooldownLength
        end

        -- optional, polled every frame, true closes it, eg what it picks for went out of reach
        function wheel:ShouldClose() end

    up to 8 wedges a page, clockwise from the top.
    picked by direction from the centre, so a flick picks without aiming at the wedge.
    each wedge shows its icon, or its label while hovered or when it has no icon.
    hoveredLabel, if it has one, stands in for the label while hovered.

    two ways to aim it:
        clicked, MakePopup it.
            a click on the ring picks, a click anywhere else closes it.
            off the panel, that's easyClosePanel's job.
        held, HoldAim it while a key is down.
            the mouse aims, the view holds still.
            letting go picks whatever's aimed at, then closes.
            HoldAim( IN_USE ) lets go when use comes up, or call Release yourself.
            for a quick pick off a key, glee_FlickPickWheel does all that, see the bottom.

    an item with hold isn't picked on the release, it fills from the middle out first.
    aiming off it closes the wheel, picking nothing, for things that hurt to pick by accident.

    past 8 items it pages, the mouse wheel flips them.
    SetPage opens it on a page, OnPageChanged is how you remember one.
    keys 1 to 8 pick on the current page, hold or not, a key press is already deliberate.
    Close fades it out, then removes it.
]]

local PER_PAGE = 8
local START_ANGLE = -90 -- the top

-- radii, as a share of half the width
-- OUTER + CHOSEN_PUSH must stay under 1, or the chosen wedge clips
local INNER_RATIO       = 0.46
local OUTER_RATIO       = 0.84
local HOVER_PUSH_RATIO  = 0.05
local CHOSEN_PUSH_RATIO = 0.09
-- held, nothing's picked inside this share of the inner radius
-- must stay under 1, held aim is clamped to the inner radius
-- clicked, the dead zone is holeRadius instead
local DEAD_ZONE_RATIO   = 0.5

local ICON_FILL = 0.75 -- of the wedge's thickness, or its width if that's narrower

local CHOSEN_FLASH_TIME  = 0.2
local HOVER_RATE         = 30 -- per second, of exponential easing. 30 is most of the way in 0.1s
local PAGE_SCROLL_RATE   = 60

local IDLE_DIM             = 0.6 -- every other wedge's label, while one's hovered
local COOLDOWN_SWEEP_ALPHA = 40
local LIFTED_PX            = 0.5 -- pushed further than this, a wedge takes its piece of the ring with it

local STATUS_POLL_INTERVAL = 0.1 -- the shop caches canPurchase this long too

-- a hold survives the aim slipping off for this share of its length, letting go of a key jolts the mouse
local HOLD_SLIP_SHARE = 0.1

local LABEL_FONT = "medium" -- a font role

local PANEL = {}

PANEL.Init = function( self )
    self:SetPaintBackground( false )
    self:SetMouseInputEnabled( true ) -- glee_panel's default, off, would swallow every click
    self:SetKeyboardInputEnabled( true )

    self._items   = {}
    self._page    = 1
    self._hovered = nil -- slot on the page, nil in the dead zone
    self._pressed = false

    self._statuses       = {} -- by item index, only the current page's are fresh
    self._nextStatusPoll = 0

    -- by slot on the page, what Paint eases and lays out
    self._slots = {}
    for slot = 1, PER_PAGE do
        self._slots[slot] = { hover = 0, color = Color( 0, 0, 0, 0 ), contentColor = Color( 0, 0, 0, 0 ) }

    end

    self._focus = 0 -- eases to 1 while anything's hovered
    -- pages flipped, never wrapped
    -- so the grip keeps turning the way it's scrolled, past the last page
    self._pageSteps  = 0
    self._pageScroll = 0 -- eases to _pageSteps

    self._enteredAt  = RealTime()
    self._exitingAt  = nil
    self._chosenSlot = nil
    self._chosenAt   = nil

    self._held = false
    self._holdKey = nil -- an IN_ enum
    self._holdKeyDown = false
    self._aimX, self._aimY = 0, 0

    -- the hold item filling, see Holding
    self._holdSlot   = nil
    self._holdStart  = nil
    self._holdLength = nil

    self._drawColor = Color( 0, 0, 0, 0 )

end

-- stub
PANEL.OnItemSelected = function( _self, _item, _index )
end

-- stub, the mouse wheel flipped to this page
PANEL.OnPageChanged = function( _self, _page )
end

-- stub, polled for the items on the page
-- canPick false, or nothing, greys the item out and refuses the pick
-- cooldownEnd is a CurTime, cooldownLength its full length
-- the wedge only sweeps when it gets both
PANEL.GetItemStatus = function( _self, _item, _index )
    return true

end

-- stub, polled every frame, true closes it
PANEL.ShouldClose = function( _self )
    return false

end

-- items: { { label = "Wave", icon = Material or nil, hoveredLabel = string or nil, hold = number or nil }, ... }
-- hoveredLabel replaces the label while it's hovered, eg what picking it changes a setting to
-- hold, seconds it fills for before it's picked
-- labels break on \n, and wrap to the wedge
-- anything else on an item is yours, it's handed back to OnItemSelected
-- starts back on page 1
PANEL.SetItems = function( self, items )
    self._items = items
    self._page = 1
    self._pageSteps = 0
    self._pageScroll = 0
    self._hovered = nil
    self._chosenSlot = nil
    self._holdSlot = nil
    self._statuses = {}
    self._nextStatusPoll = 0

end


-- Layout ----------------------------------------------------------------------

local function pageCount( self )
    return math.max( math.ceil( #self._items / PER_PAGE ), 1 )

end

local function pageRange( self )
    local first = ( self._page - 1 ) * PER_PAGE + 1
    return first, math.min( first + PER_PAGE - 1, #self._items )

end

local function slotsOnPage( self )
    local first, last = pageRange( self )
    return math.max( last - first + 1, 1 )

end

local function radii( self )
    local halfW = self:GetWide() * 0.5
    return halfW * INNER_RATIO, halfW * OUTER_RATIO, halfW

end

-- the page bar's frame and track radii, out from the middle
-- it sits a lane's spacing inside ringInner
-- the track's padded inside its frame, like the main ring's wedges
local function pageRingRadii( style, ringInner )
    local pad = style:Metric( "blockPadding" )
    local frameOuter = ringInner - style:Metric( "laneSpacing" )
    local trackOuter = frameOuter - pad
    local trackInner = trackOuter - pad * 2 -- as wide as the scrollpanel's bar
    local frameInner = trackInner - pad

    return frameInner, trackInner, trackOuter, frameOuter

end

-- inside this, a click closes instead of picking
-- with pages it's inside the page bar, so aiming at the bar still picks
local function holeRadius( self )
    local inner = radii( self )
    if pageCount( self ) <= 1 then return inner end

    return ( pageRingRadii( self:Style(), inner ) )

end

local function slotAngles( self, slot )
    local degreesPerSlot = 360 / slotsOnPage( self )
    local startDeg = START_ANGLE + ( slot - 1 ) * degreesPerSlot - degreesPerSlot * 0.5
    return startDeg, startDeg + degreesPerSlot

end

local function setPage( self, page )
    page = ( ( page - 1 ) % pageCount( self ) ) + 1
    if page == self._page then return false end

    self._page = page
    self._hovered = nil
    self._chosenSlot = nil
    self._nextStatusPoll = 0
    for _, data in ipairs( self._slots ) do
        data.hover = 0

    end

    return true

end

-- jumps there, no flip sound and no turning grip
-- after SetItems, that starts back on page 1
PANEL.SetPage = function( self, page )
    self._pageSteps = page - 1
    self._pageScroll = page - 1
    setPage( self, page )

end


-- Status ----------------------------------------------------------------------

local function pollStatuses( self )
    if self._nextStatusPoll > CurTime() then return end
    self._nextStatusPoll = CurTime() + STATUS_POLL_INTERVAL

    local first, last = pageRange( self )
    for index = first, last do
        local status = self._statuses[index] or {}
        self._statuses[index] = status

        status.canPick, status.cooldownEnd, status.cooldownLength = self:GetItemStatus( self._items[index], index )

    end
end

-- nil before the item's first poll
local function slotStatus( self, slot )
    local first = pageRange( self )
    return self._statuses[first + slot - 1]

end

local function canPickSlot( self, slot )
    local status = slotStatus( self, slot )
    return status and status.canPick or false

end

-- 1 just started, 0 done or no sweep
local function cooldownRemaining( status )
    if not status or not status.cooldownEnd or not status.cooldownLength then return 0 end
    if status.cooldownLength <= 0 then return 0 end

    return math.Clamp( ( status.cooldownEnd - CurTime() ) / status.cooldownLength, 0, 1 )

end


-- Picking ---------------------------------------------------------------------

local function aimOffset( self )
    if self._held then return self._aimX, self._aimY end

    local w, h = self:GetSize()
    local cursorX, cursorY = self:CursorPos()
    return cursorX - w * 0.5, cursorY - h * 0.5

end

-- by direction alone, so a flick picks without aiming at the wedge
local function slotUnderAim( self )
    if #self._items == 0 then return end

    local deltaX, deltaY = aimOffset( self )
    local distanceSqr = deltaX * deltaX + deltaY * deltaY

    if self._held then
        local deadZone = radii( self ) * DEAD_ZONE_RATIO
        if distanceSqr < deadZone * deadZone then return end

    else
        -- clicked, only the ring picks, so nothing lights up where a click would close it
        -- reach goes out to a hovered wedge's push, or it'd flicker off the edge it just pushed out
        local deadZone = holeRadius( self )
        local _, outer, halfW = radii( self )
        local reach = outer + halfW * HOVER_PUSH_RATIO
        if distanceSqr < deadZone * deadZone or distanceSqr > reach * reach then return end

    end

    local degreesPerSlot = 360 / slotsOnPage( self )
    local angle = math.deg( math.atan2( deltaY, deltaX ) )

    return math.floor( ( ( angle - START_ANGLE + degreesPerSlot * 0.5 ) % 360 ) / degreesPerSlot ) + 1

end

-- OnItemSelected may Close or Remove the wheel
-- check IsValid before touching self after this
local function selectSlot( self, slot )
    local first = pageRange( self )
    local index = first + slot - 1
    local item = self._items[index]
    if not item then return end

    if not canPickSlot( self, slot ) then
        self:Style():PlaySound( "switch", 60, nil, 0.3, 60 )
        return

    end

    self._chosenSlot = slot
    self._chosenAt = RealTime()
    self:Style():PlaySound( "press" )
    self:OnItemSelected( item, index )

end


-- Holding ---------------------------------------------------------------------

-- a hold item starts filling instead of being picked
-- true when it started
local function startHold( self, slot )
    local item = self._items[pageRange( self ) + slot - 1]
    if not item or not item.hold or not canPickSlot( self, slot ) then return false end

    self._holdSlot = slot
    self._holdStart = RealTime()
    self._holdLength = item.hold
    return true

end

-- 0 to 1, how full the hold's wedge is
local function holdProgress( self )
    return math.Clamp( ( RealTime() - self._holdStart ) / self._holdLength, 0, 1 )

end

-- full, it's picked
-- aimed off it, past the slip, the wheel closes on nothing
-- OnItemSelected may Close or Remove the wheel, check IsValid after this
local function thinkHold( self )
    local slot = self._holdSlot
    local held = RealTime() - self._holdStart
    local slipped = slotUnderAim( self ) ~= slot and held > self._holdLength * HOLD_SLIP_SHARE
    if slipped or not canPickSlot( self, slot ) then
        self:Close()
        return

    end

    if held < self._holdLength then return end

    self._holdSlot = nil
    selectSlot( self, slot )
    if IsValid( self ) and self._held then self:Close() end

end

-- picks slot, or starts its hold
local function pickOrHold( self, slot )
    if startHold( self, slot ) then return end
    selectSlot( self, slot )

end

PANEL.OnMousePressed = function( self, mouseCode )
    if mouseCode ~= MOUSE_LEFT then return end

    self._pressed = true

end

PANEL.OnMouseReleased = function( self, mouseCode )
    if mouseCode ~= MOUSE_LEFT then return end

    self._pressed = false
    if self._holdSlot then return end

    local slot = slotUnderAim( self )
    if not slot then
        self:Close()
        return

    end

    pickOrHold( self, slot )

end

-- not while holding, the hold's slot would be a different item on the next page
PANEL.OnMouseWheeled = function( self, delta )
    if pageCount( self ) <= 1 or self._holdSlot then return end

    self._pageSteps = self._pageSteps - delta
    if setPage( self, self._pageSteps + 1 ) then
        self:Style():PlaySound( "switch", 100, nil, 0.3, 60 )
        self:OnPageChanged( self._page )

    end

    return true

end

PANEL.OnKeyCodePressed = function( self, keyCode )
    local slot = keyCode - KEY_0
    if slot < 1 or slot > slotsOnPage( self ) then return end

    selectSlot( self, slot )

end

-- the mouse aims from the centre, and the view holds still, until Release or Close
-- inKey, optional, an IN_ enum eg IN_ATTACK, Releases it once that's up
PANEL.HoldAim = function( self, inKey )
    self._held = true
    self._holdKey = inKey
    self._holdKeyDown = true -- it was just pressed to open this
    self._aimX, self._aimY = 0, 0

    -- the usercmd, not input.LookupBinding, that only knows one key per bind
    -- players with two keys on use would see it close on its first frame
    -- and CreateMove, not KeyDown, the player's keys aren't known clientside in singleplayer
    if inKey then
        hook.Add( "CreateMove", self, function( wheel, cmd )
            wheel._holdKeyDown = cmd:KeyDown( wheel._holdKey )

        end )
    end

    hook.Add( "InputMouseApply", self, function( wheel, _cmd, x, y )
        local aimX, aimY = wheel._aimX + x, wheel._aimY + y

        -- clamped short, so turning back the other way doesn't take a long drag
        local limit = radii( wheel )
        local length = math.sqrt( aimX * aimX + aimY * aimY )
        if length > limit then
            aimX, aimY = aimX / length * limit, aimY / length * limit

        end

        wheel._aimX, wheel._aimY = aimX, aimY
        return true

    end )
end

-- does nothing unless HoldAim'd, a clicked wheel isn't closed by some key coming up
-- on a hold item it stays up, aim held, until the hold's done
PANEL.Release = function( self )
    if not self._held or self._exitingAt or self._holdSlot then return end

    local slot = slotUnderAim( self )
    if slot and startHold( self, slot ) then return end
    if slot then selectSlot( self, slot ) end

    if IsValid( self ) then self:Close() end

end

-- plays the style's exit, then removes it
-- safe to call again, easyClosePanel calls it every frame escape is down
PANEL.Close = function( self )
    if self._exitingAt then return end

    self._exitingAt = RealTime()
    self._holdSlot = nil -- or it'd keep filling while it fades
    self:SetMouseInputEnabled( false )
    self:SetKeyboardInputEnabled( false )
    hook.Remove( "InputMouseApply", self )
    hook.Remove( "CreateMove", self )

    self:NewAnimation( self:Style():ExitDuration( slotsOnPage( self ) ), 0, -1, function( _, wheel )
        wheel:Remove()

    end )
end


-- Animation -------------------------------------------------------------------

-- for the chosen wedge's pop
-- coming in and leaving are the style's, see style:Entrance and style:Exit
local function easeOut( t )
    local inverse = 1 - t
    return 1 - inverse * inverse * inverse

end

local function approach( current, target, rate, dt )
    return current + ( target - current ) * ( 1 - math.exp( -rate * dt ) )

end

PANEL.Think = function( self )
    if self._exitingAt then return end

    if self:ShouldClose() then
        self:Close()
        return

    end

    pollStatuses( self )

    if self._holdSlot then
        thinkHold( self )
        if not IsValid( self ) or self._exitingAt then return end

    elseif self._holdKey and not self._holdKeyDown then
        self:Release()
        if not IsValid( self ) or self._exitingAt or self._holdSlot then return end

    end

    -- a release off the panel never reaches OnMouseReleased
    if self._pressed and not input.IsMouseDown( MOUSE_LEFT ) then self._pressed = false end

    local hovered = slotUnderAim( self )
    if hovered ~= self._hovered then
        local pitch = 80
        if hovered then
            pitch = canPickSlot( self, hovered ) and 90 or 70

        end
        self:Style():PlaySound( "switch", pitch, nil, 0.14, 60 )

        self._hovered = hovered

    end

    local dt = RealFrameTime()
    for slot = 1, slotsOnPage( self ) do
        local data = self._slots[slot]
        data.hover = approach( data.hover, slot == hovered and 1 or 0, HOVER_RATE, dt )

    end

    self._focus = approach( self._focus, hovered and 1 or 0, HOVER_RATE, dt )
    self._pageScroll = approach( self._pageScroll, self._pageSteps, PAGE_SCROLL_RATE, dt )

end

-- the style's exit for one part, fade, scale and progress
-- all at rest while it isn't leaving
local function exitMotion( self, style, order )
    if not self._exitingAt then return 1, 1, 0 end

    local fade, scale, _, progress = style:Exit( self._exitingAt, order )
    return fade, scale, progress

end

-- how far a wedge is pushed out from the ring
-- hovered, a little, if it can be picked
-- the pick pops out to CHOSEN_PUSH while the rest leave, picked by key or by aim
local function slotPush( self, slot, isChosen, exitProgress, halfW )
    local hoverPush = 0
    if canPickSlot( self, slot ) then hoverPush = halfW * HOVER_PUSH_RATIO * self._slots[slot].hover end

    if not isChosen then return hoverPush end

    return Lerp( easeOut( exitProgress ), hoverPush, halfW * CHOSEN_PUSH_RATIO )

end

-- each slot's radii, push and fade this frame, onto self._slots
-- wedges come in and leave one after another, clockwise from the top
local function layoutSlots( self, style, inner, outer, halfW )
    for slot = 1, slotsOnPage( self ) do
        local data = self._slots[slot]
        local order = slot - 1

        local fade, scale = style:Entrance( self._enteredAt, order )
        local exitFade, exitScale, exitProgress = exitMotion( self, style, order )

        -- the pick stays whole and pops out while the rest leave
        -- it only fades at the very end
        local isChosen = self._exitingAt and slot == self._chosenSlot
        if isChosen then
            fade = fade * ( 1 - exitProgress * exitProgress * exitProgress )

        else
            fade, scale = fade * exitFade, scale * exitScale

        end

        local push = slotPush( self, slot, isChosen, exitProgress, halfW )

        local startDeg, endDeg = slotAngles( self, slot )
        local mid = math.rad( ( startDeg + endDeg ) * 0.5 )
        local dirX, dirY = math.cos( mid ), math.sin( mid )

        data.startDeg, data.endDeg = startDeg, endDeg
        data.inner, data.outer = inner * scale, outer * scale
        data.push = push
        data.offsetX, data.offsetY = dirX * push, dirY * push

        local contentRadius = push + ( data.inner + data.outer ) * 0.5
        data.contentX, data.contentY = dirX * contentRadius, dirY * contentRadius

        data.fade = fade
        data.dim = Lerp( self._focus * ( 1 - data.hover ), 1, IDLE_DIM )

    end
end


-- Paint -----------------------------------------------------------------------

local function mixColor( out, from, to, t )
    out.r = Lerp( t, from.r, to.r )
    out.g = Lerp( t, from.g, to.g )
    out.b = Lerp( t, from.b, to.b )
    out.a = Lerp( t, from.a, to.a )

end

-- shared scratch, use it before asking for another
local function fadedColor( self, color, alphaMul )
    local out = self._drawColor
    out.r, out.g, out.b, out.a = color.r, color.g, color.b, color.a * alphaMul
    return out

end

-- plain fills over the backdrops, the page grip, the cooldown sweep and the hold
-- the backdrops themselves are the style's, see handle:ArcBackground
-- fromFrac and toFrac, 0 to 1, keep part of it, clockwise
-- RNDX like the backdrops, surface would blend it darker
local function drawWedge( centerX, centerY, inner, outer, startDeg, endDeg, gap, color, fromFrac, toFrac )
    local shape = terminator_Extras.glee_HudHelpers.ArcShape( centerX, centerY, inner, outer, startDeg, endDeg, gap, fromFrac, toFrac )
    if shape then shape:Color( color ):Draw() end

end

local function isLifted( data )
    return data.push > LIFTED_PX

end

-- the ring is the wheel's frame
-- each wedge sits in it, padded like a settings row in its menu
-- lifted wedges carry their own piece, so the rest is drawn in runs between them
-- runs, not a piece per slot, so no seams show at slot edges
local function paintRing( self, style, centerX, centerY, inner, outer, fade )
    local count = slotsOnPage( self )

    local firstLifted
    for slot = 1, count do
        if isLifted( self._slots[slot] ) then
            firstLifted = slot
            break

        end
    end

    if not firstLifted then
        style:ArcBackground( centerX, centerY, inner, outer, 0, 360, 0, "bgDark", fade, "idle", self )
        return

    end

    -- once round, starting just after a lifted slot, so the walk ends on one and every run gets closed
    local degreesPerSlot = 360 / count
    local runStartDeg, runLength = 0, 0
    for step = 1, count do
        local slot = ( firstLifted + step - 1 ) % count + 1
        if isLifted( self._slots[slot] ) then
            if runLength > 0 then
                local runEndDeg = runStartDeg + runLength * degreesPerSlot
                style:ArcBackground( centerX, centerY, inner, outer, runStartDeg, runEndDeg, 0, "bgDark", fade, "idle", self )
                runLength = 0

            end
        else
            if runLength == 0 then runStartDeg = slotAngles( self, slot ) end
            runLength = runLength + 1

        end
    end
end

local function paintWedge( self, style, slot, centerX, centerY, pad, gap, chosenFlash )
    local data = self._slots[slot]
    local canPick = canPickSlot( self, slot )
    local wedgeX, wedgeY = centerX + data.offsetX, centerY + data.offsetY

    -- pushed out, it takes its piece of the ring along, blur and all
    if isLifted( data ) then
        style:ArcBackground( wedgeX, wedgeY, data.inner, data.outer, data.startDeg, data.endDeg, 0, "bgDark", data.fade, "idle", self )

    end

    -- a disabled wedge still lights up under the aim, some styles' disabled is the same as idle
    local litState = ( self._pressed and canPick and slot == self._hovered ) and "pressed" or "hovered"
    local color = data.color
    mixColor( color, style:BackdropColor( "bg", canPick and "idle" or "disabled" ), style:BackdropColor( "bg", litState ), data.hover )
    if slot == self._chosenSlot and chosenFlash > 0 then
        mixColor( color, color, style:BackdropColor( "bg", "chosen" ), chosenFlash )

    end

    local wedgeInner, wedgeOuter = data.inner + pad, data.outer - pad
    style:ArcBackground( wedgeX, wedgeY, wedgeInner, wedgeOuter, data.startDeg, data.endDeg, gap, color, data.fade, nil, self )

    -- what's left of the cooldown, shrinking clockwise
    local remaining = cooldownRemaining( slotStatus( self, slot ) )
    if remaining > 0 then
        -- text's colour, at the sweep's own alpha
        local textColor = style:Color( "text" )
        local sweepColor = self._drawColor
        sweepColor.r, sweepColor.g, sweepColor.b, sweepColor.a = textColor.r, textColor.g, textColor.b, COOLDOWN_SWEEP_ALPHA * data.fade
        drawWedge( wedgeX, wedgeY, wedgeInner, wedgeOuter, data.startDeg, data.endDeg, gap, sweepColor, 1 - remaining, 1 )

    end

    -- the hold, filling from the middle out, the way it was aimed
    -- in the chosen colour, so it hands straight over to the pick's flash
    if slot == self._holdSlot then
        local fillOuter = Lerp( holdProgress( self ), wedgeInner, wedgeOuter )
        local fillColor = fadedColor( self, style:BackdropColor( "bg", "chosen" ), data.fade )
        drawWedge( wedgeX, wedgeY, wedgeInner, fillOuter, data.startDeg, data.endDeg, gap, fillColor, 0, 1 )

    end
end

local function paintWedges( self, style, centerX, centerY, now )
    local pad, gap = style:Metric( "blockPadding" ), style:Metric( "laneSpacing" )
    local chosenFlash = self._chosenAt and math.Clamp( 1 - ( now - self._chosenAt ) / CHOSEN_FLASH_TIME, 0, 1 ) or 0

    -- lifted ones last, so their piece of the ring goes over their neighbours, not under
    for slot = 1, slotsOnPage( self ) do
        local data = self._slots[slot]
        if data.fade > 0 and not isLifted( data ) then paintWedge( self, style, slot, centerX, centerY, pad, gap, chosenFlash ) end

    end

    for slot = 1, slotsOnPage( self ) do
        local data = self._slots[slot]
        if data.fade > 0 and isLifted( data ) then paintWedge( self, style, slot, centerX, centerY, pad, gap, chosenFlash ) end

    end
end

-- breaks a label between words, to fit maxWidth, and wherever it has a \n
-- a single word too wide keeps its own line, it's never cut
local function wrappedLines( label, font, maxWidth )
    surface.SetFont( font )

    local lines = {}

    for written in string.gmatch( label .. "\n", "(.-)\n" ) do
        local line = ""

        for word in string.gmatch( written, "%S+" ) do
            local candidate = line == "" and word or line .. " " .. word
            if line ~= "" and surface.GetTextSize( candidate ) > maxWidth then
                lines[#lines + 1] = line
                line = word

            else
                line = candidate

            end
        end

        lines[#lines + 1] = line

    end

    return lines

end

local function lineHeight( font )
    surface.SetFont( font )
    local _, height = surface.GetTextSize( "Ag" )

    return height

end

-- each wedge's icon, or its label
-- coloured like a settings row's text, happy or disabled
-- the rest dim while one's hovered
local function paintContents( self, style, centerX, centerY )
    local font = style:Font( LABEL_FONT )
    local pad, gap = style:Metric( "blockPadding" ), style:Metric( "laneSpacing" )
    local spanRad = math.rad( 360 / slotsOnPage( self ) )
    local first = pageRange( self )

    for slot = 1, slotsOnPage( self ) do
        local data = self._slots[slot]
        local item = self._items[first + slot - 1]
        if item and data.fade > 0 then
            local role = style:Color( canPickSlot( self, slot ) and "happy" or "disabled" )
            local color = data.contentColor
            color.r, color.g, color.b, color.a = role.r, role.g, role.b, role.a * data.fade * data.dim

            local x, y = centerX + data.contentX, centerY + data.contentY
            -- Material() hands back the error checkerboard for a missing file, never nil
            if item.icon and not item.icon:IsError() and data.hover < 0.5 then
                local thickness = data.outer - data.inner - pad * 2
                local width = ( data.inner + data.outer ) * 0.5 * spanRad - gap
                local iconSize = math.min( thickness, width ) * ICON_FILL

                surface.SetDrawColor( color )
                surface.SetMaterial( item.icon )
                surface.DrawTexturedRect( x - iconSize * 0.5, y - iconSize * 0.5, iconSize, iconSize )

            else
                -- wrapped to the wedge's width, so it doesn't run under the wedges beside it
                -- the lines are stacked about the wedge's middle
                local width = ( data.inner + data.outer ) * 0.5 * spanRad - gap
                local label = data.hover >= 0.5 and item.hoveredLabel or item.label
                local lines = wrappedLines( label or "", font, width )
                local height = lineHeight( font )
                local top = y - ( #lines - 1 ) * height * 0.5

                for i = 1, #lines do
                    draw.SimpleText( lines[i], font, x, top + ( i - 1 ) * height, color, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER )

                end

            end
        end
    end
end

-- glee_scrollpanel's bar, bent into a second ring inside the first
-- so the mouse wheel reads as the way to page
-- the grip is one page's share of it, page 1 at the top, turning clockwise
local function paintPages( self, style, centerX, centerY, ringInner, fade )
    local pages = pageCount( self )
    if pages <= 1 then return end

    local frameInner, inner, outer, frameOuter = pageRingRadii( style, ringInner )

    style:ArcBackground( centerX, centerY, frameInner, frameOuter, 0, 360, 0, "bgDark", fade, "idle", self )
    style:ArcBackground( centerX, centerY, inner, outer, 0, 360, 0, "bg", fade, "idle", self )

    local gripSpan = 360 / pages
    local gripStart = START_ANGLE - gripSpan * 0.5 + gripSpan * self._pageScroll
    drawWedge( centerX, centerY, inner, outer, gripStart, gripStart + gripSpan, 0, fadedColor( self, style:Color( "happy" ), fade ), 0, 1 )

end

PANEL.Paint = function( self, w, h )
    local style = self:Style()
    local now = RealTime()
    local centerX, centerY = w * 0.5, h * 0.5
    local inner, outer, halfW = radii( self )

    -- the ring and page bar move as one part, the first
    local fade, scale = style:Entrance( self._enteredAt )
    local exitFade, exitScale = exitMotion( self, style, 0 )
    fade, scale = fade * exitFade, scale * exitScale

    layoutSlots( self, style, inner, outer, halfW )

    paintRing( self, style, centerX, centerY, inner * scale, outer * scale, fade )
    paintWedges( self, style, centerX, centerY, now )
    paintContents( self, style, centerX, centerY )
    paintPages( self, style, centerX, centerY, inner * scale, fade )

end

vgui.Register( "glee_wheel", PANEL, "glee_panel" )


-- Flick pick ------------------------------------------------------------------

local OUTER_RADIUS_1080P = 300

terminator_Extras = terminator_Extras or {}

-- make a wheel that's held open on a key, flicked toward a pick, and let go
-- for simple interactions only, a pick that's wrong has to cost nothing, there's no confirming it
-- sizes and centres it, and takes over from the last one, only one's ever up
-- arg1, the wheel, with its items set
-- arg2, optional IN_ enum, eg IN_USE, letting go of it picks. without one, call wheel:Release yourself
function terminator_Extras.glee_FlickPickWheel( wheel, inKey )
    -- on terminator_Extras, so an autorefresh of this file still finds it, a held one holds the mouse
    local old = terminator_Extras.glee_FlickPickedWheel
    if IsValid( old ) then old:Remove() end
    terminator_Extras.glee_FlickPickedWheel = wheel

    local outer = wheel:Style():Scaled( OUTER_RADIUS_1080P )
    wheel:SetSize( outer * 2, outer * 2 )
    wheel:Center()

    wheel:HoldAim( inKey )
    LocalPlayer():EmitSound( "physics/wood/wood_crate_impact_soft3.wav", 50, 200, 0.45 )

end
