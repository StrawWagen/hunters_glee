
local GM = GM or GAMEMODE

-- Every registered misery, keyed by name, sv_spawnsetregistry registers them.
-- The server holds the full definitions. Clients only hold the public fields sv_spawnsetloader sends,
-- with their cl_/sh_ file's functions merged on top, and are empty until that first send arrives.
GM.RegisteredSpawnSets = GM.RegisteredSpawnSets or {}

function GM:GetSpawnSets()
    return self.RegisteredSpawnSets

end

function GM:GetRegisteredSpawnSet( setName )
    local asRegistered = self.RegisteredSpawnSets[setName]
    return asRegistered

end

function GM:GetPrettyNameOfSpawnSet( setName )
    local asRegistered = self.RegisteredSpawnSets[setName]
    if not asRegistered then return "" end
    return asRegistered.prettyName

end

-- [setName] = true, for miseries that can't spawn anything on this map, sv_spawnsetmapcheck works these out
-- empty until the navpatcher's done, so everything suits the map until then
GM.glee_SpawnsetsUnsuitedToMap = GM.glee_SpawnsetsUnsuitedToMap or {}

function GM:DoesSpawnsetSuitMap( setName )
    return not self.glee_SpawnsetsUnsuitedToMap[setName]

end

function GM:IsSpawnsetEasy( setName )
    setName = setName or self:GetSpawnSetName()
    local registered = self.RegisteredSpawnSets[setName]
    if not registered then return end

    return registered.easy

end

-- every player kill is sanctioned, see sv_sanctionedpvpkills.lua
function GM:IsPVPMisery( setName )
    setName = setName or self:GetSpawnSetName()
    local registered = self.RegisteredSpawnSets[setName]
    if not registered then return false end

    return registered.pvp == true

end

-- miseries that need other players to mean anything, eg pvp ones, say so with .minPlayers
-- setName is optional, defaults to the active misery
function GM:DoesSpawnsetSuitPlayerCount( setName )
    setName = setName or self:GetSpawnSetName()
    local registered = self.RegisteredSpawnSets[setName]
    if not registered then return true end

    return player.GetCount() >= ( registered.minPlayers or 0 )

end
