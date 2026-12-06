
local glee_sizeScaled = glee_sizeScaled

local GAMEMODE_URL = "https://steamcommunity.com/sharedfiles/filedetails/?id=2848253104"

local PLY_STATUS_ALIVE = 1
local PLY_STATUS_DEAD = 2
local PLY_STATUS_GRIGORI = 3
local PLY_STATUS_ESCAPED = 4
local PLY_STATUS_ASTRAL = 5

local white = Color( 255, 255, 255 )

local COLOR_BORDER = Color( 0, 0, 40, 150 )
local COLOR_HEADER = Color( 37, 37, 37, 220 )
local COLOR_BACKGROUND = Color( 37, 37, 37, 240 )
local COLOR_BACKGROUND_DARK = Color( 0, 0, 0, 50 )
local COLOR_ACTION_MENU_BACKGROUND = Color( 37, 37, 37, 240 )
local COLOR_BUTTON = Color( 0, 0, 0, 120 )
local COLOR_BUTTON_HOVERED = Color( 73, 73, 73, 255 )
local COLOR_SCROLL_BACKGROUND = Color( 0, 0, 0, 0 )
local COLOR_SCROLL_BAR = Color( 60, 60, 60, 150 )
local COLOR_DIVIDER = white
local COLOR_LOCALPLAYER_NAME = Color( 43, 136, 28 )
local COLOR_SELECTION_ARROW = Color( 80, 80, 100 )

local COLOR_TEXT = white
local COLOR_SERVER = white
local COLOR_TEXT_SCORE = white
local COLOR_TEXT_SKULLS = white
local COLOR_TEXT_GAMEMODE = white

local COLOR_PING_GOOD = Color( 50, 150, 0 )
local COLOR_PING_OKAY = Color( 150, 150, 0 )
local COLOR_PING_BAD = Color( 150, 50, 0 )

local HOVER_SLIDE_AMOUNT = glee_sizeScaled( 30 )
local HOVER_SLIDE_DURATION = 0.1

local SORT_INTERVAL = 5 -- rows jumping under the cursor mid-click is worse than a stale order

local BORDER_RADIUS_ACTION_MENU = glee_sizeScaled( nil, 0 ) -- 2

local HEADER_HEIGHT = 100
local BOARD_WIDTH = 1200
local BOARD_HEIGHT = 720 -- True height gets limited by header + padding + list height. Be sure to adjust LIST_MAX_HEIGHT if this gets changed.
local LIST_MAX_HEIGHT = glee_sizeScaled( nil, 590 )

local PLY_COLORS = {
    [PLY_STATUS_ALIVE] = {
        BG_UNHOVERED = Color( 0, 0, 0, 150 ),
        BG_HOVERED = Color( 60, 60, 60, 255 ),
        NAME = Color( 255, 255, 255 ),
    },
    [PLY_STATUS_DEAD] = {
        BG_UNHOVERED = Color( 85, 0, 0, 150 ),
        BG_HOVERED = Color( 125, 50, 50 ),
        NAME = Color( 255, 200, 200 ),
    },
    [PLY_STATUS_GRIGORI] = {
        BG_UNHOVERED = Color( 75, 75, 0, 150 ),
        BG_HOVERED = Color( 100, 100, 50 ),
        NAME = Color( 255, 255, 200 ),
    },
    [PLY_STATUS_ESCAPED] = {
        BG_UNHOVERED = Color( 0, 55, 75, 150 ),
        BG_HOVERED = Color( 50, 87, 100 ),
        NAME = Color( 200, 255, 255 ),
    },
    [PLY_STATUS_ASTRAL] = {
        BG_UNHOVERED = Color( 55, 0, 75, 150 ),
        BG_HOVERED = Color( 87, 50, 100 ),
        NAME = Color( 235, 200, 255 ),
    },
}

local developer = GetConVar( "developer" )

local PLY_LINE_HEIGHT = glee_sizeScaled( nil, 32 ) -- Adjust the height of player rows and avatars.
local PLY_LINE_SPACING = glee_sizeScaled( nil, 4 )
local PLY_INFO_SPACING = glee_sizeScaled( 100 )
local PLY_INFOS = { -- From right to left on the scoreboard.
    {
        NAME = "Ping",
        GETTER = function( ply )
            local ping = ply:Ping()
            local color = COLOR_PING_GOOD
            if ping >= 80 then color = COLOR_PING_OKAY end
            if ping >= 150 then color = COLOR_PING_BAD end

            return tostring( ping ), color

        end,
    },
    {
        NAME = "Guilt",
        TOOLTIP = "Guilt.\nThe weight of bad deeds.\nEach day, it feels lighter.",
        GETTER = function( ply )
            local _, tierData = GAMEMODE:GetPlysGuiltLevel( ply )
            local days = math.Round( GAMEMODE:GetPersistentGuilt( ply ) )

            return tostring( days ), tierData.color

        end,
        SHOW = function() -- dedi server only, also show if developer 1
            return game.IsDedicated() or developer:GetBool()

        end,
    },
    {
        NAME = "Score",
        TOOLTIP = "Score.\nEither get close to hunters, or game the Shop.",
        GETTER = function( ply )
            return tostring( ply:GetScore() ), COLOR_TEXT_SCORE

        end,
    },
    {
        NAME = "Skulls",
        TOOLTIP = "Skulls.\nEach one is something dead.",
        GETTER = function( ply )
            return tostring( ply:GetSkulls() ), COLOR_TEXT_SKULLS

        end,
    },
    {
        NAME = "Rank",
        GETTER = function( ply )
            local teamID = ply:Team()
            return team.GetName( teamID ), team.GetColor( teamID )

        end,
    },
}

local GAMEMODE_TITLE_HEIGHT = HEADER_HEIGHT * 0.55

local function setupFonts()
    local GM = GM or GAMEMODE
    local theFont = GM.GLEE_FONT or "Arial"
    surface.CreateFont( "ScoreboardServerName", {
        font      = theFont,
        size      = glee_sizeScaled( nil, 30 ),
        weight    = 500,
        shadow    = true,
    } )

    surface.CreateFont( "ScoreboardMapName", {
        font      = theFont,
        size      = glee_sizeScaled( nil, 17 ),
        weight    = 400,
        antialias = false,
    } )

    surface.CreateFont( "ScoreboardGamemodeTitle", {
        font      = theFont,
        size      = glee_sizeScaled( nil, GAMEMODE_TITLE_HEIGHT ),
        weight    = 1000,
        shadow    = true,
    } )

    surface.CreateFont( "ScoreboardInfoCategory", {
        font      = theFont,
        size      = glee_sizeScaled( nil, 18 ),
        weight    = 500,
    } )

    surface.CreateFont( "ScoreboardPlayerCount", {
        font      = theFont,
        size      = glee_sizeScaled( nil, 16 ),
        weight    = 500,
    } )

    surface.CreateFont( "ScoreboardPlayerName", {
        font      = theFont,
        size      = glee_sizeScaled( nil, 22 ),
        weight    = 500,
    } )

    surface.CreateFont( "ScoreboardPlayerInfo", {
        font      = theFont,
        size      = glee_sizeScaled( nil, 17 ),
        weight    = 500,
    } )

    surface.CreateFont( "ScoreboardPlayerAction", {
        font      = theFont,
        size      = glee_sizeScaled( nil, 18 ),
        weight    = 500,
    } )
end

setupFonts()

hook.Add( "glee_rebuildfonts", "glee_scoreboard_setup_fonts", setupFonts )


local plyInfoNudge = 0 -- Additional x offset that needs to be added to ply info in PLAYER_LINE for alignment.
local discordConvar = GetConVar( "glee_discord_url" )


local function isViewingActionsForPly( ply )
    if not IsValid( g_ScoreboardPlyActionMenu ) then return false end
    return g_ScoreboardPlyActionMenu.Player == ply

end

local function copyTextAndNotify( text )
    SetClipboardText( text )
    permaPrint( "Copied; " .. text )

end


-- Trim non-showing player infos.
for i = #PLY_INFOS, 1, -1 do
    local info = PLY_INFOS[i]

    if info.SHOW == false or ( isfunction( info.SHOW ) and not info.SHOW() ) then
        table.remove( PLY_INFOS, i )

    end

end


--
-- A simple context menu for actions to do when clicking on a player in the scoreboard.
--
local PLAYER_ACTION_MENU = {
    Init = function( self )
        self:DockPadding( 0, 0, 0, 0 )
        self:SetSize( glee_sizeScaled( 300, 1000 ) ) -- Large temporary height, gets auto-adjusted in Setup.

        self.HoverSlide = self:Add( "DPanel" )
        self.HoverSlide:SetWidth( 0 )
        self.HoverSlide:Dock( LEFT )

        -- Remove if the player clicks anywhere else. ( HasFocus is broken, have to do it manually )
        hook.Add( "PlayerButtonDown", "glee_scoreboard_pam_autoclose", function( ply, btn )
            if ply ~= LocalPlayer() then return end -- could potentially happen with weird addons
            if btn < MOUSE_FIRST or btn > MOUSE_LAST then return end
            if not IsValid( g_ScoreboardPlyActionMenu ) then return end
            if g_ScoreboardPlyActionMenu:IsHovered() then return end
            if g_ScoreboardPlyActionMenu:IsChildHovered( false ) then return end

            g_ScoreboardPlyActionMenu:Remove()

        end )

        -- Remove listener on panel remove
        local _Remove = self.Remove
        self.Remove = function( s )
            hook.Remove( "PlayerButtonDown", "glee_scoreboard_pam_autoclose" )
            _Remove( s )

        end
    end,

    Setup = function( self, ply )
        self.Player = ply
        if self:Think( self ) == false then return end

        local padding = glee_sizeScaled( nil, 4 )
        local labelHeight = glee_sizeScaled( nil, 24 )

        local function addOption( text, callback )
            local label = self:Add( "DLabel" )
            label:SetFont( "ScoreboardPlayerAction" )
            label:SetTextColor( COLOR_TEXT )
            label:SetHeight( labelHeight )
            label:SetMouseInputEnabled( true )
            label:DockMargin( padding, padding, padding, 0 )
            label:Dock( TOP )

            -- Static vs dynamic text
            if type( text ) == "string" then
                label:SetText( " " .. text )

            else
                local _Think = label.Think
                label.Think = function()
                    if not IsValid( ply ) then return end

                    label:SetText( " " .. text() )
                    _Think( label )

                end
            end

            label.DoClick = function()
                if not IsValid( ply ) then return end
                callback()

            end

            label.Paint = function( _, w, h )
                surface.SetDrawColor( label:IsHovered() and COLOR_BUTTON_HOVERED or COLOR_BUTTON )
                surface.DrawRect( 0, 0, w, h )

            end
        end

        addOption( "Open Steam Profile", function()
            ply:ShowProfile()

        end )

        addOption( "Copy Name", function()
            copyTextAndNotify( ply:Nick() )

        end )

        addOption( "Copy SteamID", function()
            copyTextAndNotify( ply:SteamID() )

        end )

        addOption(
            function()
                return ply:IsMuted() and "Unmute" or "Mute"

            end,
            function()
                ply:SetMuted( not ply:IsMuted() )

            end
        )

        if ply:Alive() and not LocalPlayer():Alive() then
            addOption( "Spectate", function()
                RunConsoleCommand( "glee_spectate_player", ply:UserID() )

            end )
        end

        -- vgui child count is weird. Also :SizeToChildren() is broken, yippee!
        self:SetHeight( ( #self:GetChildren() - 1 ) * ( padding + labelHeight ) + padding )

    end,

    Think = function( self )
        local ply = self.Player

        if not IsValid( ply ) or g_ScoreboardPlyActionMenu ~= self then
            self:Remove()
            return false

        end
    end,

    Paint = function( _, w, h )
        local borderRadius = BORDER_RADIUS_ACTION_MENU

        surface.SetDrawColor( COLOR_BORDER )
        surface.DrawOutlinedRect( 0, 0, w, h, borderRadius )

        surface.SetDrawColor( COLOR_ACTION_MENU_BACKGROUND )
        surface.DrawRect( borderRadius, borderRadius, w - borderRadius * 2, h - borderRadius * 2 )

    end
}

--
-- Convert it from a normal table into a Panel Table based on DPanel
--
PLAYER_ACTION_MENU = vgui.RegisterTable( PLAYER_ACTION_MENU, "DPanel" )


local PLAYER_LINE = {
    Init = function( self )
        local selfObj = self

        self:Dock( TOP )
        self:DockPadding( glee_sizeScaled( 3 ), 0, 0, 0 )
        self:DockMargin( 0, PLY_LINE_SPACING, 0, 0 )
        self:SetHeight( PLY_LINE_HEIGHT + glee_sizeScaled( nil, 4 ) ) -- top/bottom padding
        self:SetMouseInputEnabled( true )
        self:SetText( "" )

        self.HoverSlide = self:Add( "DPanel" )
        self.HoverSlide:SetWidth( 0 )
        self.HoverSlide:Dock( LEFT )
        self.HoverSlide:SetMouseInputEnabled( false )

        self.HoverSlide.Paint = function( _, w, h )
            if not isViewingActionsForPly( selfObj.Player ) then return end

            local tipRadius = glee_sizeScaled( nil, 10 )
            local padding = glee_sizeScaled( 3 )
            local lineThickness = glee_sizeScaled( nil, 6 )
            local lineLength = w - padding * 2 - tipRadius

            draw.NoTexture()
            surface.SetDrawColor( COLOR_SELECTION_ARROW )
            surface.DrawRect( padding, h / 2 - lineThickness / 2, lineLength, lineThickness )
            surface.DrawPoly( {
                { x = padding + lineLength, y = h / 2 - tipRadius },
                { x = padding + lineLength + tipRadius, y = h / 2 },
                { x = padding + lineLength, y = h / 2 + tipRadius },
            } )

        end

        local avatarSize = PLY_LINE_HEIGHT
        local muteSize = glee_sizeScaled( nil, 32 )
        local namePadding = glee_sizeScaled( 8 )

        self.AvatarButton = self:Add( "DPanel" )
        self.AvatarButton:Dock( LEFT )
        self.AvatarButton:SetWidth( avatarSize )
        self.AvatarButton:SetMouseInputEnabled( false )
        self.AvatarButton.Paint = function() end

        self.Avatar = vgui.Create( "AvatarImage", self.AvatarButton )
        self.Avatar:SetSize( avatarSize, avatarSize )
        self.Avatar:SetPos( 0, self:GetTall() / 2 - avatarSize / 2 )
        self.Avatar:SetMouseInputEnabled( false )

        self.Name = self:Add( "DLabel" )
        self.Name:Dock( FILL )
        self.Name:SetPaintBackground( false )
        self.Name:SetFont( "ScoreboardPlayerName" )
        self.Name:DockMargin( namePadding, 0, 0, 0 )
        self.Name:SetContentAlignment( 4 )
        self.Name:SetMouseInputEnabled( false )

        self.MuteHolder = self:Add( "Panel" )
        self.MuteHolder:SetWidth( muteSize )
        self.MuteHolder:Dock( RIGHT )
        self.MuteHolder:DockMargin( 0, 0, PLY_INFO_SPACING * #PLY_INFOS + muteSize + namePadding, 0 )

        self.Mute = self.MuteHolder:Add( "DImageButton" )
        self.Mute.isScoreboardMuteButton = true
        self.Mute:SetSize( muteSize, muteSize )
        self.Mute:SetPos( 0, self:GetTall() / 2 - muteSize / 2 )
        self.Mute:SetTooltip( "Mute/Unmute this player's voicechat\nScroll to adjust volume" )
        self.Mute:SetTooltipDelay( 0 )
    end,

    Setup = function( self, ply )
        self.Player = ply
        self.Avatar:SetPlayer( ply, PLY_LINE_HEIGHT )
        self:Think( self )
    end,

    Think = function( self )
        local ply = self.Player

        if not IsValid( ply ) then
            self:SetZPos( 9999 ) -- Causes a rebuild
            self:Remove()
            return
        end

        if self.PName == nil or self.PName ~= ply:Nick() then
            self.PName = ply:Nick()
            self.Name:SetText( self.PName )
        end

        -- Change the icon of the mute button based on state
        if self.Muted == nil or self.Muted ~= ply:IsMuted() then
            self.Muted = ply:IsMuted()
            if self.Muted then
                self.Mute:SetImage( "icon32/muted.png" )
            else
                self.Mute:SetImage( "icon32/unmuted.png" )
            end

            self.Mute.DoClick = function( _ ) ply:SetMuted( not self.Muted ) end
            self.Mute.OnMouseWheeled = function( s, delta )
                ply:SetVoiceVolumeScale( ply:GetVoiceVolumeScale() + ( delta / 100 * 5 ) )
                s.LastTick = CurTime()
            end

            self.Mute.PaintOver = function( s, w, h )
                if not IsValid( ply ) then return end

                local a = 255 - math.Clamp( CurTime() - ( s.LastTick or 0 ), 0, 3 ) * 255
                if a <= 0 then return end

                draw.RoundedBox( glee_sizeScaled( nil, 4 ), 0, 0, w, h, Color( 0, 0, 0, a * 0.75 ) )
                draw.SimpleText( math.ceil( ply:GetVoiceVolumeScale() * 100 ) .. "%", "DermaDefaultBold", w / 2, h / 2, Color( 255, 255, 255, a ), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER )
            end
        end

        -- Hover slide.
        local hoverProgress = self._hoverProgress or 0
        local slideOut = self:IsHovered() or isViewingActionsForPly( ply )
        local hoverDelta = ( slideOut and 1 or -0.5 ) * FrameTime() / HOVER_SLIDE_DURATION

        hoverProgress = math.Clamp( hoverProgress + hoverDelta, 0, 1 )

        if self._hoverProgress ~= hoverProgress then
            self._hoverProgress = hoverProgress
            self.HoverSlide:SetWidth( hoverProgress * HOVER_SLIDE_AMOUNT )
        end
    end,

    Paint = function( self, w, h )
        local ply = self.Player
        if not IsValid( ply ) then return end

        local status = PLY_STATUS_ALIVE

        if ply:Alive() and ply:HasStatusEffect( "divine_chosen" ) then
            status = PLY_STATUS_GRIGORI
        end

        if not ply:Alive() and ply:HasEscaped() then
            status = PLY_STATUS_ESCAPED
        elseif not GAMEMODE:IsObscured() and not ply:Alive() then
            if ply:HasStatusEffect( "astrallyprojected" ) then
                status = PLY_STATUS_ASTRAL
            else
                status = PLY_STATUS_DEAD
            end
        end

        -- Dynamic background and name color
        local colorInfo = PLY_COLORS[status]
        local hovered = self:IsHovered() -- TODO: Also hovered if name panel is hovered?
        local bgColor = colorInfo[hovered and "BG_HOVERED" or "BG_UNHOVERED"]
        local nameColor = ply == LocalPlayer() and COLOR_LOCALPLAYER_NAME or colorInfo.NAME

        if self._nameColor ~= nameColor then
            self._nameColor = nameColor
            self.Name:SetTextColor( nameColor )
        end

        surface.SetDrawColor( bgColor )
        surface.DrawRect( 0, 0, w, h )

        -- Draw player info
        local x = w - PLY_INFO_SPACING * 0.5 + plyInfoNudge
        local y = h / 2

        for _, info in ipairs( PLY_INFOS ) do
            local str, color = info.GETTER( ply )

            draw.SimpleText( str, "ScoreboardPlayerInfo", x, y, color, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER )
            x = x - PLY_INFO_SPACING
        end
    end,

    DoClick = function( self )
        if IsValid( g_ScoreboardPlyActionMenu ) then g_ScoreboardPlyActionMenu:Remove() end
        g_ScoreboardPlyActionMenu = vgui.CreateFromTable( PLAYER_ACTION_MENU )
        g_ScoreboardPlyActionMenu:SetPos( input.GetCursorPos() )
        g_ScoreboardPlyActionMenu:MakePopup()
        g_ScoreboardPlyActionMenu:SetKeyboardInputEnabled( false )
        g_ScoreboardPlyActionMenu:Setup( self.Player )
    end
}

--
-- Convert it from a normal table into a Panel Table based on DPanel
--
PLAYER_LINE = vgui.RegisterTable( PLAYER_LINE, "DButton" )


--
-- Here we define a new panel table for the scoreboard. It basically consists
-- of a header and a scrollpanel - into which the player lines are placed.
--
local SCORE_BOARD = {
    Init = function( self )
        self.paddingOuter = glee_sizeScaled( nil, GAMEMODE.shopStandards.borderPadding )

        local plyListPadding = glee_sizeScaled( nil, 8 ) -- padding applied to the scrollable player list.
        local headerPadding = glee_sizeScaled( nil, HEADER_HEIGHT * 0.25 ) -- top/bottom padding for header text

        self:SetSize( glee_sizeScaled( BOARD_WIDTH, BOARD_HEIGHT ) )
        self:SetPos( ScrW() / 2 - self:GetWide() / 2, ScrH() / 2 - self:GetTall() / 2 )
        self:DockPadding( self.paddingOuter, 0, self.paddingOuter, 0 )

        -- Header
        self.Header = self:Add( "Panel" )
        self.Header:Dock( TOP )
        self.Header:SetHeight( glee_sizeScaled( nil, HEADER_HEIGHT ) )

        self.Header.Paint = function( _, w, _h )
            draw.SimpleText( GetHostName(), "ScoreboardServerName", w / 2, headerPadding, COLOR_SERVER, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP )

        end

        -- TODO: Replace with a custom image for extra fancy gamemode title?
        self.HeaderLeft = self.Header:Add( "DLabel" )
        self.HeaderLeft:Dock( LEFT )
        self.HeaderLeft:SetWidth( glee_sizeScaled( 300 ) )
        self.HeaderLeft:SetPaintBackground( false )
        self.HeaderLeft:SetContentAlignment( 4 )
        self.HeaderLeft:SetFont( "ScoreboardGamemodeTitle" )
        self.HeaderLeft:SetTextColor( COLOR_TEXT_GAMEMODE )
        self.HeaderLeft:SetText( "" )
        self.HeaderLeft:SetMouseInputEnabled( true )
        self.HeaderLeft:SetTooltip( "Gamemode's Workshop" )
        self.HeaderLeft:SetTooltipDelay( 0 )
        self.HeaderLeft.DoClick = function()
            gui.OpenURL( GAMEMODE_URL )
            permaPrint( "Opened URL; " .. GAMEMODE_URL )

        end
        self.HeaderLeft.Paint = function( s )
            local fontHeight = draw.GetFontHeight( s:GetFont() )
            local gamemodeTextY = s:GetTall() / 2 - fontHeight / 2
            surface.drawShadowedTextBetter( "Hunter's Glee", s:GetFont(), s:GetTextColor(), 0, gamemodeTextY, false )

        end

        -- holder for discord button
        self.HeaderRight = self.Header:Add( "DPanel" )
        self.HeaderRight:Dock( RIGHT )
        self.HeaderRight:SetWidth( glee_sizeScaled( 200 ) )
        self.HeaderRight:SetPaintBackground( false )

        self:InvalidateLayout( true ) -- Update header width from docking

        -- All four labels on one centered row. Widths are dynamic (sized to content in Think).
        -- Layout: [map name] [map mul]  [spawnset name] [spawnset mul]
        local infoLabelH = glee_sizeScaled( nil, 20 )
        self._infoRowY   = self.Header:GetTall() - infoLabelH - headerPadding
        self._infoGapX   = glee_sizeScaled( 6 )  -- gap between a name and its multiplier
        self._groupGapX  = glee_sizeScaled( 20 ) -- gap between the map group and spawnset group


        self.MapLabel = self.Header:Add( "DLabel" )
        self.MapLabel:SetHeight( infoLabelH )
        self.MapLabel:SetPaintBackground( false )
        self.MapLabel:SetContentAlignment( 4 )
        self.MapLabel:SetFont( "ScoreboardMapName" )
        self.MapLabel:SetTextColor( COLOR_TEXT )
        self.MapLabel:SetText( game.GetMap() )
        self.MapLabel:SizeToContents()
        self.MapLabel:SetMouseInputEnabled( true )
        self.MapLabel:SetTooltip( "" )
        self.MapLabel:SetTooltipDelay( 0 )
        self.MapLabel.DoClick = function()
            copyTextAndNotify( game.GetMap() )

        end

        self.MapMultiplierLabel = self.Header:Add( "DLabel" )
        self.MapMultiplierLabel:SetHeight( infoLabelH )
        self.MapMultiplierLabel:SetPaintBackground( false )
        self.MapMultiplierLabel:SetContentAlignment( 4 )
        self.MapMultiplierLabel:SetFont( "ScoreboardMapName" )
        self.MapMultiplierLabel:SetTextColor( COLOR_TEXT )
        self.MapMultiplierLabel:SetText( "" )
        self.MapMultiplierLabel:SetMouseInputEnabled( true )
        self.MapMultiplierLabel:SetTooltipDelay( 0 )

        self.SpawnSetLabel = self.Header:Add( "DLabel" )
        self.SpawnSetLabel:SetHeight( infoLabelH )
        self.SpawnSetLabel:SetPaintBackground( false )
        self.SpawnSetLabel:SetContentAlignment( 4 )
        self.SpawnSetLabel:SetFont( "ScoreboardMapName" )
        self.SpawnSetLabel:SetTextColor( COLOR_TEXT )
        self.SpawnSetLabel:SetText( "" )
        self.SpawnSetLabel:SetMouseInputEnabled( true )
        self.SpawnSetLabel:SetTooltipDelay( 0 )

        self.SpawnSetMultiplierLabel = self.Header:Add( "DLabel" )
        self.SpawnSetMultiplierLabel:SetHeight( infoLabelH )
        self.SpawnSetMultiplierLabel:SetPaintBackground( false )
        self.SpawnSetMultiplierLabel:SetContentAlignment( 4 )
        self.SpawnSetMultiplierLabel:SetFont( "ScoreboardMapName" )
        self.SpawnSetMultiplierLabel:SetTextColor( COLOR_TEXT )
        self.SpawnSetMultiplierLabel:SetText( "" )
        self.SpawnSetMultiplierLabel:SetMouseInputEnabled( true )
        self.SpawnSetMultiplierLabel:SetTooltipDelay( 0 )

        self.EscapeMultiplierLabel = self.Header:Add( "DLabel" )
        self.EscapeMultiplierLabel:SetHeight( infoLabelH )
        self.EscapeMultiplierLabel:SetPaintBackground( false )
        self.EscapeMultiplierLabel:SetContentAlignment( 4 )
        self.EscapeMultiplierLabel:SetFont( "ScoreboardMapName" )
        self.EscapeMultiplierLabel:SetTextColor( COLOR_TEXT )
        self.EscapeMultiplierLabel:SetText( "" )
        self.EscapeMultiplierLabel:SetMouseInputEnabled( true )
        self.EscapeMultiplierLabel:SetTooltipDelay( 0 )

        -- Screen order, left to right; mul is optional. These labels aren't docked,
        -- Think sizes and positions them every frame.
        self.InfoGroups = {
            { main = self.MapLabel,      mul = self.MapMultiplierLabel },
            { main = self.SpawnSetLabel, mul = self.SpawnSetMultiplierLabel },
            { main = self.EscapeMultiplierLabel },
        }


        local discordSize = glee_sizeScaled( nil, 32 )
        self.Header:InvalidateLayout( true )
        self.DiscordButton = self.HeaderRight:Add( "DImageButton" )
        self.DiscordButton:SetPos( self.HeaderRight:GetWide() - discordSize * 2.25, self.HeaderRight:GetTall() / 2 - discordSize / 2 )
        self.DiscordButton:SetImage( "icon32/glee_discord_32.png" )
        self.DiscordButton:SetSize( discordSize, discordSize )
        self.DiscordButton:SetVisible( false )
        self.DiscordButton:SetTooltip( "Join the server's Discord" )
        self.DiscordButton:SetTooltipDelay( 0 )

        if discordSize ~= 32 then
            self.DiscordButton:SetStretchToFit( true )

        end

        self.DiscordButton.DoClick = function()
            local url = discordConvar:GetString()
            if url == "" then return end

            gui.OpenURL( url )
            permaPrint( "Opened URL; " .. url )

        end

        self.CategoryLabelHolder = self:Add( "Panel" )
        self.CategoryLabelHolder:SetHeight( glee_sizeScaled( nil, 40 ) )
        self.CategoryLabelHolder:DockPadding( plyListPadding, plyListPadding * 2, plyListPadding, plyListPadding )
        self.CategoryLabelHolder:Dock( TOP )

        local function applyPlyInfoProperties( label )
            label:SetPaintBackground( false )
            label:SetContentAlignment( 2 )
            label:SetFont( "ScoreboardInfoCategory" )
            label:SetTextColor( COLOR_TEXT )
            label:SetWidth( PLY_INFO_SPACING )
            label:DockMargin( 0, 0, 0, 0 )

        end

        self.PlyCountLabel = self.CategoryLabelHolder:Add( "DLabel" )
        applyPlyInfoProperties( self.PlyCountLabel )
        self.PlyCountLabel:SetContentAlignment( 5 )
        self.PlyCountLabel:SetText( "Players" )
        self.PlyCountLabel:Dock( LEFT )

        for _, info in ipairs( PLY_INFOS ) do
            local label = self.CategoryLabelHolder:Add( "DLabel" )
            applyPlyInfoProperties( label )
            label:SetContentAlignment( 5 )
            label:SetText( info.NAME )
            label:Dock( RIGHT )

            if info.TOOLTIP then
                label:SetTooltip( info.TOOLTIP )
                label:SetTooltipDelay( 0 )
                label:SetMouseInputEnabled( true )

            end
        end


        -- Player list
        local scoreCornerRadius = glee_sizeScaled( nil, 4 )

        self.Scores = self:Add( "DScrollPanel" )
        self.Scores:DockPadding( 0, 0, 0, 0 )
        self.Scores:GetCanvas():DockPadding( plyListPadding, plyListPadding - PLY_LINE_SPACING, plyListPadding, plyListPadding )
        self.Scores:Dock( TOP )

        self.Scores.Paint = function( _, w, h )
            draw.RoundedBox( scoreCornerRadius, 0, 0, w, h, COLOR_BACKGROUND_DARK )

        end


        -- Scroll secret stuff
        -- only triggers if server has many people online
        local scrollSecretReq = 50
        local scrollSecretDecay = 5

        local scrollSecretTime = CurTime()
        local scrollSecretVal = 0

        local function scrollSecretClear()
            scrollSecretVal = 0
            scrollSecretTime = CurTime()

            if IsValid( self.Scores.ScrollSecret ) then
                self.Scores.ScrollSecret:Remove()
                self.Scores.ScrollSecret = nil

            end
        end

        local function scrollSecretDone()
            if IsValid( self.Scores.ScrollSecret ) then return end

            local plyPanel = self.Scores:GetCanvas():GetChildren()[1]
            local height = plyPanel:GetTall()
            local leftPadding = plyPanel:GetDockPadding()

            local panel = self.Scores:Add( "DPanel" )
            self.Scores.ScrollSecret = panel
            panel:Dock( TOP )
            panel:SetHeight( height )
            panel:SetZPos( -32768 )
            panel.Paint = function() end

            local btn = panel:Add( "DImageButton" )
            btn:SetImage( "icon32/glee_two_lemons_32.png" )
            btn:SetPos( leftPadding, height / 2 - 32 / 2 )
            btn:SizeToContents()
            btn:SetTooltip( "Scoreboard made by Two Lemons" )
            btn:SetTooltipDelay( 1 )
            btn.DoClick = function()
                local url = "https://github.com/legokidlogan"
                gui.OpenURL( url )
                permaPrint( "Opened URL; " .. url )

            end
        end

        local function scrollSecretDelta( delta )
            if delta <= 0 then
                scrollSecretClear()
                return

            end

            local now = CurTime()
            local timeSince = now - scrollSecretTime

            if timeSince >= 1 then
                scrollSecretClear()
                return

            end

            scrollSecretVal = math.max( 0, scrollSecretVal + delta - timeSince * scrollSecretDecay )
            scrollSecretTime = now

            if scrollSecretVal >= scrollSecretReq then
                scrollSecretDone()

            end
        end


        -- Don't scroll when mouse-wheeling a mute button, since it has special behavior.
        local _OnMouseWheeled = self.Scores.OnMouseWheeled
        self.Scores.OnMouseWheeled = function( s, delta )
            local hov = vgui.GetHoveredPanel()
            if not hov then return end
            if hov.isScoreboardMuteButton then return end

            scrollSecretDelta( delta )
            _OnMouseWheeled( s, delta )

        end

        local scrollBar = self.Scores:GetVBar()
        scrollBar:SetHideButtons( true )
        scrollBar:SetWidth( glee_sizeScaled( 10 ) )

        scrollBar.Paint = function( _, w, h )
            surface.SetDrawColor( COLOR_SCROLL_BACKGROUND )
            surface.DrawRect( 0, 0, w, h )

        end

        local scrollBarGrip = scrollBar.btnGrip

        scrollBarGrip.Paint = function( _, w, h )
            draw.RoundedBox( glee_sizeScaled( 6 ), 0, 0, glee_sizeScaled( w - 2 ), h, COLOR_SCROLL_BAR )

        end
    end,

    PerformLayout = function( _self )
    end,

    Paint = function( self, w, h )
        local headerHeight = self.Header:GetTall()

        surface.SetDrawColor( COLOR_BORDER )
        surface.DrawOutlinedRect( 0, 0, w, h, 0 )

        surface.SetDrawColor( COLOR_HEADER )
        surface.DrawRect( 0, 0, w, headerHeight )

        local dividerWidth = glee_sizeScaled( nil, 1080 )
        dividerWidth = dividerWidth / GAMEMODE.shopStandards.whiteIdentifierLineWidthDiv

        local boardBackTopY = headerHeight + dividerWidth
        local _, boardBackTopYGlobal = self:LocalToScreen( 0, boardBackTopY )
        local _, scoresBottomYGlobal = self.Scores:LocalToScreen( 0, self.Scores:GetTall() )
        local bgHeight = scoresBottomYGlobal - boardBackTopYGlobal + self.paddingOuter

        surface.SetDrawColor( COLOR_BACKGROUND )
        surface.DrawRect( 0, boardBackTopY, w, bgHeight )

        surface.SetDrawColor( COLOR_DIVIDER )
        surface.DrawRect( 0, headerHeight, w, dividerWidth )

    end,

    -- Order by skulls, then score.
    -- ZPos is a 16 bit int, so rank them rather than using the skull count directly, big counts overflowed to the bottom
    SortEntries = function( _self )
        local sorted = player.GetAll()
        table.sort( sorted, function( a, b )
            local aSkulls, bSkulls = a:GetSkulls(), b:GetSkulls()
            if aSkulls ~= bSkulls then return aSkulls > bSkulls end
            return a:GetScore() > b:GetScore()

        end )
        for rank, ply in ipairs( sorted ) do
            if not IsValid( ply.ScoreEntry ) then continue end
            ply.ScoreEntry:SetZPos( rank )

        end
    end,

    Think = function( self )
        local panelCreated = false

        -- Loop through each player, and if one doesn't have a score entry - create it.
        for _, ply in ipairs( player.GetAll() ) do
            if IsValid( ply.ScoreEntry ) then continue end

            local entry = vgui.CreateFromTable( PLAYER_LINE, self.Scores )

            ply.ScoreEntry = entry
            entry:Setup( ply )
            entry:Dock( TOP )

            panelCreated = true

        end

        -- a fresh entry has no rank yet, so it can't wait for the interval
        if panelCreated or ( self._nextSort or 0 ) < CurTime() then
            self._nextSort = CurTime() + SORT_INTERVAL
            self:SortEntries()

        end

        local plyCount = player.GetCount()

        if panelCreated or plyCount ~= self._plyCount then
            self._plyCount = plyCount
            self.PlyCountLabel:SetText( "Players: " .. plyCount .. "/" .. game.MaxPlayers() )

            -- Resize Scores to fit its contents, to a limit.
            self.Scores:GetCanvas():InvalidateLayout( true ) -- Resize to fit contents
            self.Scores:SetHeight( math.min( self.Scores:GetCanvas():GetTall(), LIST_MAX_HEIGHT ) )
            self.Scores:PerformLayout() -- Update VBar

            -- Calculate info nudge, since the scrollbar pushes things over a little.
            local scrollBar = self.Scores:GetVBar()
            plyInfoNudge = scrollBar.Enabled and scrollBar:GetWide() or 0

        end

        local tooltip = os.date( "!Map uptime: %H:%M:%S", CurTime() ) .. "\nLeft click to copy map"
        self.MapLabel:SetTooltip( tooltip )
        self.DiscordButton:SetVisible( discordConvar:GetString() ~= "" )

        -- Escape multiplier labels
        local currentMap      = game.GetMap()
        local currentSpawnset = GetGlobalString( "GLEE_SpawnSetName", "" )

        local mulRequest = { { isSpawnset = false, key = currentMap } }
        if currentSpawnset ~= "" then
            mulRequest[#mulRequest + 1] = { isSpawnset = true, key = currentSpawnset }

        end
        GAMEMODE:RequestEscapeMultipliers( mulRequest )

        local mapMul,       mapEscaped,         mapRemained         = GAMEMODE:GetMapsEscapeMultiplier( currentMap )
        local spawnsetMul,  spawnsetEscaped,    spawnsetRemained    = GAMEMODE:GetSpawnsetsEscapeMultiplier( currentSpawnset )
        spawnsetEscaped  = spawnsetEscaped or 0 -- unsynced, it's requested above
        spawnsetRemained = spawnsetRemained or 0

        local mapEscapedYap
        if mapEscaped <= 0 then
            mapEscapedYap = "Nobody has escaped."

        elseif mapEscaped <= 1 then
            mapEscapedYap = "One soul has escaped."

        else
            mapEscapedYap = string.format( "%d souls have escaped.", mapEscaped )

        end

        local mapRemainedYap
        if mapRemained <= 0 then
            mapRemainedYap = "This map has claimed no souls."

        elseif mapRemained <= 1 then
            mapRemainedYap = "Yet it has claimed one soul."

        else
            mapRemainedYap = string.format( "%d souls have perished.", mapRemained )

        end

        local mapMulTip = table.concat( {
            "Escape reward multiplier for this map.\n",
            "Higher = players escape here less often, so escaping is worth more.\n",
            mapEscapedYap .. "\n",
            mapRemainedYap,
        } )
        self.MapMultiplierLabel:SetTooltip( mapMulTip )

        local setEscapedYap
        if spawnsetEscaped <= 0 then
            setEscapedYap = "Nobody has escaped this Misery."

        elseif spawnsetEscaped <= 1 then
            setEscapedYap = "One soul has escaped this Misery."

        else
            setEscapedYap = string.format( "%d souls have escaped this Misery.", spawnsetEscaped )

        end

        local setRemainedYap
        if spawnsetRemained <= 0 then
            setRemainedYap = "This Misery has claimed no souls."

        elseif spawnsetRemained <= 1 then
            setRemainedYap = "One soul has been claimed by this Misery."

        else
            setRemainedYap = string.format( "%d souls have perished to this Misery.", spawnsetRemained )

        end

        local spawnsetMulTip = table.concat( {
            "Escape reward multiplier for this Misery.\n",
            "Higher = players escape this Misery less often, so escaping is worth more.\n",
            setEscapedYap .. "\n",
            setRemainedYap,
        } )
        self.SpawnSetMultiplierLabel:SetTooltip( spawnsetMulTip )

        local mapMulText = math.Round( mapMul, 2 ) .. "x"
        self.MapMultiplierLabel:SetText( mapMulText )

        local spawnsetPrettyName  = GAMEMODE:GetPrettyNameOfSpawnSet( currentSpawnset )
        local spawnsetDescription = GAMEMODE:GetSpawnSetDescription()
        local spawnsetTooltip     = spawnsetDescription .. "\nLeft click to copy identifier"
        self.SpawnSetLabel:SetText( spawnsetPrettyName )
        self.SpawnSetLabel:SetTooltip( spawnsetTooltip )
        self.SpawnSetLabel.DoClick = function()
            copyTextAndNotify( currentSpawnset )

        end

        local spawnsetMulText = spawnsetMul and math.Round( spawnsetMul, 2 ) .. "x" or "?x"
        self.SpawnSetMultiplierLabel:SetText( spawnsetMulText )

        local fullEscapeMul, escapeMapMul, escapeSpawnsetMul = GAMEMODE:GetEscapeMultiplier()
        if fullEscapeMul then
            local roundedMap = math.Round( escapeMapMul, 2 )
            local roundedSpawnset = math.Round( escapeSpawnsetMul, 2 )
            local escapeMul = math.Round( fullEscapeMul, 2 )

            local me = LocalPlayer()
            local escapeMulTipParts = {
                "Escape Multiplier\n",
                "Map " .. roundedMap .. "x, multiplied by Misery " .. roundedSpawnset .. "x = " .. escapeMul .. "x\n",
                "Your escape reward is multiplied by this",
            }
            if me:HasBankItem( "skull_gains" ) then
                table.insert( escapeMulTipParts, ", and so are your skulls, with Skull Gains" )

            end
            table.insert( escapeMulTipParts, "." )

            if me:HasBankItem( "gleeful_envoy" ) then
                local baseMul = GAMEMODE:GetEnvoyBaseMultiplier()
                local addedMul = GAMEMODE:GetEnvoyAddedMultiplier()
                table.Add( escapeMulTipParts, {
                    "\n\nEnvoy's Boon\n",
                    "If any Prospective Account Holders escape, yours is raised to at least " .. baseMul .. "x,\n",
                    "then " .. addedMul .. "x is added for each of them.",
                } )

            end

            self.EscapeMultiplierLabel:SetText( "= " .. escapeMul .. "x" )
            self.EscapeMultiplierLabel:SetTooltip( table.concat( escapeMulTipParts ) )

        else
            self.EscapeMultiplierLabel:SetText( "" )

        end

        local infoGapX  = self._infoGapX
        local groupGapX = self._groupGapX
        local infoRowY  = self._infoRowY

        -- An empty label sizes to zero wide, so a group with no text drops out of the
        -- row entirely, gap included.
        local activeGroups = {}
        local groupTotalW  = 0

        for _, group in ipairs( self.InfoGroups ) do
            group.main:SizeToContents()

            local groupW = group.main:GetWide()

            if group.mul then
                group.mul:SizeToContents()

                if group.mul:GetWide() > 0 then
                    groupW = groupW + infoGapX + group.mul:GetWide()

                end
            end

            if groupW > 0 then
                activeGroups[#activeGroups + 1] = group
                groupTotalW = groupTotalW + groupW

            end
        end

        groupTotalW = groupTotalW + groupGapX * math.max( #activeGroups - 1, 0 )

        local curX = self.Header:GetWide() / 2 - groupTotalW / 2

        for i, group in ipairs( activeGroups ) do
            group.main:SetPos( curX, infoRowY )
            curX = curX + group.main:GetWide()

            if group.mul and group.mul:GetWide() > 0 then
                curX = curX + infoGapX
                group.mul:SetPos( curX, infoRowY )
                curX = curX + group.mul:GetWide()

            end

            if i < #activeGroups then
                curX = curX + groupGapX

            end
        end
    end
}

SCORE_BOARD = vgui.RegisterTable( SCORE_BOARD, "EditablePanel" )


-- auto-refresh
if IsValid( g_Scoreboard ) then
    g_Scoreboard:Remove()
    g_Scoreboard = nil

    for _, ply in ipairs( player.GetAll() ) do
        if IsValid( ply.ScoreEntry ) then
            ply.ScoreEntry:Remove()
            ply.ScoreEntry = nil

        end
    end
end

if IsValid( g_ScoreboardPlyActionMenu ) then
    g_ScoreboardPlyActionMenu:Remove()
    g_ScoreboardPlyActionMenu = nil

end


--[[---------------------------------------------------------
    Name: gamemode:ScoreboardShow( )
    Desc: Sets the scoreboard to visible
-----------------------------------------------------------]]
function GM:ScoreboardShow()
    if not IsValid( g_Scoreboard ) then
        g_Scoreboard = vgui.CreateFromTable( SCORE_BOARD )

    end

    if IsValid( g_Scoreboard ) then
        g_Scoreboard:Show()
        g_Scoreboard:MakePopup()
        g_Scoreboard:SetKeyboardInputEnabled( false )

    end
end

--[[---------------------------------------------------------
    Name: gamemode:ScoreboardHide( )
    Desc: Hides the scoreboard
-----------------------------------------------------------]]
function GM:ScoreboardHide()
    if IsValid( g_Scoreboard ) then
        g_Scoreboard:Hide()

    end

    if IsValid( g_ScoreboardPlyActionMenu ) then
        g_ScoreboardPlyActionMenu:Remove()

    end
end

--[[---------------------------------------------------------
    Name: gamemode:HUDDrawScoreBoard( )
    Desc: If you prefer to draw your scoreboard the stupid way (without vgui)
-----------------------------------------------------------]]
function GM:HUDDrawScoreBoard()
end