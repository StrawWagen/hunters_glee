--[[------------------------------------
    Who you are watching, or what you have taken over, in a box across the top of the
    screen while you are dead.

    A glee_hudbox like the top left lane's, so it reads as the same hud. It is either
    showing who you are watching or it is gone.
    Except while transfixed, then it fades with the camera's grip, in as it tightens, out as you fight it.

    Label and name are painted here rather than set as one string, because they can be
    in different fonts. See nameFontRole.

    It dodges the lane above it, but claims no space of its own.

    Watching the boss the boss bar names, it drops the name and sits in the room the bar
    left above itself.
--]]-------------------------------------

local GAMEMODE = GAMEMODE or GM

local LABEL_FONT = "mediumLarge" -- a font role, the style picks it
local NAME_FONT = "playerName" -- a plain face, level with the label, used if thing we spectating has :Nick

local topPadding = terminator_Extras.defaultHudPaddingFromBottom * 2 -- level with the top left lane
local textPadding = terminator_Extras.glee_Style( "hl2" ):Metric( "blockPadding" )
local gapBelowHud = terminator_Extras.glee_Style( "hl2" ):Metric( "laneSpacing" )

local box

-- A person's typing needs glyphs the style lacks. GetNameOfBot's doesn't
local function nameFontRole()
    if box.watchedHasNick then return NAME_FONT end

    return LABEL_FONT

end

local function createBox()
    if IsValid( box ) then box:Remove() end

    box = vgui.Create( "glee_hudbox", GetAutoHidingHUDPanel() )

    box.label = ""
    box.watched = ""
    box.watchedHasNick = false
    box.gripFade = 1

    local hudboxFade = box.GetFade
    function box:GetFade()
        return hudboxFade( self ) * self.gripFade

    end

    -- the box's content colour, faded. Nothing sets it, so it's the "happy" role
    function box:PaintContent( w, _h, textColor )
        local style = self:Style()
        local labelFont = style:Font( LABEL_FONT )

        draw.SimpleText( self.label, labelFont, w * 0.5, textPadding, textColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP )
        draw.SimpleText( self.watched, style:Font( nameFontRole() ), w * 0.5, textPadding + draw.GetFontHeight( labelFont ), textColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP )

    end
end

hook.Add( "OnGamemodeLoaded", "glee_whowespectating_create", createBox )
if GAMEMODE then createBox() end

-- Two fonts means two measures, so the box can't AutoSize. Matches its padding though:
-- pad * 4 across, pad * 2 down
local function sizeBox()
    local style = box:Style()
    local labelFont = style:Font( LABEL_FONT )
    local nameFont = style:Font( nameFontRole() )

    surface.SetFont( labelFont )
    local labelWidth = surface.GetTextSize( box.label )

    surface.SetFont( nameFont )
    local nameWidth = surface.GetTextSize( box.watched )

    local textHeight = draw.GetFontHeight( labelFont )
    if box.watched ~= "" then
        textHeight = textHeight + draw.GetFontHeight( nameFont )

    end

    box:SetSize( math.max( labelWidth, nameWidth ) + textPadding * 4, textHeight + textPadding * 2 )

end

-- How tall the box is with its name dropped, so the boss bar can leave room for it
function GM:WatchingLabelTall()
    return draw.GetFontHeight( box:Style():Font( LABEL_FONT ) ) + textPadding * 2

end

-- GetNameOfBot's test for a Nick, so the font we choose matches the name it gives
local function hasNick( ent )
    return isfunction( ent.Nick )

end

local transfixedFullyShownAtGrip = 0.5 -- transfixed, the box is fully shown once the camera's grip is this tight, see GM:SpectateWatchingRamp

-- What a dead player is watching, the word for it, and how faded the box showing it is, 0 to 1. Nothing when there's nothing to watch.
-- Driving first: spectate targets don't update while you drive, so that one is stale
function GM:WhoImWatching( ply )
    local driven = ply:GetDrivingEntity()
    if IsValid( driven ) then return driven, "Posessing", 1 end

    if GAMEMODE:IsSpectateWatching() then
        local watched = GAMEMODE:WatchedPerson()
        if IsValid( watched ) then
            local transfixedFade = math.min( GAMEMODE:SpectateWatchingRamp() / transfixedFullyShownAtGrip, 1 )
            return watched, "Transfixed by...", transfixedFade

        end
    end

    local observed = ply:GetObserverTarget()
    if IsValid( observed ) then return observed, "Spectating", 1 end

end

local function hideBox()
    if not IsValid( box ) then return end

    box:SetState( box.STATE_HIDDEN )

end

hook.Add( "glee_cl_deadplyhud", "glee_whowespectating_draw", function( ply, _cur )
    if not IsValid( box ) then return end

    local watched, label, fade = GAMEMODE:WhoImWatching( ply )
    local shouldDraw = hook.Run( "glee_cl_hudshoulddraw", "spectating" ) ~= false
    if not watched or not shouldDraw or not GAMEMODE:CanShowDefaultHud() then
        hideBox()
        return

    end

    -- the boss bar runs first, so this is this frame's answer
    local barsBoss, slotY = GAMEMODE:BossBarShowing()
    local inBossSlot = watched == barsBoss and slotY

    box.label = label
    box.watched = inBossSlot and "" or GAMEMODE:GetNameOfBot( watched )
    box.watchedHasNick = hasNick( watched )
    box.gripFade = fade
    sizeBox()
    box:SetState( box.STATE_NORMAL )

    local x = ScrW() * 0.5 - box:GetWide() * 0.5

    local y = slotY
    if not inBossSlot then
        -- a long Misery name stretches the top left lane out to here, and the lane shrinks
        -- back smoothly as it fades, so this slides rather than snaps
        y = GAMEMODE:ClearHudY( x, topPadding, box:GetWide(), box:GetTall(), gapBelowHud )

    end

    box:SetPos( x, y )

end )

-- The panel keeps painting whether or not glee_cl_deadplyhud runs, and it stops running
-- on a respawn and on the win screen, so both have to put it away
hook.Add( "glee_cl_aliveplyhud", "glee_whowespectating_hide", hideBox )
hook.Add( "glee_paintWinScreen", "glee_whowespectating_hide", hideBox )
