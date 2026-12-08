
local CurTime = CurTime
local IsValid = IsValid
local IsTableOfEntitiesValid = IsTableOfEntitiesValid
local table_insert = table.insert
local ipairs = ipairs
local pairs = pairs

local GAMEMODE = GAMEMODE or GM

local vec_down = Vector( 0, 0, -1 )

local function justSpawnTheDamnEnt( class, tr )
    local sentTbl = scripted_ents.GetStored( class )
    local SpawnFunction = scripted_ents.GetMember( class, "SpawnFunction" )
    local entitySpawned
    local data = GAMEMODE.genericSpawnTables[class]

    if sentTbl and SpawnFunction and not ( data and data.preSpawnedFunc ) then
        -- you want a player, base_entity? fine.
        local fauxSpawner = GAMEMODE:anAlivePlayer()
        if not IsValid( fauxSpawner ) then return end
        entitySpawned = SpawnFunction( sentTbl, fauxSpawner, tr, class )

    else
        entitySpawned = ents.Create( class )
        entitySpawned:SetPos( tr.HitPos )

        if data and data.preSpawnedFunc then
            data.preSpawnedFunc( entitySpawned )

        end

        if not ( data and data.dontSpawn ) then
            entitySpawned:Spawn()
            entitySpawned:Activate()
            entitySpawned:DropToFloor()

        end
    end
    if data and data.postSpawnedFunc then
        data.postSpawnedFunc( entitySpawned )

    end
    return entitySpawned

end

GAMEMODE.genericSpawnTables             = GAMEMODE.genericSpawnTables or {}
GAMEMODE.genericSpawnCurrentlySpawning  = GAMEMODE.genericSpawnCurrentlySpawning or {}
GAMEMODE.genericSpawnCreated            = GAMEMODE.genericSpawnCreated or {}
local currentlySpawning = GAMEMODE.genericSpawnCurrentlySpawning
local created = GAMEMODE.genericSpawnCreated

local function onJobSuccced( spawned, className )
    --print( spawned, "AAAAAAAAAAAA" )
    local oldSpawning = currentlySpawning[className] or 0
    currentlySpawning[className] = math.max( oldSpawning + -1, 0 )
    local spawnedOfClass = created[className] or {}
    table_insert( spawnedOfClass, spawned )

    local data = GAMEMODE.genericSpawnTables[className]
    if data and data.minSpawnInterval then
        data.nextSpawnTime = CurTime() + GAMEMODE:ScaledGenericSpawnerRate( data.minSpawnInterval )

    end
end
local function onJobBail( className )
    local old = currentlySpawning[className]
    if not old then return end -- !!!!!!!!!!!!!!!!!!
    currentlySpawning[className] = old + -1

end
local function onJobInvalid( className )
    local old = currentlySpawning[className]
    GAMEMODE.genericSpawnTables[className] = nil
    if not old then return end -- !!!!!!!!!!!!!!!!!!
    currentlySpawning[className] = old + -1

end

local function addJob( curr )
    local className = curr.className
    local minAreaSize = curr.minAreaSize

    if GAMEMODE:RoundState() ~= GAMEMODE.ROUND_ACTIVE then
        onJobBail( className )
        return false

    end

    local livePly = GAMEMODE:anAlivePlayer()
    if not IsValid( livePly ) then
        onJobBail( className )
        return false

    end

    local offsetFromGround = Vector( 0, 0, minAreaSize / 2 )
    local hull = Vector( minAreaSize, minAreaSize, minAreaSize * 0.75 ) / 4

    local theTrace = {
        mins = -hull,
        maxs = hull,
        mask = MASK_SOLID,
    }

    local genericJob = {}
    genericJob.jobsName = "auto_spawn.. " .. className
    genericJob.posFindingOrigin = livePly:GetPos()
    genericJob.spawnRadius = curr.radius
    genericJob.onFailed = function() onJobBail( className ) end
    genericJob.extraFlagsWhitelist = curr.extraFlagsWhitelist
    genericJob.extraFlagsBlacklist = curr.extraFlagsBlacklist
    genericJob.attributeWhitelist = curr.attributeWhitelist
    genericJob.attributeBlacklist = curr.attributeBlacklist

    genericJob.originIsDefinitive = false
    genericJob.sortForNearest = false
    genericJob.areaFilteringFunction = function( currJob, area )
        if area:IsBlocked() then return end
        if area:IsUnderwater() then return end

        -- cant fit the trace
        if area:GetSizeX() < minAreaSize then return end
        if area:GetSizeY() < minAreaSize then return end

        -- dont place in occupied areas
        local start = currJob:posDerivingFunc( area )[1]
        theTrace.start = start
        theTrace.endpos = start

        local trResult = util.TraceHull( theTrace )

        if trResult.Hit or trResult.StartSolid then return end

        return true

    end
    genericJob.hideFromPlayers = true
    genericJob.posDerivingFunc = function( _, area )
        local points = { area:GetCenter() + offsetFromGround }
        return points

    end
    genericJob.maxPositionsForScoring = 400
    genericJob.posScoringBudget = 1000
    genericJob.posScoringFunction = function( _, toCheckPos, budget )
        -- get nook score, the more nooked the point is, the bigger the score.
        -- makes it prefer to spawn indoors 
        local nookScore = terminator_Extras.GetNookScore( toCheckPos )

        -- too close to players!
        local nearest, distSqr = GAMEMODE:nearestAlivePlayer( toCheckPos )
        local tooClose = 750 + genericJob.spawnRadius / math.Rand( 4, 6 )

        if nearest and distSqr < tooClose^2 then
            nookScore = nookScore / 2

        end

        if nookScore >= 3 then
            entsNearby = ents.FindInSphere( toCheckPos, minAreaSize / 2 )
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

        budget = budget + - 1
        return nookScore

    end
    genericJob.onPosFoundFunction = function( _, bestPosition )
        -- check again
        theTrace.start = bestPosition
        theTrace.endpos = bestPosition

        local trResult = util.TraceHull( theTrace )

        if trResult.Hit or trResult.StartSolid then
            return false

        end

        local downOffs = ( minAreaSize * 1.25 )
        local quickTrace = util.QuickTrace( bestPosition, vec_down * downOffs )
        if not quickTrace.HitWorld then
            return false

        end

        local spawned = justSpawnTheDamnEnt( className, quickTrace )

        if not IsValid( spawned ) then
            onJobInvalid( className )
            permaPrint( "procedural class spawning job \"" .. className ..  "\" failed, ent didnt spawn." )
            return false

        end

        --debugoverlay.Cross( bestPosition, 100, 30, color_white, true )

        onJobSuccced( spawned, className )
        return true

    end

    GAMEMODE:addProceduralSpawnJob( genericJob )

end

local nextCheck = 0
local enabled = {}

hook.Add( "glee_sv_validgmthink_active", "glee_spawner_managegenericspawns", function()
    if nextCheck > CurTime() then return end
    nextCheck = CurTime() + GAMEMODE:ScaledGenericSpawnerRate( 5 ) -- check this every 5 seconds, slower/faster if the spawnset desires

    -- validate the spawned tables
    for className, entsSpawned in pairs( created ) do
        if IsTableOfEntitiesValid( entsSpawned ) then continue end
        local rebuiltTable = {}
        for _, currEnt in ipairs( entsSpawned ) do
            if IsValid( currEnt ) then
                table_insert( rebuiltTable, currEnt )

            end
        end
        created[className] = rebuiltTable

        local data = GAMEMODE.genericSpawnTables[className]
        if data and data.minIntervalAfterRemoval then
            local delayedUntil = CurTime() + GAMEMODE:ScaledGenericSpawnerRate( data.minIntervalAfterRemoval )
            data.nextSpawnTime = math.max( data.nextSpawnTime or 0, delayedUntil )

        end
    end

    for className, curr in pairs( GAMEMODE.genericSpawnTables ) do
        -- setup
        if not currentlySpawning[className] then
            currentlySpawning[className] = 0
            created[className] = {}

        end
        -- handle random enabling/disabling
        local isEnabled = enabled[className]
        if isEnabled == nil then
            isEnabled = math.Rand( 0, 100 ) < curr.chance
            enabled[className] = isEnabled

        end
        if isEnabled == false then continue end

        local maxCount = curr.maxCount
        local count
        if #curr.countClasses > 1 then
            count = 0
            for _, countClass in ipairs( curr.countClasses ) do
                count = count + #ents.FindByClass( countClass )

            end
        else
            count = created[className] and #created[className] + currentlySpawning[className] or 0

        end
        --print( count, maxCount, "AAAAAAAAAAAA" )
        if count >= maxCount then continue end
        if curr.nextSpawnTime and curr.nextSpawnTime > CurTime() then continue end

        --print( "ADDED", className )
        addJob( curr )
        currentlySpawning[className] = currentlySpawning[className] + 1

    end
end )

local function cleanup()
    enabled = nil
    enabled = {}
    created = nil
    created = {}
    currentlySpawning = nil
    currentlySpawning = {}

    for className, data in pairs( GAMEMODE.genericSpawnTables ) do
        if data.expireOnRoundEnd then
            GAMEMODE.genericSpawnTables[className] = nil

        end
    end
end


hook.Add( "huntersglee_round_into_limbo", "glee_resetgenericspawnchances", function()
    cleanup()

end )

hook.Add( "PreCleanupMap", "glee_resetgenericspawnchances", function()
    cleanup()

end )

function GM:IsGenericSpawning( className )
    local spawnTables = GAMEMODE.genericSpawnTables
    if not spawnTables then return false end

    return spawnTables[className] ~= nil

end


-- THE GENERIC SPAWNER IN QUESTION

-- call this func once and the gamemode will maintain X count of ents on the map
-- just run the function with a class, and itll spawn it somewhere big enough for minAreaSize
-- chance is per round chance for it to start being spawned
-- if you want to do something cooler with custom spawnpos weights, see the beartrap, crate, skull spawner for functioning examples

-- eg.... 
-- you would put this at the very end of your shiny 'lua/entities/sent_ball.lua'
--[[

-- only enable if gamemode is GLEE
local GAMEMODE = GAMEMODE or GM
if not GAMEMODE.RandomlySpawnEntTbl then return end

GAMEMODE:RandomlySpawnEntTbl( "sent_ball", {

    -- keep 5 sent_balls spawned in the map
    maxCount = 5,

    -- only enabled in x % of rounds
    chance = 10,

    -- won't spawn in areas thinner/smaller than this
    minAreaSize = 25,

    -- optional, min time between spawns
    -- minSpawnInterval = 30, -- nil by default

    -- optional, min time between one of these being removed and the next spawn
    -- minIntervalAfterRemoval = 60, -- nil by default

    -- optional, radius from players to spawn within
    -- radius = 5000, -- defaults to 5000

    -- optional
    -- called on ent BEFORE it's spawned, also blocks this spawn from trying to find a "SpawnFunction" on the sent's ENT table
    -- preSpawnedFunc = function( spawned )
        --print( "you will soon be unable to escape the", spawned )
    -- end,

    -- optional
    -- called on ent after it's spawned
    -- postSpawnedFunc = function( spawned )
        --print( "you cannot escape the", spawned )
    -- end,

    -- optional
    -- if true, spawner will delete itself on round end 
    -- expireOnRoundEnd = true,

    -- optional
    -- only spawn in navareas with any of these custom flags, full list in navmesh/sv_navmeshcategorizer.lua
    -- extraFlagsWhitelist/extraFlagsBlacklist

    -- optional
    -- NAV_MESH attribute filtering, for all the default attributes like NAV_MESH_AVOID
    -- attributeWhitelist/attributeBlacklist

    -- optional
    -- if set, this class will also be checked for count of ents on map
    -- secondCountClass

} )

--]]

-- USE THIS ONE
function GM:RandomlySpawnEntTbl( className, data )
    local spawnTables = GAMEMODE.genericSpawnTables
    if not spawnTables then
        spawnTables = {}
        GAMEMODE.genericSpawnTables = spawnTables

    end

    if not className then error( "RandomlySpawnEntTbl: missing className" ) end
    if data.className then error( "RandomlySpawnEntTbl: .className should not be in .data" ) end
    if not data.chance then error( "RandomlySpawnEntTbl: missing chance for " .. className ) end
    if not data.maxCount then error( "RandomlySpawnEntTbl: missing maxCount for " .. className ) end

    data.className = className
    -- default these ones
    data.minAreaSize = data.minAreaSize or 25
    data.radius = data.radius or 5000

    local countClasses = data.countClasses
    if not countClasses then
        data.countClasses = { className }

    end

    spawnTables[className] = data

end
-- USE THE ABOVE ONE!


-- dont use this its here for backwards compat
function GM:RandomlySpawnEnt( className, maxCount, chance, minAreaSize, radius, preSpawnedFunc, postSpawnedFunc )
    local data = {
        chance = chance,
        maxCount = maxCount,
        minAreaSize = minAreaSize or 25,
        radius = radius or 5000,
        preSpawnedFunc = preSpawnedFunc,
        postSpawnedFunc = postSpawnedFunc,

    }

    GAMEMODE:RandomlySpawnEntTbl( className, data )

end