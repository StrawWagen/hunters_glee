-- The audio goggles' ears, serverside. init.lua includes this.
-- The terminator hearing system's listeners get a hint for every sound it hears: where it came from and what
-- made it. A player wearing a pair is one of those listeners, so the goggles hear what the bots hear.
-- A hint doesn't carry how loud the sound was, but the alerter writes the reach it worked out on the emitter
-- (term_LastSoundEmit.range) just before it tells the listeners, so it's read off that here.
-- cl_listen.lua works out the bearing and the distance from what's sent and draws it.

local hasTerm = not not ( terminator_Extras and terminator_Extras.RegisterListener )

-- everything the ears catch is heard this much farther than the alerter itself would hear it
local hearingBoost = 30

-- a hint with no entity behind it (sound.Play) carries no reach on record; this is the alerter's reach for a
-- default-level sound, before the boost
local noEmitterRange = 1000

-- louder sounds make bigger blips, sized from the sound's own reach before the hearing boost: the boost
-- stretches how far the ears listen, not the sound itself, and scaling the blip by the boosted range pinned
-- every one of them to the cap. the footstep-to-explosion span is wide, so the scale is a square root: a
-- step stays tiny while a blast at the top of the reach comes out several times its size
local blipSizeFloor = 0.6
local blipSizeSpan = 2.8 -- added to the floor at full reach
local blipSizeNearReach = 400 -- reach below this is all floor
local blipSizeFullReach = 18000 -- reach at or above this is all span

local function blipSize( range )
    local share = math.Clamp( ( range - blipSizeNearReach ) / ( blipSizeFullReach - blipSizeNearReach ), 0, 1 )
    return blipSizeFloor + blipSizeSpan * math.sqrt( share )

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

local function sendTo( ply, key, source, range, baseRange )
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
        net.WriteFloat( blipSize( baseRange or range ) )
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
    local baseRange
    if IsValid( emitter ) then
        local last = emitter.term_LastSoundEmit
        baseRange = last and last.range

    end
    baseRange = baseRange or noEmitterRange

    local range = baseRange * hearingBoost
    if not worthSending( listener, source, range ) then return end
    sendTo( listener, cellKey( source ), source, range, baseRange )

end

-- The alerter checks each listener's distance against the sound's own reach before calling any listener, so
-- a listener outside that reach is never told: the boost above can only stretch a sound that already got
-- through, and distant footsteps stay unheard no matter how big it gets. These hooks watch the same sound
-- sources the alerter does and run the boosted reach check themselves.
local squareVarQuiet = 1.5
local squareVarLoud = 1.65

local function reachFromLevel( level )
    local square = level >= 80 and squareVarLoud or squareVarQuiet
    return math.Clamp( level ^ square, 5, 18000 )

end

local function boostToWearers( source, baseRange, emitter )
    if not source or not baseRange then return end
    local range = baseRange * hearingBoost
    if range < closest then return end

    for _, ply in ipairs( player.GetAll() ) do
        if IsValid( ply ) and ply.glee_ahd20_listening and ply ~= emitter
            and worthSending( ply, source, range ) then
            sendTo( ply, cellKey( source ), source, range, baseRange )

        end
    end
end

local heardClasses = {}

local function classHeard( entity )
    local class = entity:GetClass()
    local heard = heardClasses[class]
    if heard ~= nil then return heard end

    heard = string.StartWith( class, "item" ) or string.StartWith( class, "prop" )
        or string.StartWith( class, "player" ) or string.StartWith( class, "func" )
        or ( entity.IsNPC and entity:IsNPC() ) or ( entity.IsNextBot and entity:IsNextBot() )
        or ( entity.IsWeapon and entity:IsWeapon() )
    heardClasses[class] = heard
    return heard

end

hook.Add( "EntityEmitSound", "glee_ahd20_ears", function( soundDat )
    local entity = soundDat.Entity
    if not IsValid( entity ) or not classHeard( entity ) then return end

    local level = ( soundDat.SoundLevel or 0 ) * ( soundDat.Volume or 1 )
    if level <= 0 then return end

    boostToWearers( entity:GetPos(), reachFromLevel( level ), entity )

end )

hook.Add( "Term_SoundPlayHook", "glee_ahd20_ears", function( name, pos, level, _, volume )
    if not name or not pos then return end

    boostToWearers( pos, reachFromLevel( ( level or 75 ) * ( volume or 1 ) ) )

end )

local bulletRanges = {
    weapon_pistol = 7000,
    weapon_357 = 12000,
    weapon_smg1 = 7000,
    weapon_ar2 = 12000,
    weapon_shotgun = 8000,
}

hook.Add( "PostEntityFireBullets", "glee_ahd20_ears", function( entity, data )
    if not IsValid( entity ) then return end

    local weapon = entity.GetActiveWeapon and entity:GetActiveWeapon()
    local range = IsValid( weapon ) and bulletRanges[weapon:GetClass()]

    if not range then
        local damage = data.Damage > 0 and math.Round( data.Damage ) or 60
        local num = data.Num or 1
        if num > 1 then num = math.Clamp( data.Num / 2, 1, math.huge ) end

        range = math.Clamp( damage * num * 200, 3000, 10000 )

    end
    boostToWearers( data.Trace.StartPos, range, entity )

end )

hook.Add( "Term_SoundEmitHint", "glee_ahd20_ears", function( hint, pos, volume, _, owner )
    local combat = bit.band( hint, SOUND_COMBAT ) > 0
    local danger = bit.band( hint, SOUND_DANGER ) > 0
    if not combat and not danger then return end

    boostToWearers( pos, ( volume or 0 ) * 5, owner )

end )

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
