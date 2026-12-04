--[[------------------------------------
    slop: how the world reads to someone who bought the Slop HUD bargain.

    Swaps in for hl2 while they have the "slop_hud" status effect, see cl_stylecontext.lua.
    It's meant to be awful, that's the price of the information it gives them.

    Every panel gets a texture of its own behind it, picked once and kept for as long as the panel lives.
    Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
    The textures are from Cruelty Squad, via Cruelty squad map texturizer, https://steamcommunity.com/sharedfiles/filedetails/?id=2731863780
--]]-------------------------------------

local textureCount = 49
local tileSize = 128 -- pixels, how big one repeat of a texture is

local donutMat = Material( "hunters_glee/slop/donut.png", "smooth" )
-- measured off donut.png, as fractions of its width, where its middle is and where the hole and the edge are
local donutCentre = { x = 0.495, y = 0.497 }
local donutHole = 0.10
local donutOuter = 0.39
local donutStepDeg = 6 -- degrees a piece is cut into
local donutPop = 0.12 -- of the ring's thickness

local textures = {}
for i = 1, textureCount do
    textures[i] = Material( "hunters_glee/slop/panels/" .. i .. ".png", "noclamp smooth" )

end

-- cache is the panel usually, so the texture sticks to it until the bargain bumps glee_SlopTextureGen.
-- With nothing to stick it to, the size picks
local function textureFor( cache, w, h )
    if not cache then return textures[( math.floor( w * 31 + h ) % textureCount ) + 1] end

    local generation = terminator_Extras.glee_SlopTextureGen or 0
    if not cache.glee_SlopTexture or cache.glee_SlopTextureGen ~= generation then
        cache.glee_SlopTexture = math.random( textureCount )
        cache.glee_SlopTextureGen = generation

    end

    return textures[cache.glee_SlopTexture]

end

terminator_Extras.glee_RegisterStyle( "slop", {
    inherits = "hl2",

    fontName = "Papyrus",
    sizeMul = 1.1,

    colors = {
        text     = Color( 0, 255, 255 ),
        happy    = Color( 0, 255, 0 ),
        alert    = Color( 255, 0, 0 ),
        flash    = Color( 255, 255, 0 ),
        jackpot  = Color( 255, 0, 255 ),
        hovered  = Color( 255, 255, 255 ),
        chosen   = Color( 255, 0, 255 ),
        urgent   = Color( 255, 0, 0 ),
        damaged  = Color( 120, 0, 0 ),
        disabled = Color( 150, 150, 150 ),
    },

    shadowColor = Color( 0, 0, 0, 255 ),

    hudBlur = 0,

    -- nothing laid over a resting panel, it's the texture and that's all
    -- the tints are only for hovering, pressing and choosing, so you can tell
    backdrops = {
        bg         = Color( 0, 0, 0, 0 ),
        bgDisabled = Color( 90, 90, 90, 200 ),
        bgHovered  = Color( 255, 255, 255, 60 ),
        bgPressed  = Color( 0, 0, 0, 90 ),
        bgChosen   = Color( 0, 255, 0, 70 ),

        bgDark         = Color( 0, 0, 0, 0 ),
        bgDarkHovered  = Color( 255, 255, 255, 60 ),
        bgDarkPressed  = Color( 0, 0, 0, 90 ),
        bgDarkChosen   = Color( 0, 255, 0, 70 ),
        bgDarkDisabled = Color( 90, 90, 90, 230 ),
    },

    -- a slab of texture, no corners, no blur
    background = function( _style, x, y, w, h, color, _cornerRadius, fade, cache )
        if fade <= 0 then return end

        -- a notification is just its text, it's on a phone's screen and the phone is its background
        -- only notice boxes have SetDescription
        if cache and cache.SetDescription then return end

        surface.SetMaterial( textureFor( cache, w, h ) )
        surface.SetDrawColor( 255, 255, 255, 255 * fade )
        surface.DrawTexturedRectUV( x, y, w, h, 0, 0, w / tileSize, h / tileSize )

        surface.SetDrawColor( color.r, color.g, color.b, color.a * fade )
        surface.DrawRect( x, y, w, h )

    end,

    -- a radial menu is one donut, each wedge is its own piece of it, quarters when there are four
    -- the wedge's ring is stretched over the donut's, so the piece always has the hole at its inner edge
    -- one that's hovered, pressed or chosen has a tint, and that's the one that pops out
    arcBackground = function( _style, centerX, centerY, inner, outer, startDeg, endDeg, gap, color, fade )
        if fade <= 0 then return end

        local middleRadius = ( inner + outer ) / 2
        local gapDeg = math.deg( gap / middleRadius )
        startDeg = startDeg + gapDeg / 2
        endDeg = math.max( endDeg - gapDeg / 2, startDeg )

        if color.a > 0 then
            local popDeg = math.rad( ( startDeg + endDeg ) / 2 )
            local pop = ( outer - inner ) * donutPop
            centerX = centerX + math.cos( popDeg ) * pop
            centerY = centerY + math.sin( popDeg ) * pop

        end

        surface.SetMaterial( donutMat )
        surface.SetDrawColor( 255, 255, 255, 255 * fade )

        local steps = math.max( math.ceil( ( endDeg - startDeg ) / donutStepDeg ), 1 )
        for step = 0, steps - 1 do
            local fromRad = math.rad( startDeg + ( endDeg - startDeg ) * step / steps )
            local toRad = math.rad( startDeg + ( endDeg - startDeg ) * ( step + 1 ) / steps )

            -- the same angle on the picture, the radius is where along the ring it is
            local function corner( angle, radius, imageRadius )
                return {
                    x = centerX + math.cos( angle ) * radius,
                    y = centerY + math.sin( angle ) * radius,
                    u = donutCentre.x + math.cos( angle ) * imageRadius,
                    v = donutCentre.y + math.sin( angle ) * imageRadius,
                }
            end

            surface.DrawPoly( {
                corner( fromRad, inner, donutHole ),
                corner( fromRad, outer, donutOuter ),
                corner( toRad, outer, donutOuter ),
                corner( toRad, inner, donutHole ),
            } )
        end
    end,
} )
