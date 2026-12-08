
-- spawns glide vehicles around the map, in place of the jeep spawner
-- the map wants some vehicles, for its sky area and for its locales (see vehicleLocales)
-- each spawn picks a wanted vehicle that's missing, a class it allows, then a spot that class fits in
-- start reading at the glee_navpatcher_finish hook at the bottom

if not Glide then return end

local GAMEMODE = GAMEMODE or GM

local vec_up = Vector( 0, 0, 1 )

local cheats = GetConVar( "sv_cheats" )

local function debugPrint( ... )
    if not cheats:GetBool() then return end
    permaPrint( ... )

end


-- the vehicle classes we can spawn

local glideClasses = {}
local glideVehicleTypes = {}

local alwaysTooBig = {
    ["glide_gtav_blimp"] = true,
    ["glide_gtav_blimp2"] = true,
    ["glide_gtav_avenger"] = true,

}

local function collect()
    terminator_Extras.collected = true

    local function Validate( t )
        if type( t ) ~= "table" then return false end
        if type( t.ClassName ) ~= "string" then return false end
        if type( t.GlideCategory ) ~= "string" then return false end

        return true
    end

    local i = 0

    for _, data in pairs( scripted_ents.GetList() ) do
        local t = data.t

        if Validate( t ) and t.GlideCategory and not alwaysTooBig[t.ClassName] then
            i = i + 1
            glideClasses[i] = t.ClassName
            glideVehicleTypes[t.ClassName] = scripted_ents.GetMember( t.ClassName, "VehicleType" ) -- VehicleType is on glide_base_x ents

        end
    end

    permaPrint( "GLEE: found " .. #glideClasses .. " glide vehicles to spawn..." )

end

if terminator_Extras.collected then -- auto re fresh
    collect()

end

hook.Add( "InitPostEntity", "glee_collect_glide_vehicles", function()
    collect()

end )


-- where vehicles go, and how many

local vTypes = Glide.VEHICLE_TYPE
local eFlags = GAMEMODE.NavEFlags

-- where each type spawns when the sky wanted it, any one of the flags will do, nil spawns anywhere
local homeFlagsForVehicleTypes = {
    [vTypes.UNDEFINED] = nil,
    [vTypes.CAR] = eFlags.HIGH_CEILING,
    [vTypes.MOTORCYCLE] = nil,
    [vTypes.HELICOPTER] = eFlags.LOCALE_RUNWAY,
    [vTypes.PLANE] = eFlags.LOCALE_RUNWAY,
    [vTypes.TANK] = eFlags.HIGH_CEILING,
    [vTypes.BOAT] = eFlags.LOCALE_BEACH,

}

-- locales that want vehicles of their own, spawned only inside the locale, with only their types
local vehicleLocales = {
    { -- a boat to escape on
        name = "beach",
        flag = eFlags.LOCALE_BEACH,
        minAreas = 5,
        vehiclesWanted = 1,
        vehicleTypes = {
            [vTypes.BOAT] = true,
        },
    },
    { -- something parked in the garage
        name = "garage",
        flag = eFlags.GARAGE_NEAR,
        minAreas = 1,
        vehiclesWanted = 1,
        vehicleTypes = {
            [vTypes.CAR] = true,
            [vTypes.MOTORCYCLE] = true,
            [vTypes.TANK] = true,
        },
    },
}

local gm_goldencitySky = 531714625
local vehiclesPerGoldencity = 4
local bite = 1

local surfaceAreaPerVehicle = gm_goldencitySky / vehiclesPerGoldencity

-- every area of the locale had a vehicle near it last round, so there's nowhere new to put one
local function localeIsUsedUp( flag, placedLastRound )
    for _, area in ipairs( GAMEMODE:GetAreasWithEFlags( flag ) ) do
        if not placedLastRound[area] then return false end

    end
    return true

end

-- a share of the sky's wanted vehicles each round
-- the locales' always, unless last round used up every spot, then they sit this round out
local function activateWantedForRound( skyWanted, localeWanted, placedLastRound )
    for _, wanted in ipairs( localeWanted ) do
        wanted.active = not localeIsUsedUp( wanted.spawnFlags, placedLastRound )

    end

    local activeSky = math.ceil( math.Rand( 0.1, 1 ) * #skyWanted )
    for i, wanted in ipairs( skyWanted ) do
        wanted.active = i <= activeSky

    end
end

-- wanted this round, and not spawned or already destroyed
local function missingWantedVehicles( wantedVehicles )
    local missing = {}
    for _, wanted in ipairs( wantedVehicles ) do
        if not wanted.active then continue end
        if IsValid( wanted.vehicle ) then continue end
        missing[#missing + 1] = wanted

    end
    return missing

end

-- random class the wanted vehicle allows, and the flags it has to spawn on
local function pickClassFor( wanted, tooBigClasses )
    for _, class in RandomPairs( glideClasses ) do
        if tooBigClasses[class] then continue end

        local vType = glideVehicleTypes[class]
        if wanted.vehicleTypes and not wanted.vehicleTypes[vType] then continue end

        local spawnFlags = wanted.spawnFlags or homeFlagsForVehicleTypes[vType]
        if spawnFlags and not GAMEMODE:MapHasAnyEFlags( spawnFlags ) then continue end

        return class, spawnFlags

    end
end


-- does it fit

local defaultSize = { length = 150, height = 75 } -- until a class has spawned once and been measured
local tooLong = 1000 -- never spawn anything longer

local classSizes = {} -- [class] = { length, height }, measured on first spawn
local tooBigClasses = {}

local function measure( veh )
    local mins = veh:OBBMins()
    local maxs = veh:OBBMaxs()
    return {
        length = math.max( maxs.x - mins.x, maxs.y - mins.y ),
        height = maxs.z - mins.z,
    }
end

local floorLift = 8 -- so the floor and small bumps don't count

local clearTrace = { mask = MASK_SOLID }

-- the vehicle's longest side as a square, so it fits however it's turned
-- skips spots it'd technically fit in, that's fine
local function spotIsClear( groundPos, size, ignore )
    local half = size.length / 2
    clearTrace.start = groundPos
    clearTrace.endpos = groundPos
    clearTrace.mins = Vector( -half, -half, floorLift )
    clearTrace.maxs = Vector( half, half, size.height )
    clearTrace.filter = ignore

    local result = util.TraceHull( clearTrace )
    return not result.Hit and not result.StartSolid

end

local function areaFits( area, size )
    if math.min( area:GetSizeX(), area:GetSizeY() ) < size.length then return false end
    return spotIsClear( area:GetCenter(), size )

end


-- spawning

-- so they're in different spots than last round
local placedThisRound = {}
local placedLastRound = {}

local function markAreaUsed( pos )
    local placedArea = GAMEMODE:getNearestNav( pos, 500 )
    if not IsValid( placedArea ) then return end
    placedThisRound[placedArea] = true
    for _, area in ipairs( placedArea:GetAdjacentAreas() ) do
        placedThisRound[area] = true

    end
end

local function spawnWantedVehicle( wanted, class, groundPos )
    if IsValid( wanted.vehicle ) then return false end -- another job spawned it first
    if not wanted.active then return false end -- queued last round, this round doesn't want it

    local veh = ents.Create( class )
    if not IsValid( veh ) then return false end

    veh:SetPos( groundPos )
    veh:SetAngles( Angle( 0, math.random( 0, 360 ), 0 ) )
    veh:Spawn()

    local size = measure( veh )
    classSizes[class] = size

    if size.length > tooLong then
        tooBigClasses[class] = true
        SafeRemoveEntity( veh )
        debugPrint( "GLEE: glide vehicle " .. class .. " is too big (" .. size.length .. ")! never gonna spawn it" )
        return false

    end

    if not spotIsClear( groundPos, size, veh ) then -- first spawn of this class, it wasn't measured yet
        SafeRemoveEntity( veh )
        debugPrint( "GLEE: glide vehicle " .. class .. " (" .. size.length .. ") didn't fit" )
        return false

    end

    veh:SetPos( groundPos + vec_up * ( -veh:OBBMins().z + floorLift ) ) -- origin isn't always at the bottom
    veh:DropToFloor()

    wanted.vehicle = veh

    hook.Run( "glee_onspawned_glidevehicle", veh )

    markAreaUsed( groundPos )
    return true

end

local scoringOffset = vec_up * 32 -- nook scoring from the floor itself always sees a nook

local function addSpawnJob( wanted, livePly )
    local class, spawnFlags = pickClassFor( wanted, tooBigClasses )
    if not class then return end

    local size = classSizes[class] or defaultSize

    local vehicleJob = {}
    vehicleJob.jobsName = "glide_vehicle"

    vehicleJob.posFindingOrigin = livePly:GetPos()
    vehicleJob.spawnRadius = 16000
    vehicleJob.originIsDefinitive = false
    vehicleJob.sortForNearest = false
    vehicleJob.extraFlagsWhitelist = spawnFlags
    vehicleJob.hideFromPlayers = true
    vehicleJob.areaFilteringFunction = function( _, area )
        if placedThisRound[area] or placedLastRound[area] then return end
        if area:IsBlocked() then return end
        if area:IsUnderwater() then return end
        return areaFits( area, size )

    end
    vehicleJob.posDerivingFunc = function( _, area )
        return { area:GetCenter() + scoringOffset }

    end
    vehicleJob.maxPositionsForScoring = 200
    vehicleJob.posScoringBudget = 500
    vehicleJob.posScoringFunction = function( _, toCheckPos )
        -- get nook score, the more nooked the point is, the bigger the score.
        -- makes it prefer to spawn indoors
        local nookScore = terminator_Extras.GetNookScore( toCheckPos )

        -- too close to players!
        local nearest, distSqr = GAMEMODE:nearestAlivePlayer( toCheckPos )
        local tooClose = 750 + vehicleJob.spawnRadius / math.Rand( 4, 6 )

        if nearest and distSqr < tooClose^2 then
            nookScore = nookScore / 2

        end

        if nookScore >= 3 then
            local entsNearby = ents.FindInSphere( toCheckPos, size.length / 2 )
            local count = 0
            for _, ent in ipairs( entsNearby ) do
                if IsValid( ent ) and ent:IsSolid() and IsValid( ent:GetPhysicsObject() ) then
                    count = count + 1

                end
            end
            if count >= 1 then
                nookScore = 3 + -count

            end
        end

        return nookScore

    end
    vehicleJob.onPosFoundFunction = function( _, bestPosition )
        return spawnWantedVehicle( wanted, class, bestPosition - scoringOffset )

    end

    GAMEMODE:addProceduralSpawnJob( vehicleJob )

end


-- tying it together

hook.Add( "glee_blockjeepspawning", "glee_glide_blockjeeps", function() return true end )

hook.Add( "glee_navpatcher_finish", "glee_spawnaglideifwewant", function()
    if not GAMEMODE.isSkyOnMap then return end

    local wantedVehicles = {}

    -- the sky's take any type, each spawns where its type lives
    local skyWanted = {}
    local vehiclesFromSky = ( GAMEMODE.navmeshUnderSkySurfaceArea / surfaceAreaPerVehicle ) - bite
    if vehiclesFromSky >= 0.75 then -- only maps with lots of space under the sky
        for _ = 1, math.max( math.floor( vehiclesFromSky ), 1 ) do
            local wanted = {}
            skyWanted[#skyWanted + 1] = wanted
            wantedVehicles[#wantedVehicles + 1] = wanted

        end
    end

    local localeWanted = {}
    local localeNames = {}
    for _, locale in ipairs( vehicleLocales ) do
        if #GAMEMODE:GetAreasWithEFlags( locale.flag ) < locale.minAreas then continue end
        localeNames[#localeNames + 1] = locale.name

        for _ = 1, locale.vehiclesWanted do
            local wanted = { spawnFlags = locale.flag, vehicleTypes = locale.vehicleTypes }
            localeWanted[#localeWanted + 1] = wanted
            wantedVehicles[#wantedVehicles + 1] = wanted

        end
    end

    if #wantedVehicles <= 0 then return end

    activateWantedForRound( skyWanted, localeWanted, placedLastRound )

    hook.Add( "huntersglee_round_into_active", "glee_vehiclesthisroundcounter", function()
        placedLastRound = placedThisRound
        placedThisRound = {}
        activateWantedForRound( skyWanted, localeWanted, placedLastRound )

    end )

    local localesText = #localeNames > 0 and table.concat( localeNames, ", " ) or "none"
    permaPrint( "Map " .. game.GetMap() .. " wants " .. #skyWanted .. " glide vehicles for its sky area ( " .. math.Round( vehiclesFromSky, 2 ) .. " ), " .. #localeWanted .. " for its locales ( " .. localesText .. " )" )

    local nextVehicleSpawnCheck = 0

    hook.Add( "glee_sv_validgmthink_active", "glee_add_glide_vehicle_jobs", function()
        if nextVehicleSpawnCheck > CurTime() then return end

        local missing = missingWantedVehicles( wantedVehicles )
        if #missing <= 0 then
            nextVehicleSpawnCheck = CurTime() + GAMEMODE:ScaledGenericSpawnerRate( 45 )
            return

        end
        nextVehicleSpawnCheck = CurTime() + GAMEMODE:ScaledGenericSpawnerRate( 5 ) -- dont think too fast

        local livePly = GAMEMODE:anAlivePlayer()
        if not IsValid( livePly ) then return end

        addSpawnJob( missing[math.random( #missing )], livePly )
        nextVehicleSpawnCheck = CurTime() + GAMEMODE:ScaledGenericSpawnerRate( 30 )

    end )
end )
