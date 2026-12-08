
-- Windows the Slop HUD bargain opens, that you have to close, and the one that comes with dying
-- a popup is one of the images in memes/, and while your health is low, one in flash/ too
-- now and then it's a Steam Workshop page from workshop/ instead, with a subscribe button that starts a download
-- the download never finishes, see cl_fakedownload.lua, and neither button does anything but close it
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared
local openXPWindow = include( "glee_slophud/cl_xpwindow.lua" )
local newDownload = include( "glee_slophud/cl_fakedownload.lua" )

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

local workshopFraction = 0.2 -- of popups, when there are any in workshop/
local workshopTitle = "Steam Workshop"
local downloadStartSeverity = 0.3 -- when your health is low, it's already worse
local downloadDropSoundGap = 1 -- seconds, a quick run of drops is one error sound

-- cl_huntersglee_slop_popup <workshop|download> <severity>
-- opens a popup now, in place of the one that's up. workshop is a Workshop page, download is straight into the download,
-- at a severity from 0 to 1 if you give one. Needs developer 1
concommand.Add( "cl_huntersglee_slop_popup", function( _, _, args )
    if GetConVar( "developer" ):GetInt() <= 0 then return end

    local slop = shared.active
    if not slop then print( "Buy the Slop HUD first" ) return end

    if args[1] == "download" then
        slop.popups.Show( true, tonumber( args[2] ) or 0 )

    else
        slop.popups.Show( args[1] == "workshop" )

    end

end )

return function( slop )
    local ply = slop.owner
    local popupsApi = {}

    local popup = nil
    local chainLeft = 0
    local workshopName = "mod" -- of the Workshop page that's up, or was
    local nextDropSound = 0

    local function isLowHealth()
        return ply:Health() / ply:GetMaxHealth() < lowHealthFraction

    end

    -- the picture's path, and whether it's a Workshop page
    local function pickImage( forceWorkshop )
        local workshops = shared.workshopPaths
        if #workshops > 0 and ( forceWorkshop or math.random() < workshopFraction ) then
            local path = workshops[math.random( #workshops )]
            workshopName = shared.NameFromFolder( string.StripExtension( string.GetFileFromFilename( path ) ) )

            return path, true

        end

        local memes = shared.memePaths
        local flashes = shared.flashPaths

        local count = #memes
        if isLowHealth() then count = count + #flashes end

        local index = math.random( count )
        return memes[index] or flashes[index - #memes], false

    end

    local showPopup

    -- chained is for the ones opened by closing another, it's { right, top } of the one it replaces
    local function placePopup( window, chained )
        local maxX = ScrW() - window:GetWide()
        local maxY = ScrH() - window:GetTall()
        if chained then
            window:SetPos(
                math.Clamp( chained.right - window:GetWide() + cascadeOffset, 0, maxX ),
                math.Clamp( chained.top + cascadeOffset, 0, maxY )
            )

        else
            window:SetPos( math.random( 0, maxX ), math.random( 0, maxY ) )

        end
    end

    -- what closes any of them, and while health is low, opens the next
    local function closePopup( closed )
        local closedX, closedY = closed:GetPos()
        local closedRight = closedX + closed:GetWide()
        closed:Close()

        if chainLeft <= 0 then return end
        if not slop:IsAlive() or not isLowHealth() then return end

        chainLeft = chainLeft - 1
        showPopup( { right = closedRight, top = closedY } )

    end

    -- the Workshop page is gone, and a download is where it was
    -- severity is where the download starts being awful, left out it's by how healthy you are
    local function startDownload( replaced, severity )
        local x, y = replaced:GetPos()
        replaced:Close()

        local download = newDownload( {
            name = workshopName,
            severity = severity or ( isLowHealth() and downloadStartSeverity or 0 ),
            onDrop = function()
                if CurTime() < nextDropSound then return end

                nextDropSound = CurTime() + downloadDropSoundGap
                surface.PlaySound( errorSound )

            end,
        } )

        local samples = download:GetSamples()

        popup = openXPWindow( {
            title = function() return download:GetTitle() end,
            titleSamples = samples.titles,
            text = function() return download:GetStatus() end,
            textSamples = samples.statuses,
            progress = function()
                download:Update()
                return download:GetBar()

            end,
            detail = function() return download:GetDetail() end,
            detailSamples = samples.details,
            onClose = closePopup,
        } )

        popup:SetPos( math.Clamp( x, 0, ScrW() - popup:GetWide() ), math.Clamp( y, 0, ScrH() - popup:GetTall() ) )

        surface.PlaySound( errorSound )

    end

    -- takes the mouse and the keyboard until it's closed
    showPopup = function( chained, forceWorkshop )
        if IsValid( popup ) then popup:Remove() end

        if not chained then
            chainLeft = isLowHealth() and math.random( minChained, maxChained ) or 0

        end

        local path, isWorkshop = pickImage( forceWorkshop )
        local mat = Material( path, "smooth" )
        local scale = popupSize / math.max( mat:Width(), mat:Height() )

        local fields = {
            material = mat,
            picWidth = math.floor( mat:Width() * scale ),
            picHeight = math.floor( mat:Height() * scale ),
            onClose = closePopup,
        }

        if isWorkshop then
            fields.title = workshopTitle
            fields.buttons = {
                { text = "SUBSCRIBE TO THIS MOD", onClick = startDownload },
                { text = "REPORT MOD", onClick = closePopup },
            }

        end

        popup = openXPWindow( fields )
        placePopup( popup, chained )

        surface.PlaySound( errorSound )

    end

    -- opens one now, in place of the one that's up
    -- downloadSeverity, if there is one, goes straight to the download at that severity
    function popupsApi.Show( workshop, downloadSeverity )
        showPopup( nil, workshop )

        if downloadSeverity then startDownload( popup, downloadSeverity ) end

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

    return popupsApi

end
