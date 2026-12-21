-- The audio goggles' ears, serverside. init.lua includes this.
-- The terminator hearing system's listeners get a hint for every sound it hears: where it came from and what
-- made it. A player wearing a pair is one of those listeners, so the goggles hear what the bots hear.
-- A hint doesn't carry how loud the sound was, but the alerter writes the reach it worked out on the emitter
-- (term_LastSoundEmit.range) just before it tells the listeners, so it's read off that here.
-- cl_listen.lua works out the bearing and the distance from what's sent and draws it.

local hasTerm = not not ( terminator_Extras and terminator_Extras.RegisterListener )

-- everything the ears catch is heard this much farther than the alerter itself would hear it
local hearingBoost = 100

-- a hint with no entity behind it (sound.Play) carries no reach on record; this is the alerter's reach for a
-- default-level sound, before the boost
local noEmitterRange = 1000

-- louder sounds make bigger blips
local function blipSize( range )
    return math.Clamp( range / 2500, 0.6, 1.6 )

end

-- sounds are lumped by where they were, never by what made them. anything in the same cell is the same blip,
-- so a run of footsteps or shots from one spot keeps one box on the lens instead of a pile of them
local cellSize = 64

local function cellKey( pos )
    return math.floor( pos.x / cellSize ) .. ":" .. math.floor( pos.y / cellSize )
        .. ":" .. math.floor( pos.z / cellSize )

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
    if not source then return end

    -- the alerter wrote what it worked out for this sound on the emitter, just before this call
    local range
    if IsValid( emitter ) then
        local last = emitter.term_LastSoundEmit
        range = last and last.range

    end
    range = ( range or noEmitterRange ) * hearingBoost

    if not worthSending( listener, source, range ) then return end
    sendTo( listener, cellKey( source ), source, range )

end

-- a player can be a listener, same as a bot: RegisterListener only asks for a valid entity
-- sound hints are matched against isTerminatorHunterChummy, and a player has none, so a player emitter would
-- read as a buddy and be skipped. false says "not on anyone's side" and leaves every other check as it was
local function listen( ply )
    if not hasTerm or not IsValid( ply ) or ply.glee_ahd20_listening then return end

    ply.glee_ahd20_listening = true
    ply.glee_ahd20_oldChummy = ply.isTerminatorHunterChummy
    ply.isTerminatorHunterChummy = false
    ply.SaveSoundHint = saveSoundHint
    terminator_Extras.RegisterListener( ply )

end

local function stopListening( ply )
    if not IsValid( ply ) or not ply.glee_ahd20_listening then return end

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

-- put on: the wearable calls this on the server as the goggles go on, see glee_wearing/sh_wearing.lua
function SWEP.SetupWear( wear )
    local ply = wear.wearer
    listen( ply )
    wear:OnRemove( function() stopListening( ply ) end )

    -- the ears have no hook of their own, so this only lets the wear notice it has been taken off
    wear:Hook( "Think", function() end )

end
