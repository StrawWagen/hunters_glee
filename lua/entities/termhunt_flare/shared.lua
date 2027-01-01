AddCSLuaFile()

DEFINE_BASECLASS( "base_anim" )

ENT.Category    = "Hunter's Glee"
ENT.PrintName   = "Flare"
ENT.Author      = "StrawWagen"
ENT.Purpose     = "Flares"
ENT.Spawnable    = true
ENT.AdminOnly    = game.IsDedicated()
ENT.Category = "Hunter's Glee"
ENT.Model = "models/hunter/plates/plate.mdl"

local className = "termhunt_flare"
if CLIENT then
    terminator_Extras.glee_CL_SetupSent( ENT, className, "vgui/hud/killicon/" .. className .. ".png" )

end

local invis = Color( 255, 255, 255, 0 )

ENT.Lifetime = 20

function ENT:SetupDataTables()
    self:NetworkVar( "Float", 0, "DeathTime" )

end

--sandbox support
function ENT:SpawnFunction( ply, tr )

    if not tr.Hit then return end

    local SpawnPos = tr.HitPos + tr.HitNormal * 20

    local ent = ents.Create( "termhunt_flare" )
    ent:Spawn()
    ent:SetPos( SpawnPos )
    ent:SetOwner( ply )

    return ent

end

function ENT:AdditionalInitialize()
    -- stub

end

function ENT:Initialize()
    self:SetModel( self.Model )

    if not SERVER then return end

    self:SetColor( invis )
    self:SetRenderMode( RENDERMODE_TRANSTEXTURE )
    self:SetMoveType( MOVETYPE_VPHYSICS )
    self:PhysicsInit( SOLID_VPHYSICS )

    SafeRemoveEntityDelayed( self, self.Lifetime )

    -- Wake up our physics object so we don't start asleep
    local phys = self:GetPhysicsObject()
    if IsValid( phys ) then
        phys:Wake()
        timer.Simple( 1, function()
            if not IsValid( self ) then return end
            self:StartFlyingSlow()

        end )
    end

    -- the one that gives the big sprite
    local flareReal = ents.Create( "env_flare" )
    if IsValid( flareReal ) then
        flareReal.terminatorIgnoreEnt = true
        flareReal:SetKeyValue( "spawnflags", 1 )
        flareReal:SetKeyValue( "scale", "8" )
        flareReal:SetParent( self )
        flareReal:Spawn()
        flareReal:Activate()
        flareReal:Fire( "Start", tostring( self.Lifetime ), 0.1 )

        self:DeleteOnRemove( flareReal )

    end

    -- the one with the light
    local flareLight = ents.Create( "env_flare" )
    if IsValid( flareLight ) then
        flareLight.terminatorIgnoreEnt = true
        flareLight:SetKeyValue( "spawnflags", 0 )
        flareLight:SetKeyValue( "scale", "2" )
        flareLight:SetParent( self )
        flareLight:Spawn()
        flareLight:Activate()
        flareLight:Fire( "Start", tostring( self.Lifetime ), 0.1 )

        self:DeleteOnRemove( flareLight )

    end

    self:SetDeathTime( CurTime() + self.Lifetime )

    timer.Simple( 0, function()
        if not IsValid( self ) then return end

        self.BurnSound = CreateSound( self, "weapons/flaregun/burn.wav" )
        self.BurnSound:Play()
        self.BurnSound:ChangePitch( 80, self.Lifetime )

        -- really on fire, so anything that looks for fire finds it, like other addons' burnable goo
        self:Ignite( self.Lifetime, 0, self.MyOwner, self )

    end )

    self:AdditionalInitialize()

end

function ENT:UpdateTransmitState()
    return TRANSMIT_ALWAYS

end

function ENT:StartFlyingSlow()
    if self.FlyingSlow then return end
    self.FlyingSlow = true

    local phys = self:GetPhysicsObject()
    if not phys or not phys:IsValid() then return end
    phys:EnableDrag( true )
    phys:SetDragCoefficient( 100 )

end

function ENT:PhysicsCollide( colData, _ )

    if colData.TheirSurfaceProps == 76 then -- don't bounce off skybox ( default_silent )
        self.HitSkyboxAtLeastOnce = true

        timer.Simple( 0, function()
            if not IsValid( self ) then return end
            local myPhysObj = self:GetPhysicsObject()
            if not IsValid( myPhysObj ) then return end

            myPhysObj:SetVelocity( Vector( 0, 0, 0 ) )

            self:StartFlyingSlow()

        end )
        return

    end

    local hitEnt = colData.HitEntity
    if not IsValid( hitEnt ) then return end

    self:BurnHitEnt( hitEnt, colData.Speed )

end

function ENT:BurnHitEnt( hitEnt, speed )
    local nextDealBurnDamage = hitEnt.glee_Flaregun_NextDealBurnDamage or 0
    if nextDealBurnDamage > CurTime() then return end
    hitEnt.glee_Flaregun_NextDealBurnDamage = CurTime() + 0.1

    local impactDamage = speed / 30
    impactDamage = math.Clamp( impactDamage, 0, 45 )

    if impactDamage >= 5 then
        local dmgInfo = DamageInfo()
        dmgInfo:SetDamage( impactDamage )
        dmgInfo:SetDamageType( DMG_BURN )
        dmgInfo:SetAttacker( IsValid( self.MyOwner ) and self.MyOwner or self )
        dmgInfo:SetInflictor( self )
        hitEnt:TakeDamageInfo( dmgInfo )

        if hitEnt:IsPlayer() and GAMEMODE.GivePanic then
            GAMEMODE:GivePanic( hitEnt, impactDamage * 10 )

        end
    end

    local igniteTime = impactDamage / 2.5
    if hitEnt:IsPlayer() then
        igniteTime = math.Clamp( igniteTime, 0, 5 )

    end

    hitEnt:Ignite( igniteTime )

end

local sweepMins = Vector( -4, -4, -4 )
local sweepMaxs = Vector( 4, 4, 4 )

-- things without a physics object, like most addons' nextbots, never reach PhysicsCollide, the flare flies right through
function ENT:BurnWhatWeFlewThrough( myPos )
    local owner = self.MyOwner
    -- the first think can be after we've already flown through someone point blank
    local sweepStart = self.lastSweptPos or ( IsValid( owner ) and owner:GetShootPos() ) or myPos
    self.lastSweptPos = myPos

    self.burntInPassing = self.burntInPassing or {}
    local burntInPassing = self.burntInPassing

    local swept = util.TraceHull( {
        start = sweepStart,
        endpos = myPos,
        mins = sweepMins,
        maxs = sweepMaxs,
        mask = MASK_SHOT_HULL,
        ignoreworld = true,
        filter = function( ent )
            if burntInPassing[ent] then return false end
            if ent:IsPlayer() then return false end
            return not IsValid( ent:GetPhysicsObject() )

        end,
    } )

    local hitEnt = swept.Entity
    if not IsValid( hitEnt ) then return end
    burntInPassing[hitEnt] = true

    local phys = self:GetPhysicsObject()
    if not IsValid( phys ) then return end

    local vel = phys:GetVelocity()
    self:BurnHitEnt( hitEnt, vel:Length() )
    phys:SetVelocity( vel * 0.1 ) -- drop at their feet, like it bumped into them

end

function ENT:OnTakeDamage( dmg )
    self:TakePhysicsDamage( dmg )

end

function ENT:OnRemove()
    if self.BurnSound then
        self.BurnSound:Stop()

    end
end

function ENT:AdditionalThink()
    -- stub

end

function ENT:Think()
    local myPos = self:GetPos()
    local contents = util.PointContents( myPos )
    if bit.band( contents, CONTENTS_WATER ) == CONTENTS_WATER then
        sound.Play( "hl1/fvox/hiss.wav", myPos, 80, 150 )
        sound.Play( "ambient/water/water_splash1.wav", myPos, 80, 120 )
        SafeRemoveEntity( self )

    end
    if SERVER then
        self:BurnWhatWeFlewThrough( myPos )

    end
    self:AdditionalThink()

    self:NextThink( CurTime() )
    return true

end

if not CLIENT then return end

local flaresThatPierceFog = {}

local flareMatId = surface.GetTextureID( "effects/redflare" )
local flareColor = Color( 255, 255, 255 )
local slowSpeed = 10^2

hook.Add( "RenderScreenspaceEffects", "glee_predraw_fogpiercing_flares", function()

    if not next( flaresThatPierceFog ) then return end

    local me = LocalPlayer()
    local eyePos = EyePos()

    for _, flare in pairs( flaresThatPierceFog ) do

        local flaresRealPos = flare:WorldSpaceCenter()
        local pos2d = flaresRealPos:ToScreen()

        if not pos2d.visible then continue end
        if flare:GetVelocity():LengthSqr() < slowSpeed then continue end

        local distanceToIt = eyePos:Distance( flaresRealPos )
        if distanceToIt < 1000 then continue end

        local canSee = terminator_Extras.PosCanSeeComplex( eyePos, flaresRealPos, me )
        if not canSee then continue end

        local distScalar = math.log( distanceToIt, 4 ) * 5
        local timeToDeath = math.abs( flare:GetDeathTime() - CurTime() )
        local size = math.Clamp( ( timeToDeath / flare.Lifetime ) + 1, 0, 1 )
        size = size * 75

        local width = size + -distScalar
        local height = size + -distScalar

        local jitter = width * 0.05

        local jitterx = math.Rand( -jitter, jitter )
        local jittery = math.Rand( -jitter, jitter )

        local halfWidth = width / 2
        local halfHeight = height / 2

        local texturedQuadStructure = {
            texture = flareMatId,
            color   = flareColor,
            x 	= pos2d.x + -halfWidth + jitterx,
            y 	= pos2d.y + -halfHeight + jittery,
            w 	= width,
            h 	= height
        }

        draw.TexturedQuad( texturedQuadStructure )

    end
end )

function ENT:Think()
    local myId = self:GetCreationID()

    if not flaresThatPierceFog[myId] then
        flaresThatPierceFog[myId] = self

    end
end

function ENT:OnRemove()
    flaresThatPierceFog[self:GetCreationID()] = nil

end