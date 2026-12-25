-- Gleemas snow, the server rolls whether this map snows, see sv_glee_christmas.lua

local snowEnabled = CreateClientConVar( "cl_glee_christmas_snow", "1", true, false, "Falling snow and wind gusts, during Gleemas.", 0, 1 )
local emitter = ParticleEmitter( Vector( 0, 0, 0 ), false )
local glee_IsInWall = terminator_Extras.glee_IsInWall

local function isSnowing()
    return GetGlobal2Bool( "glee_christmas_snow", false )

end


-- Ground
-- the map's materials are edited in place, they stay edited until the map changes unless put back
-- so every original is saved first, gmod_admin_cleanup can re-roll the snow away

-- surfaces that get snowed over
local matWhitelist = {
    ["grass"] = true,
    ["dirt"] = true,
    ["paper"] = true,
    ["antlionsand"] = true
}

local snowTint = Vector( 0.55, 0.55, 0.55 ) -- snow is kinda bright, tone it down a bit.
local noTint = Vector( 1, 1, 1 ) -- $color2's default, for materials that never set one

-- kept on a global, so autorefresh doesn't forget what the ground looked like before the snow
terminator_Extras.glee_SnowGround = terminator_Extras.glee_SnowGround or {
    snowed = false,
    originals = {}, -- keyed by name, every GetMaterial() call hands back a new IMaterial userdata, even for the same material
}
local ground = terminator_Extras.glee_SnowGround

-- GetTexture hands back a texture named "error" when the material has none, and its IsError() is false
local function getTextureOrNil( mat, param )
    local texture = mat:GetTexture( param )
    if not texture or texture:GetName() == "error" then return end

    return texture

end

local function snowMaterial( mat )
    local name = mat:GetName()
    if not ground.originals[name] then
        ground.originals[name] = {
            mat = mat,
            basetexture = getTextureOrNil( mat, "$basetexture" ),
            basetexture2 = getTextureOrNil( mat, "$basetexture2" ),
            color2 = mat:GetVector( "$color2" ),
        }
    end

    mat:SetTexture( "$basetexture", "nature/snowfloor002a" )
    -- only blends have a second texture, giving one to anything else turns displacements invisible
    if ground.originals[name].basetexture2 then
        mat:SetTexture( "$basetexture2", "nature/snowfloor002a" )

    end
    mat:SetVector( "$color2", snowTint )

end

local function snowTheGround()
    ground.snowed = true

    local seen = {}
    for _, brushSurface in ipairs( game.GetWorld():GetBrushSurfaces() ) do
        local mat = brushSurface:GetMaterial()
        local surfaceProp = string.lower( mat:GetString( "$surfaceprop" ) or "" )

        local name = mat:GetName()
        if matWhitelist[surfaceProp] and not seen[name] then
            seen[name] = true
            snowMaterial( mat )

        end
    end
end

local function unsnowTheGround()
    ground.snowed = false

    for _, original in pairs( ground.originals ) do
        local mat = original.mat
        if original.basetexture then mat:SetTexture( "$basetexture", original.basetexture ) end
        if original.basetexture2 then mat:SetTexture( "$basetexture2", original.basetexture2 ) end
        mat:SetVector( "$color2", original.color2 or noTint )

    end
end

-- autorefreshed while snowed, put it back, Think snows it over again with whatever changed
if ground.snowed then unsnowTheGround() end


-- Sky
-- how much of it is open overhead, for the wind, and how high it is, for the flakes

-- straight up, and tilted out to each side, a window or doorway catches one or two, not all
local skyDirs = {
    Vector( 0, 0, 1 ),
    Vector( 0.5, 0, 0.87 ),
    Vector( -0.5, 0, 0.87 ),
    Vector( 0, 0.5, 0.87 ),
    Vector( 0, -0.5, 0.87 ),
}
local skyTraceLength = 10000
local skyTrace = { mask = MASK_SOLID_BRUSHONLY }

local skyFraction = 0
local skyZ = math.huge -- remembered indoors, snow's still visible out the window
local nextSkyCheck = 0

local function updateSky( eyePos )
    if nextSkyCheck > CurTime() then return end
    nextSkyCheck = CurTime() + 0.5

    local hits = 0
    local highestZ
    skyTrace.start = eyePos
    for _, dir in ipairs( skyDirs ) do
        skyTrace.endpos = eyePos + dir * skyTraceLength
        local result = util.TraceLine( skyTrace )
        if result.HitSky then
            hits = hits + 1

            -- the skybox has walls too, only its ceiling says how high it is
            if result.HitNormal.z < -0.5 then
                highestZ = math.max( highestZ or result.HitPos.z, result.HitPos.z )

            end
        end
    end

    skyFraction = hits / #skyDirs

    if highestZ then
        skyZ = highestZ

    elseif skyZ < eyePos.z then -- climbed above the sky we remember
        skyZ = math.huge

    end
end


-- Wind
-- quiet, spaced out gusts, louder the more open sky is overhead, so they fade out walking indoors

local windSounds = {
    "ambient/wind/wind_gust_10.wav",
    "ambient/wind/smallgust2.wav",
    "ambient/wind/wind_gust_2.wav",
    "ambient/wind/wind_snippet5.wav",
    "ambient/wind/wind_snippet4.wav"
}

local windVolume = 0.3 -- at full open sky, it's background, not an event
local windGapMin = 8
local windGapMax = 20

local nextWind = 0
local lastWind

local function doWind( eyePos )
    if nextWind > CurTime() then return end
    nextWind = CurTime() + math.Rand( windGapMin, windGapMax )

    if skyFraction <= 0 then return end

    -- never the same gust twice in a row
    local windSound
    repeat
        windSound = windSounds[math.random( #windSounds )]
    until windSound ~= lastWind
    lastWind = windSound

    -- at the eye, not the player, spectators hear it where they're looking from
    sound.Play( windSound, eyePos, 75, math.random( 85, 105 ), windVolume * skyFraction )

end

-- Falling snow
-- particles don't collide, so each flake is told when to die, from how far below it the floor is
-- a trace per flake is too many, so floors are traced on a grid fixed to the world, and flakes blend between its points

local flakesPerFrame = 10
local flakeRange = 3000 -- to each side of the eye
local flakeMinHeight = 1000 -- above the eye
local flakeMaxHeight = 2000
local flakeSkyGap = 10 -- kept under the skybox's ceiling, when it's lower than that
local floorSearchDepth = 1000 -- below the eye

local floorSpacing = 500 -- units between grid points, wider is fewer traces, but more snow clipping through the edges of roofs
local floorLifeMin = 0.25 -- seconds a point's trace is reused, random so they don't all retrace on the same frame
local floorLifeMax = 0.75

local floorPoints = {}
local floorTraceResult = {}
local floorTrace = { output = floorTraceResult }

local function traceFloor( x, y, eyeZ )
    floorTrace.start = Vector( x, y, math.min( eyeZ + flakeMaxHeight, skyZ - flakeSkyGap ) )
    floorTrace.endpos = Vector( x, y, eyeZ - floorSearchDepth )

    -- the sky can be lower here than it is over the eye, try again from the lowest flake
    if glee_IsInWall( floorTrace.start ) then
        floorTrace.start.z = math.min( floorTrace.start.z, eyeZ + flakeMinHeight )

        -- still solid, flakes here die about as soon as they appear
        if glee_IsInWall( floorTrace.start ) then return floorTrace.start.z end

    end

    util.TraceLine( floorTrace )
    return floorTraceResult.HitPos.z

end

local function floorAtPoint( gridX, gridY, eyeZ )
    local key = gridX * 100000 + gridY
    local point = floorPoints[key]
    if not point then
        point = { expires = 0 }
        floorPoints[key] = point

    end
    if point.expires < CurTime() then
        point.expires = CurTime() + math.Rand( floorLifeMin, floorLifeMax )
        point.z = traceFloor( gridX * floorSpacing, gridY * floorSpacing, eyeZ )

    end
    return point.z

end

local function blendedFloor( x, y, eyeZ )
    local scaledX = x / floorSpacing
    local scaledY = y / floorSpacing
    local gridX = math.floor( scaledX )
    local gridY = math.floor( scaledY )
    local fracX = scaledX - gridX
    local fracY = scaledY - gridY

    local near = Lerp( fracX, floorAtPoint( gridX, gridY, eyeZ ), floorAtPoint( gridX + 1, gridY, eyeZ ) )
    local far = Lerp( fracX, floorAtPoint( gridX, gridY + 1, eyeZ ), floorAtPoint( gridX + 1, gridY + 1, eyeZ ) )

    return Lerp( fracY, near, far )

end

local function doFlakes( eyePos )
    if not util.IsSkyboxVisibleFromPoint( eyePos ) then return end

    for _ = 1, flakesPerFrame do
        local startPos = eyePos + Vector( math.Rand( -flakeRange, flakeRange ), math.Rand( -flakeRange, flakeRange ), math.Rand( flakeMinHeight, flakeMaxHeight ) )
        startPos.z = math.min( startPos.z, skyZ - flakeSkyGap )
        if glee_IsInWall( startPos ) then continue end

        local particle = emitter:Add( "particle/snow", startPos )

        if particle then
            local floorZ = blendedFloor( startPos.x, startPos.y, eyePos.z )
            local dieTime = ( startPos.z - floorZ ) * 0.0035 -- about when it reaches the floor, at this fall speed
            particle:SetDieTime( math.Clamp( dieTime, 0, 10 ) )

            particle:SetStartAlpha( 255 )
            particle:SetEndAlpha( 255 )
            particle:SetAirResistance( 120 )

            local flakeSize = math.Rand( 2, 4 )
            particle:SetStartSize( flakeSize )
            particle:SetEndSize( flakeSize )

            particle:SetGravity( Vector( 0, 0, -600 ) )
            particle:SetVelocity( Vector( 0, 0, -600 ) )
            particle:SetRoll( math.Rand( 0, 360 ) )
            particle:SetRollDelta( math.Rand( -0.5, 0.5 ) )

        end
    end
end


hook.Add( "Think", "glee_christmas_snow", function()
    if not isSnowing() then
        if ground.snowed then unsnowTheGround() end
        return

    end
    if not IsValid( LocalPlayer() ) then return end -- world isn't loaded yet
    if not ground.snowed then snowTheGround() end
    if not snowEnabled:GetBool() then return end

    local eyePos = EyePos()
    updateSky( eyePos )
    doWind( eyePos )
    doFlakes( eyePos )

end )


-- Overcast
-- fog, and a sky painted the fog's colour, so the distance fades into it with no horizon line
-- not behind the convar, fog hides hunters, opting out of it would be seeing further than everyone else

local overcastColor = Color( 190, 194, 200 ) -- the fog and the sky, they have to match

local function snowFog( mult )
    if not isSnowing() then return end

    render.FogStart( 0 )
    render.FogMaxDensity( 0.80 ) -- magic numbers that look good
    render.FogColor( overcastColor.r, overcastColor.g, overcastColor.b )
    render.FogEnd( 4500 * ( mult or 1 ) )
    render.FogMode( MATERIAL_FOG_LINEAR )

    return true

end

hook.Add( "SetupWorldFog", "glee_christmas_snow", snowFog )
hook.Add( "SetupSkyboxFog", "glee_christmas_snow", snowFog )

-- a box of quads around the camera, same as blindness does it
local skyMat = Material( "vgui/white" ) -- unlit, a lit white picks up the map's lighting and won't match the fog
local vecZero = Vector( 0, 0, 0 )
local vecUp = Vector( 0, 0, 1 )
local skyQuadPos = Vector( 0, 0, 200 )
local skyQuadDirs = {
    Vector( 0.25, 0, -0.75 ),
    Vector( -0.25, 0, -0.75 ),
    Vector( 0, 0.25, -0.75 ),
    Vector( 0, -0.25, -0.75 ),
}

hook.Add( "PostDraw2DSkyBox", "glee_christmas_snow", function()
    if not isSnowing() then return end

    render.OverrideDepthEnable( true, false ) -- ignore Z, or it'd draw over the 3D skybox

    cam.Start3D( vecZero, EyeAngles() )
        render.SetMaterial( skyMat )
        for _, dir in ipairs( skyQuadDirs ) do
            render.DrawQuadEasy( skyQuadPos, dir, 32000, 32000, overcastColor, 0 )

        end
        render.DrawQuadEasy( -skyQuadPos, vecUp, 32000, 32000, overcastColor, 0 )

    cam.End3D()

    render.OverrideDepthEnable( false, false )

end )
