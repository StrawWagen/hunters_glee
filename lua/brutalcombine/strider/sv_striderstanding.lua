terminator_Extras = terminator_Extras or {}

-- what the strider takes from others, and what it's owed for it
-- how it takes damage, its spite and its rage are the combine heavies', the gunship's too, see lua/brutalcombine/core/
-- health scales with who's online, and a cap and a floor on damage mean a team with heavy explosives can't burst it down
-- bullets do nothing to it, not even make it angry
-- every blast throws it, only one strong enough and close enough to its body hurts it, npc_strider's, a rocket to the legs only throws it
-- every other hit banks spite, taken or not, more for every point of damage the nearer death it is, players earn grudges, hurt and furious enough it rages at whoever's hurt it most
-- an npc that hurts it is fought, even one the combine don't hate, see sv_striderenemies.lua
--
-- hunt.TakeDamage( ent, dmg ) is its OnTakeDamage
local hunt = terminator_Extras.glee_StriderHunt or {}
terminator_Extras.glee_StriderHunt = hunt
local combine = terminator_Extras.BrutalCombine
local strider = terminator_Extras.glee_Strider

local cfg = terminator_Extras.glee_StriderCfg
local healthCfg = cfg.Health
local huntCfg = cfg.Hunt
local blastCfg = cfg.Blast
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
    a hit stings, for a while it acts a tier more hurt, a third of its health, see combine.HealthSegment
    one tier, not furious, fury's earned with spite
    weakened, a hit or so from death, it's spent, calm and slow, whatever it's feeling
--------------------------------------]]

--[[---
    hunt.Weakened
    @desc Whether huntCfg.weakenedWithinHits of its hardest hits would kill it. Never while the health floor's up, see combine.FloorTapered.
    @param ent Entity
    @param state table, its fight state
    @return bool
---]]
function hunt.Weakened( ent, state )
    local hardest = damageCfg.maxPerHit * huntCfg.weakenedWithinHits
    local wouldTake = combine.FloorTapered( ent, state, hardest, damageCfg )
    return wouldTake >= ent:Health()

end

local function stung( state )
    return CurTime() < state.stungUntil

end

--[[---
    hunt.Hurt
    @desc How hurt it acts, 0 to 1, the health it's lost, and a third more while it's stung.
    @param ent Entity
    @param state table, its fight state
    @return number
---]]
function hunt.Hurt( ent, state )
    local hurt = 1 - ent:Health() / ent:GetMaxHealth()
    if stung( state ) then hurt = hurt + 1 / 3 end
    return math.Clamp( hurt, 0, 1 )

end

--[[---
    hunt.Segment
    @desc Which third of its health it acts in, combine.HealthSegment's, one lower while it's stung, for the ball gun's tuning.
    @param ent Entity
    @param state table, its fight state
    @return number, 1 nearly dead, 3 at full health
---]]
function hunt.Segment( ent, state )
    local segment = combine.HealthSegment( ent )
    if stung( state ) then segment = segment - 1 end
    return math.max( segment, 1 )

end

--[[---
    hunt.Urgency
    @desc How far it lets its momentum build, 0 to 1, see strider.SetUrgency. Weakened none, raging it goes all out, otherwise as angry or as hurt as it acts.
    @param ent Entity
    @param state table, its fight state
    @return number
---]]
function hunt.Urgency( ent, state )
    if state.weakened then return 0 end
    if state.raging then return 1 end

    local angry = state.spite / spiteCfg.furiousAt
    local hurt = hunt.Hurt( ent, state )
    local urgency = math.max( angry, hurt )
    return math.Clamp( urgency, 0, 1 )

end

--[[---
    hunt.Pace
    @desc Which of its speeds it moves at, see strider.SetPace. Healthy, or weakened, it walks and moves, by acting half hurt, or raging, it moves and runs.
        After someone out of its sight it hurries a little, the terminator's, which only runs angry, hurt, or when it can't see its enemy.
    @param ent Entity
    @param state table, its fight state
    @param chasing bool, it's after someone it can't see
    @return number
---]]
function hunt.Pace( ent, state, chasing )
    if state.weakened then return 0 end
    if state.raging then return 1 end
    local pace = hunt.Hurt( ent, state ) * 2
    if chasing then pace = pace + huntCfg.unseenPace end
    return math.Clamp( pace, 0, 1 )

end

--[[------------------------------------
    Blasts
--------------------------------------]]

--[[---
    hunt.Blasted
    @desc A blast reached it, or one of its pieces, it's thrown away from the blast, kicked at the nearest part of what it reached.
        It learns the rocket, see sv_striderrockets.lua.
    @param ent Entity, the strider
    @param dmg CTakeDamageInfo
    @param hit Entity, the strider, or the piece the blast reached, see sv_stridersolid.lua
---]]
function hunt.Blasted( ent, dmg, hit )
    -- its own cannon's, the recoil's already thrown it
    if dmg:GetAttacker() == ent then return end

    local from = dmg:GetDamagePosition()
    local at = hit:NearestPoint( from )
    local dir = at - from
    if dir:LengthSqr() < 1 then dir = dmg:GetDamageForce() end
    dir:Normalize()

    local damage = dmg:GetDamage()
    local push = dir * math.min( damage * blastCfg.pushPerDamage, blastCfg.mostPush )
    local rock = dir * math.min( damage * blastCfg.rockPerDamage, blastCfg.mostRock )
    strider.ApplyKick( ent, { at = at, push = push, rock = rock, braceSeconds = blastCfg.braceSeconds } )
    hunt.LearnRocket( ent, dmg )

end

-- strong enough, and close enough to its body
-- a blast made in lua can leave its max damage at 0, so its damage counts too
local function blastHurts( ent, dmg )
    if math.max( dmg:GetMaxDamage(), dmg:GetDamage() ) <= blastCfg.leastDamage then return false end
    local from = dmg:GetDamagePosition()
    return ent:NearestPoint( from ):DistToSqr( from ) < blastCfg.hurtsWithin * blastCfg.hurtsWithin

end

--[[------------------------------------
    Taking damage
--------------------------------------]]

local function die( ent, dmg )
    strider.DeathFX( ent )
    hook.Run( "OnNPCKilled", ent, dmg:GetAttacker(), dmg:GetInflictor() )
    -- its pieces go first, a ragdoll spawned inside them is flung
    terminator_Extras.glee_StriderSolid.Remove( ent )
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
    if dmg:IsExplosionDamage() then
        hunt.Blasted( ent, dmg, ent )
        -- one that doesn't hurt it is like a bullet, it doesn't make it angry either
        if not blastHurts( ent, dmg ) then return end

    end

    local rawDamage = dmg:GetDamage()
    if IsValid( attacker ) then
        local gain = combine.HealthSegment( ent ) == 1 and spiteCfg.nearlyDeadGainPerDamage or spiteCfg.gainPerDamage
        combine.GainSpite( state, rawDamage * gain, attacker )
        hunt.NoteAttacker( ent, state, attacker )

    end

    local damage = combine.DamageToTake( ent, state, rawDamage, damageCfg )
    if damage <= 0 then return end

    ent:SetHealth( math.ceil( ent:Health() - damage ) )
    combine.NoteHurt( state, damageCfg )
    state.stungUntil = math.max( state.stungUntil, CurTime() + huntCfg.stungSeconds[combine.HealthSegment( ent )] )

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
    state.stungUntil = state.stungUntil or 0

end

for _, ent in ipairs( terminator_Extras.glee_StriderLegs.All() ) do hunt.SetupStanding( ent ) end
