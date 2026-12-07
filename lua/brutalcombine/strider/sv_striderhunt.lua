terminator_Extras = terminator_Extras or {}

-- what the strider does about who it's hunting, the gunship's brain, walked
-- it never steps, it tells the brain where to head, what to face, and how angry and wary it is
-- see strider.SetCarrot, SetAim, SetLook, SetUrgency, SetPace and SetWary
--
-- it fights in phases, like the gunship, the body and its walking never do, they only ever weigh wants
--   idle, nobody to fight, it walks to the last valuable sound it heard, or stays put
--   stomp, prey, someone who can't hurt it, it stands tall and walks straight over them, through as many as it can
--   search, a threat it's lost, it goes where it last saw them, long gone, it homes straight in on them
--   duel, a threat it sees, it comes straight at them, ball gun blazing, crouched and wary, and looms over them
--     a vehicle, something big, or a group, it circles instead, the gunship's orbit, see sv_striderorbit.lua
-- any distance it keeps from a lone player makes it feel unthreatening, so it keeps none
-- the cannon's owed, not on a cooldown, see Owing a shot in sv_striderguns.lua
-- duelling, it leans the cannon their way, and the moment it has the shot it commits, plants, and fires
--
-- the e2 is the squad creator E2, its pacing and cues are the ones kept, see strider_lessons.md
--
-- start reading at hunt.Think, what it fights is sv_striderenemies.lua, how it circles sv_striderorbit.lua
local hunt = terminator_Extras.glee_StriderHunt
local combine = terminator_Extras.BrutalCombine
local guns = terminator_Extras.glee_StriderGuns
local strider = terminator_Extras.glee_Strider
local cfg = terminator_Extras.glee_StriderCfg
local huntCfg = cfg.Hunt
local spiteCfg = cfg.Spite
local turnCfg = cfg.Turn

--[[------------------------------------
    What it faces
    every look is a want with a weight, see What it wants to face in sv_striderorientation.lua
--------------------------------------]]

local bodyFront = Vector( 1, 0, 0 )

-- looking straight at them, heavy, a band let it stand 45 degrees off someone out in the open, and it looked lost
-- owed a shot, the cannon leans their way too, light, so it drifts onto the shot without stopping to set it up
-- nil pos lets them go
local function faceThreat( ent, pos, owed )
    strider.SetAim( ent, pos )
    strider.SetLook( ent, "look at", pos and { axis = bodyFront, pos = pos, weight = turnCfg.strongTurnRate } )
    strider.SetLook( ent, "cannon", ( pos and owed ) and { axis = guns.CannonForward, pos = pos, weight = turnCfg.gentleTurnRate } or nil )

end

-- prey's only worth a glance, it's walking over them, and never worth crouching to see
local function facePrey( ent, pos )
    strider.SetAim( ent, nil )
    strider.SetLook( ent, "look at", { axis = bodyFront, pos = pos, weight = turnCfg.gentleTurnRate } )
    strider.SetLook( ent, "cannon", nil )

end

-- committed, the cannon squared up to them, heavy, it only points where the body does
local function faceCannon( ent, pos )
    strider.SetAim( ent, pos )
    strider.SetLook( ent, "look at", nil )
    strider.SetLook( ent, "cannon", { axis = guns.CannonForward, pos = pos, weight = turnCfg.strongTurnRate } )

end

--[[------------------------------------
    Phases
--------------------------------------]]

local function setPhase( ent, state, phase )
    local was = state.phase
    if was == phase then return end
    state.phase = phase

    if phase == "idle" or phase == "stomp" then
        -- the duel's over, the next one starts its clock fresh, prey's for stomping, not shelling
        guns.EndDuel( state )
        hunt.ResetOrbit( state )

    elseif phase == "duel" then
        -- ducking out of sight, or putting the rpg away for a moment, doesn't reset the clock, only a fresh fight does
        if not state.cannonDueAt then guns.StartDuelClock( ent, state ) end
        -- the quiet gun has to go quiet again within this duel, or one long silence owes shot after shot
        state.lastBallShot = math.max( state.lastBallShot, CurTime() )

    end
end

--[[------------------------------------
    Stomping prey
    it doesn't circle what can't hurt it, it walks straight over them, and through as many as it can on the way
    the skewering's the legs' job, later, this only points it through them
--------------------------------------]]

-- distance from p to the segment a to b, across the world
local function flatDistToSegment( p, a, b )
    local ab = b - a
    ab.z = 0
    local ap = p - a
    ap.z = 0
    local lenSqr = ab:LengthSqr()
    local t = lenSqr > 0 and math.Clamp( ap:Dot( ab ) / lenSqr, 0, 1 ) or 0
    return ( ap - ab * t ):Length()

end

-- the line from here, through one of them and past, that goes over the most of them, nearest breaking ties
-- seenAt, where it last saw target, the rest only count where it sees them
local function stompLine( ent, state, target, seenAt )
    local myPos = ent:GetPos()
    local prey = { seenAt }
    for _, thing in ipairs( hunt.FightersAround( ent, state, seenAt, huntCfg.stompLineUpRadius ) ) do
        if thing ~= target and not hunt.IsThreat( thing ) and hunt.CanSee( ent, thing ) then prey[#prey + 1] = thing:GetPos() end

    end

    local best, bestCount, bestDist
    for _, pos in ipairs( prey ) do
        local to = pos - myPos
        to.z = 0
        local dist = to:Length()
        if dist < 1 then continue end

        local endPos = pos + to / dist * huntCfg.stompPastBy
        local count = 0
        for _, other in ipairs( prey ) do
            if flatDistToSegment( other, myPos, endPos ) < huntCfg.stompWidth then count = count + 1 end

        end
        if bestCount and ( count < bestCount or count == bestCount and dist >= bestDist ) then continue end
        best, bestCount, bestDist = endPos, count, dist

    end

    -- standing right on the only one, it carries on the way it faces
    return best or seenAt + ent:GetForward() * huntCfg.stompPastBy

end

local function stomp( ent, state, target )
    setPhase( ent, state, "stomp" )
    local sighting = combine.LastSighting( state, target )
    local seenAt = sighting and sighting.pos or target:WorldSpaceCenter()
    facePrey( ent, seenAt )

    local cur = CurTime()
    local line = state.stompCarrot
    if not line or cur > state.stompUntil or ent:GetPos():Distance2D( line ) < huntCfg.stompLineDoneWithin then
        line = stompLine( ent, state, target, seenAt )
        state.stompCarrot = line
        state.stompUntil = cur + huntCfg.stompLineSeconds

    end
    strider.SetCarrot( ent, line )

end

--[[------------------------------------
    Fighting a threat
--------------------------------------]]

-- the reasons a player gives it to shell them sooner than the clock
-- around, how many it'd fight within crowdRadius of them, them included
-- a third of its health lost is only noted once it's owed for it, a shot fired just before doesn't swallow it
local function oweForReasons( ent, state, around )
    local segmentDropped = combine.SegmentDropped( ent, state )
    local spiteful = state.spite >= spiteCfg.cannonAt
    local quiet = CurTime() - state.lastBallShot > huntCfg.quietGunSeconds
    local crowded = around >= huntCfg.crowdCount
    if not ( segmentDropped or spiteful or quiet or crowded ) then return end
    if guns.OweCannon( ent, state ) then combine.NoteSegment( ent, state ) end

end

-- a vehicle, something big, or a group, worth circling, the gunship's way, a lone player it walks straight into
local function worthCircling( target, around )
    if target:IsVehicle() or target:IsPlayer() and target:InVehicle() then return true end
    if ( target:OBBMaxs() - target:OBBMins() ):Length() > huntCfg.bigSize then return true end
    return around >= huntCfg.groupCount

end

local function fightThreat( ent, state, target, seen )
    local sighting = combine.LastSighting( state, target )
    local lostFor = sighting and CurTime() - sighting.time or math.huge
    local seenAt = sighting and sighting.pos or target:WorldSpaceCenter()

    if lostFor > huntCfg.searchSeconds then
        setPhase( ent, state, "search" )
        faceThreat( ent, seenAt, false )
        strider.SetCarrot( ent, target:GetPos() )
        return

    end

    local center = hunt.LeadPoint( seenAt, target )
    local around = #hunt.FightersAround( ent, state, seenAt, huntCfg.crowdRadius )
    local circling = worthCircling( target, around )
    if not seen then
        setPhase( ent, state, "search" )
        faceThreat( ent, seenAt, false )
        -- circling where it lost them peeks round corners, a lone player it goes to stand where they were
        strider.SetCarrot( ent, circling and hunt.OrbitCarrot( ent, state, center, false ) or seenAt )
        return

    end

    setPhase( ent, state, "duel" )
    oweForReasons( ent, state, around )
    if guns.CannonShotThere( ent, state, target ) then
        guns.StartCannon( ent, state, target )
        strider.SetCarrot( ent, nil )
        faceCannon( ent, seenAt )
        return

    end

    -- owed but too close to take it, the cannon doesn't tug at the body for a shot it won't fire
    faceThreat( ent, seenAt, guns.CannonOwed( state ) and guns.CannonInRange( ent, state, seenAt ) )
    -- straight at where they're going, close it settles right over them
    strider.SetCarrot( ent, circling and hunt.OrbitCarrot( ent, state, center, true ) or center )

end

--[[------------------------------------
    Deciding
--------------------------------------]]

-- a new target, or one well away from the last, gets the e2's alert, so does anyone back after it went idle
-- one near the last, it's switched between them, a cue of its own
local function notice( ent, state, target )
    local old = state.huntedTarget
    if old ~= target then
        if not IsValid( old ) or target:GetPos():Distance( state.huntedTargetPos ) > huntCfg.alertNewTargetFurtherThan then
            strider.TargetSpottedFX( ent )

        else
            strider.TargetSwitchFX( ent )

        end
        state.huntedTarget = target
        state.stompCarrot = nil

    end
    state.huntedTargetPos = target:GetPos()

end

local function idle( ent, state )
    if state.phase ~= "idle" then
        setPhase( ent, state, "idle" )
        -- whoever turns up next gets the alert, even the one it lost
        state.huntedTarget = nil
        faceThreat( ent, nil )
        strider.SetUrgency( ent, 0 )
        strider.SetPace( ent, 0 )
        strider.SetWary( ent, 0 )
        strider.SetCarrot( ent, nil )
        state.nextIdleCall = CurTime() + math.Rand( huntCfg.idleCallSeconds[1], huntCfg.idleCallSeconds[2] )

    end

    if CurTime() > state.nextIdleCall then
        state.nextIdleCall = CurTime() + math.Rand( huntCfg.idleCallSeconds[1], huntCfg.idleCallSeconds[2] )
        strider.IdleFX( ent )

    end

    local heardAt = state.heardAt
    if not heardAt then return end
    if ent:GetPos():Distance2D( heardAt ) < huntCfg.soundCheckedWithin then
        state.heardAt = nil
        strider.SetCarrot( ent, nil )
        return

    end
    strider.SetCarrot( ent, heardAt )

end

local function decide( ent, state, target, seen )
    if target then strider.SetPace( ent, hunt.Pace( ent, state, not seen ) ) end

    -- a shot it's committed to comes first, planted, until it's fired or lost it
    if state.cannon then
        local cannonTarget = state.cannon.target
        if not guns.CannonRoutine( ent, state ) then
            local sighting = combine.LastSighting( state, cannonTarget )
            strider.SetCarrot( ent, nil )
            if sighting then faceCannon( ent, sighting.pos ) end
            return

        end
    end

    if not target then
        idle( ent, state )
        return

    end

    notice( ent, state, target )
    state.heardAt = nil
    strider.SetUrgency( ent, hunt.Urgency( ent, state ) )

    local threat = hunt.IsThreat( target )
    strider.SetWary( ent, threat and 1 or 0 )
    if threat then
        fightThreat( ent, state, target, seen )

    else
        stomp( ent, state, target )

    end
end

--[[------------------------------------
    Cues
    what it lets slip, the e2's and npc_strider's
    badly hurt it sparks and groans, the next rocket might be the one
    losing a threat it calls out, so they know it's looking
--------------------------------------]]

local function hurtCues( ent )
    if ent:Health() >= ent:GetMaxHealth() * huntCfg.sparkBelowHealth then return end
    if math.random() < huntCfg.sparkChance then strider.HurtSparksFX( ent ) end
    if math.random() < huntCfg.groanChance then strider.HurtGroanFX( ent ) end

end

-- once each time it loses a threat, re-armed whenever it sees them
local function huntCall( ent, state, target, seen )
    if seen then
        state.huntCalled = false
        return

    end
    if state.huntCalled or state.phase ~= "search" then return end
    local sighting = combine.LastSighting( state, target )
    if not sighting or CurTime() - sighting.time < huntCfg.huntCallAfterSeconds then return end
    state.huntCalled = true
    strider.HuntCallFX( ent )

end

--[[------------------------------------
    Thinking
--------------------------------------]]

--[[---
    hunt.Setup
    @desc Gives a glee_strider its fight, its health, memory, orbit and guns, call once from its Initialize, after strider.Setup.
        Run again on one that has it, it only adds what's missing, so these files autorefresh onto striders already out.
    @param ent Entity
---]]
function hunt.Setup( ent )
    hunt.SetupStanding( ent )
    hunt.SetupEnemies( ent )
    guns.Setup( ent )
    hunt.SetupOrbit( ent )

    local state = ent.glee_StriderFight
    local fresh = {
        nextDecide = 0,
        phase = "idle",
        nextIdleCall = 0, -- see idle
        lastSegment = combine.HealthSegment( ent ),
    }
    for key, value in pairs( fresh ) do
        if state[key] == nil then state[key] = value end

    end
end

for _, ent in ipairs( terminator_Extras.glee_StriderLegs.All() ) do hunt.Setup( ent ) end

--[[---
    hunt.Think
    @desc Every think, before strider.Think. Decides every huntCfg.decideSeconds, the ball gun fires every think.
    @param ent Entity
---]]
function hunt.Think( ent )
    local state = ent.glee_StriderFight
    local cur = CurTime()
    if cur >= state.nextDecide then
        state.nextDecide = cur + huntCfg.decideSeconds
        state.target, state.seen = hunt.UpdateTarget( ent, state )
        decide( ent, state, state.target, state.seen )
        hurtCues( ent )
        if state.target then huntCall( ent, state, state.target, state.seen ) end

    end

    local target = state.target
    if not IsValid( target ) or target:Health() <= 0 then target = nil end
    guns.BallGunThink( ent, state, target, target and state.seen )

end
