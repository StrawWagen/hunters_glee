-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
terminator_Extras = terminator_Extras or {}

-- plays the strider model's own animations in Lua, from the data baked into anims/
-- the engine never animates the strider, every bone is set from here, so nothing fights the legs' IK
--
-- local pose = anims.NewPose()
-- anims.Clear( pose )
-- anims.Add( pose, "a_idle_high", idleCycle, 0.7 )
-- anims.Add( pose, "a_idle_low", idleCycle, 0.3 )
-- anims.Finish( pose )
-- anims.ToRig( pose, mats ) -- mats[0] to mats[16], model space, see anims/cl_animskeleton.lua for which is which
local anims = terminator_Extras.glee_StriderAnims or {}
terminator_Extras.glee_StriderAnims = anims

local skeleton = terminator_Extras.glee_StriderAnimSkeleton
local animData = terminator_Extras.glee_StriderAnimData

local boneCount = #skeleton.names
anims.BoneCount = boneCount

local math_floor = math.floor
local math_sqrt = math.sqrt
local math_max = math.max
local math_min = math.min

--[[------------------------------------
    Decoding
--------------------------------------]]

-- each frame is every bone's rotation, x y z of a quaternion over 32767, w worked out
-- then the root's position, then the position of each bone in vb, all over 8
-- every number is stored as the change from the same column one frame earlier
local function decode( raw )
    local data = raw.d
    local frames = raw.n
    local movers = #raw.vb
    local columns = boneCount * 3 + 3 + movers * 3
    if not istable( data ) or #data < frames * columns then return end

    local rotations, rootPositions, moverPositions = {}, {}, {}
    for m = 1, movers do moverPositions[m] = {} end

    local running = {}
    for c = 1, columns do running[c] = 0 end
    local read, column = 0, 0
    local function nextValue()
        read = read + 1
        column = column < columns and column + 1 or 1
        local value = running[column] + data[read]
        running[column] = value
        return value

    end

    for f = 0, frames - 1 do
        for b = 0, boneCount - 1 do
            local x, y, z = nextValue() / 32767, nextValue() / 32767, nextValue() / 32767
            local o = ( f * boneCount + b ) * 4
            rotations[o + 1], rotations[o + 2], rotations[o + 3] = x, y, z
            rotations[o + 4] = math_sqrt( math_max( 0, 1 - x * x - y * y - z * z ) )

        end
        for c = 1, 3 do rootPositions[f * 3 + c] = nextValue() / 8 end
        for m = 1, movers do
            local positions = moverPositions[m]
            for c = 1, 3 do positions[f * 3 + c] = nextValue() / 8 end

        end
    end

    local moverOf = {} -- [bone] = index into moverPositions
    for m, bone in ipairs( raw.vb ) do moverOf[bone] = m end

    return {
        frames = frames,
        loop = raw.loop,
        duration = math_max( ( frames - 1 ) / raw.fps, 0.001 ),
        rotations = rotations,
        rootPositions = rootPositions,
        moverPositions = moverPositions,
        moverOf = moverOf,
    }
end

-- decoded the first time each is asked for, the raw data is dropped then
anims.decoded = anims.decoded or {}
local decoded = anims.decoded

--[[---
    anims.Get
    @desc A decoded animation by its name in anims/, nil if there's none.
    @param name string
    @return table or nil, .duration in seconds, .loop
---]]
function anims.Get( name )
    local anim = decoded[name]
    if anim then return anim end

    local raw = animData[name]
    if not raw then return end

    anim = decode( raw )
    if not anim then return end
    decoded[name] = anim
    animData[name] = nil
    return anim

end

--[[------------------------------------
    Poses
--------------------------------------]]

function anims.NewPose()
    local pose = { rotations = {}, positions = {}, weight = 0 }
    anims.Clear( pose )
    return pose

end

function anims.Clear( pose )
    local rotations, positions = pose.rotations, pose.positions
    for i = 1, boneCount * 4 do rotations[i] = 0 end
    for i = 1, boneCount * 3 do positions[i] = 0 end
    pose.weight = 0

end

-- the two frames either side of cycle, and how far between them
local function framesAt( anim, cycle )
    if anim.loop then
        cycle = cycle - math_floor( cycle )

    else
        cycle = math.Clamp( cycle, 0, 1 )

    end
    local exact = cycle * ( anim.frames - 1 )
    local f0 = math_floor( exact )
    local f1 = math_min( f0 + 1, anim.frames - 1 )
    return f0, f1, exact - f0

end

--[[---
    anims.Add
    @desc Blends an animation into pose, at cycle, by weight. Call Finish once everything's added.
    @param pose table
    @param name string
    @param cycle number, 0 to 1 through it, looping ones wrap, the rest clamp
    @param weight number
---]]
function anims.Add( pose, name, cycle, weight )
    if weight <= 0.0001 then return end
    local anim = anims.Get( name )
    if not anim then return end

    local f0, f1, t = framesAt( anim, cycle )
    local source = anim.rotations
    local rotations = pose.rotations
    local first = pose.weight <= 0

    for b = 0, boneCount - 1 do
        local o0, o1 = ( f0 * boneCount + b ) * 4, ( f1 * boneCount + b ) * 4
        local x0, y0, z0, w0 = source[o0 + 1], source[o0 + 2], source[o0 + 3], source[o0 + 4]
        local x1, y1, z1, w1 = source[o1 + 1], source[o1 + 2], source[o1 + 3], source[o1 + 4]
        -- q and -q are the same rotation, blend the pair that's closer
        if x0 * x1 + y0 * y1 + z0 * z1 + w0 * w1 < 0 then x1, y1, z1, w1 = -x1, -y1, -z1, -w1 end
        local x, y, z, w = x0 + ( x1 - x0 ) * t, y0 + ( y1 - y0 ) * t, z0 + ( z1 - z0 ) * t, w0 + ( w1 - w0 ) * t

        local o = b * 4
        if not first and rotations[o + 1] * x + rotations[o + 2] * y + rotations[o + 3] * z + rotations[o + 4] * w < 0 then
            x, y, z, w = -x, -y, -z, -w

        end
        rotations[o + 1] = rotations[o + 1] + x * weight
        rotations[o + 2] = rotations[o + 2] + y * weight
        rotations[o + 3] = rotations[o + 3] + z * weight
        rotations[o + 4] = rotations[o + 4] + w * weight

    end

    local positions = pose.positions
    local roots = anim.rootPositions
    for c = 1, 3 do
        local v0, v1 = roots[f0 * 3 + c], roots[f1 * 3 + c]
        positions[c] = positions[c] + ( v0 + ( v1 - v0 ) * t ) * weight

    end

    local restPositions = skeleton.pos
    for b = 1, boneCount - 1 do
        local o = b * 3
        local m = anim.moverOf[b]
        if m then
            local moved = anim.moverPositions[m]
            for c = 1, 3 do
                local v0, v1 = moved[f0 * 3 + c], moved[f1 * 3 + c]
                positions[o + c] = positions[o + c] + ( v0 + ( v1 - v0 ) * t ) * weight

            end
        else
            local rest = restPositions[b + 1]
            for c = 1, 3 do
                positions[o + c] = positions[o + c] + rest[c] * weight

            end
        end
    end

    pose.weight = pose.weight + weight

end

--[[---
    anims.Finish
    @desc Normalizes a pose once everything's added. Nothing added, it's the rest pose.
    @param pose table
---]]
function anims.Finish( pose )
    local rotations, positions = pose.rotations, pose.positions
    local weight = pose.weight

    if weight <= 0 then
        for b = 0, boneCount - 1 do
            local rest = skeleton.quat[b + 1]
            local o = b * 4
            rotations[o + 1], rotations[o + 2], rotations[o + 3], rotations[o + 4] = rest[1], rest[2], rest[3], rest[4]
            local restPos = skeleton.pos[b + 1]
            local op = b * 3
            -- the root sits at the origin, the anims move it from there
            if b == 0 then
                positions[1], positions[2], positions[3] = 0, 0, 0

            else
                positions[op + 1], positions[op + 2], positions[op + 3] = restPos[1], restPos[2], restPos[3]

            end
        end
        pose.weight = 1
        return

    end

    for b = 0, boneCount - 1 do
        local o = b * 4
        local x, y, z, w = rotations[o + 1], rotations[o + 2], rotations[o + 3], rotations[o + 4]
        local len = math_sqrt( x * x + y * y + z * z + w * w )
        if len < 1e-6 then
            rotations[o + 1], rotations[o + 2], rotations[o + 3], rotations[o + 4] = 0, 0, 0, 1

        else
            rotations[o + 1], rotations[o + 2], rotations[o + 3], rotations[o + 4] = x / len, y / len, z / len, w / len

        end
    end
    for i = 1, boneCount * 3 do positions[i] = positions[i] / weight end
    pose.weight = 1

end

--[[------------------------------------
    Bones
--------------------------------------]]

local function setFromQuaternion( m, x, y, z, w, px, py, pz )
    m:SetUnpacked(
        1 - 2 * ( y * y + z * z ), 2 * ( x * y - w * z ), 2 * ( x * z + w * y ), px,
        2 * ( x * y + w * z ), 1 - 2 * ( x * x + z * z ), 2 * ( y * z - w * x ), py,
        2 * ( x * z - w * y ), 2 * ( y * z + w * x ), 1 - 2 * ( x * x + y * y ), pz,
        0, 0, 0, 1 )

end

local localMatrix = Matrix()

--[[---
    anims.ToRig
    @desc A finished pose as model space bone matrices, parents first.
    @param pose table
    @param out table, filled 0 to BoneCount - 1, reused between calls
---]]
function anims.ToRig( pose, out )
    local parents = skeleton.parent
    local rotations, positions = pose.rotations, pose.positions

    for b = 0, boneCount - 1 do
        local o, op = b * 4, b * 3
        local m = out[b]
        if not m then
            m = Matrix()
            out[b] = m

        end

        local parent = parents[b + 1]
        if parent < 0 then
            setFromQuaternion( m, rotations[o + 1], rotations[o + 2], rotations[o + 3], rotations[o + 4], positions[op + 1], positions[op + 2], positions[op + 3] )

        else
            setFromQuaternion( localMatrix, rotations[o + 1], rotations[o + 2], rotations[o + 3], rotations[o + 4], positions[op + 1], positions[op + 2], positions[op + 3] )
            m:Set( out[parent] )
            m:Mul( localMatrix )

        end
    end
end
