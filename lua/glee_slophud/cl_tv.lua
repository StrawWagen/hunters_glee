
-- The TV in the corner of the Slop HUD bargain
-- it's static until it isn't, and when it isn't, it's loud
-- holding Alt puts it away
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local staticFrameSeconds = 0.05

-- the tv is what you watch until the phone comes out, and it's back as soon as the phone's gone
-- a tenth of a second so a frame between the two drawing doesn't make it flicker
local returnDelay = 0.1

local pictureBroadcastSeconds = 6 -- a video lasts as long as it is
local broadcastMeanSeconds = 10 -- on average, it changes channel this often while it's out

local toggleSound = "hunters_glee/slop/tv_toggle.mp3"

-- a tape going in, the picture tears and rolls for this long and the channel's own sound waits for it
local insertSound = "hunters_glee/slop/vhs_insert.mp3"
local insertSeconds = 2.5
local insertStrips = 12
local insertMaxShift = 0.25 -- of the screen's width, at the worst

local frameMat = Material( "hunters_glee/slop/tv/frame.png", "smooth" )

-- each folder in tv/ is a combo, a broadcast picks one and then one image and one sound from it
--   materials/hunters_glee/slop/tv/<name>/*.png
--   sound/hunters_glee/slop/tv/<name>/*.mp3 or .wav, none is fine
-- tv/static/ is the static, it has no sounds
-- a folder starting with video_ is a video, see Videos in cl_shared.lua
--   it twitches on its first frames while the tape goes in, then plays from the top with its sound
local combos = {}
for _, name in ipairs( shared.FindFolders( "tv" ) ) do
    if name == "static" then continue end

    local folder = "tv/" .. name
    local combo = { name = name }
    if string.StartsWith( name, shared.videoPrefix ) then
        combo.video = shared.LoadVideo( folder )
        combo.images = combo.video.frames
        combo.sounds = combo.video.sounds

    else
        combo.images = shared.LoadPictures( folder .. "/*.png", "smooth" )
        combo.sounds = shared.FindAnySounds( folder .. "/*" )

    end

    if #combo.images > 0 then combos[#combos + 1] = combo end

end

-- cl_huntersglee_slop_tv <part of a folder's name>
-- cuts to a broadcast now, the one whose folder has that in its name, or a random one if there isn't one. Needs developer 1
concommand.Add( "cl_huntersglee_slop_tv", function( _, _, _, argString )
    if GetConVar( "developer" ):GetInt() <= 0 then return end

    local slop = shared.active
    if not slop then print( "Buy the Slop HUD first" ) return end

    local shown = slop.tv.Broadcast( string.lower( argString ) )
    if shown then print( "Broadcasting " .. shown ) else print( "There's nothing in tv/" ) end

end )

return function( slop )
    local tv = {}

    local hideProgress = 1 -- 1 is put away, 0 is out
    local broadcastLeft = 0
    local broadcastMat = nil
    local broadcastShowing = nil -- when it's a video, see shared.StartVideo
    local broadcastStart = 0
    local lastGaveWay = -math.huge

    -- call it every frame something else needs the corner
    function tv.GiveWay()
        lastGaveWay = CurTime()

    end

    -- cuts to a broadcast now, with the tape going in
    -- combo is optional, a random one if you leave it out
    local function broadcast( combo )
        if #combos <= 0 then return end

        combo = combo or combos[math.random( #combos )]
        broadcastStart = CurTime()

        -- the last one's sound, if it's being replaced
        slop.effect:TimerRemove( "slop_tvsound" )

        if combo.video then
            broadcastLeft = insertSeconds + combo.video.seconds
            broadcastShowing = shared.StartVideo( combo.video, broadcastStart + insertSeconds )

        else
            broadcastLeft = pictureBroadcastSeconds
            broadcastShowing = nil
            broadcastMat = combo.images[math.random( #combo.images )]

        end

        surface.PlaySound( insertSound )

        if #combo.sounds <= 0 then return end

        slop.effect:Timer( "slop_tvsound", insertSeconds, 1, function()
            surface.PlaySound( combo.sounds[math.random( #combo.sounds )] )

        end )
    end

    -- partOfName is optional, a random one if it's empty or nothing has it
    -- returns the folder it's showing, false if there's nothing in tv/
    function tv.Broadcast( partOfName )
        local matching = {}
        for _, combo in ipairs( combos ) do
            if partOfName ~= "" and string.find( string.lower( combo.name ), partOfName, 1, true ) then matching[#matching + 1] = combo end

        end

        if #matching <= 0 then matching = combos end
        if #matching <= 0 then return false end

        local combo = matching[math.random( #matching )]
        broadcast( combo )

        return combo.name

    end

    slop.effect:Timer( "slop_tvbroadcast", 1, 0, function()
        if not slop:IsAlive() then return end
        if broadcastLeft > 0 then return end
        if hideProgress >= 1 then return end
        if math.random( broadcastMeanSeconds ) ~= 1 then return end

        broadcast()

    end )

    function tv.Draw( scrw, scrh )
        local dt = FrameTime()
        local wasHidden = hideProgress >= 1
        local wasOut = hideProgress <= 0

        local phoneAway = CurTime() - lastGaveWay > returnDelay
        local putAway = slop.owner:KeyDown( IN_WALK ) or not phoneAway
        hideProgress = math.Clamp( hideProgress + ( putAway and dt or -dt ), 0, 1 )

        -- one sound as it settles, either way
        if putAway and not wasHidden and hideProgress >= 1 then surface.PlaySound( toggleSound ) end
        if not putAway and not wasOut and hideProgress <= 0 then surface.PlaySound( toggleSound ) end

        broadcastLeft = math.max( broadcastLeft - dt, 0 )

        local tvw = scrw / 4
        local tvh = scrh / 4
        local tvx = scrw / 1.2

        local outY = scrh - scrh / 3.5
        local awayY = scrh + scrh / 10
        local tvy = Lerp( hideProgress, outY, awayY )

        local screenX = tvx - tvw / 1.6
        local screenW = tvw * 1.1

        local flashing = terminator_Extras.glee_FlashingLightsOn() -- without it, no tearing, and the static holds still

        if broadcastLeft > 0 then
            surface.SetDrawColor( 255, 255, 255 )
            surface.SetMaterial( broadcastShowing and shared.VideoFrame( broadcastShowing ) or broadcastMat )

            local sinceInsert = CurTime() - broadcastStart
            local tear = flashing and math.Clamp( 1 - sinceInsert / insertSeconds, 0, 1 ) or 0
            if tear <= 0 then
                surface.DrawTexturedRect( screenX, tvy, screenW, tvh )

            else
                -- the picture in slices, each knocked sideways, with a dark band rolling down through it
                render.SetScissorRect( screenX, tvy, screenX + screenW, tvy + tvh, true )

                local stripH = tvh / insertStrips
                for strip = 0, insertStrips - 1 do
                    local shift = ( math.random() - 0.5 ) * 2 * tear * tear * screenW * insertMaxShift
                    surface.DrawTexturedRectUV(
                        screenX + shift, tvy + strip * stripH, screenW, stripH + 1,
                        0, strip / insertStrips, 1, ( strip + 1 ) / insertStrips
                    )

                end

                local bandH = tvh * 0.15
                local bandY = tvy + ( ( sinceInsert * 1.2 ) % 1 ) * ( tvh + bandH ) - bandH
                surface.SetDrawColor( 0, 0, 0, 220 * tear )
                surface.DrawRect( screenX, bandY, screenW, bandH )
                surface.SetDrawColor( 255, 255, 255, 200 * tear )
                surface.DrawRect( screenX, bandY + bandH, screenW, 2 )

                render.SetScissorRect( 0, 0, 0, 0, false )

            end
        end

        -- the static comes back over the end of a broadcast
        local seen = broadcastLeft > 0 and broadcastLeft * 100 or 0
        local staticAlpha = 255 - seen
        local staticFrame = 1
        if flashing then
            staticAlpha = math.random( 255 - seen, 255 - seen * 0.9 )
            staticFrame = math.floor( CurTime() / staticFrameSeconds ) % #shared.staticMats + 1

        end

        surface.SetDrawColor( 255, 255, 255, staticAlpha )
        surface.SetMaterial( shared.staticMats[staticFrame] )
        surface.DrawTexturedRect( screenX, tvy, screenW, tvh )

        surface.SetDrawColor( 255, 255, 255 )
        surface.SetMaterial( frameMat )
        surface.DrawTexturedRect( tvx - tvw, tvy - scrh / 5.6, tvw * 2, tvh * 2 )

    end

    return tv

end
