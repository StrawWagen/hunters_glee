
-- Windows the Slop HUD bargain opens, that you have to close, and the one that comes with dying
-- a popup is one of the images in memes/, and while your health is low, one in flash/ too
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared
local openXPWindow = include( "glee_slophud/cl_xpwindow.lua" )

local errorSound = "buttons/button10.wav"
local popupSize = 320 -- pixels, the longest side

local meanSeconds = 90 -- on average, one a minute and a half, when calm and healthy
local stressMul = 6 -- how many times as often at the worst, low health or a racing heart
local stressBPMRange = 100 -- beats over calm that count as the worst

local lowHealthFraction = 0.4

-- while your health is low, closing a popup opens the next one in the same moment
-- each one that starts from nothing rolls how many follow it, so it always ends
local minChained = 1
local maxChained = 3

-- a chained popup lands a little down and to the right of the one it replaces, right edges lined up,
-- so the X is always about where you just clicked, like windows cascading
local cascadeOffset = 26

local deathFlashSeconds = 1

return function( slop )
    local ply = slop.owner

    local popup = nil
    local chainLeft = 0

    local function isLowHealth()
        return ply:Health() / ply:GetMaxHealth() < lowHealthFraction

    end

    local function pickImage()
        local memes = shared.memePaths
        local flashes = shared.flashPaths

        local count = #memes
        if isLowHealth() then count = count + #flashes end

        local index = math.random( count )
        return memes[index] or flashes[index - #memes]

    end

    -- takes the mouse and the keyboard until it's closed
    -- chained is for the ones opened by closing another, it's { right, top } of the one it replaces
    local function showPopup( chained )
        if IsValid( popup ) then popup:Remove() end

        if not chained then
            chainLeft = isLowHealth() and math.random( minChained, maxChained ) or 0

        end

        local mat = Material( pickImage(), "smooth" )
        local scale = popupSize / math.max( mat:Width(), mat:Height() )

        popup = openXPWindow( {
            material = mat,
            picWidth = math.floor( mat:Width() * scale ),
            picHeight = math.floor( mat:Height() * scale ),
            onClose = function( closed )
                local closedX, closedY = closed:GetPos()
                local closedRight = closedX + closed:GetWide()
                closed:Close()

                if chainLeft <= 0 then return end
                if not slop:IsAlive() or not isLowHealth() then return end

                chainLeft = chainLeft - 1
                showPopup( { right = closedRight, top = closedY } )

            end,
        } )

        local maxX = ScrW() - popup:GetWide()
        local maxY = ScrH() - popup:GetTall()
        if chained then
            popup:SetPos(
                math.Clamp( chained.right - popup:GetWide() + cascadeOffset, 0, maxX ),
                math.Clamp( chained.top + cascadeOffset, 0, maxY )
            )

        else
            popup:SetPos( math.random( 0, maxX ), math.random( 0, maxY ) )

        end

        surface.PlaySound( errorSound )

    end

    -- Now and then, something needs closing

    local firstShown = false

    slop.effect:Timer( "slop_popups", 1, 0, function()
        if not slop:IsAlive() or not slop:IsStartupOver() then return end
        if IsValid( popup ) or slop.calls.IsRinging() then return end

        -- the first thing it does, once it's shown you everything, is make you close something
        if not firstShown then
            firstShown = true
            showPopup()
            return

        end

        local lostHealth = 1 - math.Clamp( ply:Health() / ply:GetMaxHealth(), 0, 1 )
        local racingHeart = math.Clamp( ( ply:GetNWInt( "termHuntPlyBPM" ) - GAMEMODE.CalmBPM ) / stressBPMRange, 0, 1 )
        local stress = math.max( lostHealth, racingHeart )

        local chance = ( 1 + stress * ( stressMul - 1 ) ) / meanSeconds
        if math.random() > chance then return end

        showPopup()

    end )

    -- Death gets its own error

    local wasAlive = slop:IsAlive()
    local diedAt = -math.huge

    slop.effect:Timer( "slop_deathwatch", 0.25, 0, function()
        local alive = slop:IsAlive()
        if wasAlive and not alive then
            if IsValid( popup ) then popup:Remove() end

            diedAt = CurTime()
            surface.PlaySound( errorSound )

        end
        wasAlive = alive

    end )

    -- the hud isn't drawn while dead, so this is its own hook
    slop.effect:Hook( "HUDPaint", "popups", function()
        local age = CurTime() - diedAt
        if age >= deathFlashSeconds or not terminator_Extras.glee_FlashingLightsOn() then return end

        local size = ScrW() / 1.5
        surface.SetDrawColor( 255, 255, 255, 255 * ( 1 - age / deathFlashSeconds ) )
        surface.SetMaterial( shared.skullMat )
        surface.DrawTexturedRect( ScrW() / 2 - size / 2, ScrH() / 2 - size / 2, size, size )

    end )

    slop.effect:AddTeardown( function()
        if IsValid( popup ) then popup:Remove() end

    end )
end
