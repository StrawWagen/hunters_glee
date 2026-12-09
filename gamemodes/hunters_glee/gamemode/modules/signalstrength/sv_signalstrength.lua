local centerOffset = Vector( 0, 0, 25 )

local meta = FindMetaTable( "Player" )

-- 1-100
function meta:GetSignalStrength( area )
    if self:Health() <= 0 then return 100, 0 end

    if not area then
        area = terminator_Extras.GetPlayerNavArea( self )

    end

    if not area then -- edge case
        local plysShoot = self:GetShootPos()
        if GAMEMODE:IsUnderSky( plysShoot ) then
            return 75, 50 -- under sky, good signal

        else
            return 5, 50 -- no area, terrible signal

        end
    end

    local pos = area:GetCenter() + centerOffset

    local signalFinal = 0
    local staticFinal = 0
    local highestAreaZ = GAMEMODE.highestAreaZ
    if not highestAreaZ or highestAreaZ == -math.huge then -- navmesh not visited yet
        signalFinal = 45
        staticFinal = ( area:GetID() % 30 ) + 30

    elseif not GAMEMODE.isSkyOnMap then -- no sky anywhere, more score higher up
        local distToHighest = highestAreaZ - pos.z
        signalFinal = 50 - ( distToHighest / 400 )
        staticFinal = ( area:GetID() % 30 ) + 30

    elseif not GAMEMODE:HasAnyExtraFlag( area, GAMEMODE.NavEFlags.UNDER_SKY ) then -- not under sky, check neighbors
        local neighborCount = 0
        local exposedScore = 0
        local checked = {}
        for _, neighbor in ipairs( area:GetAdjacentAreas() ) do
            if checked[neighbor] then continue end
            checked[neighbor] = true
            neighborCount = neighborCount + 1
            if GAMEMODE:HasAnyExtraFlag( neighbor, GAMEMODE.NavEFlags.UNDER_SKY ) then
                exposedScore = math.Clamp( exposedScore + 2, 4, math.huge )

            end
            -- wecursive! ( not really )
            for _, rNeighbor in ipairs( neighbor:GetAdjacentAreas() ) do
                if checked[rNeighbor] then continue end
                neighborCount = neighborCount + 1
                checked[rNeighbor] = true
                if GAMEMODE:HasAnyExtraFlag( rNeighbor, GAMEMODE.NavEFlags.UNDER_SKY ) then
                    exposedScore = math.Clamp( exposedScore + 0.5, 2, math.huge )

                end
            end
        end

        local base = 35 + ( ( exposedScore / neighborCount ) * 100 )
        local distToHighest = GAMEMODE.highestSkyZ - pos.z
        signalFinal = base - ( distToHighest / 1000 )
        staticFinal = area:GetID() % 10

    else -- under sky
        local distToHighest = GAMEMODE.highestSkyZ - pos.z
        signalFinal = 100 - ( distToHighest / 1000 )
        staticFinal = area:GetID() % 5

    end

    local returnedSignal, returnedStatic = hook.Run( "glee_signalstrength_update", self, signalFinal, staticFinal ) -- used by signal relay
    if returnedSignal then
        signalFinal = returnedSignal

    end
    if returnedStatic then
        staticFinal = returnedStatic

    end

    if terminator_Extras.glee_SignalStrengthSources then
        for _, source in ipairs( terminator_Extras.glee_SignalStrengthSources ) do
            if not IsValid( source.ent ) then continue end
            local dist = source.ent:GetPos():Distance( pos )
            if dist > source.radius then continue end

            local proximity = math.Clamp( ( source.radius - dist ) / source.radius, 0, 1 )

            signalFinal = signalFinal + proximity * source.strengthAdd
            staticFinal = math.max( 0, staticFinal - proximity * source.staticReduction )

        end
    end

    signalFinal = math.Clamp( signalFinal, 0, 100 )

    return signalFinal, staticFinal

end

function meta:UpdateSignalStrength( nav )
    local strength, static = self:GetSignalStrength( nav )
    self:SetNW2Int( "glee_signalstrength", strength )
    self:SetNW2Int( "glee_signalstrength_static", static )

end

hook.Add( "terminator_PlayerChangedNavArea", "glee_updatesignalstrength", function( ply, _, new )
    ply:UpdateSignalStrength( new )

end )

hook.Add( "PlayerDeath", "glee_updatesignalstrengthondeath", function( died )
    died:UpdateSignalStrength()

end )

hook.Add( "PlayerSpawn", "glee_updatesignalstrengthonrespawn", function( spawned )
    timer.Simple( 0, function()
        if not IsValid( spawned ) then return end
        spawned:UpdateSignalStrength()

    end )
end )

util.AddNetworkString( "glee_updatesignalstrength" )

local nextRecieve = 0
net.Receive( "glee_updatesignalstrength", function( _, ply )
    if nextRecieve > CurTime() then return end
    nextRecieve = CurTime() + 0.01

    hook.Run( "glee_signalstrength_used", ply )

    ply:UpdateSignalStrength()

end )

hook.Add( "glee_atm_arrived", "glee_signalstrength_fromatm", function( atm )
    local source = {
        ent = atm,
        radius = 1500,
        strengthAdd = 75,
        staticReduction = 20,

    }
    terminator_Extras.glee_SignalStrengthSources = terminator_Extras.glee_SignalStrengthSources or {}
    table.insert( terminator_Extras.glee_SignalStrengthSources, source )

end )