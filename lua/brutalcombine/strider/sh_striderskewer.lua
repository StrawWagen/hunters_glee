terminator_Extras = terminator_Extras or {}

-- the skewered, a ragdoll pinned to the shin of the leg that stabbed them, prop_sharpness's lessons, not its code
-- a stab on someone alive stamps them, dying soon after, whichever ragdoll they become is pinned
--   the client's and the server's alike, nothing has to exist on the server for a client one
-- a pin is a leg and how far up its shin from the foot, worked out each frame from the legs, both sides agree on them
-- not a weld, a strider isn't rigid, the leg changing speed hard slides them along it, off the foot they fall off
-- every one already on that leg weakens the next, the client's pile goes far higher, they aren't laggy
-- a pin wears out, faster pulled off it, or lagging, the strider gone or dormant drops it
--
-- skewer.Stamp( victim, ent, leg, along ) from the contact pass in sv_stridersolid.lua, the rest runs itself
local skewer = terminator_Extras.glee_StriderSkewer or {}
terminator_Extras.glee_StriderSkewer = skewer
local legs = terminator_Extras.glee_StriderLegs
local stabCfg = terminator_Extras.glee_StriderCfg.Stab

-- kept through autorefresh, or they'd drop
skewer.Pins = skewer.Pins or {} -- { rag, obj, ent, leg, along, alongVel, health, ang, lastPoint, lastVel } each
local pins = skewer.Pins

--[[------------------------------------
    Stamping
--------------------------------------]]

--[[---
    skewer.Stamp
    @desc Someone alive was stabbed, dying within stabCfg.stampSeconds, their ragdoll's pinned where the stab was.
    @param victim Entity
    @param ent Entity, the strider
    @param leg number
    @param along number, up the shin from its foot
---]]
function skewer.Stamp( victim, ent, leg, along )
    victim:SetNW2Entity( "glee_StriderSkewerBy", ent )
    victim:SetNW2Int( "glee_StriderSkewerLeg", leg )
    victim:SetNW2Float( "glee_StriderSkewerAlong", along )
    victim:SetNW2Float( "glee_StriderSkewerTime", CurTime() )

end

--[[------------------------------------
    Where a pin is
--------------------------------------]]

-- leg's foot and its shin's axis, knee to foot, unit, and the shin's length
local function shin( ent, leg, now )
    local _, knee, foot = legs.LegNow( ent, leg, now )
    local axis = foot - knee
    local length = axis:Length()
    axis:Div( length )
    return foot, axis, length

end

local function pinnedOn( ent, leg )
    local count = 0
    for _, pin in ipairs( pins ) do
        if pin.ent == ent and pin.leg == leg then count = count + 1 end

    end
    return count

end

--[[------------------------------------
    Debugging
    needs developer 1, the server's pins in red, the client's in blue
--------------------------------------]]

skewer.Debugging = CreateConVar( "huntersglee_debug_striderskewer", "0", { FCVAR_REPLICATED }, "Draw where the strider's skewered are pinned, how far up the shin they can slide, and how worn each pin is?" )

local realmColor = SERVER and Color( 255, 80, 80 ) or Color( 80, 160, 255 )
local grey = Color( 140, 140, 140 )

-- the shin it can slide along, foot to slideMostUp, the pin on it, its health, and how fast it's sliding
local function drawPin( pin, foot, axis, mostUp, point, dt )
    local duration = dt * 1.5
    debugoverlay.Line( foot, foot - axis * mostUp, duration, grey, true )
    debugoverlay.Cross( foot - axis * mostUp, 6, duration, grey, true )
    debugoverlay.Sphere( point, 6, duration, realmColor, true )
    debugoverlay.Line( point, pin.obj:GetPos(), duration, realmColor, true )
    debugoverlay.Text( point, string.format( "health %d, sliding %d", pin.health, pin.alongVel ), duration, false )

end

--[[------------------------------------
    Holding them
--------------------------------------]]

local function inGround( pos )
    return bit.band( util.PointContents( pos ), MASK_SOLID_BRUSHONLY ) ~= 0

end

-- how laggy it is, 0 when it isn't
local function lag()
    if SERVER then return math.max( physenv.GetLastSimulationTime() * 1000 - 5, 0 ) end
    return math.max( 30 - 1 / FrameTime(), 0 )

end

-- one frame of one pin, false once it lets go
local function hold( pin, now, dt, gravity, lagging )
    local ent, obj = pin.ent, pin.obj
    if not IsValid( ent ) or not IsValid( pin.rag ) or not IsValid( obj ) then return false end
    if CLIENT and ent:IsDormant() then return false end

    local foot, axis, length = shin( ent, pin.leg, now )
    local point = foot - axis * pin.along

    -- slides when the leg changes speed along its shin harder than it grips, gravity counts
    local vel = pin.lastPoint and ( point - pin.lastPoint ) / dt
    if vel and pin.lastVel then
        local push = ( ( vel - pin.lastVel ) / dt - gravity ):Dot( axis )
        local past = math.abs( push ) - stabCfg.grip
        if past > 0 then pin.alongVel = pin.alongVel + past * ( push > 0 and 1 or -1 ) * dt end

    end
    pin.alongVel = pin.alongVel * math.max( 1 - stabCfg.slideFriction * dt, 0 )
    -- driven into the ground with the foot, the ground pushes them up the shin
    if inGround( point ) then pin.alongVel = math.max( pin.alongVel, stabCfg.groundPush ) end
    pin.along = pin.along + pin.alongVel * dt
    if pin.along < 0 then return false end -- off the end of the foot
    local mostUp = length * stabCfg.slideMostUp
    if pin.along > mostUp then pin.along, pin.alongVel = mostUp, 0 end

    -- the next frame's measured at the same along, so a slide isn't the leg moving
    point = foot - axis * pin.along
    pin.lastPoint, pin.lastVel = point, vel

    local pulled = obj:GetPos():Distance( point )
    pin.health = pin.health - ( stabCfg.drainPerSecond + pulled * stabCfg.stretchDrain + lagging * stabCfg.lagDrain ) * dt
    if pin.health <= 0 then return false end
    if skewer.Debugging:GetBool() then drawPin( pin, foot, axis, mostUp, point, dt ) end

    obj:SetPos( point )
    if vel then obj:SetVelocity( vel ) end
    -- turned as the strider turns, twisting free a degree a frame, prop_sharpness's
    local ang = pin.ang
    local current = ent:WorldToLocalAngles( obj:GetAngles() )
    ang.p = math.ApproachAngle( ang.p, current.p, 1 )
    ang.y = math.ApproachAngle( ang.y, current.y, 1 )
    ang.r = math.ApproachAngle( ang.r, current.r, 1 )
    obj:SetAngles( ent:LocalToWorldAngles( ang ) )
    obj:Wake()
    return true

end

-- the Think hook's only in while something's pinned
local function holdAll()
    local now = CurTime()
    local dt = math.max( FrameTime(), 0.001 )
    local gravity = physenv.GetGravity()
    local lagging = lag()
    for i = #pins, 1, -1 do
        if not hold( pins[i], now, dt, gravity, lagging ) then table.remove( pins, i ) end

    end
    if #pins == 0 then hook.Remove( "Think", "glee_striderskewer" ) end

end

--[[------------------------------------
    Pinning
--------------------------------------]]

-- pins rag to ent's leg, along up its shin from the foot, by its bone nearest there, true if it took
local function pinRagdoll( rag, ent, leg, along )
    local foot, axis = shin( ent, leg, CurTime() )
    local point = foot - axis * along

    -- the nearest bone big enough to hang them by, a hand would tear off
    local count = rag:GetPhysicsObjectCount()
    local total = 0
    for bone = 0, count - 1 do
        local obj = rag:GetPhysicsObjectNum( bone )
        if IsValid( obj ) then total = total + obj:GetVolume() end

    end
    local best, bestDist
    for bone = 0, count - 1 do
        local obj = rag:GetPhysicsObjectNum( bone )
        if not IsValid( obj ) or obj:GetVolume() < total / 10 then continue end
        local dist = obj:LocalToWorld( obj:GetMassCenter() ):DistToSqr( point )
        if not bestDist or dist < bestDist then best, bestDist = obj, dist end

    end
    if not best then return false end

    local pile = SERVER and stabCfg.serverPile or stabCfg.clientPile
    local health = stabCfg.skewerHealth / pile ^ pinnedOn( ent, leg )
    if health < stabCfg.leastSkewer then return false end
    -- server ragdolls are laggy, a new one shakes the rest loose
    if SERVER then
        for _, pin in ipairs( pins ) do
            if pin.ent == ent and pin.leg == leg then pin.health = pin.health / pile end

        end
    end

    pins[#pins + 1] = {
        rag = rag,
        obj = best,
        ent = ent,
        leg = leg,
        along = along,
        alongVel = 0,
        health = health,
        ang = ent:WorldToLocalAngles( best:GetAngles() ),
    }
    hook.Add( "Think", "glee_striderskewer", holdAll )
    return true

end

-- died was stabbed just now, rag is what they became, true if it's pinned
local function skewerCorpse( died, rag )
    if not IsValid( died ) or not IsValid( rag ) then return false end
    if CurTime() - died:GetNW2Float( "glee_StriderSkewerTime", -math.huge ) > stabCfg.stampSeconds then return false end
    local ent = died:GetNW2Entity( "glee_StriderSkewerBy" )
    local leg = died:GetNW2Int( "glee_StriderSkewerLeg" )
    if not IsValid( ent ) or not legs.Defs[leg] then return false end
    return pinRagdoll( rag, ent, leg, died:GetNW2Float( "glee_StriderSkewerAlong" ) )

end

if CLIENT then
    -- the stamp might land a moment after the ragdoll, it tries again, prop_sharpness's
    hook.Add( "CreateClientsideRagdoll", "glee_striderskewer", function( died, rag )
        timer.Simple( 0, function()
            if skewerCorpse( died, rag ) then return end
            timer.Simple( 0.1, function()
                if skewerCorpse( died, rag ) then return end
                timer.Simple( 0.1, function() skewerCorpse( died, rag ) end )

            end )
        end )
    end )

else
    hook.Add( "CreateEntityRagdoll", "glee_striderskewer", function( died, rag )
        timer.Simple( 0, function() skewerCorpse( died, rag ) end )

    end )

end

if #pins > 0 then hook.Add( "Think", "glee_striderskewer", holdAll ) end
