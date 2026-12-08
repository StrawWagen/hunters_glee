
-- Messages nobody asked for
-- it's a notification from an unknown number, and the phone comes up full height with a picture on its screen for as long as it's up
-- drop a picture in unwelcome_messages/ and it turns up
-- the filename is the message, underscores become spaces, double underscores a new line
-- a sound with the same name plays with it, once it's done loading
--   materials/hunters_glee/slop/unwelcome_messages/miss_you.png
--   sound/hunters_glee/slop/unwelcome_messages/miss_you.mp3, or .wav
-- a folder starting with video_ is a video, see Videos in cl_shared.lua, the rest of its name is the message
--   materials/hunters_glee/slop/unwelcome_messages/video_miss_you/frame_000.png ...
--   sound/hunters_glee/slop/unwelcome_messages/video_miss_you/*.mp3, or .wav
-- a video that's short plays a few times over, its sound with it
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local sender = "Unknown Number"

local meanSeconds = 150 -- on average, between messages
local pictureSecondsUp = 10 -- the notification, and the picture behind it
local cooldownSeconds = 60 -- after one goes away

-- videos, and pictures with a sound, load before they play, so the sound doesn't land on the notification's own ping
-- the screen goes blank with the circle, the first frames twitch as it buffers, then the circle goes
-- the picture holds still for a beat, and then it starts
local loadingSeconds = { 1.5, 6 } -- all of it, blank and buffering, until the circle goes
local blankSeconds = { 0.2, 0.7 } -- the start of that, before any picture shows
local beatSeconds = { 0.15, 0.6 } -- after the circle goes, before it starts
local bufferFrames = 3 -- it twitches between this many of its first frames
local bufferHoldSeconds = { 0.05, 0.5 } -- how long each twitch holds
local bufferDropoutChance = 0.15 -- a twitch can be the screen going blank

-- a video shorter than this plays more than once
local shortVideoSeconds = 5
local shortVideoPlays = { 2, 4 }

-- the loading circle, fractions of the phone screen's width
local spinnerRadius = 0.12
local spinnerThickness = 0.025
local spinnerTurnsPerSecond = 1
local spinnerSpeed = { 0.25, 1.75 } -- times that, it speeds up and slows down while it loads
local spinnerDim = 150 -- of 255, how dark the screen goes behind it

local function messageText( name )
    return ( name:gsub( "__", "\n" ):gsub( "_", " " ) )

end

local unwelcome = {}
for _, path in ipairs( shared.FindPictures( "unwelcome_messages/*.png" ) ) do
    local name = string.StripExtension( string.GetFileFromFilename( path ) )
    unwelcome[#unwelcome + 1] = {
        text = messageText( name ),
        picture = Material( path, "smooth" ),
        sounds = shared.FindAnySounds( "unwelcome_messages/" .. name ),
    }
end

for _, name in ipairs( shared.FindFolders( "unwelcome_messages" ) ) do
    if not string.StartsWith( name, shared.videoPrefix ) then continue end

    local video = shared.LoadVideo( "unwelcome_messages/" .. name )
    if #video.frames <= 0 then continue end

    unwelcome[#unwelcome + 1] = {
        text = messageText( string.sub( name, #shared.videoPrefix + 1 ) ),
        video = video,
        sounds = video.sounds,
    }
end

-- loading circles, one's picked each time
-- centerX, centerY: its middle. radius, thickness: in pixels. loadingFor: seconds it's been spinning
local spinners = {
    -- a ring of spokes, a bright one going round with the rest fading behind it
    function( centerX, centerY, radius, thickness, loadingFor )
        local spokes = 12
        local lit = math.floor( loadingFor * spinnerTurnsPerSecond * spokes )

        draw.NoTexture()
        for spoke = 0, spokes - 1 do
            local angle = spoke / spokes * math.pi * 2
            local behind = ( lit - spoke ) % spokes

            surface.SetDrawColor( 255, 255, 255, 255 * ( 1 - behind / spokes ) )
            surface.DrawTexturedRectRotated(
                centerX + math.cos( angle ) * radius * 0.7, centerY + math.sin( angle ) * radius * 0.7,
                radius * 0.6, thickness,
                -math.deg( angle )
            )
        end
    end,

    -- an arc chasing itself round, stretching and shrinking as it goes
    function( centerX, centerY, radius, thickness, loadingFor )
        local steps = 24
        local head = loadingFor * spinnerTurnsPerSecond * math.pi * 2
        local length = math.pi * ( 0.25 + 0.65 * ( math.sin( loadingFor * 3 ) + 1 ) / 2 )
        local stepLength = radius * length / steps + 1

        draw.NoTexture()
        surface.SetDrawColor( 255, 255, 255, 255 )
        for step = 0, steps - 1 do
            local angle = head - length * step / steps
            surface.DrawTexturedRectRotated(
                centerX + math.cos( angle ) * radius, centerY + math.sin( angle ) * radius,
                stepLength, thickness,
                -math.deg( angle ) + 90
            )
        end
    end,
}

-- cl_huntersglee_slop_unwelcome <part of its text>
-- shows the one with that in its text, or a random one if there isn't one. Needs developer 1
concommand.Add( "cl_huntersglee_slop_unwelcome", function( _, _, _, argString )
    if GetConVar( "developer" ):GetInt() <= 0 then return end

    local slop = shared.active
    if not slop then print( "Buy the Slop HUD first" ) return end

    if not slop.unwelcome.Show( string.lower( argString ) ) then print( "Nothing to show, or something else is on the phone" ) end

end )

return function( slop )
    local unwelcomeApi = {}
    local nextAllowed = 0

    local soundTimers = {}

    -- puts one up, whenever it's called. false if something else is on the phone
    local function show( chosen )
        local video = chosen.video
        local sound = #chosen.sounds > 0 and chosen.sounds[math.random( #chosen.sounds )] or nil

        local loading = 0
        local blank = 0
        local beat = 0
        if video or sound then
            loading = math.Rand( loadingSeconds[1], loadingSeconds[2] )
            blank = math.Rand( blankSeconds[1], blankSeconds[2] )
            beat = math.Rand( beatSeconds[1], beatSeconds[2] )

        end

        local plays = 1
        if video and video.seconds < shortVideoSeconds then plays = math.random( shortVideoPlays[1], shortVideoPlays[2] ) end

        local secondsUp = pictureSecondsUp
        if video then
            secondsUp = loading + beat + video.seconds * plays

        elseif sound then
            secondsUp = math.max( pictureSecondsUp, loading + beat + SoundDuration( sound ) )

        end

        local startedAt = CurTime()
        local loadedAt = startedAt + loading
        local playsAt = loadedAt + beat

        local showing = video and shared.StartVideo( video, playsAt )
        local spinner = spinners[math.random( #spinners )]
        local spinnerPhase = math.Rand( 0, math.pi * 2 )
        local spinnerTime = 0

        -- what buffering twitches between, the picture itself if it isn't a video
        local firstFrames = { chosen.picture }
        if video then
            firstFrames = {}
            for i = 1, math.min( bufferFrames, #video.frames ) do firstFrames[i] = video.frames[i] end

        end

        local buffer = { frame = firstFrames[1], nextChange = 0 }

        -- nil is the screen gone blank
        local function bufferingFrame()
            if not terminator_Extras.glee_FlashingLightsOn() then return firstFrames[1] end

            local now = CurTime()
            if now >= buffer.nextChange then
                buffer.nextChange = now + math.Rand( bufferHoldSeconds[1], bufferHoldSeconds[2] )
                buffer.frame = math.Rand( 0, 1 ) >= bufferDropoutChance and firstFrames[math.random( #firstFrames )] or nil

            end

            return buffer.frame

        end

        local function drawScreen( x, y, w, h )
            local now = CurTime()

            if now >= playsAt then
                shared.DrawFilling( showing and shared.VideoFrame( showing ) or chosen.picture, x, y, w, h )
                return

            end

            local shown = nil
            if now >= loadedAt then
                shown = firstFrames[1] -- the beat

            elseif now >= startedAt + blank then
                shown = bufferingFrame()

            end

            if shown then
                shared.DrawFilling( shown, x, y, w, h )

            else
                surface.SetDrawColor( 0, 0, 0, 255 )
                surface.DrawRect( x, y, w, h )

            end

            if now >= loadedAt then return end

            surface.SetDrawColor( 0, 0, 0, spinnerDim )
            surface.DrawRect( x, y, w, h )

            local speed = Lerp( ( math.sin( now * 2.1 + spinnerPhase ) + 1 ) / 2, spinnerSpeed[1], spinnerSpeed[2] )
            spinnerTime = spinnerTime + FrameTime() * speed
            spinner( x + w / 2, y + h / 2, w * spinnerRadius, w * spinnerThickness, spinnerTime )

        end

        if not slop.overlays.Start( "unwelcome", { screen = drawScreen, secondsUp = secondsUp } ) then return false end

        nextAllowed = CurTime() + secondsUp + cooldownSeconds

        -- the last one's sounds, if it's being replaced
        for _, name in ipairs( soundTimers ) do slop.effect:TimerRemove( name ) end
        soundTimers = {}

        -- once a play, so a video that repeats has its sound with it every time
        if sound then
            for play = 0, plays - 1 do
                local name = "slop_unwelcome_sound_" .. play
                soundTimers[#soundTimers + 1] = name

                slop.effect:Timer( name, loading + beat + play * ( video and video.seconds or 0 ), 1, function() surface.PlaySound( sound ) end )

            end
        end

        huntersGlee_Notify( nil, {
            text = sender,
            description = chosen.text,
            kind = "info",
            time = secondsUp,
        } )

        return true

    end

    slop.effect:Timer( "slop_unwelcome", 1, 0, function()
        if #unwelcome <= 0 or not slop:IsStartupOver() then return end
        if CurTime() < nextAllowed then return end
        if math.random( meanSeconds ) ~= 1 then return end

        show( unwelcome[math.random( #unwelcome )] )

    end )

    -- takes the place of the one that's up, if there is one
    -- partOfText is optional, a random one if it's empty or nothing has it
    function unwelcomeApi.Show( partOfText )
        slop.overlays.Stop( "unwelcome" )

        local matching = {}
        for _, message in ipairs( unwelcome ) do
            if partOfText ~= "" and string.find( string.lower( message.text ), partOfText, 1, true ) then matching[#matching + 1] = message end

        end

        if #matching <= 0 then matching = unwelcome end
        if #matching <= 0 then return false end

        return show( matching[math.random( #matching )] )

    end

    return unwelcomeApi

end
