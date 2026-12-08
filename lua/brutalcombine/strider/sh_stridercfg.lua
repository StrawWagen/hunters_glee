-- CREDIT https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
terminator_Extras = terminator_Extras or {}

-- every number you'd tune on the strider, grouped by what it changes
-- how it moves first, most of how it feels is Gait and Speed, start there
-- then how it fights, from Health down
-- then what it sounds and looks like, last, one function for each sound and effect
-- the legs' shapes, from the model, stay in sh_striderlegs.lua
-- saving this file reaches every strider file, they all read these same tables
local cfg = terminator_Extras.glee_StriderCfg or {}
terminator_Extras.glee_StriderCfg = cfg

-- refills the table in place, so a file holding it sees the new numbers
local function define( name, values )
    local tbl = cfg[name] or {}
    table.Empty( tbl )
    for key, value in pairs( values ) do tbl[key] = value end
    cfg[name] = tbl

end

-- how it steps, one value at each of these speeds, it slides between them, and holds past the ends
-- 0 is standing with nowhere to go, then its walk, then its run, a gallop, see Speed
-- add a speed, and every row gets a value there
define( "GaitSpeeds", { 0, 150, 300 } )
define( "Gait", {
    -- when a foot steps
    -- the resting spot keeps moving ahead with the body, so running this is most of a stride
    stepWhenThisFarFromRestingSpot = { 120, 120, 700 },
    -- a step it needn't take has to land this much cheaper, in units of distance, or it re-steps forever toward a resting spot with no footholds
    -- half the stride once, a gallop's stride locked its feet out of every early step, and it ran over them
    leastSavingsToStep = { 60, 60, 120 },
    -- a foot this close to stepping goes along with one already in the air, 1 never early, it's what makes a gallop
    stepWithOthersAtNeed = { 1, 1, 0.75 },
    followAfterShare = { 0, 0, 0.2 }, -- of the step of the last foot to lift, then the next follows, 0 together
    feetLiftedAtOnce = { 1, 1, 2 }, -- rounded, every foot up is a bound, only on ground gravity presses it into, see Body
    leavingFootHoldsBackAtStretch = { 0.82, 0.82, 0.94 }, -- of the leg's reach
    -- the feet are placed around where the body will be this long from now, never past where it's headed
    -- about how long a step takes, past that its resting spots ran out of reach and every foot stepped constantly
    planAheadSeconds = { 1.3, 1.3, 0.45 },
    landAheadSeconds = { 0, 0, 0.3 }, -- past that, of the body's velocity, where a foot lands ahead of its hip
    stanceWidth = { 1, 1, 1.2 }, -- times its natural stance

    -- how a step moves
    footSpeed = { 200, 300, 500 }, -- units a second, moving it speeds up to keep up with the body
    shortestStepSeconds = { 0.4, 0.4, 0.3 },
    longestStepSeconds = { 1.3, 1.3, 0.45 },
    liftHeight = { 104, 104, 140 },
    stabDistance = { 180, 20, 0 }, -- an impale standing, a tap walking, none running
    stillMovingAtLanding = { 0, 0, 1 }, -- 0 stops over the spot, 1 still speeding up
    pullOutSeconds = { 0.3, 0.1, 0.06 }, -- added to a step out of a grip, an impale takes more
} )

-- how fast it goes, and how it builds up to it
define( "Speed", {
    walkSpeed = 110,
    moveSpeed = 200,
    runSpeed = 650, -- calm it goes walk to move, angry or hurt, move to run
    momentumGainPerSecond = 0.4, -- about 2.5 seconds to full speed, everything in its favour
    momentumLossPerSecond = 1.5,
    calmMostMomentum = 0.45, -- calm, it never gets past this
    stopSeconds = 0.9, -- it needs this many seconds of its speed of firm clear ground ahead
    downhillStopRoom = 1, -- that much more room headed straight down, less headed up
    leastStopRoom = 0.3,
    clearAheadCheckSeconds = 0.25, -- how often it looks down the way ahead
} )

-- how a foot moves through a step
define( "Swing", {
    pullOutShare = 0.15, -- of the step, only a gripping or impaled foot pulls out
    pullOutPastDepth = 0,
    stabUnitsPerSecond = 400, -- on average
    mostStabShare = 0.35, -- of the step
    stabEasePower = 2,
    impaleEasePower = 3, -- harder at the end
    gripStabDistance = 50, -- a grip's, and a wall's or ceiling's
    impaleStabDistance = 180,
    impaleLiftHeight = 160, -- a shorter stab lifts less toward this
    kneeUpLean = 0.5, -- against out from the body, 1

    hurriedLiftHeight = 80, -- overstretched, folded or dangling, it goes now
    hurriedSpeedScale = 1.6,
    hurriedTimeScale = 0.7,
    footOutpacesBody = 1.25, -- the feet take turns, so each moves this much faster
    quickestStepSeconds = 0.15,
    impaleLeastSeconds = 0.75,
    impalePullOutScale = 3,

    -- picking its path, extra cost over the whole step
    bodyRadius = 80,
    nearBodyCost = 600,
    nearOwnHipCost = 600,
    legGap = 45,
    legsTouchingCost = 300,
    throughWorldCost = 400,
    offPathCostPerUnit = 0.5,
    liftHeightTries = { 1, 0.6, 1.6 }, -- of the lift it means, each with no side swing and either way
    leastSideSwing = 40,
    sideSwingOfStep = 0.3,
} )

-- where a foot steps to
define( "Foothold", {
    comfortableStretch = 0.82, -- of reach, a leg this stretched can still bend either way
    tooStretched = 0.98, -- of reach, the foot has to move
    tooFolded = 120, -- this close to its hip, the foot has to move
    clearOfBodyDistance = 60, -- this far out past its hip, a foot isn't under the body
    mostLandAheadOfReach = 0.5,
    footholdsChecked = 16, -- the cheapest this many get traced to
    retrySeconds = 0.3, -- found nowhere to go, it waits this long

    -- extra cost, in units of distance, so it only does these when nothing else will do
    aboveHipCost = { left = 0, right = 0, hind = 500 },
    overstretchCost = 200,
    underBodyCost = 200,

    -- a stepping foot can still change where it lands
    changeLandingDistance = 150, -- at the start of a step, shrinking to 0
    changeLandingSavings = 20, -- a new spot has to cost this much less
    changeLandingSeconds = 0.1, -- how often it looks
    lockedLastShare = 0.15, -- of the step, it never changes in the last of it

    gripAfterLandedSeconds = 0.2,
    outOfReachKeptAtSpeed = 40, -- the body coming toward it this fast, the foot's kept
} )

-- how a gripping or impaled foot holds, see legs.Grip and legs.Impale
define( "Grip", {
    -- holds, against a plain foothold's 1, depth, how far it's in, cost, what the brain pays to ask for it
    grip = { holds = 1.2, depth = 10, cost = 25 },
    impale = { holds = 1.8, depth = 40, cost = 75 },
    holdsFullyWithinDegrees = 45, -- of straight in, fading to nothing lying along the surface
} )

-- what the surface holds
define( "Surface", {
    leastHold = 0.2, -- under this, it doesn't hold at all
    floorHold = 1,
    wallHold = 0.75,
    ceilingHold = 0.25,
    gripStrength = 120, -- how far past its lowest a wall or ceiling can hold it up
    ceilingPullScale = 1,
    weakFootholdCost = 200, -- a foothold that holds nothing costs this much distance
    overFeetMargin = 40, -- this far inside its feet's edge, it's fully over them
} )

-- the body on its legs
define( "Body", {
    standingTall = 503, -- body to lowest foot, in the high idle
    lowestHeight = 180, -- off the surface under it, the legs can't hold it lower or higher
    highestHeight = 490,
    runningHeightAboveLowest = 140, -- flat out, a sprinter's crouch
    -- how tall it stands by how angry or hurt it is, half angry it's legs.ComfortHeight, see strider.SetUrgency
    calmBelowComfort = 40,
    angryAboveComfort = 80,
    crouchedStanceWidening = 0.6, -- the lower it stands, up to this much wider
    spawnHeight = 300,

    springStiffness = 56, -- a little over a bounce a second
    -- units a second its height eases, on top of a slope's worth while it moves across, standing a spot straight up or down from it was a jump
    leastHeightChangePerSecond = 80,
    calmDamping = 1, -- of critical, no bounce
    runningDamping = 0.4, -- every landing rebounds
    -- units a second, flat out, a leaving foot kicks it up, and on, the fling of a gallop
    pushOffUpKick = 150,
    pushOffForwardKick = 120, -- at most, it only ever kicks it up to the speed it means
    -- how quick the feet bring it to the speed it means, calm, and flat out, where a kick's carried through the stride
    calmFeetMatchPerSecond = 4,
    runningFeetMatchPerSecond = 1.5,
    mostSpeedUpPerSecond = 200, -- units a second, every second, the hardest its legs can push it on, the kicks are on top
    -- every foot up at once only where gravity presses it into its support this much, 1 flat ground, a bound off a wall is a fall
    allFeetUpPressedIn = 0.7,
    crawlSpeedFloor = 0.15, -- of its speed, it never quite stops

    hipStiffness = 273,
    hipDamping = 10,
    sidewaysStiffness = 80,
    sidewaysDamping = 10,
    liftedFootWeight = 180,
    landingBump = 0.035, -- per unit a second the foot hit at
    pushTilt = 0.0022,
    airSpinDrag = 1, -- per second, in the air, how fast a spin dies off

    -- weakened, its legs barely hold it, each takes over from its own above, see strider.SetWeak
    weakSpringStiffness = 30,
    weakDamping = 0.3, -- of critical, over calm and running
    weakHipStiffness = 140,
    weakHipDamping = 4,
    weakSidewaysStiffness = 40,
    weakSidewaysDamping = 4,
    weakLiftedFootWeight = 400,
    weakLandingBump = 0.07,
} )

-- how it turns
define( "Turn", {
    gentleTurnRate = 0.75, -- radians a second, per radian off
    strongTurnRate = 3,
    fastestTurn = math.pi, -- radians a second
    faceTravelFromSpeed = 200, -- slower than this, facing where it's going barely matters
    slowestStretchedTurn = 0.25, -- of full speed, stretched legs only slow it
    footBehindDegrees = 60, -- a foot this far behind its resting spot holds the turn for it to step
    slowestFootBehindTurn = 0.05,
    legThroughBodyFraction = 0.2,
    -- calm, it turns to look at someone like a turret, round level on its feet, then tips, angry it whips straight at them
    -- how far above and below level it looks at someone, degrees, by health segment, 1 nearly dead
    -- its anims are made for looking level, anyone past this it looks toward, from the edge, never down at its feet
    lookUp = { 90, 85, 75 },
    lookDown = { 90, 65, 45 },
    behindTieDegrees = 20, -- someone this near straight behind, it keeps turning round the way it already is
} )

-- picking where to go
define( "Route", {
    lookCellsOut = 3, -- spots it weighs, this many lattice cells out every way
    lookAheadSeconds = 0.6, -- of its speed, at speed
    spotsPerLook = 32, -- scattered out ahead, each look
    arrivedWithin = 30, -- this close to the spot it's heading for, it picks the next
    settleWithin = 100, -- this close to where it's headed, it settles there
    settleCheckSeconds = 0.5,
    failedLookRetrySeconds = 0.25, -- found nothing standable, or nothing built yet
    widestBraceShare = 0.6, -- of the way to as wide as the legs reach

    -- extra cost of a spot
    tooTallCostPerUnit = 1,
    tooLowCostPerUnit = 0.15,
    weakSurfaceCost = 400,
    notOverFeetCost = 60,
    gripPricedSpots = 3, -- the cheapest this many are priced with what gripping them costs too
} )

-- falling and landing
define( "Landing", {
    lookAheadSeconds = 2,
    lookStepSeconds = 0.1,
    -- coming down into the ground this fast, units a second
    softLandingSpeed = 350, -- the springs take it, no brace, every bound of a gallop lands like this
    hardLandingSpeed = 500, -- braces as wide and crouches as deep as it can
    deepestCrouchAboveLowest = 60,
    soonestReachSeconds = 0.15,
    latestReachSeconds = 0.675,
} )

-- a kick it didn't brace for, a blast, or its own cannon's shot, see strider.ApplyKick
-- how long it braces after is each kick's own, see Blast and Cannon
define( "Kick", {
    -- it braces after, as if for a shove this much of the kick's, less than for one it sees coming
    braceShare = 0.5,
    weakBraceShare = 0.2, -- weakened, see strider.SetWeak
} )

-- crouching to see under things
define( "Peek", {
    checkSeconds = 0.5,
    crouchStep = 30,
    holdSeconds = 5, -- npc_strider's
} )

-- how solid it is, everything bumps into its legs and body, see sv_stridersolid.lua
-- each piece is a box, wider at one end than the other, widths in units, across
define( "Solid", {
    thighWidthAtHip = 30,
    thighWidthAtKnee = 22,
    shinWidthAtKnee = 22,
    shinWidthAtFoot = 6, -- the spike's tip
    -- anyone a leg comes down on is shoved out of it, this fast, units a second
    shoveSpeed = 300,
} )

-- what its legs do to what they hit, see Contact in sv_stridersolid.lua, prop_sharpness's damage
-- along the shin, near the tip, it stabs, anything else clubs
define( "Stab", {
    leastSpeed = 150, -- a leg moving slower than this through something only pushes
    -- damage per unit a second past leastSpeed, a stab at ~600 is ~1350, a club at ~500 ~210
    stabSharpness = 3,
    clubSharpness = 0.6,
    stabCone = 0.75, -- how straight along the shin it has to be going, 1 dead along it
    tipLength = 60, -- up the shin from the foot, the point
    hitCooldown = 0.15, -- seconds, one leg hits one thing once
    mostFling = 700, -- a club throws them at the leg's speed, up to this

    -- what it steps on, see footholdCost in sv_striderlegs.lua, in units of distance
    underfootRadius = 800, -- who's weighed, this close to its body
    underfootMargin = 24, -- past their bounds, a foothold's on them
    onPreyCost = -250, -- it'll step this much further to stab them
    onAllyCost = 400, -- times how steady it stands, unsteady or enraged it steps where it must

    -- skewering, see Skewering in sv_striderlegs.lua, when is the hunt's clock, see Hunt
    skewerLeadSeconds = 0.5, -- at most this far ahead along how they're moving, it aims where they'll be as it lands
    skewerGroundBelow = 300, -- the ground under them, this far down from their middle, further and it doesn't try
    skewerRetrySeconds = 0.3, -- after one lands, before the next

    -- the skewered, see sh_striderskewer.lua
    stampSeconds = 0.5, -- dying this soon after a stab, their ragdoll's skewered
    skewerHealth = 4000, -- how much wear a pin takes before it lets go
    leastSkewer = 250, -- weakened by the pile under this, it doesn't take
    clientPile = 1.25, -- each already on that leg divides the next's health by this, client ragdolls aren't laggy
    serverPile = 2, -- a new one on the server divides those already there too
    drainPerSecond = 100,
    stretchDrain = 20, -- a second, per unit physics pulled it off the pin since the last frame
    lagDrain = 100, -- a second, per ms the server's physics takes past 5, or frame the client's under 30
    grip = 1500, -- units a second squared, the leg changing speed along its shin faster than this, they slide
    slideFriction = 4, -- a second, how quickly a slide stops
    -- of the shin, up from the foot, as far as they slide, at the knee it's widest, and they'd all heap at one spot
    -- see huntersglee_debug_striderskewer
    slideMostUp = 0.3,
    groundPush = 300, -- units a second, a pin in the ground is pushed up the shin
} )

-- how it's drawn
define( "Draw", {
    lowIdleHeight = 222, -- body off its lowest foot in the low idle, the high idle's is standingTall, they blend between
    leanOffLiftedFoot = 9,
    mostLean = 14,
    ballGunYawPerSecond = 360, -- npc_strider's, it snaps on, following the stitch walking in
    ballGunPitchPerSecond = 180,
    kneeSteadyBelow = 0.35, -- a knee bend this close to along the leg, by sine, leans on last frame's so it can't flip
    landingEasePerSecond = 25, -- a stepping foot's new landing eases in, or it'd jump
    sinkEasePerSecond = 12,
} )

-- its legs carving through the world as they're drawn, see cl_striderscrape.lua
define( "Scrape", {
    carveEvery = 24, -- units along a surface a leg's cut, a shower of debris each
    -- a gouge, a multiple of carveEvery, decals are capped map wide, at 24 a strider tearing through a building wiped every other decal in seconds
    holeEvery = 48,
    mostPerFrame = 1, -- showers, per place it's cutting, a leg teleported across a wall would throw hundreds
    leastCarveSpeed = 150, -- slower, it's only pressing, nothing's thrown
    fastestCarve = 1500, -- this fast and up, the biggest showers
    footOwnsWithin = 60, -- of where a step left or lands, the footstep's debris is that, see strider.FootstepFX
} )

-- how much it costs the server
define( "Cost", {
    thinkSeconds = 0.05,
    scoringSecondsPerThink = 0.002, -- per strider, scoring the spots it'll weigh next
    buildSecondsPerTick = 0.003, -- shared by every strider
} )

--[[------------------------------------
    How it fights
    a table of three is by health segment, 1 nearly dead, see combine.HealthSegment
--------------------------------------]]

-- set when it spawns, by who's online then, ~25k with ten players
define( "Health", {
    baseHealth = 5000,
    healthPerPlayer = 500,
} )

-- the rest of how it's hurt is the combine heavies', see combine.DamageCfg
define( "Damage", {
    maxPerHit = 600,
    hitCooldown = 0.1, -- after a hit lands, nothing does for this long
} )

-- what a blast does to it
define( "Blast", {
    -- npc_strider's, only a blast stronger than this, this close to its body, hurts it, its legs are never targets
    leastDamage = 50,
    hurtsWithin = 200,
    -- every blast throws it, by its damage where it reached it, from the nearest part of it
    pushPerDamage = 0.75, -- how fast the body's thrown, units a second
    mostPush = 300,
    rockPerDamage = 1, -- how fast that part's thrown, it spins
    mostRock = 250,
    braceSeconds = 4, -- it braces after, easing off over this long, see Kick
} )

-- every hit banks spite, the rest is the combine heavies', see combine.SpiteCfg
define( "Spite", {
    furiousAt = 2500, -- as angry as it gets, see hunt.Urgency
    -- hurt enough, with this banked, it stops picking by who's nearest
    -- and goes for whoever's hurt it, seen or not
    rageAt = 4000,
    rageUntil = 1000, -- spent down under this, it calms down
    rageRerollEvery = 4,
    cannonAt = 2000, -- it's owed a cannon shot now, see guns.OweCannon, and it'll take it up close
    -- what fighting back spends
    perBurst = 100,
    perCannon = 1500,
    -- what a hit banks, per damage, more nearly dead, in the bottom third of its health
    gainPerDamage = 1.5,
    nearlyDeadGainPerDamage = 2.5,
} )

-- who it notices, and how long it remembers them
define( "Senses", {
    forgetUnseenAfterSeconds = 37,
    furthestFight = 8000, -- it never picks a fight further off
    lookAroundSeconds = 0.5, -- for someone better, and rockets
    notPlayerDistanceScale = 2, -- everyone but players seems this much further off
    rocketNoticeDistance = 3000,
    rocketStraightAtIt = 0.8, -- 1 dead on
    -- learning rockets, see sv_striderrockets.lua
    rocketSuspectRadius = 64, -- what was this close to a blast, moving, and gone the tick after, was the rocket
    rocketLeastSpeed = 300, -- slower than this, it's no rocket, and one it's learned isn't coming
    leadSeconds = 1.5, -- of their velocity, where they're headed
} )

-- what it does about who it's hunting
define( "Hunt", {
    -- walking straight over prey
    stompLineUpRadius = 1500, -- prey this far from its target can be lined up with it
    stompWidth = 200, -- a line passing this close to someone goes over them
    stompPastBy = 400, -- so it doesn't stop on them
    -- it holds a line until it's this close to its end, or this long, then picks the next
    stompLineDoneWithin = 250,
    stompLineSeconds = 4,

    -- since it last saw them, then it stops searching where it did, and homes in on where they are
    searchSeconds = 90,
    -- lost them this long, not seen, nor near enough its feet go for them, it stops poking where they were and circles wide
    backOffAfterSeconds = 10,
    -- this many it'd fight this close to the target, it's worth the cannon now, the gunship's crowd, the target counts
    crowdRadius = 1250,
    crowdCount = 2,
    groupCount = 3, -- worth circling rather than walking into
    bigSize = 250, -- corner to corner, a player's ~85
    -- a vehicle whose driver, or itself, is higher off the ground than this, a mech, a truck, it can't tower over or stab them, it keeps back
    -- lower, a car, a buggy, it walks straight in, measured every lowSeatCheckSeconds
    lowSeatHeight = 100,
    lowSeatCheckSeconds = 1.5,
    quietGunSeconds = 4, -- duelling, its ball gun quiet this long, they're owed the cannon, the gunship's

    soundCheckedWithin = 300,
    alertNewTargetFurtherThan = 1000, -- from the last one, the e2's, closer it's a switch
    idleCallSeconds = { 8, 20 }, -- nobody to hunt, it calls out every so often, between these

    -- this many of its hardest hits from death, it's weakened, see hunt.Weakened
    -- its legs barely hold it, it slows to a calm walk, and every shot it gets goes into the cannon
    weakenedWithinHits = 1,

    -- badly hurt, its hips spark as its feet lift and land, a chance each, see cl_striderscrape.lua
    sparkBelowHealth = 1 / 3, -- of its health
    sparkChance = 0.33,
    weakSparkChance = 0.9,
    groanChance = 0.05, -- a decide
    huntCallAfterSeconds = 1, -- out of sight this long, it calls the hunt
    unseenPace = 0.3, -- after someone it can't see, its pace goes up this much, see hunt.Pace, 1 was 2.7 times as fast the moment they broke sight

    decideSeconds = 0.3, -- the ball gun fires between

    -- hurt, it acts a third of its health worse for this long, see hunt.Hurt, the more hurt the longer
    stungSeconds = { 30, 10, 5 },

    -- bob and weave, fighting and this hurt, it flips between crouched and tall, see strider.SetWeave, the e2's 75% health
    weaveAboveHurt = 0.25,
    -- the e2's, its health left times this, between these
    weaveSecondsPerHealth = 5,
    weaveSeconds = { 0.5, 6 },

    tauntAfterKillSeconds = 3, -- a leg kills someone, it taunts this long after, the e2's

    -- skewering, it stabs at whoever it's after for a while, then lets them be, calm to angry, see skewerTarget
    skewerForSeconds = { 2, 8 },
    skewerGapSeconds = { 15, 4 }, -- after one's over, before the next

    -- enraged, it warns its own off, npcs flee a danger hint
    dangerUnderSeconds = 0.5, -- under its body, this often
    dangerUnderRadius = 600,
    dangerStepRadius = 250, -- where each step lands, as it starts
} )

-- where it heads while it circles someone, see sv_striderorbit.lua
define( "Orbit", {
    -- close enough its ball gun's shooting down at them, far enough the cannon never catches itself
    duelRadius = 1400,
    -- however much it's shrunk, past the cannon's closest, or an owed shot never goes
    duelMinRadius = 900,
    -- lost them, it circles where it last saw them, tight enough to look round corners
    searchRadius = 700,

    baseAngle = 60, -- degrees off the line to the center, 90 is tangent
    angleCorrection = 30, -- too far, turn in this much more, too close, turn out to tangent
    sweetBand = 200, -- this close to the radius, no correction

    carrotDist = 900,
    sightCheckDist = 1100, -- can the center see this far along the heading, or will it lose them
    momentum = 0.4, -- how much of its current heading the carrot keeps
    carrotInterval = 1.8,
    -- nothing this far under where it's heading, it's over the void, it swings round the other way
    voidDepth = 3000,

    -- the radius shrinks where it keeps losing sight or walking off the world, and recovers out in the open
    radiusShrinkObscured = 0.85,
    radiusShrinkBlocked = 0.9,
    radiusRecover = 1.05,
    radiusMinMul = 0.4,
} )

-- the ball gun under its head, bursts that walk in onto them
define( "BallGun", {
    shots = { 20, 15, 12 }, -- a burst
    burstGapSeconds = { 0, 1.6, 2.2 }, -- nearly dead, it never stops, the e2's EnableAggressiveBehavior
    shotSeconds = 0.1,
    lookAgainSeconds = 0.3, -- nobody to shoot, it looks for someone this often
    lockOnSeconds = 0.6, -- the head turning onto someone new, it holds fire
    -- a cheat, it shoots this many times further round than the head turns, the rounds leave a barrel that isn't pointing there
    aimConeBreakCheat = 1.25,
    -- a burst opens this far beside them, and this far under, and walks in, npc_strider's stitching
    stitchSide = { 60, 120 },
    stitchUnder = { 80, 200 },
    -- someone it lost this recently, it shoots up where they went, over their head and to the side, never on them
    suppressSeconds = 2.5,
    suppressOver = { 160, 240 },
    suppressSide = 120,
    -- mid burst, someone gone behind cover, deeper than this behind what's in the way, it's lost them, the burst ends
    -- nearer, it keeps shooting where it last saw them, the cover takes it
    lostDeeperThan = 100,
    damage = 18, -- the e2's strider dealt 3x
    spread = 0.035,
    range = 4000,
} )

-- the warp cannon, the whole table goes to glee_warpcannon
define( "Cannon", {
    -- when it's owed a shot
    -- seconds of duelling, the e2's 45 healthy, 24 hurt, and the gunship's clock gets quicker with every third it loses
    duelSecondsPerShot = { 20, 32, 45 },
    -- a reason to shell them sooner than the clock never makes one due this soon after the last
    -- a crowd that stays a crowd would have it firing every time it could
    soonestAfterShotSeconds = { 8, 12, 16 },
    -- lost a shot it committed to, it doesn't commit again for this long, the e2 only looked again on its 3 second tick
    -- every decide, the telegraph would stutter on someone ducking in and out of cover
    retrySeconds = 3,

    -- lining it up
    -- npc_strider faces them, holds a brace once it's square, charges, then stays planted to recover
    -- ours holds until its feet are impaled too, at least braceSeconds
    -- the hold counted from committing, while it was still turning, and the shot came too fast
    squareWithinDegrees = 8,
    squareUpGiveUpSeconds = 5, -- committed and not square by then, the shot's still owed, it tries again
    braceSeconds = 1,
    impaledFeetToFire = 2, -- driven all the way in, it impales all three, but charges once this many are
    braceGiveUpSeconds = 4, -- squared up, its feet still aren't in
    recoverSeconds = 1,
    staleSightingSeconds = 3, -- what it saw this long ago is too stale to start a shot on
    closest = 600, -- closer is stomping range, see guns.CannonInRange
    furthest = 5000,
    aimWithinDegrees = 35, -- of the way it points, it can still put a shot
    landWithin = 300, -- of them, or it's no shot

    -- glee_warpcannon reads these by name
    prefireTime = 1.25, -- c_strider.cpp's own
    turnRate = 25, -- degrees a second, charging, it swings like a turret toward where they'll be
    maxLead = 4, -- out of sight, it keeps leading them from where it last saw them, this many seconds at most
    hitDamage = 500, -- dissolve, to whatever it hits directly
    hitForce = 50000,
    blastMagnitudes = { 455, 227 }, -- env_explosions, radius is 2.5x

    -- the shot throws the body back along it, its feet dug in, the springs take it
    recoilKick = 500,
    -- and rocks it back, how fast the muzzle's thrown, the hips ring it back to where it means to face
    recoilRock = 300,
    recoilBraceSeconds = 2, -- it braces after, easing off over this long, see Kick
} )

--[[------------------------------------
    What it sounds and looks like
    every sound and effect it makes, one function per thing that happens, tweak them here
    a sound is there to tell the player something, see strider_lessons.md
--------------------------------------]]

-- hl2's, the debris a step throws, see stepDebris, both realms need the file
game.AddParticles( "particles/impact_fx.pcf" )

-- both realms, the server plays nearly all of these, the client its legs tearing through walls, see strider.ScrapeFX
local strider = terminator_Extras.glee_Strider or {}
terminator_Extras.glee_Strider = strider

local function pickFrom( value )
    if istable( value ) then return value[math.random( #value )] end
    return value

end

-- one of a sound script's files, and its level, pitch and volume, any random ones picked
-- a raw path isn't a script, it comes back as is, at level 75, pitch 100
local function soundOf( name )
    local props = sound.GetProperties( name )
    if not props then return name, 75, 100, 1 end

    local pitch, volume = props.pitch or 100, props.volume or 1
    if istable( pitch ) then pitch = math.random( pitch[1], pitch[2] ) end
    if istable( volume ) then volume = math.Rand( volume[1], volume[2] ) end
    return pickFrom( props.sound ), props.level or 75, pitch, volume

end

-- a sound script played on an entity ignores the level, pitch and channel it's given, so its files are played raw
-- opts, any of level, pitch, volume, over the script's, channel, and at, a position, played there on the world, so it outlives the strider
-- the engine sends it only to players in earshot of where it plays, opts.everyone, to every player it could be hunting, wherever they are
-- everyone is for its showpieces and unmissable cues only, every sound sent everywhere is noise
local function play( ent, name, opts )
    local file, level, pitch, volume = soundOf( name )
    level, pitch, volume = opts.level or level, opts.pitch or pitch, opts.volume or volume
    local channel = opts.channel or CHAN_AUTO
    local filter = opts.everyone and terminator_Extras.recipFilterAllTargetablePlayers() or nil
    if opts.at then
        EmitSound( file, opts.at, 0, channel, volume, level, SND_NOFLAGS, pitch, 0, filter )
        return

    end
    ent:EmitSound( file, level, pitch, volume, channel, SND_NOFLAGS, 0, filter )

end

-- an effect from the server only reaches players in earshot of its origin, so every one sets its origin
-- filter, a RecipientFilter, when that isn't who should see it
local function effect( name, data, filter )
    util.Effect( name, data, true, filter )

end

--[[------------------
    Its legs
--------------------]]

-- how hard a foot hits, units a second, a walking step's stab ~800, an impale ~2000, a running foot glancing in at its swing's speed
local softestStep = 300
local hardestStep = 2000
-- amplitude, the softest step, the hardest, within stepShakeRadius, npc_strider's every step is 4
-- climbing to the hardest on hard squared, or a gallop never stops shaking
local stepShake = { 1, 4 }
local stepShakeRadius = 1000

-- puffs out along the ground, npc_strider's 3, evenly round, lifting a quarter, read as a perfect circle
-- so each is knocked off its share of the way round, off the foot, and sized and lifted its own
local fewestPuffs = 2 -- the softest step
local mostPuffs = 6 -- the hardest
local puffTurnJitter = 0.35 -- of the gap between puffs, either way
local puffLift = { 0.1, 0.5 }
local puffSize = { 4, 14 } -- the softest step, the hardest
local puffSizeJitter = { 0.6, 1.4 }
local puffOffFoot = 20

-- two unit directions along a surface facing normal, square to it and each other
local function surfaceAxes( normal )
    local across = normal:Cross( math.abs( normal.z ) < 0.9 and Vector( 0, 0, 1 ) or Vector( 1, 0, 0 ) )
    across:Normalize()
    return across, normal:Cross( across )

end

-- dust out along whatever it landed on, a floor, a wall or a ceiling, more and bigger the harder it hit
-- times, how many times a footstep's puffs, nil for a footstep, more for a leg tearing through a wall
-- more, never bigger, WheelDust's scale throws it further and faster too, doubled it was a ring hundreds wide, gone in a blink
local function stepDust( pos, normal, hard, times )
    local across, side = surfaceAxes( normal )
    local puffs = math.Round( Lerp( hard, fewestPuffs, mostPuffs ) * ( times or 1 ) )
    local gap = 2 * math.pi / puffs
    local turn = math.Rand( 0, 2 * math.pi )
    for puff = 1, puffs do
        local angle = turn + ( puff + math.Rand( -puffTurnJitter, puffTurnJitter ) ) * gap
        local out = across * math.cos( angle ) + side * math.sin( angle )
        local dir = out + normal * math.Rand( puffLift[1], puffLift[2] )
        dir:Normalize()

        local dust = EffectData()
        dust:SetOrigin( pos + normal * 8 + out * math.Rand( 0, puffOffFoot ) )
        dust:SetNormal( dir )
        dust:SetScale( Lerp( hard, puffSize[1], puffSize[2] ) * math.Rand( puffSizeJitter[1], puffSizeJitter[2] ) )
        effect( "WheelDust", dust )

    end
end

-- debris off whatever it hit, hl2's impact particles, each sprays out along where it's pointed, so they fan out round the foot
-- the bullet impacts' own debris played a gunshot's hit sound every one
local fewestBursts = 1 -- the softest step
local mostBursts = 4 -- the hardest
local burstSpread = 0.8 -- how far each leans off straight out the normal, 1 is 45 degrees

local debrisOf = {
    [MAT_CONCRETE] = "impact_concrete",
    [MAT_TILE] = "impact_concrete",
    [MAT_DIRT] = "impact_dirt",
    [MAT_SAND] = "impact_dirt",
    [MAT_GRASS] = "impact_dirt",
    [MAT_SNOW] = "impact_dirt",
    [MAT_FOLIAGE] = "impact_dirt",
    [MAT_WOOD] = "impact_wood",
    [MAT_METAL] = "impact_metal",
    [MAT_GRATE] = "impact_metal",
    [MAT_VENT] = "impact_metal",
    [MAT_COMPUTER] = "impact_computer",
    [MAT_ANTLION] = "impact_antlion",
    [MAT_ALIENFLESH] = "impact_antlion",
}
local plainDebris = "impact_concrete"
for _, name in pairs( debrisOf ) do PrecacheParticleSystem( name ) end

-- what some materials throw on top of their debris
local materialExtras = {
    [MAT_METAL] = "MetalSpark",
    [MAT_GRATE] = "MetalSpark",
    [MAT_VENT] = "MetalSpark",
    [MAT_GLASS] = "GlassImpact",
    [MAT_FLESH] = "BloodImpact",
    [MAT_BLOODYFLESH] = "BloodImpact",
}

-- bursts of mat's debris sprayed out of a surface facing normal, and whatever that material throws on top
local function debrisBurst( pos, normal, mat, bursts, hard )
    local across, side = surfaceAxes( normal )
    local debris = debrisOf[mat] or plainDebris
    for _ = 1, bursts do
        local angle = math.Rand( 0, 2 * math.pi )
        local out = normal + ( across * math.cos( angle ) + side * math.sin( angle ) ) * math.Rand( 0, burstSpread )
        ParticleEffect( debris, pos, out:Angle() )

    end

    local extra = materialExtras[mat]
    if not extra then return end
    local data = EffectData()
    data:SetOrigin( pos )
    data:SetNormal( normal )
    data:SetScale( Lerp( hard, 1, 3 ) )
    effect( extra, data )

end

local function stepDebris( ent, pos, normal, hard )
    -- past its own shin, see sv_stridersolid.lua
    local tr = util.TraceLine( { start = pos + normal * 16, endpos = pos - normal * 16, mask = MASK_SOLID, filter = ent } )
    if not tr.Hit or tr.HitSky then return end
    debrisBurst( tr.HitPos, normal, tr.MatType, math.Round( Lerp( hard, fewestBursts, mostBursts ) ), hard )

end

--[[---
    strider.FootstepFX
    @desc A foot landing, the harder it hit the louder, deeper, dustier and shakier, the hardest is the sound script as it is.
    @param ent Entity
    @param pos Vector, where it landed
    @param normal Vector, the surface it landed on
    @param hitSpeed number, how fast it hit, see legs.LandSpeed
---]]
function strider.FootstepFX( ent, pos, normal, hitSpeed )
    local hard = math.Clamp( ( hitSpeed - softestStep ) / ( hardestStep - softestStep ), 0, 1 )
    local _, level, pitch, volume = soundOf( "NPC_Strider.Footstep" )
    play( ent, "NPC_Strider.Footstep", {
        at = pos,
        level = Lerp( hard, level - 25, level ),
        pitch = Lerp( hard, pitch * 1.1, pitch ),
        volume = Lerp( hard, volume * 0.4, volume ),
        channel = CHAN_STATIC,
    } )

    stepDust( pos, normal, hard )
    stepDebris( ent, pos, normal, hard )

    util.ScreenShake( pos, Lerp( hard * hard, stepShake[1], stepShake[2] ), 1, 0.5, stepShakeRadius )
    local ropes = EffectData()
    ropes:SetOrigin( pos )
    ropes:SetMagnitude( 150 * hard )
    ropes:SetRadius( 1200 )
    effect( "ShakeRopes", ropes )

end

-- a stab shorter than this is a walking tap, it'd whoosh every step
local quietestStab = 60

--[[---
    strider.StabFX
    @desc A foot starting to stab in, a warning it's about to come down here.
    @param ent Entity
    @param pos Vector, where the stab starts, over where it lands
    @param length number, how far it stabs
---]]
function strider.StabFX( ent, pos, length )
    if length < quietestStab then return end
    play( ent, "NPC_Strider.Whoosh", { at = pos, channel = CHAN_STATIC } )

end

--[[---
    strider.CreakFX
    @desc A foot held overstretched, its leg straining.
    @param ent Entity
    @param pos Vector, the foot
---]]
function strider.CreakFX( ent, pos )
    play( ent, "NPC_Strider.Creak", { at = pos, channel = CHAN_STATIC } )

end

-- a leg carving through the world, a shower of it, the air filling with dust, see cl_striderscrape.lua
local scrapeBursts = { 3, 12 } -- the slowest carve, the fastest
local scrapePuffsTimes = 2 -- a footstep's puffs
local scrapeSoundSeconds = 0.15 -- one tearing sound and shake per strider this often, they'd stack into a drone
local scrapeVolume = 0.6 -- under its own sounds, at full it drowned them out
local scrapeShake = { 5, 15 } -- amplitude, the slowest carve, the fastest, within scrapeShakeRadius
local scrapeShakeRadius = 1000
-- the gunshot holes, scaled up into gouges, the boomer's util.DecalEx
-- a plain util.Decal is bullet hole sized, a line of them read as a stitch, not a leg tearing through
local holeScale = { 2, 5 } -- the slowest carve, the fastest
local holeJitter = { 0.8, 1.2 }
local decalOf = {
    [MAT_WOOD] = "Impact.Wood",
    [MAT_METAL] = "Impact.Metal",
    [MAT_GRATE] = "Impact.Metal",
    [MAT_VENT] = "Impact.Metal",
    [MAT_GLASS] = "Impact.Glass",
    [MAT_DIRT] = "Impact.Sand",
    [MAT_SAND] = "Impact.Sand",
    [MAT_GRASS] = "Impact.Sand",
    [MAT_SNOW] = "Impact.Sand",
}
local plainDecal = "Impact.Concrete"
local sandDecal = "Impact.Sand"
local sandScale = 1.15 -- of the gouge, it's mostly a soft divot, it spreads past the hole
-- a building's wallpaper and plaster can be dirt, its walls are still concrete under it, a cliff's only dirt
local wallBelowZ = 0.7 -- a surface's normal z under this is a wall or a ceiling
-- { path with %d for which, the first, the last }
local tearOf = {
    [MAT_WOOD] = { "physics/wood/wood_plank_break%d.wav", 1, 4 },
    [MAT_METAL] = { "physics/metal/metal_box_break%d.wav", 1, 2 },
    [MAT_GRATE] = { "physics/metal/metal_box_break%d.wav", 1, 2 },
    [MAT_VENT] = { "physics/metal/metal_box_break%d.wav", 1, 2 },
    [MAT_GLASS] = { "physics/glass/glass_sheet_break%d.wav", 1, 3 },
}
local plainTear = { "physics/concrete/concrete_break%d.wav", 2, 3 }

-- [decal name] = its material, looked up the first time it's needed, false if it has none
local holeMaterials = {}
local white = Color( 255, 255, 255 )

-- decal name, a bullet hole's, scale times its size, give or take holeJitter
-- spun, turned any which way, DecalEx's normal is which way the decal's width runs, given the surface's own they all come out turned the same way
local function holeDecal( name, pos, normal, scale, spun )
    local material = holeMaterials[name]
    if material == nil then
        local path = util.DecalMaterial( name )
        material = path and Material( path ) or false
        if material and material:IsError() then material = false end
        holeMaterials[name] = material

    end
    if not material then return end
    local way = normal
    if spun then
        local turned = normal:Angle()
        turned:RotateAroundAxis( normal, math.Rand( 0, 360 ) )
        way = turned:Right()

    end
    util.DecalEx( material, game.GetWorld(), pos, way, white, scale * math.Rand( holeJitter[1], holeJitter[2] ), scale * math.Rand( holeJitter[1], holeJitter[2] ) )

end

-- sand and metal are never spun, their normal maps are lit from one side, spun the light came from everywhere
local unspun = {
    [sandDecal] = true,
    ["Impact.Metal"] = true,
}

-- a gouge scale times a bullet hole, client only
-- dirt on a wall, not a displacement, gets concrete over its sand
local function gouge( pos, normal, mat, scale, displacement )
    local name = decalOf[mat] or plainDecal
    if name ~= sandDecal then
        holeDecal( name, pos, normal, scale, not unspun[name] )
        return

    end
    holeDecal( sandDecal, pos, normal, scale * sandScale, false )
    if not displacement and normal.z < wallBelowZ then holeDecal( plainDecal, pos, normal, scale, true ) end

end

-- its own armoured hide hitting something, mixed under whatever that sounds like
local function hideImpact( ent, pos )
    play( ent, "physics/flesh/flesh_strider_impact_bullet" .. math.random( 1, 3 ) .. ".wav", { at = pos, level = 85, channel = CHAN_STATIC } )

end

--[[---
    strider.ScrapeFX
    @desc A leg carving through the world, client only, see cl_striderscrape.lua.
    @param ent Entity
    @param scrape table
        pos, Vector, where it's going through the surface
        normal, Vector, the surface's, out the side the leg's on
        mat, number, MAT_, the surface's
        displacement, bool, the surface is one
        hard, number, 0 to 1, how fast it's carving, a leg punching through is 1
        holed, bool, gouge a hole here too, they're spaced further apart than the showers, every one eats into the map's decals
        starts, bool, the leg's just broken into the surface
---]]
function strider.ScrapeFX( ent, scrape )
    local pos, normal, mat, hard = scrape.pos, scrape.normal, scrape.mat, scrape.hard
    debrisBurst( pos, normal, mat, math.Round( Lerp( hard, scrapeBursts[1], scrapeBursts[2] ) ), hard )
    stepDust( pos, normal, hard, scrapePuffsTimes )
    if scrape.holed then gouge( pos, normal, mat, Lerp( hard, holeScale[1], holeScale[2] ), scrape.displacement ) end
    if scrape.starts then hideImpact( ent, pos ) end

    if CurTime() < ( ent.glee_StriderNextScrapeSound or 0 ) then return end
    ent.glee_StriderNextScrapeSound = CurTime() + scrapeSoundSeconds
    local tear = tearOf[mat] or plainTear
    play( ent, string.format( tear[1], math.random( tear[2], tear[3] ) ), {
        at = pos,
        level = Lerp( hard, 75, 95 ),
        pitch = math.random( 85, 105 ),
        volume = scrapeVolume,
        channel = CHAN_STATIC,
    } )
    -- only the local player's, it's their view of the leg tearing through
    util.ScreenShake( pos, Lerp( hard, scrapeShake[1], scrapeShake[2] ), 5, 0.4, scrapeShakeRadius )

end

local footprintScale = { 5, 10 } -- a plain step, an impale

local footprintTrResult = {}
local footprintTrData = { mask = MASK_SOLID_BRUSHONLY, output = footprintTrResult }

--[[---
    strider.FootprintFX
    @desc Where a step landed, a gouge, bigger the deeper the foot went in. Client only, the server can't scale a decal, see cl_striderscrape.lua.
    @param pos Vector, where it landed
    @param normal Vector, the surface it landed on
    @param depth number, 0 a plain step, to 1 an impale
---]]
function strider.FootprintFX( pos, normal, depth )
    footprintTrData.start = pos + normal * 16
    footprintTrData.endpos = pos - normal * 16
    util.TraceLine( footprintTrData )
    if not footprintTrResult.Hit or footprintTrResult.StartSolid or footprintTrResult.HitSky then return end
    gouge( footprintTrResult.HitPos, footprintTrResult.HitNormal, footprintTrResult.MatType, Lerp( depth, footprintScale[1], footprintScale[2] ), footprintTrResult.DispFlags ~= 0 )

end

--[[---
    strider.HitFX
    @desc A leg hit something, see Contact in sv_stridersolid.lua.
    @param ent Entity
    @param thing Entity, what it hit
    @param pos Vector, where
    @param dir Vector, unit, the way the leg was going
    @param stabbed bool, a stab, not a club
---]]
function strider.HitFX( ent, thing, pos, dir, stabbed )
    local bleeds = ( thing:GetBloodColor() or -1 ) >= 0
    local path
    if bleeds then
        path = stabbed and "ambient/machines/slicer" .. math.random( 1, 4 ) .. ".wav" or "physics/body/body_medium_impact_hard" .. math.random( 1, 6 ) .. ".wav"

    else
        path = "physics/metal/metal_solid_impact_hard" .. math.random( 1, 5 ) .. ".wav"

    end
    play( ent, path, { at = pos, level = 85, channel = CHAN_STATIC } )
    hideImpact( ent, pos )
    if not bleeds then return end

    local blood = EffectData()
    blood:SetOrigin( pos )
    blood:SetNormal( -dir )
    blood:SetColor( thing:GetBloodColor() )
    blood:SetScale( stabbed and 10 or 6 )
    effect( "BloodImpact", blood )

end

--[[------------------
    Its voice
--------------------]]

--[[---
    strider.TargetSpottedFX
    @desc It's onto someone new, or the same one well away from where it last had them.
    @param ent Entity
---]]
function strider.TargetSpottedFX( ent )
    play( ent, "NPC_Strider.Alert", { channel = CHAN_VOICE, everyone = true } )

end

--[[---
    strider.TargetSwitchFX
    @desc It's turned from one to someone near them, it's looking at you now, not that it's noticed you.
    @param ent Entity
---]]
function strider.TargetSwitchFX( ent )
    play( ent, "NPC_Strider.Alert", { pitch = math.random( 125, 135 ), volume = 0.6, channel = CHAN_VOICE } )

end

--[[---
    strider.HuntCallFX
    @desc It's lost a threat and is looking, so they know it is.
    @param ent Entity
---]]
function strider.HuntCallFX( ent )
    play( ent, "NPC_Strider.Hunt", { channel = CHAN_VOICE, everyone = true } )

end

--[[---
    strider.IdleFX
    @desc Nobody to hunt, now and then it calls out, so they know where it is, and that it hasn't noticed them.
    @param ent Entity
---]]
function strider.IdleFX( ent )
    play( ent, "NPC_Strider.Hunt", { pitch = math.random( 85, 95 ), volume = 0.5, channel = CHAN_VOICE } )

end

--[[---
    strider.TauntFX
    @desc Its legs killed someone, a while after it calls out over them, the e2's taunt.
    @param ent Entity
---]]
function strider.TauntFX( ent )
    play( ent, "NPC_Strider.Hunt", { channel = CHAN_VOICE, everyone = true } )

end

local painEverySeconds = 1.5

--[[---
    strider.PainFX
    @desc It took damage, so they know it landed, no more often than painEverySeconds.
    @param ent Entity
---]]
function strider.PainFX( ent )
    if CurTime() < ( ent.glee_StriderNextPain or 0 ) then return end
    ent.glee_StriderNextPain = CurTime() + painEverySeconds
    play( ent, "NPC_Strider.Pain", { channel = CHAN_VOICE } )

end

--[[---
    strider.HurtSparksFX
    @desc Badly hurt, a spark off a failing hip, the next rocket might be the one. Client only, see cl_striderscrape.lua.
    @param pos Vector, the hip
---]]
function strider.HurtSparksFX( pos )
    local sparks = EffectData()
    sparks:SetOrigin( pos )
    sparks:SetNormal( VectorRand() )
    sparks:SetMagnitude( 3 )
    sparks:SetRadius( 3 )
    sparks:SetScale( 1 )
    effect( "Sparks", sparks )

end

--[[---
    strider.HurtGroanFX
    @desc Badly hurt, now and then it groans.
    @param ent Entity
---]]
function strider.HurtGroanFX( ent )
    play( ent, "NPC_Strider.Pain", { channel = CHAN_VOICE } )

end

--[[---
    strider.DeathFX
    @desc It's dead, as it falls. Played where it was, it's removed for its ragdoll straight after.
    @param ent Entity
---]]
function strider.DeathFX( ent )
    play( ent, "NPC_Strider.Death", { at = ent:WorldSpaceCenter(), level = 150, channel = CHAN_STATIC, everyone = true } )

end

--[[------------------
    Its guns
--------------------]]

-- the round's tracer, sent by hand, never through the bullet's own Tracer
-- the bullet system sends it at speed 0, StriderTracer has no fallback, so each one lives forever
-- they fill the client's effect list until the map changes, then no tracer draws at all
-- cfc_gamblers_revolver's way, start at the muzzle, origin where it hit, a speed
local tracerEffect = "StriderTracer"
local tracerSpeed = 10000

local function sendTracer( _, tr )
    local tracer = EffectData()
    tracer:SetStart( tr.StartPos )
    tracer:SetOrigin( tr.HitPos )
    tracer:SetScale( tracerSpeed )
    tracer:SetFlags( 0 )
    -- its origin is where it hit, a miss lands far off, so it goes to those in earshot of either end
    local bothEnds = RecipientFilter()
    bothEnds:AddPAS( tr.StartPos )
    bothEnds:AddPAS( tr.HitPos )
    effect( tracerEffect, tracer, bothEnds )

end

-- the round itself
-- the spread and damage are BallGun's, read every shot, so tuning them reaches a strider already out
local ballGunCfg = cfg.BallGun
local bullet = {
    Num = 1,
    Spread = Vector( 0, 0, 0 ),
    Force = 10,
    Tracer = 0,
    Callback = sendTracer,
    AmmoType = "GLEE_STRIDER_BALLGUN", -- airboat damage, it shoots rockets down, see lua/autorun/sh_brutalcombine.lua
}

--[[---
    strider.FireGunShot
    @desc Fires one ball gun round, and its sound and muzzle flash, each one rings out over the last.
    @param ent Entity
    @param muzzle Vector
    @param dir Vector, unit
---]]
function strider.FireGunShot( ent, muzzle, dir )
    bullet.Spread.x = ballGunCfg.spread
    bullet.Spread.y = ballGunCfg.spread
    bullet.Damage = ballGunCfg.damage
    bullet.Attacker = ent
    bullet.Src = muzzle
    bullet.Dir = dir
    bullet.IgnoreEntity = ent
    ent:FireBullets( bullet )

    play( ent, "NPC_Strider.FireMinigun", { channel = CHAN_STATIC } )

    local flash = EffectData()
    flash:SetOrigin( muzzle )
    flash:SetEntity( ent )
    flash:SetAttachment( ent:LookupAttachment( "MiniGun" ) )
    effect( "StriderMuzzleFlash", flash )

end

--[[---
    strider.CannonCommitFX
    @desc It's committed to a cannon shot, the e2's telegraph, metal groaning as it braces, and its alert dropping from a shriek.
    @param ent Entity
---]]
function strider.CannonCommitFX( ent )
    play( ent, "ambient/materials/metal_stress1.wav", { level = 100, pitch = 60, channel = CHAN_STATIC, everyone = true } )

    local file, level = soundOf( "NPC_Strider.Alert" )
    local alert = CreateSound( ent, file, terminator_Extras.recipFilterAllTargetablePlayers() )
    alert:SetSoundLevel( level )
    alert:PlayEx( 1, 120 )
    alert:ChangePitch( 100, 1 )
    -- a patch that's collected stops, so it's kept until the next
    ent.glee_StriderCommitSound = alert

end

--[[---
    strider.CannonBraceFX
    @desc Squared up for the shot, its legs groan as it starts driving its feet in.
    @param ent Entity
---]]
function strider.CannonBraceFX( ent )
    play( ent, "NPC_Strider.Creak", { level = 100, pitch = math.random( 70, 80 ), channel = CHAN_STATIC } )

end
