
-- Spectators, the audience, they show up late
-- 5 minutes into the round, an orb with an NPC's face smeared on it arrives, goes through any wall to get to you, and talks
-- the longer the round goes the more of them there are
-- they hover about 200 units from you, drift around you, and keep off each other
-- each has its own temperament, see defaultTraits
-- they're never left in a wall
-- they're there the whole time, but you only see and hear them as you get scared, all the way at revealCortisol
-- one that ends up in geometry keeps coming until it pops out, then stops
--
-- the orbs are MyExtraModels drawn by hand with the local player as the host, so they show up in first person too
-- see DrawMyExtraModels in the terminator addon's README
--
-- Slop HUD, https://steamcommunity.com/sharedfiles/filedetails/?id=3701867447
-- by https://steamcommunity.com/profiles/76561198836492014

local shared = terminator_Extras.glee_SlopShared

local orbModel = "models/hunter/misc/sphere075x075.mdl"

local messages = {
    "you are being watched",
    "you are observed",
    "entertain them",
    "dont dissapoint us",
    "you must make us gleeful",
}

-- material is the face, they're facemaps, so on a sphere they come out smeared, that's the point
-- sounds are every file matching each pattern in soundDir, they play from the orb, so they follow it
-- secondsBetweenSounds is optional, it replaces the default
-- traits are optional ranges, any left out use defaultTraits, see there
local kinds = {
    {
        material = "models/vortigaunt/vortigaunt_base",
        soundDir = "vo/npc/vortigaunt/",
        soundPatterns = { "vmono_*.wav", "vques*.wav", "vanswer*.wav", "vortigese*.wav" },
        traits = { shyness = { 0, 0.3 }, curiosity = { 0.5, 1 }, chattiness = { 0.3, 0.6 }, restlessness = { 0, 0.3 } }, -- calm
    },
    {
        material = "models/monk/grigori_head",
        soundDir = "vo/ravenholm/",
        soundPatterns = { "monk_rant*.wav" },
        traits = { shyness = { 0.2, 0.6 }, curiosity = { 0.3, 0.8 }, chattiness = { 0.8, 1 }, restlessness = { 0.7, 1 } }, -- manic
    },
    {
        material = "models/humans/male/group01/mike_facemap", -- male_07's
        soundDir = "vo/npc/male01/",
        soundPatterns = { "question*.wav" },
        traits = { shyness = { 0.7, 1 }, curiosity = { 0, 0.3 }, chattiness = { 0.4, 0.8 }, restlessness = { 0.5, 0.9 } }, -- nervous
    },
    {
        material = "models/breen/breen_face",
        soundDir = "vo/breencast/",
        soundPatterns = { "br_*.wav" },
        traits = { shyness = { 0.3, 0.7 }, curiosity = { 0, 0.2 }, chattiness = { 0, 0.3 }, restlessness = { 0, 0.3 } }, -- aloof
    },
    {
        -- no face, a new picture of static every frame, and the static sound back to back
        staticFrames = true,
        sounds = { "hunters_glee/slop/static.mp3" },
        secondsBetweenSounds = { 0, 0 },
        traits = { shyness = { 0, 1 }, curiosity = { 0, 1 }, chattiness = { 1, 1 }, restlessness = { 0.8, 1 } }, -- erratic
    },
}

for _, kind in ipairs( kinds ) do
    kind.sounds = kind.sounds or {}
    for _, pattern in ipairs( kind.soundPatterns or {} ) do
        for _, name in ipairs( file.Find( "sound/" .. kind.soundDir .. pattern, "GAME" ) ) do
            kind.sounds[#kind.sounds + 1] = kind.soundDir .. name

        end
    end
end

local firstAppearAfterSeconds = 300 -- into the round
local fullHouseAfterSeconds = 900 -- into the round, the most there'll be, from here
local maxSpectators = 6
local secondsBetweenArrivals = 1 -- how often it checks whether there should be another one
local noteSeconds = 20

local hoverDistance = 200 -- units, from your eyes
local spawnDistance = { 1200, 2000 }
local spawnHeight = { -100, 300 } -- above your eyes
local speed = { 110, 190 } -- units a second, the fastest each is willing to go
local acceleration = 1.2 -- times its speed, a second, it eases into what it wants, it never snaps
local orbScale = 1
local bobHeight = 6
local bobSpeed = 1.3

-- movement is layers, each adds a want, the sum is where it'd like to go
-- a want is a direction and a weight, 0 to 1, and weights fade in softly
local comeInRange = 300 -- units past its hover distance where the want to come to you is full
local breathAmount = 30 -- units, its hover distance drifts this far in and out
local breathSpeed = { 0.2, 0.5 } -- each its own
local orbitWeight = { 0.2, 0.5 } -- how hard it drifts around you, each its own
local avoidDistance = 150 -- units, to the nearest other orb, closer than this it wants away
local avoidWeight = 1
local shyAngle = 55 -- degrees from the middle of your view, inside this a shy one wants out of it
local shyWeight = 0.5 -- at fully shy, dead center. low, they slide away, they don't flee
local shyGiveUpDistance = 60 -- units, this close it stays put, so you can reach it
local curiousPull = 80 -- units closer, at fully curious, after you've stood still a while
local stillRamp = 5 -- seconds of standing still before that's all the way in

-- each orb rolls these from its kind's ranges, 0 to 1, and every layer above reads them
--   shyness: how much it wants out of your view
--   curiosity: how close it creeps when you stand still
--   chattiness: how often it talks
--   restlessness: how often it changes its mind, stops, or turns around
local defaultTraits = {
    shyness = { 0.2, 0.8 },
    curiosity = { 0, 1 },
    chattiness = { 0.3, 0.8 },
    restlessness = { 0.2, 0.8 },
}
local restlessEverySeconds = { 25, 4 } -- for the least restless, and the most

local talkPulse = 0.15 -- how much bigger it gets as it talks
local talkPulseRate = 18

local soundLevel = 75
local soundVolume = 0.7
local secondsBetweenSounds = { 2, 8 } -- after the last one ends, for an average talker
local chattyGapMultiplier = { 2.5, 0.4 } -- for the least chatty, and the most

local revealCortisol = 25 -- of 100, at this and above they're fully there, below it they fade out to nothing at 0

local touchDistance = 25 -- units, from your shoot pos to its center
local cortisolPerSecond = 25 -- each one you're touching, it fades at under 1 a second, so this builds

-- 0 when the first one arrives, 1 at full house, the longer the round goes the wilder it all gets
local function severityAt( age )
    return math.Clamp( ( age - firstAppearAfterSeconds ) / ( fullHouseAfterSeconds - firstAppearAfterSeconds ), 0, 1 )

end

-- how many should be here
local function spectatorsWanted( age )
    if age < firstAppearAfterSeconds then return 0 end

    return 1 + math.floor( severityAt( age ) * ( maxSpectators - 1 ) )

end

-- how orbs turn, each picks one, and picks again every so often
-- a mode is
--   minSeverity: not picked before this
--   flashes: it strobes or whips, left out when the player has flashing lights off
--   weight: how likely, against the others
--   roll( orb, c ): sets it up, orb.spinData is its own scratch table, orb.spinVel is spare
--   step( orb, c ): turns orb.ang for this frame
-- c is this frame, see the Think hook at the bottom
local function easeTo( from, to, rate, dt )
    return LerpAngle( 1 - math.exp( -rate * dt ), from, to )

end

local function eitherWay( low, high )
    return math.Rand( low, high ) * shared.RandomSign()

end

local function tumble( orb, c )
    orb.ang = orb.ang + orb.spinVel * c.dt

end

local spinModes = {
    {
        -- faces you, eased into so coming back from anything else isn't a jump
        minSeverity = 0, weight = 3,
        roll = function() end,
        step = function( orb, c )
            orb.ang = easeTo( orb.ang, c.facing, 6, c.dt )

        end,
    },
    {
        minSeverity = 0, weight = 1,
        roll = function( orb, c )
            orb.spinVel = Angle( eitherWay( 5, 25 ), eitherWay( 5, 25 ), eitherWay( 0, 15 ) ) * c.speedScale

        end,
        step = tumble,
    },
    {
        -- rocks around looking at you
        minSeverity = 0.1, weight = 1,
        roll = function( orb, c )
            local data = orb.spinData
            data.amplitude = math.Rand( 20, 60 ) * c.speedScale
            data.rates = Vector( math.Rand( 0.5, 3 ), math.Rand( 0.5, 3 ), math.Rand( 0.5, 3 ) )

        end,
        step = function( orb, c )
            local data = orb.spinData
            local sway = Angle(
                math.sin( c.now * data.rates.x ) * data.amplitude,
                math.sin( c.now * data.rates.y ) * data.amplitude,
                math.sin( c.now * data.rates.z ) * data.amplitude
            )
            orb.ang = easeTo( orb.ang, c.facing + sway, 12, c.dt )

        end,
    },
    {
        minSeverity = 0.15, weight = 1,
        roll = function() end,
        step = function( orb, c )
            orb.ang = easeTo( orb.ang, c.facing + Angle( 0, 180, 0 ), 4, c.dt )

        end,
    },
    {
        -- faces where you were a moment ago
        minSeverity = 0.2, weight = 1,
        roll = function( orb, c )
            orb.spinData.lagPos = Vector( c.eyePos.x, c.eyePos.y, c.eyePos.z )

        end,
        step = function( orb, c )
            local data = orb.spinData
            data.lagPos = LerpVector( 1 - math.exp( -1.2 * c.dt ), data.lagPos, c.eyePos )
            orb.ang = easeTo( orb.ang, ( data.lagPos - orb.pos ):Angle(), 10, c.dt )

        end,
    },
    {
        -- one axis, fast
        minSeverity = 0.3, weight = 1, flashes = true,
        roll = function( orb, c )
            local axis = math.random( 3 )
            local rate = eitherWay( 180, 540 ) * c.speedScale
            orb.spinVel = Angle( axis == 1 and rate or 0, axis == 2 and rate or 0, axis == 3 and rate or 0 )

        end,
        step = tumble,
    },
    {
        minSeverity = 0.4, weight = 1, flashes = true,
        roll = function( orb, c )
            orb.spinVel = Angle( eitherWay( 60, 300 ), eitherWay( 60, 300 ), eitherWay( 60, 300 ) ) * c.speedScale

        end,
        step = tumble,
    },
    {
        -- speeds up one way, then the other
        minSeverity = 0.5, weight = 1, flashes = true,
        roll = function( orb, c )
            local data = orb.spinData
            data.start = c.now
            data.rate = math.Rand( 1, 3 )
            data.most = eitherWay( 200, 500 ) * c.speedScale

        end,
        step = function( orb, c )
            local data = orb.spinData
            local turn = math.sin( ( c.now - data.start ) * data.rate ) * data.most
            orb.ang = orb.ang + Angle( turn * 0.3, turn, 0 ) * c.dt

        end,
    },
    {
        -- watches you, then whips around, then goes back to watching
        minSeverity = 0.6, weight = 1, flashes = true,
        roll = function( orb, c )
            orb.spinData.nextWhip = c.now + math.Rand( 0.5, 2 )
            orb.spinData.whipUntil = 0

        end,
        step = function( orb, c )
            local data = orb.spinData
            if c.now >= data.nextWhip then
                data.whipUntil = c.now + 0.3
                data.nextWhip = c.now + math.Rand( 1.5, 4 )
                data.whipRate = eitherWay( 900, 1500 ) * c.speedScale

            end

            if c.now < data.whipUntil then
                orb.ang = orb.ang + Angle( 0, data.whipRate * c.dt, 0 )

            else
                orb.ang = easeTo( orb.ang, c.facing, 5, c.dt )

            end
        end,
    },
    {
        -- a new way every few frames
        minSeverity = 0.8, weight = 1, flashes = true,
        roll = function( orb )
            orb.spinData.nextSnap = 0

        end,
        step = function( orb, c )
            local data = orb.spinData
            if c.now >= data.nextSnap then
                orb.ang = AngleRand()
                data.nextSnap = c.now + math.Rand( 0.1, 1 )

            end
        end,
    },
}

local secondsBetweenSpinRolls = { 8, 1.5 } -- at severity 0, and at 1
local spinSpeedScale = { 0.5, 1.5 } -- of every mode's speeds, at severity 0, and at 1

-- where an orb wants to go
-- each layer adds its want to desire

local function comeToYou( orb, c, desire )
    local hover = hoverDistance + math.sin( c.now * orb.breathSpeed + orb.bobPhase ) * breathAmount
    hover = hover - orb.curiosity * curiousPull * math.Clamp( c.stillFor / stillRamp, 0, 1 )
    if c.distance <= hover then return end

    desire:Add( c.toYou * math.Clamp( ( c.distance - hover ) / comeInRange, 0, 1 ) )

end

local function driftAround( orb, c, desire )
    local around = Vector( c.toYou.y, -c.toYou.x, 0 )
    if around:LengthSqr() < 0.0001 then return end -- right above or below you

    around:Normalize()
    desire:Add( around * orb.orbitSign * orb.orbitWeight )

end

-- only the nearest other orb matters
local function keepApart( orb, c, desire )
    local nearest = nil
    local nearestDistance = avoidDistance
    for _, other in ipairs( c.orbs ) do
        if other == orb then continue end

        local between = orb.pos:Distance( other.pos )
        if between < nearestDistance then
            nearest = other
            nearestDistance = between

        end
    end

    if not nearest then return end

    local away = orb.pos - nearest.pos
    if away:LengthSqr() < 0.01 then away = VectorRand() end -- exactly stacked, any way will do

    away:Normalize()
    desire:Add( away * ( 1 - nearestDistance / avoidDistance ) * avoidWeight )

end

-- the shy ones want out of the middle of your view
local shyCos = math.cos( math.rad( shyAngle ) )

local function slipOutOfView( orb, c, desire )
    if orb.shyness <= 0 or c.distance <= shyGiveUpDistance then return end

    local toOrb = -c.toYou
    local alignment = c.aim:Dot( toOrb )
    local inView = math.Clamp( ( alignment - shyCos ) / ( 1 - shyCos ), 0, 1 )
    if inView <= 0 then return end

    local outOfView = toOrb - c.aim * alignment
    if outOfView:LengthSqr() < 0.0025 then
        outOfView = c.right * orb.fleeSide -- right in the middle, no way is out, pick one

    end

    outOfView:Normalize()
    desire:Add( outOfView * inView * orb.shyness * shyWeight )

end

local function whereItWantsToGo( orb, c )
    -- in a wall, or out in the void, it keeps coming until its middle is out of it, however close that is
    -- nothing else gets a say, they'd push it deeper
    if terminator_Extras.glee_IsInWall( orb.pos ) then return c.toYou end

    local desire = Vector( 0, 0, 0 )
    comeToYou( orb, c, desire )
    driftAround( orb, c, desire )
    keepApart( orb, c, desire )
    slipOutOfView( orb, c, desire )

    if c.now < orb.pauseUntil then desire:Mul( 0.1 ) end
    if desire:LengthSqr() > 1 then desire:Normalize() end

    return desire

end

-- it eases toward the speed it wants, and goes through walls
local function move( orb, c, desire )
    local change = desire * orb.speed - orb.vel
    local mostItCanChange = orb.speed * acceleration * c.dt
    if change:Length() > mostItCanChange then
        change:Normalize()
        change = change * mostItCanChange

    end

    orb.vel = orb.vel + change
    orb.pos = orb.pos + orb.vel * c.dt

end

return function( slop )
    -- the orbs, and the same orbs as MyExtraModels entries. the entries table is kept as it is, it's what DrawMyExtraModels remembers them by
    local orbs = {}
    local entries = {}

    local stillFor = 0 -- seconds the player hasn't moved, the curious ones creep in
    local reveal = 0 -- 0 to 1, how much of them there is, from how scared you are

    -- bright, whatever the light is where it is
    local function drawBright( _host, prop, _realHost, flags )
        if reveal <= 0 then return end

        render.SetBlend( reveal )
        render.SuppressEngineLighting( true )
        prop:DrawModel( flags )
        render.SuppressEngineLighting( false )
        render.SetBlend( 1 )

    end

    local function drawStatic( _host, prop, _realHost, flags )
        local mats = shared.staticMats
        if #mats <= 0 or reveal <= 0 then return end

        render.SetBlend( reveal )
        render.SuppressEngineLighting( true )
        render.MaterialOverride( terminator_Extras.glee_FlashingLightsOn() and mats[math.random( #mats )] or mats[1] )
        prop:DrawModel( flags )
        render.MaterialOverride( nil )
        render.SuppressEngineLighting( false )
        render.SetBlend( 1 )

    end

    local function rollTrait( kind, name )
        local range = kind.traits and kind.traits[name] or defaultTraits[name]
        return math.Rand( range[1], range[2] )

    end

    local function secondsUntilNextSound( orb )
        local gap = orb.kind.secondsBetweenSounds or secondsBetweenSounds
        local multiplier = Lerp( orb.chattiness, chattyGapMultiplier[1], chattyGapMultiplier[2] )
        return math.Rand( gap[1], gap[2] ) * multiplier

    end

    local function secondsUntilRestless( orb )
        return math.Rand( 0.5, 1.5 ) * Lerp( orb.restlessness, restlessEverySeconds[1], restlessEverySeconds[2] )

    end

    local function rollSpin( orb, c )
        local pool = {}
        for _, mode in ipairs( spinModes ) do
            if mode.minSeverity <= c.severity and ( terminator_Extras.glee_FlashingLightsOn() or not mode.flashes ) then
                pool[#pool + 1] = mode

            end
        end

        orb.spinMode = shared.PickWeighted( pool )
        orb.spinData = {}
        orb.spinVel = Angle( 0, 0, 0 )
        orb.spinMode.roll( orb, c )

        local wait = Lerp( c.severity, secondsBetweenSpinRolls[1], secondsBetweenSpinRolls[2] )
        wait = wait * Lerp( orb.restlessness, 1.5, 0.6 ) * math.Rand( 0.6, 1.4 )
        orb.nextSpinRoll = c.now + wait

    end

    local function spawnOrb( eyePos )
        -- whichever face there are fewest of, so they're all here before any is here twice
        local counts = {}
        for _, orb in ipairs( orbs ) do
            counts[orb.kind] = ( counts[orb.kind] or 0 ) + 1

        end

        local fewest = {}
        local fewestCount = math.huge
        for _, kind in ipairs( kinds ) do
            local count = counts[kind] or 0
            if count < fewestCount then
                fewest = { kind }
                fewestCount = count

            elseif count == fewestCount then
                fewest[#fewest + 1] = kind

            end
        end

        local kind = fewest[math.random( #fewest )]

        local direction = Angle( 0, math.Rand( 0, 360 ), 0 ):Forward()
        local pos = eyePos + direction * math.Rand( spawnDistance[1], spawnDistance[2] ) + Vector( 0, 0, math.Rand( spawnHeight[1], spawnHeight[2] ) )

        local now = CurTime()

        local orb = {
            kind = kind,
            pos = pos,
            vel = Vector( 0, 0, 0 ),
            speed = math.Rand( speed[1], speed[2] ),
            bobPhase = math.Rand( 0, math.pi * 2 ),
            breathSpeed = math.Rand( breathSpeed[1], breathSpeed[2] ),
            orbitWeight = math.Rand( orbitWeight[1], orbitWeight[2] ),
            orbitSign = shared.RandomSign(),
            fleeSide = shared.RandomSign(), -- which way it slides when it's dead center
            pitch = math.random( 85, 115 ), -- its voice, it's the same every time it talks
            talkUntil = 0,
            pauseUntil = 0,
            ang = ( eyePos - pos ):Angle(),
            spinMode = spinModes[1], -- they arrive looking at you
            spinData = {},
            spinVel = Angle( 0, 0, 0 ),
            nextSpinRoll = now + math.Rand( 3, 8 ),
        }

        orb.shyness = rollTrait( kind, "shyness" )
        orb.curiosity = rollTrait( kind, "curiosity" )
        orb.chattiness = rollTrait( kind, "chattiness" )
        orb.restlessness = rollTrait( kind, "restlessness" )

        orb.nextSound = now + secondsUntilNextSound( orb )
        orb.nextRestless = now + secondsUntilRestless( orb )

        orb.entry = {
            model = orbModel,
            material = kind.material,
            scale = orbScale,
            pos = pos,
            ang = angle_zero,
            draw = kind.staticFrames and drawStatic or drawBright,
            -- the prop is made by DrawMyExtraModels, and only now do we have it to emit from
            initialize = function( _host, prop )
                orb.prop = prop

            end,
        }

        orbs[#orbs + 1] = orb
        entries[#entries + 1] = orb.entry

        huntersGlee_Notify( nil, { text = messages[math.random( #messages )], kind = "info", time = noteSeconds } )

    end

    slop.effect:Timer( "slop_spectators", secondsBetweenArrivals, 0, function()
        if not slop:IsAlive() then return end
        if #orbs >= spectatorsWanted( slop:GetRoundTime() ) then return end

        spawnOrb( slop.owner:EyePos() )

    end )

    local function getRestless( orb, now )
        if now < orb.nextRestless then return end
        orb.nextRestless = now + secondsUntilRestless( orb )

        if math.random( 2 ) == 1 then
            orb.orbitSign = -orb.orbitSign

        else
            orb.pauseUntil = now + math.Rand( 1, 3 )

        end
    end

    local function turn( orb, c )
        -- static looks the same turned any way, there's nothing to see
        if orb.kind.staticFrames then
            orb.ang = c.facing
            return

        end

        if c.now >= orb.nextSpinRoll then rollSpin( orb, c ) end

        orb.spinMode.step( orb, c )

    end

    local function talk( orb, now )
        if not IsValid( orb.prop ) or now < orb.nextSound or #orb.kind.sounds <= 0 then return end
        if reveal <= 0 then return end -- they wait to talk until you can see them

        local path = orb.kind.sounds[math.random( #orb.kind.sounds )]
        orb.prop:EmitSound( path, soundLevel, orb.pitch, soundVolume * reveal )

        local duration = SoundDuration( path )
        orb.talkUntil = now + duration
        orb.nextSound = now + duration + secondsUntilNextSound( orb )

    end

    slop.effect:Hook( "Think", "spectators", function()
        if #orbs <= 0 then return end
        if not slop:IsAlive() then return end

        local me = slop.owner
        local dt = FrameTime()
        local now = CurTime()
        local eyePos = me:EyePos()
        local shootPos = me:GetShootPos()

        if me:GetVelocity():LengthSqr() < 100 then
            stillFor = stillFor + dt

        else
            stillFor = 0

        end

        reveal = math.Clamp( slop:GetCortisol() / revealCortisol, 0, 1 )

        local severity = severityAt( slop:GetRoundTime() )
        local c = {
            dt = dt,
            now = now,
            eyePos = eyePos,
            aim = me:GetAimVector(),
            right = me:GetRight(),
            stillFor = stillFor,
            orbs = orbs,
            severity = severity,
            speedScale = Lerp( severity, spinSpeedScale[1], spinSpeedScale[2] ),
            -- distance, toYou and facing are the orb's own, set below
        }

        for _, orb in ipairs( orbs ) do
            if orb.pos:DistToSqr( shootPos ) < touchDistance * touchDistance then
                slop:AddCortisol( cortisolPerSecond * dt )

            end

            local toYou = eyePos - orb.pos
            c.distance = toYou:Length()

            if c.distance > 0.01 then
                c.toYou = toYou / c.distance
                getRestless( orb, now )
                move( orb, c, whereItWantsToGo( orb, c ) )

            end

            c.facing = ( eyePos - orb.pos ):Angle()
            turn( orb, c )
            talk( orb, now )

        end
    end )

    slop.effect:Hook( "PostDrawOpaqueRenderables", "spectators", function( drawingDepth, drawingSkybox )
        if drawingDepth or drawingSkybox then return end
        if #orbs <= 0 then return end

        if not slop:IsAlive() then return end

        local me = slop.owner
        local now = CurTime()
        local hostPos = me:GetPos()
        local hostAng = me:GetAngles()

        for _, orb in ipairs( orbs ) do
            local bob = math.sin( now * bobSpeed + orb.bobPhase ) * bobHeight
            local worldPos = orb.pos + Vector( 0, 0, bob )

            -- the entry is placed in the host's space, turned the way the Think hook decided
            local entry = orb.entry
            entry.pos, entry.ang = WorldToLocal( worldPos, orb.ang, hostPos, hostAng )

            -- it swells as it talks
            local swell = 0
            if now < orb.talkUntil then
                swell = talkPulse * math.abs( math.sin( now * talkPulseRate + orb.bobPhase ) )

            end

            entry.scale = orbScale * ( 1 + swell )

        end

        terminator_Extras.DrawMyExtraModels( me, entries, STUDIO_RENDER )

    end )

    -- the props are the host's, not the effect's, so they have to be taken away by hand
    slop.effect:AddTeardown( function()
        local me = slop.owner
        if not IsValid( me ) then return end

        table.Empty( orbs )
        table.Empty( entries )
        terminator_Extras.DrawMyExtraModels( me, entries, STUDIO_RENDER ) -- nothing to draw, it removes what it had

    end )
end
