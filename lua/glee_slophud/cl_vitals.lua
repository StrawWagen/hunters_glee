
-- The bottom and the right of the Slop HUD bargain, everything about your body
-- health, armor, ammo, your face, and the hormones. Abraham Lincoln is here too
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local ammoFont = "glee_slop_ammo"
surface.CreateFont( ammoFont, { font = "Papyrus", size = ScrW() / 20, antialias = false, outline = true } )

local meatMat = Material( "hunters_glee/slop/meat.png" )
local shieldMat = Material( "hunters_glee/slop/shield.png" )
local ammoMat = Material( "hunters_glee/slop/ammo.png" )
local bloodMat = Material( "hunters_glee/slop/blood.png" )

local batteryMat = Material( "hunters_glee/slop/battery.png" )
local barGreenMat = Material( "hunters_glee/slop/battery_bar_green.png" )
local barRedMat = Material( "hunters_glee/slop/battery_bar_red.png" )
local cortisolLabelMat = Material( "hunters_glee/slop/text_cortisol.png" )
local testosteroneLabelMat = Material( "hunters_glee/slop/text_testosterone.png" )
local estrogenLabelMat = Material( "hunters_glee/slop/text_estrogen.png" )
local lincolnMat = Material( "hunters_glee/slop/abraham_lincoln.png" )

-- the face, picked by the lowest health band it's under
local faceMats = {
    { under = 10, mat = Material( "hunters_glee/slop/10hp.png" ) },
    { under = 50, mat = Material( "hunters_glee/slop/50hp.png" ) },
    { under = 90, mat = Material( "hunters_glee/slop/90hp.png" ) },
    { under = math.huge, mat = Material( "hunters_glee/slop/100hp.png" ) },
}

local textureRollCooldown = 0.5 -- seconds, so burning or drowning doesn't strobe it

local bloodPerDamage = 1 / 20 -- seconds of blood on screen per point of damage
local bloodBase = 0.5
local faceSpinPerBlood = 1200 -- degrees per second, per second of blood left
local testosteroneLostPerHealed = 0.4 -- a 25 health pack is 10 points, the bars run 0 to 100
local armorShowSeconds = 2 -- how long the shield shows armor going down or up

local greenAbove = 45 -- a hormone bar is green from here up
local cortisolDecay = 0.9 -- per second, what everything else added fades at

return function( slop )
    local vitals = {}
    local ply = slop.owner

    -- Damage and blood

    local lastHealth = ply:Health()
    local bloodTime = 0
    local nextTextureRoll = 0

    local function onHurt( damage )
        bloodTime = bloodBase + damage * bloodPerDamage

        -- every panel's texture is picked again, see cl_slop.lua
        if not terminator_Extras.glee_FlashingLightsOn() or CurTime() < nextTextureRoll then return end

        nextTextureRoll = CurTime() + textureRollCooldown
        terminator_Extras.glee_SlopTextureGen = ( terminator_Extras.glee_SlopTextureGen or 0 ) + 1

    end

    local function watchHealth()
        local health = ply:Health()
        if health < lastHealth then
            onHurt( lastHealth - health )

        elseif health > lastHealth then
            slop:AddTestosterone( ( lastHealth - health ) * testosteroneLostPerHealed )

        end
        lastHealth = health

    end

    local function drawBlood( scrw, scrh )
        if bloodTime <= 0 then return end

        surface.SetDrawColor( 255, 255, 255, 255 * bloodTime )
        surface.SetMaterial( bloodMat )
        surface.DrawTexturedRect( 0, 0, scrw, scrh )

        bloodTime = math.max( bloodTime - FrameTime(), 0 )

    end

    -- Health and armor

    local lastArmor = ply:Armor()
    local armorDraining = false
    local armorChangeUntil = 0

    -- the shield is the battery icon, red while it drains, green while it charges, grey with none
    local function shieldColor( armor )
        if armor ~= lastArmor then
            armorDraining = armor < lastArmor
            armorChangeUntil = CurTime() + armorShowSeconds
            lastArmor = armor

        end

        if armor <= 0 then return 90, 90, 90 end
        if CurTime() >= armorChangeUntil then return 255, 255, 255 end
        if armorDraining then return 255, 0, 0 end
        return 0, 255, 0

    end

    -- greener the closer it is to 100
    local function drawNumber( value, x, y )
        local fraction = math.Clamp( value / 100, 0, 1 )
        surface.SetTextColor( ( 1 - fraction ) * 255, fraction * 255, 0 )
        surface.SetTextPos( x, y )
        surface.DrawText( value )

    end

    local function drawHealth( boxLength, scrw, scrh )
        local health = ply:Health()
        local armor = ply:Armor()
        local right = scrw / 2 + boxLength - boxLength / 4

        surface.SetDrawColor( 56, 30, 0 )
        surface.DrawRect( scrw / 2, scrh - boxLength, boxLength, boxLength )

        -- wobbles harder the lower it is
        surface.SetDrawColor( 255, 255, 255 )
        surface.SetMaterial( meatMat )
        surface.DrawTexturedRect( right, scrh - boxLength, boxLength / 4, boxLength / 3 - math.floor( CurTime() * ( 100 - health * 0.8 ) ) % 20 )
        surface.SetDrawColor( shieldColor( armor ) )
        surface.SetMaterial( shieldMat )
        surface.DrawTexturedRect( right, scrh - boxLength / 2, boxLength / 4, boxLength / 3 - math.floor( CurTime() * ( 100 - armor * 0.8 ) ) % 20 )

        surface.SetFont( shared.font )
        drawNumber( health, right, scrh - boxLength / 2 - 50 )
        drawNumber( armor, right, scrh - boxLength / 4 )

    end

    -- Ammo

    local function drawAmmo( boxLength, scrw, scrh )
        local wep = ply:GetActiveWeapon()
        if not IsValid( wep ) then return end

        surface.SetDrawColor( 255, 255, 255 )
        surface.SetMaterial( ammoMat )
        surface.DrawTexturedRect( scrw / 2 - boxLength, scrh - boxLength, boxLength, boxLength )
        surface.DrawTexturedRect( scrw / 2 - boxLength * 2, scrh - boxLength, boxLength, boxLength )

        surface.SetFont( ammoFont )
        surface.SetTextColor( 0, 255, 255 )

        surface.SetTextPos( scrw / 2 - boxLength * 1.5, scrh - boxLength / 2 - 50 )
        surface.DrawText( wep:Clip1() )
        surface.SetTextPos( scrw / 2 - boxLength * 1.5, scrh - boxLength / 5 - 50 )
        surface.DrawText( "/" .. ply:GetAmmoCount( wep:GetPrimaryAmmoType() ) )

        surface.SetTextPos( scrw / 2 - boxLength / 2, scrh - boxLength / 2 - 50 )
        surface.DrawText( wep:Clip2() )
        surface.SetTextPos( scrw / 2 - boxLength / 2, scrh - boxLength / 5 - 50 )
        surface.DrawText( "/" .. ply:GetAmmoCount( wep:GetSecondaryAmmoType() ) )

    end

    -- The face
    -- spins when you're hurt, shakes and reddens as you panic

    local faceRot = 0

    local function drawFace( boxLength, scrw, scrh )
        local health = ply:Health()
        local cortisol = slop:GetCortisol()

        local faceMat
        for _, face in ipairs( faceMats ) do
            if health < face.under then
                faceMat = face.mat
                break

            end
        end

        surface.SetDrawColor( 255 + cortisol * 2.55, 255 - cortisol * 2.55, 255 - cortisol * 2.55 )
        surface.SetMaterial( faceMat )

        faceRot = ( faceRot - bloodTime * faceSpinPerBlood * FrameTime() ) % 360
        local size = boxLength - boxLength / 4
        local shakeX = math.random( -cortisol, cortisol )
        local shakeY = math.random( -cortisol, cortisol )
        surface.DrawTexturedRectRotated( scrw / 2 + shakeX + boxLength / 2.65, scrh - boxLength / 1.6 + shakeY, size, size, faceRot )

    end

    -- Hormones

    local function driftHormones()
        if ply:InVehicle() then slop:AddTestosterone( FrameTime() ) end

        slop.cortisolOffset = math.Approach( slop.cortisolOffset, 0, cortisolDecay * FrameTime() )

    end

    local function drawMeter( y, value, barMat, labelMat )
        local scrw = ScrW()
        local height = ScrH() / 20

        surface.SetDrawColor( 255, 255, 255 )
        surface.SetMaterial( batteryMat )
        surface.DrawTexturedRect( scrw - scrw / 8, y, scrw / 8, height )

        surface.SetMaterial( barMat )
        surface.DrawTexturedRect( scrw - scrw / 8.3, y, ( value / 100 ) * scrw / 9.2, height )

        surface.SetMaterial( labelMat )
        surface.DrawTexturedRect( scrw - scrw / 9, y, scrw / 10, height )

    end

    local function drawHormoneBars( scrh )
        local testosterone = slop.testosterone
        local estrogen = 100 - testosterone

        if slop:Reveal( "cortisol" ) then
            drawMeter( scrh / 16, slop:GetCortisol(), barRedMat, cortisolLabelMat )

        end

        if slop:Reveal( "testosterone" ) then
            drawMeter( scrh / 8, testosterone, testosterone >= greenAbove and barGreenMat or barRedMat, testosteroneLabelMat )

        end

        if slop:Reveal( "estrogen" ) then
            drawMeter( scrh / 5, estrogen, estrogen >= greenAbove and barGreenMat or barRedMat, estrogenLabelMat )

        end
    end

    local function drawLincoln( scrw, scrh )
        surface.SetDrawColor( 255, 255, 255 )
        surface.SetMaterial( lincolnMat )
        surface.DrawTexturedRect( 0, scrh / 8, scrw / 8, scrw / 8 )

    end

    -- the more panicked you are, the worse the picture gets
    slop.effect:Hook( "RenderScreenspaceEffects", "vitals", function()
        if not slop:IsAlive() then return end

        local cortisol = slop:GetCortisol()

        DrawColorModify( {
            ["$pp_colour_addr"] = 0,
            ["$pp_colour_addg"] = 0,
            ["$pp_colour_addb"] = 0,
            ["$pp_colour_brightness"] = -cortisol / 200,
            ["$pp_colour_contrast"] = 1 + cortisol / 80,
            ["$pp_colour_colour"] = 1 - cortisol / 150,
            ["$pp_colour_mulr"] = 0,
            ["$pp_colour_mulg"] = 0,
            ["$pp_colour_mulb"] = 0,
        } )
        DrawSharpen( cortisol / 50, cortisol / 50 )

    end )

    function vitals.Draw( scrw, scrh )
        local boxLength = scrw / 8

        watchHealth()
        driftHormones()

        drawBlood( scrw, scrh )
        if slop:Reveal( "health" ) then drawHealth( boxLength, scrw, scrh ) end
        if slop:Reveal( "ammo" ) then drawAmmo( boxLength, scrw, scrh ) end
        if slop:Reveal( "face" ) then drawFace( boxLength, scrw, scrh ) end
        if slop:Reveal( "lincoln" ) then drawLincoln( scrw, scrh ) end
        drawHormoneBars( scrh )

    end

    return vitals

end
