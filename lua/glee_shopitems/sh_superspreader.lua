
-- Superspreader, a bargain that gives you super covid for the whole round
-- the spreading and coughing are the infection system's, see sv_infection.lua, this is when and how often
-- the infected are fair game, killing them never costs guilt, see sv_sanctionedpvpkills.lua

local shopHelpers = GAMEMODE.shopHelpers

local infectionName = "supercovid"
local effectName = "infection_supercovid"
local contaminatedEffectName = "infection_supercovid_contaminated" -- sv_infection.lua gives it to their skulls

if SERVER then
    -- ported from CFC's ttt_round_modifiers super covid
    local incubationTime = 90 -- seconds, coughs get more frequent all the way up to here
    local earlyCoughSkipChance = 70 -- percent, before 75% of incubation most coughs are skipped
    local coughDamagePerProgress = 0.1 -- the worst coughs hurt, more the longer they've had it

    local upward = Vector( 0, 0, 1 )

    -- the very sick get noticed, from the cough before the ones that hurt
    local warnFromSequentialCoughs = 3
    local warnRadius = 350 -- same as body odor's

    local warnTrace = { mask = MASK_BLOCKLOS }
    local function warnOthers( owner, mouthPos )
        local warnRadiusSqr = warnRadius ^ 2
        for _, other in player.Iterator() do
            if other == owner then continue end
            if other:Health() <= 0 then continue end

            local otherPos = other:EyePos()
            if otherPos:DistToSqr( mouthPos ) > warnRadiusSqr then continue end

            warnTrace.start = mouthPos
            warnTrace.endpos = otherPos
            warnTrace.filter = { owner, other }
            if util.TraceLine( warnTrace ).Hit then continue end

            huntersGlee_Notify( { other }, {
                text = "BIOHAZARD DETECTED",
                description = "Origin: " .. owner:Nick() .. ".\nSuggested action: RETREAT",
                kind = "bad",
                time = 5,
            } )
        end
    end

    -- once a life each, when it's about to hurt them, and when it does
    local function warnOwner( effect, owner, hurt )
        if hurt then
            if effect.warnedHurting then return end
            effect.warnedHurting = true

            huntersGlee_Notify( { owner }, {
                text = "RESPIRATORY FAILURE DETECTED",
                description = "Suggested action: None.",
                kind = "bad",
                time = 8,
            } )

        elseif not effect.warnedSick then
            effect.warnedSick = true

            huntersGlee_Notify( { owner }, {
                text = "IRREGULAR COUGHING DETECTED",
                description = "You don't feel so good.",
                kind = "bad",
                time = 5,
            } )
        end
    end

    local function passesInfectCheck( strength )
        return strength >= math.random( 0, incubationTime )

    end

    -- coughing right in someone's face skips the exposure meter
    local faceTrace = {}
    local function coughInTheirFace( owner )
        local reach = GAMEMODE.RegisteredInfections[infectionName].radius / 2
        local mouthPos = owner:EyePos()

        faceTrace.start = mouthPos
        faceTrace.endpos = mouthPos + owner:GetAimVector() * reach
        faceTrace.filter = owner
        local victim = util.TraceLine( faceTrace ).Entity

        if not IsValid( victim ) then return end
        GAMEMODE:Infect( victim, infectionName )

    end

    local function cough( effect, owner )
        effect.progress = effect.progress + 1
        local progress = effect.progress

        if not passesInfectCheck( progress ) then return end
        if progress < incubationTime * 0.75 and math.random( 0, 100 ) <= earlyCoughSkipChance then return end

        local coughs, hurt = GAMEMODE:Cough( owner, infectionName, math.ceil( progress * coughDamagePerProgress ) )
        if not coughs then return end
        if not owner:IsPlayer() then return end

        if coughs > 1 then
            coughInTheirFace( owner )

        end

        if coughs >= warnFromSequentialCoughs then
            warnOthers( owner, owner:EyePos() )
            warnOwner( effect, owner, hurt )

        end
    end

    GAMEMODE:RegisterStatusEffect( effectName,
        function( self, owner ) -- setup func
            self.progress = 0 -- seconds they've had it, read by sv_infection.lua for their skull

            -- only the buyer keeps it through death, everyone else is cured, see GM:Infect
            self:Hook( "PlayerSpawn", function( ply )
                if ply ~= owner then return end
                self.progress = 0
                self.warnedSick = nil
                self.warnedHurting = nil

            end )

            self:Timer( "cough", 1, 0, function()
                timer.Simple( math.Rand( 0, 1 ), function()
                    if not IsValid( owner ) then return end
                    if owner:GetStatusEffect( effectName ) ~= self then return end
                    if owner:Health() <= 0 then return end
                    if GAMEMODE:IsInfectionOnHold( infectionName ) then return end

                    cough( self, owner )

                end )
            end )
        end,
        nil,
        { sanctionedVictim = true }
    )

    -- splats snot wherever the skull splats blood
    GAMEMODE:RegisterStatusEffect( contaminatedEffectName, function( self )
        self:HookOnce( "glee_skullbled", function( skull, hitPos, hitNormal )
            if not skull:HasStatusEffect( contaminatedEffectName ) then return end
            util.Decal( "YellowBlood", hitPos - hitNormal * 4, hitPos + hitNormal * 8, skull )

        end )
    end )

    -- the flies and snot of the infected dead, their skull's progress picks up where they left off
    local function skullTick( skull )
        skull.glee_InfectionProgress = skull.glee_InfectionProgress + 0.5
        local progress = skull.glee_InfectionProgress * 2 -- skulls go off more often than the living

        if not passesInfectCheck( progress ) then return end

        local level = math.Clamp( math.random( 65, 70 ) + progress, 65, 78 )
        skull:EmitSound( "ambient/creatures/flies" .. math.random( 1, 5 ) .. ".wav", level, math.random( 90, 110 ) )

        local skullPos = skull:GetPos()
        for _ = 1, 3 do
            if not passesInfectCheck( progress / 2 ) then continue end

            local decalEnd = skullPos + ( upward * -100 ) + ( VectorRand() * 75 )
            util.Decal( "YellowBlood", skullPos, decalEnd, skull )

        end
    end

    GAMEMODE:RegisterInfection( infectionName, {
        kind = "viral",
        prettyName = "Super Covid",
        statusEffect = effectName,
        cough = { sprayColor = 1, decal = "YellowBlood" }, -- snot
        contaminatedEffect = contaminatedEffectName,
        sourceTick = skullTick,
        waitForRound = true, -- it's bought before the round too
    } )
end

-- what contaminated skulls look like, coated in snot
-- a dripping particle effect is coming, it'll go here too
if CLIENT then
    GAMEMODE:RegisterStatusEffect( contaminatedEffectName, nil, nil, {
        extraModels = {
            {
                model = "models/Gibs/HGIBS.mdl", -- the skull's, see termhunt_skull_pickup
                material = "models/glee/infection/snot_coat",
                color = Color( 205, 210, 140, 235 ), -- alpha under 255, it's see-through
            },
        },
    } )
end

local items = {
    ["superspreader"] = {
        name = "Superspreader",
        desc = "That vial, that was nothing important, nothing bad at all!\nJust head to a wedding, large gatherings of people, nothing happened!" .. GAMEMODE.glee_BargainDescrip,
        shCost = -400,
        markup = 0.25,
        cooldown = math.huge,
        tags = { "MUTATIONS", "Debuff", "Bargain", "RareBargain" },
        purchaseTimes = {
            GAMEMODE.ROUND_INACTIVE,
            GAMEMODE.ROUND_ACTIVE,
        },
        weight = -90,
        shPurchaseCheck = { shopHelpers.aliveCheck, },
        shCanShowInShop = shopHelpers.hasMultiplePeople,
        svOnPurchaseFunc = function( purchaser )
            GAMEMODE:AddItemGuilt( purchaser, 1, "You're patient zero.\nYour guilt grows..." )

            local effect = GAMEMODE:Infect( purchaser, infectionName, true )
            if not effect then return end

            effect:SetPlyRemoveOnDeath( false )

        end,
    },
}

GAMEMODE:GobbleShopItems( items )
