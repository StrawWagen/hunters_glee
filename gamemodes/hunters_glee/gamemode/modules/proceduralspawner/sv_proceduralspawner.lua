
local math_abs = math.abs

local sv_cheats = GetConVar( "sv_cheats" )

local function isCheats()
    return sv_cheats:GetBool()

end

-- job critically failed, developer messed up
local function spawnJobErr( name, reason )
    if not isCheats() then return end
    name = name or ""
    ErrorNoHaltWithStack( "GLEE PROCSPAWNER: " .. name .. reason )

end

-- job failed for intended reason, all is well
local function spawnJobInfo( name, reason )
    if not isCheats() then return end
    name = name or ""
    permaPrint( name .. " " .. reason )

end

local proceduralSpawnerJobs = {}
local currJobCoroutine
local currJobName

local defaultStepSize = 50 * 3
local defaultMinAreas = 60

local function alivePlayers()
    local out = {}
    for _, ply in ipairs( player.GetAll() ) do
        if ply:Health() > 0 then
            table.insert( out, ply )

        end
    end
    return out

end

local traceHitTooCloseDist = 200^2

local function aPlayerCanSeePos( toCheck, yield )
    local visible = nil

    for _, visPly in ipairs( alivePlayers() ) do
        if yield then coroutine.yield() end
        if not IsValid( visPly ) then continue end

        local firstChecksShootPos = visPly:GetShootPos()
        local vis, visTr = terminator_Extras.PosCanSeeComplex( toCheck, firstChecksShootPos, visPly )
        if vis then
            visible = true
            break

        end
        if visTr and visTr.HitPos:DistToSqr( firstChecksShootPos ) < traceHitTooCloseDist then
            visible = true
            break

        end
    end
    return visible

end

function GM:addProceduralSpawnJob( job )
    table.insert( proceduralSpawnerJobs, job )

end

local maxPerf = 0.0008

if game.IsDedicated() then
    maxPerf = 0.001

end

local currJob

--local nextPrint = 0

hook.Add( "glee_sv_validgmthink_not_over", "glee_proceduralspawner", function()

    --[[
    if nextPrint < CurTime() then
        nextPrint = CurTime() + 1
        local count = #proceduralSpawnerJobs
        --print( count )
        if count >= 1 then
            --print( proceduralSpawnerJobs[1].jobsName )

        end
    end
   ]]--

    -- tackle current job
    if currJobCoroutine then
        local startTime = SysTime()
        local good, result = nil, nil

        while math_abs( startTime - SysTime() ) < maxPerf do
            if coroutine.status( currJobCoroutine ) == "dead" then break end
            good, result = coroutine.resume( currJobCoroutine )

            if good == false then
                local stackAfter = debug.traceback( currJobCoroutine )
                result = result or "unknown error"
                ErrorNoHalt( "GLEE PROC SPAWNER ERROR (" .. tostring( currJobName ) .. "): " .. result .. "\n" .. stackAfter .. "\n" )
                currJobCoroutine = nil
                currJobName = nil
                table.remove( proceduralSpawnerJobs, 1 )
                break

            end
        end

        -- finished or errored
        if result == "done" or good == nil then
            currJobCoroutine = nil
            currJobName = nil
            table.remove( proceduralSpawnerJobs, 1 )

        end
        return

    end
    if #proceduralSpawnerJobs <= 0 then return end

    -- pull job from the table, only remove it if the job errors, or completes
    -- if job fails for an expected reason, we repeat it until it succeeds.
    currJob = proceduralSpawnerJobs[1]

    if not currJob then return end

    local jobsName = currJob.jobsName

    if not jobsName then spawnJobErr( jobsName, "No jobsName" ) return end

    -- commented out variables are optional, this is the "wiki" that explains what they're for. 

    if not currJob.posFindingOrigin then spawnJobErr( jobsName, "No posFindingOrigin" ) return end
    -- currJob.originIsDefinitive
    -- will the origin fall back to near a hunter, if it's "invalid"? fixed no crates spawning when players are like high up, on a navmesh island/rooftop 

    -- currJob.spawnRadius
    -- searching radius, smaller = faster spawning.

    -- currJob.sortForNearest
    -- sort for nearest areas to the finding origin? allowed crates spawning in groups.

    if currJob.attributeWhitelist and not isnumber( currJob.attributeWhitelist ) then spawnJobErr( jobsName, "attributeWhitelist is a bitflag" ) return end
    if currJob.attributeBlacklist and not isnumber( currJob.attributeBlacklist ) then spawnJobErr( jobsName, "attributeBlacklist is a bitflag" ) return end
    -- only spawn in areas with/without these NAV_ attributes

    if currJob.extraFlagsWhitelist and not isnumber( currJob.extraFlagsWhitelist ) then spawnJobErr( jobsName, "extraFlagsWhitelist is a bitflag" ) return end
    if currJob.extraFlagsBlacklist and not isnumber( currJob.extraFlagsBlacklist ) then spawnJobErr( jobsName, "extraFlagsBlacklist is a bitflag" ) return end
    -- only spawn in areas with/without any of these custom flags, for spawning only on beaches, runways, etc
    -- full list of flags in navmesh/sv_navmeshcategorizer.lua

    if not currJob.areaFilteringFunction then spawnJobErr( jobsName, "No areaFilteringFunction" ) return end
    -- filters areas, use this to discard like underwater areas, too small areas

    -- currJob.hideFromPlayers
    -- NEVER spawn in front of players? will discard entire job if the final pos can be seen by players.

    if not currJob.posDerivingFunc then spawnJobErr( jobsName, "No posDerivingFunc" ) return end
    -- gets points inside the area, needs to return a table. if your thing spawns in the center of areas, return table with getcenter, random? random points.

    if not currJob.maxPositionsForScoring then spawnJobErr( jobsName, "No maxPositionsForScoring" ) return end
    -- how many points to find for the scorer? stops checking entire navmesh just to spawn one damn crate.

    if not currJob.posScoringFunction then spawnJobErr( jobsName, "No posScoringFunction" ) return end
    -- ran on every position returned true on filtering func, pos with best returned score is chosen!

    if not currJob.posScoringBudget then spawnJobErr( jobsName, "No posScoringBudget" ) return end
    -- how much budget to give the scoring function?

    if not currJob.onPosFoundFunction then spawnJobErr( jobsName, "No onPosFoundFunction" ) return end
    -- final function, use to place like crates.

    -- ran when spawn job failed
    if not currJob.onFailed then currJob.onFailed = function() end end

    currJobCoroutine = coroutine.create( function()

        local function failRoutine()
            currJob:onFailed()
            coroutine.yield( "done" )

        end

        currJob.spawningOrigin = currJob.posFindingOrigin
        local hideFromPlayers = currJob.hideFromPlayers
        local overrideSpawnRadius = currJob.spawnRadius
        local spawnRadius

        -- spagheti
        if overrideSpawnRadius then
            spawnRadius = overrideSpawnRadius

        else
            spawnRadius = 4000

            if navmesh.GetNavAreaCount() > 4000 then
                spawnRadius = 8000

            end
            currJob.spawnRadius = spawnRadius

        end

        local fastAreaIsValid = terminator_Extras.fastAreaIsValid
        local navAreas
        local navAreasFoundAt
        local eFlagSpawning

        if currJob.extraFlagsWhitelist then
            local checkStartedAt = SysTime()
            local withFlag, withFlagFoundAt = GAMEMODE:GetAreasInOccupiedGroupWithAnyEFlags( currJob.extraFlagsWhitelist )
            navAreasFoundAt = withFlagFoundAt or checkStartedAt -- without a found time, the check below is a real IsValid
            if #withFlag > 0 then
                navAreas = {}
                local radiusSqr = spawnRadius^2
                for i, area in ipairs( withFlag ) do
                    if i % 10 == 0 then coroutine.yield() end
                    if not fastAreaIsValid( area, withFlagFoundAt ) then continue end
                    local areaCenter = area:GetCenter()
                    if areaCenter:DistToSqr( currJob.spawningOrigin ) > radiusSqr then continue end
                    table.insert( navAreas, area )

                end
                if #navAreas >= 1 then
                    eFlagSpawning = true

                end
            else
                spawnJobInfo( jobsName, "Spawn job bailed, no areas that match job's .extraFlagsWhitelist" )
                failRoutine()
                return

            end
        end

        if not navAreas or not next( navAreas ) then
            navAreasFoundAt = SysTime()
            navAreas = navmesh.Find( currJob.spawningOrigin, spawnRadius, defaultStepSize, defaultStepSize )

        end

        -- ok the spot we putting it is too small, maybe try placing next to a hunter?
        if not navAreas or ( hideFromPlayers and ( #navAreas < defaultMinAreas ) and not eFlagSpawning ) then
            -- the job doesnt want us to do this!
            -- bail so the queue isnt held up!
            if currJob.originIsDefinitive then failRoutine() spawnJobInfo( jobsName, "Spawn job bailed, definitive origin was too small/invald." ) return end

            local hunter = GAMEMODE:aRandomHunter()
            if not IsValid( hunter ) then failRoutine() spawnJobInfo( jobsName, "Spawn job bailed, no hunters for origin to fall back to." ) return end
            currJob.spawningOrigin = hunter:GetPos()

            navAreasFoundAt = SysTime()
            navAreas = navmesh.Find( currJob.spawningOrigin, spawnRadius, defaultStepSize, defaultStepSize )

        end

        -- dont spawn off navmesh or in really small isolated rooms/rooftops
        if not navAreas or ( hideFromPlayers and ( #navAreas < defaultMinAreas ) and not eFlagSpawning ) then failRoutine() spawnJobInfo( jobsName, "Spawn job bailed, origin was too small/invalid." ) return end

        local areaDistances = {}
        for _, area in ipairs( navAreas ) do
            areaDistances[area] = area:GetCenter():DistToSqr( currJob.spawningOrigin )

        end

        local sortForNearest = currJob.sortForNearest
        -- check areas close/far from the point first
        table.sort( navAreas, function( a, b )
            if sortForNearest == true then
                return areaDistances[a] < areaDistances[b]

            else
                return areaDistances[a] > areaDistances[b]

            end
        end )

        local goodPositions = {}

        local filteringFunc = currJob.areaFilteringFunction
        local posDerivingFunc = currJob.posDerivingFunc
        local maxPoints = currJob.maxPositionsForScoring

        for _, area in ipairs( navAreas ) do
            coroutine.yield()
            if not fastAreaIsValid( area, navAreasFoundAt ) then continue end
            if currJob.attributeWhitelist and not area:HasAttributes( currJob.attributeWhitelist ) then continue end
            if currJob.attributeBlacklist and area:HasAttributes( currJob.attributeBlacklist ) then continue end

            if currJob.extraFlagsWhitelist and not GAMEMODE:HasAnyExtraFlag( area, currJob.extraFlagsWhitelist ) then continue end
            if currJob.extraFlagsBlacklist and GAMEMODE:HasAnyExtraFlag( area, currJob.extraFlagsBlacklist ) then continue end

            if filteringFunc( currJob, area ) then
                local toCheck = posDerivingFunc( currJob, area )
                if not toCheck then continue end
                for _, checkPos in pairs( toCheck ) do
                    if not checkPos then continue end

                    if not util.IsInWorld( checkPos ) then continue end
                    if hideFromPlayers and aPlayerCanSeePos( checkPos, true ) then continue end

                    table.insert( goodPositions, checkPos )

                    if #goodPositions > maxPoints then break end

                end
                if #goodPositions > maxPoints then break end

            end
        end

        if #goodPositions <= 0 then failRoutine() spawnJobInfo( jobsName, "Spawn job bailed, found no positions to score." ) return end

        local scoringFunc = currJob.posScoringFunction
        local budget = currJob.posScoringBudget
        local scoredPositions = {}

        for _, toCheckPos in ipairs( goodPositions ) do
            coroutine.yield()
            local score = scoringFunc( currJob, toCheckPos, budget )
            if score then
                scoredPositions[math.Round( score, 2 )] = toCheckPos

            end
        end

        local bestPositionKey = table.maxn( scoredPositions )
        local bestPosition = scoredPositions[bestPositionKey]

        if not bestPosition then failRoutine() spawnJobInfo( jobsName, "Spawn job bailed, found no best position." ) return end

        if hideFromPlayers and aPlayerCanSeePos( bestPosition, false ) then failRoutine() spawnJobInfo( jobsName, "Spawn job bailed, best pos found was visible to a player." ) return end

        local foundFunc = currJob.onPosFoundFunction
        local allGood = foundFunc( currJob, bestPosition )
        if allGood == nil then failRoutine() spawnJobErr( jobsName, "onPosFoundFunction NEEDS to return TRUE or FALSE to complete job." ) return end

        if allGood ~= true then failRoutine() spawnJobInfo( jobsName, "onPosFoundFunction returned false" ) return end
        --debugoverlay.Cross( bestPosition, 100, 100, color_white, true )
        spawnJobInfo( jobsName, "Spawn job success!" )
        coroutine.yield( "done" )

    end )

    currJobName = jobsName

end )

hook.Add( "huntersglee_round_into_limbo", "glee_cleanupproceduralspawner_jobs", function()
    table.Empty( proceduralSpawnerJobs )

end )

hook.Add( "PreCleanupMap", "glee_cleanupproceduralspawner_jobs", function()
    table.Empty( proceduralSpawnerJobs )

end )


concommand.Add( "glee_test_printactivespawnjobs", function()
    permaPrint( "Active spawn jobs:" )
    for i, job in ipairs( proceduralSpawnerJobs ) do
        permaPrint( i .. ": " .. job.jobsName )

    end
end, nil, "Prints active procedural spawn job names to console.", FCVAR_CHEAT )
