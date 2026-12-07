terminator_Extras = terminator_Extras or {}

-- where the strider heads while it circles someone, the gunship's orbit, sv_gunshiporbit.lua, walked instead of flown
-- only vehicles, big things and groups, a lone player it walks straight into, see sv_striderhunt.lua
-- it never aims at the circle, it aims a carrot ahead of itself, at an angle off the line to the center
-- 90 is tangent, under 90 spirals in, so the ring holds by alternating spiral in and tangent drift out
-- losing sight of the center that way, it turns back the way it came, the radius pulls in where it keeps losing them
-- a wall isn't in its way, it climbs it, only the edge of the world is
--
-- hunt.OrbitCarrot( ent, state, center, duelling ) once a decide, from the hunt
local hunt = terminator_Extras.glee_StriderHunt
local strider = terminator_Extras.glee_Strider

local orbitCfg = terminator_Extras.glee_StriderCfg.Orbit

local debugging = strider.Debugging

-- degrees off the line to the center, steers it back toward the radius
local function orbitAngle( distToCenter, radius )
    if math.abs( distToCenter - radius ) <= orbitCfg.sweetBand then return orbitCfg.baseAngle end
    if distToCenter > radius then return orbitCfg.baseAngle - orbitCfg.angleCorrection end
    return orbitCfg.baseAngle + orbitCfg.angleCorrection

end

local function flatDirTo( from, to )
    local dir = to - from
    dir.z = 0
    dir:Normalize()
    return dir

end

local function rotatedOffCenter( toCenterFlat, angle, orbitDir )
    local rotated = Vector( toCenterFlat )
    rotated:Rotate( Angle( 0, angle * orbitDir, 0 ) )
    return rotated

end

-- where it's already going, flat, its front when it's barely moving
local function momentumDir( ent )
    local vel = Vector( ent.glee_StriderState.velocity )
    vel.z = 0
    if vel:LengthSqr() < 100 * 100 then
        local forward = ent:GetForward()
        forward.z = 0
        forward:Normalize()
        return forward

    end
    return vel:GetNormalized()

end

local voidTrData = {
    mask = MASK_SOLID_BRUSHONLY,
}

-- heading from myPos to pos leads somewhere it could stand
-- a wall in the way counts, it climbs it, only open air with nothing under it doesn't
-- not util.IsInWorld, a heading into the wall it's climbing read as outside the world, and it flipped every carrot
local function standsSomewhere( myPos, pos )
    voidTrData.start = myPos
    voidTrData.endpos = pos
    if util.TraceLine( voidTrData ).Hit then return true end
    voidTrData.start = pos
    voidTrData.endpos = pos - Vector( 0, 0, orbitCfg.voidDepth )
    return util.TraceLine( voidTrData ).Hit

end

local function blendMomentum( dir, momentum )
    local blended = momentum * orbitCfg.momentum + dir * ( 1 - orbitCfg.momentum )
    blended:Normalize()
    return blended

end

-- the next heading, angle degrees off the line to the center
-- flips the way round when the heading leads off the world, or would lose sight of the center
-- returns the heading, and "clear", "obscured" or "blocked"
local function nextHeading( ent, state, center, angle, canSeeCenter )
    local myPos = ent:GetPos()
    local toCenterFlat = flatDirTo( myPos, center )
    local momentum = momentumDir( ent )

    local rotated = rotatedOffCenter( toCenterFlat, angle, state.orbitDir )
    local heading = blendMomentum( rotated, momentum )

    local clear = standsSomewhere( myPos, myPos + heading * orbitCfg.carrotDist )
    local unObscured = terminator_Extras.PosCanSee( center, myPos + heading * orbitCfg.sightCheckDist, MASK_SOLID_BRUSHONLY )

    local outcome
    if clear and ( unObscured or not canSeeCenter ) then
        outcome = "clear"

    elseif clear then
        -- back the way it came, to where it could see
        state.orbitDir = -state.orbitDir
        heading = blendMomentum( -rotated, momentum )
        outcome = "obscured"

    else
        -- nothing to stand on, round the other way
        state.orbitDir = -state.orbitDir
        heading = blendMomentum( rotatedOffCenter( toCenterFlat, angle, state.orbitDir ), momentum )
        outcome = "blocked"

    end

    if debugging:GetBool() then
        debugoverlay.Line( myPos, myPos + heading * orbitCfg.carrotDist, orbitCfg.carrotInterval, Color( 255, 150, 0 ), true )
        debugoverlay.Text( myPos + heading * orbitCfg.carrotDist, outcome, orbitCfg.carrotInterval )

    end

    return heading, outcome

end

-- the radius pulls in where it keeps losing sight or walking off the world, and grows back out in the open
-- only while duelling, searching never sees them, so it'd shrink to nothing
local function adaptRadius( state, outcome )
    local mul = state.radiusMul
    if outcome == "obscured" then
        mul = mul * orbitCfg.radiusShrinkObscured

    elseif outcome == "blocked" then
        mul = mul * orbitCfg.radiusShrinkBlocked

    else
        mul = mul * orbitCfg.radiusRecover

    end
    state.radiusMul = math.Clamp( mul, orbitCfg.radiusMinMul, 1 )

end

--[[---
    hunt.OrbitCarrot
    @desc Where it walks to circle center, a fresh heading every carrotInterval, the carrot's at the center's height, so it climbs to them.
        Duelling it circles at duelRadius, shrunk by what it's learnt, searching, tight at searchRadius.
    @param ent Entity
    @param state table, its fight state
    @param center Vector, see hunt.LeadPoint
    @param duelling bool, it sees them, false while it searches where it lost them
    @return Vector
---]]
function hunt.OrbitCarrot( ent, state, center, duelling )
    local myPos = ent:GetPos()
    local cur = CurTime()
    if not state.orbitHeading or cur >= state.nextOrbitCarrot then
        state.nextOrbitCarrot = cur + orbitCfg.carrotInterval
        local radius = orbitCfg.searchRadius
        if duelling then radius = math.max( orbitCfg.duelRadius * state.radiusMul, orbitCfg.duelMinRadius ) end
        local angle = orbitAngle( myPos:Distance2D( center ), radius )
        local heading, outcome = nextHeading( ent, state, center, angle, duelling )
        state.orbitHeading = heading
        if duelling then adaptRadius( state, outcome ) end

    end

    local carrot = myPos + state.orbitHeading * orbitCfg.carrotDist
    carrot.z = center.z
    return carrot

end

--[[---
    hunt.ResetOrbit
    @desc The fight's over, the next one circles at its full radius again, whatever this one learnt.
    @param state table, its fight state
---]]
function hunt.ResetOrbit( state )
    state.radiusMul = 1

end

--[[---
    hunt.SetupOrbit
    @desc Its orbit's memory, from hunt.Setup, only adds what's missing.
    @param ent Entity
---]]
function hunt.SetupOrbit( ent )
    local state = ent.glee_StriderFight
    if state.orbitDir == nil then state.orbitDir = math.random( 0, 1 ) == 0 and -1 or 1 end
    if state.radiusMul == nil then state.radiusMul = 1 end
    if state.nextOrbitCarrot == nil then state.nextOrbitCarrot = 0 end

end

for _, ent in ipairs( terminator_Extras.glee_StriderLegs.All() ) do
    if ent.glee_StriderFight then hunt.SetupOrbit( ent ) end

end
