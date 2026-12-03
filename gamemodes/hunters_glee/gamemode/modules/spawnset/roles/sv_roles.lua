local GM = GM or GAMEMODE

local setHelpers = GM.setHelpers

-- error level 3 blames whoever called the setHelper, not the helper
local function registeredRole( name )
    local role = GAMEMODE.gleeRoles[name]
    if not role then
        error( "GLEE: No role named '" .. tostring( name ) .. "', see lua/glee_spawnsetroles/", 3 )

    end
    return role

end

-- variants live inside their base role, so two bases can each have their own medic
-- base is { name, role }, like roles.base
local function registeredVariant( base, name )
    local role = base.role.variants and base.role.variants[name]
    if not role then
        error( "GLEE: Role '" .. base.name .. "' has no variant named '" .. tostring( name ) .. "', see lua/glee_spawnsetroles/", 3 )

    end
    return { name = name, role = role, baseName = base.name }

end

-- the same face every spawn, so the squad can tell each other apart
local function stablePick( ply, models )
    if isstring( models ) then return models end
    if not models or #models <= 0 then return end

    local index = tonumber( util.CRC( ply:SteamID64() ) ) % #models + 1
    return models[index]

end

-- every "what's their base?" goes through here
-- so team bases only have to change this, and variants keep working
local function baseRoleOf( roles, _ply )
    return roles.base

end

-- { name, role, baseName }, or nil for a plain base
local function variantOf( roles, ply )
    return roles.variantsById[ply:SteamID64()]

end

local function modelOf( roles, ply )
    local variant = variantOf( roles, ply )
    if variant and variant.role.models then
        return stablePick( ply, variant.role.models )

    end
    return stablePick( ply, baseRoleOf( roles, ply ).role.models )

end

-- the base's and the variant's, as a set of names
local function statusEffectsOf( roles, ply )
    local effects = {}
    for _, name in ipairs( baseRoleOf( roles, ply ).role.statusEffects or {} ) do
        effects[name] = true

    end

    local variant = variantOf( roles, ply )
    if variant then
        for _, name in ipairs( variant.role.statusEffects or {} ) do
            effects[name] = true

        end
    end
    return effects

end

-- safe to call again, GiveStatusEffect skips effects they already have
local function giveStatusEffects( roles, ply )
    for name in pairs( statusEffectsOf( roles, ply ) ) do
        ply:GiveStatusEffect( name )

    end
end

-- the dead get its weapons on their next spawn, start weapons only if they haven't had them this round
-- taking a variant away doesn't touch the last one's weapons, they just stop coming back on respawn
-- its status effects do go, effects outlive death so the dead lose them too
local function setVariant( roles, ply, variant )
    local current = variantOf( roles, ply )
    local currentName = current and current.name
    local newName = variant and variant.name
    if currentName == newName then return end

    local oldEffects = statusEffectsOf( roles, ply )

    roles.variantsById[ply:SteamID64()] = variant

    local newEffects = statusEffectsOf( roles, ply )
    for name in pairs( oldEffects ) do
        if newEffects[name] then continue end
        ply:RemoveStatusEffect( name )

    end

    if not ply:Alive() then return end

    if variant then
        for _, added in ipairs( roles.variantWeapons[variant.name] ) do
            GAMEMODE:GiveMiserySpawnWeapon( ply, added )

        end
    end
    giveStatusEffects( roles, ply )
    setHelpers.redressPlayer( ply )

end

local function sortForPicking( players, pick )
    local guilts = {}
    local tieBreaks = {}
    for _, ply in ipairs( players ) do
        local guilt = 0
        if pick.leastGuiltyFirst then
            guilt = GAMEMODE:GetPersistentGuilt( ply )

        elseif pick.mostGuiltyFirst then
            guilt = -GAMEMODE:GetPersistentGuilt( ply )

        end
        guilts[ply] = guilt
        tieBreaks[ply] = math.random()

    end

    table.sort( players, function( a, b )
        if guilts[a] ~= guilts[b] then
            return guilts[a] < guilts[b]

        end
        return tieBreaks[a] < tieBreaks[b]

    end )
end

-- fills the variant's open slots from candidates, skipping anyone off its base or already a variant
-- slots count who's connected, so someone leaving frees theirs
local function fillVariant( roles, variant, candidates )
    local pick = variant.pick
    local baseName = variant.baseName

    local onBase = 0
    local given = 0
    for _, ply in player.Iterator() do
        if baseRoleOf( roles, ply ).name ~= baseName then continue end
        onBase = onBase + 1

        local current = variantOf( roles, ply )
        if current and current.name == variant.name then
            given = given + 1

        end
    end
    if onBase < ( pick.minPlayers or 0 ) then return end

    local slots = pick.count or math.ceil( onBase * pick.ratio )
    local open = slots - given
    if open <= 0 then return end

    local eligible = {}
    for _, ply in ipairs( candidates ) do
        if baseRoleOf( roles, ply ).name ~= baseName then continue end
        if variantOf( roles, ply ) then continue end
        table.insert( eligible, ply )

    end
    sortForPicking( eligible, pick )

    for index = 1, math.min( open, #eligible ) do
        setVariant( roles, eligible[index], variant )

    end
end

-- in the order the misery added them, so earlier variants get first pick of the players
local function fillVariants( roles, candidates )
    for _, variant in ipairs( roles.autoVariants ) do
        fillVariant( roles, variant, candidates )

    end
end

-- everyone here now is in this round's picks
-- after this, only late joiners fill open slots, so a revived rebel doesn't become the medic someone left behind
local function startRoundPicks( roles )
    roles.seenThisRound = {}
    for _, ply in player.Iterator() do
        roles.seenThisRound[ply:SteamID64()] = true

    end
end

local pickFields = { "ratio", "count", "minPlayers", "leastGuiltyFirst", "mostGuiltyFirst" }

local function pickFieldsOf( role )
    local pick = {}
    for _, field in ipairs( pickFields ) do
        pick[field] = role[field]

    end
    return pick

end

--[[---------------------------------------------------------
    setHelpers.setBaseRole
    @desc Hands every player a role from lua/glee_spawnsetroles/, see the fields there.

    setHelpers.setBaseRole( self, "rebel" )
    setHelpers.addRoleVariant( self, "medic" )

    Call from a spawnset's Activate, serverside.
    It owns the misery's player models, don't also call overridePlayerModel.
--]]---------------------------------------------------------
function setHelpers.setBaseRole( lifecycle, name )
    if lifecycle.glee_Roles then
        error( "GLEE: This misery already has a base role, '" .. lifecycle.glee_Roles.base.name .. "'", 2 )

    end

    local role = registeredRole( name )

    local roles = {
        base = { name = name, role = role },
        -- what addRoleVariant hands out by itself, in the order it was called
        autoVariants = {},
        -- by SteamID64, so rejoining keeps it
        variantsById = {},
        -- [variant name] = what AddMiserySpawnWeapon returned, for handing them out mid-life
        variantWeapons = {},
        -- picks made since the last round ended are for the next round, eg a misery voted in during limbo
        rerollDue = false,
    }
    lifecycle.glee_Roles = roles
    startRoundPicks( roles )

    local function isOnBase( ply )
        return baseRoleOf( roles, ply ).name == name

    end
    for _, weapon in ipairs( role.startWeapons or {} ) do
        GAMEMODE:AddMiserySpawnWeapon( lifecycle, "start", weapon, isOnBase )

    end
    for _, weapon in ipairs( role.defaultWeapons or {} ) do
        GAMEMODE:AddMiserySpawnWeapon( lifecycle, "default", weapon, isOnBase )

    end

    -- every variant, not just addRoleVariant's, setPlayerRoleVariant can hand any of them out
    -- after the base's, so a variant's weapons are the ones they're holding
    for variantName, variantRole in SortedPairs( role.variants or {} ) do
        local function isOnVariant( ply )
            local variant = variantOf( roles, ply )
            return variant ~= nil and variant.name == variantName

        end

        local added = {}
        for _, weapon in ipairs( variantRole.startWeapons or {} ) do
            table.insert( added, GAMEMODE:AddMiserySpawnWeapon( lifecycle, "start", weapon, isOnVariant ) )

        end
        for _, weapon in ipairs( variantRole.defaultWeapons or {} ) do
            table.insert( added, GAMEMODE:AddMiserySpawnWeapon( lifecycle, "default", weapon, isOnVariant ) )

        end
        roles.variantWeapons[variantName] = added

    end

    setHelpers.overridePlayerModel( lifecycle, function( ply )
        return modelOf( roles, ply )

    end )

    for _, ply in player.Iterator() do
        if not ply:Alive() then continue end
        giveStatusEffects( roles, ply )

    end

    lifecycle:AddTeardown( function()
        for _, ply in player.Iterator() do
            for effectName in pairs( statusEffectsOf( roles, ply ) ) do
                ply:RemoveStatusEffect( effectName )

            end
        end
    end )

    lifecycle:Hook( "glee_EarnedPlayerSpawn", "glee_roles", function( ply )
        local id = ply:SteamID64()
        if not roles.seenThisRound[id] then
            roles.seenThisRound[id] = true
            fillVariants( roles, { ply } )

        end

        giveStatusEffects( roles, ply )

    end )

    lifecycle:Hook( "huntersglee_round_into_limbo", "glee_roles", function()
        roles.rerollDue = true

    end )

    -- setup, before the next round
    -- the map cleanup just before this wiped everyone's status effects, and bodied souls don't respawn to get them back
    lifecycle:Hook( "huntersglee_round_into_inactive", "glee_roles", function()
        if roles.rerollDue then
            roles.rerollDue = false
            startRoundPicks( roles )

            for _, ply in player.Iterator() do
                setVariant( roles, ply, nil )

            end
            fillVariants( roles, player.GetAll() )

        end

        for _, ply in player.Iterator() do
            if not ply:Alive() then continue end
            giveStatusEffects( roles, ply )

        end
    end )
end

--[[---------------------------------------------------------
    setHelpers.addRoleVariant
    @desc Hands a variant out by itself, by the ratio or count in its role file.

    setHelpers.addRoleVariant( self, "medic" )
    setHelpers.addRoleVariant( self, "medic", { ratio = 0.5, leastGuiltyFirst = true } )

    The table replaces all of the role file's picking fields, see them in lua/glee_spawnsetroles/.
    Picked again every round. Variants added first pick first, a player only gets one.
    Late joiners fill whatever's still open.

    Call from a spawnset's Activate, serverside, after setBaseRole.
--]]---------------------------------------------------------
function setHelpers.addRoleVariant( lifecycle, name, pick )
    local roles = lifecycle.glee_Roles
    if not roles then
        error( "GLEE: Call setBaseRole before addRoleVariant", 2 )

    end

    local variant = registeredVariant( roles.base, name )

    pick = pick or pickFieldsOf( variant.role )
    if pick.ratio and pick.count then
        error( "GLEE: Variant '" .. name .. "' has both a ratio and a count, pick one", 2 )

    end
    if not pick.ratio and not pick.count then
        error( "GLEE: Variant '" .. name .. "' is scripted, it has no ratio or count, hand it out with setPlayerRoleVariant instead", 2 )

    end
    if pick.leastGuiltyFirst and pick.mostGuiltyFirst then
        error( "GLEE: Variant '" .. name .. "' is both leastGuiltyFirst and mostGuiltyFirst, pick one", 2 )

    end

    variant.pick = pick
    table.insert( roles.autoVariants, variant )

    fillVariant( roles, variant, player.GetAll() )

end

--[[---------------------------------------------------------
    setHelpers.addAllRoleVariants
    @desc addRoleVariant for every variant of the base role, except scripted ones, those with no ratio or count.

    setHelpers.setBaseRole( self, "rebel" )
    setHelpers.addAllRoleVariants( self )

    So a new variant in the role file shows up in every misery using this, no misery edits.
    They pick by their pickOrder field, lowest first, see lua/glee_spawnsetroles/.

    Call from a spawnset's Activate, serverside, after setBaseRole.
--]]---------------------------------------------------------
function setHelpers.addAllRoleVariants( lifecycle )
    local roles = lifecycle.glee_Roles
    if not roles then
        error( "GLEE: Call setBaseRole before addAllRoleVariants", 2 )

    end

    local variants = roles.base.role.variants or {}
    local names = {}
    for name, variantRole in pairs( variants ) do
        if not variantRole.ratio and not variantRole.count then continue end
        table.insert( names, name )

    end

    -- no pickOrder picks last, ties alphabetical, so the result never depends on pairs
    table.sort( names, function( a, b )
        local orderA = variants[a].pickOrder or math.huge
        local orderB = variants[b].pickOrder or math.huge
        if orderA ~= orderB then
            return orderA < orderB

        end
        return a < b

    end )

    for _, name in ipairs( names ) do
        setHelpers.addRoleVariant( lifecycle, name )

    end
end

--[[---------------------------------------------------------
    setHelpers.setPlayerRoleVariant
    @desc Gives one player a variant of their base role, any time.

    setHelpers.setPlayerRoleVariant( self, ply, "medic" )

    The alive get its weapons on the spot, the dead on their next spawn.
    They keep it until the round ends. nil takes it away, they keep any weapons it gave, but lose its status effects.

    Serverside, after setBaseRole.
--]]---------------------------------------------------------
function setHelpers.setPlayerRoleVariant( lifecycle, ply, name )
    local roles = lifecycle.glee_Roles
    if not roles then
        error( "GLEE: Call setBaseRole before setPlayerRoleVariant", 2 )

    end

    if name == nil then
        setVariant( roles, ply, nil )
        return

    end

    setVariant( roles, ply, registeredVariant( baseRoleOf( roles, ply ), name ) )

end
