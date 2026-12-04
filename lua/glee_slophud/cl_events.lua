
-- Things that happen to the screen of someone with the Slop HUD bargain, for no reason
-- keys jingle in your face, a lamer slides past, your posture gets checked
-- and the more scared you are, the more images flash at you
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local keysMat = Material( "hunters_glee/slop/events/keys.png", "smooth" )
local lamerMat = Material( "hunters_glee/slop/events/lamer.png", "smooth" )
local postureMat = Material( "hunters_glee/slop/events/posture_check.png", "smooth" )

local magnifierMat = Material( "hunters_glee/slop/events/magnifying_glass.png", "smooth" )
local magnifierSound = "hunters_glee/slop/hydraulic_press.mp3"

local keysSound = "hunters_glee/slop/keys.mp3"
local lamerSound = "hunters_glee/slop/lamer.mp3"
local postureSound = "hunters_glee/slop/posture_check.mp3"

-- on average, seconds between each, with nothing else going on
local keysMeanSeconds = 120
local lamerMeanSeconds = 150
local postureMeanSeconds = 60

-- the full screen flashes are the images in flash/, except the skull
local flashImages = {}
for _, path in ipairs( shared.flashPaths ) do
    flashImages[#flashImages + 1] = Material( path, "smooth" )

end

-- the ones in the middle are the images in centre/ and errors/
local centreImages = shared.LoadPictures( "centre/*.png", "smooth" )
table.Add( centreImages, shared.LoadPictures( "errors/*.png", "smooth" ) )

local flashSounds = shared.FindSounds( "flash_*.mp3" )

local centreSound = "hunters_glee/slop/radio_beep.mp3"

-- seconds between each when calm, it's shorter the higher the cortisol, 100 is about 3 times as often
local flashMeanSeconds = 45
local centreMeanSeconds = 60

local flashFadePerSecond = 400 -- of 255
local centreSecondsCalm = 0.2 -- longer the scarier

-- somebody's cam, a loop of 67 frames at 20 a second
local mossballFrames = {}
for i = 1, 67 do
    mossballFrames[i] = Material( "hunters_glee/slop/mossball/" .. i .. ".png" )

end

-- a glass that slides over the screen from the right, the sound is it starting to move, in and out
local magnifierMeanSeconds = 90
local magnifierSeconds = 8
local magnifierSpeed = 0.25 -- of the screen width, per second

local mossballMeanSeconds = 50
local mossballSeconds = 7
local mossballFps = 20
local mossballName = "Mossball Cam"

local keysSeconds = 5
local keysStillSpeed = 10 -- units a second, slower than this counts as standing still
local lamerSeconds = 2.5
local postureFadePerSecond = 512 -- of 255, so about half a second

return function( slop )
    local keysLeft = 0
    local keysWaiting = false -- they're due, but you're still moving
    local lamerLeft = 0
    local postureAlpha = 0
    local mossballLeft = 0
    local magnifierLeft = 0
    local magnifierPos = nil -- x of its left edge, nil until there's a screen width
    local lastMagnifierTarget = nil

    local flashImage = nil
    local flashAlpha = 0
    local centreImage = nil
    local centreLeft = 0
    local centreSeconds = 1

    slop.effect:Timer( "slop_events", 1, 0, function()
        if not slop:IsAlive() or not slop:IsStartupOver() then return end

        if keysLeft <= 0 and not keysWaiting and math.random( keysMeanSeconds ) == 1 then
            keysWaiting = true

        end

        -- they jingle once you've stopped moving
        if keysWaiting and slop.owner:GetVelocity():Length() < keysStillSpeed then
            keysWaiting = false
            keysLeft = keysSeconds
            surface.PlaySound( keysSound )

        end

        if lamerLeft <= 0 and math.random( lamerMeanSeconds ) == 1 then
            lamerLeft = lamerSeconds
            surface.PlaySound( lamerSound )

        end

        if postureAlpha <= 0 and math.random( postureMeanSeconds ) == 1 then
            postureAlpha = 255
            surface.PlaySound( postureSound )

        end

        if magnifierLeft <= 0 and math.random( magnifierMeanSeconds ) == 1 then
            magnifierLeft = magnifierSeconds

        end

        if mossballLeft <= 0 and math.random( mossballMeanSeconds ) == 1 then
            mossballLeft = mossballSeconds

        end

        if not terminator_Extras.glee_FlashingLightsOn() then return end

        local scared = 1 + slop:GetCortisol() / 50

        if flashAlpha <= 0 and #flashImages > 0 and math.random( math.max( 1, math.floor( flashMeanSeconds / scared ) ) ) == 1 then
            flashImage = flashImages[math.random( #flashImages )]
            flashAlpha = 255
            if #flashSounds > 0 then surface.PlaySound( flashSounds[math.random( #flashSounds )] ) end

        end

        if centreLeft <= 0 and #centreImages > 0 and math.random( math.max( 1, math.floor( centreMeanSeconds / scared ) ) ) == 1 then
            centreImage = centreImages[math.random( #centreImages )]
            centreSeconds = centreSecondsCalm * scared
            centreLeft = centreSeconds
            surface.PlaySound( centreSound )

        end
    end )

    local function drawAll( scrw, scrh )
        local dt = FrameTime()

        if flashAlpha > 0 then
            surface.SetDrawColor( 255, 255, 255, flashAlpha )
            surface.SetMaterial( flashImage )
            surface.DrawTexturedRect( 0, 0, scrw, scrh )

            flashAlpha = flashAlpha - flashFadePerSecond * dt

        end

        if centreLeft > 0 then
            local size = scrw / 8
            local shake = scrw / 128

            surface.SetDrawColor( 255, 255, 255 )
            surface.SetMaterial( centreImage )
            surface.DrawTexturedRect(
                scrw / 2 - size / 2 + math.random( -shake, shake ),
                scrh / 2 - size / 2 + math.random( -shake, shake ),
                size,
                size
            )

            centreLeft = centreLeft - dt

        end

        magnifierPos = magnifierPos or scrw
        local magnifierTarget = magnifierLeft > 0 and scrw / 256 or scrw

        -- the sound is the press starting, so it goes when the slide does
        if magnifierTarget ~= lastMagnifierTarget and lastMagnifierTarget then surface.PlaySound( magnifierSound ) end
        lastMagnifierTarget = magnifierTarget

        magnifierPos = math.Approach( magnifierPos, magnifierTarget, scrw * magnifierSpeed * dt )

        -- it holds still once it's in, and the time only counts down then
        if magnifierLeft > 0 and magnifierPos == scrw / 256 then magnifierLeft = magnifierLeft - dt end

        if magnifierPos < scrw then
            surface.SetDrawColor( 255, 255, 255 )
            surface.SetMaterial( magnifierMat )
            surface.DrawTexturedRect( magnifierPos, 0, scrw, scrh )

        end

        if mossballLeft > 0 then
            local width = scrw / 8
            local height = scrh / 8
            local y = scrh - height - scrh / 16

            surface.SetDrawColor( 255, 255, 255 )
            surface.SetMaterial( mossballFrames[math.floor( CurTime() * mossballFps ) % #mossballFrames + 1] )
            surface.DrawTexturedRect( 0, y, width, height )

            surface.SetFont( shared.font )
            surface.SetTextColor( 255, 255, 255 )
            surface.SetTextPos( 0, y + height )
            surface.DrawText( mossballName )

            mossballLeft = mossballLeft - dt

        end

        if keysLeft > 0 then
            -- the jitter is the flashing part, with it off they just hang there
            local shake = terminator_Extras.glee_FlashingLightsOn() and 30 or 0

            surface.SetDrawColor( 255, 255, 255 )
            surface.SetMaterial( keysMat )
            surface.DrawTexturedRect(
                math.random( 0, shake ),
                scrh / 3 + math.random( 0, shake ),
                scrw / 4 + math.random( 0, shake ),
                scrh / 5 + math.random( 0, shake )
            )

            keysLeft = keysLeft - dt

        end

        if lamerLeft > 0 then
            surface.SetDrawColor( 255, 255, 255 )
            surface.SetMaterial( lamerMat )
            surface.DrawTexturedRect( scrw - lamerLeft * scrw / lamerSeconds, scrh / 8, scrw / 8, scrh / 8 )

            -- the red wash over everything is the flashing part
            if terminator_Extras.glee_FlashingLightsOn() then
                surface.SetDrawColor( 255, 0, 0, 50 )
                surface.DrawRect( 0, 0, scrw, scrh )

            end

            lamerLeft = lamerLeft - dt

        end

        if postureAlpha > 0 then
            surface.SetDrawColor( 255, 255, 255, postureAlpha )
            surface.SetMaterial( postureMat )
            -- bottom left, the right is the tv's
            surface.DrawTexturedRect( 0, scrh * 0.6, scrw / 4, scrh / 4 )

            postureAlpha = postureAlpha - postureFadePerSecond * dt

        end
    end

    return { Draw = drawAll }

end
