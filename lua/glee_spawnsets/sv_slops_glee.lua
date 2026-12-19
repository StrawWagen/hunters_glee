
-- everyone has the slop hud, every hunter from every glee addon shows up, and they're all friends
-- the miseries it borrows from are optional, an addon that isn't installed just leaves its hunters out

local chummyFaction = "slop"

local function becomeChummy( _, hunter )
    hunter.isTerminatorHunterChummy = chummyFaction

end

local slopsGlee = {
    name = "slops_glee",
    prettyName = "Slop's Glee",
    description = "ALL INFORMATION ALL THE TIME\nTHE TRUE GLEE EXPERIENCE",
    difficultyPerMin = "default*2",
    waveInterval = "default*0.5",
    startingBudget = "default*2",
    startingSpawnCount = "default*2",
    spawnCountPerDifficulty = "default*2",
    pvp = true,
    chanceToBeVotable = 1,
    maxSpawnCount = "default*3",
    roundEndSound = "hunters_glee/slop/tv/wheelfortune/1.mp3",
    roundStartSound = "hunters_glee/music/VACANT/red_rolling_scoreball.ogg",

    importedMiserySpawns = {
        { name = "hunters_glee_loreacc_nightmare" },
        { name = "hunters_glee_allgun", optional = true },
        { name = "hunters_glee_rusted", optional = true },
        { name = "hunters_glee_paparazzi_allgun", optional = true },
        { name = "infernal_glee_thehorde", optional = true },
        { name = "zambies_glee_harder", optional = true },
        { name = "zambies_glee_allguns", optional = true },
        { name = "zambies_glee_superzombie", optional = true },
        { name = "jermas_glee_hard", optional = true },
        { name = "marks_glee", optional = true },
        { name = "supercops_glee", optional = true },
        { name = "explorers_glee", optional = true },
        { name = "the_evil_everything", optional = true },
        { name = "nextbot_brainrot", optional = true },
        { name = "tung_tung_tung_sahur", optional = true },
        {
            name = "combines_glee",
            optional = true,
            overrides = {
                combine_gunship = { isBoss = false, minutesNeeded = 7 },
            },
        },
        {
            name = "jermas_glee_overcharged_goblinking",
            optional = true,
            overrides = {
                jerma_98EIGHT_king = { isBoss = false },
            },
        },
        {
            name = "the_boogeyman",
            optional = true,
            overrides = {
                theShape = { isBoss = false },
            },
        },
    },
}

local function giveSlopHud( ply )
    if not ply:Alive() then return end
    if ply:HasStatusEffect( "slop_hud" ) then return end

    ply:GiveStatusEffect( "slop_hud" )

end

function slopsGlee:Activate()
    -- imported entries are already in .spawns, each one gets to run this once it's spawned
    for _, entry in ipairs( self.spawns ) do
        if entry.slopsGleeIsChummy then continue end
        entry.slopsGleeIsChummy = true

        entry.postSpawnedFuncs = entry.postSpawnedFuncs or {}
        table.insert( entry.postSpawnedFuncs, becomeChummy )

    end

    self:Hook( "PlayerSpawn", function( ply )
        -- the effect is given after the spawn has finished
        timer.Simple( 0, function()
            if not IsValid( ply ) then return end
            giveSlopHud( ply )

        end )
    end )

    for _, ply in player.Iterator() do
        giveSlopHud( ply )

    end
end

function slopsGlee:OnRemove()
    for _, ply in player.Iterator() do
        ply:RemoveStatusEffect( "slop_hud" )

    end
end

table.insert( GLEE_SPAWNSETS, slopsGlee )
