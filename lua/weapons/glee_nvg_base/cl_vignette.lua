-- The goggles' vignette, included by cl_init.lua
-- the dark edge of the tube, drawn over the picture, and the mesh vertex the flip wipe shares
-- first the shape of the edge, then drawVignette at the bottom

local vignetteShared = SWEP.Vignette

-- the goggles read as one round tube, the picture darkens towards its edge
-- rings of vertex coloured triangles, the same way as the gamemode's tunnel vision, panic/cl_tunnelvision.lua

-- each ring's a polygon this many sided, fewer and the corners show in the gradient on wide tubes
local vignetteSegments = 128

-- out from start to finish, a share of the way there and how dark, smooths the edge
local vignetteRings = {
    { share = 0, alpha = 0 },
    { share = 0.4, alpha = 0.2 },
    { share = 0.75, alpha = 0.6 },
    { share = 1, alpha = 1 },
    { alpha = 1 }, -- no share, past every corner of the screen
}

local vignetteCos, vignetteSin = {}, {}
for seg = 0, vignetteSegments do
    local ang = seg / vignetteSegments * math.pi * 2
    vignetteCos[seg] = math.cos( ang )
    vignetteSin[seg] = math.sin( ang )

end

local vignetteShares = {}

-- the shape's edge at a share of 1, in pixels out from the middle, per segment
local vignetteEdgeX, vignetteEdgeY = {}, {}

--[[---------------------------------------------------------
    shapeVignette
    @desc Fills vignetteEdgeX and vignetteEdgeY with a superellipse.
    @param spanX: Pixels a share of 1 reaches sideways.
    @param spanY: Pixels a share of 1 reaches up.
    @param roundness: 2 is a circle, higher pushes it out towards a square's corners.
--]]---------------------------------------------------------
local function shapeVignette( spanX, spanY, roundness )
    for seg = 0, vignetteSegments do
        local cos, sin = vignetteCos[seg], vignetteSin[seg]
        local scale = ( math.abs( cos ) ^ roundness + math.abs( sin ) ^ roundness ) ^ ( -1 / roundness )
        vignetteEdgeX[seg] = cos * scale * spanX
        vignetteEdgeY[seg] = sin * scale * spanY

    end
end

local function vignetteVertex( x, y, alpha )
    mesh.Position( x, y, 0 )
    mesh.Color( 0, 0, 0, alpha * 255 )
    mesh.AdvanceVertex()

end

--[[---------------------------------------------------------
    drawVignette
    @desc Darkens the edges of the screen. { start = 0.5, finish = 0.8 } starts darkening halfway out,
    and is solid black past four fifths.
    @param vignette: { start, finish, aspect, roundness }, see GleeNVG in shared.lua.
    aspect = "square", as wide as tall, start and finish are shares of the way to the screen's nearer edge.
    aspect = "full", stretched to the screen, shares of the way to each edge, a border round it.
    roundness = 2 for round, 4 a rounded square, higher gets squarer. The corners poke out past start and finish.
    @param offsetY: Pixels down from the screen's middle, see GleeFlipOffset.
--]]---------------------------------------------------------
local function drawVignette( vignette, offsetY )
    local start = math.Clamp( vignette.start or 0.5, 0, 1 )
    local finish = math.Clamp( vignette.finish or 1, 0, 1 )
    if finish <= start then return end

    local w, h = ScrW(), ScrH()
    local centerX, centerY = w * 0.5, h * 0.5 + offsetY
    local spanX, spanY = w * 0.5, h * 0.5
    if vignette.aspect ~= "full" then
        local shorter = math.min( spanX, spanY )
        spanX, spanY = shorter, shorter

    end
    shapeVignette( spanX, spanY, vignette.roundness or 2 )

    for index, ring in ipairs( vignetteRings ) do
        local share = ring.share
        vignetteShares[index] = share and start + ( finish - start ) * share or ( w + h ) / math.min( spanX, spanY )

    end

    cam.Start2D()
        cam.IgnoreZ( true ) -- the viewmodel's still in the depth buffer, it'd cut its shape out of the dark
        render.SetColorMaterial()
        mesh.Begin( MATERIAL_TRIANGLES, ( #vignetteRings - 1 ) * vignetteSegments * 2 )
        for index = 1, #vignetteRings - 1 do
            local innerAlpha, outerAlpha = vignetteRings[index].alpha, vignetteRings[index + 1].alpha
            local innerShare, outerShare = vignetteShares[index], vignetteShares[index + 1]

            for seg = 0, vignetteSegments - 1 do
                local edgeAX, edgeAY = vignetteEdgeX[seg], vignetteEdgeY[seg]
                local edgeBX, edgeBY = vignetteEdgeX[seg + 1], vignetteEdgeY[seg + 1]

                local innerAX, innerAY = centerX + edgeAX * innerShare, centerY + edgeAY * innerShare
                local innerBX, innerBY = centerX + edgeBX * innerShare, centerY + edgeBY * innerShare
                local outerAX, outerAY = centerX + edgeAX * outerShare, centerY + edgeAY * outerShare
                local outerBX, outerBY = centerX + edgeBX * outerShare, centerY + edgeBY * outerShare

                vignetteVertex( innerAX, innerAY, innerAlpha )
                vignetteVertex( outerAX, outerAY, outerAlpha )
                vignetteVertex( outerBX, outerBY, outerAlpha )

                vignetteVertex( innerAX, innerAY, innerAlpha )
                vignetteVertex( outerBX, outerBY, outerAlpha )
                vignetteVertex( innerBX, innerBY, innerAlpha )

            end
        end
        mesh.End()
        cam.IgnoreZ( false )
    cam.End2D()

end


-- What the other files use --------------------------------------------------

vignetteShared.vertex = vignetteVertex
vignetteShared.draw = drawVignette
