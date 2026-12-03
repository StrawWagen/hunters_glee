local minusFiveHundred = Vector( 0, 0, -500 )
local minusOne = Vector( 0, 0, -500 )
local IsValid = IsValid
local entMeta = FindMetaTable( "Entity" )

function GM:getFloor( pos )
    local Dat = {
        start = pos,
        endpos = pos + minusFiveHundred,
        mask = MASK_NPCWORLDSTATIC
    }
    local Trace = util.TraceLine( Dat )
    if not Trace.HitWorld then return pos end
    return Trace.HitPos, Trace
end

-- other cool function
function GM:getNearestNav( pos, distance )
    if not pos then return NULL end
    local Dat = {
        start = pos,
        endpos = pos + minusFiveHundred,
        mask = MASK_NPCWORLDSTATIC
    }
    local Trace = util.TraceLine( Dat )
    if Trace.HitNonWorld then
        local isFunc = string.StartWith( Trace.Entity:GetClass(), "func_" )
        if not isFunc then return NULL end
    end
    local navArea = navmesh.GetNearestNavArea( pos, false, distance, false, true, -2 )
    if not navArea then return NULL end
    if not navArea:IsValid() then return NULL end
    return navArea

end

function GM:getNearestNavFloor( pos, distance, dropDistance )
    if not pos then return NULL end
    distance = distance or 2000
    dropDistance = dropDistance or distance
    local offset = minusOne * distance
    local Dat = {
        start = pos,
        endpos = pos + offset,
        mask = MASK_NPCWORLDSTATIC
    }
    local Trace = util.TraceLine( Dat )
    if not Trace.HitWorld then return NULL end
    local navArea = navmesh.GetNearestNavArea( Trace.HitPos, false, distance, false, true, -2 )
    if not navArea then return NULL end
    if not navArea:IsValid() then return NULL end
    return navArea

end

-- cool function that lets us find nearest point on nav
function GM:getNearestPosOnNav( pos, distance )
    local distIn = distance or 2000
    local result = { pos = nil, area = NULL }
    if not pos then return result end
    local navFound = self:getNearestNav( pos, distIn )
    if not navFound then return result end
    if not navFound:IsValid() then return result end
    result = { pos = navFound:GetClosestPointOnArea( pos ), area = navFound }
    return result

end

-- glee's own start lookup, it checks ground and won't start on props
function GM:findValidNavResult( data, start, radius, scoreFunc, noMoreOptionsMin )
    local startArea
    if isvector( start ) then
        startArea = self:getNearestPosOnNav( start ).area

    end
    -- looked up at call time, the terminator entity code loads after the gamemode
    return terminator_Extras.FindValidNavResult( {
        data = data,
        start = start,
        radius = radius,
        scoreFunc = scoreFunc,
        noMoreOptionsMin = noMoreOptionsMin,
        maxOperations = 300,
        canUseLadders = true,
        startArea = startArea,

    } )
end

function GM:IsOverDisplacement( pos )
    local tr = terminator_Extras.getFloorTr( pos )
    if tr.HitTexture ~= "**displacement**" then return nil, tr end
    return true, tr

end

local posIsUnderDisplacement = terminator_Extras.posIsUnderDisplacement

function GM:IsUnderDisplacement( pos )
    return posIsUnderDisplacement( pos )

end

local underDisplacementOffset = Vector()

-- check the actual pos + visible spots nearby to truly know if a point is under a displacement
-- rather expensive! but it works!
function GM:IsUnderDisplacementExtensive( pos )
    local underBasic, underNested = posIsUnderDisplacement( pos )
    if underBasic or underNested then return true end

    local traceStruct = {
        mask = MASK_SOLID_BRUSHONLY,
        start = pos,
    }
    for index = 1, 100 do
        -- check next to the pos to see if there's any empty space next to it
        underDisplacementOffset.x = math.Rand( -1, 1 ) * ( index^1.5 )
        underDisplacementOffset.y = math.Rand( -1, 1 ) * ( index^1.5 )
        local checkingPos = pos + underDisplacementOffset
        if not util.IsInWorld( checkingPos ) then continue end

        traceStruct.endpos = checkingPos

        local seePosResult = util.TraceLine( traceStruct )
        -- this way goes into a wall
        if seePosResult.Hit then continue end

        local checkingIsUnder, checkingIsNested = self:IsUnderDisplacement( checkingPos )
        if checkingIsUnder or checkingIsNested then return true end

    end
    return false

end

function GM:getFurthestConnectedNav( start, dist, ignoreBlocker )
    local res = self:getNearestPosOnNav( start, 20000 )
    local startArea = res.area

    if not startArea:IsValid() then return end

    local scoreData = {}
    scoreData.startPos = start
    scoreData.allowUnderwater = startArea:IsUnderwater()

    local scoreFunction = function( scoreData, area1, area2 )

        if area2:IsBlocked() and not ignoreBlocker then return 0 end

        local area2Center = area2:GetCenter()
        local distanceTravelled = area2Center:DistToSqr( scoreData.startPos )
        local score = distanceTravelled ^ math.Rand( 0.5, 1.5 ) --ree not random enough

        if area2:IsUnderwater() and not scoreData.allowUnderwater then
            score = 0
        end

        if not area2:IsConnected( area1 ) then
            score = 0
        end

        --debugoverlay.Text( area1:GetCenter(), math.Round( math.sqrt( score ) ), 40, false )

        return score

    end
    return self:findValidNavResult( scoreData, start, dist, scoreFunction )

end

local vec40Z = Vector( 0, 0, 40 )

function GM:GetNearbyWalkableArea( playerReference, start, count, occupiedSpawnAreas )
    local spawnTraceOffset = vec40Z
    local res = self:getNearestPosOnNav( start, 20000 )
    local startArea = res.area

    if not IsValid( startArea ) then return end
    local canBeUnderwater = startArea:IsUnderwater()

    local scoreData = {}
    scoreData.startPos = res.pos
    scoreData.allowUnderwater = startArea:IsUnderwater()
    scoreData.traceOffset = spawnTraceOffset
    scoreData.occupiedSpawnAreas = occupiedSpawnAreas or {}
    scoreData.behindClip = {} -- areas we only reached through a playerclip

    local scoreFunction = function( scoreData, area1, area2 )
        local area2Id = area2:GetID()
        local behindClip = scoreData.behindClip

        if scoreData.occupiedSpawnAreas[area2Id] then return 0 end
        if area2:IsUnderwater() and not canBeUnderwater then return 0 end

        -- past a clip, everything stays last choice, or the search leaks into clipped off areas
        -- ladders skip this func and copy the score, so clip -> ladder -> area loses the mark. probably won't ever happen
        if behindClip[area1:GetID()] then
            behindClip[area2Id] = true
            return 1

        end

        local area2Center = area2:GetCenter()
        local distanceTravelled = area2Center:DistToSqr( scoreData.startPos )
        local score = distanceTravelled * math.Rand( 0.5, 1.5 )
        local traceOffset = scoreData.traceOffset

        -- pass thru these crappy areas but only if they're the last choice
        if area2:IsUnderwater() and not scoreData.allowUnderwater then
            score = 1
        end
        if area2:GetSizeX() < 50 then
            score = 1
        end
        if area2:GetSizeY() < 50 then
            score = 1
        end

        if score > 0 then

            local startPos = area1:GetCenter() + traceOffset
            if area1 == startArea then
                startPos = playerReference:GetShootPos()
            end

            local traceData = {
                start = startPos,
                endpos = area2:GetCenter() + traceOffset,
                mask = CONTENTS_PLAYERCLIP
            }

            local trace = util.TraceLine( traceData )

            -- crappy too, open but last choice, so another neighbour can still rescore it
            if trace.Hit or trace.StartSolid then
                behindClip[area2Id] = true
                return 1

            end
        end

        --debugoverlay.Text( area2:GetCenter(), math.Round( math.sqrt( score ) ), 5, false  )

        -- a clean way in, the search keeps whichever score came last
        behindClip[area2Id] = nil
        return score

    end

    local radAdd = count * 100

    local outPos, outArea = self:findValidNavResult( scoreData, start, math.random( 300, 800 ) + radAdd, scoreFunction )

    if not outPos then return end
    -- escaping the radius ignores score, so a clipped off area can still come back
    if scoreData.behindClip[outArea:GetID()] then return end

    local traceData = {
        start = playerReference:GetShootPos(),
        endpos = outPos + spawnTraceOffset,
        mask = CONTENTS_PLAYERCLIP
    }

    local trace = util.TraceLine( traceData )
    if trace.Hit then return end

    return outPos, outArea

end


function plyIsHuntable( _, ply )
    if entMeta.Health( ply ) <= 0 then return false end
    if not ply.glee_FullLoaded then return false end
    if hook.Run( "glee_ply_blockhuntability", ply ) then return false end

    return true

end

GM.plyIsHuntable = plyIsHuntable

function GM:returnHuntablePlysIn( stuff )
    local huntableStuff = {}
    for _, curr in pairs( stuff ) do
        if plyIsHuntable( nil, curr ) then
            table.insert( huntableStuff, curr )

        end
    end
    return huntableStuff
end

function GM:countHuntablePlayers()
    local aliveCount = 0
    for _, curr in pairs( player.GetAll() ) do
        if plyIsHuntable( nil, curr ) then
            aliveCount = aliveCount + 1

        end
    end
    return aliveCount
end


function GM:getRemaining( num, curtime )
    return math.abs( num - curtime )
end

function GM:countAlive( stuff )
    local count = 0
    for _, curr in pairs( stuff ) do
        if curr:Health() > 0 then
            count = count + 1

        end
    end
    return count

end


function GM:returnAliveInTable( stuff )
    local aliveStuff = {}
    for _, curr in ipairs( stuff ) do
        if curr:Health() > 0 then
            table.insert( aliveStuff, curr )

        end
    end
    return aliveStuff

end

function GM:returnDeadInTable( stuff )
    local deadStuff = {}
    for _, curr in ipairs( stuff ) do
        if curr:Health() <= 0 then
            table.insert( deadStuff, curr )

        end
    end
    return deadStuff

end

function GM:returnDeadListenersInTable( stuff ) -- people who can hear/see dead people
    local deadStuff = {}
    for _, curr in ipairs( stuff ) do
        if curr:SeesDeadPeople() then
            table.insert( deadStuff, curr )

        end
    end
    return deadStuff

end

function GM:anotherAlivePlayer( block )
    for _, ply in ipairs( player.GetAll() ) do
        if ply:Health() > 0 and ply ~= block then
            return ply

        end
    end
end

function GM:anAlivePlayer()
    local plys = self:getAlivePlayers()
    local randomPly = table.Random( plys )
    return randomPly

end

function GM:getDeadPlayers()
    local players = player.GetAll()
    local deadPlayers = self:returnDeadInTable( players )

    return deadPlayers

end

function GM:getDeadListeners()
    local players = player.GetAll()
    local deadPlayers = self:returnDeadListenersInTable( players )

    return deadPlayers

end

function GM:getAlivePlayers()
    local players = player.GetAll()
    local alivePlayers = self:returnAliveInTable( players )

    return alivePlayers

end

function GM:nearestAlivePlayer( pos )
    local nearestPlyDistSqr = math.huge
    local nearestPly = nil

    for _, alivePly in ipairs( self:getAlivePlayers() ) do
        local distToPlySqr = alivePly:GetPos():DistToSqr( pos )
        if distToPlySqr < nearestPlyDistSqr then
            nearestPlyDistSqr = distToPlySqr
            nearestPly = alivePly

        end
    end

    return nearestPly, nearestPlyDistSqr
end

function GM:nearestNonInfernalAlivePlayer( pos )
    local nearestPlyDistSqr = math.huge
    local nearestPly = nil

    for _, alivePly in ipairs( self:getAlivePlayers() ) do
        if alivePly:HasStatusEffect( "infernalintervention_rawendofthedeal" ) then continue end

        local distToPlySqr = alivePly:GetPos():DistToSqr( pos )
        if distToPlySqr < nearestPlyDistSqr then
            nearestPlyDistSqr = distToPlySqr
            nearestPly = alivePly

        end
    end

    return nearestPly, nearestPlyDistSqr
end


function GM:allAlivePlayerShootPositions()
    local positions = {}
    for _, ply in ipairs( player.GetAll() ) do
        if ply:Health() <= 0 then continue end
        table.insert( positions, ply:GetShootPos() )

    end
    return positions

end

function GM:getNearestHunter( pos, hunters )
    hunters = hunters or self.glee_Hunters
    local huntersCopy = table.Copy( hunters )
    table.sort( huntersCopy, function( a, b ) -- sort HUNTERS by distance to pos
        if not IsValid( a ) then return false end
        if not IsValid( b ) then return true end
        local ADist = a:EyePos():DistToSqr( pos )
        local BDist = b:EyePos():DistToSqr( pos )
        return ADist < BDist

    end )
    return huntersCopy[1], huntersCopy

end

function GM:aRandomHunter( hunters )
    hunters = hunters or table.Copy( self.glee_Hunters )

    table.Shuffle( hunters )

    for _, hunter in ipairs( hunters ) do
        if IsValid( hunter ) and hunter:Health() > 0 then
            return hunter

        end
    end
end

function GM:anyAreCloserThan( positions, checkPosition, closerThanDistance, zTolerance )
    for _, position in ipairs( positions ) do
        local tooClose = position:DistToSqr( checkPosition ) < closerThanDistance^2
        local zToleranceException = math.abs( position.z - checkPosition.z ) > zTolerance
        if tooClose and not zToleranceException then
            return true
        end
    end
end

-- speak in player's chat
function GM:SpeakAsHuntersGlee( msg )
    PrintMessage( HUD_PRINTTALK, "HUNTER'S GLEE: " .. msg )

end

function GM:Bleed( ply, extent )
    local boneCount = ply:GetBoneCount()
    local operationCount = math.min( extent, boneCount ) * 0.5

    local clr = ply:GetBloodColor()

    for _ = 0, operationCount do
        local randBoneIndex = math.random( 1, boneCount )
        local bonePos = ply:GetBonePosition( randBoneIndex )
        if not bonePos then continue end

        local edata = EffectData()
            edata:SetOrigin( bonePos )
            edata:SetColor( clr )
            edata:SetNormal( VectorRand() )
            edata:SetEntity( ply )
        util.Effect( "BloodImpact", edata )

    end
end

local meleeWeaponClasses = {
    weapon_crowbar = true,
    weapon_stunstick = true,
}

function GM:IsMeleeWeapon( wep )
    if not IsValid( wep ) then return false end
    if wep.IsMelee then return true end

    return meleeWeaponClasses[wep:GetClass()] or false

end

