-- The prototype physgun's nail. Flies like a weak crossbow bolt, then sticks.
-- Based on the Glee Nail, which does the work of holding two things together.
-- Killing an NPC or hunter with one drags the corpse off and pins it to whatever's there.
-- With keep corpses off, that corpse is clientside, so each client hauls its own copy.

AddCSLuaFile()

ENT.Base             = "gmod_glee_nail"
ENT.PrintName        = "Heavy Nail"
ENT.PhysgunDisabled  = true
ENT.glee_NailStrength = 2.5 -- times as tough as a Glee Nail, the damage hook reads this

DEFINE_BASECLASS( ENT.Base )

function ENT:SetupDataTables()
    self:NetworkVar( "Bool", "Flying" )
    -- the rest is for clients moving a clientside corpse
    self:NetworkVar( "Int", "CorpseState" )
    self:NetworkVar( "Int", "VictimIndex" ) -- 0 when the server has the corpse
    self:NetworkVar( "Int", "CorpseBone" )
    self:NetworkVar( "Vector", "Contact" )  -- where on the body it went in
    self:NetworkVar( "Vector", "Travel" )
    self:NetworkVar( "Vector", "Anchor" )   -- where the nail was when it pinned
    self:NetworkVar( "Vector", "SurfaceNormal" )

end

local sinkDistance = 5     -- how far off the surface the nail's origin sits, like the Nailer's
local corpseWait = 6       -- hunters can take a while to drop, with a death animation
local dragSpeed = 1700     -- it flies at 2500, a body doesn't slow it much
local dragPull = 20        -- how hard the hit bone chases the nail
local tornKeep = 0.25      -- speed the nail and corpse keep when they come apart mid flight

local CORPSE_NONE, CORPSE_CARRIED, CORPSE_PINNED = 0, 1, 2

local heavyMaterial = "models/glee/glee_heavy_nail" -- the bolt's rebar, in blue

-- Corpses ---------------------------------------------------------------
-- shared, the server moves server ragdolls with these and clients move clientside ones

local function bodiesOf( corpse )
    local bodies = {}
    for i = 0, corpse:GetPhysicsObjectCount() - 1 do
        local body = corpse:GetPhysicsObjectNum( i )
        if IsValid( body ) then
            table.insert( bodies, body )

        end
    end
    return bodies

end

-- take hold of the bone that was hit and send the whole body off with it
local function grabCorpse( corpse, bone, contact, velocity )
    local phys = corpse:GetPhysicsObjectNum( bone )
    if not IsValid( phys ) then
        phys = corpse:GetPhysicsObjectNum( 0 )

    end
    if not IsValid( phys ) then return end

    if phys:GetPos():DistToSqr( contact ) > 30^2 then -- it moved while dying
        contact = phys:LocalToWorld( phys:GetMassCenter() )

    end
    local localPos = phys:WorldToLocal( contact )

    for _, body in ipairs( bodiesOf( corpse ) ) do
        body:EnableMotion( true )
        body:Wake()
        body:SetVelocity( velocity )

    end

    return phys, localPos

end

local function dragCorpse( phys, localPos, goal, velocity )
    phys:Wake()
    phys:SetVelocity( velocity + ( goal - phys:LocalToWorld( localPos ) ) * dragPull )

end

local function stopsCorpses( ent )
    if ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() or ent:IsRagdoll() then return false end
    local class = ent:GetClass()
    return class ~= "gmod_glee_nail" and class ~= "glee_prototype_nail"

end

-- if part of this body is inside the wall or floor, move it back out
local function pushOut( corpse, body, normal )
    local mins, maxs = body:GetAABB()
    if not mins then return end

    local deepest
    local lowest = math.huge
    for _, x in ipairs( { mins.x, maxs.x } ) do
        for _, y in ipairs( { mins.y, maxs.y } ) do
            for _, z in ipairs( { mins.z, maxs.z } ) do
                local corner = body:LocalToWorld( Vector( x, y, z ) )
                local height = corner:Dot( normal )
                if height < lowest then
                    lowest = height
                    deepest = corner

                end
            end
        end
    end

    local tr = util.TraceLine( {
        start = deepest + normal * 48,
        endpos = deepest,
        filter = function( ent ) return ent ~= corpse and stopsCorpses( ent ) end,
        mask = MASK_SOLID,
    } )
    if not tr.Hit or tr.StartSolid then return end

    body:SetPos( body:GetPos() + normal * ( ( tr.HitPos - deepest ):Dot( normal ) + 0.5 ) )

end

-- bring the hit bone to the nail, then make sure none of the body is left in the surface
local function settleCorpse( corpse, phys, localPos, point, normal )
    local shift = point - phys:LocalToWorld( localPos )
    local bodies = bodiesOf( corpse )
    for _, body in ipairs( bodies ) do
        body:SetPos( body:GetPos() + shift )

    end
    for _, body in ipairs( bodies ) do
        pushOut( corpse, body, normal )
        body:SetVelocity( vector_origin )

    end
end

-- the engine puts a clientside ragdoll straight back to sleep if it's been still a while
-- and hasn't moved a whole unit since last frame, so a push isn't enough, it has to be shifted
local function shiftAndWake( corpse, shift, push )
    corpse:PhysWake()
    for _, body in ipairs( bodiesOf( corpse ) ) do
        body:SetPos( body:GetPos() + shift )
        body:EnableMotion( true )
        body:Wake()
        body:SetVelocity( push )

    end
end

local function releaseCorpse( corpse, normal )
    local shift = normal:IsZero() and Vector( 0, 0, 4 ) or normal * 4 -- off the surface
    local push = normal * 60 + Vector( 0, 0, -80 )
    shiftAndWake( corpse, shift, push )

    for _, delay in ipairs( { 0.05, 0.2, 0.5 } ) do
        timer.Simple( delay, function()
            if not IsValid( corpse ) then return end
            local root = corpse:GetPhysicsObjectNum( 0 )
            if IsValid( root ) and root:IsAsleep() then
                shiftAndWake( corpse, shift, push )

            end
        end )
    end
end

-- never got pinned, let it carry on a bit instead of sailing off
local function tearCorpse( corpse )
    for _, body in ipairs( bodiesOf( corpse ) ) do
        body:SetVelocity( body:GetVelocity() * tornKeep )

    end
end

if CLIENT then
    terminator_Extras.glee_CL_SetupSent( ENT, "glee_prototype_nail", "vgui/hud/killicon/glee_prototype_physgun.png" )

    -- the corpse can show up before or after the nail hears who died
    local freshCorpses = {}

    hook.Add( "CreateClientsideRagdoll", "glee_prototype_nail_impale", function( owner, ragdoll )
        if not IsValid( owner ) then return end
        freshCorpses[owner:EntIndex()] = { ragdoll = ragdoll, at = CurTime() }

    end )

    function ENT:LetGoOfCorpse()
        local corpse = self.glee_Corpse
        if not corpse then return end
        local pinned = self.glee_PinPos
        self.glee_Corpse = nil
        self.glee_CorpsePhys = nil
        self.glee_PinPos = nil
        self.glee_PinParent = nil

        if not IsValid( corpse ) then return end

        if pinned then
            releaseCorpse( corpse, self:GetSurfaceNormal() )

        else
            tearCorpse( corpse )

        end
    end

    function ENT:Think()
        local state = self:GetCorpseState()
        if state == CORPSE_NONE then
            self:LetGoOfCorpse()
            return

        end

        local travel = self:GetTravel()
        local corpse = self.glee_Corpse
        if not corpse then
            local found = freshCorpses[self:GetVictimIndex()]
            if not found or not IsValid( found.ragdoll ) or CurTime() - found.at > corpseWait + 2 then return end

            corpse = found.ragdoll
            self.glee_Corpse = corpse
            self.glee_CorpsePhys, self.glee_CorpseLocal = grabCorpse( corpse, self:GetCorpseBone(), self:GetContact(), travel * dragSpeed )

        end

        local phys = self.glee_CorpsePhys
        if not IsValid( corpse ) or not IsValid( phys ) then return end

        if state == CORPSE_CARRIED then
            dragCorpse( phys, self.glee_CorpseLocal, self:GetPos() + travel * sinkDistance, travel * dragSpeed )

        elseif not self.glee_PinPos then
            settleCorpse( corpse, phys, self.glee_CorpseLocal, self:GetAnchor(), self:GetSurfaceNormal() )
            phys:EnableMotion( false )
            self.glee_PinPos = phys:GetPos()

            local parent = self:GetParent()
            if IsValid( parent ) then
                self.glee_PinParent = parent
                self.glee_PinLocal = parent:WorldToLocal( self.glee_PinPos )

            end

        else
            -- rides along if it's pinned to something that moves, and re-pins if woken
            -- not worked out from the nail's position, drawing it moves that
            local goal = self.glee_PinPos
            if IsValid( self.glee_PinParent ) then
                goal = self.glee_PinParent:LocalToWorld( self.glee_PinLocal )

            end
            if phys:IsMotionEnabled() or phys:GetPos():DistToSqr( goal ) > 1 then
                phys:SetPos( goal )
                phys:EnableMotion( false )

            end
        end

        self:SetNextClientThink( CurTime() )
        return true

    end

    function ENT:OnRemove()
        self:LetGoOfCorpse()

    end

    function ENT:Draw()
        -- freshly fired or nearly home, it'd fill the screen
        if self:GetFlying() and self:GetPos():DistToSqr( EyePos() ) < 40^2 then return end

        -- pinned through a body, draw it sticking out the front instead of buried inside
        if self.glee_PinPos and IsValid( self.glee_CorpsePhys ) then
            self:SetRenderOrigin( self.glee_CorpsePhys:LocalToWorld( self.glee_CorpseLocal ) )
            self:SetupBones()
            self:DrawModel()
            self:SetRenderOrigin( nil ) -- left set, GetPos gives this back and things drift
            return

        end

        BaseClass.Draw( self )

    end
    return

end

local glee_Carrying = terminator_Extras.glee_Carrying

local damage = 35          -- the crossbow does 100
local gravityScale = 0.1
local waterSpeed = 1500
local flightTime = 8
local returnSpeed = 900
local reachThrough = 20    -- how far behind the first thing it looks for a second, like the Nailer's
local nailerForceLimit = 50000
local dragTime = 0.1       -- then the nail tears loose, so only close walls catch a corpse
local corpseReach = 24     -- stops this short of a wall, the body is out ahead of the nail
local renderFxRagdoll = kRenderFxRagdoll or 23 -- the engine's mark for "now a clientside ragdoll"

function ENT:Initialize()
    BaseClass.Initialize( self )
    self:SetMaterial( heavyMaterial )
    self:SetMoveType( MOVETYPE_NONE )
    self:SetSolid( SOLID_NONE )
    self:DrawShadow( false )

end

function ENT:Launch( shooter, velocity )
    self.glee_Shooter = shooter
    self.glee_Velocity = velocity
    self.glee_LastStep = CurTime()
    self.glee_DieAt = CurTime() + flightTime
    self.glee_Filter = shooter:IsPlayer() and glee_Carrying.GetCarrierTraceFilter( shooter ) or { shooter }
    table.insert( self.glee_Filter, self )

    self:SetOwner( shooter )
    self:SetFlying( true )
    self:NextThink( CurTime() )

end

function ENT:Think()
    if self.glee_Velocity then
        self:FlyStep()

    elseif self.glee_ReturnTo then
        self:ReturnStep()

    elseif self.glee_Awaiting then
        self:AwaitCorpse()

    elseif self.glee_Carry then
        self:CarryStep()

    elseif self.glee_PinPos then
        self:HoldPin()
        self:NextThink( CurTime() + 0.1 )
        return true

    else
        return

    end

    self:NextThink( CurTime() )
    return true

end

function ENT:FlyStep()
    if CurTime() > self.glee_DieAt then
        self:Remove()
        return

    end

    local dt = CurTime() - self.glee_LastStep
    self.glee_LastStep = CurTime()

    if not self.glee_Whistled then -- not in Launch, the shooter wouldn't hear it
        self.glee_Whistled = true
        self:EmitSound( "weapons/crossbow/bolt_fly4.wav", 70, 120 )

    end

    local pos = self:GetPos()
    local velocity = self.glee_Velocity + physenv.GetGravity() * gravityScale * dt
    if bit.band( util.PointContents( pos ), CONTENTS_WATER ) ~= 0 and velocity:Length() > waterSpeed then
        velocity = velocity:GetNormalized() * waterSpeed

    end
    local newPos = pos + velocity * dt

    local tr = util.TraceLine( { start = pos, endpos = newPos, filter = self.glee_Filter, mask = MASK_SHOT } )
    if tr.HitSky then
        self:Remove()
        return

    end
    if tr.Hit then
        self:Impact( tr, velocity:GetNormalized() )
        return

    end

    self.glee_Velocity = velocity
    self:SetPos( newPos )
    self:SetAngles( velocity:Angle() )

end

function ENT:Hurt( ent, tr, dir )
    local attacker = IsValid( self.glee_Shooter ) and self.glee_Shooter or self

    local info = DamageInfo()
    info:SetDamage( damage )
    info:SetDamageType( DMG_BULLET )
    info:SetAttacker( attacker )
    info:SetInflictor( self )
    info:SetDamagePosition( tr.HitPos )
    info:SetDamageForce( dir * 5000 )
    ent:DispatchTraceAttack( info, tr, dir )

end

-- the weld fails by itself on anything it can't hold
-- dont check util.IsValidPhysicsObject, that says no to doors
local function canBeNailed( ent )
    if ent:IsWorld() then return true end
    if not IsValid( ent ) then return false end
    if ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() then return false end

    local class = ent:GetClass()
    if class == "gmod_glee_nail" or class == "glee_prototype_nail" then return false end
    if IsValid( ent:GetParent() ) then return false end

    return true

end

-- nail ent to whatever's right behind it, true if it did
function ENT:NailThrough( ent, tr, dir, nailPos )
    if not MakeNail then return false end -- global, from termhunt_weapon_hammer
    if not canBeNailed( ent ) then return false end

    local filter = table.Copy( self.glee_Filter )
    table.insert( filter, ent )
    table.Add( filter, ent.huntersglee_breakablenails or {} )
    table.Add( filter, ents.FindByClass( "glee_prototype_nail" ) )

    local behind = util.TraceLine( { start = tr.HitPos, endpos = tr.HitPos + dir * reachThrough, filter = filter } )
    if not behind.Hit or behind.HitSky then return false end
    if not canBeNailed( behind.Entity ) then return false end

    local limit = nailerForceLimit * self.glee_NailStrength
    local weld, nail = MakeNail( ent, behind.Entity, tr.PhysicsBone, behind.PhysicsBone, limit, ent:WorldToLocal( nailPos ), ent:WorldToLocalAngles( dir:Angle() ), self:GetClass() )
    if not weld or not IsValid( nail ) then return false end

    nail:SetNW2Bool( "glee_Pullable", true )
    nail:EmitSound( "hammer_hitnail" )

    return true

end

-- bullet hole where it went in, done with a harmless bullet like the Nailer does
function ENT:MarkSurface( tr, dir )
    self:FireBullets( {
        Num = 1,
        Src = tr.HitPos - dir * 4,
        Dir = dir,
        Distance = 8,
        Spread = vector_origin,
        Tracer = 0,
        Force = 10,
        Damage = 0,
        Attacker = IsValid( self.glee_Shooter ) and self.glee_Shooter or self,
        IgnoreEntity = self.glee_Corpse, -- the body it's carrying is in the way
    } )

end

function ENT:StickIn( ent, tr, nailPos, dir )
    self.glee_Velocity = nil
    self.glee_Stuck = true
    self:SetFlying( false )
    self:SetPos( nailPos )
    self:SetAngles( dir:Angle() )
    self:SetNW2Bool( "glee_Pullable", true ) -- the Nailer can pull these too
    self:MarkSurface( tr, dir )

    if IsValid( ent ) then
        self:SetParentPhysNum( tr.PhysicsBone )
        self:SetParent( ent )

    end

    self:EmitSound( "weapons/crossbow/hit1.wav", 75, math.random( 110, 130 ) )

end

function ENT:Impact( tr, dir )
    local ent = tr.Entity

    if IsValid( ent ) and ( ent:IsNPC() or ent:IsNextBot() ) and ent:Health() > 0 and not IsValid( ent.glee_ImpaleNail ) then
        self:HitCreature( ent, tr, dir )
        return

    end

    if IsValid( ent ) and ( ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() ) then
        self:Hurt( ent, tr, dir )
        ent:EmitSound( "weapons/crossbow/bolt_skewer1.wav", 75, math.random( 110, 130 ) )
        self:Remove() -- spent, there's no getting it back
        return

    end

    local class = IsValid( ent ) and ent:GetClass()
    if class == "func_breakable_surf" or class == "glee_prototype_nail" then -- through the window, past loose nails
        self:Hurt( ent, tr, dir )
        table.insert( self.glee_Filter, ent )
        self:SetPos( tr.HitPos )
        return

    end

    local nailPos = tr.HitPos - dir * sinkDistance

    if IsValid( ent ) then
        if self:NailThrough( ent, tr, dir, nailPos ) then
            self:MarkSurface( tr, dir )
            self:Remove()
            return

        end
        self:Hurt( ent, tr, dir )

    end

    self:StickIn( ent, tr, nailPos, dir )

end

-- Impaling --------------------------------------------------------------

local function keepsCorpses( victim )
    if victim.GetShouldServerRagdoll and victim:GetShouldServerRagdoll() then return true end
    local cvar = GetConVar( "ai_serverragdolls" ) -- "keep corpses"
    return cvar and cvar:GetBool() or false

end

-- spent like on a player, unless it kills, then the corpse goes with it
function ENT:HitCreature( victim, tr, dir )
    local keep = keepsCorpses( victim )
    local wasServerRagdoll = victim.GetShouldServerRagdoll and victim:GetShouldServerRagdoll() or false
    if keep then
        victim:SetShouldServerRagdoll( true )

    end
    victim.glee_ImpaleNail = self -- before the damage, the corpse can appear during it

    self.glee_Velocity = nil
    self:SetFlying( false )
    self:SetPos( tr.HitPos - dir * sinkDistance )
    self:SetAngles( dir:Angle() )

    self.glee_ImpaleDir = dir
    self.glee_ClientCorpse = not keep
    self:SetTravel( dir )
    self:SetContact( tr.HitPos )
    self:SetCorpseBone( tr.PhysicsBone )
    self:SetVictimIndex( keep and 0 or victim:EntIndex() )

    self:Hurt( victim, tr, dir )

    if IsValid( victim ) then
        victim:EmitSound( "weapons/crossbow/bolt_skewer1.wav", 75, math.random( 110, 130 ) )

        if victim:Health() > 0 and not IsValid( self.glee_Corpse ) then -- lived
            victim.glee_ImpaleNail = nil
            victim:SetShouldServerRagdoll( wasServerRagdoll )
            self:Remove()
            return

        end
        self.glee_VictimOffset = victim:WorldToLocal( self:GetPos() )

    end

    self.glee_Awaiting = true
    self.glee_Victim = victim
    self.glee_AwaitUntil = CurTime() + corpseWait
    self:NextThink( CurTime() )

end

-- ride the dying thing until it turns into a corpse
function ENT:AwaitCorpse()
    local victim = self.glee_Victim
    local dir = self.glee_ImpaleDir

    if IsValid( self.glee_Corpse ) then
        self:StartCarry( dir * dragSpeed, self.glee_Corpse )
        return

    end
    -- a clientside ragdoll never shows up here, watch the victim for it instead
    if self.glee_ClientCorpse and ( not IsValid( victim ) or victim:GetRenderFX() == renderFxRagdoll ) then
        self:StartCarry( dir * dragSpeed )
        return

    end
    if not IsValid( victim ) or CurTime() > self.glee_AwaitUntil then -- no corpse to take
        self:ComeLoose( vector_origin )
        return

    end

    self:SetPos( victim:LocalToWorld( self.glee_VictimOffset ) )
    self:SetContact( self:GetPos() + dir * sinkDistance )

end

-- fly on with gravity, hauling the corpse
function ENT:StartCarry( velocity, corpse )
    self.glee_Awaiting = nil
    self.glee_Carry = velocity
    self.glee_LastStep = CurTime()
    self.glee_DragUntil = CurTime() + dragTime
    self:SetFlying( true )
    self:SetCorpseState( CORPSE_CARRIED )

    if not corpse then return end -- clientside, clients grab their own

    self.glee_Corpse = corpse
    self.glee_CorpsePhys, self.glee_CorpseLocal = grabCorpse( corpse, self:GetCorpseBone(), self:GetContact(), velocity )

end

-- what a carried corpse can be pinned to
function ENT:CanCatch( ent )
    if table.HasValue( self.glee_Filter, ent ) then return false end
    if ent:IsRagdoll() then return false end

    return canBeNailed( ent, 0 )

end

function ENT:CarryStep()
    local dt = CurTime() - self.glee_LastStep
    self.glee_LastStep = CurTime()

    local pos = self:GetPos()
    local velocity = self.glee_Carry + physenv.GetGravity() * dt
    local newPos = pos + velocity * dt

    local tr = util.TraceLine( {
        start = pos,
        endpos = newPos + velocity:GetNormalized() * corpseReach,
        filter = function( ent ) return self:CanCatch( ent ) end,
        mask = MASK_SOLID,
    } )
    if tr.HitSky then
        self:Remove()
        return

    end
    if tr.Hit then
        local ent = tr.Entity
        local dir = velocity:GetNormalized()
        if IsValid( ent ) and ent:GetClass() == "func_breakable_surf" then
            self:Hurt( ent, tr, dir )
            table.insert( self.glee_Filter, ent )
            self:SetPos( tr.HitPos )
            return

        end
        self.glee_Carry = nil
        self:StickIn( ent, tr, tr.HitPos - dir * sinkDistance, dir )
        self:PinCorpse( tr )
        return

    end

    self.glee_Carry = velocity
    self:SetPos( newPos )
    self:SetAngles( velocity:Angle() )

    local phys = self.glee_CorpsePhys
    local gone = self.glee_Corpse and ( not IsValid( self.glee_Corpse ) or not IsValid( phys ) )
    if gone or CurTime() > self.glee_DragUntil then -- tears loose and drops nearby
        self:ComeLoose( velocity * tornKeep )
        return

    end

    if phys then
        dragCorpse( phys, self.glee_CorpseLocal, newPos + velocity:GetNormalized() * sinkDistance, velocity )

    end
end

-- the nail has stuck, leave the corpse hanging off it
function ENT:PinCorpse( tr )
    self:SetSurfaceNormal( tr.HitNormal )
    self:SetAnchor( self:GetPos() )
    self:SetCorpseState( CORPSE_PINNED )
    self.glee_Impaled = true

    local corpse = self.glee_Corpse
    local phys = self.glee_CorpsePhys
    if not IsValid( corpse ) or not IsValid( phys ) then return end

    settleCorpse( corpse, phys, self.glee_CorpseLocal, self:GetPos(), tr.HitNormal )

    local ent = tr.Entity
    if IsValid( ent ) then
        local weld = constraint.Weld( corpse, ent, self:GetCorpseBone(), tr.PhysicsBone, 0, true )
        if not weld then
            self:Unpin()
            return

        end
        self.glee_PinWeld = weld

    else -- the world, just hold that bone still
        phys:EnableMotion( false )
        self.glee_PinPos = phys:GetPos()

    end

    -- out to the front of the body so it isn't buried in it
    self:SetPos( phys:LocalToWorld( self.glee_CorpseLocal ) )
    corpse:EmitSound( "physics/flesh/flesh_impact_bullet" .. math.random( 1, 5 ) .. ".wav", 75, 80 )

end

-- glee wakes whole ragdolls when they're disturbed, that unfreezes the pinned bone
function ENT:HoldPin()
    local phys = self.glee_CorpsePhys
    if not IsValid( self.glee_Corpse ) or not IsValid( phys ) then
        self.glee_PinPos = nil
        return

    end
    if not phys:IsMotionEnabled() then return end

    phys:SetPos( self.glee_PinPos )
    phys:EnableMotion( false )

end

-- let the corpse go, returns the bone that was held
function ENT:Unpin()
    local corpse = self.glee_Corpse
    local phys = self.glee_CorpsePhys
    local pinned = self.glee_Impaled
    self.glee_Corpse = nil
    self.glee_CorpsePhys = nil
    self.glee_PinPos = nil
    self.glee_Impaled = nil
    self:SetCorpseState( CORPSE_NONE )

    SafeRemoveEntity( self.glee_PinWeld )
    self.glee_PinWeld = nil

    if not IsValid( corpse ) then return end

    if pinned then
        releaseCorpse( corpse, self:GetSurfaceNormal() )

    else
        tearCorpse( corpse )

    end
    return phys

end

function ENT:OnRemove()
    self:Unpin()

end

-- Knocked loose ----------------------------------------------------------

-- out of whatever it was in, and a prop from here on
function ENT:ComeLoose( velocity )
    self:Unpin()
    self:SetParent( nil )
    self.glee_Velocity = nil
    self.glee_Carry = nil
    self.glee_Awaiting = nil
    self.glee_Stuck = nil
    self.glee_Loose = true -- picked up instantly, no ripping needed
    self:SetFlying( false )
    self:SetNW2Bool( "glee_Pullable", false )

    -- back out along itself so the front isn't still inside what it came from
    local mins, maxs = self:GetModelBounds()
    self:SetPos( self:GetPos() - self:GetForward() * math.max( maxs.x - sinkDistance + 1, 0 ) )

    -- the bolt has no collision model, give it a box its own size
    for _, axis in ipairs( { "x", "y", "z" } ) do
        local short = math.max( 2 - ( maxs[axis] - mins[axis] ), 0 ) / 2
        mins[axis] = mins[axis] - short
        maxs[axis] = maxs[axis] + short

    end
    self:PhysicsInitBox( mins, maxs )
    self:SetMoveType( MOVETYPE_VPHYSICS )
    self:SetSolid( SOLID_VPHYSICS )
    self:SetCollisionGroup( COLLISION_GROUP_WEAPON ) -- nobody trips on it
    self.PhysgunDisabled = false

    local phys = self:GetPhysicsObject()
    if not IsValid( phys ) then return end
    phys:SetMass( 5 )
    phys:SetMaterial( "metal" )
    phys:Wake()
    phys:SetVelocity( velocity )
    phys:AddAngleVelocity( VectorRand() * 200 )

end

-- pulled or knocked out of something
function ENT:Break()
    if self.glee_Broken or not ( self.glee_Stuck or self.realConstraint ) then return end -- already out
    BaseClass.Break( self )

end

function ENT:MoveToBustedDoor( busted )
    self:Unpin() -- a corpse pinned to the door drops off
    BaseClass.MoveToBustedDoor( self, busted )

end

-- a Glee Nail leaves debris behind here, this one drops out itself
function ENT:Detach()
    self:ComeLoose( self:GetForward() * -120 + vector_up * 80 )
    self:UpdateConstraints()

end

function ENT:OnTakeDamage( dmg )
    if self.glee_Loose then
        self:TakePhysicsDamage( dmg )

    end
end

function ENT:PhysicsCollide( data )
    if data.Speed < 60 or data.DeltaTime < 0.3 then return end
    self:EmitSound( "physics/metal/metal_solid_impact_soft" .. math.random( 1, 3 ) .. ".wav", 65, 130 )

end

hook.Add( "PropBreak", "glee_prototype_nail_propbreak", function( _, prop )
    if not IsValid( prop ) then return end

    for _, nail in pairs( table.Copy( prop.huntersglee_breakablenails or {} ) ) do
        if IsValid( nail ) and nail:GetClass() == "glee_prototype_nail" then
            nail:Break()

        end
    end
    for _, child in ipairs( prop:GetChildren() ) do
        if child:GetClass() == "glee_prototype_nail" and child.glee_Stuck then
            child:ComeLoose( vector_up * 80 )

        end
    end
end )

-- welds breaking during a cleanup can leave loose nails behind
hook.Add( "PostCleanupMap", "glee_prototype_nail_cleanup", function()
    timer.Simple( 0, function()
        for _, nail in ipairs( ents.FindByClass( "glee_prototype_nail" ) ) do
            nail:Remove()

        end
    end )
end )

-- glee copies these onto clientside ragdolls, not server ones
local function copyBoneManips( ent, ragdoll )
    if not ent:HasBoneManipulations() then return end

    for bone = 0, ent:GetBoneCount() - 1 do
        local ragdollBone = ragdoll:LookupBone( ent:GetBoneName( bone ) )
        if not ragdollBone then continue end

        ragdoll:ManipulateBoneScale( ragdollBone, ent:GetManipulateBoneScale( bone ) )
        ragdoll:ManipulateBonePosition( ragdollBone, ent:GetManipulateBonePosition( bone ) )
        ragdoll:ManipulateBoneAngles( ragdollBone, ent:GetManipulateBoneAngles( bone ) )

    end
end

hook.Add( "CreateEntityRagdoll", "glee_prototype_nail_impale", function( owner, ragdoll )
    local nail = IsValid( owner ) and owner.glee_ImpaleNail
    if not IsValid( nail ) then return end

    nail.glee_Corpse = ragdoll
    copyBoneManips( owner, ragdoll )

end )

-- Coming home -----------------------------------------------------------

function ENT:ReturnTo( ply )
    if self.glee_Loose then -- flying home isn't physics
        self:PhysicsDestroy()
        self:SetMoveType( MOVETYPE_NONE )
        self:SetSolid( SOLID_NONE )

    end
    self:SetNW2Bool( "glee_Pullable", false )

    local phys = self:Unpin()
    if IsValid( phys ) then -- a little yank as it comes out
        phys:SetVelocity( ( ply:GetShootPos() - self:GetPos() ):GetNormalized() * 150 )

    end

    self:SetParent( nil )
    self.glee_Velocity = nil
    self.glee_Stuck = nil
    self.glee_Loose = nil
    self.glee_Carry = nil
    self.glee_ReturnTo = ply
    self.glee_LastStep = CurTime()
    self.glee_DieAt = CurTime() + 2
    self:SetFlying( true )
    self:NextThink( CurTime() )

end

function ENT:ReturnStep()
    local ply = self.glee_ReturnTo
    if not IsValid( ply ) or not ply:Alive() then
        self:Remove()
        return

    end

    local dt = CurTime() - self.glee_LastStep
    self.glee_LastStep = CurTime()

    local pos = self:GetPos()
    local offset = ply:GetShootPos() - Vector( 0, 0, 12 ) - pos
    local distance = offset:Length()
    local step = returnSpeed * dt

    if distance <= step + 24 or CurTime() > self.glee_DieAt then
        ply:GiveAmmo( 1, "GLEE_STRONG_NAILS", true )
        ply:EmitSound( "weapons/crossbow/reload1.wav", 65, 130 )
        self:Remove()
        return

    end

    self:SetPos( pos + offset * ( step / distance ) )
    self:SetAngles( ( -offset ):Angle() )

end
