--[[------------------------------------
    The voice feed, everyone you can hear talking, in thin rows under the notice feed.
    It replaces gmod's voice panels, they clashed with the rest of the hud.

    One glee_voicebox per talker, newest at the bottom.
    Everyone else's has their name and avatar.
    Someone who hasn't loaded in yet has no avatar, gmod hasn't told us who they are.
    A dead talker's row is in soulthought, it's a voice from beyond, wherever you are.
    A living talker's is in hl2, even to the dead.
    Rows swell, shake and light up with how loud someone is, and go crazy when they're screaming.

    Yours says who hears you instead, while you talk and after a chat message.
    Talking always wins, so a message mid speech doesn't show.
    What it says is all in MESSAGES.

    It's "voiceFeed" to glee_cl_hudshoulddraw.

    Start at GM:PlayerStartVoice, every row comes from it, and your chat messages.
    gmod's PlayerEndVoice isn't trusted, a muted talker may never send one, so rows check for themselves.
    cl_noticefeed.lua's layout runs GM:LayoutVoiceFeed every frame, and stacks the notices on top.
--]]-------------------------------------

local GAMEMODE = GAMEMODE or GM

local FONT = "medium"
local NAME_FONT = "playerNameMedium" -- a plain face, a dead talker's row is in soulthought's
local DESCRIPTION_FONT = "noticeDescription"
local HOLD_TIME = 1.5 -- seconds a row stays after they stop, so the pauses between words don't bounce the stack
local FADE_SPEED = 510 -- alpha lost per second, out of 255
local ALMOST_FADED = 25 -- below this alpha the gap a fading row leaves starts closing, as in cl_noticefeed

local RISE_SPEED = 12 -- loudness gained per second, out of 1. Fast, so it keeps up with a word
local FALL_SPEED = 3 -- slower, raw voice volume jumps around every frame

local QUIETEST_LOUDEST = 0.05 -- the loudest heard never drifts below this, or a whisper would go crazy
local LOUDEST_FORGET = 0.1 -- of the loudest heard, forgotten each minute, so one screamer doesn't make everyone after look quiet forever

local CONFIRM_TIME = 10 -- seconds your own talking is taken on your client's word, see serverAgrees

local SENT_TIME = 2-- seconds your row stays solid after a chat message, before it fades
local SENT_JOLT = 0.6 -- loudness a message gives your row, under glee_voicebox's crazy

local UNKNOWN_NAME = "Someone" -- not loaded in yet, gmod hasn't sent us who they are

local DEAD_CHANNEL = 666 -- the radio channel the dead are on, see termhunt_radio
local LISTENER_CHECK_EVERY = 0.5 -- seconds


-- ---------------------------------------------------------------------------
-- What your row says
-- ---------------------------------------------------------------------------

-- The icon for each, talking or a chat message
local ICONS = {
    talking = "voice/icntlk_pl", -- the engine's own "you're talking" icon
    chat = "vgui/hud/icon_commentary",
}

-- Each situation, then what your row says talking and after a chat message: { top line, under it }.
-- The living's are the hud reporting what it did, the dead's are in soulthought, and read like it.
-- \n for another line, nil for none. Which situation you're in is worked out in situationOf
local MESSAGES = {
    -- proximity chat's off, everyone hears everyone
    broadcastAlive = {
        talking = { "TRANSMITTING", "ALL RECEIVERS" },
        chat = { "MESSAGE SENT", "ALL RECEIVERS" },
    },
    broadcastDead = {
        talking = { "Speaking...", "Everyone hears you..." },
        chat = { "Sent...", "Everyone reads you..." },
    },

    -- heard nearby. Chat from the living is seen by everyone, see GM:PlayerCanSeePlayersChat
    alive = {
        talking = { "SPEAKING", "RADIO OFF, LOCAL ONLY" },
        chat = { "MESSAGE SENT", "ALL RECEIVERS" },
    },
    -- anyone on your channel, wherever they are
    aliveOnRadio = {
        talking = { "TRANSMITTING", "RADIO ON, GLOBAL" },
        chat = { "MESSAGE SENT", "ALL RECEIVERS" },
    },
    -- on the dead's channel, they hear you too
    aliveOnSoulsChannel = {
        talking = { "TRANSMITTING", "UNBODIED SOULS" },
        chat = { "MESSAGE SENT", "ALL RECEIVERS" },
    },

    -- only the dead, and anyone alive on their channel
    dead = {
        talking = { "Speaking...", "Unbodied Souls hear you..." },
        chat = { "Sent...", "Unbodied Souls read you..." },
    },
    deadOverheard = {
        talking = { "Speaking...", "Unbodied Souls hear you...\nSomeone alive listens in..." },
        chat = { "Sent...", "Unbodied Souls read you...\nSomeone alive reads along..." },
    },
}


-- ---------------------------------------------------------------------------
-- The rows that are up
-- ---------------------------------------------------------------------------

-- an autorefresh would orphan the old boxes
for _, row in ipairs( terminator_Extras.gleeHud_VoiceRows or {} ) do
    if IsValid( row.box ) then row.box:Remove() end

end
terminator_Extras.gleeHud_VoiceRows = {}

local rows = terminator_Extras.gleeHud_VoiceRows -- oldest first

local function findRow( index )
    for _, row in ipairs( rows ) do
        if row.index == index then return row end

    end
end

local function newRow( index )
    local box = vgui.Create( "glee_voicebox", GetAutoHidingHUDPanel() )
    box:SetDescriptionFont( DESCRIPTION_FONT )
    box:SetFadeSpeed( FADE_SPEED )
    box:SetDoFadeDelays( false )
    box:SetContentColor( "text" )
    box:SetState( box.STATE_NORMAL )

    local row = {
        index = index,
        box = box,
        lastHeard = -math.huge,
        sentAt = -math.huge, -- your last chat message, only ever set on your row
        loudness = 0,
        talkingSince = nil, -- your row's, see serverAgrees
        text = nil, -- what the box was last given, so it isn't rewrapped every frame
        font = nil, -- the same, FONT or NAME_FONT
        situation = nil, -- your row's key in MESSAGES
        kind = nil, -- and in ICONS, "talking" or "chat"
        style = nil,
    }
    rows[#rows + 1] = row

    return row

end

--[[---------------------------------------------------------
    GM:PlayerStartVoice
    Puts the talker in the voice feed, or keeps their row up.
    @param ply: Who's talking. NULL when they haven't loaded in yet.
    @param plyIndex: Their entity index, from August 2026 always given.
    @return: None
--]]---------------------------------------------------------
function GM:PlayerStartVoice( ply, plyIndex )
    local index = plyIndex
    if not index and IsValid( ply ) then index = ply:EntIndex() end
    if not index then return end

    local row = findRow( index ) or newRow( index )
    row.lastHeard = CurTime()

end

-- only once it's come back from the server, so a message that was never sent doesn't show
hook.Add( "OnPlayerChat", "glee_voicefeed_sent", function( ply )
    local me = LocalPlayer()
    if ply ~= me then return end

    local index = me:EntIndex()
    local row = findRow( index ) or newRow( index )
    row.sentAt = CurTime()
    row.loudness = math.max( row.loudness, SENT_JOLT )

end )


-- ---------------------------------------------------------------------------
-- How loud they are
-- ---------------------------------------------------------------------------

-- Your client can get stuck thinking you're talking, when no voice is going out at all.
-- It predates the voice feed, gmod's own voice panels stuck the same way.
-- So past CONFIRM_TIME of talking, the server has to have heard you lately too, see sh_voicestats.lua
local function serverAgrees( row, ply, talking )
    if not talking then
        row.talkingSince = nil
        return false

    end

    local now = CurTime()
    row.talkingSince = row.talkingSince or now
    if now - row.talkingSince <= CONFIRM_TIME then return true end

    return now - ply:GetLastSpokeTime() <= CONFIRM_TIME

end

-- talking, and how loud, 0 to 1. The engine's volume, by entity when it can, by index when it's NULL
local function hearing( row, ply )
    if IsValid( ply ) then
        if ply:IsMuted() then return false, 0 end

        if ply == LocalPlayer() and not serverAgrees( row, ply, ply:IsSpeaking() ) then return false, 0 end

        return ply:IsSpeaking(), ply:VoiceVolume()

    end

    local talking, volume = util.IsPlayerSpeaking( row.index )
    return talking, volume or 0

end

-- voice volume runs small, so it's out of the loudest heard lately.
-- Whoever's loudest goes crazy at their peak, see glee_voicebox.lua
local loudestHeard = QUIETEST_LOUDEST

-- for the debug overlay, see cl_voicedebug.lua
function GM:GetVoiceFeedLoudest()
    return loudestHeard

end

local function forgetLoudest()
    local forget = loudestHeard * LOUDEST_FORGET / 60 * RealFrameTime()
    loudestHeard = math.max( QUIETEST_LOUDEST, loudestHeard - forget )

end

local function updateLoudness( row, talking, volume )
    local raw = 0
    if talking then
        loudestHeard = math.max( loudestHeard, volume )
        raw = volume / loudestHeard

    end

    local speed = raw > row.loudness and RISE_SPEED or FALL_SPEED
    row.loudness = math.Approach( row.loudness, raw, speed * RealFrameTime() )
    row.box:SetLoudness( row.loudness )

end


-- ---------------------------------------------------------------------------
-- What a row shows
-- ---------------------------------------------------------------------------

-- nil if it doesn't load, the row just goes without
local function icon( path )
    local loaded = terminator_Extras.glee_MaterialIcon( path )
    if loaded then loaded:Bake() end -- out here, a panel's Paint would bake it offset

    return loaded

end

-- someone alive on the dead's channel, they hear everything you say while dead.
-- Their own channel, GetGleeRadioChannel says 666 for every dead player
local hasListener = false
local listenerCheckedAt = -math.huge

local function someoneAliveListens( me )
    local now = CurTime()
    if now - listenerCheckedAt < LISTENER_CHECK_EVERY then return hasListener end
    listenerCheckedAt = now

    hasListener = false
    for _, ply in player.Iterator() do
        if ply ~= me and ply:Health() > 0 and ply:GetGleeRadioChannel() == DEAD_CHANNEL then
            hasListener = true
            break

        end
    end

    return hasListener

end

-- Your key in MESSAGES, who hears you as sv_playercommunication.lua has it
local function situationOf( me )
    local alive = me:Health() > 0

    if not GetGlobalBool( "glee_proxchat" ) then
        return alive and "broadcastAlive" or "broadcastDead"

    end

    if alive then
        local channel = me:GetGleeRadioChannel()
        if channel == DEAD_CHANNEL then return "aliveOnSoulsChannel" end
        if channel ~= 0 then return "aliveOnRadio" end -- 0 is off, see listenerCanHear

        return "alive"

    end

    return someoneAliveListens( me ) and "deadOverheard" or "dead"

end

local function setText( row, text )
    if text == row.text then return end

    row.text = text
    row.box:SetText( text )

end

local function setFont( row, font )
    if font == row.font then return end

    row.font = font
    row.box:SetFont( font )

end

-- yours, who hears you, talking wins over a message
local function showMine( row, me, speaking, talking )
    local box = row.box
    box:SetAvatar( nil )
    box:SetIconThrob( talking ) -- while the key's held, not through the hold after

    -- fading out, it keeps saying whichever it last said
    local kind = row.kind or "talking"
    if speaking then
        kind = "talking"

    elseif CurTime() - row.sentAt <= SENT_TIME then
        kind = "chat"

    end
    row.kind = kind

    local situation = situationOf( me )
    local lines = MESSAGES[situation][kind]

    setFont( row, FONT )
    box:SetIcon( icon( ICONS[kind] ), draw.GetFontHeight( box:GetResolvedFont() ) )
    setText( row, lines[1] )
    box:SetDescription( lines[2] )
    row.situation = situation -- for the debug overlay

end

local function showTheirs( row, ply )
    local box = row.box
    box:SetAvatar( ply )
    box:SetIcon( nil )
    box:SetDescription( nil )
    setFont( row, NAME_FONT )
    setText( row, IsValid( ply ) and ply:Nick() or UNKNOWN_NAME )

end

local function showWho( row, ply, speaking, talking )
    local box = row.box
    local me = LocalPlayer()

    if ply == me then
        showMine( row, me, speaking, talking )

    else
        showTheirs( row, ply )

    end

    -- only on a change, setting a style notifies the panel's whole tree
    -- nil follows your own hud, and that goes soulthought once you're dead
    local style = nil
    if IsValid( ply ) then
        if ply:Health() <= 0 then
            style = "soulthought"

        elseif me:Health() <= 0 then
            style = "hl2"

        end
    end
    if style ~= row.style then
        row.style = style
        terminator_Extras.glee_SetPanelStyle( box, style )

    end

    -- every frame, a style change swaps the font out from under it
    box:AutoSize()

end


-- ---------------------------------------------------------------------------
-- Layout
-- ---------------------------------------------------------------------------

--[[---------------------------------------------------------
    GM:LayoutVoiceFeed
    Updates every row, and stacks them up from the bottom right.
    cl_noticefeed.lua's layout calls this every frame, before its own.
    @param right: Where the rows' resting backdrops end, on the right.
    @param bottom: Where the lowest row's resting backdrop sits.
    @return: How much height the rows take, with a lane's gap above them. 0 with none, or while hidden.
--]]---------------------------------------------------------
function GM:LayoutVoiceFeed( right, bottom )
    local now = CurTime()
    local hidden = hook.Run( "glee_cl_hudshoulddraw", "voiceFeed" ) == false
    local y = bottom
    local widest = 0

    forgetLoudest()

    -- newest first, from the bottom up
    for index = #rows, 1, -1 do
        local row = rows[index]
        local box = row.box

        if not IsValid( box ) then
            table.remove( rows, index )
            continue

        end

        local ply = Entity( row.index )
        local talking, volume = hearing( row, ply )
        if talking then row.lastHeard = now end

        local speaking = now - row.lastHeard <= HOLD_TIME
        local expired = not speaking and now - row.sentAt > SENT_TIME

        -- a hidden box doesn't think, so it would never fade to HIDDEN
        if expired and ( hidden or box:GetState() == box.STATE_HIDDEN ) then
            box:Remove()
            table.remove( rows, index )
            continue

        end

        box:SetVisible( not hidden )
        if hidden then continue end

        box:SetState( expired and box.STATE_FADING or box.STATE_NORMAL )
        updateLoudness( row, talking, volume )
        showWho( row, ply, speaking, talking )

        -- the panel's bigger than its resting backdrop, by the room it swells into.
        -- The shake moves only where it's drawn, not where the rows above stack
        local w, h = box:GetSize()
        local roomX, roomY = box:GetSwellRoom()
        local shakeX, shakeY = box:GetShakeOffset()
        box:SetPos( right - w + roomX + shakeX, y - h + roomY + shakeY )

        local myHeight = h - roomY * 2 + box:Style():Metric( "laneSpacing" )
        local stateAlpha = box:GetStateAlpha()
        if expired and stateAlpha < ALMOST_FADED then
            myHeight = myHeight * stateAlpha / ALMOST_FADED

        end

        y = y - myHeight
        widest = math.max( widest, w - roomX * 2 )

    end

    if widest <= 0 then return 0 end

    GAMEMODE:ImUsingHudSpace( "voiceFeed", right - widest, y, widest, bottom - y )

    return bottom - y

end
