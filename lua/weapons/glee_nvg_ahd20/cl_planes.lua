-- The ground survey's planes, included by cl_init.lua.
-- a dot stays a dot while the survey has only glimpsed a patch of the floor. where the marks fill neighbouring
-- cells into a rectangle, the rectangle is drawn as one filled plane instead, and the dots under it are
-- dropped: enough points together to describe a floor.
-- a plane is only ever built out of whole marked cells, so it never covers floor that hasn't been found and
-- never bridges two surfaces that aren't touching. every rectangle is fitted to the marks under it, so a floor
-- that slopes is one tilted plane rather than a run of dots. a cell whose marks don't fit that plane - a
-- tabletop, a step - is let go and the plane fitted again without it, so its marks keep their dots instead of
-- costing the floor its plane. the sky over them splits them too, so a plane is either blue or yellow and never
-- mixes the two. a cell holding two floors at once - a hallway with the storey above it found too - is split
-- into one floor for each height, and each is fitted and drawn on its own.
-- building walks every mark, so it runs as a coroutine a slice at a time, started by cl_ground once enough new
-- ground has been found. the planes already drawn stay up until a walk commits its own set. see refreshPlanes.

local GleePlanes = {}

local cellSize = 48 -- the grid marks snap to, see SWEP.MarkCell
local minCells = 6 -- a plane needs at least this many marked cells under it
local minSpan = 3 -- and at least this many cells along one of its sides, so a short row of dots stays dots
local maxStep = 64 -- how far the floor may climb from one row of cells to the next and still be one plane
local maxResidual = 10 -- how far a mark may sit off the plane fitted through its rectangle
local maxCellOffset = 18 -- how far a whole cell's marks may sit off that plane and still be part of the floor
local maxSlope = 1.1 -- a floor steeper than this isn't walkable, so it isn't drawn as one
local clusterGap = 32 -- how far apart two marks in one cell can be and still be the same floor: a tabletop is a
-- floor of its own, while a slope's rise across a cell stays together

GleePlanes.planes = {}
GleePlanes.covered = {}
GleePlanes.count = 0
GleePlanes.version = 0 -- stepped whenever the set changes, so drawing knows whether its pixels match it

SWEP.GroundPlanes = GleePlanes

local planes = GleePlanes.planes
local covered = GleePlanes.covered
local coveredCount = 0 -- how many of covered were written by the last build, so a wipe can clear them

-- the build's scratch, kept between builds so that walking the map allocates next to nothing: a mark's own
-- coordinates, the cell it landed in, and the pools its lists and cell tables come back out of. a mark is
-- packed as its height in thousandths and its index in one number, so a cell's marks sort as plain numbers,
-- and a cell's key is its row and column packed into one, so nothing on the walk builds a string
local packScale = 4194304 -- room for four million marks to a map
local zScale = 4096 -- a mark's height is packed in four-thousandths of a unit, far finer than any fit
local zBias = 67108864 -- shifted up so a height below sea level still packs positive
local cellKeyBias = 32768
local cellKeyStride = 65536

local scratchX, scratchY, scratchZ, scratchCell = {}, {}, {}, {}
local markCells = {}
local cellOrder = {}
local listPool, cellPool = {}, {}
local sumsTable = {}

-- what a packed mark was made of: its height, or its index
local function markHeight( packed )
    return ( math.floor( packed / packScale ) - zBias ) / zScale
end

local function packedIndex( packed )
    return packed - math.floor( packed / packScale ) * packScale
end

-- the lens sees the planes in perspective, so a corner can sit behind the eyes, where dividing by its depth
-- would turn the shape inside out. the flat buffers a quad is clipped and projected through, three numbers a
-- corner: ahead first, then left, then up
local quad, quadOut = {}, {}
local nearClip = 0.5

GleePlanes.quad = quad
GleePlanes.quadOut = quadOut


-- Building them --------------------------------------------------------------
-- the marks are bucketed by the sky over them, then by grid row, then by grid column, a cell keeping the sums
-- a plane through its marks is fitted from. the floor is then carved into rectangles from the left of each
-- row: a rectangle takes the run of cells it finds there and grows down the rows below for as long as whole
-- rows of that run keep going, trimming its ends to whatever part is still there. it's the trim that lets a
-- floor with a ragged edge merge into one plane instead of fraying into a row of strips one cell tall.
-- a finished rectangle is fitted to the marks under it rather than drawn flat at their average height, so a
-- floor that slopes is one tilted plane and its corners sit on the slope. marks that don't fit that plane are
-- a step or a ledge, and the rectangle stays dots.

local function gridOf( v ) -- the cell index one coordinate falls in, x or y alike
    return math.floor( v / cellSize )
end

local buildCo -- the walk in flight, or nil

-- drops the planes and the dots they were covering, without waiting for the next build: used when the map is
-- wiped, so a cleared map doesn't draw the last one for half a second
function GleePlanes.clear()
    buildCo = nil -- a walk in flight is holding marks that are about to go
    for i = 1, coveredCount do covered[i] = nil end
    coveredCount = 0

    for i = 1, GleePlanes.count do planes[i] = nil end
    GleePlanes.count = 0
    GleePlanes.version = GleePlanes.version + 1
end

-- z = a * x + b * y + c through a set of marks, by least squares, from the sums kept per cell. a rectangle one
-- cell wide has no spread in x, and one cell tall none in y, so the slope along that axis can't be read: it is
-- left flat and the other one fitted on its own. nil only where there is no spread at all
local function fitPlane( sums )
    local n, sz, sx, sy = sums.n, sums.sz, sums.sx, sums.sy
    local sxx, sxy, syy = sums.sxx, sums.sxy, sums.syy
    local sxz, syz = sums.sxz, sums.syz

    local varX = sxx * n - sx * sx
    local varY = syy * n - sy * sy

    if varY <= 1e-9 * ( syy * n + 1 ) then
        if varX <= 1e-9 * ( sxx * n + 1 ) then return nil end
        local a = ( sxz * n - sx * sz ) / varX
        return a, 0, ( sz - a * sx ) / n

    end

    if varX <= 1e-9 * ( sxx * n + 1 ) then
        local b = ( syz * n - sy * sz ) / varY
        return 0, b, ( sz - b * sy ) / n

    end

    local det = sxx * ( syy * n - sy * sy )
        - sxy * ( sxy * n - sy * sx )
        + sx * ( sxy * sy - syy * sx )
    if math.abs( det ) <= 1e-9 * ( sxx * syy * n + 1 ) then return nil end

    local a = ( sxz * ( syy * n - sy * sy )
        - sxy * ( syz * n - sy * sz )
        + sx * ( syz * sy - syy * sz ) ) / det

    local b = ( sxx * ( syz * n - sy * sz )
        - sxz * ( sxy * n - sy * sx )
        + sx * ( sxy * sz - syz * sx ) ) / det

    local c = ( sxx * ( syy * sz - syz * sy )
        - sxy * ( sxy * sz - syz * sx )
        + sxz * ( sxy * sy - syy * sx ) ) / det

    return a, b, c
end

-- the sums a plane through a rectangle is fitted from, cleared and then filled a cell at a time: every cell
-- in the rectangle first, then only the ones that stayed after a cell off the plane was let go
local function clearSums( sums )
    sums.n, sums.sz, sums.szz = 0, 0, 0
    sums.sx, sums.sy = 0, 0
    sums.sxx, sums.sxy, sums.syy = 0, 0, 0
    sums.sxz, sums.syz = 0, 0

end

local function addCell( sums, cell )
    sums.n = sums.n + cell.n
    sums.sz = sums.sz + cell.sz
    sums.szz = sums.szz + cell.szz
    sums.sx = sums.sx + cell.sx
    sums.sy = sums.sy + cell.sy
    sums.sxx = sums.sxx + cell.sxx
    sums.sxy = sums.sxy + cell.sxy
    sums.syy = sums.syy + cell.syy
    sums.sxz = sums.sxz + cell.sxz
    sums.syz = sums.syz + cell.syz

end

-- the walk below reads every mark, and at a map's worth of marks that is more than one frame can spare. it
-- runs as a coroutine: every so many cells it yields, and each frame hands it a short slice of its time, so
-- a rebuild rolls across a few frames instead of hitching one. the planes already drawn stay up until the
-- new set is committed at the end, so the map doesn't blink while the walk reads it.

function GleePlanes.building()
    return buildCo ~= nil
end

local frameSlice = 0.002 -- how long a frame may spend on a walk before handing the rest to the next one

function GleePlanes.step( budget )
    if not buildCo then return end

    local stopAt = SysTime() + ( budget or frameSlice )
    while buildCo do
        local ok, err = coroutine.resume( buildCo )
        if not ok then
            buildCo = nil
            ErrorNoHalt( "[glee_ahd20] plane build stopped: " .. tostring( err ) .. "\n" )
            return

        end
        if coroutine.status( buildCo ) == "dead" then buildCo = nil end
        if SysTime() >= stopAt then return end

    end
end

local runBuild

function GleePlanes.build( marks, skies, markTotal )
    if markTotal == 0 then
        GleePlanes.clear()
        return

    end

    buildCo = coroutine.create( function() runBuild( marks, skies, markTotal ) end )
    GleePlanes.step()
end

function runBuild( marks, skies, markTotal )
    local work, slice = 0, 256
    local function breathe()
        work = work + 1
        if work >= slice then
            work = 0
            coroutine.yield()

        end
    end

    local planeCount = 0
    local nextPlanes = {}
    local markX, markY, markZ, markCell = scratchX, scratchY, scratchZ, scratchCell
    local cellSlot, listSlot = 0, 0

    -- a rectangle big enough to stand in for its dots, and flat enough to be one floor, or nothing
    local function finish( rect, rows )
        if rect.cells < minCells then return false end
        if rect.x1 - rect.x0 + 1 < minSpan and rect.height < minSpan then return false end

        local sums = sumsTable
        clearSums( sums )

        for cy = rect.y0, rect.y1 do
            local row = rows[cy]
            for cx = rect.x0, rect.x1 do
                addCell( sums, row[cx] )
                breathe()

            end
        end

        local a, b, c = fitPlane( sums )
        if not a then return false end

        -- a cell whose own marks sit well off that plane is another surface inside the rectangle, a tabletop
        -- over the floor. it is let go and the plane is fitted again over the cells that stayed, so a table
        -- costs its own cell's dots rather than the whole floor's plane
        local kept = 0
        for cy = rect.y0, rect.y1 do
            local row = rows[cy]
            for cx = rect.x0, rect.x1 do
                local cell = row[cx]
                local off = ( cell.sz - ( a * cell.sx + b * cell.sy + c * cell.n ) ) / cell.n
                if math.abs( off ) > maxCellOffset then
                    cell.outlier = true

                else
                    cell.outlier = nil
                    kept = kept + 1

                end
                breathe()

            end
        end
        if kept < minCells then return false end

        if kept < rect.cells then
            clearSums( sums )

            for cy = rect.y0, rect.y1 do
                local row = rows[cy]
                for cx = rect.x0, rect.x1 do
                    local cell = row[cx]
                    if not cell.outlier then addCell( sums, cell ) end
                    breathe()

                end
            end

            a, b, c = fitPlane( sums )
            if not a then return false end

        end

        if math.abs( a ) > maxSlope or math.abs( b ) > maxSlope then return false end

        -- how far the marks that stayed sit off that plane: a step or a ledge is off by more than this
        local rss = sums.szz - ( a * sums.sxz + b * sums.syz + c * sums.sz )
        if rss < 0 then rss = 0 end
        if math.sqrt( rss / sums.n ) > maxResidual then return false end

        rect.a, rect.b, rect.c = a, b, c
        rect.xa = rect.x0 * cellSize
        rect.xb = ( rect.x1 + 1 ) * cellSize
        rect.ya = rect.y0 * cellSize
        rect.yb = ( rect.y1 + 1 ) * cellSize

        -- its four corners, in the order the passes draw them
        rect.zA = a * rect.xa + b * rect.ya + c
        rect.zB = a * rect.xa + b * rect.yb + c
        rect.zC = a * rect.xb + b * rect.yb + c
        rect.zD = a * rect.xb + b * rect.ya + c

        -- the cells are the rectangle's now: nothing carves them again, and the marks on it are found and
        -- dropped at the end
        for cy = rect.y0, rect.y1 do
            local row = rows[cy]
            for cx = rect.x0, rect.x1 do
                local cell = row[cx]
                if not cell.outlier then
                    cell.rect = rect
                    cell.used = true

                end
                breathe()

            end
        end

        planeCount = planeCount + 1
        nextPlanes[planeCount] = rect

        return true
    end

    -- the marks by cell first: one cell can hold two floors, the hallway and the storey over it, and each of
    -- those is a floor of its own to be fitted. the coordinates are read once here and the marks go into
    -- their cell as packed numbers, so this walk neither allocates nor builds a key string
    table.Empty( markCells )

    local cellCount = 0
    for i = 1, markTotal do
        local x, y, z = marks[i]:Unpack()
        markX[i], markY[i], markZ[i] = x, y, z
        markCell[i] = nil

        local key = ( gridOf( y ) + cellKeyBias ) * cellKeyStride + ( gridOf( x ) + cellKeyBias )
        local list = markCells[key]
        if not list then
            listSlot = listSlot + 1
            list = listPool[listSlot]
            if not list then
                list = { n = 0 }
                listPool[listSlot] = list

            end
            for j = 1, list.n do list[j] = nil end
            list.n = 0
            markCells[key] = list
            cellCount = cellCount + 1
            cellOrder[cellCount] = key

        end
        list.n = list.n + 1
        list[list.n] = ( math.floor( z * zScale ) + zBias ) * packScale + i
        breathe()

    end

    local byKey, buckets = {}, {}
    local bucketCount = 0

    for k = 1, cellCount do
        local list = markCells[cellOrder[k]]
        -- one mark is the cell's whole story: no sort to run, the sort's own setup would cost more
        if list.n > 1 then table.sort( list ) end

        -- up the cell's marks: a jump taller than clusterGap is where one floor ends and the next begins
        local from, floor, listed = 1, 0, list.n
        while from <= listed do
            local last = from
            while last < listed and markHeight( list[last + 1] ) - markHeight( list[last] ) <= clusterGap do
                last = last + 1

            end

            local first = list[from]
            local span = markHeight( list[last] ) - markHeight( first )

            -- taller than a walkable slope could lift a cell: a stack of ledges, and no floor
            if span <= clusterGap then
                floor = floor + 1
                local firstIndex = packedIndex( first )
                local sky = skies[firstIndex]
                -- a floor under open sky is its own plane: the map's two colours never share a rectangle
                local key = floor * 2 + ( sky and 1 or 0 )

                local bucket = byKey[key]
                if not bucket then
                    bucket = { sky = sky, rows = {}, ys = {}, rowCount = 0 }
                    byKey[key] = bucket
                    bucketCount = bucketCount + 1
                    buckets[bucketCount] = bucket

                end

                local cy = gridOf( markY[firstIndex] )
                local row = bucket.rows[cy]
                if not row then
                    row = {}
                    bucket.rows[cy] = row
                    bucket.rowCount = bucket.rowCount + 1
                    bucket.ys[bucket.rowCount] = cy

                end

                local cx = gridOf( markX[firstIndex] )
                local cell = row[cx]
                if not cell then
                    cellSlot = cellSlot + 1
                    cell = cellPool[cellSlot]
                    if not cell then
                        cell = {}
                        cellPool[cellSlot] = cell

                    end
                    cell.n, cell.sz, cell.szz = 0, 0, 0
                    cell.sx, cell.sy = 0, 0
                    cell.sxx, cell.sxy, cell.syy = 0, 0, 0
                    cell.sxz, cell.syz = 0, 0
                    cell.rect, cell.used, cell.outlier = nil, nil, nil
                    row[cx] = cell

                end

                -- the sums a plane through these marks is fitted from, this floor's marks alone
                for n = from, last do
                    local mi = packedIndex( list[n] )
                    local x, y, z = markX[mi], markY[mi], markZ[mi]
                    cell.n = cell.n + 1
                    cell.sz = cell.sz + z
                    cell.szz = cell.szz + z * z
                    cell.sx = cell.sx + x
                    cell.sy = cell.sy + y
                    cell.sxx = cell.sxx + x * x
                    cell.sxy = cell.sxy + x * y
                    cell.syy = cell.syy + y * y
                    cell.sxz = cell.sxz + x * z
                    cell.syz = cell.syz + y * z
                    markCell[mi] = cell

                end
            end

            breathe()

            from = last + 1

        end
    end

    for k = 1, bucketCount do
        local bucket = buckets[k]
        local ys, rows = bucket.ys, bucket.rows
        table.sort( ys )

        for yi = 1, bucket.rowCount do
            local cy = ys[yi]
            local row = rows[cy]

            local xs, xsCount = {}, 0
            for cx in pairs( row ) do
                xsCount = xsCount + 1
                xs[xsCount] = cx

            end

            if xsCount > 0 then
                table.sort( xs )
                breathe()

                for xi = 1, xsCount do
                    local x0 = xs[xi]
                    local cell = row[x0]
                    if not cell.used then
                        -- the run to the right that keeps climbing at the same rate: a step in the floor is
                        -- where two of them stop being the same surface, and the run ends there
                        local x1, prevZ = x0, cell.sz / cell.n
                        while true do
                            local nxt = row[x1 + 1]
                            if not ( nxt and not nxt.used ) then break end
                            local nz = nxt.sz / nxt.n
                            if math.abs( nz - prevZ ) > maxStep then break end
                            x1 = x1 + 1
                            breathe()
                            prevZ = nz

                        end

                        -- then the rows below: whole rows of that run, trimmed to whichever part of it is
                        -- still there, still free, and still the height of the row above it
                        local y1 = cy
                        while true do
                            local below = rows[y1 + 1]
                            if not below then break end

                            local above = rows[y1]
                            local lo, hi, runLo
                            for cx = x0, x1 do
                                local next = below[cx]
                                local keeps = next and not next.used
                                if keeps then
                                    local prev = above[cx]
                                    keeps = math.abs( ( next.sz / next.n ) - ( prev.sz / prev.n ) ) <= maxStep

                                end

                                breathe()

                                if keeps then
                                    if not runLo then runLo = cx end

                                elseif runLo then
                                    if not lo or cx - 1 - runLo > hi - lo then lo, hi = runLo, cx - 1 end
                                    runLo = nil

                                end
                            end
                            if runLo and ( not lo or x1 - runLo > hi - lo ) then lo, hi = runLo, x1 end
                            if not lo then break end

                            x0, x1 = lo, hi
                            y1 = y1 + 1

                        end

                        finish( {
                            x0 = x0,
                            x1 = x1,
                            y0 = cy,
                            y1 = y1,
                            height = y1 - cy + 1,
                            cells = ( x1 - x0 + 1 ) * ( y1 - cy + 1 ),
                            sky = bucket.sky,
                        }, rows )

                    end
                end
            end
        end
    end

    -- the covered flags go into a table of their own and are swapped in with the planes below: the drawing
    -- reads covered every frame, and a walk that wrote into the live set dropped the dots before the planes
    -- replacing them had landed
    local nextCovered = {}

    for i = 1, markTotal do
        breathe()

        local cell = markCell[i]
        local rect = cell and cell.rect

        -- a mark over a plane that isn't on it is another floor in the same column, and keeps its dot
        if rect and math.abs( markZ[i] - ( rect.a * markX[i] + rect.b * markY[i] + rect.c ) ) <= maxResidual then
            nextCovered[i] = true

        end
    end

    -- the set is whole: put it where the drawing reads from
    for i = 1, coveredCount do covered[i] = nil end
    covered = nextCovered
    GleePlanes.covered = covered
    coveredCount = markTotal
    local drawn = GleePlanes.planes
    for i = 1, planeCount do drawn[i] = nextPlanes[i] end
    for i = planeCount + 1, GleePlanes.count do drawn[i] = nil end
    GleePlanes.count = planeCount
    GleePlanes.version = GleePlanes.version + 1

end


-- Clipping a plane to the lens -------------------------------------------------
-- Sutherland and Hodgman against the near plane: every corner in front stays, every edge that crosses the
-- plane is cut where it crosses, and a quad comes back as itself or as one extra point. corners go in through
-- GleePlanes.quad and come out in GleePlanes.quadOut, ready to be projected.

function GleePlanes.clipQuad( count )
    local ins, outs = quad, quadOut
    local outCount = 0

    for i = 0, count - 1 do
        local a = i * 3
        local b = ( ( i + 1 ) % count ) * 3

        local pa, pl, pu = ins[a + 1], ins[a + 2], ins[a + 3]
        local qa, ql, qu = ins[b + 1], ins[b + 2], ins[b + 3]
        local pIn = pa >= nearClip
        local qIn = qa >= nearClip

        if pIn then
            outCount = outCount + 1
            local o = outCount * 3
            outs[o - 2], outs[o - 1], outs[o] = pa, pl, pu

        end

        if pIn ~= qIn then
            local t = ( nearClip - pa ) / ( qa - pa )
            outCount = outCount + 1
            local o = outCount * 3
            outs[o - 2] = nearClip
            outs[o - 1] = pl + ( ql - pl ) * t
            outs[o] = pu + ( qu - pu ) * t

        end
    end

    return outCount

end
