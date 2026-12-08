terminator_Extras = terminator_Extras or {}

-- the strider's guns, fired from the server, where they sit and how far they turn are in sh_striderguns.lua
-- the ball gun fires bursts, the first half walking in onto them, the second half on them, brutal, not valve's last few
-- each burst goes to someone else it can see, and someone who just ducked out of sight gets their cover shot up
-- every round's airboat damage, with nobody it can see to shoot, it shoots down the rocket coming at it
-- the warp cannon is a glee_warpcannon, the gunship's belly cannon is one too, this is the strider's side of it
-- it's owed a shot, it takes it the moment it has it, plants, charges, fires, and the shot shoves its body back into its legs
--
-- guns.BallGunThink every think, the cannon's owing, guns.CannonShotThere, guns.StartCannon and guns.CannonRoutine from the hunt
-- the e2 is the squad creator E2, its pacing and telegraph are the ones kept, see strider_lessons.md
local hunt = terminator_Extras.glee_StriderHunt
local combine = terminator_Extras.BrutalCombine
local guns = terminator_Extras.glee_StriderGuns
local strider = terminator_Extras.glee_Strider
local legs = terminator_Extras.glee_StriderLegs
local cfg = terminator_Extras.glee_StriderCfg
local timing = terminator_Extras.glee_StriderTiming
local ballGunCfg = cfg.BallGun
local cannonCfg = cfg.Cannon
local spiteCfg = cfg.Spite

--[[------------------------------------
    The ball gun
--------------------------------------]]

-- aimed at aimPos, does the head reach it, and from where it'd fire
local function ballGunReach( ent, aimPos )
    local pivot = ent:LocalToWorld( guns.BallGunPivot )
    local dir = aimPos - pivot
    dir:Normalize()
    local localDir = ent:WorldToLocal( ent:GetPos() + dir )
    return guns.BallGunReaches( localDir ), pivot + dir * guns.BarrelLength, dir

end

-- the ball gun on aimPos, nil to let it go back to rest, only sent when it's moved
local function sendBallGunAim( ent, aimPos )
    if not aimPos then
        if ent:GetBallGunAiming() then ent:SetBallGunAiming( false ) end
        return

    end
    if not ent:GetBallGunAiming() then ent:SetBallGunAiming( true ) end
    if ent:GetBallGunAim():DistToSqr( aimPos ) > 16 then ent:SetBallGunAim( aimPos ) end

end

local sightTrResult = {}
local sightTrData = { mask = MASK_SHOT, output = sightTrResult }

-- whether a round from muzzle reaches victim, props count, a player's vehicle is them
-- if not, how deep behind what's in the way they are
local function shotSees( ent, muzzle, victim )
    sightTrData.start = muzzle
    sightTrData.endpos = victim:WorldSpaceCenter()
    sightTrData.filter = ent
    util.TraceLine( sightTrData )
    local hit = sightTrResult.Entity
    if not sightTrResult.Hit or hit == victim then return true end
    if IsValid( hit ) and victim:IsPlayer() and hit == victim:GetVehicle() then return true end
    local hitPos = sightTrResult.HitPos
    return false, victim:NearestPoint( hitPos ):Distance( hitPos )

end

-- who the next burst goes to, someone a round reaches, props and all, that the head reaches
-- not the last burst's if there's anyone else, nearest first
local function pickVictim( ent, state )
    local eyePos = hunt.EyePos( ent )
    local best, bestDist, bestRepeat
    for _, thing in ipairs( hunt.FightersAround( ent, state, eyePos, ballGunCfg.range ) ) do
        local center = thing:WorldSpaceCenter()
        local dist = eyePos:Distance( center )
        local isRepeat = thing == state.lastVictim
        if best and ( isRepeat and not bestRepeat or isRepeat == bestRepeat and dist >= bestDist ) then continue end
        local reaches, muzzle = ballGunReach( ent, center )
        if not reaches or not shotSees( ent, muzzle, thing ) then continue end
        best, bestDist, bestRepeat = thing, dist, isRepeat

    end
    return best

end

-- a burst at victim, opening off to the side and under them, a new one only gets going after lockOnSeconds
local function startBurst( ent, state, victim, cur )
    local center = victim:WorldSpaceCenter()
    local across = ( center - hunt.EyePos( ent ) ):Cross( Vector( 0, 0, 1 ) )
    across:Normalize()
    local side = math.Rand( ballGunCfg.stitchSide[1], ballGunCfg.stitchSide[2] ) * ( math.random( 0, 1 ) == 0 and -1 or 1 )
    local under = math.Rand( ballGunCfg.stitchUnder[1], ballGunCfg.stitchUnder[2] )
    state.burst = {
        victim = victim,
        anchor = across * side - Vector( 0, 0, under ),
        seenAt = center, -- the last place a round reached them, see keepSight
    }
    if state.lockedOn ~= victim then
        state.lockedOn = victim
        state.nextShot = math.max( state.nextShot, cur + ballGunCfg.lockOnSeconds )

    end
end

-- a burst at someone it just lost, up over where they went, it holds still there, they're behind it
local function startSuppressing( state, sighting )
    local over = Vector( 0, 0, math.Rand( ballGunCfg.suppressOver[1], ballGunCfg.suppressOver[2] ) )
    local side = VectorRand() * ballGunCfg.suppressSide
    side.z = 0
    state.burst = { pos = sighting.pos + over + side }

end

-- where this shot of the burst goes, the first half walks from the anchor onto them, the second half's on them
-- a rocket's straight on it, the rounds are hitscan
-- lost behind cover, where it last saw them, see keepSight
local function burstAim( state )
    local burst = state.burst
    if burst.rocket then return burst.rocket:WorldSpaceCenter() end
    if burst.pos then return burst.pos end
    if burst.suppressing then return burst.seenAt end
    local total = burst.total
    local walked = math.max( 1 - ( total - state.shotsLeft ) / ( total * 0.5 ), 0 )
    return burst.victim:WorldSpaceCenter() + burst.anchor * walked

end

-- which third of its health its bursts are sized and spaced by, see hunt.Segment
-- lining up the cannon it never goes full auto, it fires as a tier up
local function gunSegment( ent, state )
    local segment = hunt.Segment( ent, state )
    if state.cannon then return math.max( segment, 2 ) end
    return segment

end

-- a rocket's burst isn't fighting back, it leaves who's next and its spite alone
-- nearly dead it never stops, bursts back to back spent its spite before it ever got a cannon shot, so they're free
local function endBurst( ent, state, cur )
    local burst = state.burst
    local segment = gunSegment( ent, state )
    state.burst = nil
    state.shotsLeft = 0
    state.nextShot = cur + ballGunCfg.burstGapSeconds[segment]
    if burst.rocket then return end
    state.lastVictim = burst.victim
    if segment > 1 then combine.SpendSpite( state, spiteCfg.perBurst ) end

end

-- mid burst, does a round still reach its victim, false once they're lost
-- seen, it follows them, just behind cover, it suppresses where it last saw them, the cover takes it
-- deep behind it, they're gone, the burst ends, following them through the wall showed everyone where they hid
local function keepSight( ent, burst )
    local victim = burst.victim
    local _, muzzle = ballGunReach( ent, victim:WorldSpaceCenter() )
    local seen, depth = shotSees( ent, muzzle, victim )
    if seen then
        burst.suppressing = false
        burst.seenAt = victim:WorldSpaceCenter()
        return true

    end
    if depth > ballGunCfg.lostDeeperThan then return false end
    burst.suppressing = true
    return true

end

-- what it's shooting at is dead or gone
local function burstLost( burst )
    if burst.rocket then return not IsValid( burst.rocket ) end
    return burst.victim and ( not IsValid( burst.victim ) or burst.victim:Health() <= 0 )

end

--[[---
    guns.BallGunThink
    @desc Every think, a burst at a time, each at someone else it sees, with nobody, the rocket coming at it, see hunt.WatchRockets, or up where target just went.
        Nearly dead, the rocket comes first.
        Notes state.lastBallShot when it's shooting at someone it sees, the hunt owes the cannon when it's gone quiet.
    @param ent Entity
    @param state table, its fight state
    @param target Entity or nil, who it's fighting
    @param seen bool, whether it sees them right now
---]]
function guns.BallGunThink( ent, state, target, seen )
    local cur = CurTime()
    local sighting = target and combine.LastSighting( state, target )
    local burst = state.burst
    -- nearly dead, the next rocket could finish it, it comes before anyone, it breaks off a burst for one
    local rocketFirst = IsValid( state.incomingRocket ) and combine.HealthSegment( ent ) == 1
    if burst and ( burstLost( burst ) or rocketFirst and not burst.rocket ) then
        endBurst( ent, state, cur )
        burst = nil

    end
    -- shooting up where they went, and they're back, it drops it and goes for them, no gap, it never stopped firing
    if burst and burst.pos and seen then
        state.burst = nil
        state.shotsLeft = 0
        burst = nil

    end

    if not burst and cur >= state.nextShot then
        local victim = not rocketFirst and target and pickVictim( ent, state )
        if victim then
            startBurst( ent, state, victim, cur )

        elseif IsValid( state.incomingRocket ) then
            -- nobody it can shoot, the enemy's far off or out of sight, or it's nearly dead, it shoots the rocket down
            -- no lock on, a rocket's there in a second or two
            state.burst = { rocket = state.incomingRocket }

        elseif sighting and not seen and cur - sighting.time < ballGunCfg.suppressSeconds then
            startSuppressing( state, sighting )

        else
            -- nobody it can hit, it looks again shortly, not every think
            state.nextShot = cur + ballGunCfg.lookAgainSeconds

        end
        burst = state.burst
        if burst then
            burst.total = ballGunCfg.shots[gunSegment( ent, state )]
            state.shotsLeft = burst.total
            -- someone who's gone where the head can't turn, it gives up on them, rather than hold the gun forever
            burst.giveUpAt = math.max( state.nextShot, cur ) + burst.total * ballGunCfg.shotSeconds + 1

        end

    end

    if not burst then
        sendBallGunAim( ent, sighting and sighting.pos or ( seen and target:WorldSpaceCenter() ) )
        return

    end

    local aimPos = burstAim( state )
    sendBallGunAim( ent, aimPos )
    if cur > burst.giveUpAt then
        endBurst( ent, state, cur )
        return

    end
    if cur < state.nextShot then return end
    -- checked each shot, not each think
    if burst.victim then
        if not keepSight( ent, burst ) then
            endBurst( ent, state, cur )
            return

        end
        aimPos = burstAim( state )

    end

    local reaches, muzzle, dir = ballGunReach( ent, aimPos )
    if not reaches or muzzle:Distance( aimPos ) > ballGunCfg.range then return end

    strider.FireGunShot( ent, muzzle, dir )
    -- only shots at someone it sees, a gun chewing up their cover is still quiet, see quietGunSeconds
    if burst.victim and not burst.suppressing then state.lastBallShot = cur end
    state.shotsLeft = state.shotsLeft - 1
    state.nextShot = cur + ballGunCfg.shotSeconds
    if state.shotsLeft <= 0 then endBurst( ent, state, cur ) end

end
guns.BallGunThink = timing.Wrap( "guns.BallGunThink", guns.BallGunThink )

--[[------------------------------------
    The warp cannon
    it only points where the body does, the hunt turns the cannon's own axis square to them while it lines up
    it doesn't need to be exact, a shot within aimWithinDegrees of the way it points still goes
--------------------------------------]]

local function cannonMuzzle( ent )
    return ent:LocalToWorld( guns.CannonMuzzle )

end

local function cannonDir( ent )
    local dir = Vector( guns.CannonForward )
    dir:Rotate( ent:GetAngles() )
    return dir

end

-- past aimWithinDegrees, it's pointed at the edge of the cone instead
local function clampToCone( ent, dir )
    local axis = cannonDir( ent )
    local along = axis:Dot( dir )
    local cone = math.rad( cannonCfg.aimWithinDegrees )
    if along >= math.cos( cone ) then return dir end

    local across = dir - axis * along
    if across:LengthSqr() < 0.0001 then across = ent:GetUp() end
    across:Normalize()
    return axis * math.cos( cone ) + across * math.sin( cone )

end

local hullMaxs = Vector( 20, 20, 20 )
local shotTrData = {
    mask = MASK_SHOT,
    mins = -hullMaxs,
    maxs = hullMaxs,
}

-- where a shot aimed at aimPos would land, and what it'd hit
local function cannonShotTrace( ent, aimPos, filter )
    local muzzle = cannonMuzzle( ent )
    local dir = clampToCone( ent, ( aimPos - muzzle ):GetNormalized() )
    shotTrData.start = muzzle
    shotTrData.endpos = muzzle + dir * 40000
    shotTrData.filter = filter or ent
    return util.TraceHull( shotTrData )

end

local function tooOld( sighting )
    return CurTime() - sighting.time > cannonCfg.staleSightingSeconds

end

--[[---
    guns.CannonInRange
    @desc Whether it'd shell someone at aimPos, not too far, and not too close unless it's nearly dead or spiteful.
        Up close is for stomping.
    @param ent Entity
    @param state table, its fight state
    @param aimPos Vector
    @return bool
---]]
function guns.CannonInRange( ent, state, aimPos )
    local dist = cannonMuzzle( ent ):Distance( aimPos )
    if dist > cannonCfg.furthest then return false end
    if dist >= cannonCfg.closest then return true end
    return combine.HealthSegment( ent ) == 1 or state.spite >= spiteCfg.cannonAt

end

-- facing them near enough, and the shot would really land on them
local function linedUp( ent, aimPos )
    local toAim = ( aimPos - cannonMuzzle( ent ) ):GetNormalized()
    if cannonDir( ent ):Dot( toAim ) < math.cos( math.rad( cannonCfg.aimWithinDegrees ) ) then return false end
    return cannonShotTrace( ent, aimPos ).HitPos:Distance( aimPos ) < cannonCfg.landWithin

end

--[[------------------------------------
    Owing a shot
    the gunship's and the e2's pacing, the cannon isn't on a cooldown, it's owed
    fighting a threat, a shot comes due on the duel clock, slow, the big shot's punctuation, not a rhythm
    the hunt can make one due now, for a reason the player caused, see sv_striderhunt.lua
    owed, it keeps pressing them and leans the cannon their way, it never stops to set one up
    it only commits once the shot's already there, that's when it plants, and the telegraph sounds
--------------------------------------]]

--[[---
    guns.StartDuelClock
    @desc It's started duelling a threat, a shot comes due cannonCfg.duelSecondsPerShot from now.
    @param ent Entity
    @param state table, its fight state
---]]
function guns.StartDuelClock( ent, state )
    state.cannonDueAt = CurTime() + cannonCfg.duelSecondsPerShot[combine.HealthSegment( ent )]

end

--[[---
    guns.EndDuel
    @desc The fight's over, nothing's owed, and the next duel starts its clock fresh.
    @param state table, its fight state
---]]
function guns.EndDuel( state )
    state.cannonDueAt = nil
    state.cannonOwed = false

end

--[[---
    guns.OweCannon
    @desc A shot's due now, whatever the clock says, unless it's barely fired the last, see cannonCfg.soonestAfterShotSeconds.
        Weakened, it doesn't wait, see hunt.Weakened.
    @param ent Entity
    @param state table, its fight state
    @return bool, whether it's owed now
---]]
function guns.OweCannon( ent, state )
    local tooSoon = CurTime() < state.lastCannonAt + cannonCfg.soonestAfterShotSeconds[combine.HealthSegment( ent )]
    if tooSoon and not state.weakened then return false end
    state.cannonOwed = true
    return true

end

--[[---
    guns.CannonOwed
    @desc Whether it's owed a shot, the duel clock's run out, or the hunt's made one due.
    @param state table, its fight state
    @return bool
---]]
function guns.CannonOwed( state )
    return state.cannonOwed or state.cannonDueAt ~= nil and CurTime() >= state.cannonDueAt

end

--[[---
    guns.CannonShotThere
    @desc Owed a shot at target, and it's already got it, seen just now, in range, the cannon near enough on them, and it'd land.
    @param ent Entity
    @param state table, its fight state
    @param target Entity
    @param lastSpot bool, a blast where it last saw them, however long ago, once a sighting, see guns.StartCannon
    @return bool
---]]
function guns.CannonShotThere( ent, state, target, lastSpot )
    if state.cannon or not guns.CannonOwed( state ) then return false end
    if CurTime() < ( state.cannonRetryAt or 0 ) then return false end
    local sighting = combine.LastSighting( state, target )
    if not sighting then return false end
    if lastSpot then
        if sighting.blasted then return false end

    elseif tooOld( sighting ) then
        return false

    end
    if not guns.CannonInRange( ent, state, sighting.pos ) then return false end
    return linedUp( ent, sighting.pos )

end

--[[------------------------------------
    Taking the shot
    committed, it squares up, digs its feet in, charges, fires, and takes the kick
    the shot's its own from then, the e2's bullseye, it lives for the commit
    the one who earned it is who it's for, it follows them while it sees them, and holds on where they were when it doesn't
    the hunt switching to someone else, or the sighting going stale, doesn't call it off
    once it's fired, that sighting's blasted, it never shells that spot again, they're not there
--------------------------------------]]

-- thrown back along the shot, kicked at the muzzle, under its front, so it rears back
local function cannonRecoil( ent, shotDir )
    strider.ApplyKick( ent, {
        at = cannonMuzzle( ent ),
        push = -shotDir * cannonCfg.recoilKick,
        rock = -shotDir * cannonCfg.recoilRock,
        braceSeconds = cannonCfg.recoilBraceSeconds,
    } )

end

-- what it braces for, from squaring up to the end of its recovery
local function expectRecoil( ent )
    strider.ExpectForce( ent, "cannon", -cannonDir( ent ) * cannonCfg.recoilKick, #legs.Defs )

end

-- what glee_warpcannon asks
local striderGun = {
    cfg = cannonCfg,
    MuzzlePos = cannonMuzzle,
    ShotTrace = cannonShotTrace,
    Recoil = cannonRecoil,
}

--[[---
    guns.StartCannon
    @desc Commits to a shot at target, the cannon glows small from the moment it's committed, as a warning, see guns.CannonRoutine.
    @param ent Entity
    @param state table, its fight state
    @param target Entity
---]]
function guns.StartCannon( ent, state, target )
    local cannon = ents.Create( "glee_warpcannon" )
    if IsValid( cannon ) then
        cannon:SetOwner( ent )
        cannon:SetPos( cannonMuzzle( ent ) )
        cannon:SetParent( ent )
        cannon.target = target
        cannon.gun = striderGun
        cannon:Spawn()

    end

    local sighting = combine.LastSighting( state, target )
    state.cannon = {
        target = target,
        sighting = sighting, -- the one it's aimed from, blasted once it's fired
        aimPos = sighting.pos,
        cannon = cannon,
        giveUpTime = CurTime() + cannonCfg.squareUpGiveUpSeconds,
    }
    strider.CannonCommitFX( ent )

end

-- paid, the next one's on the duel clock
local function finish( ent, state )
    strider.ExpectForce( ent, "cannon", nil )
    state.cannon.sighting.blasted = true
    state.cannon = nil
    state.cannonOwed = false
    state.lastCannonAt = CurTime()
    guns.StartDuelClock( ent, state )

end

-- the shot's still owed, it takes the next one it gets, the e2 never dropped a shot it couldn't take
local function giveUp( ent, state )
    strider.ExpectForce( ent, "cannon", nil )
    SafeRemoveEntity( state.cannon.cannon )
    state.cannon = nil
    state.cannonRetryAt = CurTime() + cannonCfg.retrySeconds
    return "gaveup"

end

--[[---
    guns.CannonRoutine
    @desc Once a decide, while there's a shot on. Starts the charge once it's lined up, gives up if it never is, or they die before it fires.
        Aims where it last saw the one it's for, state.cannon.aimPos, see Taking the shot.
    @param ent Entity
    @param state table, its fight state
    @return string or nil, "done" once it's fired, "gaveup" if it lost the shot, still owed, nil while it's lining up or charging
---]]
function guns.CannonRoutine( ent, state )
    local routine = state.cannon
    local target = routine.target
    local cannon = routine.cannon
    if not IsValid( cannon ) then return giveUp( ent, state ) end
    -- dead mid charge too, it'd only shell their corpse
    if not cannon:GetFired() and ( not IsValid( target ) or target:Health() <= 0 ) then return giveUp( ent, state ) end

    if not cannon:IsCharging() then
        if CurTime() > routine.giveUpTime then return giveUp( ent, state ) end
        -- seen again, it follows them
        local sighting = combine.LastSighting( state, target )
        if sighting and sighting.time > routine.sighting.time then
            routine.sighting = sighting
            routine.aimPos = sighting.pos

        end
        local aimPos = routine.aimPos
        if not guns.CannonInRange( ent, state, aimPos ) then return giveUp( ent, state ) end
        -- square first, then the hold, the hold doesn't restart if it drifts a little, the cannon tracks them from here
        if not routine.squaredAt then
            local toAim = ( aimPos - cannonMuzzle( ent ) ):GetNormalized()
            if cannonDir( ent ):Dot( toAim ) < math.cos( math.rad( cannonCfg.squareWithinDegrees ) ) then return end
            routine.squaredAt = CurTime()
            strider.CannonBraceFX( ent )
            -- committed now, it has however long its feet take to come down, three impales back to back
            routine.giveUpTime = routine.squaredAt + cannonCfg.braceGiveUpSeconds

        end
        -- square, it impales every foot for the kick, and holds until enough are in, that's the telegraph
        -- the last is still coming down as it charges
        expectRecoil( ent )
        if CurTime() < routine.squaredAt + cannonCfg.braceSeconds or strider.ImpaledFeet( ent ) < cannonCfg.impaledFeetToFire or not linedUp( ent, aimPos ) then return end

        -- the cannon plays the charge itself
        cannon:StartCharge( aimPos )
        return

    end

    -- the afterglow plays out on its own, it's free to move on a moment after the shot's landed
    if not cannon:GetFired() then
        expectRecoil( ent )
        return

    end
    routine.firedAt = routine.firedAt or CurTime()
    if CurTime() < routine.firedAt + cannonCfg.recoverSeconds then return end

    finish( ent, state )
    combine.SpendSpite( state, spiteCfg.perCannon )
    return "done"

end

--[[---
    guns.Setup
    @desc Its guns' timing, from hunt.Setup, only adds what's missing.
    @param ent Entity
---]]
function guns.Setup( ent )
    local state = ent.glee_StriderFight or {}
    ent.glee_StriderFight = state
    local fresh = {
        shotsLeft = 0, -- of the ball gun's burst
        nextShot = 0,
        cannonOwed = false, -- see Owing a shot
        lastCannonAt = 0,
        lastBallShot = 0,
    }
    for key, value in pairs( fresh ) do
        if state[key] == nil then state[key] = value end

    end
end

for _, ent in ipairs( terminator_Extras.glee_StriderLegs.All() ) do guns.Setup( ent ) end
