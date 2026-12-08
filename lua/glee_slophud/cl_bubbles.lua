
-- Bubbles for when you're underwater, they come up from below the screen and keep going past the top
-- every picture in bubbles/ is one, more pictures and they turn up
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local spawnedPerSecond = 6 -- while underwater
local maxBubbles = 40
local sizes = { 1 / 20, 1 / 4 } -- fractions of the screen's height
local risePerSecond = { 0.15, 0.5 } -- screens, a bubble's own
local swayWidth = { 0.01, 0.04 } -- fractions of the screen's width
local swaySpeed = { 0.5, 2 } -- radians per second
local alpha = 235

local bubbles = shared.LoadPictures( "bubbles/*.png", "smooth" )

return function( slop )
    local floating = {}
    local owed = 0 -- of a bubble, so a slow frame rate spawns as many as a fast one

    local function drawAll( scrw, scrh )
        if #bubbles <= 0 then return end

        local dt = FrameTime()

        if slop.owner:WaterLevel() >= 3 then
            owed = owed + spawnedPerSecond * dt

            while owed >= 1 do
                owed = owed - 1
                if #floating >= maxBubbles then break end

                local mat = bubbles[math.random( #bubbles )]
                local size = math.Rand( sizes[1], sizes[2] ) * scrh
                local aspect = mat:Width() / mat:Height()

                floating[#floating + 1] = {
                    mat = mat,
                    w = size * aspect,
                    h = size,
                    x = math.Rand( 0, scrw ),
                    y = scrh, -- its top edge on the bottom of the screen, so it's all below it
                    rise = math.Rand( risePerSecond[1], risePerSecond[2] ) * scrh,
                    swayWidth = math.Rand( swayWidth[1], swayWidth[2] ) * scrw,
                    swaySpeed = math.Rand( swaySpeed[1], swaySpeed[2] ),
                    swayPhase = math.Rand( 0, math.pi * 2 ),
                }
            end
        else
            owed = 0

        end

        surface.SetDrawColor( 255, 255, 255, alpha )

        for index = #floating, 1, -1 do
            local bubble = floating[index]
            bubble.y = bubble.y - bubble.rise * dt

            if bubble.y < -bubble.h then
                table.remove( floating, index )
                continue

            end

            local swayed = bubble.x + math.sin( CurTime() * bubble.swaySpeed + bubble.swayPhase ) * bubble.swayWidth
            surface.SetMaterial( bubble.mat )
            surface.DrawTexturedRect( swayed - bubble.w / 2, bubble.y, bubble.w, bubble.h )

        end
    end

    return { Draw = drawAll }

end
