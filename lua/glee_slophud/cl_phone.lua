
-- The phone everything in the Slop HUD bargain comes through
-- it's drawn behind the notice feed, so every notice is a notification on its screen
-- the big one is nearly the height of the screen, cl_overlays.lua decides when it's out and what's on it
-- there's only ever one phone, and neither is there while you're dead
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local phoneMat = Material( "hunters_glee/slop/phone.png" )
local phoneAspect = 640 / 540
local phoneScreen = { x = 0.311, y = 0.10, w = 0.30, h = 0.667 } -- where its screen is, as fractions of the phone

local notificationSounds = {
    "hunters_glee/slop/phone_pixiedust.mp3",
    "hunters_glee/slop/phone_samsung.mp3",
    "hunters_glee/slop/phone_gta.mp3",
    "hunters_glee/slop/phone_steam.mp3",
    "hunters_glee/slop/phone_whatsapp.mp3",
}

local wallpaperGap = 0.5 -- seconds it has to be away to come back with a new wallpaper

-- a shaking phone, it buzzes for part of every burst, then is still
local shakeBurstSeconds = 1
local shakeBurstOnFraction = 0.6
local shakeShift = 0.004 -- of the screen's width, how far it's thrown
local shakeDegrees = 2

-- the big phone comes up from below the screen, and goes back down
local slideInSeconds = 0.35
local slideOutSeconds = 0.3

-- returns the piece, BigOut, BigAway, DrawLeaving and IsBigOut are for cl_overlays.lua, and anything that has to keep clear of it
return function( slop )
    local phone = {}

    local bigIsOut = false -- whether it's wanted, it slides in and out behind that
    local slide = 0 -- 0 is below the screen, 1 is all the way up
    local lastScreen = nil -- what was on it, for as long as it takes to leave
    local lastShaking = false
    local widestNotice = 0 -- pixels, of the widest notification since the big phone came out

    local wallpaper = nil
    local lastSeen = -math.huge

    function phone.BigOut()
        bigIsOut = true
        widestNotice = 0

    end

    function phone.BigAway()
        bigIsOut = false

    end

    -- the big phone is in the way, from when it starts coming up until it's all the way down
    function phone.IsBigOut()
        return bigIsOut or slide > 0

    end

    local function drawSmall( x, y, w, h )
        local phoneH = math.max( h / phoneScreen.h, w / phoneScreen.w / phoneAspect )
        local phoneW = phoneH * phoneAspect

        surface.SetDrawColor( 255, 255, 255 )
        surface.SetMaterial( phoneMat )
        surface.DrawTexturedRect( x - phoneScreen.x * phoneW, y - phoneScreen.y * phoneH, phoneW, phoneH )

        -- the phone's own screen, not the feed's, so it's glued to the phone as it grows
        if wallpaper then shared.DrawFilling( wallpaper, x, y, phoneScreen.w * phoneW, phoneScreen.h * phoneH ) end

    end

    -- every notice is a notification
    slop.effect:Hook( "glee_cl_noticeadded", "phone", function( _notice, fields, wasUp )
        if not slop:IsAlive() then return end
        if wasUp and fields.replaceKey then return end -- a count ticking along, like a call's time
        if hook.Run( "glee_cl_hudshoulddraw", "noticeFeed" ) == false then return end

        surface.PlaySound( notificationSounds[math.random( #notificationSounds )] )

    end )

    -- the notices paint over this, with no background of their own
    slop.effect:Hook( "glee_cl_noticefeedlaidout", "phone", function( x, y, w, h )
        if not slop:IsAlive() then return end

        if CurTime() - lastSeen > wallpaperGap and #shared.memePaths > 0 then
            wallpaper = Material( shared.memePaths[math.random( #shared.memePaths )], "smooth" )

        end
        lastSeen = CurTime()

        slop.tv.GiveWay()

        if bigIsOut then
            widestNotice = math.max( widestNotice, w )

        elseif slide <= 0 then
            drawSmall( x, y, w, h )

        end

        slop.calls.DrawWave( x, y, w, h )

    end )

    --[[---------------------------------------------------------
        phone.DrawBig
        @desc Draws the big phone, and what's on its screen. Call it once a frame, it slides itself in and out.
        @param scrw, scrh: The screen's size.
        @param screen: A material, cropped to fill the phone's screen, or function( x, y, w, h ) to draw it yourself.
        @param shaking: true to rattle all of it, in bursts, like a phone buzzing on a table.
        @return: None
    --]]---------------------------------------------------------
    function phone.DrawBig( scrw, scrh, screen, shaking )
        lastScreen = screen
        lastShaking = shaking

        slide = math.Approach( slide, bigIsOut and 1 or 0, FrameTime() / ( bigIsOut and slideInSeconds or slideOutSeconds ) )

        local phoneH = scrh * 0.9
        local phoneW = phoneH * phoneAspect

        -- the phone grows to fit the widest notification it's had on its screen, and doesn't shrink back
        local widenedBy = math.max( widestNotice / ( phoneScreen.w * phoneW ), 1 )
        phoneH = phoneH * widenedBy
        phoneW = phoneW * widenedBy

        -- the screen's bottom right sits where the notice feed stacks, so notices land on it
        local margin = scrw / 50
        local phoneX = scrw - margin - ( phoneScreen.x + phoneScreen.w ) * phoneW
        local phoneY = scrh - margin - ( phoneScreen.y + phoneScreen.h ) * phoneH

        -- slides up from below the screen, smoothly at both ends
        local eased = slide * slide * ( 3 - 2 * slide )
        phoneY = phoneY + ( 1 - eased ) * ( scrh - phoneY )

        local pushedMatrix = false
        if shaking and CurTime() % shakeBurstSeconds < shakeBurstSeconds * shakeBurstOnFraction then
            local matrix = Matrix()
            matrix:Translate( Vector( phoneX + phoneW / 2 + math.Rand( -shakeShift, shakeShift ) * scrw, phoneY + phoneH / 2 + math.Rand( -shakeShift, shakeShift ) * scrw, 0 ) )
            matrix:Rotate( Angle( 0, math.Rand( -shakeDegrees, shakeDegrees ), 0 ) )
            matrix:Translate( Vector( -( phoneX + phoneW / 2 ), -( phoneY + phoneH / 2 ), 0 ) )

            cam.PushModelMatrix( matrix )
            pushedMatrix = true

        end

        surface.SetDrawColor( 255, 255, 255 )
        surface.SetMaterial( phoneMat )
        surface.DrawTexturedRect( phoneX, phoneY, phoneW, phoneH )

        local screenX = phoneX + phoneScreen.x * phoneW
        local screenY = phoneY + phoneScreen.y * phoneH
        local screenW = phoneScreen.w * phoneW
        local screenH = phoneScreen.h * phoneH

        if isfunction( screen ) then
            screen( screenX, screenY, screenW, screenH )

        else
            shared.DrawFilling( screen, screenX, screenY, screenW, screenH )

        end

        if pushedMatrix then cam.PopModelMatrix() end

    end

    --[[---------------------------------------------------------
        phone.DrawLeaving
        @desc Finishes the slide down, with whatever was on its screen. Does nothing when it's out, or gone.
        @param scrw, scrh: The screen's size.
        @return: None
    --]]---------------------------------------------------------
    function phone.DrawLeaving( scrw, scrh )
        if bigIsOut or slide <= 0 or not lastScreen then return end

        slop.tv.GiveWay() -- the tv would come back up behind it

        phone.DrawBig( scrw, scrh, lastScreen, lastShaking )

        if slide <= 0 then lastScreen = nil end

    end

    return phone

end
