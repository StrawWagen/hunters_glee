-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
terminator_Extras = terminator_Extras or {}

-- the strider's three legs, what both sides agree on
-- each foot is a spike, it goes into a surface along its shin, see Knees and the spike
-- each step is networked once, where it lifts and lands, how it pulls out, swings and stabs, when, and how long it takes
-- plus a bit each for dangling, gripping, and whether its last step was an impale
-- both sides work out where a foot is from those, so a step isn't sent every frame
-- only where it lands changes mid step, while the server closes in on it
-- sv_striderlegs.lua decides the steps, sv_striderswing.lua shapes them, cl_striderbones.lua draws them
local legs = terminator_Extras.glee_StriderLegs or {}
terminator_Extras.glee_StriderLegs = legs
local cfg = terminator_Extras.glee_StriderCfg
local swingCfg = cfg.Swing
local footholdCfg = cfg.Foothold
local gripCfg = cfg.Grip

-- body local, x forward, y left, from its body bone, out of the LVS strider's rig of models/combine_strider.mdl
-- rest is where the foot sits standing tall
-- hipBone, kneeBone and footBone index the anim skeleton, see anims/cl_animskeleton.lua
legs.Defs = {
    { name = "left", hip = Vector( 13.7, 48.1, -30.3 ), rest = Vector( 112.6, 89.8, -505.6 ), thigh = 188, shin = 310, hipBone = 10, kneeBone = 11, footBone = 12 },
    { name = "right", hip = Vector( 14, -45.7, -33 ), rest = Vector( 110.6, -85.6, -505.9 ), thigh = 185, shin = 310, hipBone = 2, kneeBone = 3, footBone = 4 },
    { name = "hind", hip = Vector( -31, 0.2, -25.4 ), rest = Vector( -158.8, -1.1, -501.7 ), thigh = 195, shin = 310, hipBone = 6, kneeBone = 7, footBone = 8 },
}
for _, def in ipairs( legs.Defs ) do
    def.reach = def.thigh + def.shin
    -- how far out the foot sits from its own hip, flat, standing tall, a stance spreads this out
    def.stance = Vector( def.rest.x - def.hip.x, def.rest.y - def.hip.y, 0 )

end

-- every strider's class, the calm one is the same strider with a flag, see entities/npc_strider_calm.lua
legs.Classes = { "glee_strider", "npc_strider_calm" }

--[[---
    legs.All
    @desc Every strider out, of any class. For a file that autorefreshes onto them.
    @return table, a new one
---]]
function legs.All()
    local all = {}
    for _, class in ipairs( legs.Classes ) do
        table.Add( all, ents.FindByClass( class ) )

    end
    return all

end

--[[---
    legs.Across
    @desc v without its part along up, how far it goes across a surface. Bobbing on its springs isn't going anywhere.
    @param v Vector
    @param up Vector, unit
    @return Vector, a new one
---]]
function legs.Across( v, up )
    return v - up * v:Dot( up )

end

--[[---
    legs.ClosestPoints
    @desc Where two segments, p0 to p1, and q0 to q1, come closest.
    @param p0 Vector
    @param p1 Vector
    @param q0 Vector
    @param q1 Vector
    @return Vector on p, Vector on q, new ones
---]]
function legs.ClosestPoints( p0, p1, q0, q1 )
    local d1, d2, r = p1 - p0, q1 - q0, p0 - q0
    local a, e, f = d1:Dot( d1 ), d2:Dot( d2 ), d2:Dot( r )
    local s, t
    if a < 0.0001 and e < 0.0001 then return Vector( p0 ), Vector( q0 ) end

    if a < 0.0001 then
        s, t = 0, math.Clamp( f / e, 0, 1 )

    else
        local c = d1:Dot( r )
        if e < 0.0001 then
            s, t = math.Clamp( -c / a, 0, 1 ), 0

        else
            local b = d1:Dot( d2 )
            local denom = a * e - b * b
            s = denom > 0.0001 and math.Clamp( ( b * f - c * e ) / denom, 0, 1 ) or 0
            t = ( b * s + f ) / e
            if t < 0 then
                s, t = math.Clamp( -c / a, 0, 1 ), 0

            elseif t > 1 then
                s, t = math.Clamp( ( b - c ) / a, 0, 1 ), 1

            end
        end
    end
    return p0 + d1 * s, q0 + d2 * t

end

--[[---
    legs.HipPos
    @desc Where this leg's hip is now. Both sides swing a foot about it, see legs.SwingPoint.
    @param ent Entity
    @param def table, from legs.Defs
    @return Vector
---]]
function legs.HipPos( ent, def )
    return ent:LocalToWorld( def.hip )

end

local fromVar = { "FootFrom1", "FootFrom2", "FootFrom3" }
local toVar = { "FootTo1", "FootTo2", "FootTo3" }
local outVar = { "FootOut1", "FootOut2", "FootOut3" }
local stabVar = { "FootStab1", "FootStab2", "FootStab3" }
local shapeVar = { "FootShape1", "FootShape2", "FootShape3" }
local normalVar = { "FootNormal1", "FootNormal2", "FootNormal3" }
local startVar = { "StepStart1", "StepStart2", "StepStart3" }
local timeVar = { "StepTime1", "StepTime2", "StepTime3" }

local function accessors( names )
    local get, set = {}, {}
    for i = 1, 3 do
        get[i], set[i] = "Get" .. names[i], "Set" .. names[i]

    end
    return get, set

end

local getFrom, setFrom = accessors( fromVar )
local getTo, setTo = accessors( toVar )
local getOut, setOut = accessors( outVar )
local getStab, setStab = accessors( stabVar )
local getShape, setShape = accessors( shapeVar )
local getNormal, setNormal = accessors( normalVar )
local getStart, setStart = accessors( startVar )
local getTime, setTime = accessors( timeVar )

--[[---
    legs.SetupDataTables
    @desc The networked state the legs need, call from the entity's SetupDataTables.
    @param ent Entity
---]]
function legs.SetupDataTables( ent )
    for i = 1, 3 do
        ent:NetworkVar( "Vector", fromVar[i] )
        ent:NetworkVar( "Vector", toVar[i] )
        -- from where it lifts, how far it pulls out, back along its spike
        ent:NetworkVar( "Vector", outVar[i] )
        -- to where it lands, the stab, it's over to - stab when the stab starts
        ent:NetworkVar( "Vector", stabVar[i] )
        -- x how far it folds in toward its hip mid swing, y how far it swings out to one side, see legs.SwingPoint
        ent:NetworkVar( "Vector", shapeVar[i] )
        -- the surface it's planted on, or landing on
        ent:NetworkVar( "Vector", normalVar[i] )
        ent:NetworkVar( "Float", startVar[i] )
        ent:NetworkVar( "Float", timeVar[i] )

    end
    -- a bit per leg, set while it has nothing to stand on, it hangs as the anim has it
    ent:NetworkVar( "Int", "DanglingLegs" )
    -- a bit per leg, set while its foot grips the surface, it holds harder and is slower to lift
    ent:NetworkVar( "Int", "GrippingLegs" )
    -- a bit per leg, its last step is an impale, once it's landed the foot's driven in
    ent:NetworkVar( "Int", "ImpalingLegs" )
    -- along its support's up, how high the body is off the surface under it
    ent:NetworkVar( "Float", "StandHeight" )

end

--[[------------------------------------
    Knees and the spike
    one rule on both sides, so the server knows where the legs are, and steps them around each other
    a knee bends out from the body, and a little up
    a foot is a spike along its shin, knee to foot, it goes in and comes out along that
--------------------------------------]]

-- out from the body leads, a standing leg runs near straight down, so up mostly cancels along it, if up leads, the knee swings round the leg as the foot moves

--[[---
    legs.KneePoleFor
    @desc The way a knee bends, for a hip, with the body at center facing bodyUp.
        For the body where it's about to be, see legs.KneePole for now.
    @param hip Vector
    @param center Vector, the body
    @param bodyUp Vector, the body's own up
    @return Vector, needn't be normalized
---]]
function legs.KneePoleFor( hip, center, bodyUp )
    local pole = legs.Across( hip - center, bodyUp )
    pole:Normalize()
    pole:Add( bodyUp * swingCfg.kneeUpLean )
    return pole

end

--[[---
    legs.KneePole
    @desc The way a knee bends now, see legs.KneePoleFor.
    @param ent Entity
    @param hip Vector, the leg's
    @return Vector, needn't be normalized
---]]
function legs.KneePole( ent, hip )
    return legs.KneePoleFor( hip, ent:GetPos(), ent:GetUp() )

end

--[[---
    legs.SolveKnee
    @desc Two bone IK. Where the knee goes for this hip and foot, bent towards pole.
        The server's knees and the drawn ones both come from this, so the server knows where the legs are.
    @param hip Vector
    @param foot Vector
    @param pole Vector, the way the knee should point, needn't be exact or normalized
    @param thigh number
    @param shin number
    @return Vector knee, Vector the foot it can actually reach, short of foot when it's out of reach
---]]
function legs.SolveKnee( hip, foot, pole, thigh, shin )
    local toFoot = foot - hip
    local dist = math.Clamp( toFoot:Length(), math.abs( thigh - shin ) + 1, thigh + shin - 0.01 )
    local dir = toFoot:GetNormalized()

    local along = ( thigh * thigh - shin * shin + dist * dist ) / ( 2 * dist )
    local out = math.sqrt( math.max( thigh * thigh - along * along, 0 ) )

    local bend = pole - dir * pole:Dot( dir )
    bend:Normalize()

    return hip + dir * along + bend * out, hip + dir * dist

end

--[[---
    legs.SpikeAxis
    @desc Which way a foot points, knee to foot, unit. It goes into its surface along this, and comes out back along it.
    @param hip Vector
    @param foot Vector
    @param pole Vector, see legs.KneePole
    @param def table, the leg's
    @return Vector
---]]
function legs.SpikeAxis( hip, foot, pole, def )
    local knee, reached = legs.SolveKnee( hip, foot, pole, def.thigh, def.shin )
    local axis = reached - knee
    axis:Normalize()
    return axis

end

--[[---
    legs.LegNow
    @desc Where leg i's joints are now, both sides agree. Dangling, the server has its foot where it rests standing tall, the client as the anim has it, near enough.
    @param ent Entity
    @param i number
    @param now number
    @return Vector hip, Vector knee, Vector foot, the foot it can actually reach
---]]
function legs.LegNow( ent, i, now )
    local def = legs.Defs[i]
    local hip = legs.HipPos( ent, def )
    local foot = legs.FootPos( ent, i, now ) or ent:LocalToWorld( def.rest )
    local knee, reached = legs.SolveKnee( hip, foot, legs.KneePole( ent, hip ), def.thigh, def.shin )
    return hip, knee, reached

end

--[[------------------------------------
    Where a foot is
    worked out from its last step, on both sides, at any time
--------------------------------------]]

function legs.IsDangling( ent, i )
    return bit.band( ent:GetDanglingLegs(), bit.lshift( 1, i - 1 ) ) ~= 0

end

--[[---
    legs.FootNormal
    @desc The surface foot i is planted on, or landing on.
    @param ent Entity
    @param i number
    @return Vector
---]]
function legs.FootNormal( ent, i )
    return ent[getNormal[i]]( ent )

end

--[[---
    legs.StepDurationOf
    @desc How long foot i's last step takes, as legs.PlanSwing timed it.
    @param ent Entity
    @param i number
    @return number seconds
---]]
function legs.StepDurationOf( ent, i )
    local duration = ent[getTime[i]]( ent )
    -- a foot that's never stepped has none, it's dangling, and this is divided by
    if duration <= 0 then return 1 end
    return duration

end

--[[---
    legs.StepStart
    @desc When foot i's last step started.
    @param ent Entity
    @param i number
    @return number
---]]
function legs.StepStart( ent, i )
    return ent[getStart[i]]( ent )

end

function legs.IsStepping( ent, i, now )
    return now < ent[getStart[i]]( ent ) + legs.StepDurationOf( ent, i )

end

--[[---
    legs.SinceStepStart
    @desc How long ago foot i's last step started, it landed StepDurationOf after that.
    @param ent Entity
    @param i number
    @param now number
    @return number seconds
---]]
function legs.SinceStepStart( ent, i, now )
    return now - ent[getStart[i]]( ent )

end

--[[---
    legs.StepTarget
    @desc Where foot i's step lands, and its stab in. The server moves where it lands while it closes in, the stab keeps its line.
    @param ent Entity
    @param i number
    @return Vector to, Vector stab
---]]
function legs.StepTarget( ent, i )
    return ent[getTo[i]]( ent ), ent[getStab[i]]( ent )

end

--[[---
    legs.StepFrom
    @desc Where foot i's last step lifted from.
    @param ent Entity
    @param i number
    @return Vector
---]]
function legs.StepFrom( ent, i )
    return ent[getFrom[i]]( ent )

end

--[[------------------------------------
    The swing
    a step is pull out, swing, stab, the pull out and stab only as long as they need to be
    pull out, back along the spike it's in, only an anchored foot, as deep as it was in
    swing, about the hip, folding in toward it, rise rise, then over where it stabs
    stab, a straight line in along the spike it lands on, fastest as it hits
    walking it sweeps, stops over the spot, and closes in quick, running it glances straight in, no stab, still moving
    still, on a wall, or wanted anchored, the stab grows long, see stabIn in sv_striderswing.lua
    a lift straight off the surface rose an impale 220 straight up, the leg came off its hip
--------------------------------------]]

local function smootherstep( s )
    return s * s * s * ( s * ( s * 6 - 15 ) + 10 )

end

--[[---
    legs.StabStart
    @desc How far through a step the stab starts, 0 to 1, 1 when there's no stab. Up to then where it lands can move, see closing in in sv_striderlegs.lua.
    @param length number, the stab's
    @param duration number, the step's
    @return number
---]]
function legs.StabStart( length, duration )
    return 1 - math.min( length / ( swingCfg.stabUnitsPerSecond * duration ), swingCfg.mostStabShare )

end

-- direction from a to b, u of the way round, both unit, a new vector
local function slerp( a, b, u )
    local cosAngle = math.Clamp( a:Dot( b ), -1, 1 )
    local angle = math.acos( cosAngle )
    if angle < 0.01 then
        local dir = LerpVector( u, a, b )
        dir:Normalize()
        return dir

    end
    local sinAngle = math.sin( angle )
    local dir = a * ( math.sin( ( 1 - u ) * angle ) / sinAngle )
    dir:Add( b * ( math.sin( u * angle ) / sinAngle ) )
    return dir

end

-- from a to b about hip, u of the way, folded in toward it and out to one side by shape at the middle
local function pivot( hip, a, b, u, shape )
    local toA, toB = a - hip, b - hip
    local lenA, lenB = toA:Length(), toB:Length()
    if lenA < 1 or lenB < 1 then return LerpVector( u, a, b ) end
    toA:Div( lenA )
    toB:Div( lenB )

    local bulge = math.sin( math.pi * u )
    local len = math.max( Lerp( u, lenA, lenB ) - shape.x * bulge, footholdCfg.tooFolded )
    local pos = hip + slerp( toA, toB, u ) * len

    if shape.y ~= 0 then
        local side = toA:Cross( toB )
        if side:LengthSqr() > 0.0001 then
            side:Normalize()
            pos:Add( side * ( shape.y * bulge ) )

        end
    end
    return pos

end

--[[---
    legs.SwingPoint
    @desc A point along a step, s of the way through, with its leg's hip at hip. Pull out, swing about the hip, stab, see the top of The swing.
        swing is the caller's own, reused, legs.StepSwing fills one for a foot.
    @param swing table
        from, Vector, where it lifts
        out, Vector, from there, its pull out
        to, Vector, where it lands
        stab, Vector, its stab, ending at to
        shape, Vector, x how far it folds in mid swing, y how far out to one side
            z how fast it's still moving as the swing ends, 0 at rest over the stab, 1 still speeding up, see legs.PlanSwing
        impale, bool
        duration, number, seconds the step takes
    @param s number, 0 to 1
    @param hip Vector
    @return Vector, a new one
---]]
function legs.SwingPoint( swing, s, hip )
    -- a foot that isn't anchored has nothing to pull out of, it swings from the start
    local pull = swing.out:LengthSqr() > 0.01 and swingCfg.pullOutShare or 0
    if s < pull then
        return swing.from + swing.out * smootherstep( s / pull )

    end

    local stab = swing.stab
    local stabFrom = legs.StabStart( stab:Length(), swing.duration )
    local over = swing.to - stab
    if s < stabFrom then
        local u = ( s - pull ) / ( stabFrom - pull )
        u = Lerp( swing.shape.z, smootherstep( u ), u * u )
        return pivot( hip, swing.from + swing.out, over, u, swing.shape )

    end

    local u = ( s - stabFrom ) / ( 1 - stabFrom )
    return over + stab * ( u ^ ( swing.impale and swingCfg.impaleEasePower or swingCfg.stabEasePower ) )

end

local landSwing = {}
-- how far before it lands its speed is measured from, of the step
local landSample = 0.01

--[[---
    legs.LandSpeed
    @desc How fast foot i's last step hit, units a second, its stab's speed at the end, or the swing's when there's none.
    @param ent Entity
    @param i number
    @return number
---]]
function legs.LandSpeed( ent, i )
    local swing = legs.StepSwing( ent, i, landSwing )
    local before = legs.SwingPoint( swing, 1 - landSample, legs.HipPos( ent, legs.Defs[i] ) )
    return before:Distance( swing.to ) / ( landSample * swing.duration )

end

--[[---
    legs.StepSwing
    @desc Fills swing with foot i's last step, for legs.SwingPoint.
    @param ent Entity
    @param i number
    @param swing table, the caller's own
    @return table, swing
---]]
function legs.StepSwing( ent, i, swing )
    swing.from = ent[getFrom[i]]( ent )
    swing.out = ent[getOut[i]]( ent )
    swing.to = ent[getTo[i]]( ent )
    swing.stab = ent[getStab[i]]( ent )
    swing.shape = ent[getShape[i]]( ent )
    swing.impale = legs.IsImpaleStep( ent, i )
    swing.duration = legs.StepDurationOf( ent, i )
    return swing

end

--[[---
    legs.SwingPos
    @desc Where foot i is at time now, along swing, planted at swing.to once it's landed.
    @param ent Entity
    @param i number
    @param now number
    @param swing table, legs.StepSwing's, the client eases its to and stab
    @return Vector
---]]
function legs.SwingPos( ent, i, now, swing )
    local s = ( now - ent[getStart[i]]( ent ) ) / legs.StepDurationOf( ent, i )
    if s >= 1 then return swing.to end
    if s <= 0 then return swing.from end

    return legs.SwingPoint( swing, s, legs.HipPos( ent, legs.Defs[i] ) )

end

local footSwing = {}

--[[---
    legs.FootPos
    @desc Where foot i is at time now, planted, or along its step.
    @param ent Entity
    @param i number, index into legs.Defs
    @param now number, CurTime on the server, a render time on the client
    @return Vector or nil, nil while it's dangling
---]]
function legs.FootPos( ent, i, now )
    if legs.IsDangling( ent, i ) then return end

    return legs.SwingPos( ent, i, now, legs.StepSwing( ent, i, footSwing ) )

end

--[[---
    legs.PlantedFoot
    @desc Where foot i is, if it's planted, holding the body up. A stepping or dangling foot isn't.
    @param ent Entity
    @param i number
    @param now number
    @return Vector or nil
---]]
function legs.PlantedFoot( ent, i, now )
    if legs.IsDangling( ent, i ) or legs.IsStepping( ent, i, now ) then return end
    return ( legs.StepTarget( ent, i ) )

end

--[[------------------------------------
    Anchors
    how a planted foot holds on past its foothold
    gripping, it presses into the surface where it landed, a little harder held
    impaled, it stabbed in long and hard, held harder still, it takes a step of its own, see The swing
    a spike only bites driven in near straight, lying along the surface its anchor holds no better than standing there
    sv_striderlegs.lua's Anchoring decides which feet, the brain asks it for them
--------------------------------------]]

legs.Grip = 1
legs.Impale = 2

--[[---
    legs.AnchorCfg
    @desc An anchor's numbers, how much it holds, how deep it's in, and what the brain pays to ask for it, see Grip in sh_stridercfg.lua.
    @param anchor number, legs.Grip or legs.Impale
    @return table
---]]
function legs.AnchorCfg( anchor )
    if anchor == legs.Impale then return gripCfg.impale end
    return gripCfg.grip

end

function legs.IsGripping( ent, i )
    return bit.band( ent:GetGrippingLegs(), bit.lshift( 1, i - 1 ) ) ~= 0

end

--[[---
    legs.IsImpaleStep
    @desc Whether foot i's last step is an impale, stepping or landed.
    @param ent Entity
    @param i number
    @return bool
---]]
function legs.IsImpaleStep( ent, i )
    return bit.band( ent:GetImpalingLegs(), bit.lshift( 1, i - 1 ) ) ~= 0

end

--[[---
    legs.AnchorOf
    @desc How foot i holds on past its foothold, 0 when it doesn't, it's stepping or dangling, else legs.Grip or legs.Impale.
    @param ent Entity
    @param i number
    @param now number
    @return number
---]]
function legs.AnchorOf( ent, i, now )
    if legs.IsDangling( ent, i ) or legs.IsStepping( ent, i, now ) then return 0 end
    if legs.IsImpaleStep( ent, i ) then return legs.Impale end
    if legs.IsGripping( ent, i ) then return legs.Grip end
    return 0

end

--[[---
    legs.AnchorHolds
    @desc How much an anchored foot holds, its anchor's, less the further off straight in it went, see Grip in sh_stridercfg.lua.
    @param anchor number, legs.Grip or legs.Impale
    @param entry number, its spike axis dot into its surface, 1 straight in, 0 along it
    @param plain number, what it'd hold just standing there
    @return number
---]]
function legs.AnchorHolds( anchor, entry, plain )
    local fullyWithin = math.cos( math.rad( gripCfg.holdsFullyWithinDegrees ) )
    return Lerp( math.Clamp( entry / fullyWithin, 0, 1 ), plain, legs.AnchorCfg( anchor ).holds )

end

if not SERVER then return end

--[[------------------------------------
    Setting a foot
    the server's side, sv_striderlegs.lua decides when, these send it
--------------------------------------]]

-- sets or clears leg i's bit in the Int NetworkVar name
local function setBit( ent, name, i, on )
    local mask = bit.lshift( 1, i - 1 )
    local bits = ent["Get" .. name]( ent )
    ent["Set" .. name]( ent, on and bit.bor( bits, mask ) or bit.band( bits, bit.bnot( mask ) ) )

end

--[[---
    legs.SetStep
    @desc Starts foot i on a step, shaped and timed by legs.PlanSwing.
    @param ent Entity
    @param i number
    @param step table
        from, Vector or nil, where the foot is now, nil when it's dangling, it appears where the stab starts
        out, Vector, its pull out
        spot, Vector, where it lands
        normal, Vector, the surface it lands on
        stab, Vector, its stab, ending at spot
        shape, Vector, see legs.SwingPoint
        now, number
        duration, number, seconds it takes
        anchor, number, how it's wanted anchored where it lands, legs.Impale stabs in to impale
---]]
function legs.SetStep( ent, i, step )
    ent[setFrom[i]]( ent, step.from or step.spot - step.stab )
    ent[setOut[i]]( ent, step.out )
    ent[setTo[i]]( ent, step.spot )
    ent[setStab[i]]( ent, step.stab )
    ent[setShape[i]]( ent, step.shape )
    ent[setNormal[i]]( ent, step.normal )
    ent[setStart[i]]( ent, step.now )
    ent[setTime[i]]( ent, step.duration )
    setBit( ent, "DanglingLegs", i, false )
    setBit( ent, "GrippingLegs", i, false )
    setBit( ent, "ImpalingLegs", i, step.anchor == legs.Impale )

end

--[[---
    legs.Retarget
    @desc Moves where foot i's step lands, mid step, it keeps its start, its timing, its shape, its stab's line, and where it left from.
        All planned for a landing at most a step's closing in away, they still fit, re-planning every move jerked the foot about.
    @param ent Entity
    @param i number
    @param spot Vector
    @param normal Vector, the surface it's landing on now
---]]
function legs.Retarget( ent, i, spot, normal )
    ent[setTo[i]]( ent, spot )
    ent[setNormal[i]]( ent, normal )

end

--[[---
    legs.SetupFeet
    @desc Every foot dangling, on a surface facing up, once, before any step. See legs.Setup.
    @param ent Entity
---]]
function legs.SetupFeet( ent )
    ent:SetDanglingLegs( 7 )
    for i = 1, 3 do
        ent[setNormal[i]]( ent, Vector( 0, 0, 1 ) )

    end
end

-- foot i has nothing to stand on, it hangs as the anim has it, until a step reaches somewhere
function legs.SetDangling( ent, i )
    setBit( ent, "DanglingLegs", i, true )
    legs.LetGo( ent, i )

end

-- foot i, planted, presses into the surface it's on
function legs.SetGripping( ent, i, gripping )
    setBit( ent, "GrippingLegs", i, gripping )

end

--[[---
    legs.LetGo
    @desc Foot i stops gripping, or comes out of its impale, it's a plain planted foot again.
    @param ent Entity
    @param i number
---]]
function legs.LetGo( ent, i )
    setBit( ent, "GrippingLegs", i, false )
    setBit( ent, "ImpalingLegs", i, false )

end
