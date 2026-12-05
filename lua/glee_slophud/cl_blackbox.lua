
-- A giant black box over the helicopter, for anyone with the Slop HUD bargain
-- it's drawn over wherever the helicopter is on their screen, you hear it and don't see it
-- it's only drawn while the helicopter is in front of you and on the screen
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

-- add a class here and it gets a box too
local censoredClasses = { "npc_helicopter" }

local refreshSeconds = 0.5 -- how often the list of them is looked for again
local boxScale = 2 -- the box is this many times as wide as the model's bounding sphere
local minDepth = 16 -- units, so the box doesn't go infinite as it passes the camera
local alertEverySeconds = 0.4 -- a notification this often, for as long as it's being censored
local alertSeconds = 2 -- each one stays this long

-- pixels per unit at a depth of 1, measured off the real projection so fov and aspect are included
local function focalLength( eye, forward, right, scrw )
    local sample = ( eye + forward * 100 + right * 100 ):ToScreen()
    return ( sample.x - scrw / 2 )

end

return function( slop )
    local found = {}
    local nextAlert = 0

    slop.effect:Timer( "slop_blackbox", refreshSeconds, 0, function()
        found = {}
        for _, class in ipairs( censoredClasses ) do
            for _, ent in ipairs( ents.FindByClass( class ) ) do
                found[#found + 1] = ent

            end
        end
    end )

    local function drawAll( scrw, scrh )
        if #found <= 0 then return end

        local eye = EyePos()
        local angles = EyeAngles()
        local forward = angles:Forward()
        local focal = focalLength( eye, forward, angles:Right(), scrw )

        surface.SetDrawColor( 0, 0, 0, 255 )

        local censoring = false

        for _, ent in ipairs( found ) do
            if not IsValid( ent ) then continue end

            -- the size comes from distance alone, so where it is on the screen can't change it
            local mins, maxs = ent:GetModelRenderBounds()
            local middle = ent:LocalToWorld( ( mins + maxs ) / 2 )
            local radius = ( maxs - mins ):Length() / 2 * ent:GetModelScale()

            local depth = ( middle - eye ):Dot( forward )
            if depth <= 0 then continue end

            local centre = middle:ToScreen()
            local half = radius * boxScale * focal / math.max( depth, minDepth )

            local left = centre.x - half
            local right = centre.x + half
            local top = centre.y - half
            local bottom = centre.y + half

            if right <= 0 or left >= scrw or bottom <= 0 or top >= scrh then continue end

            left = math.max( left, 0 )
            right = math.min( right, scrw )
            top = math.max( top, 0 )
            bottom = math.min( bottom, scrh )

            surface.DrawRect( left, top, right - left, bottom - top )
            censoring = true

        end

        if censoring and CurTime() >= nextAlert then
            nextAlert = CurTime() + alertEverySeconds
            huntersGlee_Notify( nil, { text = "HELICOPTER CENSORED", kind = "bad", time = alertSeconds } )

        end
    end

    -- the notice feed, and the phone on it, are drawn in HUDPaint before slop's hud is,
    -- so the box is drawn before all of that, in the background, or it covers them
    slop.effect:Hook( "HUDPaintBackground", "blackBox", function()
        if not slop:IsAlive() then return end

        drawAll( ScrW(), ScrH() )

    end )

    return {}

end
