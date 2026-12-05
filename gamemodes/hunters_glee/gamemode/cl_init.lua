include( "shared.lua" )
include( "modules/clientsets/cl_clientsets.lua" )
include( "modules/lessons/cl_lessons.lua" )
include( "modules/shop/cl_shopstandards.lua" ) -- has to load almost first
include( "modules/shop/cl_shoppinggui.lua" )
include( "modules/statuseffects/cl_statuseffects.lua" )
include( "modules/cl_winscreen.lua" )
include( "modules/cl_scoreboard.lua" )
include( "modules/cl_obfuscation.lua" )
include( "modules/cl_fallingwind.lua" )
include( "modules/killfeed/cl_killfeedoverride.lua" )
include( "modules/cl_spectateflashlight.lua" )
include( "modules/spawnset/vote/cl_spawnsetvote.lua" )
include( "modules/spawnset/core/cl_spawnsetloader.lua" )
include( "modules/spawnset/seen/cl_seenmiseries.lua" )
include( "modules/spawnset/nominate/cl_spawnsetnominate.lua" )
include( "modules/shopitems/cl_shopgobbler.lua" )
include( "modules/music/cl_music.lua" )
include( "modules/signalstrength/cl_signalstrength.lua" )
include( "modules/thirdpersonflashlight/cl_flashlight.lua" )
include( "modules/decrees/cl_decrees.lua" )
include( "modules/firsttimeplayers/cl_firsttimeplayers.lua" )
include( "modules/firsttimeplayers/cl_spawnprotection.lua" )
include( "modules/firsttimeplayers/cl_gleetings.lua" )

include( "modules/guilt/sh_innocenthalo.lua" ) -- after the status effects

include( "modules/panic/cl_tunnelvision.lua" )
include( "modules/panic/cl_heartattacktunnel.lua" )

include( "modules/modelscale/cl_modelscale.lua" )

include( "modules/escaping/cl_escaping.lua" )
include( "modules/escaping/cl_escapecounts.lua" )

include( "modules/documents/cl_documents.lua" )

include( "modules/banking/cl_banking.lua" )
include( "modules/banking/cl_bankconsent.lua" )

include( "modules/deadplayerfx/cl_souls.lua" )
include( "modules/deadplayerfx/cl_deaddesaturation.lua" )
include( "modules/deadpositions/cl_deadpositions.lua" )

include( "modules/spectatewatching/cl_watchscorer.lua" )
include( "modules/spectatewatching/cl_watchcamera.lua" )

include( "modules/bonemaniphandler/cl_bonemanip.lua" )

include( "modules/contextmenu_widgets/cl_desktopwindowgate.lua" ) -- the widgets gate their icons through it
include( "modules/contextmenu_widgets/cl_banktop.lua" )
include( "modules/contextmenu_widgets/cl_tauntmenu.lua" )
include( "modules/contextmenu_widgets/cl_settingsmenu.lua" )
include( "modules/contextmenu_widgets/cl_guiltchecker.lua" )
include( "modules/contextmenu_widgets/cl_miserynominations.lua" )
include( "modules/contextmenu_widgets/cl_desktopiconbackdrops.lua" )

local GAMEMODE = GAMEMODE or GM

GAMEMODE.GLEE_FONT = "Arial"


if IsValid( terminator_Extras.glee_AutoHidingPanel ) then terminator_Extras.glee_AutoHidingPanel:Remove() end
terminator_Extras.glee_AutoHidingPanel = vgui.Create( "Panel", GetHUDPanel() )
local autoHidingPanel = terminator_Extras.glee_AutoHidingPanel
autoHidingPanel:Dock( FILL )

-- the hud stays one size, the gui scale is for menus
terminator_Extras.glee_SetPanelScale( autoHidingPanel, "fixed" )

cvars.AddChangeCallback( "cl_drawhud", function( _cvarName, _oldValue, newValue )
    local shouldDraw = tobool( newValue )
    if shouldDraw then
        autoHidingPanel:SetVisible( true )

    else
        autoHidingPanel:SetVisible( false )

    end
end, "glee_cl_drawhud_hideplayernames" )

function GetAutoHidingHUDPanel()
    return autoHidingPanel

end

include( "modules/clhud/cl_hudregions.lua" ) -- the rest claim through it, so first
include( "modules/clhud/cl_topleftinfo.lua" )
include( "modules/clhud/cl_bpm.lua" )
include( "modules/clhud/cl_battery.lua" )
include( "modules/clhud/cl_backslot.lua" )
include( "modules/orbitcamera/cl_orbitcamera.lua" )
include( "modules/clhud/cl_plynames.lua" )
include( "modules/clhud/cl_whowespectating.lua" )
include( "modules/clhud/cl_bosshealthbar.lua" )
include( "modules/clhud/cl_voicefeed.lua" ) -- the bottom of the notice feed's stack
include( "modules/clhud/cl_noticefeed.lua" )
include( "modules/voicedebug/cl_voicedebug.lua" )
include( "modules/pickupnotices/cl_pickupnotices.lua" )

include( "modules/glee_christmas/cl_glee_christmas_snow.lua" )


-- from https://github.com/Facepunch/garrysmod/blob/e189f14c088298ca800136fcfcfaf5d8535b6648/garrysmod/lua/includes/modules/killicon.lua#L202
local killIconColor = Color( 255, 80, 0, 255 )
killicon.Add( "glee_skullpickup", "vgui/hud/glee_skullpickup", killIconColor )

local heartbeatVol = CreateClientConVar( "cl_huntersglee_heartbeat_volume", 1, true, false, "Heartbeat sound volume.", 0, 1 )
local baseDoHud = GetConVar( "cl_drawhud" )

fontData = {
    font = GAMEMODE.GLEE_FONT,
    extended = false,
    size = glee_sizeScaled( nil, 40 ),
    weight = 500,
    blursize = 0,
    scanlines = 0,
    antialias = true,
    underline = false,
    italic = false,
    strikeout = false,
    symbol = false,
    rotary = false,
    shadow = true,
    additive = false,
    outline = false,
}
surface.CreateFont( "huntersglee_finestpreyhint", fontData )

-- the RATE YOUR HJEAT BEATS OH GOD HE'S HERE
fontData = {
    font = GAMEMODE.GLEE_FONT,
    extended = false,
    size = glee_sizeScaled( nil, 80 ),
    weight = 500,
    blursize = 0,
    scanlines = 0,
    antialias = true,
    underline = false,
    italic = false,
    strikeout = false,
    symbol = false,
    rotary = false,
    shadow = true,
    additive = false,
    outline = false,
}
surface.CreateFont( "termhuntBPMFont", fontData )

-- triumphant font
fontData = {
    font = GAMEMODE.GLEE_FONT,
    extended = false,
    size = glee_sizeScaled( nil, 50 ),
    weight = 500,
    blursize = 0,
    scanlines = 0,
    antialias = true,
    underline = false,
    italic = false,
    strikeout = false,
    symbol = false,
    rotary = false,
    shadow = true,
    additive = false,
    outline = false,
}
surface.CreateFont( "termhuntTriumphantFont", fontData )

GAMEMODE.currRoundState = GAMEMODE.currRoundState or GAMEMODE.ROUND_SETUP

function GAMEMODE:RoundState()
    return GAMEMODE.currRoundState

end

net.Receive( "glee_roundstate", function()
    local currState = GAMEMODE.currRoundState
    local newState = net.ReadInt( 8 )
    GAMEMODE.currRoundState = newState
    hook.Run( "glee_roundstatechanged", currState, newState )

end )

function GAMEMODE:TranslatedBind( bind )
    local lookedUp = input.LookupBinding( bind )
    if not lookedUp then return end

    local keyCode = input.GetKeyCode( lookedUp )
    -- unbound
    if not keyCode then return end

    local keyName = input.GetKeyName( keyCode )
    local phrase = language.GetPhrase( keyName )

    return true, phrase

end

-- The server can't see anyone's binds, so it writes them as {+reload} and this fills in the key.
--     GAMEMODE:FillBinds( "Hold {+reload} to confirm." ) -- "Hold R to confirm."
function GAMEMODE:FillBinds( text )
    local filled = string.gsub( text, "{(%+[%w_]+)}", function( bind )
        local valid, key = self:TranslatedBind( bind )
        if not valid then return "\"" .. bind .. "\"" end

        return string.upper( key )

    end )

    return filled

end

local unboundHintDuration = 60 -- from first asked, not first shown. Resets each map
local unboundHintsUntil = {}

-- Hint stack hint for an unbound command. Non essential ones return nothing after unboundHintDuration
--     if not valid then return GAMMODE:UnboundHint( "+menu", "You're missing out on the shop...", true ) end
function GAMEMODE:UnboundHint( command, missingOut, essential )
    if not essential then
        unboundHintsUntil[command] = unboundHintsUntil[command] or CurTime() + unboundHintDuration
        if self:UnboundHintSkipped( command ) then return end

    end

    return true, "You don't have the \"" .. command .. "\" command bound.\n" .. missingOut

end

-- Put this in an elseif's condition, a dropped hint returning nothing would block every hint below it
function GAMEMODE:UnboundHintSkipped( command )
    local hintUntil = unboundHintsUntil[command]
    return hintUntil ~= nil and CurTime() > hintUntil

end

local nextBeat = 0

local function beatThink( ply, cur )
    if nextBeat > cur then return end
    local BPM = ply:GetNWInt( "termHuntPlyBPM" )
    local beatTime = math.Clamp( 60 / BPM, 0, 2 )
    local pitch = BPM
    local volume = ( BPM / 200 ) + -0.1
    -- Apply user volume scaling (0..1)
    local volScale = math.Clamp( heartbeatVol:GetFloat(), 0, 1 )
    volume = math.Clamp( volume * volScale, 0, 1 )
    nextBeat = cur + beatTime

    -- return true if you played your own
    if ply:Health() > 0 and not hook.Run( "glee_cl_playheartbeat", ply, pitch, volume ) then
        ply:EmitSound( "hunters_glee/418788_name_heartbeat_single.wav", 100, pitch, volume )

    end

    return true, beatTime

end


-- THE BIG ONE!
-- Calls everything else above
-- Hiding a part of the hud? See "HUD Hooks" in README.md, a new part needs adding there too

local lastDisplayWinners = false

function doGleeHud()
    local ply = LocalPlayer()
    local cur = UnPredictedCurTime()
    local displayWinners = GetGlobalBool( "glee_DisplayWinners", false )

    if displayWinners then
        hook.Run( "glee_cl_paintplayers_stop", ply, cur )
        hook.Run( "glee_paintWinScreen", ply, cur )

    else
        if lastDisplayWinners then
            hook.Run( "glee_winScreenEnded" )
        end
        if not baseDoHud:GetBool() then
            lastDisplayWinners = displayWinners
            return
        end
        hook.Run( "glee_cl_topleftinfo", ply, cur )
        -- after the top left lane claims its space, before the dead and alive huds that dodge these
        hook.Run( "glee_cl_aliveordeadplyhud", ply, cur )

        local spectating = ply:Health() <= 0

        if spectating == true then
            hook.Run( "glee_cl_paintplayers", ply, cur )
            hook.Run( "glee_cl_deadplyhud", ply, cur )

        else
            hook.Run( "glee_cl_paintplayers_whilealive", ply, cur )
            hook.Run( "glee_cl_aliveplyhud", ply, cur )

        end
    end
    lastDisplayWinners = displayWinners

end

-- override HudPaint to remove HUDDrawTargetID hook run
function GM:HUDPaint()
    doGleeHud()
    hook.Run( "HUDDrawPickupHistory" )
    hook.Run( "DrawDeathNotice", 0.85, 0.04 )

end

-- return in it for any addons that check it
hook.Add( "HUDDrawTargetID", "glee_no_targetid", function()
    return true

end )


-- manage heartbeat sounds
local function ClThink()
    local ply = LocalPlayer()
    local cur = UnPredictedCurTime()
    local spectating = ply:Health() <= 0

    if spectating then return end

    local didBeat, interval = beatThink( ply, cur )
    if didBeat then
        hook.Run( "glee_cl_heartbeat", ply, interval )

    end
end
hook.Add( "Think", "termhunt_clthink", ClThink )


-- weird bug where vms show up sometimes i think
hook.Add( "PreDrawViewModel", "glee_dontdrawviewmodelsWHENDEAD", function( _vm, ply )
    if ply:Health() > 0 then return end -- they are alive
    if ( ply:GetObserverMode() == OBS_MODE_IN_EYE ) and IsValid( ply:GetObserverTarget() ) then return end -- spectating another player

    return true -- dont draw vm

end )


-- flash the gmod window!
-- only flash when round ends, and when it goes into active
local oldState = nil
local toFlash = {
    [GAMEMODE.ROUND_ACTIVE]     = true,
    [GAMEMODE.ROUND_LIMBO]      = true,
}

hook.Add( "Think", "termhunt_alertroundchange", function()
    local currState = GAMEMODE:RoundState()
    if oldState == currState then return end
    oldState = currState

    if not toFlash[currState] then return end
    if system.HasFocus() then return end
    system.FlashWindow()

end )

function GAMEMODE:CanShowDefaultHud()
    local ply = LocalPlayer()

    if not ply.MAINSSHOPPANEL then return true end
    if not IsValid( ply.MAINSSHOPPANEL ) then return true end
    if ply.MAINSSHOPPANEL:IsMouseInputEnabled() then return nil end

    return true

end

local function IsSpectatingTerminator()
    local spectateTarget = LocalPlayer():GetObserverTarget()
    if not spectateTarget:IsNextBot() then return nil, spectateTarget end

    return true, spectateTarget

end

hook.Add( "CalcView", "glee_calcview", function( ... )
    local overrideView = hook.Run( "glee_CalcView", ... )
    if overrideView then return overrideView end

    local ply, _, ang, fov = ...
    local isTerm, spectateTarget = IsSpectatingTerminator()
    local mode = ply:GetObserverMode()

    if ply:IsDrivingEntity() then -- yield to driving system
        return

    end

    if mode == OBS_MODE_CHASE and IsValid( spectateTarget ) then
        local pivot
        if spectateTarget.GetShootPos then
            pivot = spectateTarget:GetShootPos()

        else
            pivot = spectateTarget:WorldSpaceCenter()

        end

        ang.r = 0 -- no roll please

        local view = {
            origin = GAMEMODE:GetOrbitOrigin( spectateTarget, pivot, ang ),
            angles = ang,
            fov = fov,
            drawviewer = false,

        }
        return view

    end

    if mode == OBS_MODE_IN_EYE then
        if spectateTarget.InVehicle and spectateTarget:InVehicle() then
            local vehicle = spectateTarget:GetVehicle()
            local eyeAng = spectateTarget:EyeAngles()
            eyeAng = vehicle:WorldToLocalAngles( eyeAng )
            local view = {
                origin = spectateTarget:GetShootPos(),
                angles = eyeAng,
                fov = fov,
                znear = 8,
                drawviewer = false

            }
            return view

        elseif isTerm then
            local termAng
            if spectateTarget.GetEyeAngles then
                termAng = spectateTarget:GetEyeAngles()

            else
                termAng = spectateTarget:GetAngles()

            end

            local forward = termAng:Forward()

            local origin
            if spectateTarget.GetShootPos then
                origin = spectateTarget:GetShootPos()

            else
                origin = spectateTarget:WorldSpaceCenter()

            end

            local view = {
                origin = origin + forward * 15,
                angles = termAng,
                fov = fov,
                znear = 8,
                drawviewer = false

            }
            return view

        end
    end
end )


function GM:OnSpawnMenuOpen() -- when +menu is pressed
    local shouldShop
    local shouldSpawnMenu
    local localPly = LocalPlayer()

    if not localPly:IsAdmin() then
        shouldShop = true

    else
        local canSpawnMenu = hook.Call( "SpawnMenuOpen", self )
        -- q+shift+ctrl to open spawnmenu
        if canSpawnMenu and localPly:KeyDown( IN_DUCK ) and localPly:KeyDown( IN_SPEED ) then
            shouldShop = false
            shouldSpawnMenu = true

        else
            shouldShop = true

        end
    end
    if shouldShop then
        self:ShowShop()

    end
    if shouldSpawnMenu then
        if ( IsValid( g_SpawnMenu ) ) then
            g_SpawnMenu:Open()
            menubar.ParentTo( g_SpawnMenu )
        end

        hook.Call( "SpawnMenuOpened", self )

    end
end

-- misc binds
-- yoinked from darkrp so we do it right
local FKeyBinds = {
    ["noclip"] = "DropCurrentWeapon",
    ["invnext"] = "HandleZoomOut",
    ["invprev"] = "HandleZoomIn",
    ["toggle_zoom"] = "SendFakeInZoom",
    ["gm_showspare2"] = "OpenSettingsMenu"

}

-- the scroll wheel zooms the camera while taunting, rather than switching weapons too
local zoomBinds = {
    ["invnext"] = true,
    ["invprev"] = true,
}

function GM:PlayerBindPress( ply, bind, _, code )
    if FKeyBinds[bind] then
        hook.Call( FKeyBinds[bind], GAMEMODE, code )

    end

    if zoomBinds[bind] and ply:IsPlayingTaunt2() then return true end

end

function GM:DropCurrentWeapon( keyCode )
    if not keyCode then return end
    local name = "glee_dropweaponhold"
    timer.Create( name, 0.05, 0, function()
        if not input.IsButtonDown( keyCode ) then timer.Remove( name ) return end
        net.Start( "glee_dropcurrentweapon" )
        net.SendToServer()

    end )
end

-- spectating someone, or taunting, the scroll wheel zooms the orbit camera, see cl_orbitcamera
local function isOrbiting( ply )
    return IsValid( ply:GetObserverTarget() ) or ply:IsPlayingTaunt2()

end

function GM:HandleZoomIn()
    if not isOrbiting( LocalPlayer() ) then return end
    self:ZoomOrbit( -1 )

end

function GM:HandleZoomOut()
    if not isOrbiting( LocalPlayer() ) then return end
    self:ZoomOrbit( 1 )

end

function GM:SendFakeInZoom()
    local ply = LocalPlayer()
    local following = ply:GetObserverTarget()
    if not IsValid( following ) then return end

    net.Start( "glee_fakeinzoom" )
    net.SendToServer()

end

local ChatCommandAliases = {
    ["!settings"] = "glee_settings_open",
}

hook.Add( "OnPlayerChat", "glee_chatcommandaliases", function( ply, text )
    if ply ~= LocalPlayer() then return end

    local command = ChatCommandAliases[string.lower( string.Trim( text ) )]
    if not command then return end

    RunConsoleCommand( command )

    return false

end )
