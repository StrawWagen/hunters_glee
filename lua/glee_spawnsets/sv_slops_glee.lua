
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
    chanceToBeVotable = 5,
    maxSpawnCount = "default*1.5",

    importedMiserySpawns = {
        { name = "hunters_glee" },
        { name = "infernal_glee_thehorde", optional = true },
        { name = "zambies_glee", optional = true },
        { name = "jermas_glee", optional = true },
        { name = "supercops_glee", optional = true },
        { name = "explorers_glee", optional = true },
        { name = "the_evil_crawlers", optional = true },
        {
            name = "the_evil_fungus",
            optional = true,
            overrides = {
                -- the crawlers already bring these two, same names
                a_fungus = NULL,
                a_crawler = NULL,
            },
        },
        {
            name = "combines_glee",
            optional = true,
            overrides = {
                combine_gunship = { isBoss = false },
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
