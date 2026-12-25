
terminator_Extras = terminator_Extras or {}

local TYPE_FROMENT = 1
local TYPE_ATPOS = 2
local TYPE_EFFECT = 3
local TYPE_STOPFROMENT = 4

if SERVER then
    util.AddNetworkString( "glee_peffect_play" )
    AddCSLuaFile()

end


-- only precache particles on load if gamemode is glee

local precached
local function doPrecache()
    precached = true
    game.AddParticles( "particles/glee/glee_ghostly_ectoplasm.pcf" )
    PrecacheParticleSystem( "glee_ghostly_ectoplasm" )

    game.AddParticles( "particles/glee/glee_ghostly_ectoplasm_subtle.pcf" )
    PrecacheParticleSystem( "glee_ghostly_ectoplasm_subtle" )

    game.AddParticles( "particles/glee/glee_gland_explosion_big.pcf" )
    PrecacheParticleSystem( "glee_gland_explosion_big" )

    game.AddParticles( "particles/glee/glee_gland_explosion_small.pcf" )
    PrecacheParticleSystem( "glee_gland_explosion_small" )

    game.AddParticles( "particles/glee/glee_divineintervention_spawn.pcf" )
    PrecacheParticleSystem( "glee_divineintervention_spawn" )

    game.AddParticles( "particles/glee/glee_taucannon_explosion.pcf" )
    PrecacheParticleSystem( "glee_taucannon_explosion" )

    game.AddParticles( "particles/glee/glee_atm_burrow.pcf" )
    PrecacheParticleSystem( "glee_atm_burrow_pebbles" )
    PrecacheParticleSystem( "glee_atm_burrow_breach" )

    game.AddParticles( "particles/glee/glee_ghostly_blessing_world.pcf" ) -- healing orbs follow bones in this one
    PrecacheParticleSystem( "glee_ghostly_blessing_world" )
    game.AddParticles( "particles/glee/glee_ghostly_blessing_firstperson.pcf" )
    PrecacheParticleSystem( "glee_ghostly_blessing_firstperson" )

    game.AddParticles( "particles/glee/glee_infernal_skeleton_death.pcf" )
    PrecacheParticleSystem( "glee_infernal_skeleton_death" )
    game.AddParticles( "particles/glee/glee_infernal_skeleton_death_ambler.pcf" )
    PrecacheParticleSystem( "glee_infernal_skeleton_death_ambler" )
    game.AddParticles( "particles/glee/glee_infernal_skeleton_skull.pcf" )
    PrecacheParticleSystem( "glee_infernal_skeleton_skull" )
    game.AddParticles( "particles/glee/glee_infernal_skeleton_boss_death.pcf" )
    PrecacheParticleSystem( "glee_infernal_skeleton_boss_death" )
    PrecacheParticleSystem( "glee_infernal_skeleton_boss_explosion" )

end
if engine.ActiveGamemode() == "hunters_glee" then
    doPrecache()

end

if SERVER then
    --[[---------------------------------------------------------
        terminator_Extras.DoPFXAtPos
        @desc Plays a particle effect at a position, for every client that can see it.
        @param effString: The particle system's name.
        @param pos: Where to play it.
        @param lifetime: Optional, seconds until it stops. Looping effects, like the engine's fires, burn until the map changes without it.
    ---------------------------------------------------------]]
    function terminator_Extras.DoPFXAtPos( effString, pos, lifetime )
        if not precached then doPrecache() end
        timer.Simple( 0, function()
            local recipFilter = RecipientFilter()
            recipFilter:AddPAS( pos )
            net.Start( "glee_peffect_play" )
                net.WriteUInt( TYPE_ATPOS, 4 )
                net.WriteString( effString )
                net.WriteVector( pos )
                net.WriteFloat( lifetime or 0 )
            net.Send( recipFilter )

        end )
    end
    function terminator_Extras.DoPFXFromEnt( effString, ent )
        if not precached then doPrecache() end
        timer.Simple( 0, function()
            if not IsValid( ent ) then return end
            local recipFilter = RecipientFilter()
            recipFilter:AddPAS( ent:WorldSpaceCenter() )
            net.Start( "glee_peffect_play" )
                net.WriteUInt( TYPE_FROMENT, 4 )
                net.WriteString( effString )
                net.WriteEntity( ent )
            net.Send( recipFilter )

        end )
    end

    -- server sent util.Effects go out as temp entities, dropped past the per tick cap or on packet loss
    -- this plays one on every client over a reliable net message instead, ONLY use this for moments that can't be missed
    -- optional data keys are named after the CEffectData setters, eg { magnitude = 2 }
    -- TODO: only origin and magnitude are sent, effects reading normal, angles, entity, scale, radius, etc get defaults
    local reliableEffectDefaults = {
        magnitude = 0, -- matches a fresh EffectData()
    }
    function terminator_Extras.DoReliableEffect( effName, origin, data )
        if not precached then doPrecache() end
        data = data or reliableEffectDefaults
        net.Start( "glee_peffect_play" )
            net.WriteUInt( TYPE_EFFECT, 4 )
            net.WriteString( effName )
            net.WriteVector( origin )
            net.WriteFloat( data.magnitude or reliableEffectDefaults.magnitude )
        net.Broadcast()

    end

    --[[---------------------------------------------------------
        terminator_Extras.StopPFXFromEnt
        @desc Stops one named particle effect on an entity, for every client that can see it.
            Ordered with DoPFXFromEnt, so stop then play lets the new effect take over.
        @param effString: The particle system's name.
        @param ent: The entity it was playing on.
    ---------------------------------------------------------]]
    function terminator_Extras.StopPFXFromEnt( effString, ent )
        timer.Simple( 0, function()
            if not IsValid( ent ) then return end
            local recipFilter = RecipientFilter()
            recipFilter:AddPAS( ent:WorldSpaceCenter() )
            net.Start( "glee_peffect_play" )
                net.WriteUInt( TYPE_STOPFROMENT, 4 )
                net.WriteString( effString )
                net.WriteEntity( ent )
            net.Send( recipFilter )

        end )
    end
else
    --[[---------------------------------------------------------
        terminator_Extras.PlayPFXOnEnt
        @desc Plays a particle effect on an entity, right now, on this client only.
            Call it from the entity's client Initialize to start an effect the moment it appears,
            DoPFXFromEnt's net message can arrive before a just-spawned entity does.
        @param effString: The particle system's name.
        @param ent: The entity it follows.
    ---------------------------------------------------------]]
    function terminator_Extras.PlayPFXOnEnt( effString, ent )
        if not precached then doPrecache() end
        ent:CreateParticleEffect( effString, 0 )

    end

    --[[---------------------------------------------------------
        terminator_Extras.StopPFXOnEnt
        @desc Stops one named particle effect on an entity, right now, on this client only.
            Other effects on the entity keep playing.
        @param effString: The particle system's name, same as given to PlayPFXOnEnt.
        @param ent: The entity it was playing on.
    ---------------------------------------------------------]]
    function terminator_Extras.StopPFXOnEnt( effString, ent )
        ent:StopParticlesNamed( effString )

    end

    net.Receive( "glee_peffect_play", function()
        if not precached then doPrecache() end
        local readType = net.ReadUInt( 4 )
        if readType == TYPE_FROMENT then
            local effString = net.ReadString()
            local ent = net.ReadEntity()
            if not IsValid( ent ) then return end

            terminator_Extras.PlayPFXOnEnt( effString, ent )

        elseif readType == TYPE_STOPFROMENT then
            local effString = net.ReadString()
            local ent = net.ReadEntity()
            if not IsValid( ent ) then return end

            terminator_Extras.StopPFXOnEnt( effString, ent )

        elseif readType == TYPE_ATPOS then
            local effString = net.ReadString()
            local pos = net.ReadVector()

            local lifetime = net.ReadFloat()

            if lifetime <= 0 then
                ParticleEffect( effString, pos, Angle( 0, 0, 0 ) )
                return

            end

            local pfx = CreateParticleSystemNoEntity( effString, pos )
            timer.Simple( lifetime, function()
                if not IsValid( pfx ) then return end
                pfx:StopEmission()

            end )

        elseif readType == TYPE_EFFECT then
            local effName = net.ReadString()
            local fx = EffectData()
            fx:SetOrigin( net.ReadVector() )
            fx:SetMagnitude( net.ReadFloat() )
            util.Effect( effName, fx )

        end
    end )
end
