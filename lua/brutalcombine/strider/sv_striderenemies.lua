terminator_Extras = terminator_Extras or {}

-- who the strider hunts, and how it keeps track of them, the gunship's and the terminators' lessons
-- who it fights is the combine's, players, rebels, zombies, everything its npc class hates, see SetNPCClass in its entity
-- and anything else that hurts it, terminators by their declared team, its own is the combine
-- it sees from its head, only brushes hide you from it, like the gunship
-- out of sight it remembers them for forgetUnseenAfterSeconds, and where it last saw them, its sighting, see combine.LastSighting
-- a rocket coming at it gets its attention, its shooter becomes the target
-- nobody to fight, it walks to valuable sounds it hears
-- everyone it fights is a threat or prey, threats it presses and shells, prey it walks straight over, see hunt.IsThreat
-- threats always come first
-- the calm strider leaves the unarmed alone, see entities/npc_strider_calm.lua
local hunt = terminator_Extras.glee_StriderHunt
local combine = terminator_Extras.BrutalCombine
local guns = terminator_Extras.glee_StriderGuns
local timing = terminator_Extras.glee_StriderTiming
local sensesCfg = terminator_Extras.glee_StriderCfg.Senses
local stabCfg = terminator_Extras.glee_StriderCfg.Stab

--[[---
    hunt.EyePos
    @desc Where it sees from, its head, the ball gun's pivot.
    @param ent Entity
    @return Vector
---]]
function hunt.EyePos( ent )
    return ent:LocalToWorld( guns.BallGunPivot )

end

--[[------------------------------------
    Threat or prey
    a threat is someone who could hurt it, armed, everyone else is something to stomp
    bullets do nothing to it, but anyone armed might have something that does next
--------------------------------------]]

-- players who've blown up an npc this session, any npc, it included, they've shown they've got the means
-- kept across autorefresh, weak, so a player who leaves drops out
hunt.ExplosiveUsers = hunt.ExplosiveUsers or setmetatable( {}, { __mode = "k" } )
local explosiveUsers = hunt.ExplosiveUsers

hook.Add( "EntityTakeDamage", "glee_strider_explosiveusers", function( victim, dmg )
    if not dmg:IsExplosionDamage() then return end
    if not victim:IsNPC() and not victim:IsNextBot() then return end
    local attacker = dmg:GetAttacker()
    if IsValid( attacker ) and attacker:IsPlayer() then explosiveUsers[attacker] = true end

end )

-- what a player holds when they hold nothing, see player_termrunner.lua
local unarmed = {
    termhunt_hands = true,
}

local function armed( thing )
    if not thing.GetActiveWeapon then return false end
    local wep = thing:GetActiveWeapon()
    return IsValid( wep ) and not unarmed[wep:GetClass()]

end

--[[---
    hunt.IsThreat
    @desc Whether thing could hurt it, it holds a weapon, or it's blown up an npc this session.
        Everyone else it fights is prey.
    @param thing Entity, valid
    @return bool
---]]
function hunt.IsThreat( thing )
    return explosiveUsers[thing] or armed( thing )

end

--[[------------------------------------
    Who it fights
--------------------------------------]]

-- every npc and nextbot, so looking around never sifts through every prop on the map
-- kept across autorefresh, and filled from what's already out when this file loads
hunt.Fightable = hunt.Fightable or {}
local fightable = hunt.Fightable
for _, thing in ents.Iterator() do
    if thing:IsNPC() or thing:IsNextBot() then fightable[thing] = true end

end

hook.Add( "OnEntityCreated", "glee_strider_fightable", function( thing )
    if thing:IsNPC() or thing:IsNextBot() then fightable[thing] = true end

end )

hook.Add( "EntityRemoved", "glee_strider_fightable", function( thing )
    fightable[thing] = nil

end )

-- the calm strider's, someone it leaves alone, a player or a citizen, unarmed
local function bystander( thing )
    if not thing:IsPlayer() and thing:GetClass() ~= "npc_citizen" then return false end
    return not hunt.IsThreat( thing )

end

-- whoever the combine hate, other teams' hunters, and everything that's hurt it, see NoteAttacker
local function isTarget( ent, state, thing )
    if not IsValid( thing ) or thing == ent then return false end
    if thing:IsFlagSet( FL_NOTARGET ) then return false end
    if thing:Health() <= 0 then return false end
    if ent.glee_StriderCalm and bystander( thing ) then return false end
    if thing:IsPlayer() then
        if not thing:Alive() or combine.IgnoringPlayers() then return false end
        return ent:Disposition( thing ) == D_HT

    end

    local team = thing.isTerminatorHunterChummy
    if team then return team ~= ent.isTerminatorHunterChummy end
    if not thing:IsNPC() and not thing:IsNextBot() then return false end
    return state.feuds[thing] or ent:Disposition( thing ) == D_HT

end

--[[---
    hunt.NoteAttacker
    @desc Something hurt it, an npc or a hunter it doesn't like is fought from now on, even if the combine don't hate it.
    @param ent Entity
    @param state table, its fight state
    @param attacker Entity, valid
---]]
function hunt.NoteAttacker( ent, state, attacker )
    if attacker:IsPlayer() then return end
    if not attacker:IsNPC() and not attacker:IsNextBot() then return end
    if attacker.isTerminatorHunterChummy and attacker.isTerminatorHunterChummy == ent.isTerminatorHunterChummy then return end
    -- an ally's stray rocket isn't a fight
    if ent:Disposition( attacker ) == D_LI then return end
    state.feuds[attacker] = true

end

--[[---
    hunt.CanSee
    @desc Whether it sees thing from its head, only brushes hide them.
    @param ent Entity
    @param thing Entity, valid
    @return bool
---]]
function hunt.CanSee( ent, thing )
    return terminator_Extras.PosCanSee( hunt.EyePos( ent ), thing:WorldSpaceCenter(), MASK_SOLID_BRUSHONLY )

end

--[[------------------------------------
    Picking who
--------------------------------------]]

-- the nearest it can see, threats first, then players
local function findTarget( ent, state )
    local eyePos = hunt.EyePos( ent )
    local best, bestThreat, bestPriority

    local function weigh( thing, weight )
        if not isTarget( ent, state, thing ) then return end
        local dist = eyePos:Distance( thing:WorldSpaceCenter() )
        if dist > sensesCfg.furthestFight then return end
        local threat = hunt.IsThreat( thing )
        if bestThreat and not threat then return end
        local priority = dist * weight
        if bestPriority and threat == bestThreat and priority >= bestPriority then return end
        if not hunt.CanSee( ent, thing ) then return end
        best, bestThreat, bestPriority = thing, threat, priority

    end

    for _, ply in player.Iterator() do weigh( ply, 1 ) end
    for thing in pairs( state.feuds ) do
        if not IsValid( thing ) then state.feuds[thing] = nil end

    end
    for thing in pairs( fightable ) do weigh( thing, sensesCfg.notPlayerDistanceScale ) end
    return best

end

--[[---
    hunt.FightersAround
    @desc Everyone it'd fight within radius of center, seen or not.
    @param ent Entity
    @param state table, its fight state
    @param center Vector
    @param radius number
    @return table, of entities
---]]
function hunt.FightersAround( ent, state, center, radius )
    local found = {}
    local radiusSqr = radius * radius
    local function add( thing )
        if thing:GetPos():DistToSqr( center ) > radiusSqr then return end
        if isTarget( ent, state, thing ) then found[#found + 1] = thing end

    end
    for _, ply in player.Iterator() do add( ply ) end
    for thing in pairs( fightable ) do
        if IsValid( thing ) then add( thing ) end

    end
    return found

end

--[[---
    hunt.Underfoot
    @desc Everyone near enough its feet, who it'd fight, and who it'd spare, everyone else alive, see strider.SetUnderfoot.
        Enraged it spares nobody.
    @param ent Entity
    @param state table, its fight state
    @return table prey, table spare, of entities
---]]
function hunt.Underfoot( ent, state )
    local center = ent:GetPos()
    local radiusSqr = stabCfg.underfootRadius * stabCfg.underfootRadius
    local prey, spare = {}, {}
    local function add( thing )
        if thing == ent or thing:Health() <= 0 or thing:GetPos():DistToSqr( center ) > radiusSqr then return end
        if isTarget( ent, state, thing ) then
            prey[#prey + 1] = thing

        elseif not state.raging then
            spare[#spare + 1] = thing

        end
    end
    for _, ply in player.Iterator() do
        if ply:Alive() then add( ply ) end

    end
    for thing in pairs( fightable ) do
        if IsValid( thing ) then add( thing ) end

    end
    return prey, spare

end

--[[---
    hunt.LeadPoint
    @desc Where they're headed, where it last saw them, led a little by how they're moving across.
    @param seenAt Vector
    @param target Entity
    @return Vector
---]]
function hunt.LeadPoint( seenAt, target )
    -- across only, someone mid jump or fall put it ~900 above or below them
    local vel = target:GetVelocity()
    vel.z = 0
    return seenAt + vel * sensesCfg.leadSeconds

end

--[[------------------------------------
    Who it's fighting now
--------------------------------------]]

-- whoever fired the nearest rocket coming at it, nil if none is
local function rocketShooter( ent )
    local myPos = ent:GetPos()
    for _, rocket in ipairs( ents.FindByClass( "rpg_missile" ) ) do
        local toMe = myPos - rocket:GetPos()
        local dist = toMe:Length()
        if dist > sensesCfg.rocketNoticeDistance then continue end

        local vel = rocket:GetVelocity()
        local speed = vel:Length()
        if speed < 1 or vel:Dot( toMe ) / ( speed * dist ) < sensesCfg.rocketStraightAtIt then continue end

        local shooter = rocket:GetOwner()
        if IsValid( shooter ) then return shooter end

    end
end

local function remember( state, target )
    state.rememberedTarget = target
    state.forgetTargetTime = CurTime() + sensesCfg.forgetUnseenAfterSeconds

end

--[[---
    hunt.UpdateTarget
    @desc Who it's fighting, keeps a target it can still see, looks for a better one now and then, remembers who's gone.
        Notes a sighting whenever it sees them, and drops it once they're dead.
    @param ent Entity
    @param state table, its fight state
    @return Entity or nil, who it's fighting, bool whether it can see them
---]]
function hunt.UpdateTarget( ent, state )
    local cur = CurTime()
    -- a sighting's one life's, respawned they'd get shelled where they died
    local sighting = state.sighting
    if sighting and ( not IsValid( sighting.target ) or sighting.target:Health() <= 0 ) then state.sighting = nil end

    local target = state.rememberedTarget
    if target and ( not isTarget( ent, state, target ) or cur > state.forgetTargetTime ) then
        target = nil
        state.rememberedTarget = nil

    end

    local seen = target and hunt.CanSee( ent, target )
    if cur >= state.nextLook then
        state.nextLook = cur + sensesCfg.lookAroundSeconds
        -- the one it's on, so long as it sees them, a nearer one only takes over from one it's lost
        -- but a threat it can see always takes over from prey
        local onPrey = seen and not hunt.IsThreat( target )
        if not seen or onPrey then
            local found = findTarget( ent, state )
            if found and ( not seen or hunt.IsThreat( found ) ) then
                target, seen = found, true

            end
        end
        -- a rocket's shooter, when there's nobody else
        if not target then
            local shooter = rocketShooter( ent )
            if isTarget( ent, state, shooter ) then target = shooter end

        end
    end

    -- raging, it picks who to fight itself
    local rageTarget = combine.ManageRage( ent, state, hunt.Rage )
    if rageTarget then
        target = rageTarget
        seen = hunt.CanSee( ent, target )

    end

    if not target then return end
    if seen or target ~= state.rememberedTarget then remember( state, target ) end
    if seen then
        state.sighting = { target = target, pos = target:WorldSpaceCenter(), time = cur }

    end
    return target, seen

end
hunt.UpdateTarget = timing.Wrap( "hunt.UpdateTarget", hunt.UpdateTarget )

--[[------------------------------------
    Hearing
--------------------------------------]]

--[[---
    hunt.Heard
    @desc A sound it heard, its SaveSoundHint, see terminator_Extras.RegisterListener. Only ones that give someone away count.
    @param ent Entity
    @param source Vector
    @param valuable bool
    @param emitter Entity or nil
---]]
function hunt.Heard( ent, source, valuable, emitter )
    if not valuable or combine.IgnoringPlayers() then return end
    if IsValid( emitter ) and not emitter:IsPlayer() then return end
    ent.glee_StriderFight.heardAt = source

end

--[[---
    hunt.SetupEnemies
    @desc Its memory and its ears, from hunt.Setup, only adds what's missing.
    @param ent Entity
---]]
function hunt.SetupEnemies( ent )
    local state = ent.glee_StriderFight or {}
    ent.glee_StriderFight = state
    local fresh = {
        feuds = {}, -- [npc or hunter] = true, see hunt.NoteAttacker
        forgetTargetTime = 0,
        nextLook = 0,
    }
    for key, value in pairs( fresh ) do
        if state[key] == nil then state[key] = value end

    end
    terminator_Extras.RegisterListener( ent )

end

for _, ent in ipairs( terminator_Extras.glee_StriderLegs.All() ) do hunt.SetupEnemies( ent ) end
