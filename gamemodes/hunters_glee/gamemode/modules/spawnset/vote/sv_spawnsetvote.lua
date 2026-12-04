local defaultDuration = CreateConVar( "hunterslglee_modevote_duration", 20, FCVAR_ARCHIVE, "Default duration of the Misery vote" )
local easyDurationMul = CreateConVar( "hunterslglee_modevote_easydurationmul", 2, FCVAR_ARCHIVE, "How much to mul the duration of Misery votes when leaving an easy mode?" )

local GM = GM or GAMEMODE

local spawnSetVote = GM.glee_SpawnSetVote or {}
GM.glee_SpawnSetVote = spawnSetVote

-- below this, a spawnset is rare; rare ones get bumped up to it, common ones decay down to it if people are spamming votes
local rareChance = 15

local chancePerConsecutiveVote = 0.5
GM.glee_ConsecutiveSpawnsetVotes = GM.glee_ConsecutiveSpawnsetVotes or 0

local chanceLostPerUnvotedAppearance = { 4, 8 }
-- [spawnset name] = times it was a vote option and got 0 votes, this session
GM.glee_UnvotedSpawnsetCounts = GM.glee_UnvotedSpawnsetCounts or {}

util.AddNetworkString( "glee_begin_spawnsetvote" )
util.AddNetworkString( "glee_cancel_spawnsetvote" )

function spawnSetVote:BeginVote( duration, maxOptions, toAdd )

    local currentSpawnsetName, currentSpawnSet = GAMEMODE:GetSpawnSet()
    local leavingEasy = currentSpawnSet and currentSpawnSet.easy
    local wantsOtherEasyOnes = leavingEasy

    duration = duration or defaultDuration:GetInt()
    if leavingEasy then
        duration = duration * easyDurationMul:GetFloat()

    end
    duration = math.Round( duration )

    local currVote = {}
    spawnSetVote.currVote = currVote

    currVote.voteEnd = CurTime() + duration
    currVote.votes = {}
    SetGlobal2Float( "glee_MiseryVoteEnd", currVote.voteEnd )

    maxOptions = maxOptions or GAMEMODE:GetMiseryVoteMaxOptions()
    maxOptions = math.Round( maxOptions )
    maxOptions = math.Clamp( maxOptions, 2, 9 )

    local options = {}
    currVote.options = options
    local optionsSeq = {}
    currVote.optionsSeq = optionsSeq

    if not toAdd then
        toAdd = {}

        local spawnSets = GAMEMODE:GetSpawnSets()
        local toBrowse = table.Copy( spawnSets )

        local easyEscapeRoutes = 0
        local idealEasyEscapeRoutes = 1
        if GAMEMODE.glee_ConsecutiveSpawnsetVotes >= math.random( 3, 5 ) then
            idealEasyEscapeRoutes = 2

        end
        local easyAdded = 0

        toBrowse[currentSpawnsetName] = nil -- remove current mode from options

        -- filter for ones that suit this map
        for setName, _ in pairs( spawnSets ) do
            if GAMEMODE:DoesSpawnsetSuitMap( setName ) then continue end
            toBrowse[setName] = nil

        end

        -- and ones that need more players than we have
        for setName, _ in pairs( spawnSets ) do
            if GAMEMODE:DoesSpawnsetSuitPlayerCount( setName ) then continue end
            toBrowse[setName] = nil

        end

        -- paid for, so they're in before anything is picked at random
        for steamID64, nomination in pairs( GAMEMODE:SpendMiseryNominations() ) do
            local setName = nomination.setName
            local nominated = toBrowse[setName] -- nil if it became the current misery since, or stopped being registered
            local madeBallot = nominated ~= nil and #toAdd < maxOptions

            if madeBallot then
                toBrowse[setName] = nil
                table.insert( toAdd, nominated )
                GAMEMODE:CountSpawnsetNomination( setName )

            end

            GAMEMODE:NotifyMiseryNominationSpent( steamID64, setName, madeBallot )

        end

        local consecutiveVotes = GAMEMODE.glee_ConsecutiveSpawnsetVotes

        while table.Count( toBrowse ) > 0 do
            if ( #toAdd + 1 ) > maxOptions then break end

            local option, key = table.Random( toBrowse )
            toBrowse[key] = nil

            if table.Count( toBrowse ) <= maxOptions then
                table.insert( toAdd, option )
                continue

            end

            local optionsMul = GAMEMODE:GetSpawnsetsEscapeMultiplier( key )
            local easy = option.easy

            local chance = GAMEMODE:GetSpawnsetVotableChance( key )
            local unvotedCount = GAMEMODE.glee_UnvotedSpawnsetCounts[key]

            -- if rtm is being done a bunch of times, make rare ones more common
            if consecutiveVotes >= 1 and isnumber( chance ) and chance < rareChance then
                local added = consecutiveVotes * chancePerConsecutiveVote
                if unvotedCount then
                    added = -added

                end
                local newChance = chance + added
                newChance = math.max( chance * 0.01, newChance )

                -- print( unvotedCount, chance, newChance, key )

                chance = math.min( newChance, rareChance )

            end

            local commonChance = chance or 100
            if unvotedCount and commonChance > rareChance then -- common ones nobody votes for fade out
                local lost = unvotedCount * math.random( chanceLostPerUnvotedAppearance[1], chanceLostPerUnvotedAppearance[2] )
                chance = math.max( commonChance - lost, rareChance )

            end

            local plsSkip

            -- if in easy realm, prefer easy ones
            -- but always allow 1 hard misery
            if wantsOtherEasyOnes then
                -- this counts mul < 1 as easy, but no other code does it
                -- intentional transition space, might change later
                local optionIsEasy = easy or optionsMul < 1
                local enoughEasy = easyAdded + ( idealEasyEscapeRoutes + 1 ) > maxOptions
                local freebie = ( not chance or chance >= 50 ) and easyEscapeRoutes <= idealEasyEscapeRoutes

                -- add hard modes as an "escape route" from easy hell
                -- prefer ones with >=50% chance, or just add ones if we're about to run out of room
                if freebie or enoughEasy then
                    if optionIsEasy then
                        plsSkip = true -- we're looking for our honorary hard mode

                    else
                        plsSkip = false
                        easyEscapeRoutes = easyEscapeRoutes + 1

                    end
                -- and fill the rest with easy modes
                else
                    if optionIsEasy then
                        plsSkip = false
                        easyAdded = easyAdded + 1

                    else
                        plsSkip = true

                    end
                end
            else
                plsSkip = isnumber( chance ) and chance < math.Rand( 0, 100 )

            end

            local stillEnoughToOverfill = ( table.Count( toBrowse ) + #toAdd ) > maxOptions -- always meet maxOptions

            if stillEnoughToOverfill and plsSkip then continue end
            table.insert( toAdd, option )

        end
    else
        -- a ballot handed in, like sv_rtm's first one out of the tutorial, has no room for nominations
        for steamID64, nomination in pairs( GAMEMODE:GetMiseryNominations() ) do
            local nominator = player.GetBySteamID64( steamID64 )
            if not IsValid( nominator ) then continue end

            huntersGlee_Notify( { nominator }, {
                text = "Your nomination of " .. GAMEMODE:GetPrettyNameOfSpawnSet( nomination.setName ) .. " is held for the next Misery vote.",
                time = 15,
            } )

        end
    end

    for _, set in SortedPairsByMemberValue( toAdd, "prettyName" ) do -- sorted so its alphabetical
        local data = {
            name = set.name,
        }
        table.insert( optionsSeq, data )
        options[set.name] = data

    end

    GAMEMODE:SyncEscapeMultipliersForSpawnsets( table.GetKeys( options ) )

    for _, ply in ipairs( player.GetHumans() ) do
        for setName, _ in pairs( options ) do
            GAMEMODE:MarkMiserySeen( ply, setName )

        end
    end

    -- clients look up everything else about each option in their spawnset registry
    net.Start( "glee_begin_spawnsetvote" )
        net.WriteInt( currVote.voteEnd, 20 ) -- overflows with 6d uptime, servers are never up that long
        net.WriteInt( #optionsSeq, 16 )
        for _, data in ipairs( optionsSeq ) do
            net.WriteString( data.name )

        end
    net.Send( player.GetAll() )

    permaPrint( "GLEE: A Misery vote has begun" )

    GAMEMODE.glee_ConsecutiveSpawnsetVotes = GAMEMODE.glee_ConsecutiveSpawnsetVotes + 1

    timer.Create( "glee_spawnsetvote_end", duration, 1, function() -- one timername
        spawnSetVote:OnVoteEnd()

    end )
end

local function validVote( currVote )
    if not currVote then return end -- vote was cancelled
    if currVote.voteEnd + 1 < CurTime() then return end --- vote has ended
    return true

end

function spawnSetVote:RecieveVote( ply, name )
    local currVote = spawnSetVote.currVote
    if not validVote( currVote ) then return end

    if not currVote.options[name] then return end -- invalid vote

    local votes = currVote.votes
    votes[ply:SteamID64()] = name

end

local function applyVotedSpawnSet( set )
    GAMEMODE.rtmWaitingForRoundEnd = nil
    game.ConsoleCommand( "huntersglee_misery " .. set .. "\n" )
    huntersGlee_Announce( player.GetAll(), 150, 3, "NEW MISERY..." )
    timer.Simple( 2, function()
        huntersGlee_AnnounceDramatic( player.GetAll(), 1001, 5, GAMEMODE:GetPrettyNameOfSpawnSet( set ) .. "\nis your new Misery..." )

    end )
end

-- a winner voted in mid round waits in rtmWaitingForRoundEnd until one of these
local function applyPendingSpawnSet()
    local pending = GAMEMODE.rtmWaitingForRoundEnd
    if not pending then return end

    applyVotedSpawnSet( pending )

end

hook.Add( "huntersglee_round_into_inactive", "glee_setvotedspawnset", applyPendingSpawnSet )
hook.Add( "ShutDown", "glee_setvotedspawnset", applyPendingSpawnSet )
hook.Add( "MapVote_VoteStarted", "glee_setvotedspawnset", applyPendingSpawnSet )

function spawnSetVote:OnVoteEnd()
    local currVote = spawnSetVote.currVote
    if not validVote( currVote ) then return end

    local voteCounts = {}
    for name, _ in pairs( currVote.options ) do
        voteCounts[name] = 0

    end
    for _, name in pairs( currVote.votes ) do
        local old = voteCounts[name]
        voteCounts[name] = old + 1

    end

    local unvotedCounts = GAMEMODE.glee_UnvotedSpawnsetCounts
    for name, count in pairs( voteCounts ) do
        if count == 0 then
            unvotedCounts[name] = ( unvotedCounts[name] or 0 ) + 1

        end
    end

    spawnSetVote.winner = spawnSetVote:GetWinningKey( voteCounts )

    if spawnSetVote.winner == GAMEMODE:GetSpawnSet() then
        huntersGlee_AnnounceDramatic( player.GetAll(), 1001, 5, "Your Misery will remain; " .. GAMEMODE:GetPrettyNameOfSpawnSet( spawnSetVote.winner ) .. "..." )
        spawnSetVote.currVote = nil

        return

    end

    -- print in console!
    permaPrint( "GLEE: Misery vote is over, winner is, " .. spawnSetVote.winner )
    -- and in people's chat!
    GAMEMODE:SpeakAsHuntersGlee( "the Misery vote winner; " .. GAMEMODE:GetPrettyNameOfSpawnSet( spawnSetVote.winner ) )

    local _, currentSpawnSet = GAMEMODE:GetSpawnSet()

    if
        GAMEMODE:RoundState() == GAMEMODE.ROUND_ACTIVE
        and GAMEMODE:getRemaining( GAMEMODE.termHunt_roundBegunTime, CurTime() ) > 60
        and not currentSpawnSet.easy -- always allow switching if easy
        and GAMEMODE:DoesSpawnsetSuitMap( GAMEMODE:GetSpawnSetName() ) -- or if it can't spawn anything here, the round's dead anyway
        and GAMEMODE:DoesSpawnsetSuitPlayerCount( GAMEMODE:GetSpawnSetName() ) -- same if the players who made it playable have left

    then -- if round has properly started
        huntersGlee_AnnounceDramatic( player.GetAll(), 1001, 10, "The next Misery; " .. GAMEMODE:GetPrettyNameOfSpawnSet( spawnSetVote.winner ) .. "\nwill arrive upon round end..." )
        GAMEMODE.rtmWaitingForRoundEnd = spawnSetVote.winner

    else
        applyVotedSpawnSet( spawnSetVote.winner )

    end

    spawnSetVote.currVote = nil

end

function spawnSetVote:CancelVote()
    if not spawnSetVote.currVote then return end
    spawnSetVote.currVote = nil
    timer.Remove( "glee_spawnsetvote_end" )
    SetGlobal2Float( "glee_MiseryVoteEnd", 0 )

    net.Start( "glee_cancel_spawnsetvote" )
    net.Broadcast()

    permaPrint( "GLEE: The Misery vote was cancelled" )

end

-- the voters are gone, drop their vote, and any winner still waiting for round end
hook.Add( "huntersglee_emptyserver", "glee_reset_pendingmisery", function()
    spawnSetVote:CancelVote()
    GAMEMODE.rtmWaitingForRoundEnd = nil

end )

hook.Add( "glee_post_realcleanupmap", "glee_cancel_spawnsetvote", function()
    spawnSetVote:CancelVote()

end )

-- from cfc mapvote cause the code's clean and it handles every case
-- GIVE LOVE TO HMM
function spawnSetVote:GetWinningKey( tab )
    local highest = -math.huge
    local count = 0

    for _, v in pairs( tab ) do
        if v > highest then
            highest = v
            count = 1
        elseif v == highest then
            count = count + 1
        end
    end

    local desired = math.random( 1, count )
    local i = 0
    for k, v in pairs( tab ) do
        if v == highest then
            i = i + 1
        end
        if i == desired then
            return k
        end
    end

    return nil
end

concommand.Add( "glee_spawnset_castvote", function( ply, _, args, _ )
    spawnSetVote:RecieveVote( ply, args[1] )

end )
concommand.Add( "glee_spawnset_startvote", function( ply, _, args, _ )
    if IsValid( ply ) and not ply:IsAdmin() then return end
    spawnSetVote:BeginVote( args[1] )

end )

include( "sv_rtm.lua" )
