AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "screamer_crate"
DEFINE_BASECLASS( ENT.Base )

ENT.Category    = "Other"
ENT.PrintName   = "Infernal Persecutors"
ENT.Author      = "StrawWagen"
ENT.Purpose     = "Summon infernal skeletons to persecute the living"
ENT.Spawnable    = true
ENT.AdminOnly    = game.IsDedicated()
ENT.Category = "Hunter's Glee"
ENT.Model = "models/hunter/tubes/circle2x2.mdl"

ENT.HullCheckSize = Vector( 20, 20, 10 )
ENT.PosOffset = Vector( 0, 0, 10 )

-- how many npcs, and what they are
ENT.NpcClass = "terminator_nextbot_infernalskeleton"
ENT.LeaderNpcClass = "terminator_nextbot_infernalskeleton_big"
ENT.DoLeaderNpc = true
ENT.MinNpcs = 4
ENT.MaxNpcs = 5

ENT.PersistGuiltAdded = 1
ENT.GuiltReliefPerSlaying = 1.5 -- days off the summoner's guilt, for each godlySlayingRelievesGuilt player the npcs kill

-- configurable distances
ENT.GuiltyCheckRadius = 2500 -- alive players within this decide the cost tier
ENT.CloseRadius = 1500 -- any alive player within this doubles the cost

-- configurable cost tiers
ENT.CostNobody = 350
ENT.CostAllInnocent = 600 -- nobody guilty nearby ( or nobody at all )
ENT.CostMixed = 400 -- both guilty and innocent nearby
ENT.CostAllGuilty = -250 -- only guilty nearby, profitable
ENT.CloseCostMult = 2
ENT.CostMulWhenEscaped = 1

ENT.CanInstantlyProfit = true -- see CostAllGuilty
ENT.CanProfitLater = false

ENT.noPurchaseReason_Touching = "Summon them somewhere... Empty."

ENT.OnlyNetworkToOwner = false

if CLIENT then
    function ENT:DoHudStuff()
        local cost = math.Round( self:GetGivenScore() )

        local scoreString
        if cost <= 0 then
            scoreString = "Cost: " .. cost

        else
            scoreString = "Profit: " .. cost .. " (Nobody here is innocent...)"

        end

        self:DrawPlacingLine( scoreString )

    end

    function ENT:ClientThink()
        if LocalPlayer() ~= self:GetOwner() then
            self:SetNoDraw( true )
            return

        end

        self:SetNoDraw( false )

    end

    function ENT:OwnerlessThink()
        self:SetNoDraw( true )

    end
end

if not SERVER then return end

function ENT:PostInitializeFunc()
    if not GAMEMODE.IsReallyHuntersGlee then SafeRemoveEntity( self ) return end
    self:SetMaterial( "lights/white002" )

end

local IntersectingHull = Vector( 0, 0, 0 )

function ENT:IntersectingEnt()
    local checkPos = self:OffsettedPlacingPos()
    local size = self:GetModelRadius() * 2
    IntersectingHull:SetUnpacked( size, size, size * 0.25 )

    local result = util.TraceHull( {
        start = checkPos,
        endpos = checkPos,
        mins = -IntersectingHull,
        maxs = IntersectingHull,
        ignoreworld = true,
    } )

    if not result.Hit then return end

    return result.Entity

end

function ENT:CalculateCanPlace()
    if self:IntersectingEnt() then return false, self.noPurchaseReason_Touching end

    return BaseClass.CalculateCanPlace( self )

end

-- cheaper the guiltier the crowd, dearer the more innocent, doubled if you drop it on someone
function ENT:UpdateGivenScore()
    local myPos = self:GetPos()

    local closeRadiusSqr = self.CloseRadius ^ 2
    local checkRadiusSqr = self.GuiltyCheckRadius ^ 2

    local anyInnocent = false
    local anyGuilty = false
    local anyClose = false

    for _, ply in ipairs( player.GetAll() ) do
        if not ply:Alive() then continue end

        local distSqr = ply:GetPos():DistToSqr( myPos )

        if distSqr < closeRadiusSqr then
            anyClose = true

        end

        if distSqr > checkRadiusSqr then continue end

        -- guilty players make it cheaper ( green ), innocents make it dearer ( red )
        if GAMEMODE:IsInnocent( ply ) then
            anyInnocent = true
            self:AddBlameReason( ply, -25, "Innocent Nearby" )

        else
            anyGuilty = true
            self:AddBlameReason( ply, 25, "Guilty Nearby" )

        end
    end

    local cost
    if anyGuilty and anyInnocent then
        cost = self.CostMixed

    elseif anyGuilty then
        cost = self.CostAllGuilty

    elseif anyInnocent then
        cost = self.CostAllInnocent -- only innocents

    else
        cost = self.CostNobody

    end

    if anyClose then
        cost = math.abs( cost )
        cost = cost * self.CloseCostMult

    end

    local myOwner = self:GetOwner()

    if myOwner.HasEscaped and myOwner:HasEscaped() then
        cost = cost * self.CostMulWhenEscaped

    end

    self:SetGivenScore( -cost )

end

function ENT:SpawnANpc( aroundPos, isLeader, summoner )
    local class = isLeader and self.LeaderNpcClass or self.NpcClass
    local npc = ents.Create( class )
    if not IsValid( npc ) then return end

    if IsValid( summoner ) then
        npc.glee_Summoner = summoner
        npc.glee_SummonerGuiltRelief = self.GuiltReliefPerSlaying

    end

    local modelRad = self:GetModelRadius()

    local offset = VectorRand()
    offset.z = 0
    offset:Normalize()
    offset = offset * math.random( modelRad / 4, modelRad )
    local spawnPos = aroundPos + offset + Vector( 0, 0, 10 )

    util.Decal( "Scorch", spawnPos, spawnPos + Vector( 0, 0, -50 ) )

    npc:SetPos( spawnPos )
    npc:SetAngles( Angle( 0, math.random( -180, 180 ), 0 ) )
    npc:Spawn()

    GAMEMODE:RegisterAsSpawnedHunter( npc )

    terminator_Extras.DoPFXFromEnt( "glee_ghostly_ectoplasm", npc )

    return npc

end

PrecacheParticleSystem( "fire_medium_02" )
PrecacheParticleSystem( "fire_large_01" )

ENT.WarningEffect = "fire_medium_02"
ENT.SpawningEffect = "fire_large_01"

function ENT:BumpNearbyEnts()
    local nearbyEnts = ents.FindInSphere( self:GetPos(), self:GetModelRadius() * 2 )
    for _, ent in ipairs( nearbyEnts ) do
        terminator_Extras.SmartSleepWakeEntity( ent )
        local entsObj = ent:GetPhysicsObject()
        if not IsValid( entsObj ) then continue end

        entsObj:ApplyForceCenter( VectorRand() * entsObj:GetMass() )
    end
end

function ENT:Place()
    local myPos = self:GetPos()

    -- charge the ( negative ) cost
    local cost = self:GetGivenScore()
    if self.player and self.player.GivePlayerScore and cost then
        self.player:GivePlayerScore( cost )
        GAMEMODE:sendPurchaseConfirm( self.player, cost, self.itemIdentifier )

    end

    GAMEMODE:AddMischievousness( self.player, 10, "summoned infernal hecklers" )
    local guiltyPlacement = self.PersistGuiltAdded and self.PersistGuiltAdded > 0 and not GAMEMODE:PartialClassIsInSpawnPool( "terminator_nextbot_infernalskeleton_big" )
    if guiltyPlacement then
        GAMEMODE:AddItemGuilt( self.player, self.PersistGuiltAdded, "Your guilt grows..." )

    end

    local summoner = self.player -- detaching forgets them
    self:DetachFromOwner()

    -- the fire's burst relieves guilt like the skeletons do, see ENT:Touch
    if IsValid( summoner ) then
        self.glee_Summoner = summoner
        self.glee_SummonerGuiltRelief = self.GuiltReliefPerSlaying

    end

    local baseDelay = 2
    local betweenSpawnsDelay = 0.15

    terminator_Extras.DoPFXFromEnt( self.WarningEffect, self )

    self.fleshBurnSound = CreateSound( self, "player/general/flesh_burn.wav" )
    self.fleshBurnSound:PlayEx( 1, 100 )
    self.fleshBurnSound:ChangePitch( 200, baseDelay * 0.95 )

    self.IsFlaming = true
    self:SetTrigger( true )
    self:UseTriggerBounds( true, 25 )

    self:BumpNearbyEnts()

    timer.Simple( baseDelay, function()
        if not IsValid( self ) then return end
        terminator_Extras.DoPFXFromEnt( self.SpawningEffect, self )

        self:EmitSound( "ambient/fire/gascan_ignite1.wav", 90, 75 )

        local snd = CreateSound( self, "npc/stalker/laser_burn.wav" )
        snd:PlayEx( 0.5, 200 )
        snd:ChangePitch( 90, 1 )
        snd:ChangeVolume( 1, 1 )
        self.fleshBurnSound:ChangePitch( 50, 0.5 )

        self:BumpNearbyEnts()

    end )

    local count = math.random( self.MinNpcs, self.MaxNpcs )
    for i = 1, count do
        local isLeader = self.DoLeaderNpc and i == 1
        timer.Simple( baseDelay + ( i - 1 ) * betweenSpawnsDelay, function()
            if not IsValid( self ) then return end
            self:SpawnANpc( myPos, isLeader, summoner )

            self:BumpNearbyEnts()

        end )
    end

    timer.Simple( baseDelay + count * betweenSpawnsDelay + 3, function()
        if not IsValid( self ) then return end
        sound.Play( "ambient/fire/mtov_flame2.wav", self:GetPos(), 76, 80 )
        SafeRemoveEntity( self )

    end )
end

ENT.DealBurstDamage = 5

-- burns the damned harder, once each
-- dealt by this ent, so a kill reaches the summoner's guilt relief
function ENT:BurstOnDealHolder( touched )
    if not touched:IsPlayer() then return end
    if not touched:HasStatusEffect( "infernalintervention_rawendofthedeal" ) then return end

    self.burstedPlys = self.burstedPlys or {}
    if self.burstedPlys[touched] then return end
    self.burstedPlys[touched] = true

    local dmg = DamageInfo()
    dmg:SetDamage( self.DealBurstDamage )
    dmg:SetDamageType( DMG_BURN )
    dmg:SetAttacker( self )
    dmg:SetInflictor( self )
    dmg:SetDamagePosition( touched:WorldSpaceCenter() )
    touched:TakeDamageInfo( dmg )

end

function ENT:Touch( touched )
    self:BurstOnDealHolder( touched )
    touched:Ignite( 5 )

end
