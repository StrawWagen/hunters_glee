
-- What the Slop HUD bargain says about everyone else
-- names on players, hunters, loot crates and presents marked through walls, and something over the head of whoever's talking
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local scanRadius = 2000 -- from slop's entity scanner
local threatMat = Material( "hunters_glee/slop/threat.png" )

local white = Color( 255, 255, 255 )
local red = Color( 255, 0, 0 )
local green = Color( 0, 255, 0 )
local amber = Color( 255, 190, 0 ) -- the turrets' own colour, see lua/glee_turrets/cl_turrets.lua

local foidCalmsAbove = 55 -- with this much estrogen or more, seeing one calms you down instead

-- on dedicated servers it sorts people by guilt instead, croids stop people escaping, foins want them out
-- guilt only exists there, see sh_guilt.lua, developer 1 turns it on for testing
local sortsByGuilt = game.IsDedicated() or GetConVar( "developer" ):GetBool()

local threatScanInterval = 0.5 -- seconds, the scan only has to find them, the drawing follows them every frame
local threatSize = 48
local falseAlarmThreshold = 20 -- of the cortisol, below this, no false alarms
local falseAlarmGapMin = 0.2 -- seconds between false alarms, once it's over
local falseAlarmGapMax = 0.6
local falseAlarmSeconds = 0.15 -- how long each one stays, so they don't depend on the frame rate

-- false loot crates, same cortisol threshold, they stay longer so there's time to go looking
local falseLootGapMin = 0.4
local falseLootGapMax = 1.2
local falseLootSeconds = 0.25

-- loot crates, the real ones and the manhack ones, the hud can't tell what's inside
local lootCrateClass = "item_item_crate"
local lootCrateModel = "models/items/item_item_crate.mdl" -- a manhack crate is a prop_physics with this
local lootCrateLabel = "LOOT CRATE"
local lootCrateBangs = { 1, 12 } -- how many !s, each crate keeps its own
local lootCrateArrow = "\\/"

-- gleemas presents, they shout the same way
local presentClass = "glee_christmas_present"
local presentLabel = "WRAPPED JOY!!!!!!!!"

-- it shouts like the no ammo text, same font and movement, much smaller, see cl_noammo.lua
local lootFont = "glee_slop_lootcrate"
surface.CreateFont( lootFont, {
    font = "Comic Sans MS",
    size = ScrW() / 64,
    weight = 900,
    antialias = false,
    outline = true,
} )

local lootHueDegreesPerSecond = 900
local lootHueDegreesPerLetter = 28
local lootBlinksPerSecond = 12 -- every fourth one is a gap
local lootPulseAmount = 0.12
local lootPulsePerSecond = 9
local lootWobbleDegrees = 6
local lootShakeFraction = 1 / 360 -- of the screen's height
local lootRaiseLines = 2.5 -- the label's middle is this many of its own lines above the crate
local lootArrowGapLines = 1.1 -- the arrow's top is this many lines under the label's

-- skull pickups, a skull emoji on each, through the walls, but only the ones near you
local skullPickupClass = "termhunt_skull_pickup"
local skullEmojiMat = Material( "hunters_glee/slop/skull_emoji.png", "smooth" )
local skullEmojiSize = 1 / 12 -- of the screen's width
local skullShowDistance = 400 -- units, from you, farther ones are left off
local skullPulseAmount = 0.15
local skullPulsePerSecond = 6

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

-- each letter and how wide it is, they don't change, so they're worked out once
local layouts = {}
local function layoutOf( text )
    local layout = layouts[text]
    if layout then return layout end

    surface.SetFont( lootFont )

    local totalWidth, height = surface.GetTextSize( text )
    layout = { total = totalWidth, height = height, letters = {}, widths = {} }
    for i = 1, #text do
        layout.letters[i] = string.sub( text, i, i )
        layout.widths[i] = surface.GetTextSize( layout.letters[i] )

    end

    layouts[text] = layout

    return layout

end

-- every letter its own colour, running round the rainbow and bobbing, x is the left of the row
local function drawRow( layout, x, y, now, flashing )
    for i, letter in ipairs( layout.letters ) do
        local hue = i * lootHueDegreesPerLetter
        if flashing then hue = hue + now * lootHueDegreesPerSecond end

        local color = HSVToColor( hue % 360, 1, 1 )
        local bob = math.sin( now * 14 + i * 0.7 ) * layout.height * 0.1

        surface.SetTextColor( color.r, color.g, color.b, 255 )
        surface.SetTextPos( x, y + bob )
        surface.DrawText( letter )

        x = x + layout.widths[i]

    end
end

local function crateLabel( bangs )
    return lootCrateLabel .. string.rep( "!", bangs )

end

-- x, y is the loot, the label is over it with the arrow under that
local function drawLootLabel( x, y, text )
    local now = CurTime()
    local flashing = terminator_Extras.glee_FlashingLightsOn() -- without it, the same colours held still

    -- gaps in it, hard cuts
    if flashing and math.floor( now * lootBlinksPerSecond ) % 4 == 3 then return end

    local label = layoutOf( text )
    local arrow = layoutOf( lootCrateArrow )

    local pulse = 1 + math.abs( math.sin( now * lootPulsePerSecond ) ) * lootPulseAmount
    local shake = ScrH() * lootShakeFraction

    -- turned and pulsed about the middle of the label, the arrow goes with it
    local matrix = Matrix()
    matrix:Translate( Vector( x + math.Rand( -shake, shake ), y - label.height * lootRaiseLines + math.Rand( -shake, shake ), 0 ) )
    matrix:Rotate( Angle( 0, math.sin( now * 7 ) * lootWobbleDegrees + math.Rand( -1.5, 1.5 ), 0 ) )
    matrix:Scale( Vector( pulse, pulse, 1 ) )
    matrix:Translate( Vector( -label.total / 2, -label.height / 2, 0 ) )

    cam.PushModelMatrix( matrix )
    surface.SetFont( lootFont )

    drawRow( label, 0, 0, now, flashing )
    drawRow( arrow, ( label.total - arrow.total ) / 2, label.height * lootArrowGapLines, now, flashing )

    cam.PopModelMatrix()

end

-- x, y is the skull pickup, the emoji is centered on it. It only throbs with flashing lights on
local function drawSkullEmoji( x, y )
    local size = ScrW() * skullEmojiSize
    if terminator_Extras.glee_FlashingLightsOn() then
        size = size * ( 1 + math.abs( math.sin( CurTime() * skullPulsePerSecond ) ) * skullPulseAmount )

    end

    surface.SetDrawColor( 255, 255, 255 )
    surface.SetMaterial( skullEmojiMat )
    surface.DrawTexturedRect( x - size / 2, y - size / 2, size, size )

end

-- x, y is who it's naming, the marker sits on them
local function drawDetected( label, name, x, y, color )
    local lineHeight = ScrH() / 54

    surface.SetMaterial( threatMat )
    surface.SetDrawColor( color )
    surface.DrawTexturedRectRotated( x, y, ScrW() / 60, ScrW() / 60, 45 )
    drawSmeared( label .. " Detected", x, y - lineHeight, color )
    drawSmeared( name, x, y, color )

end

local function drawDanger( label, name, x, y )
    local lineHeight = ScrH() / 54

    drawSmeared( "DANGER:", x, y - lineHeight, white )
    drawSmeared( "CORTISOL SPIKE IMMINENT", x, y, white )
    drawSmeared( "AN " .. label, x, y + lineHeight, red )
    drawSmeared( name, x, y + lineHeight * 2, red )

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
    -- they replace the nameplates of anyone glee would have drawn, players and turrets

    slop.effect:Hook( "glee_cl_nametag_paintoverride", "scanner", function( ent )
        local name = ent:Nick()
        if not name or #name <= 0 then return end -- same as the nametag, "" is hidden

        if ent:GetPos():DistToSqr( slop.owner:GetPos() ) > scanRadius ^ 2 then return true end

        local pos = ent:WorldSpaceCenter():ToScreen()
        if not pos.visible then return true end

        -- the shop's turrets, floor and heavy, they have names too
        if not ent:IsPlayer() and terminator_Extras.glee_Turrets.IsShopTurret( ent ) then
            drawDetected( "clanker", name, pos.x, pos.y, amber )

        elseif sortsByGuilt then
            if GAMEMODE:GetPlysGuiltLevel( ent ) >= GAMEMODE.PermaGuiltLevels.SOMEWHAT_GUILTY then
                slop:AddCortisol( FrameTime() )
                drawDanger( "CROID", name, pos.x, pos.y )

            else
                slop:AddCortisol( -FrameTime() )
                drawDetected( "foin", name, pos.x, pos.y, green )

            end

        elseif GAMEMODE:IsFemale( ent ) then
            local estrogen = 100 - slop.testosterone
            slop:AddCortisol( estrogen < foidCalmsAbove and FrameTime() or -FrameTime() )
            drawDanger( "FOID", name, pos.x, pos.y )

        else
            slop:AddCortisol( -FrameTime() )
            drawDetected( "moid", name, pos.x, pos.y, green )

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
    -- loot crates are found by the same scan, and are as easily made up
    -- presents are too, but those are always real

    local threats = {}
    local lootCrates = {}
    local presents = {}
    local skulls = {}
    local crateBangs = setmetatable( {}, { __mode = "k" } )
    local nextThreatScan = 0

    local nextFalseAlarm = 0
    local falseAlarmUntil = 0
    local falseAlarmX, falseAlarmY = 0, 0

    local nextFalseLoot = 0
    local falseLootUntil = 0
    local falseLootX, falseLootY = 0, 0
    local falseLootBangs = 1

    local function scanForThreats()
        if CurTime() <= nextThreatScan then return end

        nextThreatScan = CurTime() + threatScanInterval
        threats = {}
        lootCrates = {}
        presents = {}
        skulls = {}

        for _, ent in ipairs( ents.FindInSphere( slop.owner:GetPos(), scanRadius ) ) do
            if ent.isTerminatorHunterBased then
                threats[#threats + 1] = ent

            else
                local class = ent:GetClass()
                if class == skullPickupClass then
                    skulls[#skulls + 1] = ent

                elseif class == presentClass then
                    presents[#presents + 1] = ent

                elseif class == lootCrateClass or ( class == "prop_physics" and string.lower( ent:GetModel() or "" ) == lootCrateModel ) then
                    lootCrates[#lootCrates + 1] = ent

                end
            end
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

        local myPos = slop.owner:GetPos()

        for _, ent in ipairs( skulls ) do
            if not IsValid( ent ) then continue end
            if ent:GetPos():DistToSqr( myPos ) > skullShowDistance ^ 2 then continue end

            local screen = ent:WorldSpaceCenter():ToScreen()
            if screen.visible then drawSkullEmoji( screen.x, screen.y ) end

        end

        for _, ent in ipairs( lootCrates ) do
            if not IsValid( ent ) then continue end

            local screen = ent:WorldSpaceCenter():ToScreen()
            if screen.visible then
                crateBangs[ent] = crateBangs[ent] or math.random( lootCrateBangs[1], lootCrateBangs[2] )
                drawLootLabel( screen.x, screen.y, crateLabel( crateBangs[ent] ) )

            end

        end

        for _, ent in ipairs( presents ) do
            if not IsValid( ent ) then continue end

            local screen = ent:WorldSpaceCenter():ToScreen()
            if screen.visible then drawLootLabel( screen.x, screen.y, presentLabel ) end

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

        local lineHeight = scrh / 54

        if CurTime() > nextFalseLoot then
            nextFalseLoot = CurTime() + math.Rand( falseLootGapMin, falseLootGapMax )
            falseLootUntil = CurTime() + falseLootSeconds
            falseLootX = math.random( scrw )
            falseLootY = math.random( lineHeight * 4, scrh ) -- the label is above it, so it's all on screen
            falseLootBangs = math.random( lootCrateBangs[1], lootCrateBangs[2] )

        end

        if CurTime() <= falseLootUntil then drawLootLabel( falseLootX, falseLootY, crateLabel( falseLootBangs ) ) end

    end

    return scanner

end
