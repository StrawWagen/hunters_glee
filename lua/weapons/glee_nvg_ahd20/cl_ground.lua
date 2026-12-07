-- The audio goggles' ground survey, included by cl_init.lua.
-- every frame a ray leaves the wearer's eyes in a random direction, bounces off whatever it finds five times,
-- and every bounce that lands on a surface flat enough to stand on leaves a mark. the marks pile up into a map
-- of the walkable floor, drawn on the lens with the sound blips, and kept on the weapon it belongs to.
-- three switches in the wheel: whether it surveys, whether the marks are drawn, and wiping them.
-- what it finds goes to the server after five seconds, which keeps it on the weapon, so the floor one wearer
-- walked is still there for whoever picks the goggles up next. see sv_ground.lua.

local haptic = SWEP.Haptic
local cellOf = SWEP.CellOf -- the same cells the server keeps them in, see shared.lua

-- a surface this upright, by its normal, can be walked on: about 45 degrees off flat
local walkableZ = 0.7
local bounces = 5
local reach = 4096 -- how far one leg goes before it gives up

-- no cap on any of these: the map grows for as long as it is walked, and the limits are the machine's
local marks = {}
local markSky = {} -- whether a mark is under open sky, see underSky
local marked = {}
local markCount = 0

-- a shot straight up from the mark: nothing solid over it, or the sky itself, and it's under open sky.
-- only asked when a cell is first marked, so it's one trace per new patch of floor rather than one per ray
local skyTrace = { mask = MASK_SOLID_BRUSHONLY }
local skyReach = Vector( 0, 0, 16384 )

local function underSky( pos )
    skyTrace.start = pos + Vector( 0, 0, 1 )
    skyTrace.endpos = pos + skyReach

    local tr = util.TraceLine( skyTrace )
    return tr.HitSky or not tr.Hit

end

-- sky is whether the spot is under open sky. a mark loaded from the weapon carries its answer, a freshly
-- found one works it out here
local function addMark( pos, sky )
    local cell = cellOf( pos )
    if marked[cell] then return end

    if sky == nil then sky = underSky( pos ) end

    marked[cell] = true
    markCount = markCount + 1
    marks[markCount] = Vector( pos )
    markSky[markCount] = sky

end

-- a random direction, every way equally likely
local function randomDirection( out )
    local z = math.Rand( -1, 1 )
    local around = math.Rand( 0, math.pi * 2 )
    local flat = math.sqrt( 1 - z * z )
    out:SetUnpacked( math.cos( around ) * flat, math.sin( around ) * flat, z )
    return out

end

local traceData = { mask = MASK_SOLID_BRUSHONLY } -- the map's own geometry, nothing standing on it
local bounceDir = Vector()
local bounceFrom = Vector()

local function traceFrom( start, dir )
    traceData.start = start
    traceData.endpos = start + dir * reach
    return util.TraceLine( traceData )

end

-- one ray, its reflections, and a mark wherever one lands on walkable ground
local function survey( eyePos )
    randomDirection( bounceDir )
    bounceFrom:Set( eyePos )

    for _ = 1, bounces + 1 do
        local tr = traceFrom( bounceFrom, bounceDir )
        if not tr.Hit then return end

        if tr.HitNormal.z >= walkableZ then addMark( tr.HitPos ) end

        -- a perfect reflection off the face, and on from just clear of it
        bounceDir:Sub( tr.HitNormal * ( 2 * bounceDir:Dot( tr.HitNormal ) ) )
        bounceFrom:Set( tr.HitPos )
        bounceFrom:Add( tr.HitNormal )

    end
end


-- Keeping it on the weapon ---------------------------------------------------
-- the map outlives its wearer. five seconds after they're put on, everything found so far goes to the server,
-- which hangs it on the weapon; whoever picks them up is sent it back, so the floor is the goggles' own.
-- the wheel's Clear wipes both halves of it, through a count on the weapon every wearer reads.

local uploadEvery = 5 -- seconds worn before it starts sending, and between sends after that
local uploadChunk = 256 -- marks per message
local uploadMessages = 3 -- per frame, so a full map goes out over a few frames instead of one spike

local wearStart, lastUpload = 0, 0
local uploadedCount = 0 -- marks[ 1 .. uploadedCount ] are stored on the weapon
local sendingFrom = 0 -- where the send in progress has got to, 0 when idle
local askedFrom -- the weapon the map was asked of, asked once each
local seenClear = 0

local function wipeMarks()
    table.Empty( marks )
    table.Empty( markSky )
    table.Empty( marked )
    markCount = 0
    uploadedCount = 0
    sendingFrom = 0

end

local function pumpUpload()
    if sendingFrom == 0 then return end

    for _ = 1, uploadMessages do
        if sendingFrom > markCount then break end

        local last = math.min( sendingFrom + uploadChunk - 1, markCount )

        net.Start( "glee_ahd20_ground_up" )
        net.WriteUInt( 1, 2 ) -- found: these are new marks
        net.WriteUInt( last - sendingFrom + 1, 16 )
        for i = sendingFrom, last do
            net.WriteVector( marks[i] )
            net.WriteBool( markSky[i] )

        end
        net.SendToServer()

        uploadedCount = last
        sendingFrom = last + 1

    end

    if sendingFrom > markCount then sendingFrom = 0 end

end

local function syncWith( wep )
    local now = CurTime()

    -- putting them on, or picking up a different pair. the map belongs to the weapon, and these tables belong
    -- to the client and outlive every weapon, so whatever the last pair found has to go first: otherwise dying
    -- and taking a fresh pair off the wall leaves the old floor drawn on it. what's dropped is asked for again
    -- below, so a pair that does carry a map still gets it back.
    if askedFrom ~= wep then
        askedFrom = wep
        wearStart = now
        lastUpload = now
        seenClear = wep:GetGroundClear() -- this weapon's own count, not the last one's
        wipeMarks()

        net.Start( "glee_ahd20_ground_up" )
        net.WriteUInt( 2, 2 ) -- asking: send back what these goggles know
        net.SendToServer()

    end

    -- the wheel's Clear. the count lives on the weapon, so the wipe happens once, however it was pressed
    local seq = wep:GetGroundClear()
    if seq ~= seenClear then
        seenClear = seq
        wipeMarks()

    end

    pumpUpload()

    if sendingFrom == 0 and now - wearStart >= uploadEvery and now - lastUpload >= uploadEvery then
        lastUpload = now
        if uploadedCount < markCount then sendingFrom = uploadedCount + 1 end

    end
end

net.Receive( "glee_ahd20_ground_down", function()
    local count = net.ReadUInt( 16 )
    for _ = 1, count do
        addMark( net.ReadVector(), net.ReadBool() )
    end

    -- already on the server, so it doesn't go straight back
    uploadedCount = markCount

end )


-- What it sounds like --------------------------------------------------------
-- while the survey is running the goggles tick, high and dry, a few times a second, like something feeling the
-- walls with sound. one looping channel rather than a sound per scan: a ray leaves every frame, so a sound per
-- scan would be a sound per frame. it starts when surveying comes on, and stops when it goes off or the goggles
-- are taken off. the file is four slightly different ticks, so the loop doesn't sound like a metronome.

local scanLoop = "sound/hunters_glee/nvg/ahd20_click_loop.wav"
local scanVolume = 0.30 -- a few milliseconds of tick reads quieter than a longer sound at the same level
local scanChannel, scanLoading, scanWanted = nil, false, false

local function stopScanSound()
    scanWanted = false

    if scanChannel then
        scanChannel:Stop()
        scanChannel = nil

    end
end

local function startScanSound()
    scanWanted = true
    if scanChannel or scanLoading then return end

    scanLoading = true
    sound.PlayFile( scanLoop, "noblock", function( channel, errID, errStr )
        scanLoading = false

        if not channel then
            MsgN( "[glee] nvg scan loop failed: ", errID, " ", errStr )
            return

        end

        -- taken off, or surveying switched off, while the file was still coming off the disk
        if not scanWanted then
            channel:Stop()
            return

        end

        channel:EnableLooping( true )
        channel:SetVolume( scanVolume )
        scanChannel = channel

    end )
end


local function groundThink( wep, wearer )
    syncWith( wep )

    -- the switches, then whether the wearer can see through them at all: the ticking follows surveying exactly
    local surveying = wep:GetGroundOn() and wep:IsGleeSeeing( wearer )
    if surveying then startScanSound() else stopScanSound() end
    if not surveying then return end

    survey( wearer:EyePos() )

end


-- Drawing it -----------------------------------------------------------------
-- every mark anywhere on the map, as a tiny square on the lens. no range limit: a mark on the far side of the
-- world is as big as one under the wearer's feet, the only ones skipped are the ones behind the eyes or off
-- screen, and being drawn on the lens rather than in the world it reads through whatever's in the way
-- a mark under open sky is dark blue, one with a roof over it the hud's yellow

-- the suit hud's own yellow, taken from the hl2 style's palette rather than through a handle: a handle hands back
-- white for every colour role while high contrast is on, and the map stays the hud's colour
local styleColors = terminator_Extras.glee_HudStyles.hl2.colors
local markColor = Color( styleColors.text.r, styleColors.text.g, styleColors.text.b, styleColors.text.a )
local skyColor = Color( 25, 70, 190 )

local markPixels = 2
local markAlpha = 0.45

local drawColor = Color( 0, 0, 0 )

local function drawGround( scale )
    local count = markCount
    if count == 0 then return end

    local size = math.max( 1, math.Round( markPixels * scale ) )
    local half = size * 0.5

    -- the screen and the eyes, read once for the whole pass: a mark is three multiplies away from a pixel
    local screen = haptic.screen
    local midX, midY, focal = screen.midX, screen.midY, screen.focal
    local edgeX, edgeY = screen.w + size, screen.h + size

    local ex, ey, ez = haptic.eyePos:Unpack()
    local fx, fy, fz = haptic.eyeForward:Unpack()
    local lx, ly, lz = haptic.eyeLeft:Unpack()
    local ux, uy, uz = haptic.eyeUp:Unpack()

    local groundAlpha = markColor.a * markAlpha
    local skyAlpha = skyColor.a * markAlpha

    -- the colour is only set again where the marks change from open sky to covered, and they're stored in the
    -- order they were found, so a room's worth of them share one. -1 is neither answer, so the first mark drawn
    -- always sets the colour rather than matching a marker that hasn't been set
    local drewSky = -1

    for i = 1, count do
        local mx, my, mz = marks[i]:Unpack()
        local ox, oy, oz = mx - ex, my - ey, mz - ez

        local ahead = ox * fx + oy * fy + oz * fz
        if ahead > 0.01 then
            local x = midX - focal * ( ox * lx + oy * ly + oz * lz ) / ahead
            local y = midY - focal * ( ox * ux + oy * uy + oz * uz ) / ahead
            if x > -size and x < edgeX and y > -size and y < edgeY then
                local sky = markSky[i]
                if sky ~= drewSky then
                    drewSky = sky
                    local color, alpha = markColor, groundAlpha
                    if sky then color, alpha = skyColor, skyAlpha end

                    drawColor:SetUnpacked( color.r, color.g, color.b, alpha )
                    surface.SetDrawColor( drawColor )

                end
                surface.DrawRect( math.floor( x - half ), math.floor( y - half ), size, size )

            end
        end
    end
end


-- What the other files use --------------------------------------------------

haptic.groundThink = groundThink
haptic.stopScanSound = stopScanSound
haptic.drawGround = drawGround
