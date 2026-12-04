
-- Hunter's Glee, but the players are fair game too

local guiltlessGlee = {
    name = "guiltless_glee",
    prettyName = "Guiltless Glee",
    description = "Smart, cruel enemies.\nAnd everyone else, with guns.\nNo guilt for the killing.\nBut your past deeds still weigh heavy...",
    pvp = true,
    minPlayers = 2,
    difficultyPerMin = "hunters_glee",
    maxSpawnCount = "hunters_glee",
    chanceToBeVotable = 1,

    importedMiserySpawns = {
        { name = "hunters_glee" },
    },
}

table.insert( GLEE_SPAWNSETS, guiltlessGlee )
