-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
terminator_Extras = terminator_Extras or {}

-- poses the strider's model, every frame, every bone
-- the anims only give the body and head their life, the idles, high or low by how crouched it is
-- the walk anims never play, their bob fought the legs and made it stutter, the steps move the body instead
-- the head turns to aim the ball gun, about its own axes, as the model's aim poses do
-- then each leg's IK takes the anim's leg and puts its foot where the server planted it, in along its spike when it's gripping or impaled
-- its knee bends the way the server reckons it does, see legs.KneePole
-- a dangling leg is left as the anim has it
-- posed, the legs tear through any wall they're in, see cl_striderscrape.lua
--
-- bones.Setup( ent ) once, from its client Initialize
local bones = terminator_Extras.glee_StriderBones or {}
terminator_Extras.glee_StriderBones = bones

local anims = terminator_Extras.glee_StriderAnims
local legs = terminator_Extras.glee_StriderLegs
local skeleton = terminator_Extras.glee_StriderAnimSkeleton
local guns = terminator_Extras.glee_StriderGuns
local scrape = terminator_Extras.glee_StriderScrape
local cfg = terminator_Extras.glee_StriderCfg
local bodyCfg = cfg.Body
local drawCfg = cfg.Draw

local math_Clamp = math.Clamp

--[[------------------------------------
    The anims
--------------------------------------]]

local function buildPose( ent, state, now )
    local pose = state.pose
    anims.Clear( pose )

    local height = ent:GetStandHeight()
    if height <= 0 then height = bodyCfg.standingTall end
    local low = math_Clamp( ( bodyCfg.standingTall - height ) / ( bodyCfg.standingTall - drawCfg.lowIdleHeight ), 0, 1 )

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
    lifting a foot, the body leans off it, onto the other two
    how it turns on its legs is the server's, it sags toward a lifted foot and the landing bumps it back, see sv_striderorientation.lua
--------------------------------------]]

-- each leg's side of the body, which way its corner is, flat, body local
local legSides = {}
for i, def in ipairs( legs.Defs ) do
    local side = Vector( def.hip.x, def.hip.y, 0 )
    side:Normalize()
    legSides[i] = side

end

-- the body's offset from the steps, body local, nil when no step is moving it
local function stepSway( ent, state, now )
    local x, y = 0, 0
    local any = false

    for i in ipairs( legs.Defs ) do
        if legs.IsDangling( ent, i ) then continue end

        local s = legs.SinceStepStart( ent, i, now ) / legs.StepDurationOf( ent, i )
        if s <= 0 or s >= 1 then continue end

        local lifted = math.sin( math.pi * s )
        local side = legSides[i]
        x = x - side.x * drawCfg.leanOffLiftedFoot * lifted
        y = y - side.y * drawCfg.leanOffLiftedFoot * lifted
        any = true

    end

    if not any then return end

    local sway = state.sway
    sway:Identity()
    sway:SetTranslation( Vector( math_Clamp( x, -drawCfg.mostLean, drawCfg.mostLean ), math_Clamp( y, -drawCfg.mostLean, drawCfg.mostLean ), 0 ) )
    return sway

end

--[[------------------------------------
    The ball gun's aim
    the head is its turret, the model's aim poses only turn the head bone, about its own axes, see sh_striderguns.lua
    so it's turned straight to where the server aims it, stopping where the poses stop
--------------------------------------]]

local headBone
for i, name in ipairs( skeleton.names ) do
    if name == "Combine_Strider.Head_Bone" then headBone = i - 1 end

end

local ballGunTurn = Matrix()

local function poseBallGun( ent, state, dt )
    local head = state.world[headBone]
    local wantYaw, wantPitch = 0, 0
    if ent:GetBallGunAiming() then
        -- its barrel's along its z, it yaws about its y, toward its x
        local toAim = head:GetInverseTR() * ent:GetBallGunAim()
        wantYaw, wantPitch = guns.AimAngles( toAim.x, toAim.y, toAim.z )
        wantYaw = math_Clamp( wantYaw, -guns.BallGunYawLimit, guns.BallGunYawLimit )
        wantPitch = math_Clamp( wantPitch, -guns.BallGunPitchUp, guns.BallGunPitchDown )

    end

    local yawStep, pitchStep = drawCfg.ballGunYawPerSecond * dt, drawCfg.ballGunPitchPerSecond * dt
    state.ballGunYaw = state.ballGunYaw + math_Clamp( wantYaw - state.ballGunYaw, -yawStep, yawStep )
    state.ballGunPitch = state.ballGunPitch + math_Clamp( wantPitch - state.ballGunPitch, -pitchStep, pitchStep )
    if math.abs( state.ballGunYaw ) < 0.01 and math.abs( state.ballGunPitch ) < 0.01 then return end

    -- yaw about its y, then pitch about its x
    local yaw, pitch = math.rad( state.ballGunYaw ), math.rad( state.ballGunPitch )
    local cy, sy, cp, sp = math.cos( yaw ), math.sin( yaw ), math.cos( pitch ), math.sin( pitch )
    ballGunTurn:SetUnpacked(
        cy, sy * sp, sy * cp, 0,
        0, cp, -sp, 0,
        -sy, cy * sp, cy * cp, 0,
        0, 0, 0, 1 )
    head:Mul( ballGunTurn )

end

--[[------------------------------------
    Leg IK
--------------------------------------]]

-- each bone is oriented from two axes, the way it runs, and the axis its knee hinges on, never turned from the anim's pose
-- turned the shortest way from where the anim hangs it, a foot planted above its hip was a half turn away
-- and the roll about the leg came from two near opposite directions, it flipped frame to frame, the leg spun

-- v, a world direction, as m's own
local function localDir( m, v )
    return m:GetInverseTR() * ( m:GetTranslation() + v )

end

-- b with a taken out of it, unit
local function across( b, a )
    local out = b - a * b:Dot( a )
    out:Normalize()
    return out

end

-- sets m to sit at pos, turned so its own a points along a, and its own b along b, both pairs unit and square
local function orient( m, pos, a, b, worldA, worldB )
    local c = a:Cross( b )
    local worldC = worldA:Cross( worldB )
    local ax, ay, az, bx, by, bz, cx, cy, cz = a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z
    local Ax, Ay, Az, Bx, By, Bz, Cx, Cy, Cz = worldA.x, worldA.y, worldA.z, worldB.x, worldB.y, worldB.z, worldC.x, worldC.y, worldC.z
    m:SetUnpacked(
        Ax * ax + Bx * bx + Cx * cx, Ax * ay + Bx * by + Cx * cy, Ax * az + Bx * bz + Cx * cz, pos.x,
        Ay * ax + By * bx + Cy * cx, Ay * ay + By * by + Cy * cy, Ay * az + By * bz + Cy * cz, pos.y,
        Az * ax + Bz * bx + Cz * cx, Az * ay + Bz * by + Cz * cy, Az * az + Bz * bz + Cz * cz, pos.z,
        0, 0, 0, 1 )

end

-- each bone's own axes, taken from the anim once, a bone's way to its child, and the knee's hinge, don't change as it plays
-- returns false while the anim's leg is too straight to say where it hinges
local function captureAxes( leg, hipM, kneeM, footM )
    local hip, knee, foot = hipM:GetTranslation(), kneeM:GetTranslation(), footM:GetTranslation()
    local thigh, shin = knee - hip, foot - knee
    local hinge = thigh:Cross( shin )
    if hinge:LengthSqr() < 1 then return false end
    hinge:Normalize()
    thigh:Normalize()
    shin:Normalize()

    leg.thighAlong = localDir( hipM, thigh )
    leg.thighHinge = across( localDir( hipM, hinge ), leg.thighAlong )
    leg.shinAlong = localDir( kneeM, shin )
    leg.shinHinge = across( localDir( kneeM, hinge ), leg.shinAlong )
    return true

end

-- unit, square to dir, the way the knee bends, toward pole
-- returns it, nil when pole's along the leg, and how much it's to be trusted, see drawCfg.kneeSteadyBelow
local function kneeBend( dir, pole )
    local toward = pole - dir * pole:Dot( dir )
    local trust = toward:Length()
    if trust < 0.001 then return nil, 0 end
    toward:Div( trust )
    return toward, trust

end

local footLocal = Matrix()

-- bends the anim's leg so its foot lands on target
-- leg is the leg's own, it keeps its axes and last bend, pole is set every frame, see poseBones
local function solveLeg( hipM, kneeM, footM, target, leg )
    if not leg.thighAlong and not captureAxes( leg, hipM, kneeM, footM ) then return end

    local hip = hipM:GetTranslation()
    local knee = kneeM:GetTranslation()
    local foot = footM:GetTranslation()
    local thigh = hip:Distance( knee )
    local shin = knee:Distance( foot )

    local dir = target - hip
    dir:Normalize()

    local bend, trust = kneeBend( dir, leg.pole )
    local last = leg.bend and leg.bend - dir * leg.bend:Dot( dir )
    if last and last:LengthSqr() > 0.0001 then
        last:Normalize()
        local lean = math_Clamp( 1 - trust / drawCfg.kneeSteadyBelow, 0, 1 )
        if not bend then lean = 1 end
        if lean > 0 then
            local steadied = ( bend or last ) * ( 1 - lean ) + last * lean
            if steadied:LengthSqr() > 0.0001 then bend = steadied:GetNormalized() end

        end
    end
    bend = bend or Vector( 0, 0, 1 ) - dir * dir.z
    if bend:LengthSqr() < 0.0001 then bend = Vector( 1, 0, 0 ) - dir * dir.x end
    bend:Normalize()
    leg.bend = bend

    -- the server's solve, so its knees are these, see legs.KneePole
    local newKnee, reached = legs.SolveKnee( hip, target, bend, thigh, shin )
    -- the anim's hinge is thigh cross shin, which for this bend is bend cross dir
    local hinge = bend:Cross( dir )

    -- the foot keeps its pose relative to the shin
    footLocal:Set( kneeM:GetInverseTR() )
    footLocal:Mul( footM )

    local newThigh = newKnee - hip
    newThigh:Normalize()
    local newShin = reached - newKnee
    newShin:Normalize()
    orient( hipM, hip, leg.thighAlong, leg.thighHinge, newThigh, hinge )
    orient( kneeM, newKnee, leg.shinAlong, leg.shinHinge, newShin, hinge )

    footM:Set( kneeM )
    footM:Mul( footLocal )

end

--[[------------------------------------
    Where the feet are
    the server moves a stepping foot's landing a few times a second, as it closes in on it
    each new one eases in, or the foot would jump
    an anchored foot is in along its spike, a grip eases in, an impale's stab carries it straight in
    stepping, its pull out brings it out from as deep as it was, see legs.PlanSwing
--------------------------------------]]

-- where foot i's drawn, nil while it's dangling
-- leg is its IK's, its hip and pole set this frame, see poseBones
local function footTarget( ent, state, i, leg )
    if legs.IsDangling( ent, i ) then
        state.depths[i] = 0
        return

    end

    local now, dt = state.now, state.dt
    local to, stab = legs.StepTarget( ent, i )
    local start = legs.StepStart( ent, i )
    local eased = state.targets[i]
    -- a new step starts on its own target, easing would bend its swing toward the last one
    if not eased or eased.start ~= start then
        eased = { start = start, to = Vector( to ), stab = Vector( stab ), swing = {} }
        state.targets[i] = eased

    else
        local k = 1 - math.exp( -dt * drawCfg.landingEasePerSecond )
        eased.to = LerpVector( k, eased.to, to )
        eased.stab = LerpVector( k, eased.stab, stab )

    end
    local swing = legs.StepSwing( ent, i, eased.swing )
    swing.to, swing.stab = eased.to, eased.stab
    local pos = legs.SwingPos( ent, i, now, swing )

    local anchor = legs.AnchorOf( ent, i, now )
    local wantedDepth = anchor > 0 and legs.AnchorCfg( anchor ).depth or 0
    local depth = Lerp( 1 - math.exp( -dt * drawCfg.sinkEasePerSecond ), state.depths[i] or 0, wantedDepth )
    if anchor == legs.Impale or legs.IsStepping( ent, i, now ) then depth = wantedDepth end
    state.depths[i] = depth
    if depth < 0.1 then return pos end

    -- a new vector, pos can be the eased target itself
    return pos + legs.SpikeAxis( leg.hip, pos, leg.pole, legs.Defs[i] ) * depth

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
    local sinceLast = now - ( state.lastTime or now )
    local dt = math_Clamp( sinceLast, 0, 0.1 )
    state.lastTime = now
    state.now, state.dt, state.sinceLast = now, dt, sinceLast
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
    poseBallGun( ent, state, dt )

    for i, def in ipairs( legs.Defs ) do
        local hipM = world[def.hipBone]
        local leg = state.legIK[i] or {}
        state.legIK[i] = leg
        leg.hip = hipM:GetTranslation()
        -- the server's, so its knees are these
        leg.pole = legs.KneePole( ent, leg.hip )
        local target = footTarget( ent, state, i, leg )
        if target then solveLeg( hipM, world[def.kneeBone], world[def.footBone], target, leg ) end

    end
end

--[[---
    bones.BuildBones
    @desc Poses ent's bones, its BuildBonePositions callback, see Setup.
    @param ent Entity
---]]
function bones.BuildBones( ent )
    local state = ent.glee_StriderBones
    if not state then return end

    -- shadows and the like rebuild bones more than once a frame, only pose them once
    local frame = FrameNumber()
    if state.frame ~= frame then
        state.frame = frame
        poseBones( ent, state )
        scrape.Track( ent, state )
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
        Run again on one that's posing, it only adds what's missing, so this file autorefreshes onto striders already out.
    @param ent Entity
---]]
function bones.Setup( ent )
    local state = ent.glee_StriderBones
    if not state then
        state = {}
        ent.glee_StriderBones = state
        -- the legs reach ~500 down, and out past the body, from the entity's origin at the body
        ent:SetRenderBounds( Vector( -950, -950, -1000 ), Vector( 950, 950, 600 ) )
        -- through the table, so an autorefresh's new BuildBones is the one that runs
        ent:AddCallback( "BuildBonePositions", function( ... ) return bones.BuildBones( ... ) end )

    end

    local modelBones = {} -- [anim skeleton bone] = the model's bone
    for i, name in ipairs( skeleton.names ) do
        local modelBone = ent:LookupBone( name )
        if modelBone then modelBones[i - 1] = modelBone end

    end

    local fresh = {
        pose = anims.NewPose(),
        rig = {},
        world = {},
        body = Matrix(),
        bob = Matrix(),
        sway = Matrix(),
        targets = {}, -- [leg] = { start, to, stab, swing }, eased onto the server's
        legIK = {}, -- [leg] = its bones' own axes, its knee's last bend, its hip and pole this frame, see solveLeg
        depths = {}, -- [leg] = how far its foot's in, see legs.AnchorCfg
        ballGunYaw = 0, -- degrees the head's turned to aim, see poseBallGun
        ballGunPitch = 0,
        cuts = {}, -- [leg and side] = where it's going through a surface, see cl_striderscrape.lua
        printed = {}, -- [leg] = the start of the last step it's left a footprint for
        sparkLifted = {}, -- [leg] = the start of the last step its hip could spark lifting for, see cl_striderscrape.lua
        sparkLanded = {}, -- landing
    }
    for key, value in pairs( fresh ) do
        if state[key] == nil then state[key] = value end

    end
    state.modelBones = modelBones

end

for _, ent in ipairs( legs.All() ) do bones.Setup( ent ) end
