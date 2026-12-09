
local shopHelpers = GAMEMODE.shopHelpers

local minTimeBetweenResurrections = 20

local function divineInterventionPos( purchaser, spawnUnsafe, radAdd )
    radAdd = radAdd or 0
    local plys = GAMEMODE:returnHuntablePlysIn( player.GetAll() )

    if #plys <= 0 then
        local randomNavArea = GAMEMODE:GetAreaInOccupiedBigGroupOrRandomBigGroup()
        return randomNavArea:GetCenter()

    end

    local randomValidPos = nil
    local chosenResurrectAnchor
    for _ = 1, #plys do
        chosenResurrectAnchor = table.remove( plys, math.random( 1, #plys ) )

        if not spawnUnsafe then
            -- dont spawn them next to someone who they killed or they will kill.
            local isChosen = chosenResurrectAnchor:HasStatusEffect( "divine_chosen" )
            if isChosen or GAMEMODE:HasSlighted( purchaser, chosenResurrectAnchor ) >= 50 or GAMEMODE:HasSlighted( chosenResurrectAnchor, purchaser ) >= 50 then
                continue

            end
        end

        for count = 1, 12 do
            -- search nearby chosen player in increasing radius
            randomValidPos = GAMEMODE:GetNearbyWalkableArea( chosenResurrectAnchor, chosenResurrectAnchor:GetPos(), count + radAdd )

            if randomValidPos then break end

        end
        if randomValidPos then break end

    end

    if randomValidPos and isvector( randomValidPos ) then
        return randomValidPos, chosenResurrectAnchor

    else
        -- find area not underwater
        local randomNavArea = GAMEMODE:GetAreaInOccupiedBigGroupOrRandomBigGroup( true )
        return randomNavArea:GetCenter()

    end

end

if SERVER then
    hook.Add( "PlayerDeath", "glee_storelastdeathtime", function( died )
        died:SetNW2Int( "glee_divineintervetion_lastdietime", math.ceil( CurTime() ) )

    end )
end

local REASON_DEATHCOOLDOWN = "Death cooldown."

local function deathCooldownEnd( purchaser, cooldown )
    return purchaser:GetNW2Int( "glee_divineintervetion_lastdietime", 0 ) + cooldown

end

local healAmountAfterRez = 50
local dmgResistAfterRez = 8

if SERVER then
    GAMEMODE:RegisterStatusEffect( "divineintervention_blessing", -- healing and damage resist after rez
        function( self, owner ) -- setup func
            self:SetPlyRemoveOnDeath( true ) -- its not a persistent effect, remove it on death

            self:Timer( "removeSelf", dmgResistAfterRez, 1, function()
                owner:RemoveStatusEffect( "divineintervention_blessing" )

            end )

            self.reviveHolySound = CreateSound( owner, "music/hl2_song10.mp3" )
            self.reviveHolySound:SetSoundLevel( 70 )
            self.reviveHolySound:PlayEx( 1, math.random( 140, 150 ) )
            self.reviveHolySound:FadeOut( 10 )

            local stopTime = CurTime() + dmgResistAfterRez

            self:Hook( "EntityTakeDamage", function( target, dmgInfo )
                if target ~= owner then return end
                if stopTime < CurTime() then return end

                GAMEMODE:GivePanic( owner, dmgInfo:GetDamage() )
                dmgInfo:ScaleDamage( 0.15 )

            end )

            local healAmount = healAmountAfterRez
            self:Timer( "heal", 1, 0, function()
                if healAmount <= 1 then self:TimerRemove( "heal" ) return end
                if owner:Health() <= 0 then self:TimerRemove( "heal" ) return end -- they died

                if math.random( 0, 100 ) > healAmount then return end

                healAmount = healAmount * 0.75
                owner:AddHealth( healAmount, "glee_divineintervention_blessing" )

                local armor = owner:Armor()
                local newArmor = math.min( armor + healAmount * 0.5, math.max( owner:GetMaxArmor(), armor ) )
                owner:SetArmor( newArmor )

            end )
        end,
        function( self, _owner ) -- teardown func
            if self.reviveHolySound then
                self.reviveHolySound:Stop()

            end
        end
    )
end



local function divineIntervention( purchaser )
    if not SERVER then return end
    if not purchaser.Resurrect then return end

    if purchaser:HasStatusEffect( "infernalintervention_rawendofthedeal" ) then
        purchaser:RemoveStatusEffect( "infernalintervention_rawendofthedeal" ) -- don't you get it? you're divine now!

    end
    local interventionPos, anchor = divineInterventionPos( purchaser )
    if not interventionPos then return end

    local likelyBoxCenter = interventionPos + Vector( 0, 0, 24 )
    if purchaser:HasStatusEffect( "divine_chosen" ) then
        purchaser:glee_divineChosenPreReviveHint( likelyBoxCenter )

    else
        terminator_Extras.DoPFXAtPos( "glee_divineintervention_spawn", likelyBoxCenter )
        sound.Play( "ambient/levels/labs/electric_explosion3.wav", likelyBoxCenter, 82, math.random( 40, 50 ) )
        sound.Play( "ambient/levels/labs/teleport_preblast_suckin1.wav", likelyBoxCenter, 85, 90 )

    end

    local wasValidAnchor = IsValid( anchor )

    GAMEMODE:DelayRoundEndingUntil( CurTime() + 1.15 )

    timer.Simple( 1, function()
        if not IsValid( purchaser ) then return end
        if purchaser:Health() > 0 then return end
        if wasValidAnchor and not IsValid( anchor ) then
            _, anchor = divineInterventionPos( purchaser )

        end
        if purchaser:HasStatusEffect( "divine_chosen" ) and purchaser.glee_divineChosenResurrect then
            purchaser:glee_divineChosenResurrect()
            return

        end

        if IsValid( anchor ) then
            huntersGlee_Announce( { purchaser }, 20, 5, "Respawned next to " .. anchor:Nick() )

        end

        purchaser:EmitSound( "ambient/levels/labs/teleport_winddown1.wav", 75, math.random( 75, 80 ), 0.5, CHAN_STATIC )
        util.Decal( "Scorch", likelyBoxCenter, interventionPos + Vector( 0, 0, -16 ), purchaser )
        purchaser:Resurrect( interventionPos )

        purchaser:GiveStatusEffect( "divineintervention_blessing" )

    end )

    GAMEMODE:CloseShopOnPly( purchaser )

end


-- begin infernal intervention stuff
local shriveledScale = Vector( 0.5, 0.5, 0.5 )
local crumpleForce = Vector( 0, 0, -150000 )

local guiltyShoveDamage = { 25, 45 } -- taken, after the damage weakness doubles it

if SERVER then
    GAMEMODE:RegisterStatusEffect( "infernalintervention_rawendofthedeal",
        function( self, owner ) -- setup func
            -- shove infernal intervention players to kill them with no blame
            -- HookOnce, so self is whoever registered it first, check the shoved player instead
            self:HookOnce( "glee_shover_shove", function( shoved )
                if not shoved:IsPlayer() then return end
                if not shoved:HasStatusEffect( "infernalintervention_rawendofthedeal" ) then return end

                local damage = math.random( 1, 3 )
                if GAMEMODE:PersistentGuiltIsEnabled() then
                    local _, guiltData = GAMEMODE:GetPlysGuiltLevel( shoved )
                    if guiltData.alwaysTakingTheDeal then
                        damage = math.random( guiltyShoveDamage[1], guiltyShoveDamage[2] ) / 2

                    end
                end

                local dmgInfo = DamageInfo()
                dmgInfo:SetDamage( damage )
                dmgInfo:SetAttacker( game.GetWorld() )
                dmgInfo:SetInflictor( game.GetWorld() )
                if shoved:Health() <= damage * 2 then
                    dmgInfo:SetDamageForce( crumpleForce )

                end
                shoved:TakeDamageInfo( dmgInfo )

            end )

            -- damage weakness
            self:HookOnce( "EntityTakeDamage", function( target, dmgInfo )
                if not target:IsPlayer() then return end
                if not target:HasStatusEffect( "infernalintervention_rawendofthedeal" ) then return end

                if dmgInfo:IsDamageType( DMG_BURN ) then -- OH GOD IT BURNS
                    dmgInfo:ScaleDamage( 8 )

                elseif dmgInfo:IsDamageType( DMG_BLAST ) then
                    dmgInfo:ScaleDamage( 4 )

                else
                    dmgInfo:ScaleDamage( 2 )

                end
            end )

            -- reaching full health voids the deal, they have to earn it
            self:HookOnce( "glee_blockaddhealth", function( ply, _amount, reason )
                if reason ~= "glee_ambientregen" then return end
                if not ply:HasStatusEffect( "infernalintervention_rawendofthedeal" ) then return end
                return true

            end )

            function self:ApplyEffects()
                -- shrivel all bones
                local bc = owner:GetBoneCount() or 0
                for i = 0, bc - 1 do
                    owner:ApplyBoneScaleManip( "infernalintervention", i, shriveledScale * math.Rand( 0.5, 1.75 ) )

                end

                -- apply speed mod
                owner:DoSpeedModifier( "infernalintervention", -25 )

                -- deal made, 1 health
                owner:SetHealth( 1 )
                owner.glee_LastSetHealthReason = "glee_infernalintervention_spawn"

                -- bleeding effect on apply, just visual
                local timerName = "glee_devilbleed_" .. owner:GetCreationID()
                local strength = 100
                timer.Create( timerName, 0.05, 200, function()
                    if not IsValid( owner ) then return end
                    if not owner:Alive() then timer.Remove( timerName ) return end
                    if math.random( 0, 100 ) > strength then return end
                    strength = strength * 0.9

                    GAMEMODE:Bleed( owner, strength )

                end )

                -- applying sounds
                owner:EmitSound( "ambient/levels/labs/electric_explosion5.wav", 75, math.random( 70, 80 ) )
                owner:EmitSound( "npc/antlion/digdown1.wav", 75, math.random( 150, 160 ) )

            end

            -- apply effects on spawn
            self:Hook( "glee_EarnedPlayerSpawn", function( spawned )
                if spawned ~= owner then return end

                self:ApplyEffects()

                -- wake up screaming with terror!
                GAMEMODE:GivePanic( owner, 100 )

                -- fix health just in case
                timer.Simple( 0, function() -- juggernaut, etc
                    if not IsValid( owner ) then return end
                    if not owner:Alive() then return end -- this would be unlucky!
                    owner:SetHealth( 1 )
                    owner.glee_LastSetHealthReason = "glee_infernalintervention_spawn_delayed"

                    GAMEMODE:GivePanic( owner, 50 )
                    GAMEMODE:EmulateHistoricHighBPM( owner ) -- spawn with a pounding heart

                    owner:TauntDance( ACT_HL2MP_ZOMBIE_SLUMP_IDLE ) -- start lying down

                    timer.Simple( 0.5, function() -- delay because of high ping players
                        if not IsValid( owner ) then return end
                        if not owner:Alive() then return end
                        owner:BlockAnimEventsFor( -1 ) -- reset TauntDance cooldown, animate NOW!
                        owner:TauntDance( ACT_HL2MP_ZOMBIE_SLUMP_RISE ) -- RISE!

                    end )
                end )
            end )

            if owner:Health() > 0 then
                self:ApplyEffects( owner )

            end

            -- check if player reaches full health to end the deal
            self:Timer( "check_full_health", 1, 0, function()
                if self.fromPermaGuiltLevel then
                    local _, guiltData = GAMEMODE:GetPlysGuiltLevel( owner )
                    if guiltData.alwaysTakingTheDeal then -- they are still evil enough to be infernal
                        if not owner.glee_InfernalDealPermaGuiltHinted then
                            if not owner:Alive() then return end
                            if owner:Health() < owner:GetMaxHealth() + -1 then return end

                            owner.glee_InfernalDealPermaGuiltHinted = true
                            huntersGlee_Notify( { owner }, {
                                text = "INFERNAL CONTRACT STILL BINDING",
                                description = "Too many innocent casualties.\nYour guilt is manifesting.",
                                kind = "bad",
                                time = 15,
                                extraFlashes = 8,
                                flashInterval = 1,

                            } )

                        end
                        return

                    end

                    -- no longer held up by guiltData.alwaysTakingTheDeal
                    owner:RemoveStatusEffect( "infernalintervention_rawendofthedeal" )
                    huntersGlee_Announce( { owner }, 1000, 5, "Your guilt is lifing.\nIt feels... wonderful?" )

                else
                    if not owner:Alive() then return end
                    if owner:Health() < owner:GetMaxHealth() + -1 then return end

                    owner:RemoveStatusEffect( "infernalintervention_rawendofthedeal" )

                    huntersGlee_Notify( { owner }, {
                        text = "INFERNAL CONTRACT VOID",
                        description = "Vitals normalizing.",
                        kind = "good",
                        time = 5,
                    } )

                end
            end )
        end,
        function( _self, owner ) -- teardown func
            owner:DoSpeedModifier( "infernalintervention", nil )

            -- the TauntDance may leave them tilted
            -- decided to leave it as part of the deal
            GAMEMODE:FixAnglesOf( owner )

            owner:RemoveBoneManips( "infernalintervention" )

        end
    )
else
    GAMEMODE:RegisterStatusEffect( "infernalintervention_rawendofthedeal",
        function( self, owner ) -- setup func
            if LocalPlayer() ~= owner then return end

            -- the tilt is part of the deal, the server teardown fixes it
            self:Hook( "glee_blockTauntAngFix", function()
                return true

            end )
        end
    )
end

local function infernalIntervention( purchaser )
    if not SERVER then return end
    if not purchaser.Resurrect then return end

    timer.Simple( 1, function()
        if not purchaser then return end
        if purchaser:Health() > 0 then return end

        purchaser:GiveStatusEffect( "infernalintervention_rawendofthedeal" )

        -- intervention pos, but further from a player, and they can be unsafe.
        local interventionPos = divineInterventionPos( purchaser, true, 10 )

        purchaser:Resurrect( interventionPos )

    end )
end




-- grigori stuff 
local defaultDivisor = 10
local minChosenMinutes = 5 -- 5

-- overcomplicated way to make grigori happen later if rounds are 'interesting' ( people earning lots of score )
-- basically, grigori cannot happen sooner than the default "patience" minChosenMinutes
-- and every score earned / divisor, adds to "patience" 
local glee_scoretochosentimeoffset_divisor = CreateConVar(
    "huntersglee_scoretochosentime_offsetdivisor",
    "-1",
    bit.bor( FCVAR_REPLICATED, FCVAR_ARCHIVE ),
    "-1 = default, if set bigger, grigori can happen sooner, if smaller, happens later",
    0,
    100000

)

local sv_cheats = GetConVar( "sv_cheats" )

local function isCheats()
    return sv_cheats:GetBool()

end

local minute = 60

if SERVER then
    SetGlobal2Int( "glee_chosen_timeoffset", 0 )
    local nextTimeOffsetNetwork = 0

    -- when people earn score, it 'increases patience', meaning grigori happens later if people are earning alot
    hook.Add( "huntersglee_givenscore", "glee_chosentrackscore", function( ply, scoreGivenRaw )
        if GAMEMODE.roundExtraData.grigoriWasPurchased then return end -- end increase if someone's bought grigori
        if ply:Health() <= 0 then return end -- don't increase time if earner is dead

        local scoreGiven = math.abs( scoreGivenRaw )
        local divisor = glee_scoretochosentimeoffset_divisor:GetFloat()
        if divisor <= 0 then
            divisor = defaultDivisor

        end

        local moreTime = scoreGiven / divisor
        moreTime = moreTime / #player.GetAll() -- don't make this blow up on full servers!

        local startTimeOffset = GAMEMODE.roundExtraData.divineChosen_StartTimeOffset or 0
        startTimeOffset = startTimeOffset + moreTime
        GAMEMODE.roundExtraData.divineChosen_StartTimeOffset = startTimeOffset

        if nextTimeOffsetNetwork < CurTime() then -- don't spam network
            nextTimeOffsetNetwork = CurTime() + 1
            SetGlobal2Int( "glee_chosen_timeoffset", startTimeOffset )

        end
    end )
    -- TODO: smarter than just 5m bump
    -- increase patience by 5 minutes when escape heli is called
    hook.Add( "glee_onrescuehelicalled", "glee_increasepatience", function()
        if GAMEMODE.roundExtraData.grigoriWasPurchased then return end
        local startTimeOffset = GAMEMODE.roundExtraData.divineChosen_StartTimeOffset or 0
        startTimeOffset = startTimeOffset + 5 * minute
        GAMEMODE.roundExtraData.divineChosen_StartTimeOffset = startTimeOffset

        SetGlobal2Int( "glee_chosen_timeoffset", startTimeOffset )

    end )
end

local function chosenPatienceEnd()
    if isCheats() then return end

    local addedBySpending = GetGlobal2Int( "glee_chosen_timeoffset", 0 ) / minute
    local minutes = minChosenMinutes + addedBySpending
    -- always purchasable after 30 minutes
    minutes = math.Clamp( minutes, minChosenMinutes, 30 )

    return GetGlobalInt( "huntersglee_round_begin_active" ) + minute * minutes, "Their patience has not yet ended."

end

local function chosenCanPurchase( purchaser )
    if SERVER then
        -- ONLY ONE CHANCE PER ROUND!
        GAMEMODE.roundExtraData.divineChosenSpent = GAMEMODE.roundExtraData.divineChosenSpent or {}
        if GAMEMODE.roundExtraData.divineChosenSpent[purchaser:GetCreationID()] == true then return nil, "You had your chance." end

    end

    if purchaser:HasStatusEffect( "divine_chosen" ) then
        return nil, "You are already divine."

    end

    return true, nil

end

if CLIENT then
    local decree = terminator_Extras.glee_Style( "godlyDecree" )
    local spacingHeight = decree:Settings().fontSizes.orders
    local ordersTop = glee_sizeScaled( nil, 128 )
    local screenMiddleW = ScrW() / 2

    GAMEMODE:RegisterStatusEffect( "divine_chosen",
        function( self, owner ) -- setup func
            if LocalPlayer() ~= owner then return end

            self:Hook( "glee_blockGenericAnnouncements", function()
                return true

            end )
            self:Hook( "glee_cl_hudshoulddraw", function( name )
                if name == "noticeFeed" then return false end

            end )
            self:Hook( "glee_blockDramaticAnnouncements", function( _, priority )
                if priority >= 1000 then return end
                return true

            end )

            self:Hook( "HUDPaint", function()
                local chosenWeap = owner:GetWeapon( "termhunt_divine_chosen" )
                if not ( IsValid( chosenWeap ) or owner:Health() <= 0 ) then return end

                local noPatienceTime = GetGlobal2Int( "divineChosenPatienceEnds", 0 )
                if noPatienceTime == 0 or noPatienceTime == -2147483648 then return end

                local timeTillNoPatience = noPatienceTime - CurTime()
                if timeTillNoPatience > 0 then
                    local Text = "KILL THEM OR LOSE IT ALL"
                    decree:Draw( Text, "orders", screenMiddleW, ordersTop, "text" )

                    local timeTillNoPatienceFormatted = string.FormattedTime( timeTillNoPatience, "%02i:%02i" )
                    local demandRole = "text"

                    Text = "OUR PATIENCE: " .. tostring( timeTillNoPatienceFormatted )

                    if timeTillNoPatience < 30 then
                        if CurTime() % 2 > 1 then
                            demandRole = "urgent"

                        end
                        Text = "KILL THEM: " .. tostring( timeTillNoPatienceFormatted )

                    end
                    decree:Draw( Text, "orders", screenMiddleW, ordersTop + spacingHeight, demandRole )

                else
                    local Text = "YOU HAVE FAILED US."
                    for var = 0, 200 do
                        local drawOffset = var * 0.05
                        decree:Draw( Text, "orders", screenMiddleW, ordersTop + spacingHeight * drawOffset, "doom" )
                        local time = var * 0.08
                        if timeTillNoPatience > -time then return end

                    end
                end
            end )
        end
    )
end
if SERVER then
    local grigoriPanicStrength = 6 -- per second, panic drains 2.5 a second
    local grigoriPanicRadius = 600
    local grigoriIgniteRadius = 75
    local grigoriIgniteDuration = 3

    local function isStillGoing()
        if GAMEMODE:RoundState() ~= GAMEMODE.ROUND_ACTIVE or GAMEMODE:countHuntablePlayers() <= 0 then return false end
        return true

    end

    -- patience system - global timer, start it if we're the first chosen
    local function beginChosenPatience()

        -- increase patience on player deaths (global hook, only create once)
        if not GAMEMODE.roundExtraData.createdThePatienceIncreaseHook then
            GAMEMODE.roundExtraData.createdThePatienceIncreaseHook = true

            hook.Add( "PlayerDeath", "hunterslgee_increasedivinepatience", function( victim, _, _ )
                if victim:HasStatusEffect( "divine_chosen" ) then return end
                if isStillGoing() == false then
                    hook.Remove( "PlayerDeath", "hunterslgee_increasedivinepatience" )

                else
                    if not GAMEMODE.roundExtraData.divinePatienceEnds then
                        hook.Remove( "PlayerDeath", "hunterslgee_increasedivinepatience" )
                        return

                    end
                    GAMEMODE.roundExtraData.divinePatienceEnds = math.max( CurTime() + 60, GAMEMODE.roundExtraData.divinePatienceEnds + 20 )

                end
            end )
        end

        -- hard limit on how long you get to be grigori
        if not timer.Exists( "huntersglee_divinepatiencetimer" ) then
            timer.Create( "huntersglee_divinepatiencetimer", 1, 0, function()
                if isStillGoing() == false then -- round ended
                    timer.Remove( "huntersglee_divinepatiencetimer" )
                    SetGlobal2Int( "divineChosenPatienceEnds", nil )

                    return

                end

                -- still going

                SetGlobal2Int( "divineChosenPatienceEnds", GAMEMODE.roundExtraData.divinePatienceEnds )
                if GAMEMODE.roundExtraData.divinePatienceEnds > CurTime() + -5 then return end -- 5s grace

                GAMEMODE.roundExtraData.divineChosenSpent = GAMEMODE.roundExtraData.divineChosenSpent or {}

                local failedChosen = {}

                for _, potentialChosen in ipairs( player.GetAll() ) do
                    if not potentialChosen:HasStatusEffect( "divine_chosen" ) then continue end

                    GAMEMODE.roundExtraData.divineChosenSpent[potentialChosen:GetCreationID()] = true
                    potentialChosen:RemoveStatusEffect( "divine_chosen" )

                    timer.Simple( 0.1, function()
                        if not IsValid( potentialChosen ) then return end
                        if potentialChosen:Health() <= 1 then return end
                        potentialChosen:SetHealth( 1 )
                        potentialChosen.glee_LastSetHealthReason = "glee_divineintervention_patiencefail"
                        potentialChosen:GiveStatusEffect( "infernalintervention_rawendofthedeal" )

                    end )

                    table.insert( failedChosen, potentialChosen )

                end

                -- every Grigori runs out of patience at once, so they all fail in one notice
                if #failedChosen > 0 then
                    local names = {}
                    for _, failed in ipairs( failedChosen ) do
                        names[#names + 1] = string.upper( failed:Nick() )

                    end

                    local text
                    if #names == 1 then
                        text = names[1] .. " has FAILED their divine task..."

                    else
                        local last = table.remove( names )
                        text = table.concat( names, ", " ) .. " and " .. last .. " have FAILED their divine tasks..."

                    end

                    huntersGlee_Notify( player.GetAll(), {
                        text = text,
                        kind = "alert",
                        time = 18
                    } )

                end

                hook.Run( "huntersglee_grigori_failure", failedChosen )
                timer.Remove( "huntersglee_divinepatiencetimer" )

            end )
        end
    end

    GAMEMODE:RegisterStatusEffect( "divine_chosen",
        function( self, owner ) -- setup func
            local HAS_ARRIVED = GetGlobalBool( "chosenhasarrived", false )
            local PANICEVERYONE

            if not HAS_ARRIVED then
                hook.Run( "huntersglee_grigori_arrival", owner )
                huntersGlee_AnnounceDramatic( player.GetAll(), 500, 15, "The ultimate sacrifice has been made.\nBEWARE OF " .. string.upper( owner:Nick() ) )
                SetGlobalBool( "chosenhasarrived", true )
                GAMEMODE.roundExtraData.grigoriWasPurchased = true
                PANICEVERYONE = true

            elseif not GetGlobalBool( "twochosenshavearrived", false ) then
                SetGlobalBool( "twochosenshavearrived", true )
                hook.Run( "huntersglee_second_grigori_arrival", owner )
                huntersGlee_AnnounceDramatic( player.GetAll(), 500, 8, "Everything is wrong.\nBEWARE OF " .. string.upper( owner:Nick() ) )
                PANICEVERYONE = true

            else
                huntersGlee_AnnounceDramatic( player.GetAll(), 500, 8, "BEWARE OF " .. string.upper( owner:Nick() ) )
                PANICEVERYONE = true

            end
            if PANICEVERYONE then
                for _, ply in ipairs( player.GetAll() ) do
                    if ply:HasStatusEffect( "divine_chosen" ) then continue end

                    GAMEMODE:GivePanic( ply, 100 )

                end
            end

            owner:SetNW2Bool( "glee_ScaryAsATerminator", true )
            table.insert( GAMEMODE.glee_OtherScaryThings, owner )

            -- hits other grigori too, but maintainWeapon drains their panic far faster
            self:Timer( "panicNearby", 1, 0, function()
                if owner:Health() <= 0 then return end
                GAMEMODE:PanicSource( owner:WorldSpaceCenter(), grigoriPanicStrength, grigoriPanicRadius )

            end )

            self:Timer( "igniteNearby", 0.25, 0, function()
                if owner:Health() <= 0 then return end
                local myPos = owner:WorldSpaceCenter()
                for _, ent in ipairs( ents.FindInSphere( myPos, grigoriIgniteRadius ) ) do
                    if not ent:IsPlayer() then continue end
                    if ent:Health() <= 0 then continue end
                    if ent:HasStatusEffect( "divine_chosen" ) then continue end
                    if not terminator_Extras.PosCanSee( myPos, ent:WorldSpaceCenter() ) then continue end -- not through thin walls

                    ent:Ignite( grigoriIgniteDuration )

                end
            end )

            -- weapon maintenance timer
            self:Timer( "maintainWeapon", 0.1, 0, function()
                if owner:Health() <= 0 then return end

                GAMEMODE:GivePanic( owner, -25 )

                local chosenWeap = owner:GetWeapon( "termhunt_divine_chosen" )
                if not IsValid( chosenWeap ) then
                    owner:Give( "termhunt_divine_chosen" )
                    owner:SelectWeapon( "termhunt_divine_chosen" )

                end
            end )

            -- dont play the sv_modelspeaking lines, termhunt_divine_chosen plays its own
            self:HookOnce( "glee_block_modellines", function( ply )
                if ply:HasStatusEffect( "divine_chosen" ) then return true end

            end )

            -- this person is NOT a safe spawn anchor
            self:HookOnce( "huntersglee_blockspawn_nearplayers", function( spawner, _ )
                if spawner:HasStatusEffect( "divine_chosen" ) then return true end

            end )

            -- grigori cannot escape
            self:HookOnce( "glee_blockescape_invehicle", function( escaper, _ )
                if escaper:HasStatusEffect( "divine_chosen" ) then return true end

            end )
            self:HookOnce( "glee_blockboard_trueescape", function( boarder, _ )
                if boarder:HasStatusEffect( "divine_chosen" ) then return true end

            end )

            -- always reset patience for a newly chosen player, even if a previous one already expired it
            GAMEMODE.roundExtraData.divinePatienceEnds = CurTime() + 90
            beginChosenPatience()

            -- pre-resurrect warning
            -- play sparks and broadcast panic
            owner.glee_divineChosenPreReviveHint = function( _self, hintPos )
                if not IsValid( owner ) then return end
                for i = 1, 8 do
                    local offset = VectorRand() * ( i * 2 )
                    local Sparks = EffectData()
                    Sparks:SetOrigin( hintPos + offset )
                    Sparks:SetMagnitude( 2 )
                    Sparks:SetScale( 1 )
                    Sparks:SetRadius( 6 )
                    util.Effect( "Sparks", Sparks )

                end
                GAMEMODE:PanicSource( hintPos, 200, 200 )
                GAMEMODE:PanicSource( hintPos, 50, 400 )

            end

            -- resurrect function stored on self
            self.resurrect = function()
                local area = GAMEMODE:GetAreaInOccupiedBigGroupOrRandomBigGroup()
                local randAreasCenter = area:GetCenter()

                owner:Resurrect( randAreasCenter )

                self.respawnCount = ( self.respawnCount or 0 ) + 1
                owner:SetNW2Int( "glee_divineintervention_respawncount", self.respawnCount )

                timer.Simple( 0.1, function()
                    if not IsValid( owner ) then return end

                    owner:GodEnable()
                    local lightning = ents.Create( "glee_lightning" )
                    lightning:SetOwner( owner )
                    lightning:SetPos( randAreasCenter )
                    lightning:SetPowa( 12 )
                    lightning:Spawn()

                    timer.Simple( 0.5, function()
                        if not IsValid( owner ) then return end
                        owner:GodDisable()

                    end )
                end )
            end

            -- also store on owner for external access (divine intervention check)
            owner.glee_divineChosenResurrect = self.resurrect

            -- resurrect immediately
            self.resurrect()

            -- make all spectators watch the first chosen
            if not GAMEMODE.roundExtraData.divineChosenSnapped then
                GAMEMODE.roundExtraData.divineChosenSnapped = true

                timer.Simple( 0.5, function()
                    if not IsValid( owner ) then return end
                    for _, ply in player.Iterator() do
                        if not IsValid( ply ) then continue end
                        if ply:Health() > 0 then continue end

                        GAMEMODE:SpectateThing( ply, owner )

                    end
                end )
            end

            self:HookOnce( "PlayerDeath", function( died )
                if not died:HasStatusEffect( "divine_chosen" ) then return end

                died.glee_DivineChosenForcedResurrect = CurTime() + 10

            end )

            self:HookOnce( "PlayerDeathThink", function( dead )
                if not dead:HasStatusEffect( "divine_chosen" ) then return end
                if GAMEMODE:RoundState() ~= GAMEMODE.ROUND_ACTIVE then return end

                if not dead.glee_DivineChosenForcedResurrect then return end
                if dead.glee_DivineChosenForcedResurrect > CurTime() then return end

                dead.glee_DivineChosenForcedResurrect = CurTime() + 10 -- dont spam sound
                dead:ConCommand( "termhunt_purchase_raw resurrection" )

            end )
        end,
        function( _self, owner ) -- teardown func
            owner.glee_divineChosenResurrect = nil

            owner:SetNW2Bool( "glee_ScaryAsATerminator", false )
            table.RemoveByValue( GAMEMODE.glee_OtherScaryThings, owner )

            owner:SetNW2Int( "glee_divineintervention_respawncount", 0 )

            local weap = owner:GetWeapon( "termhunt_divine_chosen" )
            SafeRemoveEntity( weap )

            timer.Simple( 0, function()
                for _, ply in ipairs( GAMEMODE:GetAllPlayersWithStatusEffect( "divine_chosen" ) ) do
                    if ply ~= owner then return end -- someone else still has the effect

                end
                SetGlobalBool( "twochosenshavearrived", false )
                SetGlobalBool( "chosenhasarrived", false )

            end )

            -- Note: global hooks/timers are left for other potential chosen players
            -- They clean themselves up when round ends

        end
    )
end




local items = {
    -- heal jooce, and soft reason to get around the map, go places people have died
    ["reclaimer"] = {
        name = "Medical Tissue\nReclaimer",
        desc = "Reclaim flesh. Restore the living, revive the dead.\nGives 300 score for reviving players. Less for healing\nHealing yourself is unweildy and slow.\nExcess health you find, will reload it.",
        shCost = 75,
        markup = 1.5,
        markupPerPurchase = 0.25,
        cooldown = 0.5,
        tags = { "ITEMS", "Essential", "Resurrecting", "Weapon", "Utility" },
        purchaseTimes = {
            GAMEMODE.ROUND_INACTIVE,
            GAMEMODE.ROUND_ACTIVE,
        },
        weight = -100,
        shPurchaseCheck = shopHelpers.aliveCheck,
        svOnPurchaseFunc = function( purchaser )
            -- a first purchase gets the DefaultClip from Give
            shopHelpers.purchaseWeapon( purchaser, {
                class = "glee_tissue_reclaimer",
                confirmSoundWeight = 1,
                ammoType = "GLEE_RECLAMATION_MATERIAL",
                resupplyClips = 1,

            } )
        end,
    },
    -- lets dead people take the initiative
    ["resurrection"] = {
        name = "Divine Intervention",
        desc = "Resurrect yourself.\nEncase your soul in a shell of flesh and bone.\nSpawn next to another Temporarily Bodied soul, with " .. dmgResistAfterRez .. "s of damage resistance.",
        shCost = function( purchaser )
            local cost = 350
            local chosenHasArrived = GetGlobalBool( "chosenhasarrived", false )
            if chosenHasArrived then
                local isChosen = purchaser:HasStatusEffect( "divine_chosen" )
                if isChosen then
                    return 0

                elseif not isChosen then
                    return cost * 1.25

                end
            end
            return cost

        end,
        markup = 1,
        markupPerPurchase = 0.5,
        cooldown = function( purchaser )
            local isChosen = purchaser:HasStatusEffect( "divine_chosen" )
            if isChosen then
                return 0

            else
                return minTimeBetweenResurrections

            end
        end,
        tags = { "DEADGIFTS", "Divine", "Essential", "SelfResurrecting", "Resurrecting", "CloseShopOnPurchase" },
        purchaseTimes = {
            GAMEMODE.ROUND_ACTIVE,
        },
        weight = -201,
        shPurchaseCheck = shopHelpers.deadCheck,
        shCooldownCheck = function( purchaser )
            -- skip if grigori
            if purchaser:HasStatusEffect( "divine_chosen" ) then return end

            return deathCooldownEnd( purchaser, minTimeBetweenResurrections ), REASON_DEATHCOOLDOWN

        end,
        svOnPurchaseFunc = divineIntervention,
        shCanShowInShop = shopHelpers.deadNotEscapedCheck,
    },
    -- for people who just want to BE ALIVE!
    ["resurrectioncrappy"] = {
        name = "Infernal Intervention",
        desc = "Make a deal with the Infernal powers.\nEncase your soul in a weak, shriveled husk.",
        shCost = 100,
        canGoInDebt = true,
        markup = 1,
        markupPerPurchase = 1.5,
        cooldown = 5,
        tags = { "DEADGIFTS", "Infernal", "Essential", "SelfResurrecting", "Resurrecting", "CloseShopOnPurchase" },
        purchaseTimes = {
            GAMEMODE.ROUND_ACTIVE,
        },
        weight = -200,
        shPurchaseCheck = {
            shopHelpers.deadCheck,
            function( purchaser )
                if purchaser:HasStatusEffect( "divine_chosen" ) then return false, "You are not of infernal nature" end
                return true, nil

            end,
        },
        shCooldownCheck = function( purchaser )
            return deathCooldownEnd( purchaser, minTimeBetweenResurrections / 2 ), REASON_DEATHCOOLDOWN

        end,
        svOnPurchaseFunc = infernalIntervention,
        shCanShowInShop = shopHelpers.deadNotEscapedCheck,
    },
    -- END THE ROUND!!!
    ["divinechosen"] = {
        name = "grigori",
        desc = "grigori.",
        shCost = function()
            local cost = 2000
            for _, ply in player.Iterator() do
                if ply:HasStatusEffect( "divine_chosen" ) then
                    cost = cost + 2000

                end
            end
            return cost

        end,
        markup = 1,
        markupPerPurchase = 0,
        cooldown = 0,
        tags = { "DEADGIFTS", "Divine", "CloseShopOnPurchase" },
        purchaseTimes = {
            GAMEMODE.ROUND_ACTIVE,
        },
        weight = 101,
        shPurchaseCheck = {
            shopHelpers.deadCheck,
            chosenCanPurchase,
        },
        shCooldownCheck = chosenPatienceEnd,
        svOnPurchaseFunc = function( purchaser )
            purchaser:GiveStatusEffect( "divine_chosen" )

        end,
        shCanShowInShop = shopHelpers.deadNotEscapedCheck,
    },
}

GAMEMODE:GobbleShopItems( items )