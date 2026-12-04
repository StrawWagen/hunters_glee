
-- Getting guiltier, replayed at you
-- the half second after it is kept, and for a while, it plays back over your screen
-- with trackers flashing across it and a question
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local trackers = shared.LoadPictures( "tracker/*.png" )

local gunshotSound = "hunters_glee/slop/gunshot.mp3"
local replaySound = "hunters_glee/slop/808.mp3"
local trackerSound = "hunters_glee/slop/tick.mp3"

local question = "Do you not feel guilty for your actions?"

local captureFps = 60
local captureFrames = 24 -- the 0.4 seconds after the kill
local captureWidth = 480 -- small, it's a replay and it's meant to look bad
local captureHeight = 270

local haunted = 25 -- seconds of replays and trackers after a kill
local replayMeanGapSeconds = 0.5 -- on average, between one replay ending and the next starting
local skullFadePerSecond = 150 -- of 255
local trackerFadePerSecond = 800

-- one set of render targets, reused for every kill so nothing leaks
-- render targets live until disconnect under their name, one that changes how it's made needs a new name
local slots = {}
local function slotFor( index )
    if slots[index] then return slots[index] end

    local name = "glee_slop_replay_" .. index .. "_" .. captureWidth .. "x" .. captureHeight

    -- the exact size, GetRenderTarget rounds up to a power of 2
    local rt = GetRenderTargetEx( name, captureWidth, captureHeight,
        RT_SIZE_LITERAL,
        MATERIAL_RT_DEPTH_NONE,
        bit.bor( 4, 8, 256 ), -- clamped, no mips
        0,
        IMAGE_FORMAT_BGRA8888
    )

    -- the same way glee_nvg_t7 puts a render target on a material
    local mat = CreateMaterial( name .. "_mat", "UnlitGeneric", {
        ["$basetexture"] = "_rt_FullFrameFB",
        ["$vertexcolor"] = 1,
        ["$vertexalpha"] = 1,
    } )
    mat:SetTexture( "$basetexture", rt )

    slots[index] = { rt = rt, mat = mat }
    return slots[index]

end

return function( slop )
    local frames = {} -- materials, in order
    local recording = false
    local nextCapture = 0

    local hauntedUntil = 0 -- a time, the draw only runs while they're alive, so a countdown would freeze when they die
    local skullAlpha = 0

    local playing = false
    local playFrame = 1
    local playRate = 1

    local trackerMat = nil
    local trackerAlpha = 0
    local trackerX, trackerY, trackerDX, trackerDY = 0, 0, 0, 0

    slop:OnIncrease( "glee_persistentguilt_days", function()
        if CurTime() < hauntedUntil then return end
        if not terminator_Extras.glee_FlashingLightsOn() then return end

        hauntedUntil = CurTime() + haunted
        skullAlpha = 255
        recording = true
        nextCapture = CurTime()
        frames = {}
        playing = false

        surface.PlaySound( gunshotSound )

    end )

    -- what's captured is just after the kill, it's a replay of a moment, not an exact one
    slop.effect:Hook( "PreDrawHUD", "egodeath", function()
        if not recording then return end
        if CurTime() < nextCapture then return end

        if #frames >= captureFrames then
            recording = false
            return

        end

        local slot = slotFor( #frames + 1 )
        render.CopyRenderTargetToTexture( slot.rt )
        frames[#frames + 1] = slot.mat
        nextCapture = CurTime() + 1 / captureFps

    end )

    local function drawAll( scrw, scrh )
        if CurTime() >= hauntedUntil then return end

        local dt = FrameTime()

        if skullAlpha > 0 then
            local size = scrw / 1.5

            surface.SetDrawColor( 255, 255, 255, skullAlpha )
            surface.SetMaterial( shared.skullMat )
            surface.DrawTexturedRect( scrw / 2 - size / 2, scrh / 2 - size / 2, size, size )

            skullAlpha = skullAlpha - skullFadePerSecond * dt

        end

        if #trackers > 0 then
            if trackerAlpha > 0 then
                surface.SetDrawColor( 255, 255, 255, trackerAlpha )
                surface.SetMaterial( trackerMat )
                trackerX = trackerX + trackerDX * dt
                trackerY = trackerY + trackerDY * dt
                surface.DrawTexturedRect( trackerX, trackerY, scrw * 1.1 + trackerDX, scrh * 1.1 + trackerDY )

                trackerAlpha = trackerAlpha - trackerFadePerSecond * dt

            elseif math.random( math.max( 1, math.Round( 0.1 / dt ) ) ) == 1 then
                trackerMat = trackers[math.random( #trackers )]
                trackerAlpha = 255
                trackerX = math.random( -scrw / 20, scrw / 20 )
                trackerY = math.random( -scrh / 20, scrh / 20 )
                trackerDX = math.random( -scrw / 10, scrw / 10 )
                trackerDY = math.random( -scrh / 10, scrh / 10 )
                surface.PlaySound( trackerSound )

            end
        end

        if recording or #frames <= 0 then return end

        if not playing and math.random( math.max( 1, math.Round( replayMeanGapSeconds / dt ) ) ) == 1 then
            playing = true
            playFrame = 1
            playRate = math.Rand( 0.4, 1 )
            surface.PlaySound( replaySound )

        end

        if not playing then return end

        -- 60 a second of the rate, at any frame rate
        playFrame = playFrame + playRate * dt * 60

        local index = math.Round( playFrame )
        if index > #frames then
            playing = false
            return

        end

        local progress = ( playFrame - 1 ) / math.max( 1, #frames - 1 )
        surface.SetDrawColor( 255, 255, 255, 255 * ( 1 - math.Clamp( progress, 0, 1 ) ) )
        surface.SetMaterial( frames[index] )
        surface.DrawTexturedRect( 0, 0, scrw, scrh )

        surface.SetFont( shared.font )
        surface.SetTextColor( 0, 255, 242 )
        local textW = surface.GetTextSize( question )
        surface.SetTextPos( scrw / 2 - textW / 2, scrh / 2 )
        surface.DrawText( question )

    end

    return { Draw = drawAll }

end
