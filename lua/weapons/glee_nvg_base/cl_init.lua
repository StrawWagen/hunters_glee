include( "shared.lua" )

--[[------------------------------------
    The goggles' vision, the lamp, the picture, and the hum.
    Only the wearer's client runs it, and only while they're carried, see SetupWear at the bottom.

    Each block only uses what's above it, start at Flipping:
    Flipping, which way the eyes are looking and how far the bar's got
    The vignette, the dark edge of the tube, is cl_vignette.lua, included right after Flipping
    Render state, and the flip wipe drawn over everything
    The picture, what the goggles do to the screen while they're down
    The lamp, the light from the eyes
    The hum, the loop while they're down
    Putting them on, wires all that to the wearer
--]]-------------------------------------


-- Flipping -------------------------------------------------------------------

-- flipping sweeps a black bar across the eyes, top to bottom going down, bottom to top going up
-- the picture swaps while the bar covers the screen
-- the bar always heads for where they're flipped to, so spamming the flip holds it mid screen

local flipWipeTime = 0.15 -- seconds for the bar to cross the whole screen
local flipWipeFade = 0.3 -- the soft edge above and below the bar, a share of the screen's height

--[[---------------------------------------------------------
    advanceFlip
    @desc Moves glee_FlipShare towards where they're flipped to. 0 flipped up, 1 down, between while the bar's crossing.
    @param wep: The goggles.
    @param wearer: Who's wearing them, the dead snap straight there.
--]]---------------------------------------------------------
local function advanceFlip( wep, wearer )
    local target = wep:GetDown() and 1 or 0
    if not wearer:Alive() then
        wep.glee_FlipShare = target
        return

    end

    wep.glee_FlipShare = math.Approach( wep.glee_FlipShare or 0, target, FrameTime() / flipWipeTime )

end

--[[---------------------------------------------------------
    SWEP:IsGleeSeeing
    @desc The bar's past halfway, the vision's on. Everything the goggles do checks this, not GetDown.
    @param wearer: Who's wearing them.
    @return: True while the vision is on.
--]]---------------------------------------------------------
function SWEP:IsGleeSeeing( wearer )
    return ( self.glee_FlipShare or 0 ) > 0.5 and wearer:Alive()

end

--[[---------------------------------------------------------
    flipWipeTop
    @desc Where the bar is. It and its edges sit just above the screen at 0, the solid part covers it at 0.5, just below at 1.
    @param share: glee_FlipShare.
    @return: Where the bar's solid part starts, and how tall its soft edges are, in pixels.
--]]---------------------------------------------------------
local function flipWipeTop( share )
    local h = ScrH()
    local fade = h * flipWipeFade
    return Lerp( share, -( h + fade ), h + fade ), fade

end

--[[---------------------------------------------------------
    SWEP:GleeFlipOffset
    @desc The frame rides just above the bar, the goggles slide down over the eyes with it, and back up.
    Offset everything screen anchored by this, the vignette and anything drawn on the hud.
    @return: Pixels down from where the goggles' frame rests. 0 once they're down.
--]]---------------------------------------------------------
function SWEP:GleeFlipOffset()
    local top, fade = flipWipeTop( self.glee_FlipShare or 0 )
    return top - ScrH() - fade

end


-- The vignette ---------------------------------------------------------------

-- what cl_vignette.lua hands back, filled as it's included
SWEP.Vignette = {}

include( "cl_vignette.lua" )

local vignetteShared = SWEP.Vignette


-- Render state, and the flip wipe ----------------------------------------------

-- hooks drawing earlier in the frame can leave stencil, scissor, depth, colour, blend and cull state behind
-- starts from the engine's defaults, so none of it clips or blends the goggles' own passes
local function resetRenderState()
    render.SetStencilEnable( false )
    render.SetScissorRect( 0, 0, 0, 0, false )
    render.OverrideDepthEnable( false, false )
    render.OverrideColorWriteEnable( false, false )
    render.OverrideAlphaWriteEnable( false, false )
    render.OverrideBlend( false )
    render.CullMode( MATERIAL_CULLMODE_CCW )
    render.DepthRange( 0, 1 )

end

-- a strip across the screen, fading from fromAlpha at the top to toAlpha at the bottom
local function wipeStrip( w, top, bottom, fromAlpha, toAlpha )
    local vertex = vignetteShared.vertex
    vertex( 0, top, fromAlpha )
    vertex( w, top, fromAlpha )
    vertex( w, bottom, toAlpha )
    vertex( 0, bottom, toAlpha )

end

local function drawFlipWipe( wep, wearer )
    local share = wep.glee_FlipShare or 0
    if share <= 0 or share >= 1 or not wearer:Alive() then return end

    resetRenderState()

    local w = ScrW()
    local top, fade = flipWipeTop( share )
    local bottom = top + ScrH()

    cam.Start2D()
        cam.IgnoreZ( true ) -- same as the vignette, the viewmodel's depth would cut through it
        render.SetColorMaterial()
        mesh.Begin( MATERIAL_QUADS, 3 )
            wipeStrip( w, top - fade, top, 0, 1 )
            wipeStrip( w, top, bottom, 1, 1 )
            wipeStrip( w, bottom, bottom + fade, 1, 0 )
        mesh.End()
        cam.IgnoreZ( false )
    cam.End2D()

end


-- The brightness readout -----------------------------------------------------
-- the light the player stands in, read from the map's lighting rather than the picture, so the lamp, the gain
-- and the tint never reach it. down the right edge, a bar under a caption, drawn over the vignette so it stays
-- legible there. goggles opt in with SWEP.GleeBrightnessMeter

local meterStyle = terminator_Extras.glee_Style( "hl2" )
local meterColor = Color( 0, 0, 0 ) -- scratch, the role's colour is copied in each draw

local meterBarWidth = 10 -- 1080p pixels, times the style's scale
local meterBarHeight = 280
local meterEdge = 100 -- the bar's right edge, off the screen's
local meterBorderAlpha = 0.55
local meterFillAlpha = 0.85
local meterTrackAlpha = 0.14
local meterEase = 8 -- per second, how quickly the reading follows the light
local meterShadow = Color( 0, 0, 0, 160 )

-- a position's light as a share of the bar, 0 pitch black and 1 fully lit. luminance, so green counts for
-- most of what the eye reads as brightness, the same way the picture looks
local function lightShare( pos )
    local light = render.GetLightColor( pos )
    local luminance = 0.2126 * light.x + 0.7152 * light.y + 0.0722 * light.z
    return math.Clamp( luminance, 0, 1 )

end

local function drawBrightnessMeter( wep, offsetY )
    local share = wep.glee_Brightness or 0 -- lightShare already keeps it in 0..1, and Lerp between two of those
    local scale = meterStyle:ScaledExact( 1 )
    local color = meterStyle:Color( "text" )
    local capColor = meterStyle:Color( "chosen" )
    -- Measure wants the role and resolves it itself; draw.SimpleText wants the resolved name
    local captionRole = "tiny"
    local captionFont = meterStyle:Font( captionRole )

    local barW = math.Round( meterBarWidth * scale )
    local barH = math.Round( meterBarHeight * scale )
    local x = math.Round( ScrW() - meterEdge * scale ) - barW
    local top = math.Round( ScrH() * 0.5 - barH * 0.5 + offsetY )
    local filled = math.Round( barH * share )

    -- a role's colour at a share of its own alpha, on the scratch colour the draws share
    local function useColor( roleColor, alpha )
        meterColor:SetUnpacked( roleColor.r, roleColor.g, roleColor.b, roleColor.a * alpha )
        surface.SetDrawColor( meterColor )

    end

    cam.Start2D()
        cam.IgnoreZ( true ) -- the viewmodel's depth would cut into it, same as the vignette

        -- one solid column, no backing panel: a faint track with the lit part drawn over it
        useColor( color, meterTrackAlpha )
        surface.DrawRect( x, top, barW, barH )

        if filled > 0 then
            useColor( color, meterFillAlpha )
            surface.DrawRect( x, top + barH - filled, barW, filled )

        end

        -- the yellow outline: a hairline around the whole column
        useColor( color, meterBorderAlpha )
        surface.DrawRect( x - 1, top - 1, barW + 2, 1 )
        surface.DrawRect( x - 1, top + barH, barW + 2, 1 )
        surface.DrawRect( x - 1, top - 1, 1, barH + 2 )
        surface.DrawRect( x + barW, top - 1, 1, barH + 2 )

        -- a bright lid on the reading, so the exact level catches the eye
        if filled > 0 then
            useColor( capColor, 0.9 )
            surface.DrawRect( x, top + barH - filled, barW, math.max( 1, math.Round( 2 * scale ) ) )

        end

        -- the caption is part of the lit column, so it takes the bar's own colour rather than the disabled
        -- one, shadowed so it stays legible over a picture bright enough to swallow it
        local caption = "LIGHT"
        local captionW, captionH = meterStyle:Measure( caption, captionRole )
        local captionX = math.Round( x + barW * 0.5 - captionW * 0.5 )
        local captionY = math.Round( top - 4 * scale - captionH )
        draw.SimpleText( caption, captionFont, captionX + 1, captionY + 1, meterShadow )
        draw.SimpleText( caption, captionFont, captionX, captionY, color )
    cam.End2D()

end


-- The picture ----------------------------------------------------------------

local colorMod = {
    ["$pp_colour_addr"] = 0,
    ["$pp_colour_addg"] = 0,
    ["$pp_colour_addb"] = 0,
    ["$pp_colour_brightness"] = 0,
    ["$pp_colour_contrast"] = 1,
    ["$pp_colour_colour"] = 1,
    ["$pp_colour_mulr"] = 0,
    ["$pp_colour_mulg"] = 0,
    ["$pp_colour_mulb"] = 0,
}

local function drawVision( wep, wearer )
    local vision = wep.GleeNVG
    resetRenderState()

    -- saturation, then gain, the map's own light and shadows stay, just brighter
    local gain = vision.gain
    if gain then
        colorMod["$pp_colour_contrast"] = gain
        colorMod["$pp_colour_colour"] = vision.saturation or 0
        DrawColorModify( colorMod )

    end

    local bloom = vision.bloom
    if bloom then
        DrawBloom( bloom.darken, bloom.multiply, bloom.size, bloom.size, bloom.passes, 1, 1, 1, 1 )

    end

    -- multiply the screen by the tint, black stays black, white becomes the tint
    local tint = vision.tint
    if tint then
        cam.Start2D()
            render.OverrideBlend( true, BLEND_DST_COLOR, BLEND_ZERO, BLENDFUNC_ADD )
            surface.SetDrawColor( tint.r, tint.g, tint.b, 255 )
            surface.DrawRect( 0, 0, ScrW(), ScrH() )
            render.OverrideBlend( false )
        cam.End2D()

    end

    -- the goggles' own, see DrawGleeVision in shared.lua
    if wep.DrawGleeVision then wep:DrawGleeVision( wearer ) end

    -- last, in front of everything seen through the tube
    local vignette = wep:CurrentVignette()
    if vignette then vignetteShared.draw( vignette, wep:GleeFlipOffset() ) end

    -- after the vignette as well, so the reading isn't dimmed by the edge it sits on
    -- goggles drawing a picture of their own instead hide it, see the AHD-20's Top Down map
    if wep.GleeBrightnessMeter and not ( wep.GetTopDown and wep:GetTopDown() ) then
        drawBrightnessMeter( wep, wep:GleeFlipOffset() )

    end

end

-- a strip across the screen, fading from fromAlpha at the top to toAlpha at the bottom
local function wipeStrip( w, top, bottom, fromAlpha, toAlpha )
    vignetteVertex( 0, top, fromAlpha )
    vignetteVertex( w, top, fromAlpha )
    vignetteVertex( w, bottom, toAlpha )
    vignetteVertex( 0, bottom, toAlpha )

end

local function drawFlipWipe( wep, wearer )
    local share = wep.glee_FlipShare or 0
    if share <= 0 or share >= 1 or not wearer:Alive() then return end

    resetRenderState()

    local w = ScrW()
    local top, fade = flipWipeTop( share )
    local bottom = top + ScrH()

    cam.Start2D()
        cam.IgnoreZ( true ) -- same as the vignette, the viewmodel's depth would cut through it
        render.SetColorMaterial()
        mesh.Begin( MATERIAL_QUADS, 3 )
            wipeStrip( w, top - fade, top, 0, 1 )
            wipeStrip( w, top, bottom, 1, 1 )
            wipeStrip( w, bottom, bottom + fade, 1, 0 )
        mesh.End()
        cam.IgnoreZ( false )
    cam.End2D()

end


-- The lamp -------------------------------------------------------------------

local lampFov = 170
local lampFarZDefault = 5000 -- every goggle's light reaches this far unless its vision says otherwise

-- the light from the eyes, only the wearer has it, everyone else sees the map as it is
local function setupLamp( wear, wearer )
    local lamp
    local lampBrightness, lampColor, lampFarZ

    local function removeLamp()
        if IsValid( lamp ) then lamp:Remove() end
        lamp = nil

    end
    wear:OnRemove( removeLamp )

    wear:Hook( "Think", function( wep )
        advanceFlip( wep, wearer )

        -- the brightness readout: sampled here rather than in the draw hook, so the light is asked for outside
        -- the render pass, and eased so stepping from one light cell to the next reads as a change, not a jump.
        -- from the eyes, since the origin is the bottom of the collision box, inside the floor brush, and a
        -- light sample taken from inside solid comes back black
        if not wep.GleeBrightnessMeter then return end

        local target = lightShare( wearer:EyePos() )
        local share = 1 - math.exp( -meterEase * FrameTime() )
        wep.glee_Brightness = Lerp( share, wep.glee_Brightness or target, target )

    end )
    -- the share only moves while they're worn, taken off they're flipped up, see OwnerChanged in init.lua
    wear:OnRemove( function()
        local wep = wear.weapon
        if IsValid( wep ) then wep.glee_FlipShare = 0 end

    end )
    wear:Hook( "PreRender", function( wep )
        local vision = wep.GleeNVG
        local brightness = vision.lamp
        if not brightness or not wep:IsGleeSeeing( wearer ) then
            removeLamp()
            return

        end

        local color = vision.lampColor or color_white
        local farZ = vision.lampFarZ or lampFarZDefault
        if not IsValid( lamp ) or lampBrightness ~= brightness or lampColor ~= color or lampFarZ ~= farZ then
            removeLamp()
            lamp = ProjectedTexture()
            lamp:SetTexture( "effects/flashlight/square" )
            lamp:SetFOV( lampFov )
            lamp:SetFarZ( farZ )
            lamp:SetBrightness( brightness )
            lamp:SetColor( color )
            lamp:SetConstantAttenuation( 0.5 )
            lamp:SetEnableShadows( false )
            lampBrightness = brightness
            lampColor = color
            lampFarZ = farZ

        end

        lamp:SetPos( wearer:EyePos() )
        lamp:SetAngles( wearer:EyeAngles() )
        lamp:Update()

    end )
end


-- The hum --------------------------------------------------------------------

local runSoundDefaultVolume = 0.35

--[[---------------------------------------------------------
    SWEP:WantsRunSound
    @desc Whether the hum plays right now, asked every frame they're down and the vision has a runSound.
    Override to hum only some of that time, see glee_nvg_pvs14.
    @return: True to hum.
--]]---------------------------------------------------------
function SWEP:WantsRunSound()
    return true

end

-- a vision with runSound loops it on its own channel, so it runs under anything else the goggles play
-- the file loads in the background, so it's asked for once, and dropped if they flipped up meanwhile
local function setupHum( wear, wearer )
    local runChannel
    local runPath
    local runPending = false
    local runFailedPath -- won't load, stop asking

    local function stopRunSound()
        if runChannel then runChannel:Stop() end
        runChannel = nil
        runPath = nil

    end
    wear:OnRemove( stopRunSound )

    local function startRunSound( path, volume )
        if runPending then return end
        runPending = true

        sound.PlayFile( path, "noblock", function( channel, errID, errStr )
            runPending = false
            if not channel then
                runFailedPath = path
                MsgN( "[glee] nvg run loop failed: ", errID, " ", errStr )
                return

            end
            -- flipped up, or taken off, while the file was loading
            if runPath ~= path then
                channel:Stop()
                return

            end
            runChannel = channel
            channel:SetVolume( volume or runSoundDefaultVolume )
            channel:Play()

        end )
    end

    wear:Hook( "Think", function( wep )
        local vision = wep.GleeNVG
        local path = wep:IsGleeSeeing( wearer ) and wep:WantsRunSound() and vision.runSound
        if not path or path == runFailedPath then
            stopRunSound()
            return

        end

        if runPath == path then
            -- the file ran out before the goggles did
            if runChannel and runChannel:GetState() == GMOD_CHANNEL_STOPPED then
                runChannel = nil
                startRunSound( path, vision.runSoundVolume )

            end
            return

        end

        stopRunSound()
        runPath = path
        startRunSound( path, vision.runSoundVolume )

    end )
end


-- Putting them on ------------------------------------------------------------

function SWEP.SetupWear( wear )
    local wearer = wear.wearer

    wear:Hook( "Think", function( wep )
        advanceFlip( wep, wearer )

    end )
    -- the share only moves while they're worn, taken off they're flipped up, see OwnerChanged in init.lua
    wear:OnRemove( function()
        local wep = wear.weapon
        if IsValid( wep ) then wep.glee_FlipShare = 0 end

    end )

    setupLamp( wear, wearer )
    setupHum( wear, wearer )

    wear:Hook( "RenderScreenspaceEffects", function( wep )
        if wep:IsGleeSeeing( wearer ) then drawVision( wep, wearer ) end
        drawFlipWipe( wep, wearer )

    end )

    -- the goggles' own, drawn into the world, before the picture's made from it, see DrawGleeWorld in shared.lua
    wear:Hook( "PostDrawTranslucentRenderables", function( wep, drawingDepth, drawingSkybox )
        if drawingDepth or drawingSkybox then return end
        if not wep.DrawGleeWorld or not wep:IsGleeSeeing( wearer ) then return end
        wep:DrawGleeWorld( wearer )

    end )
end
