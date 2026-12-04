
-- What the Slop HUD bargain says about everyone else
-- names on players, hunters marked through walls, and something over the head of whoever's talking
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local scanRadius = 2000 -- from slop's entity scanner
local threatMat = Material( "hunters_glee/slop/threat.png" )

local white = Color( 255, 255, 255 )
local red = Color( 255, 0, 0 )
local green = Color( 0, 255, 0 )

local foidCalmsAbove = 55 -- with this much estrogen or more, seeing one calms you down instead

local threatScanInterval = 0.5 -- seconds, the scan only has to find them, the drawing follows them every frame
local threatSize = 48
local falseAlarmThreshold = 20 -- of the cortisol, below this, no false alarms
local falseAlarmGapMin = 0.2 -- seconds between false alarms, once it's over
local falseAlarmGapMax = 0.6
local falseAlarmSeconds = 0.15 -- how long each one stays, so they don't depend on the frame rate

local hateMat = Material( "hunters_glee/slop/hate_speech.png" )
local hateSound = "hunters_glee/slop/static.mp3"
local hateSoundCooldown = 6.35 -- the length of the sound
local hateScale = 0.1 -- world units per pixel

-- slop's flashing_text, copies stacked on top of each other at random offsets, so it smears
local labelCopies = 10
local function drawSmeared( text, x, y, color )
    surface.SetFont( shared.font )
    surface.SetTextColor( color )
    for _ = 1, labelCopies do
        surface.SetTextPos( x + math.random( -1, 1 ), y + math.random( -1, 1 ) )
        surface.DrawText( text )

    end
end

local function drawThreat( x, y )
    surface.SetDrawColor( 255, 0, 0 )
    surface.DrawTexturedRectRotated( x, y, threatSize, threatSize, 45 )

    surface.SetTextColor( 255, 0, 0 )
    surface.SetTextPos( x - threatSize, y - threatSize * 1.5 )
    surface.DrawText( "THREAT DETECTED" )

end

return function( slop )
    local scanner = {}

    -- Names
    -- they replace the nameplates of anyone glee would have drawn

    slop.effect:Hook( "glee_cl_nametag_paintoverride", "scanner", function( ent )
        local name = ent:Nick()
        if not name or #name <= 0 then return end -- same as the nametag, "" is hidden

        if ent:GetPos():DistToSqr( slop.owner:GetPos() ) > scanRadius ^ 2 then return true end

        local pos = ent:WorldSpaceCenter():ToScreen()
        if not pos.visible then return true end

        local lineHeight = ScrH() / 54

        if GAMEMODE:IsFemale( ent ) then
            local estrogen = 100 - slop.testosterone
            slop:AddCortisol( estrogen < foidCalmsAbove and FrameTime() or -FrameTime() )

            drawSmeared( "DANGER:", pos.x, pos.y - lineHeight, white )
            drawSmeared( "CORTISOL SPIKE IMMINENT", pos.x, pos.y, white )
            drawSmeared( "AN FOID", pos.x, pos.y + lineHeight, red )
            drawSmeared( name, pos.x, pos.y + lineHeight * 2, red )

        else
            slop:AddCortisol( -FrameTime() )

            surface.SetMaterial( threatMat )
            surface.SetDrawColor( 0, 255, 0 )
            surface.DrawTexturedRectRotated( pos.x, pos.y, ScrW() / 60, ScrW() / 60, 45 )
            drawSmeared( "moid Detected", pos.x, pos.y - lineHeight, green )
            drawSmeared( name, pos.x, pos.y, green )

        end

        return true

    end )

    -- Hate speech
    -- whoever is talking gets this over their head, and the static that goes with it

    local nextHateSound = 0

    slop.effect:Hook( "PostPlayerDraw", "scanner", function( ply )
        if ply == slop.owner then return end
        if not ply:IsSpeaking() then return end

        local pos = ply:GetPos() + Vector( 0, 0, ply:OBBMaxs().z + 10 )

        local angle = ( pos - EyePos() ):Angle()
        angle:RotateAroundAxis( angle:Up(), -90 )
        angle:RotateAroundAxis( angle:Forward(), 90 )

        local wobble = ScrW() / 128
        local width = ScrW() / 8
        local height = ScrH() / 8

        cam.Start3D2D( pos, angle, hateScale )
            surface.SetMaterial( hateMat )
            surface.SetDrawColor( 255, 255, 255 )
            surface.DrawTexturedRect( -width / 2 + math.random( -wobble, wobble ), math.random( -wobble, wobble ), width, height )
        cam.End3D2D()

        if CurTime() > nextHateSound then
            nextHateSound = CurTime() + hateSoundCooldown
            ply:EmitSound( hateSound, 75, 100, 1 )

        end
    end )

    -- Threats
    -- every hunter in range, marked through the walls
    -- and when you're scared enough, a few that aren't there

    local threats = {}
    local nextThreatScan = 0

    local nextFalseAlarm = 0
    local falseAlarmUntil = 0
    local falseAlarmX, falseAlarmY = 0, 0

    local function scanForThreats()
        if CurTime() <= nextThreatScan then return end

        nextThreatScan = CurTime() + threatScanInterval
        threats = {}

        for _, ent in ipairs( ents.FindInSphere( slop.owner:GetPos(), scanRadius ) ) do
            if ent.isTerminatorHunterBased then threats[#threats + 1] = ent end

        end
    end

    function scanner.Draw( scrw, scrh )
        scanForThreats()

        surface.SetFont( shared.font )
        surface.SetMaterial( threatMat )

        for _, ent in ipairs( threats ) do
            if not IsValid( ent ) then continue end

            local screen = ent:WorldSpaceCenter():ToScreen()
            if screen.visible then drawThreat( screen.x, screen.y ) end

        end

        -- they jump around, that's the flashing part
        if not terminator_Extras.glee_FlashingLightsOn() then return end
        if slop:GetCortisol() < falseAlarmThreshold then return end

        if CurTime() > nextFalseAlarm then
            nextFalseAlarm = CurTime() + math.Rand( falseAlarmGapMin, falseAlarmGapMax )
            falseAlarmUntil = CurTime() + falseAlarmSeconds
            falseAlarmX = math.random( scrw )
            falseAlarmY = math.random( scrh )

        end

        if CurTime() <= falseAlarmUntil then drawThreat( falseAlarmX, falseAlarmY ) end

    end

    return scanner

end
