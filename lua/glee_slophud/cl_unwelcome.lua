
-- Messages nobody asked for
-- it's a notification from an unknown number, and the phone comes up full height with a picture on its screen for as long as it's up
-- drop a picture in unwelcome_messages/ and it turns up
-- the filename is the message, underscores become spaces, double underscores a new line
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local sender = "Unknown Number"

local meanSeconds = 150 -- on average, between messages
local secondsUp = 10 -- the notification, and the picture behind it
local cooldownSeconds = 60 -- after one goes away

local unwelcome = {}
for _, path in ipairs( shared.FindPictures( "unwelcome_messages/*.png" ) ) do
    unwelcome[#unwelcome + 1] = {
        text = string.StripExtension( string.GetFileFromFilename( path ) ):gsub( "__", "\n" ):gsub( "_", " " ),
        picture = Material( path, "smooth" ),
    }

end

return function( slop )
    local nextAllowed = 0

    slop.effect:Timer( "slop_unwelcome", 1, 0, function()
        if #unwelcome <= 0 or not slop:IsStartupOver() then return end
        if CurTime() < nextAllowed then return end
        if math.random( meanSeconds ) ~= 1 then return end

        local chosen = unwelcome[math.random( #unwelcome )]
        if not slop.overlays.Start( "unwelcome", { screen = chosen.picture, secondsUp = secondsUp } ) then return end

        nextAllowed = CurTime() + secondsUp + cooldownSeconds

        huntersGlee_Notify( nil, {
            text = sender,
            description = chosen.text,
            kind = "info",
            time = secondsUp,
        } )
    end )
end
