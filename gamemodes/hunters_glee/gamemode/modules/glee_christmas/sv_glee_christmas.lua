-- Gleemas, snow, trees, presents and a radio, through December.
-- Snow gets likelier as the month goes, trees go up 10 days before Christmas.
-- A few presents turn up 5 days before, most arrive on the day, then fewer each day after.
-- Everything is worked out from the date on the server, clients only hear whether this map is snowing.
--
-- To see a day without waiting for it: glee_test_christmas_fakeday 25, then gmod_admin_cleanup

local GM = GM or GAMEMODE -- GM is nil on autorefresh

local enabledVar = CreateConVar( "huntersglee_christmas", "1", FCVAR_ARCHIVE, "Gleemas, snow, trees, presents and a radio through December. 0 turns it off.", 0, 1 )
local fakeDayVar = CreateConVar( "glee_test_christmas_fakeday", "0", FCVAR_NONE, "Pretend it's this day of December, for testing Gleemas. 0 uses the real date.", 0, 31 )


-- The calendar

local christmasDay = 25

--[[---
GM:GetChristmasDay
@desc The day of December, by the server's clock, or glee_test_christmas_fakeday.
@return number|nil 1 to 31, nil outside December or with huntersglee_christmas off
---]]
function GM:GetChristmasDay()
    if not enabledVar:GetBool() then return end

    local fakeDay = fakeDayVar:GetInt()
    if fakeDay > 0 then return fakeDay end

    local date = os.date( "*t" )
    if date.month ~= 12 then return end

    return date.day

end

--[[---
GM:GetChristmasPresentIntensity
@desc How generous today is, 1 on Christmas Day. Halves every day after, a trickle the few days before.
@return number 0 to 1
---]]
function GM:GetChristmasPresentIntensity()
    local day = GAMEMODE:GetChristmasDay()
    if not day then return 0 end

    if day < christmasDay - 5 then return 0 end
    if day < christmasDay then return 0.05 end

    return 0.5 ^ ( day - christmasDay )

end

--[[---
GM:GetChristmasTreePresents
@desc How many presents a christmas tree spawns with today. None before Christmas, the trees are just decoration.
@return number
---]]
function GM:GetChristmasTreePresents()
    local day = GAMEMODE:GetChristmasDay()
    if not day or day < christmasDay then return 0 end

    return math.Round( 5 * GAMEMODE:GetChristmasPresentIntensity() )

end


-- Snow

-- % of maps that snow, by day
local function snowChance( day )
    if day < 15 then return math.Remap( day, 1, 14, 5, 60 ) end
    if day < 20 then return math.Remap( day, 15, 20, 60, 100 ) end

    return 100

end

-- rolled once a map, and again on gmod_admin_cleanup, so a fakeday can be tested without changing maps
-- not on the cleanup between rounds, snow coming and going mid map would look broken
local function rollSnow()
    local day = GM:GetChristmasDay() -- GM, GAMEMODE isn't set yet when this first runs
    local snowing = day ~= nil and math.Rand( 0, 100 ) < snowChance( day )

    SetGlobal2Bool( "glee_christmas_snow", snowing )

end

rollSnow()

hook.Add( "glee_post_realcleanupmap", "glee_christmas_snow", rollSnow )
cvars.AddChangeCallback( "huntersglee_christmas", rollSnow, "glee_christmas_snow" )


-- Spawns

local loosePresentsPeak = 50 -- most loose presents on the map at once, on Christmas Day
local presentRefillPeak = 30 -- seconds before an opened present is replaced, on Christmas Day, longer as the days go by

-- maxCount is how many are kept on the map, not a total, an opened present gets replaced
-- so the refill delay is what really decides how many come out of a round
local function registerPresents( intensity )
    if intensity <= 0 then return end

    GAMEMODE:RandomlySpawnEntTbl( "glee_christmas_present", {
        maxCount = math.max( 1, math.Round( loosePresentsPeak * intensity ) ),
        chance = 100 * intensity, -- % of rounds
        minAreaSize = 50,
        minIntervalAfterRemoval = presentRefillPeak / intensity,
        expireOnRoundEnd = true,
    } )
end

local function treeCount( day, intensity )
    if day < christmasDay - 10 then return 0 end
    if day < christmasDay - 5 then return math.random( 1, 2 ) end
    if day < christmasDay then return math.random( 2, 3 ) end
    if day == christmasDay then return math.random( 8, 10 ) end

    return math.max( 1, math.Round( 10 * intensity ) )

end

local function registerTrees( day, intensity )
    local maxCount = treeCount( day, intensity )
    if maxCount <= 0 then return end

    GAMEMODE:RandomlySpawnEntTbl( "glee_christmas_tree", {
        maxCount = maxCount,
        chance = 85, -- % of rounds
        minAreaSize = 250,
        expireOnRoundEnd = true,
    } )
end

-- all December, it's atmosphere, like the snow
local function registerRadio()
    GAMEMODE:RandomlySpawnEntTbl( "glee_christmas_radio", {
        maxCount = 1,
        chance = 50, -- % of rounds
        minAreaSize = 25,
        expireOnRoundEnd = true,
    } )
end

-- registered fresh every active round, they expire when it ends, so each round follows the date
hook.Add( "huntersglee_round_into_active", "glee_christmas_spawns", function()
    local day = GAMEMODE:GetChristmasDay()
    if not day then return end

    local intensity = GAMEMODE:GetChristmasPresentIntensity()

    registerTrees( day, intensity )
    registerPresents( intensity )
    registerRadio()

end )
