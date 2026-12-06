
local bit = bit
local math = math

local GAMEMODE = GAMEMODE or GM

local ceilingLowThreshold  = 120
local ceilingHighThreshold = 300

local runwayLength = 5000
local smallLakeSurfaceArea = 4312187 -- 1/4th of the gm_construct pond

local flagsEnums = {}
GM.NavEFlags = flagsEnums -- Nav Extra Flags

flagsEnums.FLAT = 1 -- flat ground
flagsEnums.UNDER_SKY = 2 -- area is under sky
flagsEnums.LOW_CEILING = 4 -- area has low ceiling
flagsEnums.HIGH_CEILING = 8 -- area has high ceiling
flagsEnums.LOCALE_BEACH = 16 -- right next to bigish body of water, and under sky
flagsEnums.LOCALE_RUNWAY = 32 -- big areas with long sightlines in at least one direction, something can take off if spawned
flagsEnums.LOCALE_PEAK = 64 -- in highest 10% of the map, and higher center than all neighbors
flagsEnums.LOCALE_DREG = 128 -- lowest 10% of the map, can be underwater
flagsEnums.LOCALE_DAMP = 256 -- right next to water
flagsEnums.LOCALE_DEEP_UNDERSKY = 512 -- not under sky, but inside the square of a patch of sky, a shaded balcony, a floor of a tower
flagsEnums.LOCALE_DEEP_UNDERNOSKY = 1024 -- not under sky, nor inside any patch of sky's square
flagsEnums.GARAGE_NEAR = 2048 -- big covered areas behind big doors that open to the sky, set by sv_garagefinder

concommand.Add( "glee_test_highlightallareaswithflag", function( ply, cmd, args )
    if not ply:IsAdmin() then return end

    local flags = tonumber( args[1] )
    if not flags then return end

    local areas = GAMEMODE:GetAreasWithEFlags( flags )
    permaPrint( "Highlighting " .. #areas .. " areas with flag " .. flags )

    for _, area in ipairs( areas ) do
        local center = area:GetCenter()
        debugoverlay.Cross( center, 10, 5, Color( 255, 0, 0 ), true )

    end
end )


local function areasSurfaceArea( area )
    return area:GetSizeX() * area:GetSizeY()

end

local flatMaxHeightDelta = 6

local function areaIsFlat( area )
    -- seed from corner 0 rather than math.huge sentinels so the first comparison is immediately meaningful
    local highestZ = area:GetCorner( 0 ).z
    local lowestZ = highestZ

    for cornerId = 1, 3 do
        local cornerZ = area:GetCorner( cornerId ).z
        if cornerZ > highestZ then
            highestZ = cornerZ

        elseif cornerZ < lowestZ then
            lowestZ = cornerZ

        end
        -- most sloped areas fail after corner 1 or 2; early-exiting keeps the non-flat case cheap
        -- since this runs on every single nav area during the visit pass
        if ( highestZ - lowestZ ) > flatMaxHeightDelta then return false end

    end

    return true

end

local bit_band = bit.band

-- matches ANY flag in the mask
function GAMEMODE:HasAnyExtraFlag( area, flagMask )
    local areasFlags = self.areaExtraFlags[area]
    if not areasFlags then return false end
    return bit_band( areasFlags, flagMask ) ~= 0

end

-- matches ALL flags in the mask
function GAMEMODE:HasAllExtraFlags( area, flagMask )
    local areasFlags = self.areaExtraFlags[area]
    if not areasFlags then return false end
    return bit_band( areasFlags, flagMask ) == flagMask

end

-- matches ALL flags in the mask
function GAMEMODE:GetAreasWithEFlags( flagMask )
    if flagMask == 0 then return {} end

    -- walk each individual bit in the mask; find the narrowest single-flag list to iterate,
    -- and short-circuit immediately if any flag in the mask has no registered areas
    local narrowestList
    local singleFlag = 1
    while singleFlag <= flagMask do
        if bit_band( flagMask, singleFlag ) ~= 0 then
            local list = self.areasByExtraFlags[singleFlag]
            if not list or #list == 0 then return {} end
            if not narrowestList or #list < #narrowestList then
                narrowestList = list

            end
        end
        singleFlag = singleFlag * 2

    end

    local result = {}
    for _, area in ipairs( narrowestList ) do
        local areaFlags = self.areaExtraFlags[area]
        if areaFlags and bit_band( areaFlags, flagMask ) == flagMask then
            result[#result + 1] = area

        end
    end
    return result

end

-- matches ANY flag in the mask
function GAMEMODE:GetAreasWithAnyEFlags( flagMask )
    local result = {}
    local added = {} -- an area with two of the flags is in both lists

    local singleFlag = 1
    while singleFlag <= flagMask do
        if bit_band( flagMask, singleFlag ) ~= 0 then
            for _, area in ipairs( self.areasByExtraFlags[singleFlag] or {} ) do
                if added[area] then continue end
                added[area] = true
                result[#result + 1] = area

            end
        end
        singleFlag = singleFlag * 2

    end
    return result

end

-- filter this indexed table of areas, returning all areas that have ALL flags in the mask
function GAMEMODE:FilterForAreasWithEFlags( flagMask, areas )
    -- an empty mask means nothing was asked for, same as GetAreasWithEFlags.
    -- without this it would band against 0 and pass everything through
    if flagMask == 0 then return {} end

    local extraFlags = self.areaExtraFlags

    local result = {}
    for _, area in ipairs( areas ) do
        local areaFlags = extraFlags[area]
        if areaFlags and bit_band( areaFlags, flagMask ) == flagMask then
            result[#result + 1] = area

        end
    end
    return result

end

-- flag must be a single bit, areasByExtraFlags is indexed per bit
function GAMEMODE:RegisterFlagStatus( area, flag )
    local areasFlags = self.areaExtraFlags[area] or 0

    if bit_band( areasFlags, flag ) ~= 0 then return end -- already has flag

    self.areaExtraFlags[area] = bit.bor( areasFlags, flag )

    local allAreasWithFlag = self.areasByExtraFlags[flag]
    if not allAreasWithFlag then -- first one!
        allAreasWithFlag = {}
        self.areasByExtraFlags[flag] = allAreasWithFlag
        self.mapsExtraFlags = bit.bor( self.mapsExtraFlags, flag )

    end
    table.insert( allAreasWithFlag, area )

end

-- matches ALL flags in the mask, each somewhere on the map, not necessarily on the same area
function GAMEMODE:MapHasEFlags( flagMask )
    if flagMask == 0 then return false end
    return bit_band( self.mapsExtraFlags, flagMask ) == flagMask

end

-- matches ANY flag in the mask, somewhere on the map
function GAMEMODE:MapHasAnyEFlags( flagMask )
    return bit_band( self.mapsExtraFlags, flagMask ) ~= 0

end

-- navmesh understanding stuff
local function reset()
    GAMEMODE.isSkyOnMap = false
    SetGlobalBool( "glee_isSkyOnMap", false )
    GAMEMODE.areaExtraFlags = {}
    GAMEMODE.areasByExtraFlags = {}
    GAMEMODE.mapsExtraFlags = 0
    GAMEMODE.waterBodySize = {} -- groups of underwater areas
    GAMEMODE.highestSkyZ = -math.huge -- highest z on map, probably skybox height
    GAMEMODE.highestAreaZ = -math.huge -- highest navarea center's z
    GAMEMODE.lowestAreaZ = math.huge -- lowest navarea center's z
    GAMEMODE.dregCutoff = math.huge -- lowestAreaZ + 10% of Z range
    GAMEMODE.PeakCutoff = -math.huge -- highestAreaZ - 10% of Z range
    GAMEMODE.navmeshTotalSurfaceArea = 0
    GAMEMODE.navmeshUnderSkySurfaceArea = 0
    GAMEMODE.underSkySquares = {}
    GAMEMODE.navmeshDeepUnderSkySurfaceArea = 0
    GAMEMODE.navmeshDeepUnderNoSkySurfaceArea = 0
    GAMEMODE.navmeshFullMins = Vector( math.huge, math.huge, math.huge ) -- box around every navarea center
    GAMEMODE.navmeshFullMaxs = Vector( -math.huge, -math.huge, -math.huge )

end

-- set this up on first init
hook.Add( "InitPostEntity", "glee_baseline_navdata", reset )

-- and reset it when greedy patcher runs
hook.Add( "glee_navmesh_beginvisiting", "glee_reset_navdata", reset )

-- lifted above the nav surface so the sky trace origin doesn't start clipped into the floor geometry
local centerOffset = Vector( 0, 0, 25 )

-- precomputed rotation step for runway direction checks (22.5 degrees per step)
local runwayDirStepCos = math.cos( math.rad( 22.5 ) )
local runwayDirStepSin = math.sin( math.rad( 22.5 ) )

-- reusable vectors for runway traces; fields are overwritten each use, no allocations inside the loop
local runwayDir        = Vector( 0, 0, 0 )
local runwayTraceStart = Vector( 0, 0, 0 )
local runwayTraceEnd   = Vector( 0, 0, 0 )

--[[
use hooks 
    glee_navmesh_visit ( area )
    to gather data, apply some simpler flags
and 
    glee_navmesh_postvisit ( area )
    to set flags on areas that need context of the whole navmesh
--]]

hook.Add( "glee_navmesh_visit", "glee_precache_extraflags", function( area )
    local areasCenter = area:GetCenter()

    local mins = GAMEMODE.navmeshFullMins
    mins.x = math.min( mins.x, areasCenter.x )
    mins.y = math.min( mins.y, areasCenter.y )
    mins.z = math.min( mins.z, areasCenter.z )

    local maxs = GAMEMODE.navmeshFullMaxs
    maxs.x = math.max( maxs.x, areasCenter.x )
    maxs.y = math.max( maxs.y, areasCenter.y )
    maxs.z = math.max( maxs.z, areasCenter.z )

    local areasSurface = areasSurfaceArea( area )
    GAMEMODE.navmeshTotalSurfaceArea = GAMEMODE.navmeshTotalSurfaceArea + areasSurface

    local underSky, hitPos, skyTraceResult = GAMEMODE:IsUnderSky( areasCenter + centerOffset )
    if underSky then
        if not GAMEMODE.isSkyOnMap then
            GAMEMODE.isSkyOnMap = true
            SetGlobalBool( "glee_isSkyOnMap", true )

        end
        GAMEMODE.navmeshUnderSkySurfaceArea = GAMEMODE.navmeshUnderSkySurfaceArea + areasSurface
        GAMEMODE:RegisterFlagStatus( area, flagsEnums.UNDER_SKY )

    else
        -- Fraction * IsUnderSky_Distance gives clearance without a laggy Distance() call;
        -- ceiling flags only apply indoors; open-sky clearance is effectively infinite so we skip it
        local clearance = skyTraceResult.Fraction * GAMEMODE.IsUnderSky_Distance
        if clearance < ceilingLowThreshold then
            GAMEMODE:RegisterFlagStatus( area, flagsEnums.LOW_CEILING )

        elseif clearance > ceilingHighThreshold then
            GAMEMODE:RegisterFlagStatus( area, flagsEnums.HIGH_CEILING )

        end
    end

    -- highestSkyZ tracks the skybox "lid" height, used for signal attenuation relative to the sky
    -- highestAreaZ tracks the highest walkable point, used for locale/peak detection
    -- they're different concepts even though both relate to "high up on the map"
    local currHitZ = hitPos.z
    if currHitZ > GAMEMODE.highestSkyZ then
        GAMEMODE.highestSkyZ = currHitZ

    end

    local currAreaZ = areasCenter.z
    if currAreaZ > GAMEMODE.highestAreaZ then
        GAMEMODE.highestAreaZ = currAreaZ

    end
    if currAreaZ < GAMEMODE.lowestAreaZ then
        GAMEMODE.lowestAreaZ = currAreaZ

    end

    local flat = areaIsFlat( area )

    if flat then
        GAMEMODE:RegisterFlagStatus( area, flagsEnums.FLAT )

    end

    if not util.IsInWorld( areasCenter ) then return end

    local adjacents = area:GetAdjacentAreas()

    if #adjacents <= 0 then return end

    if area:IsUnderwater() and not GAMEMODE.waterBodySize[area] then
        local totalSurfaceArea = 0
        local group = {}
        local checked = { [area] = true }
        local open = { area }
        while #open > 0 do
            local cur = table.remove( open )
            group[#group + 1] = cur
            totalSurfaceArea = totalSurfaceArea + areasSurfaceArea( cur )

            local cursAdjacent = cur:GetAdjacentAreas()

            for _, adj in ipairs( cursAdjacent ) do
                if not adj:IsUnderwater() then continue end
                if checked[adj] then continue end
                open[#open + 1] = adj
                checked[adj] = true

            end
        end

        local waterBodySizes = GAMEMODE.waterBodySize
        for _, groupArea in ipairs( group ) do
            waterBodySizes[groupArea] = totalSurfaceArea

        end
    end

    local areaSmallestAxis = math.min( area:GetSizeX(), area:GetSizeY() )
    if underSky and areaSmallestAxis >= 350 and flat then
        local isAReallyLongDirection
        -- seed start angle from area ID so results are stable across sessions
        local startAngle = math.rad( area:GetID() )
        runwayDir.x = math.cos( startAngle )
        runwayDir.y = math.sin( startAngle )
        runwayDir.z = 0

        runwayTraceStart.x = areasCenter.x + centerOffset.x
        runwayTraceStart.y = areasCenter.y + centerOffset.y
        runwayTraceStart.z = areasCenter.z + centerOffset.z

        local trResult = {}
        local trDat = {
            start = runwayTraceStart,
            endpos = runwayTraceEnd,
            mask = MASK_NPCWORLDSTATIC,
            output = trResult,
        }

        for _ = 1, 16 do -- check every 22.5 degrees around the area
            runwayTraceEnd.x = runwayTraceStart.x + runwayDir.x * runwayLength
            runwayTraceEnd.y = runwayTraceStart.y + runwayDir.y * runwayLength
            runwayTraceEnd.z = runwayTraceStart.z

            util.TraceLine( trDat )
            if not trResult.Hit then
                isAReallyLongDirection = true
                break

            end

            -- rotate dir by 22.5 degrees in-place; no new Vector objects
            local nx = runwayDir.x * runwayDirStepCos - runwayDir.y * runwayDirStepSin
            runwayDir.y = runwayDir.x * runwayDirStepSin + runwayDir.y * runwayDirStepCos
            runwayDir.x = nx

        end
        if isAReallyLongDirection then
            GAMEMODE:RegisterFlagStatus( area, flagsEnums.LOCALE_RUNWAY )

        end
    end
end )

hook.Add( "glee_navmesh_postvisit_start", "glee_set_dreg_cutoff", function()
    local zRange = GAMEMODE.highestAreaZ - GAMEMODE.lowestAreaZ
    local tenPercentOfHeight = zRange * 0.1

    -- dreg cutoff for LOCALE_DREG
    GAMEMODE.dregCutoff = GAMEMODE.lowestAreaZ + tenPercentOfHeight

    -- peak cutoff for LOCALE_PEAK
    GAMEMODE.PeakCutoff = GAMEMODE.highestAreaZ - tenPercentOfHeight

end )

-- floods out from startArea through connected UNDER_SKY areas, returns the 2d box around them
local function underSkyGroupSquare( startArea, grouped )
    local startCenter = startArea:GetCenter()
    local square = { minX = startCenter.x, minY = startCenter.y, maxX = startCenter.x, maxY = startCenter.y }

    grouped[startArea] = true
    local open = { startArea }
    while #open > 0 do
        local cur = table.remove( open )
        local curCenter = cur:GetCenter()
        local halfX = cur:GetSizeX() / 2
        local halfY = cur:GetSizeY() / 2

        square.minX = math.min( square.minX, curCenter.x - halfX )
        square.minY = math.min( square.minY, curCenter.y - halfY )
        square.maxX = math.max( square.maxX, curCenter.x + halfX )
        square.maxY = math.max( square.maxY, curCenter.y + halfY )

        for _, adj in ipairs( cur:GetAdjacentAreas() ) do
            if grouped[adj] then continue end
            if not GAMEMODE:HasAnyExtraFlag( adj, flagsEnums.UNDER_SKY ) then continue end
            grouped[adj] = true
            open[#open + 1] = adj

        end
    end

    return square

end

-- operate over all under sky areas, build simple squares for each one
-- needs every area's UNDER_SKY known, so it can't flood during the visit
hook.Add( "glee_navmesh_postvisit_start", "glee_detect_skygroups", function()
    local squares = GAMEMODE.underSkySquares
    local grouped = {}

    for _, area in ipairs( GAMEMODE:GetAreasWithEFlags( flagsEnums.UNDER_SKY ) ) do
        if grouped[area] then continue end
        squares[#squares + 1] = underSkyGroupSquare( area, grouped )

    end
end )

local function isInUnderSkySquare( pos )
    for _, square in ipairs( GAMEMODE.underSkySquares ) do
        if pos.x >= square.minX and pos.x <= square.maxX and pos.y >= square.minY and pos.y <= square.maxY then
            return true

        end
    end

    return false

end

hook.Add( "glee_navmesh_postvisit", "glee_precache_extraflags", function( area )
    local areasCenter = area:GetCenter()
    local currAreaZ = areasCenter.z

    -- LOCALE_DREG: deepest parts of the map
    if currAreaZ <= GAMEMODE.dregCutoff then
        GAMEMODE:RegisterFlagStatus( area, flagsEnums.LOCALE_DREG )

    end

    if not GAMEMODE:HasAnyExtraFlag( area, flagsEnums.UNDER_SKY ) then
        local areasSurface = areasSurfaceArea( area )
        if isInUnderSkySquare( areasCenter ) then
            GAMEMODE.navmeshDeepUnderSkySurfaceArea = GAMEMODE.navmeshDeepUnderSkySurfaceArea + areasSurface
            GAMEMODE:RegisterFlagStatus( area, flagsEnums.LOCALE_DEEP_UNDERSKY )

        else
            GAMEMODE.navmeshDeepUnderNoSkySurfaceArea = GAMEMODE.navmeshDeepUnderNoSkySurfaceArea + areasSurface
            GAMEMODE:RegisterFlagStatus( area, flagsEnums.LOCALE_DEEP_UNDERNOSKY )

        end
    end

    local adjacents = area:GetAdjacentAreas()

    -- LOCALE_PEAK: highest parts of the map that are also higher than all their neighbors
    if currAreaZ >= GAMEMODE.PeakCutoff then
        local isHigherThanAllNeighbors = true

        for _, neighbor in ipairs( adjacents ) do
            if neighbor:GetCenter().z > currAreaZ then
                isHigherThanAllNeighbors = false
                break

            end
        end

        if isHigherThanAllNeighbors then
            GAMEMODE:RegisterFlagStatus( area, flagsEnums.LOCALE_PEAK )

        end
    end

    if #adjacents > 0 and area:IsUnderwater() then
        local waterBodySize = GAMEMODE.waterBodySize[area]
        if waterBodySize then
            local beach = waterBodySize > smallLakeSurfaceArea and GAMEMODE:HasAnyExtraFlag( area, flagsEnums.UNDER_SKY )
            local enum = beach and flagsEnums.LOCALE_BEACH or flagsEnums.LOCALE_DAMP
            for _, neighbor in ipairs( adjacents ) do
                if neighbor:IsUnderwater() then continue end
                if area:ComputeAdjacentConnectionHeightChange( neighbor ) > 36 then continue end
                GAMEMODE:RegisterFlagStatus( neighbor, enum )

            end
        end
    end
end )