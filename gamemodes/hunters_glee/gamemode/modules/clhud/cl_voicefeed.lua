--[[------------------------------------
    The voice feed, everyone you can hear talking, in thin rows under the notice feed.
    It replaces gmod's voice panels, they clashed with the rest of the hud.

    One glee_voicebox per talker, newest at the bottom.
    Everyone's has the talking icon, yours is only the icon, everyone else's has their name beside it.
    A dead talker's row is in soulthought, it's a voice from beyond, wherever you are.
    Rows swell and shake with how loud someone is, and thump as their words land.

    It's "voiceFeed" to glee_cl_hudshoulddraw.

    Start at GM:PlayerStartVoice, every row comes from it.
    gmod's PlayerEndVoice isn't trusted, a muted talker may never send one, so rows check for themselves.
    cl_noticefeed.lua's layout runs GM:LayoutVoiceFeed every frame, and stacks the notices on top.
--]]-------------------------------------

local GAMEMODE = GAMEMODE or GM

local FONT = "notice"
local HOLD_TIME = 1.5 -- seconds a row stays after they stop, so the pauses between words don't bounce the stack
local FADE_SPEED = 510 -- alpha lost per second, out of 255
local ALMOST_FADED = 25 -- below this alpha the gap a fading row leaves starts closing, as in cl_noticefeed

local RISE_SPEED = 12 -- loudness gained per second, out of 1. Fast, so it keeps up with a word
local FALL_SPEED = 3 -- slower, raw voice volume jumps around every frame
local THUMP_JUMP = 0.3 -- how far above the smoothed loudness a frame has to land to be a word
local THUMP_COOLDOWN = 0.15

local TALKING_ICON = "voice/icntlk_pl" -- the engine's own "you're talking" icon
local UNKNOWN_NAME = "Someone" -- out of your PVS, gmod hasn't sent us who they are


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
    box:SetFont( FONT )
    box:SetFadeSpeed( FADE_SPEED )
    box:SetDoFadeDelays( false )
    box:SetContentColor( "text" )
    box:SetState( box.STATE_NORMAL )

    local row = {
        index = index,
        box = box,
        lastHeard = CurTime(),
        loudness = 0,
        nextThump = 0,
        name = nil, -- what the box was last given, so it isn't rewrapped every frame
        style = nil,
    }
    rows[#rows + 1] = row

    return row

end

--[[---------------------------------------------------------
    GM:PlayerStartVoice
    Puts the talker in the voice feed, or keeps their row up.
    @param ply: Who's talking. NULL when they're outside your PVS.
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


-- ---------------------------------------------------------------------------
-- How loud they are
-- ---------------------------------------------------------------------------

-- talking, and how loud, 0 to 1. The engine's volume, by entity when it can, by index when it's NULL
local function hearing( row, ply )
    if IsValid( ply ) then
        if ply:IsMuted() then return false, 0 end

        return ply:IsSpeaking(), ply:VoiceVolume()

    end

    local talking, volume = util.IsPlayerSpeaking( row.index )
    return talking, volume or 0

end

-- voice volume runs small, so it's out of the loudest heard yet, as cl_souls does
local loudestHeard = 0.05

-- for the debug overlay, see cl_voicedebug.lua
function GM:GetVoiceFeedLoudest()
    return loudestHeard

end

local function updateLoudness( row, talking, volume )
    local box = row.box
    local raw = 0
    if talking then
        loudestHeard = math.max( loudestHeard, volume )
        raw = volume / loudestHeard

    end

    -- off the level before this frame's rise, or every word would be smoothed away first
    local now = CurTime()
    if raw - row.loudness > THUMP_JUMP and now >= row.nextThump then
        row.nextThump = now + THUMP_COOLDOWN
        box:Thump()

    end

    local speed = raw > row.loudness and RISE_SPEED or FALL_SPEED
    row.loudness = math.Approach( row.loudness, raw, speed * RealFrameTime() )
    box:SetLoudness( row.loudness )

end


-- ---------------------------------------------------------------------------
-- What a row shows
-- ---------------------------------------------------------------------------

-- nil if the icon doesn't load, your row falls back to your name
local function talkingIcon()
    local icon = terminator_Extras.glee_MaterialIcon( TALKING_ICON )
    if icon then icon:Bake() end -- out here, a panel's Paint would bake it offset

    return icon

end

local function showWho( row, ply )
    local box = row.box

    local icon = talkingIcon()
    box:SetIcon( icon, draw.GetFontHeight( box:GetResolvedFont() ) )

    local name = IsValid( ply ) and ply:Nick() or UNKNOWN_NAME
    if icon and ply == LocalPlayer() then name = "" end

    if name ~= row.name then
        row.name = name
        box:SetText( name )

    end

    -- only on a change, setting a style notifies the panel's whole tree
    local style = IsValid( ply ) and ply:Health() <= 0 and "soulthought" or nil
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

        local expired = now - row.lastHeard > HOLD_TIME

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
        showWho( row, ply )

        -- the panel's bigger than its resting backdrop, by the room it swells into
        local w, h = box:GetSize()
        local roomX, roomY = box:GetSwellRoom()
        box:SetPos( right - w + roomX, y - h + roomY )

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
