--[[------------------------------------
    Tools for testing voice without a second person to talk to.

        developer 1
        cl_huntersglee_voicefake bob 20     -- bob talks for 20 seconds
        cl_huntersglee_voicefake null       -- someone who hasn't loaded in yet talks
        cl_huntersglee_voicedebug 1         -- the voice feed's numbers, at the left of the screen

    A fake talker goes through what real voice does.
    The engine's own checks, IsSpeaking, VoiceVolume and util.IsPlayerSpeaking, answer for them,
    and PlayerStartVoice and PlayerEndVoice run like the engine runs them.
    So the voice feed, slop's calls, souls, everything that listens, can't tell them apart.
    Those checks are only swapped out while a fake is talking.

    Clientside only, nobody else hears a fake. The server's own IsSpeaking, like voice stats', is untouched.
--]]-------------------------------------

local plyMeta = FindMetaTable( "Player" )

local DEFAULT_SECONDS = 10

-- How loud a fake gets, in the engine's VoiceVolume units.
-- The voice feed scales by the loudest it's heard lately,
-- so a fake much louder than real voices makes them look quiet for a few minutes.
-- The overlay's "vol" column shows what real voices come in at
local DEFAULT_PEAK = 0.1

-- the made up speech: words with gaps between, syllables inside them
local WORD_CYCLE = 0.9 -- seconds, a word and the gap after it
local WORD_LENGTH = 0.6
local SYLLABLES_PER_SECOND = 4

local OVERLAY_FONT = "BudgetLabel"
local OVERLAY_COLOR = Color( 255, 255, 255 ) -- debug text, not hud, so not the style's


-- ---------------------------------------------------------------------------
-- Swapping the engine's checks
-- ---------------------------------------------------------------------------

-- the real ones, kept across autorefreshes so a refresh never wraps a wrapper
terminator_Extras.glee_VoiceDebugReal = terminator_Extras.glee_VoiceDebugReal or {
    isSpeaking = plyMeta.IsSpeaking,
    voiceVolume = plyMeta.VoiceVolume,
    utilIsPlayerSpeaking = util.IsPlayerSpeaking,
}
local real = terminator_Extras.glee_VoiceDebugReal

local fakes = {} -- entity index -> { ply, startedAt, endsAt, peak, offset, volume }

local function swapIn()
    plyMeta.IsSpeaking = function( self )
        if fakes[self:EntIndex()] then return true end -- a real talker holds the key through their pauses too

        return real.isSpeaking( self )

    end

    plyMeta.VoiceVolume = function( self )
        local fake = fakes[self:EntIndex()]
        if fake then return fake.volume end

        return real.voiceVolume( self )

    end

    util.IsPlayerSpeaking = function( index )
        local fake = fakes[index]
        if fake then return true, fake.volume end

        return real.utilIsPlayerSpeaking( index )

    end
end

local function swapOut()
    plyMeta.IsSpeaking = real.isSpeaking
    plyMeta.VoiceVolume = real.voiceVolume
    util.IsPlayerSpeaking = real.utilIsPlayerSpeaking

end

-- an autorefresh forgets the fakes, so the real checks go back.
-- Their rows see them stop talking and fade, nobody sends the PlayerEndVoice
swapOut()


-- ---------------------------------------------------------------------------
-- Fake talkers
-- ---------------------------------------------------------------------------

-- once a frame, so everything asking this frame hears the same thing
local function fakeVolume( fake, now )
    local t = now - fake.startedAt + fake.offset
    if t % WORD_CYCLE > WORD_LENGTH then return 0 end

    local syllable = math.abs( math.sin( t * SYLLABLES_PER_SECOND * math.pi ) )
    return fake.peak * syllable * math.Rand( 0.7, 1 )

end

local function startFake( ply, index, seconds, peak )
    local wasFaking = fakes[index] ~= nil
    local now = CurTime()

    fakes[index] = {
        ply = ply,
        startedAt = now,
        endsAt = now + seconds,
        peak = peak,
        offset = math.Rand( 0, WORD_CYCLE ), -- so two fakes don't talk in step
        volume = 0,
    }

    if table.Count( fakes ) == 1 then swapIn() end

    -- the engine only says it once, however long they talk
    if not wasFaking then hook.Run( "PlayerStartVoice", ply, index ) end

end

-- they've stopped before the engine says so, as with real voice
local function endFake( index )
    local fake = fakes[index]
    if not fake then return end

    fakes[index] = nil
    if table.IsEmpty( fakes ) then swapOut() end

    hook.Run( "PlayerEndVoice", fake.ply, index )

end

hook.Add( "Think", "glee_voicedebug_fakes", function()
    if table.IsEmpty( fakes ) then return end

    local now = CurTime()
    for index, fake in pairs( fakes ) do
        if now >= fake.endsAt then
            endFake( index )
            continue

        end

        fake.volume = fakeVolume( fake, now )

    end
end )

-- a player slot with nobody in it, gmod hands the hooks NULL for them, as for a talker who hasn't loaded in yet
local function emptySlot()
    for index = 1, game.MaxPlayers() do
        if not IsValid( Entity( index ) ) and not fakes[index] then return index end

    end
end

local function playerNamed( partOfName )
    for _, ply in player.Iterator() do
        if string.find( string.lower( ply:Nick() ), partOfName, 1, true ) then return ply end

    end
end

-- cl_huntersglee_voicefake <part of a name, or null> <seconds> <peak>
-- Needs developer 1
concommand.Add( "cl_huntersglee_voicefake", function( _, _, args )
    if GetConVar( "developer" ):GetInt() <= 0 then print( "Needs developer 1" ) return end

    local partOfName = string.lower( args[1] or "" )
    local seconds = tonumber( args[2] ) or DEFAULT_SECONDS
    local peak = tonumber( args[3] ) or DEFAULT_PEAK

    if partOfName == "null" then
        local index = emptySlot()
        if not index then print( "No empty player slot to talk from" ) return end

        startFake( NULL, index, seconds, peak )
        return

    end

    local ply = playerNamed( partOfName )
    if not ply then print( "Nobody's name has \"" .. partOfName .. "\" in it" ) return end

    startFake( ply, ply:EntIndex(), seconds, peak )

end, nil, "<part of a name, or null> <seconds> <peak volume> - Someone talks, as far as this client can tell. Needs developer 1" )

concommand.Add( "cl_huntersglee_voicefake_stop", function()
    for index in pairs( fakes ) do
        endFake( index )

    end
end, nil, "Every fake talker stops." )


-- ---------------------------------------------------------------------------
-- The overlay
-- ---------------------------------------------------------------------------

local overlayVar = CreateClientConVar( "cl_huntersglee_voicedebug", "0", false, false, "Show the voice feed's numbers at the left of the screen?", 0, 1 )

local function yesNo( bool )
    return bool and "Y" or "n"

end

-- one row's line, everything the feed reads for it and what it made of that
local function rowLine( row, now )
    local ply = Entity( row.index )
    local valid = IsValid( ply )
    local utilTalking, utilVolume = util.IsPlayerSpeaking( row.index )

    local parts = {
        "#" .. row.index,
        valid and ply:Nick() or "NULL",
        fakes[row.index] and "FAKE" or "",
        "speak " .. ( valid and yesNo( ply:IsSpeaking() ) or "-" ),
        "util " .. yesNo( utilTalking ),
        string.format( "vol %.3f", valid and ply:VoiceVolume() or utilVolume or 0 ),
        string.format( "loud %.2f", row.loudness ),
        string.format( "crazy %.2f", IsValid( row.box ) and row.box:GetCrazy() or 0 ),
        string.format( "heard %.1fs", now - row.lastHeard ),
        "alpha " .. math.floor( IsValid( row.box ) and row.box:GetStateAlpha() or 0 ),
        row.style or "hud",
        row.situation or "",
    }

    return table.concat( parts, "  " )

end

hook.Add( "HUDPaint", "glee_voicedebug_overlay", function()
    if not overlayVar:GetBool() then return end

    local rows = terminator_Extras.gleeHud_VoiceRows or {}
    local loudest = GAMEMODE:GetVoiceFeedLoudest()
    local now = CurTime()

    local x = glee_sizeScaled( 20 )
    local y = ScrH() * 0.4
    local lineHeight = draw.GetFontHeight( OVERLAY_FONT )

    local header = string.format( "voice feed  rows %d  fakes %d  loudest heard %.3f", #rows, table.Count( fakes ), loudest )
    draw.SimpleText( header, OVERLAY_FONT, x, y, OVERLAY_COLOR )

    for i, row in ipairs( rows ) do
        draw.SimpleText( rowLine( row, now ), OVERLAY_FONT, x, y + i * lineHeight, OVERLAY_COLOR )

    end
end )
