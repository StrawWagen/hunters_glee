-- The ground map's storage, serverside. init.lua includes this.
-- the map hangs on the weapon, not the player: throw the goggles down and whoever picks them up is sent the
-- floor the last wearer walked. cl_ground.lua sends what it finds five seconds in, a chunk per message, and
-- asks for the map back the moment they're put on.

local listenClass = "glee_nvg_ahd20"

local sendChunk = 256 -- marks per message to the client
local cellOf = SWEP.CellOf -- the same cells the client finds them on, see shared.lua

util.AddNetworkString( "glee_ahd20_ground_up" ) -- the wearer's own findings, and their ask
util.AddNetworkString( "glee_ahd20_ground_down" ) -- what the goggles already know

-- the pair being worn right now: a client can only ever speak for what it's holding
local function wornGoggles( ply )
    local wep = ply:GetActiveWeapon()
    if not IsValid( wep ) or wep:GetClass() ~= listenClass then return end

    return wep

end

local function storedOf( wep )
    wep.AhdGroundMarks = wep.AhdGroundMarks or {}
    wep.AhdGroundSky = wep.AhdGroundSky or {}
    wep.AhdGroundCells = wep.AhdGroundCells or {}
    return wep.AhdGroundMarks, wep.AhdGroundCells, wep.AhdGroundSky

end

local function sendStored( toPly, found, foundSky )
    local total = #found
    if total == 0 then
        net.Start( "glee_ahd20_ground_down" )
        net.WriteUInt( 0, 16 )
        net.Send( toPly )
        return

    end

    local from = 1
    while from <= total do
        local last = math.min( from + sendChunk - 1, total )

        net.Start( "glee_ahd20_ground_down" )
        net.WriteUInt( last - from + 1, 16 )
        for i = from, last do
            net.WriteVector( found[i] )
            net.WriteBool( foundSky[i] )

        end
        net.Send( toPly )

        from = last + 1

    end
end

net.Receive( "glee_ahd20_ground_up", function( _, ply )
    local wep = wornGoggles( ply )
    if not wep then return end

    local mode = net.ReadUInt( 2 )
    local found, foundCells, foundSky = storedOf( wep )

    if mode == 1 then
        local count = net.ReadUInt( 16 )
        for _ = 1, count do
            local pos = net.ReadVector()
            local sky = net.ReadBool()
            local cell = cellOf( pos )
            if not foundCells[cell] then
                foundCells[cell] = true
                found[#found + 1] = pos
                foundSky[#found] = sky

            end
        end

    elseif mode == 2 then
        sendStored( ply, found, foundSky )

    end
end )
