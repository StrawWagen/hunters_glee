-- The audio goggles' ears, serverside. init.lua includes this.
-- the terminator hearing system's listeners get a hint for every sound it hears: where it came from and what
-- made it. a player wearing a pair is one of those listeners, so the goggles hear what the bots hear.
-- a hint doesn't carry how loud the sound was, but the alerter writes what it worked out on the emitter
-- (term_LastSoundEmit.range) just before it tells the listeners, so it's read off that here.
-- sounds with nothing behind them (a shot into a wall, a bullet hole, a sound.Play with no entity) never
-- reach the alerter, so those are caught directly and sent the same way. cl_listen.lua works out the bearing
-- and the distance from what's sent and draws it.

local listenClass = "glee_nvg_ahd20"

local hasTerm = not not ( terminator_Extras and terminator_Extras.RegisterListener )

-- the players wearing a pair right now, refreshed twice a second rather than walked on every sound
local wearers = {}

-- how far a sound carries, in units, from the level times the volume. the alerter's own scale,
-- so a hint and a caught sound of the same loudness read the same
local squareInternal = 1.5
local squareInternalLoud = 1.65
local loudLevel = 80

-- everything the ears catch is heard this much farther than the alerter itself would hear it
local hearingBoost = 10

local function carryRange( loudness )
    local exponent = loudness >= loudLevel and squareInternalLoud or squareInternal
    return math.Clamp( loudness ^ exponent, 5, 18000 )

end

-- louder sounds make bigger blips
local function blipSize( range )
    return math.Clamp( range / 2500, 0.6, 1.6 )

end

-- sounds are lumped by where they were, never by what made them. anything in the same cell is the same blip,
-- so a run of footsteps or shots from one spot keeps one box on the lens instead of a pile of them
local cellSize = 64

local function cellKey( pos )
    return math.floor( pos.x / cellSize ) .. ":" .. math.floor( pos.y / cellSize ) .. ":" .. math.floor( pos.z / cellSize )

end

-- per listener, per cell, the last time it was sent. a crowd of footsteps doesn't fill the wire,
-- and a sound that got through still holds its contact on the lens
local lastSent = setmetatable( {}, { __mode = "k" } )
local sendEvery = 0.1

local function sendTo( ply, key, source, range )
    local heardAt = lastSent[ply]
    if not heardAt then
        heardAt = {}
        lastSent[ply] = heardAt

    end

    local now = CurTime()
    if ( heardAt[key] or 0 ) + sendEvery > now then return end
    heardAt[key] = now
    if not IsValid( ply ) then return end

    net.Start( "glee_ahd20_sound" )
        net.WriteString( key )
        net.WriteVector( source )
        net.WriteFloat( range )
        net.WriteFloat( blipSize( range ) )
    net.Send( ply )

end

-- their own footsteps and gun are too close to be worth showing
local closest = 100

local function worthSending( ply, source, range )
    local offset = ply:EyePos() - source
    local distance = offset:Length()
    if distance < closest then return end
    return distance <= range

end

-- the alerter asks every listener for this, on the listener's own table, see RegisterListener in terminator_alerter
local function saveSoundHint( listener, source, valuable, emitter )
    local wep = wearers[listener]
    if not wep or not wep:GetListenOn() then return end
    if not source then return end

    -- the alerter wrote what it worked out for this sound on the emitter, just before this call
    local range
    if IsValid( emitter ) then
        local last = emitter.term_LastSoundEmit
        range = last and last.range

    end
    range = range or carryRange( 75 ) -- a hint with nothing behind it has no level on record
    range = range * hearingBoost

    if not worthSending( listener, source, range ) then return end
    sendTo( listener, cellKey( source ), source, range )

end

-- a player can be a listener, same as a bot: RegisterListener only asks for a valid entity
-- sound hints are matched against isTerminatorHunterChummy, and a player has none, so a player emitter would
-- read as a buddy and be skipped. false says "not on anyone's side" and leaves every other check as it was
local function listen( ply )
    if not hasTerm or ply.glee_ahd20_listening then return end

    ply.glee_ahd20_listening = true
    ply.glee_ahd20_oldChummy = ply.isTerminatorHunterChummy
    ply.isTerminatorHunterChummy = false
    ply.SaveSoundHint = saveSoundHint
    terminator_Extras.RegisterListener( ply )

end

local function stopListening( ply )
    if not ply.glee_ahd20_listening then return end

    ply.glee_ahd20_listening = nil
    ply.SaveSoundHint = nil
    ply.isTerminatorHunterChummy = ply.glee_ahd20_oldChummy
    ply.glee_ahd20_oldChummy = nil
    ply.term_IsListening = nil

    local listeners = terminator_Extras and terminator_Extras.listeners
    if listeners then
        for i = #listeners, 1, -1 do
            if listeners[i] == ply then table.remove( listeners, i ) end

        end
    end
    ply:RemoveCallOnRemove( "terminator_cleanupsoundlisteners" )

end

timer.Create( "glee_ahd20_wearers", 0.5, 0, function()
    table.Empty( wearers )
    for _, ply in ipairs( player.GetAll() ) do
        local wep
        for _, worn in ipairs( ply:GetWeapons() ) do
            if worn:GetClass() == listenClass then
                wep = worn
                break

            end
        end
        if wep then
            wearers[ply] = wep
            listen( ply )

        else
            stopListening( ply )

        end
    end
end )

-- the classes the alerter passes on itself, see its EntityEmitSound hook. anything with one of these behind
-- it is left to it, so the same sound never gets sent twice
local function termHandles( ent )
    if not hasTerm then return false end

    local class = ent:GetClass()
    if string.StartWith( class, "item" ) or string.StartWith( class, "prop" )
        or string.StartWith( class, "player" ) or string.StartWith( class, "func" ) then
        return true

    end
    return ent:IsNPC() or ent:IsNextBot() or ent:IsWeapon()

end

hook.Add( "EntityEmitSound", "glee_ahd20_ears", function( soundData )
    if next( wearers ) == nil then return end

    local ent = soundData.Entity
    if IsValid( ent ) and termHandles( ent ) then return end

    local loudness = ( soundData.SoundLevel or 75 ) * ( soundData.Volume or 1 )
    if loudness <= 0 then return end

    -- everything else the server plays: props, dropped items, bullet holes, the world's own noises
    local source = soundData.Pos
    if not source or source:IsZero() then
        if not IsValid( ent ) then return end
        source = ent:GetPos()

    end

    local range = carryRange( loudness ) * hearingBoost
    local key = cellKey( source )

    for ply, wep in pairs( wearers ) do
        if wep:GetListenOn() and worthSending( ply, source, range ) then
            sendTo( ply, key, source, range )

        end
    end
end )
