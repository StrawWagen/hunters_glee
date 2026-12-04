
-- Pull the trigger on nothing, and the screen tells you about it
-- it only counts as nothing if the weapon really wants ammo and you really have none, see slotIsEmpty
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local noAmmoText = "NO FUCKING AMMO!!!!!"

-- its own font, nothing else in the hud is this one
local noAmmoFont = "glee_slop_noammo"
surface.CreateFont( noAmmoFont, {
    font = "Comic Sans MS",
    size = ScrW() / 14,
    weight = 900,
    antialias = false,
    outline = true,
} )

local emptyGraceSeconds = 0.15 -- empty this long before a trigger pull counts, so the shot that emptied it doesn't
local lingerSeconds = 0.7 -- stays up this long after the last pull, so a tap is still readable

local centreHeightFraction = 0.3 -- of the screen
local widthFraction = 0.92 -- of the screen, at its biggest

local pulseAmount = 0.12
local pulsePerSecond = 9
local wobbleDegrees = 6
local shakeFraction = 1 / 180 -- of the screen's height

local hueDegreesPerSecond = 900
local hueDegreesPerLetter = 28
local blinksPerSecond = 12 -- every fourth one is a gap

-- the two triggers, and the weapon's own words for what they use
local slots = {
    { key = IN_ATTACK, getAmmoType = "GetPrimaryAmmoType", getClip = "Clip1", getMaxClip = "GetMaxClip1" },
    { key = IN_ATTACK2, getAmmoType = "GetSecondaryAmmoType", getClip = "Clip2", getMaxClip = "GetMaxClip2" },
}

--[[---
@desc Whether this trigger of the weapon has nothing left to shoot.
Only the engine's ammo is asked, a weapon with no ammo type is never empty here.
CustomAmmoDisplay isn't trusted, the radio's says its channel is its clip, and channel 0 isn't empty.

@param ply Player, who's holding it
@param wep Weapon
@param slot table, one of slots

@return boolean, true when its ammo type has no reserve, and the clip is empty if it has a clip
---]]
local function slotIsEmpty( ply, wep, slot )
    if wep.InfiniteAmmo then return false end

    -- -1, melee, tools, the physgun, and everything else that's never out of anything
    local ammoType = wep[slot.getAmmoType]( wep )
    if ammoType < 0 then return false end

    -- a reserve means it can still reload, an empty clip isn't empty yet
    if ply:GetAmmoCount( ammoType ) > 0 then return false end

    -- no clip, shoots straight from the reserve, grenades and the like
    local maxClip = wep[slot.getMaxClip]( wep )
    if maxClip <= 0 then return true end

    -- a clip that's -1 isn't telling us anything
    return wep[slot.getClip]( wep ) == 0

end

return function( slop )
    local watchedWeapon = nil
    local emptySince = {} -- per slot, when it was first seen empty
    local showUntil = 0

    local letters = {}
    for i = 1, #noAmmoText do
        letters[i] = string.sub( noAmmoText, i, i )

    end

    local letterWidths = nil
    local totalWidth = 0
    local textHeight = 0

    local function watchTriggers( now )
        local me = slop.owner
        local wep = me:GetActiveWeapon()

        if not IsValid( wep ) or me:InVehicle() then
            watchedWeapon = nil
            emptySince = {}
            return

        end

        -- a different weapon starts from scratch, it hasn't been empty yet
        if wep ~= watchedWeapon then
            watchedWeapon = wep
            emptySince = {}

        end

        -- clicks that go to a menu, the chat, or the big phone aren't trigger pulls
        local canPull = not vgui.CursorVisible() and not gui.IsGameUIVisible() and not me:IsTyping()

        for i, slot in ipairs( slots ) do
            if slotIsEmpty( me, wep, slot ) then
                emptySince[i] = emptySince[i] or now

                if canPull and me:KeyDown( slot.key ) and now - emptySince[i] >= emptyGraceSeconds then
                    showUntil = now + lingerSeconds

                end
            else
                emptySince[i] = nil

            end
        end
    end

    local function drawText( now, scrw, scrh )
        if not letterWidths then
            surface.SetFont( noAmmoFont )

            letterWidths = {}
            for i, letter in ipairs( letters ) do
                letterWidths[i] = surface.GetTextSize( letter )
                totalWidth = totalWidth + letterWidths[i]

            end

            local _textWidth, height = surface.GetTextSize( noAmmoText )
            textHeight = height

        end

        local flashing = terminator_Extras.glee_FlashingLightsOn() -- without it, it's the same colours, held still

        -- gaps in it, hard cuts
        if flashing and math.floor( now * blinksPerSecond ) % 4 == 3 then return end

        local fit = scrw * widthFraction / ( totalWidth * ( 1 + pulseAmount ) )
        local pulse = 1 + math.abs( math.sin( now * pulsePerSecond ) ) * pulseAmount
        local shake = scrh * shakeFraction

        local matrix = Matrix()
        matrix:Translate( Vector( scrw / 2 + math.Rand( -shake, shake ), scrh * centreHeightFraction + math.Rand( -shake, shake ), 0 ) )
        matrix:Rotate( Angle( 0, math.sin( now * 7 ) * wobbleDegrees + math.Rand( -1.5, 1.5 ), 0 ) )
        matrix:Scale( Vector( fit * pulse, fit * pulse, 1 ) )
        matrix:Translate( Vector( -totalWidth / 2, -textHeight / 2, 0 ) )

        cam.PushModelMatrix( matrix )
        surface.SetFont( noAmmoFont )

        local x = 0
        for i, letter in ipairs( letters ) do
            local hue = i * hueDegreesPerLetter
            if flashing then hue = hue + now * hueDegreesPerSecond end

            local color = HSVToColor( hue % 360, 1, 1 )
            local bob = math.sin( now * 14 + i * 0.7 ) * textHeight * 0.1

            surface.SetTextColor( color.r, color.g, color.b, 255 )
            surface.SetTextPos( x, bob )
            surface.DrawText( letter )

            x = x + letterWidths[i]

        end

        cam.PopModelMatrix()

    end

    local function drawAll( scrw, scrh )
        local now = CurTime()

        watchTriggers( now )

        if now >= showUntil then return end

        drawText( now, scrw, scrh )

    end

    return { Draw = drawAll }

end
