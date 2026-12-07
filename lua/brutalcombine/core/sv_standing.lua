terminator_Extras = terminator_Extras or {}

-- how the combine heavies take damage, shared by the gunship and the strider
-- a cap on each hit, a short cooldown after one lands, and a floor its health can't go under for a while
-- so a team with heavy explosives can't burst one down, it always lives a few minutes once the fight starts
-- each creature passes its own damage config, built on combine.DamageCfg
--
-- start at combine.DamageToTake, the rest is what it's built from
local combine = terminator_Extras.BrutalCombine or {}
terminator_Extras.BrutalCombine = combine

--[[---
    combine.HealthSegment
    @desc Which third of its health it's in, most of the guns' tuning is indexed by this.
    @param ent Entity
    @return number, 1 nearly dead, 3 at full health
---]]
function combine.HealthSegment( ent )
    return math.Clamp( math.ceil( ent:Health() / ent:GetMaxHealth() * 3 ), 1, 3 )

end

--[[---
    combine.SegmentDropped
    @desc Whether it's dropped into a lower third of its health since it last noted one, see combine.NoteSegment.
    @param ent Entity
    @param state table, reads lastSegment
    @return bool
---]]
function combine.SegmentDropped( ent, state )
    return combine.HealthSegment( ent ) < state.lastSegment

end

--[[---
    combine.NoteSegment
    @desc It's acted on the third of its health it's in now, SegmentDropped is false until it loses another.
    @param ent Entity
    @param state table, writes lastSegment
---]]
function combine.NoteSegment( ent, state )
    state.lastSegment = combine.HealthSegment( ent )

end

-- what every creature's damage config falls back to
local damageDefaults = {
    -- from its first hit, a floor its health can't go under, sliding from this fraction of max health to nothing over minLife
    -- so it always lives at least minLife seconds once the fight starts
    startFloor = 0.5,
    minLife = 60 * 3,
    -- this far above the floor, as a fraction of the floor, damage starts tapering off, so it slows down before it hits it
    taperOfFloor = 0.4,
}

--[[---
    combine.DamageCfg
    @desc A creature's damage config, it only sets what differs from the defaults above.
    @param cfg table, maxPerHit and hitCooldown, required, and any default it overrides
    @return table, cfg
---]]
function combine.DamageCfg( cfg )
    return setmetatable( cfg, { __index = damageDefaults } )

end

-- before its first hit, the floor's where it starts
local function healthFloor( ent, state, damageCfg )
    local sinceFirstHit = state.firstHurtTime and CurTime() - state.firstHurtTime or 0
    local fraction = damageCfg.startFloor * math.max( 1 - sinceFirstHit / damageCfg.minLife, 0 )
    return ent:GetMaxHealth() * fraction

end

--[[---
    combine.FloorTapered
    @desc How much of damage it takes, past the health floor, it tapers off as it nears it, and never goes under.
    @param ent Entity
    @param state table, reads firstHurtTime, see combine.NoteHurt
    @param damage number
    @param damageCfg table, startFloor, minLife, taperOfFloor
    @return number
---]]
function combine.FloorTapered( ent, state, damage, damageCfg )
    local floor = healthFloor( ent, state, damageCfg )
    if floor <= 0 then return damage end

    -- the taper shrinks with the floor, so there's none left once minLife's up
    local aboveFloor = ent:Health() - floor
    local taperMul = math.Clamp( aboveFloor / ( floor * damageCfg.taperOfFloor ), 0, 1 )
    return math.max( math.min( damage * taperMul, aboveFloor ), 0 )

end

--[[---
    combine.DamageToTake
    @desc How much of a hit it really takes, 0 inside the cooldown after the last one, capped, and past the floor.
    @param ent Entity
    @param state table, reads nextHurtable and firstHurtTime, see combine.NoteHurt
    @param rawDamage number
    @param damageCfg table, maxPerHit, plus combine.FloorTapered's
    @return number
---]]
function combine.DamageToTake( ent, state, rawDamage, damageCfg )
    if CurTime() < state.nextHurtable then return 0 end
    return combine.FloorTapered( ent, state, math.min( rawDamage, damageCfg.maxPerHit ), damageCfg )

end

--[[---
    combine.NoteHurt
    @desc A hit landed, starts the floor sliding on its first, and the cooldown before the next.
    @param state table, writes firstHurtTime and nextHurtable
    @param damageCfg table, hitCooldown
---]]
function combine.NoteHurt( state, damageCfg )
    local cur = CurTime()
    state.firstHurtTime = state.firstHurtTime or cur
    state.nextHurtable = cur + damageCfg.hitCooldown

end
