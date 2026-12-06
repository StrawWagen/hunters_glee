
-- flags big covered areas behind big doors as GARAGE_NEAR, so vehicles have somewhere to be parked
-- `glee_test_highlightallareaswithflag 2048` shows what it found

local GAMEMODE = GAMEMODE or GM

local flagsEnums = GAMEMODE.NavEFlags

local debugVisuals = false -- flip to true to see why each door was kept or dropped
local debugDuration = 60

local debugColors = {
    garage = Color( 0, 255, 0 ),
    internal = Color( 255, 0, 0 ), -- flood never touched sky
    noNav = Color( 255, 255, 0 ), -- no navarea close enough to the door
    noSequence = Color( 255, 0, 255 ), -- prop_dynamic that can't open

}

local doorSeedRadius = 256 -- how far a door can be from a navarea and still seed from it

-- the box navareas next to the door are searched in
local function doorSearchBox( door )
    local boxMins, boxMaxs = door:WorldSpaceAABB()
    local padding = Vector( doorSeedRadius, doorSeedRadius, doorSeedRadius )
    return boxMins - padding, boxMaxs + padding

end

local vecZero = Vector( 0, 0, 0 )

-- door box and label in the outcome's color, search box in a lighter one
local function debugDoor( door, outcome, label )
    if not debugVisuals then return end

    local color = debugColors[outcome]
    debugoverlay.BoxAngles( door:GetPos(), door:OBBMins(), door:OBBMaxs(), door:GetAngles(), debugDuration, color )
    debugoverlay.Text( door:WorldSpaceCenter(), label, debugDuration )

    local searchMins, searchMaxs = doorSearchBox( door )
    local searchColor = Color( color.r, color.g, color.b, 15 )
    debugoverlay.Box( vecZero, searchMins, searchMaxs, debugDuration, searchColor )

end

-- cross on every garage area, line back to the door
local function debugGarageAreas( door, doorArea, garageAreas )
    if not debugVisuals then return end

    local color = debugColors.garage
    debugoverlay.Line( door:WorldSpaceCenter(), doorArea:GetCenter(), debugDuration, color, true )

    for _, area in ipairs( garageAreas ) do
        debugoverlay.Cross( area:GetCenter(), 15, debugDuration, color, true )

    end
end

local doorMinWidth = 96
local doorMinHeight = 80
local doorMaxThicknessRatio = 0.25 -- thickness / width, tells a door slab from a crate
local floodMaxDist = 1500 -- areas further than this from the door aren't part of the garage
local minAreaSize = 100 -- smaller than this can't park a car, stairs and connectors fall out here
local maxStepdown = 0.25 -- a neighbor under this share of an area's size is a hallway or a doorway out of the garage

local doorClasses = {
    ["func_door"] = true,
    ["func_door_rotating"] = true,
    ["func_movelinear"] = true,
    ["func_lookdoor"] = true,
    ["prop_door_rotating"] = true,
    ["func_brush"] = true, -- mappers move these with logic, so they also need a name for that logic to find them by
    ["prop_dynamic"] = true, -- most garage doors are these, so they also need to have an open sequence

}

local function hasOpenSequence( ent )
    for _, name in ipairs( ent:GetSequenceList() or {} ) do
        if string.find( string.lower( name ), "open", 1, true ) then return true end

    end
    return false

end

-- big, thin, and standing up
local function isGarageSizedDoor( ent )
    local mins = ent:OBBMins()
    local maxs = ent:OBBMaxs()
    local extents = { maxs.x - mins.x, maxs.y - mins.y, maxs.z - mins.z }
    local worldAxes = { ent:GetForward(), ent:GetRight(), ent:GetUp() }

    local thinIndex = 1
    for i = 2, 3 do
        if extents[i] < extents[thinIndex] then
            thinIndex = i

        end
    end

    -- thin side points up or down, it's a platform or a hatch
    if math.abs( worldAxes[thinIndex].z ) > 0.5 then return false end

    local width
    local height
    for i = 1, 3 do
        if i == thinIndex then continue end

        if math.abs( worldAxes[i].z ) > 0.5 then
            height = extents[i]

        else
            width = extents[i]

        end
    end
    if not width or not height then return false end -- tilted door, not a door we're after

    if width < doorMinWidth then return false end
    if height < doorMinHeight then return false end
    if extents[thinIndex] > width * doorMaxThicknessRatio then return false end

    return true

end

-- the area with the smallest gap between it and the door's surface
local function findAreaNextToDoor( door )
    -- not navmesh.Find, it walks out from the area nearest the door's center, which is up in the air
    local searchMins, searchMaxs = doorSearchBox( door )

    local bestArea
    local bestDist = doorSeedRadius

    for _, area in ipairs( navmesh.FindInBox( searchMins, searchMaxs ) ) do
        local doorPoint = door:NearestPoint( area:GetCenter() )
        local areaPoint = area:GetClosestPointOnArea( doorPoint )
        doorPoint = door:NearestPoint( areaPoint ) -- tighten, the first doorPoint was picked against the center

        local dist = doorPoint:Distance( areaPoint )
        if dist <= bestDist then
            bestDist = dist
            bestArea = area

        end
    end

    return bestArea

end

local function areaSize( area )
    return area:GetSizeX() * area:GetSizeY()

end

-- floods out from the door's area and its neighbors, returns the garage areas
-- under sky areas, small areas, and big stepdowns in size are edges, the flood doesn't go past them
-- if the flood never touched sky it's an internal door, returns nil
local function floodGarage( door, doorArea )
    local doorPos = door:WorldSpaceCenter()
    local maxDistSqr = floodMaxDist^2

    local queued = { [doorArea] = true }
    local open = { doorArea }
    for _, adj in ipairs( doorArea:GetAdjacentAreas() ) do
        if queued[adj] then continue end
        queued[adj] = true
        open[#open + 1] = adj

    end

    local garageAreas = {}
    local skyFound = false

    local nextOpen = 1
    while open[nextOpen] do
        local area = open[nextOpen]
        nextOpen = nextOpen + 1

        if GAMEMODE:HasAnyExtraFlag( area, flagsEnums.UNDER_SKY ) then
            skyFound = true
            continue

        end
        if math.min( area:GetSizeX(), area:GetSizeY() ) < minAreaSize then continue end
        if area:GetCenter():DistToSqr( doorPos ) > maxDistSqr then continue end

        garageAreas[#garageAreas + 1] = area

        local stepdownSize = areaSize( area ) * maxStepdown
        for _, adj in ipairs( area:GetAdjacentAreas() ) do
            if queued[adj] then continue end
            -- sky still counts, a small patch of it is still the outside
            local isSky = GAMEMODE:HasAnyExtraFlag( adj, flagsEnums.UNDER_SKY )
            if not isSky and areaSize( adj ) < stepdownSize then continue end -- not queued, a neighbor its own size can still reach it
            queued[adj] = true
            open[#open + 1] = adj

        end
    end

    if not skyFound then return end

    return garageAreas

end

-- sky flags need to be on every area first
-- runs inside GAMEMODE:DoGreedyPatch's coroutine, see navmesh/sv_navpatcher
-- doors sharing a garage each flood it, each flood only reaches floodMaxDist from its own door
hook.Add( "glee_navmesh_finishvisiting", "glee_find_garages", function()
    local doorsFound = 0
    local areasFlagged = 0

    for _, door in ipairs( ents.GetAll() ) do
        if not doorClasses[door:GetClass()] then continue end
        if not isGarageSizedDoor( door ) then continue end

        if door:GetClass() == "func_brush" and door:GetName() == "" then continue end

        if door:GetClass() == "prop_dynamic" and not hasOpenSequence( door ) then
            debugDoor( door, "noSequence", "no open sequence" )
            continue

        end

        coroutine.yield() -- each door's search and flood is the heavy part
        if not IsValid( door ) then continue end -- removed while we were yielded, an error here kills the whole patch

        local doorArea = findAreaNextToDoor( door )
        if not doorArea then
            debugDoor( door, "noNav", "no navarea within " .. doorSeedRadius )
            continue

        end

        local garageAreas = floodGarage( door, doorArea )
        if not garageAreas then
            debugDoor( door, "internal", "never touched sky, internal door" )
            continue

        end

        debugDoor( door, "garage", "garage, " .. #garageAreas .. " areas" )
        debugGarageAreas( door, doorArea, garageAreas )

        doorsFound = doorsFound + 1

        for _, area in ipairs( garageAreas ) do
            if GAMEMODE:HasAnyExtraFlag( area, flagsEnums.GARAGE_NEAR ) then continue end
            areasFlagged = areasFlagged + 1
            GAMEMODE:RegisterFlagStatus( area, flagsEnums.GARAGE_NEAR )

        end
    end

    if doorsFound > 0 then
        permaPrint( "GLEE: found " .. doorsFound .. " garage doors, flagged " .. areasFlagged .. " garage areas" )

    end
end )
