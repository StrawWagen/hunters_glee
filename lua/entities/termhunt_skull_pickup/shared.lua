AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"

ENT.Category    = "Other"
ENT.PrintName   = "Skull Pickup"
ENT.Author      = "StrawWagen"
ENT.Spawnable    = true
ENT.AdminOnly    = game.IsDedicated()
ENT.Category = "Hunter's Glee"

local IsValid = IsValid
local entMeta = FindMetaTable( "Entity" )

ENT.TriggerBoundsNormal = 12
-- bigger when on a ragdoll to give players a strong hint about skulls in bodies
ENT.TriggerBoundsRagdoll = 56

function ENT:SetupDataTables()
    self:NetworkVar( "Bool", "IsTerminatorSkull" )
    self:NetworkVar( "Int", "Skulls" )
    -- whose head this was, "" for skulls nobody died for. A SteamID, so it survives them rejoining
    self:NetworkVar( "String", "OwnerSteamID64" )
    -- particle effect that starts when the skull appears on a client, "" for none
    -- set it in the same tick as :Spawn, so it arrives with the skull
    self:NetworkVar( "String", "AttachedEffect" )

    if SERVER then
        self:SetSkulls( 1 )
        self:NetworkVarNotify( "Skulls", function( self2 )
            if not self2.HasSetup then return end -- :Initialize will take care of this for us
            self2:ApplyScale()

        end )
    end
end

util.PrecacheModel( "models/Gibs/HGIBS.mdl" )

function ENT:ApplyScale()
    local amountAbove1 = self:GetSkulls() - 1
    local scaleAdded = amountAbove1 / 2
    local scale = 1 + scaleAdded

    self:SetModelScale( scale )
    self:Activate()

end

--sandbox support
function ENT:SpawnFunction( _, tr, ClassName )

    if not tr.Hit then return end

    local SpawnPos = tr.HitPos + tr.HitNormal * 16

    local ent = ents.Create( ClassName )
    ent:SetPos( SpawnPos )
    ent:Spawn()

    -- sandbox support for ragdoll skulling, see modules/sv_skullmanager for how it happens in glee 
    timer.Simple( 0, function()
        if not IsValid( ent ) then return end
        local stuff = ents.FindInSphere( tr.HitPos, 250 )
        for _, thing in ipairs( stuff ) do
            ent:AttachToRagdollsSkull( thing )

        end
    end )

    return ent

end

local farEnoughToNeverNotice = 1750^2

function ENT:Initialize()
    if SERVER then
        self.nextAmbientSkullSound = CurTime() + 5
        self.nextFreezingThink = CurTime() + 5
        self.crushImmunityTime = CurTime() + math.Rand( 1, 4 )
        self.DoNotDuplicate = true
        self.nextPickup = 0
        self.nextCrushRoll = 0

        self:SetName( "gleeskull" )

        self:SetModel( "models/Gibs/HGIBS.mdl" )

        self:PhysicsInit( SOLID_VPHYSICS )
        self:SetCollisionGroup( COLLISION_GROUP_WEAPON )

        -- Wake up our physics object so we don't start asleep
        local phys = self:GetPhysicsObject()
        if IsValid( phys ) then
            phys:SetMass( 25 )
            if not IsValid( self:GetParent() ) then
                phys:Wake()

            else -- weird ass bug
                phys:EnableMotion( false )

            end

            self:SetTrigger( true )
            self:UseTriggerBounds( true, self.TriggerBoundsNormal )

            if self:GetIsTerminatorSkull() then
                self:SetMaterial( "models/gibs/termskull" )
                phys:SetMaterial( "metal" )
                phys:SetBuoyancyRatio( 0 )

            else
                phys:SetMaterial( "Watermelon" )

            end
        end

        -- allow skulls to have different hints if players see them spawn
        timer.Simple( 0, function()
            if not IsValid( self ) then return end
            -- not from a just-dead term/player!
            if not self.fromSomethingWitnessable then return end
            self:UpdateExplainability()
        end )

        terminator_Extras.SmartSleepEntity( self, 10 )

        self:NextThink( CurTime() + 5 )

    end

    self.HasSetup = true

    if self:GetSkulls() ~= 1 then
        self:ApplyScale()

    end

    if CLIENT then
        local attachedEffect = self:GetAttachedEffect()
        if attachedEffect ~= "" then
            terminator_Extras.PlayPFXOnEnt( attachedEffect, self )

        end
    end
end

function ENT:Think()
    if not SERVER then return end
    if self.nextAmbientSkullSound < CurTime() and not self:GetIsTerminatorSkull() then
        self.nextAmbientSkullSound = CurTime() + math.Rand( 2, 5 )
        -- make it easier to find skulls, dont be as obvious as scoreballs tho
        self:EmitSound( "d1_town.Flies" )

    end
    self:NextThink( CurTime() + 2 )
    return true

end

function ENT:CanHintPly( ply )
    if not self.plysThatKnowOurOrigin then return true end
    if self.plysThatKnowOurOrigin[ply:GetCreationID()] then return end

    return true

end

function ENT:GetSoundPitchDiv()
    local myWorth = self:GetSkulls()
    return 1 + ( ( myWorth - 1 ) / 2 )

end

function ENT:GetScore()
    local score = self:GetSkulls()
    if self:GetIsTerminatorSkull() then
        score = score * 2

    end
    return score

end

function ENT:DoScore( reciever )
    if not reciever:IsPlayer() then return end
    if reciever:Health() <= 0 then return end

    if hook.Run( "glee_skull_blockpickup", reciever, self ) == true then return end

    local parent = self:GetParent()
    if IsValid( parent ) and parent:IsRagdoll() then return end

    if self:GetNW2Bool( "glee_Nailed", false ) then -- see termhunt_weapon_hammer
        if reciever.glee_skullhinted and not reciever.glee_skullNailedHint then
            reciever.glee_skullNailedHint = true
            huntersGlee_Announce( { reciever }, 11, 10, "A skull...\nNailed down...?" )

        end
        return

    end

    local blockPickup = hook.Run( "glee_blockskullpickup", reciever, self )
    if blockPickup == true then return end

    if self.skullUsed then return end
    self.skullUsed = true

    local worth = self:GetSkulls()
    local pitDiv = self:GetSoundPitchDiv()

    reciever:EmitSound( "npc/antlion/shell_impact4.wav", 72 + worth, 80 / pitDiv )

    if self:GetIsTerminatorSkull() then
        reciever:EmitSound( "physics/metal/metal_canister_impact_hard2.wav", 72 + worth, math.random( 110, 120 ) / pitDiv )
        util.ScreenShake( self:GetPos(), 5 * worth, 20, 0.75, 500 )

    else
        reciever:EmitSound( "physics/cardboard/cardboard_cup_impact_hard2.wav", 72 + worth, math.random( 75, 85 ) / pitDiv )
        util.ScreenShake( self:GetPos(), 1 * worth, 20, 0.5, 500 )

    end

    if not reciever.GivePlayerSkulls then SafeRemoveEntity( self ) return end

    reciever:GivePlayerSkulls( self:GetScore() )
    hook.Run( "glee_plypickedupskull", reciever, self )

    timer.Simple( 0, function()
        if not IsValid( self ) then return end
        SafeRemoveEntity( self )

    end )

    if self.obviousOrigin then return end
    if self:GetIsTerminatorSkull() then
        if not reciever.glee_terminatorskullhint then
            reciever.glee_terminatorskullhint = true
            if self:CanHintPly( reciever ) then
                huntersGlee_Announce( { reciever }, 10, 10, "You found a metal skull.\nMust have been quite a fight to bring one of those down..." )

            else
                huntersGlee_Announce( { reciever }, 10, 10, "Its skull...\nSolid metal." )

            end
        end
    elseif not reciever.glee_selfskullhinted and self:GetOwnerSteamID64() == reciever:SteamID64() then
        reciever.glee_selfskullhinted = true
        reciever.glee_skullhinted = true
        huntersGlee_Announce( { reciever }, 10, 10, "My skull...\nWhy did I come back here?" )
        GAMEMODE:GivePanic( reciever, 80 )

    elseif not reciever.glee_skullhinted and self:CanHintPly( reciever ) then
        reciever.glee_skullhinted = true
        huntersGlee_Announce( { reciever }, 10, 10, "You found a skull.\nSomeone must have died here..." )
        GAMEMODE:GivePanic( reciever, 40 )

    elseif not reciever.glee_skullhinted then
        reciever.glee_skullhinted = true
        if self:GetOwnerSteamID64() ~= "" then
            huntersGlee_Announce( { reciever }, 10, 10, "That's their skull..." )
            GAMEMODE:GivePanic( reciever, 60 )

        else
            huntersGlee_Announce( { reciever }, 10, 10, "That's its skull..." )
            GAMEMODE:GivePanic( reciever, 50 )

        end
    end
end

local closeEnoughToStepOn = 10^2
local bodyHintTrData = { mask = MASK_SOLID }

-- fires every tick for everything in our trigger bounds, including the ragdoll we're parented to
function ENT:Touch( touched )
    local myTbl = entMeta.GetTable( self )
    if myTbl.nextPickup > CurTime() then return end

    local touchedIsPly = touched:IsPlayer()
    local touchedTbl = entMeta.GetTable( touched )
    if not touchedIsPly and not touchedTbl.isTerminatorHunterChummy then return end

    local parent = entMeta.GetParent( self )

    if not IsValid( parent ) then
        -- infected skulls have to be +use'd, see sv_infection.lua
        if not myTbl.glee_Infection then
            myTbl.DoScore( self, touched )

        end

    elseif touchedIsPly and entMeta.IsRagdoll( parent ) and touchedTbl.glee_skullhinted and not touchedTbl.glee_skullInBodyHint then
        -- the ragdoll trigger is big, don't hint through walls
        -- rate limited per player, so one player standing here doesn't starve the others
        if ( touchedTbl.glee_nextSkullInBodyTrace or 0 ) < CurTime() then
            touchedTbl.glee_nextSkullInBodyTrace = CurTime() + math.Rand( 0.1, 0.25 )

            bodyHintTrData.start = entMeta.WorldSpaceCenter( self )
            bodyHintTrData.endpos = touched:GetShootPos()
            bodyHintTrData.filter = { self, parent, touched }
            local result = util.TraceLine( bodyHintTrData )

            if not result.Hit then
                touchedTbl.glee_skullInBodyHint = true
                huntersGlee_Announce( { touched }, 11, 10, "A body...\nWith a skull...?" )

            end
        end
    end

    if myTbl.GetIsTerminatorSkull( self ) then return end
    if myTbl.crushImmunityTime > CurTime() then return end

    -- just like in tha movie goyss!!!!
    if touchedTbl.isTerminatorHunterChummy and touchedTbl.ReallyHeavy and entMeta.GetPos( touched ):DistToSqr( entMeta.WorldSpaceCenter( self ) ) < closeEnoughToStepOn then
        if myTbl.nextCrushRoll > CurTime() then return end
        myTbl.nextCrushRoll = CurTime() + 10
        if math.random( 1, 100 ) < 75 then return end
        myTbl.Crumble( self )

    end
end

function ENT:UpdateExplainability()
    self.plysThatKnowOurOrigin = nil
    local myPos = self:GetPos()
    for _, ply in ipairs( player.GetAll() ) do
        if ply:Health() <= 0 then continue end
        if ply:GetPos():DistToSqr( myPos ) > farEnoughToNeverNotice then continue end
        if not ply:TestPVS( self ) then continue end
        if not terminator_Extras.PosCanSee( self:WorldSpaceCenter(), ply:GetShootPos(), MASK_SOLID_BRUSHONLY ) then continue end
        local plysThatKnowOurOrigin = self.plysThatKnowOurOrigin or {}

        plysThatKnowOurOrigin[ply:GetCreationID()] = true
        self.plysThatKnowOurOrigin = plysThatKnowOurOrigin

    end
    if self.killersCreationID then
        self.plysThatKnowOurOrigin = self.plysThatKnowOurOrigin or {}
        self.plysThatKnowOurOrigin[self.killersCreationID] = true

    end
end

function ENT:Crumble()
    local parent = self:GetParent()
    if IsValid( parent ) and parent:IsRagdoll() then
        self:Decapitate()

    end

    self:EmitSound( "hunters_glee/bones/skullcrush.wav", 76 + self:GetSkulls(), 80 / self:GetSoundPitchDiv() )

    util.ScreenShake( self:GetPos(), 0.2 * self:GetSkulls(), 20, 0.2, 600, true )

    local crush = EffectData()
    crush:SetScale( 0.25 * self:GetSkulls() )
    crush:SetOrigin( self:WorldSpaceCenter() )
    util.Effect( "eff_huntersglee_skullcrush", crush )

    SafeRemoveEntity( self )

end

function ENT:Use( user )
    self:DoScore( user )

end

function ENT:OnTakeDamage( dmg )
    local parent = self:GetParent()
    if IsValid( parent ) and parent:IsRagdoll() then
        local _, ragdollsSkull, isSkeleton = glee_RagdollHasASkull( parent )

        local dealt = dmg:GetDamage()
        if parent.homeless_Awakened then -- they're awake
            dealt = dealt / 100

        end

        self.neckHealth = self.neckHealth + -dealt
        local pit = 120 + -( self.neckHealth / 4 ) + math.random( -5, 5 )

        if not isSkeleton then
            local bldColor = 0
            if parent.GetBloodColor then
                bldColor = parent:GetBloodColor() or 0

            end

            self:EmitSound( "physics/body/body_medium_break" .. math.random( 2, 4 ) .. ".wav", 70, pit )
            local blood = EffectData()
            blood:SetOrigin( self:GetPos() )
            blood:SetColor( bldColor )
            util.Effect( "BloodImpact", blood )

        end

        self:EmitSound( "hunters_glee/bones/break4.wav", 70, pit )

        if ragdollsSkull then
            local objId = parent:TranslateBoneToPhysBone( ragdollsSkull )
            local obj = parent:GetPhysicsObjectNum( objId )
            if IsValid( obj ) then
                obj:ApplyForceCenter( dmg:GetDamageForce() )

            end
        end

        if self.neckHealth > 0 then return end

        self:Decapitate()

    else
        self:TakePhysicsDamage( dmg )
        if self:GetIsTerminatorSkull() then return end
        local crumbleDmg = dmg:GetDamage()
        if dmg:IsExplosionDamage() then -- let skulls survive some explosions pls
            crumbleDmg = crumbleDmg * 0.5

        end
        if crumbleDmg < 75 then return end

        if self.crushImmunityTime > CurTime() then return end
        self:Crumble()

    end
end

-- fresh skulls, just out of something that died, splat blood on whatever they hit

local bleedDuration = 5 -- seconds after spawning that the skull still counts as fresh
local bleedSprayDuration = 3 -- blood also sprays off it on impact, for the first few of those seconds
local metalBleedMul = 0.5 -- metal skulls only have the flesh on the outside, they bleed out faster
local bleedChanceDecay = 0.75 -- each bounce that bleeds makes the next one less likely to

-- anything not listed bleeds red
local bloodDecals = {
    [BLOOD_COLOR_YELLOW] = "YellowBlood",
    [BLOOD_COLOR_GREEN] = "YellowBlood",
    [BLOOD_COLOR_ANTLION] = "YellowBlood",
    [BLOOD_COLOR_ANTLION_WORKER] = "YellowBlood",
    [BLOOD_COLOR_ZOMBIE] = "YellowBlood",
}

local bloodlessColors = {
    [DONT_BLEED] = true,
    [BLOOD_COLOR_MECH] = true,
}

--[[---------------------------------------------------------
    ENT:StartBleeding
    @desc Makes the skull splat blood on what it hits, for a few seconds, a little less often with every splat.
    @param bloodColor: A BLOOD_COLOR_ enum, from whatever this skull came out of.
---------------------------------------------------------]]
function ENT:StartBleeding( bloodColor )
    if bloodlessColors[bloodColor] then return end

    local bloodDecal = bloodDecals[bloodColor]
    if not bloodDecal then -- unlisted colors bleed red, the spray has to match the decal
        bloodDecal = "Blood"
        bloodColor = BLOOD_COLOR_RED

    end

    self.bloodDecal = bloodDecal
    self.bloodColor = bloodColor
    self.bleedStart = CurTime()
    self.bleedChance = 1
    self.nextBleed = 0

end

function ENT:BleedOnCollide( colData )
    if not self.bloodDecal then return end

    -- checked here, not in StartBleeding, SpawnASkull only marks it metal after that runs
    local bleedMul = 1
    if self:GetIsTerminatorSkull() then
        bleedMul = metalBleedMul

    end

    local cur = CurTime()
    local bledFor = cur - self.bleedStart
    if bledFor > bleedDuration * bleedMul then return end
    if self.nextBleed > cur then return end
    self.nextBleed = cur + math.Rand( 0.05, 0.1 ) -- failed rolls wait too, or one bounce's contacts would reroll every tick

    if math.Rand( 0, 1 ) > self.bleedChance then return end
    self.bleedChance = self.bleedChance * bleedChanceDecay

    -- HitNormal points from us into what we hit, so this traces into the floor, wall, or ceiling
    local hitPos = colData.HitPos
    local hitNormal = colData.HitNormal
    util.Decal( self.bloodDecal, hitPos - hitNormal * 4, hitPos + hitNormal * 8, self )
    hook.Run( "glee_skullbled", self, hitPos, hitNormal ) -- eg super covid skulls splat snot too

    if bledFor > bleedSprayDuration * bleedMul then return end

    local spray = EffectData()
    spray:SetOrigin( hitPos )
    spray:SetNormal( -hitNormal ) -- back out of the surface
    spray:SetColor( self.bloodColor )
    util.Effect( "BloodImpact", spray )

end

function ENT:PhysicsCollide( colData, _ )
    self:DoScore( colData.HitEntity )
    if colData.Speed < 30 then return end

    self:BleedOnCollide( colData )

    local volume = colData.Speed / 100

    local sndPath = "physics/cardboard/cardboard_cup_impact_hard" .. math.random( 1, 3 ) .. ".wav"
    if self:GetIsTerminatorSkull() then
        sndPath = "physics/metal/metal_canister_impact_soft1.wav"

        local effScale = colData.Speed / 500
        effScale = math.max( effScale, math.Rand( 0, 0.5 ) )

        local Sparks = EffectData()
        Sparks:SetOrigin( colData.HitPos )
        Sparks:SetNormal( colData.HitNormal )
        Sparks:SetMagnitude( effScale )
        Sparks:SetScale( effScale )
        Sparks:SetRadius( effScale )
        util.Effect( "Sparks", Sparks )

    end

    local pit = 150 + -volume
    pit = pit / self:GetSoundPitchDiv()

    local worth = self:GetScore()

    self:EmitSound( sndPath, 65 + worth, pit )

    if worth >= 2 then
        util.ScreenShake( self:GetPos(), 1 * worth, 20, 0.5, 500 )

    end
end

local angle_zero = Angle( 0, 0, 0 )
local noSkullModels = {
    ["models/crow.mdl"] = true,
    ["models/seagull.mdl"] = true,
    ["models/pigeon.mdl"] = true,
    ["models/hunter.mdl"] = true,
}

function glee_RagdollHasASkull( ragdoll )
    if ragdoll.glee_skulldecapitated then return end
    if ragdoll.glee_skullboneindex then
        return true, ragdoll.glee_skullboneindex, ragdoll.glee_skullisskeleton

    end

    if ragdoll:GetClass() ~= "prop_ragdoll" then return end
    local model = ragdoll:GetModel()

    if IsValid( ragdoll.glee_skullpickup ) then return false end

    if noSkullModels[model] then ragdoll.glee_skulldecapitated = true return end

    if string.find( model, "zombie_soldier" ) then ragdoll.glee_skulldecapitated = true return end
    if string.find( model, "headcrab" ) then ragdoll.glee_skulldecapitated = true return end
    if string.find( model, "antlion" ) then ragdoll.glee_skulldecapitated = true return end
    if string.find( model, "vortigaunt" ) then ragdoll.glee_skulldecapitated = true return end

    local ragdollsSkull
    local isSkeleton
    local isMetallic

    for boneIndex = 0, ragdoll:GetBoneCount() - 1 do
        local name = ragdoll:GetBoneName( boneIndex )
        name = string.lower( name )

        if string.find( name, "head1" ) or string.find( name, ".head" ) then
            ragdollsSkull = boneIndex

        end
    end

    if not ragdollsSkull then ragdoll.glee_skulldecapitated = true return end

    if string.find( model, "skeleton" ) then
        isSkeleton = true

    end

    ragdoll.glee_skullboneindex = ragdollsSkull
    ragdoll.glee_skullisskeleton = isSkeleton
    ragdoll.glee_skullismetallic = isMetallic
    return true, ragdollsSkull, isSkeleton

end

local distToGotoSkull = 8^2

hook.Add( "EntityTakeDamage", "glee_hadaskullpickup", function( target, dmg )
    if not target.glee_hadaskullpickup then return end
    local theSkull = target.glee_skullpickup
    if not IsValid( theSkull ) then return end

    local dmgPos = dmg:GetDamagePosition()
    if not dmgPos then return end
    if dmgPos:DistToSqr( theSkull:WorldSpaceCenter() ) > distToGotoSkull then return end
    theSkull:TakeDamageInfo( dmg )

end )

function ENT:AttachToRagdollsSkull( ragdoll )
    local hasSkull, ragdollsSkull, isSkeleton = glee_RagdollHasASkull( ragdoll )

    if not hasSkull then return end

    ragdoll.glee_hadaskullpickup = true
    ragdoll.glee_skullpickup = self

    if isSkeleton then
        self.neckHealth = 10

    else
        self.neckHealth = 40

    end

    self:FollowBone( ragdoll, ragdollsSkull )
    self:SetPos( vector_origin )
    self:SetAngles( angle_zero )

    self:UseTriggerBounds( true, self.TriggerBoundsRagdoll )

    return true

end

local vec_zero = Vector( 0, 0, 0 )

function ENT:Decapitate()
    local parent = self:GetParent()
    local _, ragdollsSkull, isSkeleton = glee_RagdollHasASkull( parent )

    local skullsPos = parent:WorldSpaceCenter()

    if ragdollsSkull then
        skullsPos = parent:GetBonePosition( ragdollsSkull )

        parent:ApplyBoneScaleManip( "skulldecapitated", ragdollsSkull, vec_zero )
        self:FollowBone( nil, ragdollsSkull )

    end
    self:SetParent( nil )
    self:UseTriggerBounds( true, self.TriggerBoundsNormal )

    self.nextPickup = CurTime() + 0.75

    self.obviousOrigin = true
    parent.glee_skullpickup = nil
    parent.glee_skulldecapitated = true

    self:EmitSound( "physics/body/body_medium_impact_hard4.wav", 78, 100 )
    self:EmitSound( "garrysmod/balloon_pop_cute.wav", 88, 80 )
    self:EmitSound( "hunters_glee/bones/skullcrush.wav", 76, 100 )

    if not isSkeleton then
        for _ = 1, 10 do
            local blood = EffectData()
            blood:SetOrigin( self:GetPos() )
            blood:SetScale( 4 )
            util.Effect( "BloodImpact", blood )

        end
        -- nothing copies blood color onto ragdolls, so red, like the burst above
        self:StartBleeding( BLOOD_COLOR_RED )

    end

    self:SetPos( skullsPos )

    timer.Simple( 0, function()
        if not IsValid( self ) then return end
        local myObj = self:GetPhysicsObject()
        myObj:ApplyForceCenter( self:GetUp() * 10000 )

    end )

    hook.Run( "glee_ragdollskulldecapitated", parent, self )

end

if not CLIENT then return end

local NULL = NULL

function ENT:Draw()
    local parent = entMeta.GetParent( self )
    if parent and parent ~= NULL and IsValid( parent ) and entMeta.IsRagdoll( parent ) then return end
    entMeta.DrawModel( self )

end
