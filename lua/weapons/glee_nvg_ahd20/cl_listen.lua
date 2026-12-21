-- The audio goggles' ears, included by cl_init.lua
-- the server hears every sound (see sv_listen.lua), and sends each one near the wearer here: where it came
-- from, and how far it carries. bearings and distances are worked out from the wearer's eyes, and the
-- overlay draws them. nothing about what made it is sent, so a blip is a place and never follows anything
-- louder sounds carry farther and their blips come up bigger, see sv_listen.lua


local haptic = SWEP.Haptic


-- Contacts -------------------------------------------------------------------
-- one per place heard, holding where in the world it was and how far off it was then
-- a sound stays on the lens for holdTime after it was last heard, then fades out over fadeTime

local detectLife = 10 -- a target counts as new again after this long without being heard
local holdTime = 3 -- seconds a sound stays on the lens after it was last heard
local fadeTime = 0.4 -- seconds, and over this long it fades out

local closest = 100 -- sounds this close are the wearer's own, or right on top of them

-- the same sound reads bigger the nearer it is heard: full size at the closest the ears catch it, shrinking to
-- this share at the very edge of its reach
local nearSize = 1.2
local farSize = 0.6

-- [the place's key] = {
--     seen = the last time it was heard
--     beepedAt = when it last beeped
--     distance = the last sound's, in units
--     pos = where in the world it was heard; the display pass projects it onto the lens
--     size = how big its square is drawn, from how loud the last sound was
--     retireAt, fadeTime = when this sound leaves the lens
--     and cl_overlay.lua keeps what it's drawn as on it
-- }
-- never replaced, so cl_overlay.lua can hold it
local contacts = {}

-- how much of a contact is left: 1 and true until it retires, then down to 0
local function retiredFade( record )
    local left = record.retireAt - CurTime()
    if left > 0 then return 1, true end

    local fade = 1 + left / record.fadeTime
    if fade <= 0 then return 0, false end
    return fade, false

end


-- The ears -------------------------------------------------------------------
-- whether the pair being worn right now is listening, set every frame by radarThink
local listening = false

-- where they are and which way they point, filled every frame. handed on to the ground map, which projects
-- through the same axes
local eyePos = Vector()
local eyeForward, eyeLeft, eyeUp = Vector(), Vector(), Vector()
local toSource = Vector() -- scratch, the last sound's offset from the eyes

-- where a point in the world sits on the lens right now: the direction local to the eyes, and how far off.
-- nil if it's within a hair of the eyes
local lensOffset = Vector()

function haptic.lensOf( pos, outDir )
    lensOffset:Set( pos )
    lensOffset:Sub( eyePos )
    local length = lensOffset:Length()
    if length < 0.001 then return end

    local x, y, z = lensOffset:Dot( eyeForward ), lensOffset:Dot( eyeLeft ), lensOffset:Dot( eyeUp )
    outDir:SetUnpacked( x / length, y / length, z / length )
    return length

end

-- key is the patch of world the sound was in, so one box per cell and a moving thing leaves a trail of them
-- source is where the sound came from, in the world; the display pass stamps it onto the screen once and
-- leaves it there, so the blip does not move when the wearer walks or turns. range is how far it carries, in units
local function recordSound( key, source, range, size )
    if range < closest then return end

    toSource:Set( source )
    toSource:Sub( eyePos )

    local distance = toSource:Length()
    if distance < closest or distance > range then return end

    local now = CurTime()
    local contact = contacts[key]

    if not contact then
        contact = {}
        contacts[key] = contact

    elseif contact.retireAt and now >= contact.retireAt + contact.fadeTime then
        -- the old one is gone from the lens: this sighting takes its own place on the screen
        contact.stamped = nil
        contact.displayX = nil
        contact.displayY = nil

    end

    -- caught again after long enough away, so its box is knocked once, see catchKickOffset in cl_overlay.lua
    if not contact.beepedAt or now - contact.seen > detectLife then
        contact.beepedAt = now

    end

    contact.seen = now
    contact.pos = Vector( source )
    contact.retireAt = now + holdTime
    contact.fadeTime = fadeTime

    -- louder sounds make bigger squares, so a rifle reads heavier than a footstep, and the same sound reads
    -- bigger the nearer it is heard
    local closeness = 1 - ( distance - closest ) / math.max( range - closest, 1 )
    closeness = math.Clamp( closeness, 0, 1 )
    contact.size = math.Clamp( size * ( farSize + ( nearSize - farSize ) * closeness ), 0.2, 2 )

end

-- the server's ear, see sv_listen.lua. it sends where it heard something, and how loud, never what it was
net.Receive( "glee_ahd20_sound", function()
    if not listening then return end

    local key = net.ReadString()
    local source = net.ReadVector()
    local range = net.ReadFloat()
    local size = net.ReadFloat()

    recordSound( key, source, range, size )

end )


-- The hum --------------------------------------------------------------------
-- from the Alien: Isolation - Motion Tracker addon
-- a loop on its own channel, so it runs under the sounds instead of over them
-- the file loads in the background, so it's asked for once, and dropped if the ears stopped meanwhile

local radarLoopSound = "sound/hunters_glee/nvg/motiontracker_noise_loop.wav"
local radarLoopVolume = 0.35
local radarLoop = nil -- the playing IGModAudioChannel
local radarLoopLoading = false
local radarLoopWanted = false
local radarLoopFailed = false -- it won't load, stop asking

local function stopRadarLoop()
    radarLoopWanted = false
    if radarLoop then radarLoop:Stop() end
    radarLoop = nil

end

local function startRadarLoop()
    radarLoopWanted = true
    if radarLoopLoading or radarLoopFailed then return end

    -- the file ran out before the ears did: start it again rather than going quiet
    if radarLoop and radarLoop:GetState() == GMOD_CHANNEL_STOPPED then radarLoop = nil end
    if radarLoop then return end

    radarLoopLoading = true
    sound.PlayFile( radarLoopSound, "noblock", function( channel, errID, errStr )
        radarLoopLoading = false
        if not channel then
            radarLoopFailed = true
            MsgN( "[glee] nvg radar loop failed: ", errID, " ", errStr )
            return

        end
        -- turned off, or taken off, while it loaded
        if not radarLoopWanted then
            channel:Stop()
            return

        end
        radarLoop = channel
        channel:SetVolume( radarLoopVolume )
        channel:Play()

    end )
end


-- Running it -----------------------------------------------------------------

local function radarRunning( wep, wearerEnt )
    return wep:IsGleeSeeing( wearerEnt )

end

-- every frame. contacts age out whether or not the ears are on
local function radarThink( wep, wearerEnt )
    local now = CurTime()

    -- kept past its fade while it'd still count as heard, so it doesn't beep again
    for key, contact in pairs( contacts ) do
        if now - contact.seen > detectLife and retiredFade( contact ) <= 0 then contacts[key] = nil end

    end

    listening = radarRunning( wep, wearerEnt )

    -- the ears' own axes, which every bearing is worked out against. kept every frame whether or not the
    -- wearer can see through them, the ground map is projected through the same ones
    local eyeAngles = wearerEnt:EyeAngles()
    eyePos:Set( wearerEnt:EyePos() )
    eyeForward:Set( eyeAngles:Forward() )
    eyeLeft:Set( -eyeAngles:Right() )
    eyeUp:Set( eyeAngles:Up() )

    if not listening then
        stopRadarLoop()
        return

    end

    startRadarLoop()

end

-- taken off
local function clearRadar()
    stopRadarLoop()
    table.Empty( contacts )

end


-- What the other files use --------------------------------------------------

haptic.retiredFade = retiredFade
haptic.contacts = contacts
haptic.radarThink = radarThink
haptic.clearRadar = clearRadar

-- the eyes the whole picture is worked out from, read by cl_ground.lua as well
haptic.eyePos = eyePos
haptic.eyeForward = eyeForward
haptic.eyeLeft = eyeLeft
haptic.eyeUp = eyeUp
