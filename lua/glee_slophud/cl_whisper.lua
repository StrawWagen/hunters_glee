
-- A man leans in from the side of your screen, and whispers in your ear
-- the whisper is played just to the side of your head, so it's in the ear he's nearest
-- the more scared you are the more often he does it
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local pictureMat = Material( "hunters_glee/slop/whisper/whisperer.png", "smooth" )
local whisperSound = "hunters_glee/slop/whisper/whisper.mp3"

local meanSecondsBetween = 150 -- on average, for someone who isn't scared
local cortisolDoublesIt = 50 -- this much cortisol makes it twice as often
local cooldownSeconds = 60 -- after he's gone

local pictureHeight = 0.5 -- of the screen
local topFractions = { 0.1, 0.35 } -- where the top of him can be, down the screen
local slideSeconds = 0.35
local staysAfterSeconds = 0.4 -- after the whisper ends

local earDistance = 25 -- units, the whisper is this far to the side of your head
local soundLevel = 60

-- cl_huntersglee_slop_whisper
-- he whispers now. Needs developer 1
concommand.Add( "cl_huntersglee_slop_whisper", function()
    if GetConVar( "developer" ):GetInt() <= 0 then return end
    if not shared.active then print( "Buy the Slop HUD first" ) return end

    shared.active.whisper.Start()

end )

return function( slop )
    local whisper = nil -- { side, topFraction, startedAt, seconds }, side is 1 for the right of the screen and -1 for the left
    local nextAllowed = CurTime() + math.Rand( meanSecondsBetween / 2, meanSecondsBetween )

    local function start()
        if whisper or not slop:IsAlive() then return end

        local me = slop.owner
        local side = shared.RandomSign()
        whisper = {
            side = side,
            topFraction = math.Rand( topFractions[1], topFractions[2] ),
            startedAt = CurTime(),
            seconds = SoundDuration( whisperSound ),
        }

        sound.Play( whisperSound, me:EyePos() + me:GetRight() * side * earDistance, soundLevel, 100, 1 )

    end

    slop.effect:Timer( "slop_whisper", 1, 0, function()
        if whisper or CurTime() < nextAllowed then return end
        if not slop:IsStartupOver() or slop.phone.IsBigOut() then return end

        local perSecond = ( 1 + slop:GetCortisol() / cortisolDoublesIt ) / meanSecondsBetween
        if math.random() > perSecond then return end

        start()

    end )

    local function drawAll( scrw, scrh )
        if not whisper then return end

        local elapsed = CurTime() - whisper.startedAt
        local total = whisper.seconds + staysAfterSeconds

        if elapsed > total then
            whisper = nil
            nextAllowed = CurTime() + cooldownSeconds
            return

        end

        -- in over the first moments, out over the last
        local shown = math.min( elapsed / slideSeconds, ( total - elapsed ) / slideSeconds, 1 )

        local height = scrh * pictureHeight
        local width = height * pictureMat:Width() / math.max( 1, pictureMat:Height() )
        local y = scrh * whisper.topFraction

        surface.SetDrawColor( 255, 255, 255, 255 )
        surface.SetMaterial( pictureMat )

        -- he's whispering toward the middle of the screen, his hand is on the right of the picture
        -- so on the right side of the screen it's turned around
        if whisper.side < 0 then
            surface.DrawTexturedRect( -width + width * shown, y, width, height )

        else
            surface.DrawTexturedRectUV( scrw - width * shown, y, width, height, 1, 0, 0, 1 )

        end
    end

    return { Draw = drawAll, Start = start }

end
