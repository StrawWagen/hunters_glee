-- The audio goggles' ground survey, included by cl_init.lua.
-- every frame a few rays leave the wearer's eyes in random directions, each bouncing off whatever it finds ten
-- times, and every bounce that lands on a surface flat enough to stand on leaves a mark. the marks pile up into
-- a map of the walkable floor, drawn on the lens with the sound blips, and kept on the weapon it belongs to.
-- where enough marks fill a patch of that floor, the patch is drawn as one plane instead of its dots, see
-- cl_planes.lua.
-- four switches in the wheel: whether it surveys, whether the marks are drawn, the same map drawn alone from
-- above, and wiping the marks.
-- what it finds goes to the server after five seconds, which keeps it on the weapon, so the floor one wearer
-- walked is still there for whoever picks the goggles up next. see sv_ground.lua.

local haptic = SWEP.Haptic
local cellOf = SWEP.CellOf -- the same cells the server keeps them in, see shared.lua
local planes = SWEP.GroundPlanes -- the patches of floor the marks have filled in, see cl_planes.lua

-- a surface this upright, by its normal, can be walked on: about 45 degrees off flat
local walkableZ = 0.7
local shotsPerFrame = 5 -- rays leaving the eyes each frame, each one on a path of its own
local bounces = 10
local reach = 4096 -- how far one leg goes before it gives up

-- no cap on any of these: the map grows for as long as it is walked, and the limits are the machine's
local marks = {}
local markSky = {} -- whether a mark is under open sky, see underSky
local marked = {}
local markCount = 0
local planesDirty = true -- the planes lag the marks: any new mark, or a wipe, asks for a rebuild
local planeBuiltMarks = 0 -- how many marks the last walk started with, so a rebuild waits for new ground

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
    planesDirty = true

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
    planesDirty = true
    planeBuiltMarks = 0
    planes.clear() -- the last map's planes would otherwise outlive it until the next build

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
-- walls with sound. one looping channel rather than a sound per scan: rays leave every frame, so a sound per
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
    -- the plane walk gets a slice of every frame, whether or not the survey is still running
    planes.step()

    syncWith( wep )

    -- the switches, then whether the wearer can see through them at all: the ticking follows surveying exactly
    local surveying = wep:GetGroundOn() and wep:IsGleeSeeing( wearer )
    if surveying then startScanSound() else stopScanSound() end
    if not surveying then return end

    local eye = wearer:EyePos()
    for _ = 1, shotsPerFrame do survey( eye ) end

end


-- Drawing it -----------------------------------------------------------------
-- every mark anywhere on the map, as a tiny square on the lens, and the patches the marks have filled in as
-- filled planes under them. no range limit: a mark on the far side of the world is as big as one under the
-- wearer's feet, the only ones skipped are the ones behind the eyes or off screen, and being drawn on the lens
-- rather than in the world it reads through whatever's in the way
-- a mark under open sky is dark blue, one with a roof over it the hud's yellow

-- a rebuild reads every mark, so one is only asked for once this much new ground has been found, and then no
-- sooner than this: the walk is sliced across frames, so this is its cadence rather than its cost
local planeRebuildEvery = 0.5
local planeRebuildMarks = 48 -- a walk reads every mark, so it waits for this much new ground to be worth one
local planeBuiltAt = 0

local function refreshPlanes()
    if not planesDirty then return end
    if planes.building() then return end

    local now = CurTime()
    if now - planeBuiltAt < planeRebuildEvery then return end
    if markCount - planeBuiltMarks < planeRebuildMarks then return end

    planeBuiltAt = now
    planeBuiltMarks = markCount
    planesDirty = false
    planes.build( marks, markSky, markCount )

end

-- the suit hud's own yellow, taken from the hl2 style's palette rather than through a handle: a handle hands back
-- white for every colour role while high contrast is on, and the map stays the hud's colour
local styleColors = terminator_Extras.glee_HudStyles.hl2.colors
local markColor = Color( styleColors.text.r, styleColors.text.g, styleColors.text.b, styleColors.text.a )
local skyColor = Color( 25, 70, 190 )

local markPixels = 2
local markAlpha = 0.45

local planeFillAlpha = 0.20 -- a plane's fill, as a share of the mark's own alpha: a wash under the blips, and
-- no outline on purpose: neighbouring patches meeting at the same alpha read as one floor rather than a grid

local drawColor = Color( 0, 0, 0 )

-- DrawPoly walks the table's length, so a four-point shape always fills all five and repeats its last point:
-- a zero-length edge that draws nothing, rather than a fifth corner left over from the shape before
local planePoly = {
    { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 },
    { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 },
}

-- a polygon is only filled on the side its corners wind towards, so a patch over the wearer's head is blank
-- from below unless the same corners are walked the other way too. this is that second winding
local planePolyBack = {
    { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 },
    { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 },
}

-- a polygon is filled with whichever material happens to be bound, which during the world's render is whatever
-- the last panel painted with, and the cursor's is transparent where it matters. this one is the fill's own
-- texture, so its mesh and grain read as the lens' phosphor rather than as something painted underneath
local planeMat = Material( "vgui/hud/ahd20_plane.png", "noclamp smooth" )
if planeMat:IsError() then planeMat = Material( "vgui/white" ) end
local whiteMat = Material( "vgui/white" )

-- a polygon is only textured where its corners carry u, v: without them every corner reads the same texel and
-- the fill comes out flat. one tile per this many pixels keeps the grain the same size on screen however far
-- off a patch is, and neighbouring patches line up because the corners are screen pixels to begin with
local planeTilePx = 128

local function tilePoly( poly )
    for i = 1, 5 do
        local point = poly[i]
        point.u, point.v = point.x / planeTilePx, point.y / planeTilePx

    end
end

-- a mark's colour at a share of its own alpha: the hud's yellow under a roof, blue under open sky
local function useMarkColor( sky, alpha )
    local color = markColor
    if sky then color = skyColor end

    drawColor:SetUnpacked( color.r, color.g, color.b, color.a * alpha )
    surface.SetDrawColor( drawColor )

end

-- the dots go out as one vertex coloured mesh rather than a surface.DrawRect each: with many objects a full
-- plan puts thousands on the screen in a frame, and that many queued draws overflows the engine's render
-- queue ("Render queue too large, flushing!"), stuttering the frame and sometimes crashing when the view
-- changes. one mesh is one draw whatever the count, but the engine's index buffer holds 32768 16-bit indices
-- and a quad is six of them, so more than 5461 quads in one mesh is "too many indices for index buffer"
local dotBatch = 4096 -- quads per mesh, safely under that limit
local dotList = {} -- which dots fell on the screen this frame

local function emitDot( x, y, size, color, alpha )
    local x0, y0 = math.floor( x - size * 0.5 ), math.floor( y - size * 0.5 )
    local x1, y1 = x0 + size, y0 + size
    local r, g, b, a = color.r, color.g, color.b, color.a * alpha

    -- every vertex carries its own colour: the mesh library holds no vertex state between AdvanceVertex calls,
    -- so a colour set once per quad leaves the other three vertices with whatever the buffer had, which reads
    -- as a dot flashing random colours
    mesh.Color( r, g, b, a )
    mesh.Position( x0, y0, 0 )
    mesh.AdvanceVertex()
    mesh.Color( r, g, b, a )
    mesh.Position( x1, y0, 0 )
    mesh.AdvanceVertex()
    mesh.Color( r, g, b, a )
    mesh.Position( x1, y1, 0 )
    mesh.AdvanceVertex()
    mesh.Color( r, g, b, a )
    mesh.Position( x0, y1, 0 )
    mesh.AdvanceVertex()

end

-- The picture, held in screen space ------------------------------------------
-- the marks live in the world, but the lens is a display: both maps are projected here, on the display
-- pass, and drawn from those pixels until the next one, patches and dots alike. turning the head steps
-- the picture along instead of sliding it, which reads as an instrument sampling the room, not a window.

local dotX, dotY = {}, {}
local dotOn = {}

local lensPts = {} -- per plane, eight numbers: its corners' pixels on the lens, clockwise
local lensPtsN = {} -- per plane, how many corners survived the near clip
local lensShown = {} -- per plane, whether any part of it landed on the screen

-- the plan from above keeps its own pixels, sampled on the same pass
local mapDotX, mapDotY, mapDotZ = {}, {}, {}
local mapPts = {} -- per plane, eight numbers: its corners' pixels on the plan
local mapShown = {} -- per plane, whether any part of it landed on the screen

-- which set of planes the last pass projected, and how many: a rebuild in between makes these pixels out of
-- date, so the drawing leaves the planes until the next pass rather than pairing them with the wrong shape
local sampledPlaneVersion = -1
local sampledPlaneCount = 0

local mapRange = 6000 -- how far out the screen's shorter half reaches, in units: a plan of what's around them
local mapDotPixels = 3 -- 1080p pixels, times the style's scale
local mapAlpha = 0.9
local mapPlaneFillAlpha = 0.38 -- a plane's fill, as a share of the mark's own alpha
local mapFadeMin = 0.05 -- a dot or patch a full mapFadeRange above or below the wearer keeps this share of its
-- alpha, so the plan darkens away from their own height and the floor they stand on reads brightest
local mapFadeRange = 256 -- how far up or down, in units, until a mark is as dark as the plan gets: two storeys
local mapBackdrop = 204 -- the black's alpha: 20% see-through, so the room reads faintly under the plan
local mapMargin = 64 -- the black runs past the screen's edge, so the flip's slide can't open a gap

local function sampleScreen()
    local count = markCount
    if count == 0 then
        sampledPlaneVersion = planes.version
        sampledPlaneCount = 0
        return

    end

    refreshPlanes()

    local screen = haptic.screen
    local midX, midY, focal = screen.midX, screen.midY, screen.focal
    local screenW, screenH = screen.w, screen.h

    local ex, ey, ez = haptic.eyePos:Unpack()
    local fx, fy, fz = haptic.eyeForward:Unpack()
    local lx, ly, lz = haptic.eyeLeft:Unpack()
    local ux, uy, uz = haptic.eyeUp:Unpack()

    -- the lens' dots: a bearing to each mark, projected through the eye's own frame
    for i = 1, count do
        local mx, my, mz = marks[i]:Unpack()
        local ox, oy, oz = mx - ex, my - ey, mz - ez

        local ahead = ox * fx + oy * fy + oz * fz
        if ahead > 0.01 then
            dotX[i] = midX - focal * ( ox * lx + oy * ly + oz * lz ) / ahead
            dotY[i] = midY - focal * ( ox * ux + oy * uy + oz * uz ) / ahead
            dotOn[i] = true

        else
            dotOn[i] = false

        end
    end

    local planeCount = planes.count
    sampledPlaneVersion = planes.version
    sampledPlaneCount = planeCount
    if planeCount > 0 then
        local quad, out = planes.quad, planes.quadOut

        -- the patches on the lens, in the eyes' own frame: a corner is ahead along the view, then left and
        -- up from it. one behind the eyes is cut away before it's projected, or it turns the shape inside out
        local function corner( i, wx, wy, wz )
            local ox, oy, oz = wx - ex, wy - ey, wz - ez
            local at = i * 3
            quad[at - 2] = ox * fx + oy * fy + oz * fz
            quad[at - 1] = ox * lx + oy * ly + oz * lz
            quad[at] = ox * ux + oy * uy + oz * uz

        end

        for p = 1, planeCount do
            local plane = planes.planes[p]

            -- the corners run clockwise on screen, like every other polygon here: wound the other way they're
            -- culled. each carries its own height off the fitted plane, so a patch that sits on a slope lies
            -- along the slope instead of floating flat at the average of its marks
            corner( 1, plane.xa, plane.ya, plane.zA )
            corner( 2, plane.xa, plane.yb, plane.zB )
            corner( 3, plane.xb, plane.yb, plane.zC )
            corner( 4, plane.xb, plane.ya, plane.zD )

            local points = planes.clipQuad( 4 )
            if points >= 3 then
                local at = ( p - 1 ) * 8
                local left, right, top, bottom
                for i = 1, points do
                    local b = i * 3
                    local ahead = out[b - 2]
                    local px = midX - focal * out[b - 1] / ahead
                    local py = midY - focal * out[b] / ahead
                    lensPts[at + i * 2 - 1] = px
                    lensPts[at + i * 2] = py

                    if i == 1 then
                        left, right, top, bottom = px, px, py, py

                    else
                        if px < left then left = px elseif px > right then right = px end
                        if py < top then top = py elseif py > bottom then bottom = py end

                    end
                end
                lensPtsN[p] = points
                -- a plane entirely off the screen isn't drawn: it's two polygons a frame for pixels nobody
                -- can see, and a map's worth of them is a lot of queued draws
                lensShown[p] = right > 0 and left < screenW and bottom > 0 and top < screenH

            else
                lensPtsN[p] = nil
                lensShown[p] = nil

            end
        end
    end

    -- the plan's dots, from the floor's forward and right taken off the yaw alone: the map doesn't pitch
    -- when they look up or down
    local mfx, mfy = fx, fy
    local flat = math.sqrt( mfx * mfx + mfy * mfy )
    if flat < 0.001 then
        local yaw = math.rad( LocalPlayer():EyeAngles().yaw )
        mfx, mfy = math.cos( yaw ), math.sin( yaw )
        flat = 1

    end
    mfx, mfy = mfx / flat, mfy / flat
    local rx, ry = mfy, -mfx -- the wearer's right, on the floor
    local perUnit = math.min( screenW, screenH ) * 0.5 / mapRange

    for i = 1, count do
        local mx, my, mz = marks[i]:Unpack()
        local ox, oy = mx - ex, my - ey
        mapDotX[i] = midX + ( ox * rx + oy * ry ) * perUnit
        mapDotY[i] = midY - ( ox * mfx + oy * mfy ) * perUnit
        mapDotZ[i] = mz

    end

    if planeCount > 0 then
        local function put( at, k, wx, wy )
            local ox, oy = wx - ex, wy - ey
            mapPts[at + k * 2 - 1] = midX + ( ox * rx + oy * ry ) * perUnit
            mapPts[at + k * 2] = midY - ( ox * mfx + oy * mfy ) * perUnit

        end

        for p = 1, planeCount do
            local plane = planes.planes[p]
            local at = ( p - 1 ) * 8

            put( at, 1, plane.xa, plane.ya )
            put( at, 2, plane.xa, plane.yb )
            put( at, 3, plane.xb, plane.yb )
            put( at, 4, plane.xb, plane.ya )

            -- a plane with nothing of itself on the screen is skipped: at this range most of a map is off it
            local left, right = mapPts[at + 1], mapPts[at + 1]
            local top, bottom = mapPts[at + 2], mapPts[at + 2]
            for k = 2, 4 do
                local x, y = mapPts[at + k * 2 - 1], mapPts[at + k * 2]
                if x < left then left = x elseif x > right then right = x end
                if y < top then top = y elseif y > bottom then bottom = y end

            end

            mapShown[p] = right > 0 and left < screenW and bottom > 0 and top < screenH
        end
    end
end

local function drawGround( scale )
    local count = markCount
    if count == 0 then return end

    local size = math.max( 1, math.Round( markPixels * scale ) )

    local screen = haptic.screen
    local edgeX, edgeY = screen.w + size, screen.h + size

    -- the filled patches first, from the corners the last sample pass left: nothing here reads the world
    local planeCount = 0
    if planes.version == sampledPlaneVersion then planeCount = math.min( sampledPlaneCount, planes.count ) end
    if planeCount > 0 then
        surface.SetMaterial( planeMat )

        for p = 1, planeCount do
            local points = lensPtsN[p]
            if points and lensShown[p] then
                local at = ( p - 1 ) * 8
                for i = 1, points do
                    planePoly[i].x = lensPts[at + i * 2 - 1]
                    planePoly[i].y = lensPts[at + i * 2]

                end
                -- DrawPoly walks the table's length, so the corners past the last one repeat it: zero-length
                -- edges that draw nothing, rather than leftovers from the patch before
                for i = points + 1, 5 do
                    planePoly[i].x, planePoly[i].y = planePoly[points].x, planePoly[points].y

                end
                tilePoly( planePoly )

                -- the same shape walked backwards, so the face turned away from the eyes is filled as well
                for i = 1, points do
                    local back, front = planePolyBack[i], planePoly[points + 1 - i]
                    back.x, back.y = front.x, front.y

                end
                for i = points + 1, 5 do
                    planePolyBack[i].x, planePolyBack[i].y = planePolyBack[points].x, planePolyBack[points].y

                end
                tilePoly( planePolyBack )

                useMarkColor( planes.planes[p].sky, planeFillAlpha )
                surface.DrawPoly( planePoly )
                surface.DrawPoly( planePolyBack )
            end
        end
    end

    -- the plane pass leaves its grain bound; every surface.DrawRect after this (the contacts' squares and
    -- brackets) would be textured with it instead of solid colour
    surface.SetMaterial( whiteMat )

    -- only the dots that landed on the screen are collected, and they go out as one mesh, see emitDot
    local shown = 0
    for i = 1, count do
        if dotOn[i] then
            local x, y = dotX[i], dotY[i]
            if x > -size and x < edgeX and y > -size and y < edgeY and not planes.covered[i] then
                shown = shown + 1
                dotList[shown] = i

            end
        end
    end

    if shown > 0 then
        render.SetColorMaterial()
        local first = 1
        while first <= shown do
            local last = math.min( first + dotBatch - 1, shown )
            mesh.Begin( MATERIAL_QUADS, last - first + 1 )
            for k = first, last do
                local i = dotList[k]
                emitDot( dotX[i], dotY[i], size, markSky[i] and skyColor or markColor, markAlpha )

            end
            mesh.End()
            first = last + 1

        end
    end
end


-- The map from above ----------------------------------------------------------
-- the wheel's Top Down: every mark as a dot on black, seen from straight above, with the way the wearer faces
-- up the screen. nothing else is drawn: no lens, no contacts, no text, and the picture behind is covered
-- rather than mixed with. the dots keep the map's own colours, blue under open sky and yellow under a roof.

-- shiftY is GleeFlipOffset's slide, so the black still covers the screen while the goggles are flipping
local function drawGroundTop( scale, shiftY )
    surface.SetMaterial( whiteMat )
    surface.SetDrawColor( 0, 0, 0, mapBackdrop )
    surface.DrawRect( -mapMargin, -shiftY - mapMargin, ScrW() + mapMargin * 2, ScrH() + mapMargin * 2 )

    local count = markCount
    if count == 0 then return end

    local screenW, screenH = ScrW(), ScrH()

    -- the plan darkens away from the wearer's own height: the further up or down a patch or a dot sits from
    -- the floor they stand on, the fainter it is, so their own storey reads brightest and the ones above and
    -- below fall back
    local feetZ = LocalPlayer():GetPos().z
    local function fadeOf( z )
        local share = math.abs( z - feetZ ) / mapFadeRange
        if share > 1 then share = 1 end
        return 1 - ( 1 - mapFadeMin ) * share

    end

    -- the filled patches, where the dots would fall, then the dots left outside them: both from the last pass
    local planeCount = 0
    if planes.version == sampledPlaneVersion then planeCount = math.min( sampledPlaneCount, planes.count ) end
    if planeCount > 0 then
        surface.SetMaterial( planeMat )

        for p = 1, planeCount do
            if mapShown[p] then
                local at = ( p - 1 ) * 8
                for i = 1, 4 do
                    planePoly[i].x = mapPts[at + i * 2 - 1]
                    planePoly[i].y = mapPts[at + i * 2]

                end
                planePoly[5].x, planePoly[5].y = planePoly[4].x, planePoly[4].y
                tilePoly( planePoly )

                -- the patch's own height, its four corners' average over the fitted slope
                local plane = planes.planes[p]
                local fade = fadeOf( ( plane.zA + plane.zB + plane.zC + plane.zD ) * 0.25 )
                useMarkColor( plane.sky, mapPlaneFillAlpha * fade )
                surface.DrawPoly( planePoly )

            end
        end

        surface.SetMaterial( whiteMat )
    end

    local size = math.max( 1, math.Round( mapDotPixels * scale ) )
    local edgeX, edgeY = screenW + size, screenH + size

    -- a mark found since the last pass has no pixel yet: it appears on the next one. only the dots that landed
    -- on the screen are collected, and they go out as one mesh, see emitDot
    local shown = 0
    for i = 1, count do
        local x, y = mapDotX[i], mapDotY[i]
        if x and x > -size and x < edgeX and y > -size and y < edgeY and not planes.covered[i] then
            shown = shown + 1
            dotList[shown] = i

        end
    end

    if shown > 0 then
        render.SetColorMaterial()
        local first = 1
        while first <= shown do
            local last = math.min( first + dotBatch - 1, shown )
            mesh.Begin( MATERIAL_QUADS, last - first + 1 )
            for k = first, last do
                local i = dotList[k]
                emitDot( mapDotX[i], mapDotY[i], size, markSky[i] and skyColor or markColor,
                    mapAlpha * fadeOf( mapDotZ[i] ) )

            end
            mesh.End()
            first = last + 1

        end
    end
end


-- where a world point lands on the plan from above right now: the same floor axes and scale the map's own
-- dots are projected through, so a sound's blip sits on the floor it was heard on and turns with the wearer
local function mapOnPlan( pos )
    local eye = haptic.eyePos
    local fx, fy = haptic.eyeForward.x, haptic.eyeForward.y
    local flat = math.sqrt( fx * fx + fy * fy )
    if flat < 0.001 then
        local yaw = math.rad( LocalPlayer():EyeAngles().yaw )
        fx, fy = math.cos( yaw ), math.sin( yaw )
        flat = 1

    end
    fx, fy = fx / flat, fy / flat
    local rx, ry = fy, -fx
    local perUnit = math.min( haptic.screen.w, haptic.screen.h ) * 0.5 / mapRange
    local ox, oy = pos.x - eye.x, pos.y - eye.y
    return haptic.screen.midX + ( ox * rx + oy * ry ) * perUnit,
        haptic.screen.midY - ( ox * fx + oy * fy ) * perUnit

end


-- What the other files use --------------------------------------------------

haptic.groundThink = groundThink
haptic.stopScanSound = stopScanSound
haptic.drawGround = drawGround
haptic.drawGroundTop = drawGroundTop
haptic.mapOnPlan = mapOnPlan
haptic.sampleScreen = sampleScreen
haptic.planesStale = function() return planes.version ~= sampledPlaneVersion end
