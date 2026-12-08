-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
terminator_Extras = terminator_Extras or {}

-- the strider's body, the forces on it, and how it moves from them
-- its legs are springs, held, they take its weight, bring its height in step with getting to the spot it's heading for, and carry it across toward it
-- damped hard it plants, quick it bounces, a foot it's leaving kicks off as it lifts, it's thrown, and its landing loads the next bound
-- nothing holding it, gravity has it, and it can't steer
-- the brain decides where it goes and how fast, sv_striderlegs.lua steps, this is what happens to the body in between
-- which way it turns is sv_striderorientation.lua's
--
-- body.Held( ent, now ) for how many feet are holding it, body.Move( ent, state, move ) once a think, from the brain
local body = terminator_Extras.glee_StriderBody or {}
terminator_Extras.glee_StriderBody = body

local legs = terminator_Extras.glee_StriderLegs
local cfg = terminator_Extras.glee_StriderCfg
local timing = terminator_Extras.glee_StriderTiming
local bodyCfg = cfg.Body
local footholdCfg = cfg.Foothold

local hipPos = legs.HipPos

--[[------------------------------------
    Carrying the body
    the legs carry the body, it only moves as fast as its planted feet let it
    moving over a planted foot crosses its leg under the body, so that slows it too, until the foot steps back out
    a planted foot only holds while its leg reaches it, a stepping one never does
    held by fewer than its gait keeps down, it slows for the feet it's lost, until they catch up
--------------------------------------]]

-- crawlSpeedFloor, it never quite stops, a foot with nowhere better to step would hold it still forever
-- crawling, that foot overstretches, and then it steps anywhere, or lets go

-- a foot the body's flown out of reach of holds nothing, until the body comes back down to it
local function reaches( hip, def, foot )
    return hip:DistToSqr( foot ) <= def.reach * def.reach

end

--[[---
    body.Holding
    @desc Whether foot i holds the body up, planted, and in reach.
    @param ent Entity
    @param i number
    @param now number
    @return bool
---]]
function body.Holding( ent, i, now )
    local foot = legs.PlantedFoot( ent, i, now )
    if not foot then return false end
    local def = legs.Defs[i]
    return reaches( hipPos( ent, def ), def, foot )

end

--[[---
    body.FootSlack
    @desc 1 while every planted foot its hips are moving away from has room to bend, down to 0 as one nears full reach.
    @param ent Entity
    @param holdsBackAtStretch number, where, of a leg's reach, a foot starts holding it back, see legs.Gait
    @param hipMove function( i, hip ), the way hip i is moving, nil when it isn't
    @return number, can go below 0, clamp it
---]]
function body.FootSlack( ent, holdsBackAtStretch, hipMove )
    local now = CurTime()
    local slack = 1
    for i, def in ipairs( legs.Defs ) do
        local foot = legs.PlantedFoot( ent, i, now )
        if not foot then continue end

        local hip = hipPos( ent, def )
        if not reaches( hip, def, foot ) then continue end
        local move = hipMove( i, hip )
        local fromFoot = hip - foot
        -- moving towards a foot gives it room, only the ones it's leaving behind hold it back
        if not move or fromFoot:Dot( move ) <= 0 then continue end

        local stretch = fromFoot:Length() / def.reach
        slack = math.min( slack, ( footholdCfg.tooStretched - stretch ) / ( footholdCfg.tooStretched - holdsBackAtStretch ) )

    end
    return slack

end

-- 1 while every planted foot the body's moving toward is clear of it, down to 0 as the body comes over it, see legs.Outward
-- measured across up, a foot further up a wall isn't under it
local function crossSlack( ent, moveDir, up )
    local now = CurTime()
    local center = ent:GetPos()
    local slack = 1
    for i, def in ipairs( legs.Defs ) do
        local foot = legs.PlantedFoot( ent, i, now )
        if not foot then continue end

        local hip = hipPos( ent, def )
        if not reaches( hip, def, foot ) then continue end

        local outward, clear = legs.Outward( center, hip, up )
        -- only moving toward a leg's side brings the body over its foot
        if not outward or moveDir:Dot( outward ) <= 0 then continue end

        slack = math.min( slack, ( foot - center ):Dot( outward ) / clear )

    end
    return slack

end

-- 1 while as many feet hold it as its gait keeps down, see the gait's feetLiftedAtOnce, less for each one short
-- a foot it's left out of reach holds nothing, so body.FootSlack never sees it, and it climbed a wall ~1400 past its feet on the street
local function heldSlack( held, gait )
    local needed = #legs.Defs - gait.feetLiftedAtOnce
    if needed <= 0 then return 1 end
    return held / needed

end

-- how fast the body can move this way, crawlSpeedFloor to 1, and what's slowing it most, for the debug overlay
-- move, body.Move's, held, how many feet hold it, see body.Held
local function speedFactor( ent, moveDir, move, held )
    local slack, why = body.FootSlack( ent, move.gait.leavingFootHoldsBackAtStretch, function() return moveDir end ), "a foot it's leaving"
    local cross = crossSlack( ent, moveDir, move.up )
    if cross < slack then slack, why = cross, "coming over a foot" end
    local heldBy = heldSlack( held, move.gait )
    if heldBy < slack then slack, why = heldBy, "too few feet down" end
    return math.Clamp( slack, bodyCfg.crawlSpeedFloor, 1 ), why

end

--[[---
    body.Held
    @desc How many feet are holding the body up, planted and in reach. None, and it's thrown, or falling.
    @param ent Entity
    @param now number
    @return number
---]]
function body.Held( ent, now )
    local count = 0
    for i in ipairs( legs.Defs ) do
        if body.Holding( ent, i, now ) then count = count + 1 end

    end
    return count

end

--[[------------------------------------
    The legs as springs
    held, the legs take its weight, and spring it along its support's up toward the height it should be at by now
    that's the spot's height, as far as it's come across toward it, not a measured one, near a wall the nearest surface is as often the wall as the floor
    across its support, the feet carry its velocity onto the brain's
    how damped the springs are is how quick it really is, calm they settle it without a bounce, flat out every landing rebounds
    a foot it's leaving kicks it up and on the moment it lifts, a quick spring carries that, out of reach of them all
    flat out the feet are slow to pull it back to the speed it means, so the kick's carried through the stride, a gallop
    then nothing holds it, gravity brings it down, and the spring catches the landing, loading the next bound
--------------------------------------]]

-- the kick is once a step, a standing push held it up 60 taller the whole time it ran, and it ran standing up
-- the spots are on a 35 unit lattice, the feet matching its speed smoothly keeps that grid out of how it moves

local slideTrResult = {}
local slideTrData = {
    start = Vector( 0, 0, 0 ),
    endpos = Vector( 0, 0, 0 ),
    mask = MASK_SOLID_BRUSHONLY,
    output = slideTrResult,
}

-- it's noclip, so with nothing holding it, it'd fall through the floor, it lands on the first brush it meets instead
local function slideOff( ent, velocity, dt )
    local myPos = ent:GetPos()
    slideTrData.start = myPos
    slideTrData.endpos = myPos + velocity * dt
    slideTrData.mins, slideTrData.maxs = ent:GetCollisionBounds()
    util.TraceHull( slideTrData )
    if not slideTrResult.Hit or slideTrResult.StartSolid then return end

    local into = velocity:Dot( slideTrResult.HitNormal )
    if into < 0 then velocity:Sub( slideTrResult.HitNormal * into ) end

end

-- whether a foot it's leaving behind, moving along moveDir, lifted off since the last think, the moment it pushes off
-- every step it sees is remembered in state.kickedFrom, so each kicks once
local function pushedOff( ent, state, moveDir, now )
    local kicked = false
    for i, def in ipairs( legs.Defs ) do
        if legs.IsDangling( ent, i ) or not legs.IsStepping( ent, i, now ) then continue end

        local start = legs.StepStart( ent, i )
        if state.kickedFrom[i] == start then continue end
        state.kickedFrom[i] = start

        local from = legs.FootPos( ent, i, start )
        local hip = hipPos( ent, def )
        if from and ( hip - from ):Dot( moveDir ) > 0 and reaches( hip, def, from ) then kicked = true end

    end
    return kicked

end

-- how high along up it should be by now, the spot's height, as far as it's come across toward it
-- aimed at the spot itself, at speed a spot up on a roof ~500 ahead lifted it there at once, legs straight, and it stalled
-- along the 3D line between, a spot straight below never got any closer, it hung over it
local function heightByNow( from, to, myPos, up )
    local fromTo = to - from
    local total = ( fromTo - up * fromTo:Dot( up ) ):Length()
    local toGo = to - myPos
    local left = ( toGo - up * toGo:Dot( up ) ):Length()
    local t = total < 1 and 1 or math.Clamp( 1 - left / total, 0, 1 )
    return from:Dot( up ) + fromTo:Dot( up ) * t

end

-- how far under where the springs pull it it is, along up, eased toward wantedUnder, as fast as it's moving across, a slope's worth, and leastHeightChangePerSecond on top
-- a spot straight above or below had all its height at once, the springs flung it up off its feet
-- kept as a point, state.springPoint, a height along up is a dot with the world position, its up wobbling a degree moved it tens of units, and it sank
-- nil, as it lands, it's wanted at once, the springs catching the landing load the next bound
local function easedUnder( state, myPos, up, wantedUnder, acrossSpeed, dt )
    local point = state.springPoint
    local under = point and ( point - myPos ):Dot( up ) or wantedUnder
    local most = ( bodyCfg.leastHeightChangePerSecond + acrossSpeed ) * dt
    under = under + math.Clamp( wantedUnder - under, -most, most )
    state.springPoint = myPos + up * under
    return under

end

--[[---
    body.Move
    @desc One think of the body moving, from the forces on it, see The legs as springs.
    @param ent Entity
    @param state table, the brain's, reads node, nodeFrom, held, weak and velocity, writes velocity, wantedSpeed and kickedFrom
        velocity isn't only this one's, kicks shove it too, see strider.ApplyKick
    @param move table
        up, Vector, its support's up
        gait, table, from legs.Gait
        drive, number, how fast the brain wants it going
        bounce, number, 0 to 1, how quick it really is, 0 at a walk, 1 flat out
        dt, number, seconds since the last
        waiting, bool, holding still where it is
        waitingDrop, number, 0 or less, while waiting, how far down along up it still crouches
    @return Vector, how fast its feet changed its velocity across, per second, it tips the body, see body.Turn
---]]
function body.Move( ent, state, move )
    local dt = move.dt
    local up = move.up
    local velocity = Vector( state.velocity )
    -- for drawBrain, what its feet carry it at, against what it's really doing, nil in the air
    state.wantedSpeed = nil
    local footPush = Vector( 0, 0, 0 )

    if state.held == 0 then
        velocity:Add( physenv.GetGravity() * dt )
        slideOff( ent, velocity, dt )
        state.springPoint = nil

    else
        local alongUp = velocity:Dot( up )
        local across = velocity - up * alongUp
        local wantedAcross = Vector( 0, 0, 0 )
        -- how far it is under where its legs hold it, along up
        local under = 0
        -- how freely its feet let it go, 0 when it's stopping, see speedFactor
        local free = 0

        local node = state.node
        local myPos = ent:GetPos()
        if move.waitingDrop < 0 then
            -- holding where it is across, crouching
            under = easedUnder( state, myPos, up, move.waitingDrop, 0, dt )

        elseif not node or move.waiting then
            -- holding where it is, it eases on from here when it goes
            state.springPoint = myPos

        else
            local toNode = node.pos - myPos
            local wantedUnder = heightByNow( state.nodeFrom or node.pos, node.pos, myPos, up ) - myPos:Dot( up )
            under = easedUnder( state, myPos, up, wantedUnder, across:Length(), dt )
            local toAcross = toNode - up * toNode:Dot( up )
            local dist = toAcross:Length()
            if dist > 0.001 then
                local dir = toAcross / dist
                local factor, slowedBy = speedFactor( ent, dir, move, state.held )
                free = factor
                state.wantedSpeed = math.min( move.drive * factor, dist / dt )
                state.slowedBy = factor < 1 and slowedBy or nil
                wantedAcross = dir * state.wantedSpeed
                if pushedOff( ent, state, dir, CurTime() ) then
                    alongUp = alongUp + bodyCfg.pushOffUpKick * move.bounce
                    -- on, only up to what its feet carry it at, every kick on top of the last ran it far past that
                    local short = state.wantedSpeed - across:Dot( dir )
                    across = across + dir * math.Clamp( short, 0, bodyCfg.pushOffForwardKick * move.bounce )

                end

            end
        end

        -- a kick's only carried while nothing's holding it back, feet it's running over brake it at once
        -- braking slow too, it ran over its own feet at a gallop, they bunched under it, and it stalled
        local match = Lerp( move.bounce * free, bodyCfg.calmFeetMatchPerSecond, bodyCfg.runningFeetMatchPerSecond )
        local carried = LerpVector( 1 - math.exp( -dt * match ), across, wantedAcross )
        -- legs only push so hard, eased alone it went from standing to flat out in about a second
        -- braking isn't held to it, its feet dig in
        if carried:LengthSqr() > across:LengthSqr() then
            local push = carried - across
            local most = bodyCfg.mostSpeedUpPerSecond * dt
            if push:LengthSqr() > most * most then
                push:Normalize()
                carried = across + push * most

            end
        end
        footPush = ( carried - across ) / dt
        across = carried
        -- weak, it bounces and sags, see strider.SetWeak
        local stiffness = Lerp( state.weak, bodyCfg.springStiffness, bodyCfg.weakSpringStiffness )
        local dampingShare = Lerp( state.weak, Lerp( move.bounce, bodyCfg.calmDamping, bodyCfg.runningDamping ), bodyCfg.weakDamping )
        local damping = dampingShare * 2 * math.sqrt( stiffness )
        alongUp = alongUp + ( stiffness * under - damping * alongUp ) * dt
        velocity = across + up * alongUp

    end

    state.velocity = velocity
    ent:SetLocalVelocity( velocity )
    return footPush

end
body.Move = timing.Wrap( "body.Move", body.Move )
