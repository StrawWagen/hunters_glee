
-- Phone calls, for the Slop HUD bargain
-- whoever you can hear talking is calling you, on the same big phone the unwelcome messages come up on
-- now and then the call has to be answered, and until it is you can't hear them
-- the phone rattles, takes your mouse, and shows an iOS call screen, answer it or decline it
--
-- strangers call too, they aren't on the server, they're in lua/glee_slophud/callers/
-- drop a file there that returns a table and they'll start calling, ben.lua is an example, these are all of it
--   name: what shows on the call screen, and in the notice feed
--   contactPicture: the picture in the circle on the call screen
--   screenPicture: fills the phone's screen while you're on the call
--   lines: a list of sounds, they say a few of these once you answer
--   pickupSound: optional, played when you answer, before the lines
--   ringSound: optional, replaces the default ring
--   minLines, maxLines: how many lines they say, 1 to 3 if you leave these out
--   secondsBetweenLines: { least, most }, if you leave it out it's { 0.2, 0.8 }
--   weight: how often they call compared to the others, 1 if you leave it out
--   canCall: optional function, return false and they won't call right now
-- pictures are paths under materials/, sounds are paths under sound/
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local callTimeout = 15 -- seconds with no sign they're still talking, the call is over
local mustAnswerChance = 0.15
local ringSound = "hunters_glee/slop/phone_samsung.mp3"
local ringTimeoutSeconds = 30 -- a ring nobody answers or declines is a missed call
local secondsBetweenRings = 0.6 -- after the ring sound ends

local strangersCallEverySeconds = { 180, 360 }

local waveBars = 12
local waveMaxHeight = 60

-- the call screen, all fractions of the phone's screen
local circleSegments = 40
local contactCenterY = 0.22
local contactRadius = 0.22 -- of its width
local nameTop = 0.42
local subtitleGap = 0.01 -- under the name
local buttonCenterY = 0.82
local buttonRadius = 0.13 -- of its width
local declineCenterX = 0.27
local acceptCenterX = 0.73
local buttonPulse = 0.06 -- how much bigger the accept button gets, at most
local buttonIdleShade = 215 -- of 255, a button the mouse isn't on

local callScreenTop = { 70, 70, 82 }
local callScreenBottom = { 18, 18, 22 }
local gradientMat = Material( "vgui/gradient-d" )
-- the buttons are cut out of Talking Ben's own screenshot, the red one, and the same one gone green
local acceptMat = Material( "hunters_glee/slop/call_accept.png", "smooth" )
local declineMat = Material( "hunters_glee/slop/call_decline.png", "smooth" )

local callersFolder = "glee_slophud/callers/"
local callerDefaults = {
    minLines = 1,
    maxLines = 3,
    secondsBetweenLines = { 0.2, 0.8 },
    weight = 1,
}

local callers = {}
for _, fileName in ipairs( file.Find( callersFolder .. "*.lua", "LUA" ) ) do
    local caller = include( callersFolder .. fileName )

    if not istable( caller ) or not caller.name or not caller.contactPicture or not caller.screenPicture then
        ErrorNoHalt( "Slop HUD: " .. callersFolder .. fileName .. " needs to return a table with a name, contactPicture and screenPicture\n" )
        continue

    end

    for key, value in pairs( callerDefaults ) do
        if caller[key] == nil then caller[key] = value end

    end

    caller.lines = caller.lines or {}
    caller.contact = Material( caller.contactPicture, "smooth" )
    caller.screen = Material( caller.screenPicture, "smooth" )

    callers[#callers + 1] = caller

end

local function formatTime( seconds )
    return string.format( "%d:%02d", seconds / 60, seconds % 60 )

end

local function pickCaller()
    local pool = {}
    for _, caller in ipairs( callers ) do
        if not caller.canCall or caller.canCall() then pool[#pool + 1] = caller end

    end

    return shared.PickWeighted( pool )

end

-- cl_huntersglee_slop_testcall <part of a name> <1 to make it one you must answer>
-- a call from a bot, or anyone, with the bargain on. Needs developer 1
concommand.Add( "cl_huntersglee_slop_testcall", function( _, _, args )
    if GetConVar( "developer" ):GetInt() <= 0 then return end

    local slop = shared.active
    if not slop then print( "Buy the Slop HUD first" ) return end

    local partOfName = string.lower( args[1] or "" )
    for _, ply in player.Iterator() do
        if ply == LocalPlayer() then continue end
        if not string.find( string.lower( ply:Nick() ), partOfName, 1, true ) then continue end

        slop.calls.TestCall( ply, args[2] == "1" )
        return

    end

    print( "No one else to call from" )

end )

-- cl_huntersglee_slop_strangercall <part of a name>
-- a stranger calls, the one whose name has that in it, or any if there isn't one. Needs developer 1
concommand.Add( "cl_huntersglee_slop_strangercall", function( _, _, args )
    if GetConVar( "developer" ):GetInt() <= 0 then return end

    local slop = shared.active
    if not slop then print( "Buy the Slop HUD first" ) return end

    slop.calls.TestStrangerCall( args[1] )

end )

-- a circle, filled with a picture cropped to fit, or a plain colour if there isn't one
local function drawCircle( centerX, centerY, radius, mat )
    local uSpan = 1
    local vSpan = 1

    if mat then
        local aspect = mat:Width() / math.max( 1, mat:Height() )
        if aspect > 1 then uSpan = 1 / aspect else vSpan = aspect end

        surface.SetMaterial( mat )

    else
        draw.NoTexture()

    end

    local points = {}
    for i = 0, circleSegments - 1 do
        local angle = i / circleSegments * math.pi * 2
        local cos = math.cos( angle )
        local sin = math.sin( angle )

        points[#points + 1] = {
            x = centerX + cos * radius,
            y = centerY + sin * radius,
            u = 0.5 + cos * 0.5 * uSpan,
            v = 0.5 + sin * 0.5 * vSpan,
        }
    end

    surface.DrawPoly( points )

end

return function( slop )
    local effect = slop.effect

    local calls = {} -- player -> { ply, start, lastSeen, pending, mutedByUs }
    local callsApi = {}

    -- the call whose phone is ringing, there's only ever one
    -- { call, name, contact, ringSound, shownAt, nextRing, wasMouseDown }
    -- the call is any table with these, all optional
    --   pending: still has to be answered, so it isn't heard yet
    --   onAnswer, onDecline: called when it's answered, and when it's declined or missed
    local ringing = nil
    local clickerOn = false

    -- a call can't ring while it can't be answered, it just shows on the phone
    local function canRing()
        return slop:IsAlive() and slop:IsStartupOver()

    end

    -- notices land on the big phone's screen, so none while it's showing a call screen, they'd be over the buttons
    local function callScreenIsUp()
        return ringing ~= nil and ringing.shownAt ~= nil

    end

    local function notify( call, ended )
        local ply = call.ply
        if not IsValid( ply ) or callScreenIsUp() then return end

        local elapsed = formatTime( CurTime() - call.start )
        local description = "On call " .. elapsed
        local kind = "good"
        local time = callTimeout

        if ended then
            description = "Call ended " .. elapsed
            kind = "info"
            time = 3

        elseif call.pending then
            description = "Incoming call..."
            kind = "bad"

        end

        huntersGlee_Notify( nil, {
            text = ply:Nick(),
            description = description,
            kind = kind,
            time = time,
            replaceKey = "slop_call_" .. ply:EntIndex(),
        } )
    end

    -- only unmutes who this muted, someone they muted themselves stays muted
    local function unmute( call )
        if call.mutedByUs and IsValid( call.ply ) then
            call.ply:SetMuted( false )

        end
        call.mutedByUs = nil

    end

    -- the ring

    local function endRing()
        if not ringing then return end

        local ended = ringing
        ringing = nil

        if ended.shownAt then slop.overlays.Stop( "call" ) end

        return ended

    end

    local function answerRing()
        local ended = endRing()
        if not ended then return end

        local call = ended.call
        call.pending = false
        unmute( call )

        if call.onAnswer then call.onAnswer() end

    end

    local function declineRing()
        local ended = endRing()
        if not ended then return end

        if ended.call.onDecline then ended.call.onDecline() end

    end

    local function missRing()
        local ended = endRing()
        if not ended then return end

        huntersGlee_Notify( nil, { text = ended.name, description = "Missed call", kind = "info", time = 4 } )

        if ended.call.onDecline then ended.call.onDecline() end

    end

    -- nobody can answer while dead, so everyone's heard
    local function hearEveryone()
        local ended = endRing()
        if ended and ended.call.onDecline then ended.call.onDecline() end

        for _, call in pairs( calls ) do
            call.pending = false
            unmute( call )

        end
    end

    -- it's drawn on the big phone's screen, in the phone's own space so it rattles with it
    -- the buttons are hit tested where they would be if it was still, a few pixels of rattle doesn't matter
    local function drawCallScreen( x, y, w, h )
        local ring = ringing
        if not ring then return end

        surface.SetDrawColor( callScreenBottom[1], callScreenBottom[2], callScreenBottom[3], 255 )
        surface.DrawRect( x, y, w, h )

        surface.SetDrawColor( callScreenTop[1], callScreenTop[2], callScreenTop[3], 255 )
        surface.SetMaterial( gradientMat )
        surface.DrawTexturedRect( x, y, w, h )

        surface.SetDrawColor( 255, 255, 255, 255 )
        drawCircle( x + w / 2, y + h * contactCenterY, w * contactRadius, ring.contact )

        -- fields:
        --   text
        --   centerX, top: where it goes
        --   maxScale, maxWidth: it's as big as fits both
        --   shade: 0 to 255, white if you leave it out
        -- returns where the bottom of it is
        local function drawText( fields )
            surface.SetFont( shared.font )
            local textW, textH = surface.GetTextSize( fields.text )
            local scale = math.min( fields.maxScale, fields.maxWidth / math.max( 1, textW ) )
            local shade = fields.shade or 255

            local matrix = Matrix()
            matrix:Translate( Vector( fields.centerX - textW * scale / 2, fields.top, 0 ) )
            matrix:Scale( Vector( scale, scale, 1 ) )

            cam.PushModelMatrix( matrix, true )
            surface.SetTextColor( shade, shade, shade, 255 )
            surface.SetTextPos( 0, 0 )
            surface.DrawText( fields.text )
            cam.PopModelMatrix()

            return fields.top + textH * scale

        end

        local nameBottom = drawText( { text = ring.name, centerX = x + w / 2, top = y + h * nameTop, maxScale = 2, maxWidth = w * 0.9 } )
        drawText( { text = "mobile", centerX = x + w / 2, top = nameBottom + h * subtitleGap, maxScale = 1, maxWidth = w * 0.5, shade = 170 } )

        local mouseX = gui.MouseX()
        local mouseY = gui.MouseY()
        local radius = w * buttonRadius
        local centerY = y + h * buttonCenterY

        local declineX = x + w * declineCenterX
        local acceptX = x + w * acceptCenterX

        local overDecline = ( mouseX - declineX ) ^ 2 + ( mouseY - centerY ) ^ 2 < radius ^ 2
        local overAccept = ( mouseX - acceptX ) ^ 2 + ( mouseY - centerY ) ^ 2 < radius ^ 2

        local pulse = 1 + math.abs( math.sin( CurTime() * 4 ) ) * buttonPulse

        -- dimmer until the mouse is on one
        local function drawButton( mat, centerX, hovered, buttonScale )
            local shade = hovered and 255 or buttonIdleShade
            local size = radius * 2 * buttonScale

            surface.SetDrawColor( shade, shade, shade, 255 )
            surface.SetMaterial( mat )
            surface.DrawTexturedRect( centerX - size / 2, centerY - size / 2, size, size )

        end

        drawButton( declineMat, declineX, overDecline, 1 )
        drawButton( acceptMat, acceptX, overAccept, pulse )

        drawText( { text = "Decline", centerX = declineX, top = centerY + radius * 1.3, maxScale = 0.6, maxWidth = w * 0.4 } )
        drawText( { text = "Accept", centerX = acceptX, top = centerY + radius * 1.3, maxScale = 0.6, maxWidth = w * 0.4 } )

        local mouseDown = input.IsMouseDown( MOUSE_LEFT )
        local clicked = mouseDown and not ring.wasMouseDown
        ring.wasMouseDown = mouseDown

        if clicked and overAccept then answerRing() end
        if clicked and overDecline and ringing == ring then declineRing() end

    end

    -- asks for the phone to ring, it comes up once the overlays aren't busy
    local function requestRing( call, name, contact, callerRingSound )
        ringing = {
            call = call,
            name = name,
            contact = contact,
            ringSound = callerRingSound or ringSound,
            nextRing = 0,
            wasMouseDown = true, -- a click they were already holding isn't an answer
        }

    end

    -- a player's call, the picture is one of slop's own
    local function randomContact()
        if #shared.memePaths <= 0 then return nil end

        return Material( shared.memePaths[math.random( #shared.memePaths )], "smooth" )

    end

    -- fake is for the test command, a bot can't talk so it gets a made up level meter
    local function startCall( ply, fake, forceMustAnswer )
        local call = { ply = ply, start = CurTime(), lastSeen = CurTime(), fake = fake }
        calls[ply] = call

        local canMuteThem = ply ~= LocalPlayer() and ply:Health() > 0 and not ply:IsMuted()
        if canMuteThem and canRing() and not ringing and ( forceMustAnswer or math.random() < mustAnswerChance ) then
            call.pending = true
            call.mutedByUs = true
            ply:SetMuted( true )
            requestRing( call, ply:Nick(), randomContact() )

        end

        notify( call )

    end

    local function endCall( ply )
        local call = calls[ply]
        if not call then return end

        calls[ply] = nil
        unmute( call )

        if ringing and ringing.call == call then endRing() end

        notify( call, true )

    end

    -- strangers, from the callers folder

    local stranger = nil -- { caller, answered }
    local nextStranger = CurTime() + math.Rand( strangersCallEverySeconds[1], strangersCallEverySeconds[2] )

    local function endStranger()
        if not stranger then return end

        if stranger.answered and not callScreenIsUp() then
            huntersGlee_Notify( nil, { text = stranger.caller.name, description = "Call ended", kind = "info", time = 3, replaceKey = "slop_call_stranger" } )

        end

        stranger = nil

    end

    -- they pick up, say a few things, and hang up, the big phone is up for all of it
    local function strangerTalks()
        local caller = stranger.caller
        stranger.answered = true

        local lines = {}
        if #caller.lines > 0 then
            for i = 1, math.random( caller.minLines, caller.maxLines ) do
                lines[i] = caller.lines[math.random( #caller.lines )]

            end
        end

        local at = 0
        if caller.pickupSound then
            surface.PlaySound( caller.pickupSound )
            at = SoundDuration( caller.pickupSound ) + 0.2

        end

        local gap = caller.secondsBetweenLines
        for i, path in ipairs( lines ) do
            effect:Timer( "slop_stranger_line_" .. i, at, 1, function() surface.PlaySound( path ) end )

            at = at + SoundDuration( path ) + ( i < #lines and math.Rand( gap[1], gap[2] ) or 0.5 )

        end

        effect:Timer( "slop_stranger_hangup", at, 1, endStranger )

        -- the phone first, the notice is drawn on it
        slop.overlays.Start( "call", { screen = caller.screen, secondsUp = at } )
        huntersGlee_Notify( nil, { text = caller.name, description = "On call", kind = "good", time = at, replaceKey = "slop_call_stranger" } )

    end

    local function startStrangerCall( caller )
        if stranger or ringing or not caller then return false end

        stranger = { caller = caller }
        stranger.onAnswer = strangerTalks
        stranger.onDecline = function() stranger = nil end

        requestRing( stranger, caller.name, caller.contact, caller.ringSound )

        return true

    end

    effect:Timer( "slop_stranger_calls", 5, 0, function()
        if #callers <= 0 or stranger or ringing or CurTime() < nextStranger then return end
        if not canRing() then return end

        local caller = pickCaller()
        if not caller then return end

        nextStranger = CurTime() + math.Rand( strangersCallEverySeconds[1], strangersCallEverySeconds[2] )
        startStrangerCall( caller )

    end )

    -- the ring, and the mouse that goes with it
    slop.effect:Hook( "Think", "calls", function()
        if not ringing then
            if clickerOn then
                gui.EnableScreenClicker( false )
                clickerOn = false

            end

            return

        end

        local now = CurTime()

        if not ringing.shownAt then
            -- waiting for the phone, the dog or a message is on it
            if slop.overlays.Start( "call", { screen = drawCallScreen, secondsUp = math.huge, shaking = true } ) then
                ringing.shownAt = now

            else
                return

            end
        end

        local alive = slop:IsAlive()

        if alive ~= clickerOn then
            gui.EnableScreenClicker( alive )
            clickerOn = alive

        end

        if now - ringing.shownAt > ringTimeoutSeconds then
            missRing()
            return

        end

        if alive and now >= ringing.nextRing then
            surface.PlaySound( ringing.ringSound )
            ringing.nextRing = now + SoundDuration( ringing.ringSound ) + secondsBetweenRings

        end
    end )

    -- the default voice panels are swapped for the calls
    slop.effect:Hook( "PlayerStartVoice", "calls", function( ply )
        if not IsValid( ply ) then return end

        if ply == LocalPlayer() then return true end -- nobody calls themselves

        local call = calls[ply]
        if call then
            call.lastSeen = CurTime()

        else
            startCall( ply )

        end

        return true

    end )

    slop.effect:Hook( "PlayerEndVoice", "calls", function( ply )
        endCall( ply )
        return true

    end )

    -- a muted caller may never tell us they've stopped, so they time out
    effect:Timer( "slop_calls", 1, 0, function()
        if not slop:IsAlive() then hearEveryone() end

        for ply, call in pairs( calls ) do
            if not IsValid( ply ) then
                endCall( ply )
                continue

            end

            if ply:IsSpeaking() then call.lastSeen = CurTime() end

            if CurTime() - call.lastSeen > callTimeout then
                endCall( ply )

            elseif not call.pending then
                notify( call )

            end
        end
    end )

    -- a live level meter under the phone's screen
    function callsApi.DrawWave( x, y, w, h )
        local volume = 0
        for ply, call in pairs( calls ) do
            if call.pending or not IsValid( ply ) then continue end

            volume = math.max( volume, call.fake and math.random() or ply:VoiceVolume() )

        end

        if volume <= 0 then return end

        local barWidth = w / waveBars
        surface.SetDrawColor( 0, 255, 0 )
        for bar = 1, waveBars do
            local barHeight = 4 + math.random() * volume * waveMaxHeight
            surface.DrawRect( x + ( bar - 1 ) * barWidth + 1, y + h + 6, barWidth - 2, barHeight )

        end
    end

    -- whether a phone is ringing, on screen or waiting for its turn
    function callsApi.IsRinging()
        return ringing ~= nil

    end

    effect:AddTeardown( function()
        for ply in pairs( calls ) do
            endCall( ply )

        end

        endRing()
        endStranger()

        if clickerOn then gui.EnableScreenClicker( false ) end

    end )

    function callsApi.TestCall( ply, forceMustAnswer )
        if calls[ply] then return end

        startCall( ply, true, forceMustAnswer )

    end

    function callsApi.TestStrangerCall( partOfName )
        local wanted = nil
        if partOfName then
            for _, caller in ipairs( callers ) do
                if string.find( string.lower( caller.name ), string.lower( partOfName ), 1, true ) then wanted = caller end

            end
        end

        if not startStrangerCall( wanted or pickCaller() ) then print( "No stranger can call right now" ) end

    end

    return callsApi

end
