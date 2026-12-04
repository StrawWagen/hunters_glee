local GM = GM or GAMEMODE

local validPrefixes = {
    ["sh_"] = true,
    ["sv_"] = true,
    ["cl_"] = true,
}

-- two letters and an underscore is someone reaching for a prefix, so a wrong one is worth shouting about.
-- anything else was never trying to be prefixed and loads server only, like every spawnset written before this existed.
-- returns nil and the bad prefix when it was reaching and missed
local function prefixOf( fileName )
    local prefix = string.match( fileName, "^%a%a_" )
    if not prefix then
        return "sv_"

    end

    if not validPrefixes[prefix] then
        return nil, prefix

    end

    return prefix

end

-- clients ask for their files long before the first round sets up, so these go out at load,
-- not alongside the include pass in GobbleSpawnSets. bad prefixes are left for that pass to complain about
local filesAtLoad = file.Find( "glee_spawnsets/*.lua", "LUA" )
for _, fileName in ipairs( filesAtLoad ) do
    local prefix = prefixOf( fileName )
    if not prefix then continue end
    if prefix == "sv_" then continue end

    AddCSLuaFile( "glee_spawnsets/" .. fileName )

end

--[[---------------------------------------------------------
    GM:GobbleSpawnSets
    @desc Includes every spawnset file this realm should run.
    Clientside files are only listed, in self.validClientSpawnsetFiles, the client includes those itself.
    @return: Every misery the files defined, as they wrote them, for GM:BakeSpawnSets.
--]]---------------------------------------------------------
function GM:GobbleSpawnSets()
    GLEE_SPAWNSETS = {}
    self.validClientSpawnsetFiles = {}

    local spawnsetFiles = file.Find( "glee_spawnsets/*.lua", "LUA" )
    for _, fileName in ipairs( spawnsetFiles ) do
        local prefix, badPrefix = prefixOf( fileName )
        if not prefix then
            ErrorNoHaltWithStack( "GLEE: Invalid spawnset prefix " .. badPrefix .. " in file " .. fileName .. "\nNeeds to be sh_, sv_, or cl_ or prefixless (becomes sv_)" )
            continue

        end

        if prefix ~= "cl_" then
            -- CompileFile, not include, so saving a spawnset doesn't autorefresh the whole gamemode
            ProtectedCall( function( nameProtected ) CompileFile( "glee_spawnsets/" .. nameProtected )() end, fileName )

        end

        if prefix ~= "sv_" then
            self.validClientSpawnsetFiles[fileName] = true

        end
    end

    local gobbled = GLEE_SPAWNSETS
    GLEE_SPAWNSETS = nil

    return gobbled

end


-- spawnset syncing begin

local function writeOptionalFloat( num )
    net.WriteBool( num ~= nil )
    if num == nil then return end
    net.WriteFloat( num )

end

-- the only spawnset fields clients get, everything else stays on the server.
-- cl_spawnsetloader's readPublicSet mirrors this, field for field
local function writePublicSet( spawnSet )
    net.WriteString( spawnSet.name )
    net.WriteString( spawnSet.prettyName )
    net.WriteString( spawnSet.description )
    net.WriteString( spawnSet.author or "" )
    net.WriteBool( spawnSet.easy == true )
    net.WriteBool( spawnSet.pvp == true )
    net.WriteUInt( spawnSet.minPlayers or 0, 8 )
    net.WriteBool( spawnSet.tutorialExit == true )
    writeOptionalFloat( spawnSet.chanceToBeVotable )
    writeOptionalFloat( spawnSet.chanceToBeVotableWhenHard )

end

-- clients get the files to include(), and the public fields of every spawnset we registered
util.AddNetworkString( "glee_spawnsetload" )

function GM:UpdateSpawnsetsFor( plyOrPlys )
    if not self.validClientSpawnsetFiles then return end

    net.Start( "glee_spawnsetload" )
        net.WriteUInt( table.Count( self.validClientSpawnsetFiles ), 16 )
        for fileName, _ in pairs( self.validClientSpawnsetFiles ) do
            net.WriteString( fileName )

        end

        net.WriteUInt( table.Count( self.RegisteredSpawnSets ), 16 )
        for _, spawnSet in pairs( self.RegisteredSpawnSets ) do
            writePublicSet( spawnSet )

        end

        -- the client can't activate a lifecycle before it has gobbled, so the active misery
        -- rides along here rather than racing the gobble as its own message
        net.WriteString( self.CurrSpawnSetName or "" )
    net.Send( plyOrPlys )

end


util.AddNetworkString( "glee_spawnsetactivated" )

function GM:TellClientsSpawnsetActivated( setName )
    net.Start( "glee_spawnsetactivated" )
        net.WriteString( setName )
    net.Broadcast()

end


hook.Add( "glee_post_spawnsetload", "glee_spawnsetloader_resend", function()
    GAMEMODE:UpdateSpawnsetsFor( player.GetAll() )

end )

hook.Add( "glee_full_load", "glee_spawnsetloader_send", function( ply )
    GAMEMODE:UpdateSpawnsetsFor( ply )

end )
