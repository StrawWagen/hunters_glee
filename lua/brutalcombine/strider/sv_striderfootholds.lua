terminator_Extras = terminator_Extras or {}

-- every surface a strider's foot could go, floors, walls and ceilings alike
-- lines are traced along all three axes, both ways, on a lattice, every hit is a foothold
-- built in chunks, only where a strider asks, a few ms a tick, then kept for the rest of the map
--
-- footholds.Request( pos, 600 ) -- true once everything within 600 of pos is built, queues it otherwise
-- local count = footholds.Gather( pos, 150, 500, out ) -- out is x, y, z, nx, ny, nz, then the next
--
-- brush only, props and doors move, so whoever plants a foot traces again, live
-- never on glass, legs go through it, see Glass
local footholds = terminator_Extras.glee_StriderFootholds or {}
terminator_Extras.glee_StriderFootholds = footholds
local cfg = terminator_Extras.glee_StriderCfg
local timing = terminator_Extras.glee_StriderTiming
local costCfg = cfg.Cost

footholds.Debugging = CreateConVar( "huntersglee_debug_striderfootholds", "0", { FCVAR_NONE }, "Draw the strider's footholds near each strider?" )

-- the lattice spacing, body nodes sit on the same lattice, see sv_stridersupport
footholds.Cell = 35

local cell = footholds.Cell
local chunkCells = 30
local chunkSize = cell * chunkCells
-- footholds are stored in buckets this big, so a reach sized query only reads a few
local bucketSize = cell * 4

-- a line stops at most this many times, a wall of thin brushes shouldn't hang the builder
local maxHitsPerLine = 16

-- built chunks and their footholds outlive autorefresh, they're expensive and the world doesn't change
footholds.buckets = footholds.buckets or {} -- [bucketKey] = { x, y, z, nx, ny, nz, x, ... }
footholds.chunks = footholds.chunks or {} -- [chunkKey] = "queued" or true once built
footholds.queue = footholds.queue or {} -- chunk keys, nearest to whoever asked first

local buckets = footholds.buckets
local chunks = footholds.chunks
local queue = footholds.queue

-- the chunk being built was lost with the old file's locals, and Request never queues a "queued" one again
-- so whatever was waiting is forgotten, the striders ask for it again next think
for key, built in pairs( chunks ) do
    if built ~= true then chunks[key] = nil end

end
table.Empty( queue )

local math_floor = math.floor

-- maps are ±16384, so these offsets keep every index positive
local function bucketKey( bx, by, bz )
    return ( bx + 128 ) + ( by + 128 ) * 256 + ( bz + 128 ) * 65536

end

local function chunkKey( cx, cy, cz )
    return ( cx + 32 ) + ( cy + 32 ) * 64 + ( cz + 32 ) * 4096

end

local function chunkCoords( key )
    local cx = key % 64 - 32
    local cy = math_floor( key / 64 ) % 64 - 32
    local cz = math_floor( key / 4096 ) - 32
    return cx, cy, cz

end

local function addFoothold( pos, normal )
    local key = bucketKey( math_floor( pos.x / bucketSize ), math_floor( pos.y / bucketSize ), math_floor( pos.z / bucketSize ) )
    local bucket = buckets[key]
    if not bucket then
        bucket = {}
        buckets[key] = bucket

    end
    local n = #bucket
    bucket[n + 1] = pos.x
    bucket[n + 2] = pos.y
    bucket[n + 3] = pos.z
    bucket[n + 4] = normal.x
    bucket[n + 5] = normal.y
    bucket[n + 6] = normal.z

end

--[[------------------------------------
    Glass
    a leg goes straight through glass, there are no footholds on it, and every trace that checks where a leg can go sees past it
    glass breaks, and footholds are kept for the whole map, one on a window outlived the window
    the leg shatters what it goes through, see Contact in sv_stridersolid.lua
    the body still won't fit through a window, its own traces stop at glass
--------------------------------------]]

local mostPanes = 8 -- glass after glass, this many, then whatever's next counts, glass or not

--[[---
    footholds.LegTrace
    @desc util.TraceLine as a leg sees the world, straight through glass, the result is the first thing past it.
        Fraction is of the last stretch it traced, not the whole line, read HitPos instead.
    @param data table, util.TraceLine's, with output, its start is put back after
    @return table, data.output
---]]
function footholds.LegTrace( data )
    local result = data.output
    util.TraceLine( data )
    if not result.Hit or result.MatType ~= MAT_GLASS then return result end

    local start = data.start
    local dir = data.endpos - start
    local length = dir:Length()
    dir:Div( length )
    local travelled = 0
    for _ = 1, mostPanes do
        local left = length - travelled
        if result.StartSolid then
            -- inside the pane, out the far side
            if result.AllSolid then break end
            travelled = travelled + left * result.FractionLeftSolid + 1

        elseif result.Hit and result.MatType == MAT_GLASS then
            -- 1 unit in, the next trace starts inside it
            travelled = travelled + left * result.Fraction + 1

        else
            break

        end
        if travelled >= length then
            result.Hit, result.HitPos, result.Fraction = false, Vector( data.endpos ), 1
            break

        end
        data.start = start + dir * travelled
        util.TraceLine( data )

    end
    data.start = start
    return result

end

--[[------------------------------------
    Building
--------------------------------------]]

local trResult = {}
local trData = {
    start = Vector( 0, 0, 0 ),
    endpos = Vector( 0, 0, 0 ),
    mask = MASK_SOLID_BRUSHONLY,
    output = trResult,
}

-- one lattice line, every surface it passes through the front of
-- the opposite direction's line catches the backs
local function traceLatticeLine( startPos, dir, length )
    local travelled = 0

    for _ = 1, maxHitsPerLine do
        if travelled >= length then return end

        trData.start = startPos + dir * travelled
        trData.endpos = startPos + dir * length
        util.TraceLine( trData )

        local left = length - travelled
        if trResult.StartSolid then
            if trResult.AllSolid then return end -- out in the void, or a solid block
            travelled = travelled + left * trResult.FractionLeftSolid + 1

        elseif trResult.Hit then
            -- displacements are one sided, hit from under, they'd read as a ceiling lying on the floor
            if not trResult.HitSky and trResult.MatType ~= MAT_GLASS and trResult.HitNormal:Dot( dir ) < 0 then
                addFoothold( trResult.HitPos, trResult.HitNormal )

            end
            -- 1 unit in, the next trace starts solid and skips to the far side
            travelled = travelled + left * trResult.Fraction + 1

        else
            return

        end
    end
end

-- the three axes, each with the two it's spread over
local lineAxes = {
    { along = Vector( 1, 0, 0 ), spreadA = Vector( 0, 1, 0 ), spreadB = Vector( 0, 0, 1 ) },
    { along = Vector( 0, 1, 0 ), spreadA = Vector( 1, 0, 0 ), spreadB = Vector( 0, 0, 1 ) },
    { along = Vector( 0, 0, 1 ), spreadA = Vector( 1, 0, 0 ), spreadB = Vector( 0, 1, 0 ) },
}

-- yields after every line, the tick hook decides when it's spent enough
local function buildChunk( key )
    local cx, cy, cz = chunkCoords( key )
    local chunkMin = Vector( cx * chunkSize, cy * chunkSize, cz * chunkSize )

    for _, axis in ipairs( lineAxes ) do
        local along = axis.along
        local backwards = -along
        for a = 0, chunkCells - 1 do
            for b = 0, chunkCells - 1 do
                local lineStart = chunkMin + axis.spreadA * ( a * cell ) + axis.spreadB * ( b * cell )
                traceLatticeLine( lineStart, along, chunkSize )
                traceLatticeLine( lineStart + along * chunkSize, backwards, chunkSize )
                coroutine.yield()

            end
        end
    end
end

local building -- { key, thread }

hook.Add( "Tick", "glee_strider_buildfootholds", function()
    if not building and #queue == 0 then return end

    local giveUpAt = SysTime() + costCfg.buildSecondsPerTick
    while SysTime() < giveUpAt do
        if not building then
            local key = table.remove( queue, 1 )
            if not key then return end
            building = { key = key, thread = coroutine.create( buildChunk ) }

        end

        local ok, err = coroutine.resume( building.thread, building.key )
        if not ok then
            ErrorNoHaltWithStack( "glee strider footholds, chunk build failed: " .. tostring( err ) )
            chunks[building.key] = true -- don't retry it forever
            building = nil

        elseif coroutine.status( building.thread ) == "dead" then
            chunks[building.key] = true
            building = nil

        end
    end
end )

--[[------------------------------------
    Asking
--------------------------------------]]

--[[---
    footholds.Request
    @desc Have the chunks within radius of pos built, nearest first.
    @param pos Vector
    @param radius number
    @return bool, true when they're all built already.
---]]
function footholds.Request( pos, radius )
    local allBuilt = true
    local x0, x1 = math_floor( ( pos.x - radius ) / chunkSize ), math_floor( ( pos.x + radius ) / chunkSize )
    local y0, y1 = math_floor( ( pos.y - radius ) / chunkSize ), math_floor( ( pos.y + radius ) / chunkSize )
    local z0, z1 = math_floor( ( pos.z - radius ) / chunkSize ), math_floor( ( pos.z + radius ) / chunkSize )

    for cx = x0, x1 do
        for cy = y0, y1 do
            for cz = z0, z1 do
                local key = chunkKey( cx, cy, cz )
                local state = chunks[key]
                if state == true then continue end

                allBuilt = false
                if state == "queued" then continue end

                chunks[key] = "queued"
                -- the chunk we're in jumps the queue, further ones wait their turn
                local inside = math_floor( pos.x / chunkSize ) == cx and math_floor( pos.y / chunkSize ) == cy and math_floor( pos.z / chunkSize ) == cz
                if inside then
                    table.insert( queue, 1, key )

                else
                    queue[#queue + 1] = key

                end
            end
        end
    end

    return allBuilt

end
footholds.Request = timing.Wrap( "footholds.Request", footholds.Request )

--[[---
    footholds.Gather
    @desc Fill out with every foothold between minDist and maxDist of pos, six numbers each, x, y, z, nx, ny, nz.
        Only what's built, Request first.
    @param pos Vector
    @param minDist number
    @param maxDist number
    @param out table, reused, entries past the returned count are stale
    @return number, how many footholds, out holds 6 times this many numbers
---]]
function footholds.Gather( pos, minDist, maxDist, out )
    local px, py, pz = pos.x, pos.y, pos.z
    local minSqr, maxSqr = minDist * minDist, maxDist * maxDist
    local count = 0
    local n = 0

    for bx = math_floor( ( px - maxDist ) / bucketSize ), math_floor( ( px + maxDist ) / bucketSize ) do
        for by = math_floor( ( py - maxDist ) / bucketSize ), math_floor( ( py + maxDist ) / bucketSize ) do
            for bz = math_floor( ( pz - maxDist ) / bucketSize ), math_floor( ( pz + maxDist ) / bucketSize ) do
                local bucket = buckets[bucketKey( bx, by, bz )]
                if not bucket then continue end

                for k = 1, #bucket, 6 do
                    local dx, dy, dz = bucket[k] - px, bucket[k + 1] - py, bucket[k + 2] - pz
                    local distSqr = dx * dx + dy * dy + dz * dz
                    if distSqr < minSqr or distSqr > maxSqr then continue end

                    out[n + 1] = bucket[k]
                    out[n + 2] = bucket[k + 1]
                    out[n + 3] = bucket[k + 2]
                    out[n + 4] = bucket[k + 3]
                    out[n + 5] = bucket[k + 4]
                    out[n + 6] = bucket[k + 5]
                    n = n + 6
                    count = count + 1

                end
            end
        end
    end

    return count

end

--[[------------------------------------
    Debugging
--------------------------------------]]

local debugGather = {}

-- a short line out of every foothold near pos, along its normal
function footholds.DebugDraw( pos, radius, duration )
    local count = footholds.Gather( pos, 0, radius, debugGather )
    local color = Color( 255, 255, 255 )
    for i = 0, count - 1 do
        local k = i * 6
        local spot = Vector( debugGather[k + 1], debugGather[k + 2], debugGather[k + 3] )
        local normal = Vector( debugGather[k + 4], debugGather[k + 5], debugGather[k + 6] )
        -- floors green, walls yellow, ceilings red
        color.r = 255 * math.Clamp( 1 - normal.z, 0, 1 )
        color.g = 255 * math.Clamp( 1 + normal.z, 0, 1 )
        color.b = 0
        debugoverlay.Line( spot, spot + normal * 12, duration, color, true )

    end
end

-- forget every chunk, for when the foothold code changes, the cache outlives autorefresh
concommand.Add( "glee_strider_rebuildfootholds", function( ply )
    if IsValid( ply ) and not ply:IsAdmin() then return end
    table.Empty( buckets )
    table.Empty( chunks )
    table.Empty( queue )
    building = nil

    -- scored from the old footholds
    local support = terminator_Extras.glee_StriderSupport
    if support then table.Empty( support.nodeCache ) end

end )
