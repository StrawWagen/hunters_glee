terminator_Extras = terminator_Extras or {}

-- what the strider takes from others, and what it's owed for it
-- how it takes damage, its spite and its rage are the combine heavies', the gunship's too, see lua/brutalcombine/core/
-- health scales with who's online, and a cap and a floor on damage mean a team with heavy explosives can't burst it down
-- bullets do nothing to it, not even make it angry
-- every other hit banks spite, taken or not, players earn grudges, hurt and furious enough it rages at whoever's hurt it most
-- an npc that hurts it is fought, even one the combine don't hate, see sv_striderenemies.lua
--
-- hunt.TakeDamage( ent, dmg ) is its OnTakeDamage
local hunt = terminator_Extras.glee_StriderHunt or {}
terminator_Extras.glee_StriderHunt = hunt
local combine = terminator_Extras.BrutalCombine
local strider = terminator_Extras.glee_Strider

local cfg = terminator_Extras.glee_StriderCfg
local healthCfg = cfg.Health
-- what isn't in these is the combine heavies' defaults, see combine.DamageCfg and combine.SpiteCfg
local damageCfg = combine.DamageCfg( cfg.Damage )
local spiteCfg = combine.SpiteCfg( cfg.Spite )

--[[------------------------------------
    Spite and rage
--------------------------------------]]

-- see combine.ManageRage
hunt.Rage = {
    cfg = spiteCfg,
    EyePos = function( ent ) return hunt.EyePos( ent ) end,
    -- lining up the cannon, switching would lose its sighting, and call the shot off
    Committed = function( state ) return state.cannon and state.cannon.target end,
}

--[[------------------------------------
    How hard it goes
    how angry and hurt it is, for how fast it lets itself move, see the brain's Momentum
--------------------------------------]]

--[[---
    hunt.Urgency
    @desc How far it lets its momentum build, 0 to 1, see strider.SetUrgency. Raging it goes all out, otherwise as angry or as hurt as it is.
    @param ent Entity
    @param state table, its fight state
    @return number
---]]
function hunt.Urgency( ent, state )
    if state.raging then return 1 end
    local hurt = 1 - ent:Health() / ent:GetMaxHealth()
    return math.Clamp( math.max( state.spite / spiteCfg.furiousAt, hurt ), 0, 1 )

end

--[[---
    hunt.Pace
    @desc Which of its speeds it moves at, see strider.SetPace. Healthy it walks and moves, by half its health, raging, or after someone out of its sight, it moves and runs.
        The terminator's, which only runs angry, hurt, or when it can't see its enemy.
    @param ent Entity
    @param state table, its fight state
    @param chasing bool, it's after someone it can't see
    @return number
---]]
function hunt.Pace( ent, state, chasing )
    if state.raging or chasing then return 1 end
    return math.Clamp( ( 1 - ent:Health() / ent:GetMaxHealth() ) * 2, 0, 1 )

end

--[[------------------------------------
    Taking damage
--------------------------------------]]

local function die( ent, dmg )
    strider.DeathFX( ent )
    hook.Run( "OnNPCKilled", ent, dmg:GetAttacker(), dmg:GetInflictor() )
    -- the client's ragdoll starts from the pose it's drawn in, ours, not the engine's
    ent:BecomeRagdoll( dmg )

end

--[[---
    hunt.TakeDamage
    @desc Its OnTakeDamage, see the top of this file.
    @param ent Entity
    @param dmg CTakeDamageInfo
---]]
function hunt.TakeDamage( ent, dmg )
    local state = ent.glee_StriderFight
    if ent:Health() <= 0 then return end

    -- its own cannon's blast reaches ~1100, past the closest it fires at
    local attacker = dmg:GetAttacker()
    if attacker == ent then return end
    if dmg:IsBulletDamage() or dmg:IsDamageType( DMG_BUCKSHOT ) then return end

    local rawDamage = dmg:GetDamage()
    if IsValid( attacker ) then
        combine.GainSpite( state, rawDamage, attacker )
        hunt.NoteAttacker( ent, state, attacker )

    end

    local damage = combine.DamageToTake( ent, state, rawDamage, damageCfg )
    if damage <= 0 then return end

    ent:SetHealth( math.ceil( ent:Health() - damage ) )
    combine.NoteHurt( state, damageCfg )

    if ent:Health() > 0 then
        strider.PainFX( ent )
        return

    end
    die( ent, dmg )

end

--[[---
    hunt.SetupStanding
    @desc Its health and spite, from hunt.Setup, only adds what's missing.
    @param ent Entity
---]]
function hunt.SetupStanding( ent )
    local state = ent.glee_StriderFight or {}
    ent.glee_StriderFight = state
    if not state.spite then
        local maxHealth = healthCfg.baseHealth + healthCfg.healthPerPlayer * player.GetCount()
        ent:SetMaxHealth( maxHealth )
        ent:SetHealth( maxHealth )

    end

    combine.SetupSpite( state )

end

for _, ent in ipairs( terminator_Extras.glee_StriderLegs.All() ) do hunt.SetupStanding( ent ) end
