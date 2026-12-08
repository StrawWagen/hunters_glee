terminator_Extras = terminator_Extras or {}

-- the strider's two guns, where they sit on the model, and how far they turn, the same on both sides
-- the ball gun hangs under the head, the head turns to aim it, the client poses that, see cl_striderbones.lua
-- the warp cannon sits under the body, it only points where the body does
-- every number is the model's own, its MiniGun and BigGun attachments, and how far its aim poses turn the head
-- the server's firing and fighting are in sv_striderguns.lua
local guns = terminator_Extras.glee_StriderGuns or {}
terminator_Extras.glee_StriderGuns = guns
local ballGunCfg = terminator_Extras.glee_StriderCfg.BallGun

--[[---
    guns.SetupDataTables
    @desc What the client needs to aim the ball gun, call from the entity's SetupDataTables.
    @param ent Entity
---]]
function guns.SetupDataTables( ent )
    -- where the ball gun's aimed, the head turns toward it while BallGunAiming's set, and back to rest when it isn't
    ent:NetworkVar( "Vector", "BallGunAim" )
    ent:NetworkVar( "Bool", "BallGunAiming" )

end

--[[------------------------------------
    The ball gun
    the head's the turret, it turns about its own axes, never the body's
    at rest it points 47 degrees down, and it barely reaches past level, it's made for shooting down at things
--------------------------------------]]

-- the ball gun's pivot, the head bone's, body local, as the model rests
guns.BallGunPivot = Vector( 60, -1, -53 )
-- the muzzle's this far out from the pivot, along the barrel
guns.BarrelLength = 36

-- the head's own axes at rest, body local
-- the barrel runs along its z, it yaws about its y, and pitches about its x
local restBarrel = Vector( 0.68, 0, -0.73 )
local restUp = Vector( 0.73, 0, 0.68 )
local restLeft = Vector( 0, 1, 0 )

-- how far its aim poses turn it from rest, degrees
guns.BallGunYawLimit = 90
guns.BallGunPitchUp = 49.5
guns.BallGunPitchDown = 56

--[[---
    guns.AimAngles
    @desc How far the head turns from rest to point its barrel at a point, given in the head's own axes, from its pivot.
    @param left number, along its x
    @param up number, along its y
    @param along number, along its z, the barrel
    @return number yaw, left positive, number pitch, down positive, degrees
---]]
function guns.AimAngles( left, up, along )
    local yaw = math.deg( math.atan2( left, along ) )
    local pitch = math.deg( math.atan2( -up, math.sqrt( left * left + along * along ) ) )
    return yaw, pitch

end

--[[---
    guns.BallGunReaches
    @desc Whether the ball gun can shoot along dir, with the head as it rests, the server doesn't know the idle's pose.
        It reaches ballGunCfg.aimConeBreakCheat times further round than the head turns, the client's head still stops where the poses stop.
    @param dir Vector, body local
    @return bool
---]]
function guns.BallGunReaches( dir )
    local cheat = ballGunCfg.aimConeBreakCheat
    local yaw, pitch = guns.AimAngles( dir:Dot( restLeft ), dir:Dot( restUp ), dir:Dot( restBarrel ) )
    return math.abs( yaw ) <= guns.BallGunYawLimit * cheat and pitch >= -guns.BallGunPitchUp * cheat and pitch <= guns.BallGunPitchDown * cheat

end

--[[------------------------------------
    The warp cannon
--------------------------------------]]

-- where it fires from, and the way it points, body local, as the model rests
guns.CannonMuzzle = Vector( 86, 0, -98 )
guns.CannonForward = Vector( 0.92, 0, -0.38 )
