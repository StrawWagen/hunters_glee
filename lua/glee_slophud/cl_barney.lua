
-- Barney, in the bottom left corner of your screen, watching you play
-- when you kill something he looks at you, says Yeah!, and offers you the beer he owes you
-- a beer calms you down, but he keeps offering, and the more you've had the drunker you get
--
-- the drunk is the cfc_ulx_commands curse's Drunk and DrunkBlur, run on the client, trusting it, there's no server in this
--
-- the pictures, in materials/hunters_glee/slop/barney/
--   sitting_watching.png: him, sat, looking at the game
--   sitting_looking.png: him, sat, looking at you
--   beer.png
-- both sitting ones are cropped at the same scale, so they're drawn at the same scale, not the same height
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local pictureDir = "hunters_glee/slop/barney/"

local watchingMat = Material( pictureDir .. "sitting_watching.png", "smooth" )
local lookingMat = Material( pictureDir .. "sitting_looking.png", "smooth" )
local beerMat = Material( pictureDir .. "beer.png", "smooth" )

local yeahLine = "Yeah!"
local beerLine = "About that beer I owe you."
local refusedLine = "...fine."
local drankLines = { "Cheers.", "Good, huh.", "Thats the stuff.", "Atta boy." }
local promptText = "PRESS USE TO DRINK BEER"

local yeahSound = "vo/npc/barney/ba_ohyeah.wav"
local laughSound = "vo/npc/barney/ba_laugh02.wav"
local drinkSounds = { "npc/barnacle/barnacle_gulp1.wav", "npc/barnacle/barnacle_gulp2.wav" }

local appearsAfterRoundSeconds = 150 -- into the round, he leaves when it ends
local secondsBetweenOffers = { 25, 50 } -- after one's over, before a kill can get him to offer another
local yeahSeconds = 1.6 -- of Yeah!, before the beer
local offerSeconds = 12 -- the beer is held out this long
local afterwardsSeconds = 3 -- he says his piece, then sits back down

local calmPerBeer = 30 -- cortisol off, each
local soberBeers = 2 -- this many in your system and you're still fine
local drunkBeers = 5 -- and this many is as drunk as it gets
local beerWearsOffSeconds = 90 -- each

local pictureHeight = 0.30 -- of the screen, sitting
-- the bottle is drawn bigger than he'd hold, it's the point of him
local beerHeight = 0.55 -- of his height
local beerHandX = 0.82 -- where his hand is on his picture, as fractions of it
local beerHandY = 0.62
local beerTilt = 8 -- degrees
local promptAngle = -12 -- degrees, up and away from the bottle
local promptGrowSeconds = 0.3
local marginFraction = 0.01
local slideSeconds = 0.8

-- Drunk, from cfc_ulx_commands
local springStepsPerSecond = 60 -- the numbers below are per step, so it's the same at any frame rate
local springLength = 200
local springConstant = 0.001
local springDamping = 0.025
local springTilt = 2 -- multiplier for the roll, from how fast the spring is going
local springAngleLimit = 70 -- 0 to 90, exclusive
local blurPassesAtMost = 6
local blurAddAlpha = 0.4
local blurDrawAlpha = 0.8
local blurDelayPerPass = 0.1

local springDistanceLimit = springLength * math.sin( math.rad( springAngleLimit ) )

local sensitivityVar = GetConVar( "sensitivity" )
local yawVar = GetConVar( "m_yaw" )
local pitchVar = GetConVar( "m_pitch" )

return function( slop )
    local barney = {
        phase = "away", -- away, watching, yeah, offering, drank, refused
        since = CurTime(),
        shown = 0, -- how far into view he is, 0 to 1
        line = nil,
        nextOfferAfter = 0,
        beers = 0,
    }

    local function setPhase( phase, line )
        barney.phase = phase
        barney.since = CurTime()
        barney.line = line

    end

    local function drunkness()
        return math.Clamp( ( barney.beers - soberBeers ) / ( drunkBeers - soberBeers ), 0, 1 )

    end

    local function drink()
        barney.beers = barney.beers + 1
        slop:AddCortisol( -calmPerBeer )

        surface.PlaySound( drinkSounds[math.random( #drinkSounds )] )
        surface.PlaySound( laughSound )
        setPhase( "drank", drankLines[math.random( #drankLines )] )

    end

    -- not where he's drawn, they have to wear off while you're dead too
    slop.effect:Timer( "slop_beers", 1, 0, function()
        barney.beers = math.max( 0, barney.beers - 1 / beerWearsOffSeconds )

    end )

    -- anything you kill, he saw
    slop.effect:Hook( "glee_cl_deathnoticeadded", "barney", function( attacker, _inflictor, victim )
        if barney.phase ~= "watching" or CurTime() < barney.nextOfferAfter then return end

        if attacker ~= slop.owner:Nick() or not victim or victim == attacker then return end

        surface.PlaySound( yeahSound )
        setPhase( "yeah", yeahLine )

    end )

    slop.effect:Hook( "KeyPress", "barney", function( ply, key )
        if not IsFirstTimePredicted() then return end
        if ply ~= slop.owner or key ~= IN_USE then return end
        if barney.phase ~= "offering" then return end

        drink()

    end )

    -- Drunk
    -- the curse's own spring, the camera is dragged along behind where you're really looking
    -- how much of it you get is how drunk you are
    local realAng = nil -- where the mouse has really put you
    local springPos = nil
    local springVel = Vector( 0, 0, 0 )
    local lastDrunkAng = nil

    local function springAngles( me )
        local origin = me:EyePos()
        local desiredPos = origin + realAng:Forward() * springLength

        local steps = RealFrameTime() * springStepsPerSecond
        local springAccel = springConstant * ( desiredPos - springPos )
        springPos = springPos + springVel * steps
        springVel = springVel * ( 1 - springDamping ) ^ steps + springAccel * steps

        -- kept near where it should be, or the camera ends up pointing backwards
        local desiredToSpring = springPos - desiredPos
        local lengthSqr = desiredToSpring:LengthSqr()
        if lengthSqr > springDistanceLimit * springDistanceLimit then
            springPos = desiredPos + desiredToSpring * ( springDistanceLimit / math.sqrt( lengthSqr ) )

        end

        local angle = ( springPos - origin ):Angle()
        angle.r = angle:Right():Dot( springVel ) * springTilt

        return angle

    end

    slop.effect:Hook( "CreateMove", "barney", function( cmd )
        local me = slop.owner
        local drunk = drunkness()

        if drunk <= 0 or not slop:IsAlive() then
            realAng = nil
            return

        end

        local isClient = cmd:CommandNumber() == 0

        if not realAng then
            realAng = cmd:GetViewAngles()
            springPos = me:EyePos() + realAng:Forward() * springLength
            springVel = Vector( 0, 0, 0 )
            lastDrunkAng = Angle( realAng.p, realAng.y, realAng.r )

        end

        local sensitivity = sensitivityVar:GetFloat()
        realAng.y = realAng.y - cmd:GetMouseX() * sensitivity * yawVar:GetFloat()
        realAng.p = math.Clamp( realAng.p + cmd:GetMouseY() * sensitivity * pitchVar:GetFloat(), -89, 89 )
        realAng:Normalize()

        if isClient then
            lastDrunkAng = LerpAngle( drunk, realAng, springAngles( me ) )

        end

        cmd:SetViewAngles( lastDrunkAng )

    end )

    slop.effect:Hook( "RenderScreenspaceEffects", "barney", function()
        local drunk = drunkness()
        if drunk <= 0 or not slop:IsAlive() then return end

        for i = 1, math.ceil( drunk * blurPassesAtMost ) do
            DrawMotionBlur( blurAddAlpha, blurDrawAlpha, blurDelayPerPass * i )

        end
    end )

    -- the drawing
    local function drawPicture( mat, x, y, height )
        local width = height * mat:Width() / math.max( 1, mat:Height() )

        surface.SetDrawColor( 255, 255, 255, 255 )
        surface.SetMaterial( mat )
        surface.DrawTexturedRect( x, y, width, height )

        return width

    end

    -- a bad speech bubble, a white box that's slightly crooked, and a tail
    local function drawBubble( text, tailX, bottomY, scrw )
        surface.SetFont( shared.font )
        local textW, textH = surface.GetTextSize( text )
        local padding = textH * 0.5
        local boxW = textW + padding * 2
        local boxH = textH + padding * 2

        -- the tilt swings its corners out a bit, so it's kept clear of the edges by more than the outline
        local edge = boxH * 0.25
        local boxX = math.Clamp( tailX - boxW * 0.7, edge, scrw - boxW - edge )
        local boxY = bottomY - boxH - textH

        local matrix = Matrix()
        matrix:Translate( Vector( boxX + boxW / 2, boxY + boxH / 2, 0 ) )
        matrix:Rotate( Angle( 0, -3, 0 ) )
        matrix:Translate( Vector( -boxW / 2, -boxH / 2, 0 ) )

        cam.PushModelMatrix( matrix )

        surface.SetDrawColor( 0, 0, 0, 255 )
        surface.DrawRect( -3, -3, boxW + 6, boxH + 6 )
        surface.SetDrawColor( 255, 255, 255, 255 )
        surface.DrawRect( 0, 0, boxW, boxH )

        draw.NoTexture()
        local tailBaseX = math.Clamp( tailX - boxX, padding, boxW - padding * 2 )
        surface.SetDrawColor( 0, 0, 0, 255 )
        surface.DrawPoly( { { x = tailBaseX - 3, y = boxH - 1 }, { x = tailBaseX + padding * 2 + 3, y = boxH - 1 }, { x = tailBaseX + padding * 2 + 3, y = boxH + textH + 3 } } )
        surface.SetDrawColor( 255, 255, 255, 255 )
        surface.DrawPoly( { { x = tailBaseX, y = boxH }, { x = tailBaseX + padding * 2, y = boxH }, { x = tailBaseX + padding * 2, y = boxH + textH } } )

        surface.SetTextColor( 0, 0, 0, 255 )
        surface.SetTextPos( padding, padding )
        surface.DrawText( text )

        cam.PopModelMatrix()

    end

    -- raw text, as loud as it can be, as it's meant to be
    local promptColors = { { 255, 0, 0 }, { 255, 255, 0 }, { 255, 255, 255 } }

    -- it comes out of the mouth of the bottle, from nothing to full size, and angles up and away
    local function drawPrompt( mouthX, mouthY, secondsOut, scrw )
        surface.SetFont( shared.font )
        local textW, textH = surface.GetTextSize( promptText )

        local pulse = 1 + math.abs( math.sin( CurTime() * 6 ) ) * 0.15
        local roomW = math.min( scrw * 0.3, scrw - mouthX - scrw * marginFraction ) / 1.15 -- the pulse is up to 15% wider
        local scale = math.min( 3, roomW / textW ) * pulse * math.Clamp( secondsOut / promptGrowSeconds, 0, 1 )

        -- from the bottom left of the text, so it's the corner that's at the bottle
        local matrix = Matrix()
        matrix:Translate( Vector( mouthX + math.Rand( -3, 3 ), mouthY + math.Rand( -3, 3 ), 0 ) )
        matrix:Rotate( Angle( 0, promptAngle + math.sin( CurTime() * 3 ) * 4, 0 ) )
        matrix:Scale( Vector( scale, scale, 1 ) )
        matrix:Translate( Vector( 0, -textH, 0 ) )

        local color = promptColors[1]
        if terminator_Extras.glee_FlashingLightsOn() then color = promptColors[1 + math.floor( CurTime() * 8 ) % #promptColors] end

        cam.PushModelMatrix( matrix )
        surface.SetTextColor( color[1], color[2], color[3], 255 )
        surface.SetTextPos( 0, 0 )
        surface.DrawText( promptText )
        cam.PopModelMatrix()

    end

    local function drawAll( scrw, scrh )
        local time = CurTime()
        local dt = FrameTime()

        -- the loop
        local phase = barney.phase
        local roundLongEnough = slop:GetRoundTime() >= appearsAfterRoundSeconds

        if phase == "away" then
            if roundLongEnough and slop:IsStartupOver() then
                setPhase( "watching" )

            end

        elseif not roundLongEnough then
            -- the round ended, he goes with it
            setPhase( "away" )

        elseif phase == "yeah" then
            if time - barney.since >= yeahSeconds then setPhase( "offering", beerLine ) end

        elseif phase == "offering" then
            if time - barney.since >= offerSeconds then
                surface.PlaySound( laughSound )
                setPhase( "refused", refusedLine )

            end

        elseif phase == "drank" or phase == "refused" then
            if time - barney.since >= afterwardsSeconds then
                barney.nextOfferAfter = time + math.Rand( secondsBetweenOffers[1], secondsBetweenOffers[2] )
                setPhase( "watching" )

            end
        end

        barney.shown = math.Approach( barney.shown, barney.phase == "away" and 0 or 1, dt / slideSeconds )
        if barney.shown <= 0 then return end

        -- he's looking at you for everything but sitting there
        local looking = barney.phase ~= "watching" and barney.phase ~= "away"
        local mat = looking and lookingMat or watchingMat

        -- pictureHeight is how tall the looking one is, the other is the same size as pixels
        local pixelSize = scrh * pictureHeight / math.max( 1, lookingMat:Height() )
        local height = mat:Height() * pixelSize
        local width = mat:Width() * pixelSize
        local margin = scrw * marginFraction
        local x = margin
        local y = scrh - height + ( 1 - barney.shown ) * height

        drawPicture( mat, x, y, height )

        if barney.line then
            drawBubble( barney.line, x + width * 0.6, y + height * 0.1, scrw )

        end

        if barney.phase == "offering" then
            -- in his hand, tipping a little
            local beerH = height * beerHeight
            local beerW = beerH * beerMat:Width() / math.max( 1, beerMat:Height() )
            local beerX = x + width * beerHandX
            local beerY = y + height * beerHandY
            local tilt = beerTilt + math.sin( time * 3 ) * 4

            surface.SetDrawColor( 255, 255, 255, 255 )
            surface.SetMaterial( beerMat )
            surface.DrawTexturedRectRotated( beerX, beerY, beerW, beerH, tilt )

            local mouthX = beerX - math.sin( math.rad( tilt ) ) * beerH / 2
            local mouthY = beerY - math.cos( math.rad( tilt ) ) * beerH / 2
            drawPrompt( mouthX, mouthY, time - barney.since, scrw )

        end
    end

    return { Draw = drawAll }

end
