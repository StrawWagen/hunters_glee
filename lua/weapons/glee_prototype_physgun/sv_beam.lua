-- the server's half of the beam, lifting things and ripping nails back out

local glee_Carrying = terminator_Extras.glee_Carrying

local followRate = 8      -- how eagerly the held thing chases the aim
local turnRate = 12       -- and the angle it's being held at
local maxTurnSpeed = 6    -- radians a second
local maxTurnAccel = 80
local mouseTurn = 0.05    -- degrees per mouse count, the physgun's
local spinDamping = 0.2   -- for the loose ends of a ragdoll
local scrollStep = 25
local searchInterval = 0.1
local ripAimRadius = 12   -- how far off a nail they can be looking

local lockSound = "hunters_glee/physgun_beta/impact.wav"

-- the held angle is the prop's three axes, relative to which way the holder faces
local worldAxes = { Vector( 1, 0, 0 ), Vector( 0, 1, 0 ), Vector( 0, 0, 1 ) }

local function facing( owner )
    local ang = Angle( 0, owner:EyeAngles().y, 0 )
    return ang:Forward(), ang:Right()

end

local function toFacing( owner, dir )
    local forward, right = facing( owner )
    return Vector( dir:Dot( forward ), dir:Dot( right ), dir.z )

end

local function fromFacing( owner, dir )
    local forward, right = facing( owner )
    return forward * dir.x + right * dir.y + Vector( 0, 0, dir.z )

end

local function rotated( vec, axis, degrees )
    local rad = math.rad( degrees )
    return vec * math.cos( rad ) + axis:Cross( vec ) * math.sin( rad ) + axis * ( axis:Dot( vec ) * ( 1 - math.cos( rad ) ) )

end

-- the spin, in radians a second, that takes phys from its angle to the one it's held at
local function spinToward( owner, phys, held )
    local off = Vector()
    local trace = 0
    local fallback
    for i, axis in ipairs( worldAxes ) do
        local current = phys:LocalToWorldVector( axis )
        local target = fromFacing( owner, held[i] )
        off = off + current:Cross( target ) * 0.5
        trace = trace + current:Dot( target )
        fallback = current

    end
    local sine = off:Length()
    local angle = math.atan2( sine, ( trace - 1 ) / 2 )
    if angle < 0.001 then return Vector() end

    local axis = sine > 0.001 and off / sine or fallback -- half a turn out, any way round will do
    return axis * math.min( angle * turnRate, maxTurnSpeed )

end

-- every physics body in ent and whatever's attached to it, ragdolls have one per bone
local function bodiesWithAttached( ent )
    local bodies = {}
    local mass = 0
    for _, attached in pairs( constraint.GetAllConstrainedEntities( ent ) ) do
        if not IsValid( attached ) then continue end
        for i = 0, attached:GetPhysicsObjectCount() - 1 do
            local phys = attached:GetPhysicsObjectNum( i )
            if not IsValid( phys ) then continue end

            table.insert( bodies, phys )
            mass = mass + phys:GetMass()

        end
    end
    return bodies, mass

end

-- returns the bodies to haul and their mass, nil if the beam can't take it
function SWEP:GetLiftable( owner, ent )
    if not IsValid( ent ) then return end
    if ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() then return end
    if ent:GetMoveType() ~= MOVETYPE_VPHYSICS then return end
    if IsValid( ent:GetParent() ) then return end
    if owner:GetGroundEntity() == ent then return end -- no flying around on it
    if glee_Carrying.IsCarried( ent ) then return end

    local bodies, mass = bodiesWithAttached( ent )
    if mass <= 0 or mass > self.MaxLiftMass then return end

    -- this also wakes props glee froze to save performance
    if hook.Run( "GravGunPickupAllowed", owner, ent ) == false then return end

    local phys = ent:GetPhysicsObject()
    if not IsValid( phys ) or not phys:IsMotionEnabled() then return end
    if hook.Run( "PhysgunPickup", owner, ent ) == false then return end

    return bodies, mass

end

function SWEP:SearchForLift( owner )
    if ( self.glee_nextSearch or 0 ) > CurTime() then return end
    self.glee_nextSearch = CurTime() + searchInterval

    local start = owner:GetShootPos()
    local tr = util.TraceLine( {
        start = start,
        endpos = start + owner:GetAimVector() * self.GrabRange,
        filter = glee_Carrying.GetCarrierTraceFilter( owner ),
        mask = MASK_SHOT,
    } )

    local ent = tr.Entity
    local bodies, mass = self:GetLiftable( owner, ent )
    if not bodies then return end

    local bone = tr.PhysicsBone
    local phys = ent:GetPhysicsObjectNum( bone )
    if not IsValid( phys ) then return end

    self.glee_holdBone = bone
    self.glee_holdLocal = phys:WorldToLocal( tr.HitPos )
    self.glee_holdDistance = math.max( start:Distance( tr.HitPos ), self.MinHoldDistance )
    self.glee_holdBodies = bodies
    self.glee_holdMass = mass
    self.glee_holder = owner

    self.glee_holdAxes = {}
    for i, axis in ipairs( worldAxes ) do
        self.glee_holdAxes[i] = toFacing( owner, phys:LocalToWorldVector( axis ) )

    end

    self:SetHeldOffset( ent:WorldToLocal( tr.HitPos ) )
    self:SetHeldEnt( ent )
    ent:EmitSound( lockSound, 65, 120, 0.4 )
    owner:SetNW2Bool( "glee_protophys_lifted", true )

end

function SWEP:DropHeld()
    local held = self:GetHeldEnt()
    self:SetHeldEnt( NULL )

    local holder = self.glee_holder
    self.glee_holder = nil

    if IsValid( held ) and IsValid( holder ) then
        hook.Run( "PhysgunDrop", holder, held )

    end
end

-- use and the mouse turn what's held, around where it's held
function SWEP:TurnHeld( owner )
    if not owner:KeyDown( IN_USE ) then return end

    local cmd = owner:GetCurrentCommand()
    if not cmd then return end

    local x, y = cmd:GetMouseX(), cmd:GetMouseY()
    if x == 0 and y == 0 then return end

    local _, right = facing( owner )
    local up = Vector( 0, 0, 1 )
    for i, axis in ipairs( self.glee_holdAxes ) do
        local world = fromFacing( owner, axis )
        world = rotated( rotated( world, up, x * mouseTurn ), right, y * mouseTurn )
        self.glee_holdAxes[i] = toFacing( owner, world )

    end
    owner:SetNW2Bool( "glee_protophys_turned", true )

end

-- don't shove the held spot into the world, that levers the rest of the prop around it
local function keepOutOfWorld( owner, held, grabbed, goal )
    local move = goal - grabbed
    if move:Length() < 0.1 then return goal end

    local tr = util.TraceLine( {
        start = grabbed - move:GetNormalized() * 2, -- it may already be touching
        endpos = goal,
        filter = function( ent )
            if ent == held or ent == owner or glee_Carrying.IsCarried( ent ) then return false end
            local phys = ent:GetPhysicsObject()
            return not IsValid( phys ) or not phys:IsMotionEnabled() -- loose things can be pushed

        end,
        mask = MASK_SOLID,
    } )
    if not tr.Hit or tr.StartSolid or move:Dot( tr.HitNormal ) >= 0 then return goal end

    -- only take out the part going into the surface, so it still slides along it
    return goal + tr.HitNormal * ( tr.HitPos - goal ):Dot( tr.HitNormal )

end

function SWEP:PullHeld( owner, held )
    local phys = held:GetPhysicsObjectNum( self.glee_holdBone )
    local shootPos = owner:GetShootPos()

    local lost = not IsValid( phys ) or not phys:IsMotionEnabled() -- eg, just got nailed to the world
    lost = lost or IsValid( held:GetParent() ) or owner:GetGroundEntity() == held
    lost = lost or glee_Carrying.IsCarried( held )
    lost = lost or phys:LocalToWorld( self.glee_holdLocal ):DistToSqr( shootPos ) > ( self.GrabRange * 1.25 )^2
    if lost then
        self:DropHeld()
        return

    end

    local distance = self.glee_holdDistance
    if owner:KeyDown( IN_WEAPON1 ) then
        distance = distance + scrollStep

    elseif owner:KeyDown( IN_WEAPON2 ) then
        distance = distance - scrollStep

    end
    distance = math.Clamp( distance, self.MinHoldDistance, self.GrabRange )
    self.glee_holdDistance = distance

    self:TurnHeld( owner )

    -- the grabbed spot is the anchor, it goes to the crosshair and everything turns around it
    local grabbed = phys:LocalToWorld( self.glee_holdLocal )
    local goal = shootPos + owner:GetAimVector() * distance
    goal = keepOutOfWorld( owner, held, grabbed, goal )

    local wanted = ( goal - grabbed ) * followRate
    if wanted:Length() > self.MaxHoldSpeed then
        wanted = wanted:GetNormalized() * self.MaxHoldSpeed

    end

    local dt = engine.TickInterval()
    local gravity = physenv.GetGravity() * dt

    -- weak wrists, heavier things come round slower
    local spin = phys:LocalToWorldVector( phys:GetAngleVelocity() ) * math.rad( 1 )
    local spinChange = spinToward( owner, phys, self.glee_holdAxes ) - spin
    local maxSpinChange = maxTurnAccel * ( 1 - 0.6 * self.glee_holdMass / self.MaxLiftMass ) * dt
    if spinChange:Length() > maxSpinChange then
        spinChange = spinChange * ( maxSpinChange / spinChange:Length() )

    end
    spin = spin + spinChange

    -- every body of a welded contraption moves as one piece with the grabbed one, so nails aren't strained
    -- a ragdoll's other bones just come along
    local isRagdoll = held:GetPhysicsObjectCount() > 1
    local pushes = {}
    local needed = 0
    for _, body in ipairs( self.glee_holdBodies ) do
        if not IsValid( body ) then continue end

        local rigid = body == phys or not isRagdoll
        local change
        if rigid then
            local center = body:LocalToWorld( body:GetMassCenter() )
            change = wanted + spin:Cross( center - grabbed ) - body:GetVelocity() - gravity

        else
            change = wanted - phys:GetVelocity() - gravity

        end
        needed = needed + change:Length() * body:GetMass()
        table.insert( pushes, { body = body, change = change, rigid = rigid } )

    end

    -- the weakness, twice what it takes to hold up the heaviest thing it lifts
    local maxImpulse = self.MaxLiftMass * physenv.GetGravity():Length() * 2 * dt
    local strength = needed > maxImpulse and maxImpulse / needed or 1

    for _, push in ipairs( pushes ) do
        local body = push.body
        body:Wake()
        body:ApplyForceCenter( push.change * ( strength * body:GetMass() ) )
        if push.rigid then
            local own = body:LocalToWorldVector( body:GetAngleVelocity() ) * math.rad( 1 )
            body:AddAngleVelocity( body:WorldToLocalVector( ( spin - own ) * strength ) * math.deg( 1 ) )

        else
            body:AddAngleVelocity( body:GetAngleVelocity() * -spinDamping )

        end
    end
    held:SetPhysicsAttacker( owner, 5 )

end

hook.Add( "PlayerUse", "glee_prototype_physgun_turning", function( ply )
    local wep = ply:GetActiveWeapon()
    if IsValid( wep ) and wep.OwnsUseKey and wep:OwnsUseKey() then return false end

end )

hook.Add( "AllowPlayerPickup", "glee_prototype_physgun_turning", function( ply )
    local wep = ply:GetActiveWeapon()
    if IsValid( wep ) and wep.OwnsUseKey and wep:OwnsUseKey() then return false end

end )

-- Ripping nails out -----------------------------------------------------

-- heavy nails in two things are the Nailer's nail entity, as are its own nails
local function isRippable( nail )
    if nail:GetClass() == "gmod_glee_nail" then return not nail.glee_Broken end

    return nail.glee_Stuck or nail.glee_Loose

end

function SWEP:FindNailToRip( owner )
    local start = owner:GetShootPos()
    local endPos = start + owner:GetAimVector() * self.RipRange

    local best
    local bestOff = math.huge

    for _, class in ipairs( { "glee_prototype_nail", "gmod_glee_nail" } ) do
        for _, nail in ipairs( ents.FindByClass( class ) ) do
            if not isRippable( nail ) then continue end

            local pos = nail:GetPos()
            local off, _, along = util.DistanceToLine( start, endPos, pos )
            local radius = ripAimRadius
            if nail.glee_Loose then -- lying around, no need to be precise
                radius = ripAimRadius * 1.5

            end

            -- a body around the nail makes it harder to pick out, and it may be drawn further out
            if nail.glee_Impaled then
                radius = ripAimRadius * 2
                local tail = pos - nail.glee_ImpaleDir * 14
                local tailOff = util.DistanceToLine( start, endPos, tail )
                if tailOff < off then
                    off = tailOff
                    pos = tail

                end
            end

            if off >= radius or off >= bestOff or along <= 0 then continue end

            local filter = glee_Carrying.GetCarrierTraceFilter( owner )
            table.insert( filter, nail )
            if IsValid( nail.glee_Corpse ) then
                table.insert( filter, nail.glee_Corpse ) -- it's usually the thing in front of its own nail

            end
            local tr = util.TraceLine( { start = start, endpos = pos, filter = filter, mask = MASK_SHOT } )
            if tr.Hit and tr.HitPos:DistToSqr( pos ) > ripAimRadius^2 then continue end -- something's in the way

            best = nail
            bestOff = off

        end
    end

    return best

end

function SWEP:StartRip( owner )
    if IsValid( self:GetRipNail() ) then return end

    local nail = self:FindNailToRip( owner )
    if not nail then return end

    self:StopRevving()
    self:SetBeamActive( false )
    self:DropHeld()

    self:SetRipNail( nail )

    if nail.glee_Loose then -- something else already got it out, just grab it
        self:SetRipAt( CurTime() )
        return

    end
    self:SetRipAt( CurTime() + self.RipTime )
    nail:EmitSound( "physics/metal/metal_box_strain" .. math.random( 1, 4 ) .. ".wav", 75, 130 )

end

function SWEP:RipOut( owner, nail )
    local returning = nail

    if nail:GetClass() == "gmod_glee_nail" then
        if not nail.glee_PrototypeNail then -- the Nailer's, pulled out but not ours to take
            nail:Break()
            nail:EmitSound( "physics/metal/metal_box_impact_hard" .. math.random( 1, 3 ) .. ".wav", 70, math.random( 90, 120 ) )
            self:SetRipNail( NULL )
            owner:SetNW2Bool( "glee_protophys_ripped", true )
            return

        end

        returning = ents.Create( "glee_prototype_nail" )
        if not IsValid( returning ) then return end

        returning:SetPos( nail:GetPos() )
        returning:SetAngles( nail:GetAngles() )
        returning:Spawn()

        -- off the weld's list first, or the weld going away breaks this nail a second time
        local weld = nail.realConstraint
        if IsValid( weld ) and weld.huntersGLEE_NAILS then
            table.RemoveByValue( weld.huntersGLEE_NAILS, nail )

        end
        nail.glee_OnBroken = nil -- it's coming home, not falling
        nail:Break()
        SafeRemoveEntity( nail )

    end

    returning:ReturnTo( owner )
    returning:EmitSound( "physics/metal/metal_solid_impact_bullet" .. math.random( 1, 4 ) .. ".wav", 75, 90 )
    self:SetRipNail( returning )
    owner:SetNW2Bool( "glee_protophys_ripped", true )

end

function SWEP:RipThink( owner )
    local nail = self:GetRipNail()
    if not IsValid( nail ) then return end
    if nail.glee_ReturnTo then return end -- the beam follows it home

    if nail:GetPos():DistToSqr( owner:GetShootPos() ) > ( self.RipRange * 1.25 )^2 then
        self:SetRipNail( NULL )
        return

    end

    if CurTime() < self:GetRipAt() then return end

    self:RipOut( owner, nail )

end

function SWEP:ServerThink( owner )
    -- this is all server only, so the holder needs sending the sounds and sparks too
    SuppressHostEvents( NULL )

    if owner:KeyPressed( IN_RELOAD ) then
        self:StartRip( owner )

    end
    self:RipThink( owner )

    if not self:GetBeamActive() then
        if IsValid( self:GetHeldEnt() ) then
            self:DropHeld()

        end
    elseif IsValid( self:GetHeldEnt() ) then
        self:PullHeld( owner, self:GetHeldEnt() )

    else
        self:SearchForLift( owner )

    end

    SuppressHostEvents( owner )

end
