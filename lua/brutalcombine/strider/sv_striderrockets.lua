terminator_Extras = terminator_Extras or {}

-- rockets it's learned, with nobody to shoot, it shoots down one it sees coming, see guns.BallGunThink
-- it learns from a blast it took, what was there moving, and gone the tick after, was the rocket
-- the inflictor won't say, it's the rocket, or the launcher in someone's hands
-- a rocket is its class and its model, a class alone and one explosive barrel would have it shooting at every prop
-- learned for every strider, for as long as the server's up, the first of each always lands
-- nothing runs while there's no strider out, or nothing's learned, see Watching
--
-- hunt.LearnRocket from hunt.Blasted, hunt.WatchRockets every think
local hunt = terminator_Extras.glee_StriderHunt
local strider = terminator_Extras.glee_Strider
local sensesCfg = terminator_Extras.glee_StriderCfg.Senses

local entMeta = FindMetaTable( "Entity" )
local getClass = entMeta.GetClass

-- kept through autorefresh, or it'd forget
hunt.LearnedRockets = hunt.LearnedRockets or {} -- [class .. model] = true
hunt.LearnedRocketClasses = hunt.LearnedRocketClasses or {} -- [class] = true, so a spawn is checked by class alone
local learned = hunt.LearnedRockets
local learnedClasses = hunt.LearnedRocketClasses

local function rocketKey( thing )
    return getClass( thing ) .. ( thing:GetModel() or "" )

end

--[[------------------------------------
    Watching
    every learned rocket made since, a spawn's checked by its class, then its model a tick later, it's not set yet
    the hook's only in while a strider's out, and something's learned, the terminator's way, see Who's out in the brain
--------------------------------------]]

hunt.WatchedRockets = hunt.WatchedRockets or {} -- [thing] = { pos, time, vel }, measured once a tick for every strider
local watched = hunt.WatchedRockets
local made = {} -- made this tick, of a learned class

local function checkMade()
    for _, thing in ipairs( made ) do
        if not IsValid( thing ) then continue end
        if learned[rocketKey( thing )] then watched[thing] = { pos = thing:GetPos(), time = CurTime(), vel = Vector( 0, 0, 0 ) } end

    end
    made = {}

end

local function onMade( thing )
    if not learnedClasses[getClass( thing )] then return end
    if #made == 0 then timer.Simple( 0, checkMade ) end
    made[#made + 1] = thing

end

local function wake()
    if strider.OutCount == 0 or not next( learned ) then return end
    hook.Add( "OnEntityCreated", "glee_striderrockets", onMade )

end

local function sleep()
    hook.Remove( "OnEntityCreated", "glee_striderrockets" )
    table.Empty( watched )

end

hook.Add( "glee_strider_onestrider_exists", "glee_striderrockets", wake )
hook.Add( "glee_strider_nostriders_exist", "glee_striderrockets", sleep )
wake()

-- how fast it's going, measured once a tick, a rocket moved by SetPos says it isn't moving at all
local function velocityOf( thing, seen, now )
    if seen.time ~= now then
        local pos = thing:GetPos()
        seen.vel = ( pos - seen.pos ) / ( now - seen.time )
        seen.pos, seen.time = pos, now

    end
    local vel = thing:GetVelocity()
    if vel:LengthSqr() > seen.vel:LengthSqr() then return vel end
    return seen.vel

end

--[[---
    hunt.WatchRockets
    @desc Every think, the learned rocket coming at it that'll get there soonest, for the ball gun to shoot down.
    @param ent Entity
    @return Entity or nil
---]]
function hunt.WatchRockets( ent )
    if not next( watched ) then return end

    local now = CurTime()
    local myPos = ent:WorldSpaceCenter()
    local soonest, soonestIn
    for thing, seen in pairs( watched ) do
        if not IsValid( thing ) then
            watched[thing] = nil
            continue

        end
        local vel = velocityOf( thing, seen, now )
        if thing:GetOwner() == ent then continue end

        local toMe = myPos - seen.pos
        local dist = toMe:Length()
        if dist > sensesCfg.rocketNoticeDistance then continue end
        local speed = vel:Length()
        if speed < sensesCfg.rocketLeastSpeed or vel:Dot( toMe ) / ( speed * dist ) < sensesCfg.rocketStraightAtIt then continue end

        local arrivesIn = dist / speed
        if not soonestIn or arrivesIn < soonestIn then soonest, soonestIn = thing, arrivesIn end

    end
    return soonest

end

--[[------------------------------------
    Learning
--------------------------------------]]

-- who could be a rocket, not the strider or its pieces, nor anyone, nor a gun
local function couldBeRocket( ent, thing )
    if thing == ent or thing:GetOwner() == ent then return false end
    if thing:IsPlayer() or thing:IsNPC() or thing:IsNextBot() or thing:IsWeapon() or thing:IsWorld() then return false end
    return thing:GetVelocity():Length() >= sensesCfg.rocketLeastSpeed

end

local function learn( suspect )
    learned[suspect.key] = true
    learnedClasses[suspect.class] = true
    wake()

end

--[[---
    hunt.LearnRocket
    @desc A blast reached it, whatever was at the blast moving, and gone the tick after, was the rocket, see the top of this file.
        Once a tick, a blast reaches its body and every piece of it at once.
    @param ent Entity
    @param dmg CTakeDamageInfo
---]]
function hunt.LearnRocket( ent, dmg )
    local tick = engine.TickCount()
    if ent.glee_StriderRocketTick == tick then return end
    ent.glee_StriderRocketTick = tick

    local suspects = {}
    for _, thing in ipairs( ents.FindInSphere( dmg:GetDamagePosition(), sensesCfg.rocketSuspectRadius ) ) do
        if not couldBeRocket( ent, thing ) then continue end
        local key = rocketKey( thing )
        if learned[key] then continue end
        suspects[#suspects + 1] = { thing = thing, key = key, class = getClass( thing ) }

    end
    if #suspects == 0 then return end

    -- rpg_missile hurts first, then removes itself
    timer.Simple( 0, function()
        for _, suspect in ipairs( suspects ) do
            local thing = suspect.thing
            if not IsValid( thing ) or thing:IsMarkedForDeletion() then learn( suspect ) end

        end
    end )
end
