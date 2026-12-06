-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
terminator_Extras = terminator_Extras or {}

-- poses the strider's model, every frame, every bone
-- the anims only give the body and head their life, the idles, high or low by how crouched it is
-- the walk anims never play, their bob fought the legs and made it stutter, the steps move the body instead
-- then each leg's IK takes the anim's leg and puts its foot where the server planted it, keeping the anim's knee, driven in when it's impaled
-- a dangling leg is left as the anim has it
--
-- bones.Setup( ent ) once, from its client Initialize
local bones = terminator_Extras.glee_StriderBones or {}
terminator_Extras.glee_StriderBones = bones

local anims = terminator_Extras.glee_StriderAnims
local legs = terminator_Extras.glee_StriderLegs
local skeleton = terminator_Extras.glee_StriderAnimSkeleton

-- how high the body sits off its lowest foot, in the high and low idles, they blend in between
local highIdleHeight = legs.StandingTall
local lowIdleHeight = 222

local math_Clamp = math.Clamp

--[[------------------------------------
    The anims
--------------------------------------]]

local function buildPose( ent, state, now )
    local pose = state.pose
    anims.Clear( pose )

    local height = ent:GetStandHeight()
    if height <= 0 then height = highIdleHeight end
    local low = math_Clamp( ( highIdleHeight - height ) / ( highIdleHeight - lowIdleHeight ), 0, 1 )

    -- strider idles drift apart, so a pack of them never breathes in step
    local idleTime = now + ent:EntIndex() * 1.37
    local high = anims.Get( "a_idle_high" )
    if high then anims.Add( pose, "a_idle_high", idleTime / high.duration, 1 - low ) end
    -- it's a crouch, standing to low, not a loop, its last frame is the low pose
    anims.Add( pose, "a_idle_low", 1, low )

    anims.Finish( pose )

end

--[[------------------------------------
    The steps moving the body
--------------------------------------]]

-- which side of the body each leg is on, left, right, and the hind's in the middle
-- numbers from LVS's step sway
local stepSide = { 1, -1, 0 }
-- lifting a foot, the body leans off it, onto the other two
local swayShift = 9
local swayRoll = 2.2
-- the hind lifting, the body rocks forward onto the front pair
local hindRock = 7
-- a foot landing, the body dips and rings for a moment
local landDip = 4
local landRoll = 0.9
local landRing = 0.5

-- the body's offset from the steps, body local, nil when no step is moving it
local function stepSway( ent, state, now )
    local x, y, z, roll = 0, 0, 0, 0
    local any = false

    for i = 1, #legs.Defs do
        if legs.IsDangling( ent, i ) then continue end

        local since = legs.SinceStepStart( ent, i, now )
        local duration = legs.StepDurationOf( ent, i )
        local s = since / duration
        local side = stepSide[i]

        if s > 0 and s < 1 then
            local lifted = math.sin( math.pi * s )
            y = y - side * swayShift * lifted
            roll = roll + side * swayRoll * lifted
            if side == 0 then x = x + hindRock * lifted end
            any = true

        elseif s >= 1 then
            local landed = since - duration
            if landed < landRing then
                local ring = math.exp( -landed / 0.12 ) * math.sin( 2 * math.pi * landed / 0.4 )
                z = z - landDip * ring
                roll = roll - side * landRoll * ring
                any = true

            end
        end
    end

    if not any then return end

    local sway = state.sway
    sway:Identity()
    sway:SetAngles( Angle( 0, 0, math_Clamp( roll, -4, 4 ) ) )
    sway:SetTranslation( Vector( math_Clamp( x, -12, 12 ), math_Clamp( y, -14, 14 ), math_Clamp( z, -8, 8 ) ) )
    return sway

end

--[[------------------------------------
    Leg IK
--------------------------------------]]

local function column( m, c )
    return Vector( m:GetField( 1, c ), m:GetField( 2, c ), m:GetField( 3, c ) )

end

-- turns m about pivot, by the rotation that takes the direction from onto the direction to
local function rotateMatrix( m, pivot, from, to )
    from = from:GetNormalized()
    to = to:GetNormalized()
    local axis = from:Cross( to )
    local sin = axis:Length()
    if sin < 1e-6 then return end
    axis:Div( sin )
    local cos = from:Dot( to )

    local function rotate( v )
        return v * cos + axis:Cross( v ) * sin + axis * ( axis:Dot( v ) * ( 1 - cos ) )

    end

    local x, y, z = rotate( column( m, 1 ) ), rotate( column( m, 2 ) ), rotate( column( m, 3 ) )
    local pos = pivot + rotate( m:GetTranslation() - pivot )
    m:SetUnpacked(
        x.x, y.x, z.x, pos.x,
        x.y, y.y, z.y, pos.y,
        x.z, y.z, z.z, pos.z,
        0, 0, 0, 1 )

end

local footLocal = Matrix()

-- bends the anim's leg so its foot lands on target, knee still pointing the way the anim had it
local function solveLeg( hipM, kneeM, footM, target )
    local hip = hipM:GetTranslation()
    local knee = kneeM:GetTranslation()
    local foot = footM:GetTranslation()
    local thigh = hip:Distance( knee )
    local shin = knee:Distance( foot )

    local toTarget = target - hip
    local dist = math_Clamp( toTarget:Length(), math.abs( thigh - shin ) + 1, thigh + shin - 0.01 )
    local dir = toTarget:GetNormalized()

    local bend = ( knee - hip ) - dir * ( knee - hip ):Dot( dir )
    if bend:LengthSqr() < 1 then bend = Vector( 0, 0, 1 ) end
    bend:Normalize()

    local along = ( thigh * thigh - shin * shin + dist * dist ) / ( 2 * dist )
    local out = math.sqrt( math.max( thigh * thigh - along * along, 0 ) )
    local newKnee = hip + dir * along + bend * out
    local reached = hip + dir * dist

    -- the foot keeps its pose relative to the shin
    footLocal:Set( kneeM:GetInverseTR() )
    footLocal:Mul( footM )

    -- swing the whole leg about the hip, so the knee lands where it should
    local oldThigh = knee - hip
    local newThigh = newKnee - hip
    rotateMatrix( hipM, hip, oldThigh, newThigh )
    rotateMatrix( kneeM, hip, oldThigh, newThigh )

    -- then the shin about the knee, so the foot lands on target
    local swungFoot = kneeM * footLocal
    rotateMatrix( kneeM, newKnee, swungFoot:GetTranslation() - newKnee, reached - newKnee )

    footM:Set( kneeM )
    footM:Mul( footLocal )

end

--[[------------------------------------
    Where the feet are
    the server moves a stepping foot's landing a few times a second, as it closes in on it
    each new one eases in, or the foot would jump
    an impaled foot is driven in along its leg, it eases in, and out while the server holds it to pull out
--------------------------------------]]

-- per second
local targetEase = 25
local impaleEase = 12

local function footTarget( ent, state, i, now, dt, hip )
    -- one set up before an autorefresh has no depths yet
    state.depths = state.depths or {}
    if legs.IsDangling( ent, i ) then
        state.depths[i] = 0
        return

    end

    local to, lift = legs.StepTarget( ent, i )
    local start = now - legs.SinceStepStart( ent, i, now )
    -- one set up before an autorefresh has no targets yet
    state.targets = state.targets or {}
    local eased = state.targets[i]
    -- a new step starts on its own target, easing would bend its swing toward the last one
    if not eased or eased.start ~= start then
        eased = { start = start, to = Vector( to ), lift = Vector( lift ) }
        state.targets[i] = eased

    else
        local k = 1 - math.exp( -dt * targetEase )
        eased.to = LerpVector( k, eased.to, to )
        eased.lift = LerpVector( k, eased.lift, lift )

    end
    local pos = legs.SwingPos( ent, i, now, eased.to, eased.lift )

    local wantedDepth = legs.IsImpaled( ent, i ) and legs.ImpaleDepth or 0
    local depth = Lerp( 1 - math.exp( -dt * impaleEase ), state.depths[i] or 0, wantedDepth )
    state.depths[i] = depth
    if depth < 0.1 then return pos end

    local along = pos - hip
    along:Normalize()
    -- a new vector, pos can be the eased target itself
    return pos + along * depth

end

--[[------------------------------------
    Debugging
    needs developer 1, like every debugoverlay
--------------------------------------]]

bones.Debugging = CreateConVar( "huntersglee_debug_striderbones", "0", { FCVAR_NONE }, "Draw where the strider's bones are posed, against where the server has its body and hips?" )

local boneColor = Color( 0, 255, 255 )
local engineColor = Color( 255, 0, 255 )
local hipColor = Color( 255, 220, 60 )
local originColor = Color( 255, 255, 255 )

-- cyan, every bone as posed here, joined to its parent, named
-- magenta, where the engine had the body and head, before they're overwritten, if the drawn model sits there, the overwrite didn't take
-- yellow, the hips the server steps from, they should sit on the cyan hips
-- white, the entity's origin, which the server treats as the body
local function drawBones( ent, state, duration )
    local world = state.world
    for b = 0, anims.BoneCount - 1 do
        local pos = world[b]:GetTranslation()
        local parent = skeleton.parent[b + 1]
        if parent >= 0 then
            debugoverlay.Line( world[parent]:GetTranslation(), pos, duration, boneColor, true )

        end
        debugoverlay.Text( pos, b .. " " .. string.gsub( skeleton.names[b + 1], "Combine_Strider%.", "" ), duration, false )

    end

    for _, b in ipairs( { 0, 14 } ) do
        local modelBone = state.modelBones[b]
        local matrix = modelBone and ent:GetBoneMatrix( modelBone )
        if matrix then debugoverlay.Cross( matrix:GetTranslation(), 20, duration, engineColor, true ) end

    end

    for _, def in ipairs( legs.Defs ) do
        debugoverlay.Cross( ent:LocalToWorld( def.hip ), 10, duration, hipColor, true )

    end
    debugoverlay.Axis( ent:GetPos(), ent:GetAngles(), 60, duration, true )
    debugoverlay.Cross( ent:GetPos(), 30, duration, originColor, true )

end

--[[------------------------------------
    Building the bones
--------------------------------------]]

local function poseBones( ent, state )
    local now = CurTime()
    local dt = math_Clamp( now - ( state.lastTime or now ), 0, 0.1 )
    state.lastTime = now
    buildPose( ent, state, now )

    local rig = state.rig
    anims.ToRig( state.pose, rig )

    -- the anims' body bone goes on the entity's origin, that's where the server has the body and steps from its hips
    -- the crouch moves the root ~280 down, so it's the root's height now, not any average of it
    local bob = state.bob
    bob:SetTranslation( Vector( 0, 0, -rig[0]:GetTranslation().z ) )
    local body = state.body
    body:Set( ent:GetWorldTransformMatrix() )
    body:Mul( bob )
    local sway = stepSway( ent, state, now )
    if sway then body:Mul( sway ) end

    local world = state.world
    for b = 0, anims.BoneCount - 1 do
        local m = world[b]
        if not m then
            m = Matrix()
            world[b] = m

        end
        m:Set( body )
        m:Mul( rig[b] )

    end

    for i, def in ipairs( legs.Defs ) do
        local target = footTarget( ent, state, i, now, dt, world[def.hipBone]:GetTranslation() )
        if target then
            solveLeg( world[def.hipBone], world[def.kneeBone], world[def.footBone], target )

        end
    end
end

local function buildBones( ent )
    local state = ent.glee_StriderBones
    if not state then return end

    -- shadows and the like rebuild bones more than once a frame, only pose them once
    local frame = FrameNumber()
    if state.frame ~= frame then
        state.frame = frame
        poseBones( ent, state )
        if bones.Debugging:GetBool() then drawBones( ent, state, FrameTime() * 2 ) end

    end

    local world = state.world
    for b, modelBone in pairs( state.modelBones ) do
        if ent:GetBoneMatrix( modelBone ) then
            ent:SetBoneMatrix( modelBone, world[b] )

        end
    end
end

--[[---
    bones.Setup
    @desc Starts posing ent's model from the anims and its legs, call once from its client Initialize.
    @param ent Entity
---]]
function bones.Setup( ent )
    local modelBones = {} -- [anim skeleton bone] = the model's bone
    for i, name in ipairs( skeleton.names ) do
        local modelBone = ent:LookupBone( name )
        if modelBone then modelBones[i - 1] = modelBone end

    end

    ent.glee_StriderBones = {
        pose = anims.NewPose(),
        rig = {},
        world = {},
        body = Matrix(),
        bob = Matrix(),
        sway = Matrix(),
        targets = {}, -- [leg] = { start, to, lift }, eased onto the server's
        depths = {}, -- [leg] = how far its foot's driven in, eased onto impaled or not
        modelBones = modelBones,
    }

    -- the legs reach ~500 down, and out past the body, from the entity's origin at the body
    ent:SetRenderBounds( Vector( -950, -950, -1000 ), Vector( 950, 950, 600 ) )
    ent:AddCallback( "BuildBonePositions", buildBones )

end
