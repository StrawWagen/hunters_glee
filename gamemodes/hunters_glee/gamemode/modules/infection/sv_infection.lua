
-- Diseases that spread between players, see sh_superspreader.lua for one
--   GAMEMODE:RegisterInfection( "supercovid", { prettyName = "Super Covid", statusEffect = "infection_supercovid" } )
--   GAMEMODE:Infect( ply, "supercovid" )
--
-- Hanging around a source fills an exposure meter, it drains again once you walk away
--   viral, a full meter infects you, then you're a source too, and so is the skull you drop
--     its status effect does the symptoms
--   environmental, the meter is the illness, it only comes from things like coal, see glee_christmas_coal
--     its symptoms field does the symptoms
-- Players only for now, CanCatchInfection is the one place that says so
-- Coughing is shared, see sv_coughing.lua

local GM = GAMEMODE or GM

local spreadInterval = 1

-- masks keep it out
-- counter-strike models have no face flexes, masked or not, so it's a list
-- add your own, paths have to be lowercase
GM.MaskedModels = {
    ["models/player/combine_soldier.mdl"] = true,
    ["models/player/combine_soldier_prisonguard.mdl"] = true,
    ["models/player/combine_super_soldier.mdl"] = true,
    ["models/player/police.mdl"] = true,
    ["models/player/police_fem.mdl"] = true,
    ["models/player/gasmask.mdl"] = true,
    ["models/player/riot.mdl"] = true,
    ["models/player/swat.mdl"] = true,
    ["models/player/urban.mdl"] = true,
}


-- Registering ------------------------------------------------------------------

local infectionDefaults = {
    kind = "viral", -- or "environmental"
    -- prettyName, required, the killfeed names it as the attacker
    -- statusEffect, required for viral, what infecting someone gives them
    radius = 200, -- sources reach this far, through line of sight only
    secondsToCatch = { 8, 12 }, -- how fast the meter fills right up against a source, much slower out near radius
    fadePerSecond = 0.05, -- a full meter drains in 20s
    cough = { sprayColor = 0, decal = "Blood" }, -- what comes up, sprayColor is bloodspray's, 0 red, 1 yellow
    contaminatedEffect = nil, -- status effect given to sources, eg skulls, register it on the client too to change how they look
    sourceTick = nil, -- fn( source ), about once a second on each source that isn't a player, eg the flies on skulls
    symptoms = nil, -- environmental only, fn( ent, exposure ), about once a second while they've any exposure
    waitForRound = false, -- true and it's on hold until the round starts, see GM:IsInfectionOnHold
}

GM.RegisteredInfections = GM.RegisteredInfections or {}

--[[---------------------------------------------------------
    GM:RegisterInfection
    @desc Adds an infection, or replaces one with the same name.
    @param name: What GM:Infect and the rest call it.
    @param data: Table of fields, see infectionDefaults.
    @return: None
--]]---------------------------------------------------------
function GM:RegisterInfection( name, data )
    local infection = table.Copy( infectionDefaults )
    for key, value in pairs( data ) do
        infection[key] = value

    end

    self.RegisteredInfections[name] = infection

end

--[[---------------------------------------------------------
    GM:IsInfectionOnHold
    @desc Is it waiting for the round to start? On hold it doesn't spread or cause symptoms.
        Status effects that worsen over time should check this too.
    @param name: The infection's name.
    @return: bool
--]]---------------------------------------------------------
function GM:IsInfectionOnHold( name )
    if not self.RegisteredInfections[name].waitForRound then return false end
    return self:RoundState() ~= self.ROUND_ACTIVE

end


-- Catching it ------------------------------------------------------------------

--[[---------------------------------------------------------
    GM:CanCatchInfection
    @desc Could this entity catch the infection right now? Answer through glee_caninfect, false blocks it.
    @param ent: Who'd catch it.
    @param name: The infection's name.
    @return: bool
--]]---------------------------------------------------------
function GM:CanCatchInfection( ent, name )
    if not IsValid( ent ) or not ent:IsPlayer() then return false end
    if ent:Health() <= 0 then return false end
    if self.MaskedModels[string.lower( ent:GetModel() )] then return false end

    local infection = self.RegisteredInfections[name]
    if infection.kind == "viral" and ent:HasStatusEffect( infection.statusEffect ) then return false end

    if hook.Run( "glee_caninfect", ent, name ) == false then return false end

    return true

end

GM.InfectionExposures = GM.InfectionExposures or {} -- on GM so autorefresh keeps it
local exposures = GM.InfectionExposures -- [ent] = { [name] = 0 to 1 }

--[[---------------------------------------------------------
    GM:GetInfectionExposure
    @desc How full their exposure meter is, for an environmental infection that's how sick they are.
    @param ent: Who to check.
    @param name: The infection's name.
    @return: 0 to 1
--]]---------------------------------------------------------
function GM:GetInfectionExposure( ent, name )
    local entsExposures = exposures[ent]
    return entsExposures and entsExposures[name] or 0

end

--[[---------------------------------------------------------
    GM:Infect
    @desc Gives a viral infection's status effect. Death cures it.
    @param ent: Who to infect.
    @param name: The infection's name.
    @param ignoreMasks: true to infect them even if they couldn't catch it, eg they bought it.
    @return: The infection's status effect, theirs already if they had it, nil if they didn't catch it.
--]]---------------------------------------------------------
function GM:Infect( ent, name, ignoreMasks )
    local infection = self.RegisteredInfections[name]

    local existing = ent:GetStatusEffect( infection.statusEffect )
    if existing then return existing end

    if not ignoreMasks and not self:CanCatchInfection( ent, name ) then return end

    local effect = ent:GiveStatusEffect( infection.statusEffect )
    if not effect then return end

    effect:SetPlyRemoveOnDeath( true )

    local entsExposures = exposures[ent]
    if entsExposures then
        entsExposures[name] = nil

    end

    return effect

end


-- Dying to it ------------------------------------------------------------------

GM.InfectionAttackers = GM.InfectionAttackers or {} -- on GM so autorefresh doesn't orphan them
local attackers = GM.InfectionAttackers -- [name] = glee_infection_attacker, kept outside the registry so re-registering doesn't orphan one

--[[---------------------------------------------------------
    GM:GetInfectionAttacker
    @desc The invisible entity disease damage comes from, made on demand. The killfeed names it after the infection.
    @param name: The infection's name.
    @return: Entity
--]]---------------------------------------------------------
function GM:GetInfectionAttacker( name )
    local attacker = attackers[name]
    if IsValid( attacker ) then return attacker end

    attacker = ents.Create( "glee_infection_attacker" )
    attacker:Spawn()
    attacker:SetNWString( "glee_PrettyName", self.RegisteredInfections[name].prettyName )

    attackers[name] = attacker
    return attacker

end

--[[---------------------------------------------------------
    GM:DealInfectionDamage
    @desc Hurts someone with the infection itself. Dying to it isn't a suicide, and nobody gets the kill or the guilt.
    @param ent: Who to hurt.
    @param name: The infection's name.
    @param amount: How much damage.
    @return: None
--]]---------------------------------------------------------
function GM:DealInfectionDamage( ent, name, amount )
    local attacker = self:GetInfectionAttacker( name )

    local dmg = DamageInfo()
    dmg:SetAttacker( attacker )
    dmg:SetInflictor( attacker )
    dmg:SetDamage( amount )
    dmg:SetDamageType( DMG_GENERIC )
    dmg:SetDamagePosition( ent:WorldSpaceCenter() )

    ent:TakeDamageInfo( dmg )

end


-- Sources ------------------------------------------------------------------------
-- things that give it off, besides the viral living

GM.InfectionSources = GM.InfectionSources or {} -- on GM so autorefresh keeps them, nothing re-adds coal or skulls
local sources = GM.InfectionSources -- [ent] = name, removed ents get pruned by the spread tick

--[[---------------------------------------------------------
    GM:AddInfectionSource
    @desc Makes something give off an infection, until it's removed.
    @param ent: What gives it off.
    @param name: The infection's name.
    @return: None
--]]---------------------------------------------------------
function GM:AddInfectionSource( ent, name )
    sources[ent] = name

    -- never the living, seeing who's infected would spoil it
    local contaminatedEffect = self.RegisteredInfections[name].contaminatedEffect
    if contaminatedEffect then
        ent:GiveStatusEffect( contaminatedEffect )

    end
end

-- the viral dead drop infected skulls, whoever killed them
-- they spread it like the living, and you have to +use them, see termhunt_skull_pickup
hook.Add( "glee_playerdroppedskull", "glee_infectedskulls", function( died, skull )
    for name, infection in pairs( GAMEMODE.RegisteredInfections ) do
        if infection.kind ~= "viral" then continue end

        local effect = died:GetStatusEffect( infection.statusEffect )
        if not effect then continue end

        skull.glee_Infection = name
        skull.glee_InfectionProgress = effect.progress or 0 -- effects that worsen over time keep it in .progress
        GAMEMODE:AddInfectionSource( skull, name )
        return

    end
end )

hook.Add( "glee_plypickedupskull", "glee_infectedskulls", function( ply, skull )
    local name = skull.glee_Infection
    if not name then return end

    local statusEffect = GAMEMODE.RegisteredInfections[name].statusEffect
    if ply:HasStatusEffect( statusEffect ) then return end
    if not GAMEMODE:Infect( ply, name, true ) then return end -- masks don't help, they touched it

    huntersGlee_Notify( { ply }, {
        text = "INFECTION DETECTED",
        description = "Source: Collected remains",
        kind = "alert",
        time = 10,
    } )
end )


-- Spreading --------------------------------------------------------------------

local losTrace = { mask = MASK_SOLID }

local function addExposure( ent, name, infection, amount )
    local entsExposures = exposures[ent]
    if not entsExposures then
        entsExposures = {}
        exposures[ent] = entsExposures

    end

    local exposure = math.min( ( entsExposures[name] or 0 ) + amount, 1 )
    entsExposures[name] = exposure

    if infection.kind == "viral" and exposure >= 1 then
        GAMEMODE:Infect( ent, name )

    end
end

-- exposedNow is [ent] = { [name] = true }, so the meters that got topped up this tick don't drain
local function exposeAround( source, sourcePos, name, infection, exposedNow )
    local radius = infection.radius
    local radiusSqr = radius ^ 2

    -- only players can catch it for now, see GM:CanCatchInfection
    for _, ply in player.Iterator() do
        if ply == source then continue end

        local targetPos = ply:EyePos()
        local distSqr = sourcePos:DistToSqr( targetPos )
        if distSqr > radiusSqr then continue end
        if not GAMEMODE:CanCatchInfection( ply, name ) then continue end

        losTrace.start = sourcePos
        losTrace.endpos = targetPos
        losTrace.filter = { source, ply }
        if util.TraceLine( losTrace ).Hit then continue end

        local closeness = 1 - math.sqrt( distSqr ) / radius
        local secondsToCatch = math.Rand( infection.secondsToCatch[1], infection.secondsToCatch[2] )
        addExposure( ply, name, infection, ( closeness ^ 2 ) * spreadInterval / secondsToCatch )

        local plysExposedNow = exposedNow[ply] or {}
        plysExposedNow[name] = true
        exposedNow[ply] = plysExposedNow

    end
end

-- warns anyone who could walk up and grab an infected skull
-- not just who it's exposing, picking one up gets past masks, see glee_plypickedupskull
-- no name, it's found out by the coughing
local skullWarnTime = 5

local function warnNearSkull( skull, infection )
    local skullPos = skull:WorldSpaceCenter()
    local radiusSqr = infection.radius ^ 2

    for _, ply in player.Iterator() do
        if ply:Health() <= 0 then continue end
        if ply:HasStatusEffect( infection.statusEffect ) then continue end

        local plyPos = ply:EyePos()
        if skullPos:DistToSqr( plyPos ) > radiusSqr then continue end

        losTrace.start = skullPos
        losTrace.endpos = plyPos
        losTrace.filter = { skull, ply }
        if util.TraceLine( losTrace ).Hit then continue end

        -- todo: this should be handled per-infection
        -- not all infections will have skull interactions, be biohazards, etc
        huntersGlee_Notify( { ply }, {
            text = "BIOHAZARD DETECTED",
            description = "Source: Contaiminated remains",
            kind = "bad",
            time = skullWarnTime,
        } )
    end
end

-- spread out over the tick, so a pile of sources or the sick don't all go off at once
local function soonAfter( ent, func, ... )
    local args = { ... }
    timer.Simple( math.Rand( 0, spreadInterval ), function()
        if not IsValid( ent ) then return end
        func( ent, unpack( args ) )

    end )
end

local function spreadFromTheLiving( name, infection, exposedNow )
    for _, ply in player.Iterator() do
        if ply:Health() <= 0 then continue end
        if not ply:HasStatusEffect( infection.statusEffect ) then continue end

        exposeAround( ply, ply:EyePos(), name, infection, exposedNow )

    end
end

local function spreadFromSources( exposedNow )
    for source, name in pairs( sources ) do
        if not IsValid( source ) then
            sources[source] = nil
            continue

        end

        if GAMEMODE:IsInfectionOnHold( name ) then continue end

        local infection = GAMEMODE.RegisteredInfections[name]
        exposeAround( source, source:WorldSpaceCenter(), name, infection, exposedNow )

        if source.glee_Infection then
            warnNearSkull( source, infection )

        end

        if infection.sourceTick then
            soonAfter( source, infection.sourceTick )

        end
    end
end

local function environmentalSymptoms()
    for ent, entsExposures in pairs( exposures ) do
        if not IsValid( ent ) or ent:Health() <= 0 then continue end

        for name in pairs( entsExposures ) do
            local symptoms = GAMEMODE.RegisteredInfections[name].symptoms
            if not symptoms then continue end
            if GAMEMODE:IsInfectionOnHold( name ) then continue end

            soonAfter( ent, function()
                if ent:Health() <= 0 then return end
                symptoms( ent, GAMEMODE:GetInfectionExposure( ent, name ) )

            end )
        end
    end
end

local function drainUnexposed( exposedNow )
    for ent, entsExposures in pairs( exposures ) do
        if not IsValid( ent ) then
            exposures[ent] = nil
            continue

        end

        local entsExposedNow = exposedNow[ent]
        for name, exposure in pairs( entsExposures ) do
            if entsExposedNow and entsExposedNow[name] then continue end

            local infection = GAMEMODE.RegisteredInfections[name]
            exposure = exposure - infection.fadePerSecond * spreadInterval
            entsExposures[name] = exposure > 0 and exposure or nil

        end
    end
end

timer.Create( "glee_infection_spread", spreadInterval, 0, function()
    local exposedNow = {}

    for name, infection in pairs( GAMEMODE.RegisteredInfections ) do
        if infection.kind == "viral" and not GAMEMODE:IsInfectionOnHold( name ) then
            spreadFromTheLiving( name, infection, exposedNow )

        end
    end
    spreadFromSources( exposedNow )

    drainUnexposed( exposedNow )
    environmentalSymptoms()

end )

hook.Add( "glee_post_cleanupmap", "glee_infection_cleanup", function()
    table.Empty( exposures )
    table.Empty( sources )

end )

-- a fresh life has fresh lungs
hook.Add( "PlayerSpawn", "glee_infection_reset", function( ply )
    exposures[ply] = nil

end )
