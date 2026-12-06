-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
terminator_Extras = terminator_Extras or {}

-- the strider's three legs, what both sides agree on
-- each foot is five networked values, where its last step started and ended, which way it lifts, when, and how long it takes, plus a dangling and an impaled bit
-- both sides work out where a foot is from those, so a step isn't sent every frame
-- only where it lands changes mid step, while the server closes in on it
-- sv_striderlegs.lua decides the steps, cl_striderbones.lua draws them
local legs = terminator_Extras.glee_StriderLegs or {}
terminator_Extras.glee_StriderLegs = legs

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

-- every number the strider's body and support work from, for how far its legs go, lives here
-- body to lowest foot, in the high idle
legs.StandingTall = 503
-- off the surface under it, the legs can't hold the body lower or higher than this
legs.MinHeight = 180
legs.MaxHeight = 490
-- a foot this far toward full stretch has to move, one closer than Folded to its hip is folded up
legs.Overstretched = 0.98
legs.Folded = 120

-- a careful step, the gait shortens it with momentum, see legs.Gait
legs.StepDuration = 0.45
-- a stepping foot rises this far off the surface, mid step
legs.StepLift = 80
-- how far an impaled foot is driven in, along the leg
legs.ImpaleDepth = 40

local fromVar = { "FootFrom1", "FootFrom2", "FootFrom3" }
local toVar = { "FootTo1", "FootTo2", "FootTo3" }
local liftVar = { "FootLift1", "FootLift2", "FootLift3" }
local startVar = { "StepStart1", "StepStart2", "StepStart3" }
local timeVar = { "StepTime1", "StepTime2", "StepTime3" }

local getFrom, getTo, getLift, getStart, getTime = {}, {}, {}, {}, {}
local setFrom, setTo, setLift, setStart, setTime = {}, {}, {}, {}, {}
for i = 1, 3 do
    getFrom[i], setFrom[i] = "Get" .. fromVar[i], "Set" .. fromVar[i]
    getTo[i], setTo[i] = "Get" .. toVar[i], "Set" .. toVar[i]
    getLift[i], setLift[i] = "Get" .. liftVar[i], "Set" .. liftVar[i]
    getStart[i], setStart[i] = "Get" .. startVar[i], "Set" .. startVar[i]
    getTime[i], setTime[i] = "Get" .. timeVar[i], "Set" .. timeVar[i]

end

--[[---
    legs.SetupDataTables
    @desc The networked state the legs need, call from the entity's SetupDataTables.
    @param ent Entity
---]]
function legs.SetupDataTables( ent )
    for i = 1, 3 do
        ent:NetworkVar( "Vector", fromVar[i] )
        ent:NetworkVar( "Vector", toVar[i] )
        ent:NetworkVar( "Vector", liftVar[i] )
        ent:NetworkVar( "Float", startVar[i] )
        ent:NetworkVar( "Float", timeVar[i] )

    end
    -- a bit per leg, set while it has nothing to stand on, it hangs as the anim has it
    ent:NetworkVar( "Int", "DanglingLegs" )
    -- a bit per leg, set while its foot is driven into the surface, it holds harder and is slower to lift
    ent:NetworkVar( "Int", "ImpaledLegs" )
    -- along its support's up, how high the body is off the surface under it
    ent:NetworkVar( "Float", "StandHeight" )

end

local function smootherstep( s )
    return s * s * s * ( s * ( s * 6 - 15 ) + 10 )

end

function legs.IsDangling( ent, i )
    return bit.band( ent:GetDanglingLegs(), bit.lshift( 1, i - 1 ) ) ~= 0

end

function legs.IsImpaled( ent, i )
    return bit.band( ent:GetImpaledLegs(), bit.lshift( 1, i - 1 ) ) ~= 0

end

--[[---
    legs.StepDurationOf
    @desc How long foot i's last step takes, each is as long as the gait was when it started.
    @param ent Entity
    @param i number
    @return number seconds
---]]
function legs.StepDurationOf( ent, i )
    local duration = ent[getTime[i]]( ent )
    -- one spawned before an autorefresh never had it set
    if duration <= 0 then return legs.StepDuration end
    return duration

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
    @desc Where foot i's step lands, and which way it lifts on the way. The server moves both while it closes in.
    @param ent Entity
    @param i number
    @return Vector to, Vector lift
---]]
function legs.StepTarget( ent, i )
    return ent[getTo[i]]( ent ), ent[getLift[i]]( ent )

end

--[[---
    legs.SwingPos
    @desc Where foot i is at time now, along its step to to, lifting along lift. Planted at to once it's landed.
    @param ent Entity
    @param i number
    @param now number
    @param to Vector, the step's target, StepTarget's or the client's eased copy of it
    @param lift Vector
    @return Vector
---]]
function legs.SwingPos( ent, i, now, to, lift )
    local s = ( now - ent[getStart[i]]( ent ) ) / legs.StepDurationOf( ent, i )
    if s >= 1 then return to end
    if s <= 0 then return ent[getFrom[i]]( ent ) end

    local pos = LerpVector( smootherstep( s ), ent[getFrom[i]]( ent ), to )
    pos:Add( lift * ( math.sin( s * math.pi ) * legs.StepLift ) )
    return pos

end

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

    local to, lift = legs.StepTarget( ent, i )
    return legs.SwingPos( ent, i, now, to, lift )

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

if not SERVER then return end

-- leaving a surface, a foot lifts off that one and onto the next
local function liftBetween( fromNormal, normal )
    local lift = fromNormal + normal
    if lift:LengthSqr() < 0.01 then lift = Vector( normal ) end
    lift:Normalize()
    return lift

end

--[[---
    legs.SetStep
    @desc Starts foot i on a step to spot, from wherever it is now.
    @param ent Entity
    @param i number
    @param spot Vector
    @param normal Vector, the surface it's landing on
    @param now number
    @param duration number, seconds the step takes
---]]
function legs.SetStep( ent, i, spot, normal, now, duration )
    local from = legs.FootPos( ent, i, now )
    -- a dangling foot just reaches
    local fromNormal = from and ent.glee_StriderFootNormals[i] or normal
    ent.glee_StriderStepFromNormals = ent.glee_StriderStepFromNormals or {}
    ent.glee_StriderStepFromNormals[i] = fromNormal

    ent[setFrom[i]]( ent, from or spot )
    ent[setTo[i]]( ent, spot )
    ent[setLift[i]]( ent, liftBetween( fromNormal, normal ) )
    ent[setStart[i]]( ent, now )
    ent[setTime[i]]( ent, duration )
    ent:SetDanglingLegs( bit.band( ent:GetDanglingLegs(), bit.bnot( bit.lshift( 1, i - 1 ) ) ) )
    legs.SetImpaled( ent, i, false )
    ent.glee_StriderFootNormals[i] = normal

end

--[[---
    legs.Retarget
    @desc Moves where foot i's step lands, mid step, it keeps its start, and where it left from.
    @param ent Entity
    @param i number
    @param spot Vector
    @param normal Vector, the surface it's landing on now
---]]
function legs.Retarget( ent, i, spot, normal )
    ent[setTo[i]]( ent, spot )
    -- a step started before an autorefresh has no from normal
    local fromNormals = ent.glee_StriderStepFromNormals
    ent[setLift[i]]( ent, liftBetween( fromNormals and fromNormals[i] or normal, normal ) )
    ent.glee_StriderFootNormals[i] = normal

end

function legs.SetDangling( ent, i )
    ent:SetDanglingLegs( bit.bor( ent:GetDanglingLegs(), bit.lshift( 1, i - 1 ) ) )
    legs.SetImpaled( ent, i, false )

end

function legs.SetImpaled( ent, i, impaled )
    local mask = bit.lshift( 1, i - 1 )
    local bits = ent:GetImpaledLegs()
    ent:SetImpaledLegs( impaled and bit.bor( bits, mask ) or bit.band( bits, bit.bnot( mask ) ) )

end
