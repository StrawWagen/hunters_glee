# Strider lessons

Not a plan.
What's been tried and failed, and what's settled.
Read it before proposing anything, most bad ideas here have already been had.

---

## The goal

It has to feel as menacing as the gunship.
Faithful to the engine strider is not the goal, menacing is.

---

## Reframes

Most mistakes so far came from a convention nobody questioned.
When something feels wrong, look for the assumption underneath it, and flip it.

### The legs carry the body, the body doesn't tow the legs

The MVP flew the body toward its goal, and the legs chased along after it.
It felt floaty, like a head dragging its legs behind it.

A strider is a load, held up and moved by its legs.
Planted feet don't move.
The body goes where the feet push it, and stepping is how it gets anywhere.

The engine strider has the same flaw.
Its origin stays at floor + 490, it flies the air node graph, and an authored walk anim plus ikrules keep the feet looking planted.
Don't copy that relationship.

### Feet go where it's about to need them

The MVP stepped in reaction, the body had moved some distance, so a foot hurried to catch up.
A creature like this places its feet to hold it up for what it's about to do.
Where it's going next, and what it plans to do there, decide where each foot lands.

### Climbing and standing are one thing

Any idea that treats them separately fails, instantly.
Nothing gets a built in "up".
Up comes from the footholds in reach: world up on a floor, the wall's normal on a wall, diagonal in the corner between them.

That up is for support, and for where the legs reach.
It's not where the body faces. Starting up a wall, it doesn't tip back to look up it, it keeps looking forward, like LVS.
The body does tilt, subtly.
A little from what's holding it up, mostly from what it wants to aim at.

### Height and stance are choices, not settings

How high it stands isn't fixed, it's a preference it lands on from what it needs right now.
Where it can be held shrinks toward a structure as the support gets weaker.
Out from a wall or under a ceiling, the further it stands, the harder its feet work, so it hugs and clings.
Within what holds, its needs pick the height.

How wide it stands is the same kind of choice.
The legs say how wide they can reach, its needs pick a stance within that.

The legs want room to bend.
Standing as tall as they reach leaves them straight, and then every move is a reaction.

### Look before guessing

Every stuck state so far was something a guess missed, and a debug view showed in one screenshot.
Make the system show its reasons, then read them.
`huntersglee_debug_strider`, `_striderlegs`, `_stridersupport`, `_striderfootholds`, and `_striderbones` on the client.
The brain's view labels every spot it weighed with why it can't go there, or what it'd cost. It draws the bins of the spot it's standing at, what's building or bleeding its momentum, what its feet carry it at against how fast it's really going, the fan, and where it'll touch down.
`huntersglee_debug_strider_seed` fixes the fan's scatter, to repeat what it did.
Labels stack in lines at one point, so they never overlap however it's turned. Drawn for two thinks, every label left a ghost a step behind while it moved, and the screenshots read as noise.

Find what makes it fail, not what makes it look bad.
"It looks unconfident" is a symptom. The labels said it was the body outrunning its feet.

The wall climb looked like the greedy picker needing A*. It was a height measured to an imaginary plane, a band thinner than a hop, and a body flown faster than its feet. Each was a short fix, once the labels showed it.

When the labels can't tell two causes apart, add the label that does, before fixing either. The jump in speed had three suspects, one new line on the screen named it.
A story built from a screenshot is still a guess. The goal line was read as pointing up onto a roof, and a whole fix was proposed for it. It was on the ground, straight ahead. Ask what's on screen when it's ambiguous.

---

## Settled

- **A custom SENT.** Not npc_strider, not terminator_nextbot.
  The terminator base only offers enemy finding, and its ground locomotion would fight it.
- **Brain shaped like the rescue heli's.** A goal finder, then something that gets it there.
  A* only for long distances, a movement solver follows the path A* finds.
- **Always spawnable, like the gunship.** Loaded from autorun, `glee_test_strider` spawns one.
- **Footholds are a lattice.** Lines traced along all three axes, both ways, every 35 units, and every front face hit is a foothold.
  Brush only, built lazily in chunks around striders, kept for the whole map.
  They're candidates. A live trace lands the actual foot, so props and doors count.
- **A* nodes are body positions, footholds are only the data that scores them.**
  The node graph is the layer of free space within reach of surfaces.
  On the 3D lattice, height is which spot it picks.
- **One support test, and everything reads it.** The goal finder, A*, the movement solver and the gait.
  Flatten the reachable footholds onto the plane across local up, and sort them into 12 bins by angle.
  It holds if some turn of the body puts a foothold under each leg, at 120 degrees apart.
  A pole fills one bin, so it fails at every turn, for free.
  Each bin only traces its two best footholds, so how it ranks them decides what it finds. Ranked on weight, distance only breaking ties, uneven grass a degree flatter won every bin. Those were the flattest patches anywhere in reach, far off past a rise, both traces clipped the ground, and open grass read weak while the feet stood on it fine.
  The feet ranked by price, distance with weaker surfaces costing more. Now the bins rank by the same price, support.FootholdPrice, so the support scores where the feet would really land.
  Priced from the body, the nearest footholds won every bin, and it scored bunched stances the feet never took. Each bin prices from where a foot would rest, on the surface, out by the stance at that height.
  Its reach is measured from the body's centre, the legs' from the hips ~30 below. Over a floor, nothing past ~475 up can score, it's a ring of floor too thin to fill the bins, while the legs say 490. It reads "weak", not "too high".
  Measuring from hip level only moves that edge ~30 up. Each leg's own hip and reach, per turn, is the way, once something needs support exact.
- **Support is statics.** Each leg is a strut, pushing the body along the line from its foot. A foot only pushes, and only within a grip angle of its surface's normal. An impaled one pushes or pulls.
  It holds where the three can push straight against gravity. The score is how far from tipping or slipping, and how hard its hardest working leg pushes.
  Weights by which way a surface faced said a wall held at 0.75, with a body hanging off it, pressing on nothing. It stood in poses that should fall, its feet bunched, its weight off the edge.
  So a floor holds while it's over its feet, wider is surer. A bare wall or a ceiling only holds with impaled feet pulling. A ledge below, or a chimney, holds without.
  Out from a wall, the hardest working leg works harder the further it stands, so it hugs without being told.
  Surface weights still vote for up, and price a foot. Not for whether it holds.
  A wall only anchored feet hold, and only planted feet could be anchored, so no foot ever got up a wall to anchor. Every spot up it read would fall, it never committed. A spot also scores as if every foot there were driven in, and the picker takes one for a cost, the stop to anchor. Charged on every wall spot, with walls also reading weak, it was ~350 a spot against ~200 of progress a pick, and it still never left the floor. It's charged getting onto anchored ground, and a leg takes its whole weight before a stance weakens.
- **Its own feet are part of its support.** The world's footholds are cached per spot, shared by every strider, its planted feet are added on top each time it picks.
  An impaled foot is driven in along the leg, floor, wall or ceiling. It's anchored, so it can pull, whichever way its surface faces.
  The brain decides it, with the same question it asks of every spot. It picks as if any planted foot could be impaled, then impales only the fewest the spot it took needs, and waits for them to go in.
  A foot is anchored exactly as long as the plan needs it, it only steps if it's overstretched or folded. Then it's a normal foot again, it just pulls out first.
  Only making a wanted foot reluctant let it step anyway, toward its home, while the brain waited for it to go in. It pulled out, impaled again, forever.
  A trailing foot can't reach the spot ahead, so it's never asked to anchor only to be dragged.
  Feet deciding for themselves, by surface, by brace, by being near home, impaled feet that were about to go stale, and missed the floor at the base of a wall.
  A multiplier on the facing weight left a ceiling nearly worthless.
  So the climb plans itself, impaling here is what makes the next spot up hold. The steps closing in are the taps before it. Brush only.
- **Score spots ahead, not when picking.** A pick weighs about a hundred spots, and every one not cached yet was scored that think. It hitched every pick.
  The next pick is from the spot it just took, so on the way there it scores what that pick will weigh, a couple of ms a think. The fan's seed is picked a pick early for it.
  Spot scoring reuses its own gathered footholds for height. A second, wider gather was most of a spot's cost.
- **Leg geometry lives in one place,** `sh_striderlegs.lua`. Support, the gait and the bones all derive from it.
- **A home is measured from its own hip.** Both where they'll be with the body at the plan, in the support's frame.
  The hips ride the upright body, the homes sit on the support, keep them in one calculation.
- **A step closes in on where it lands.** A stepping foot keeps looking for a better landing as the plan moves.
  How far it can still change its mind shrinks to nothing as the step goes on. The client eases onto each new landing.
- **The stance turns with the body, and turning drags.** The head can always try to aim any way, but the hips swing off the planted feet, and they slow the turn.
  Turning around on a wall is hard work, the legs shuffle round. Freeing the stance from the head smoothed that away, don't.
  Only the yaw counts. Facing away from a wall the head's pitch was all that was left of its facing, and it put the hind up the wall.
  The hind hurts to put above its hip, it only goes up when nothing else will do.
- **The body only goes as fast as its feet let it.** A planted foot it's leaving behind slows it as that foot nears full reach.
  Flown at a set speed, it outran one step at a time, and on a wall it dragged the hind to full reach while the others waited their turn.
  Only planted feet in reach hold it, for support, for slack, and for keeping it up. A stepping foot holds nothing, which is what lets it fly over part of a step. They used to answer that differently.
  Bracing only goes part way to the widest stance, homes at the edge of reach leave no slack to move at all.
- **How it walks is momentum, not a mode.** Everything careful about the gait was tuned for walls, so on open ground it crept.
  Momentum builds over a couple of seconds while things line up, firm footing, firm and clear ahead for as far as it'd take to stop, heading straight, the goal not inside that. It bleeds fast when any of them fails.
  Not the feet keeping up. They already hold its speed back, counted in momentum too it was a loop, careful steps couldn't keep up so it stayed careful, then crept past and leapt.
  No number in the gait switches at a threshold it can see. Feet driving in at 0.75 doubled their push at once, a jump in speed the moment it crossed.
  Every gait number slides with it, stride lead, step length, two feet up at once, how soon a foot holds it back. How hard it bounces is the springs', from real speed, see Think in springs.
  The faster it goes the further ahead it looks, for its runway and for the spots it picks. Picking only a few cells out, it re-picked every few thinks, and every greedy zig-zag bled momentum.
  Out past the hop, the spots it weighs are scattered at random ahead, snapped to the lattice, the glee helicopter's trick. The lattice's own rings out there had three heights each, going down a slope the level one carried it off the ground, onto tiptoe, where its legs had no room left to move it.
  Scattered through every height, the helicopter's way, most of them landed up in the air or under the floor, read weak, and it crawled along on the near grid. The helicopter flies, the strider stands on something. Its fan lies across its support, places, not points, and each place is taken to the height it wants there, so it follows slopes. Taken there, too tall ones went down, but one with nothing in reach has no up to go down along, so it couldn't be saved.
  Its velocity's part along up is bobbing on its springs, not going anywhere. Aiming the fan with it tilted the fan into the sky.
  The far spots are the helicopter's fan, aimed halfway between where it's going and where it wants to be. The first tight on that, each next one wider, so every pick has some of both. It leans in with real speed, slow it's scattered all round. It always weighs the spot straight toward the goal too, and the one it's already headed for.
  The first try was a hard cone along its velocity, narrowed by momentum. It copied the idea, not what the helicopter learned. Momentum was intent, so it was wide open at the speeds it mattered. Aimed only along its velocity, a wrong heading kept itself wrong. And a hard cone could come up empty, momentum crashed, the cone widened, rebuilt, narrowed, and stalled again.
  Close in, the full grid, it serves small moves in 3D perfectly.
  Each spot's own height comes from support, already cached. Nothing new had to measure the ground.
  Arriving at a spot counts from further out the faster it goes. Counting a spot it had passed as arrived would have stopped it ever turning back for one.
  Urgency only caps it, calm it strides, angry or hurt it goes all out.
  Firm footing is how strongly it's held, on any surface. It used to need the floor within ~26 degrees of flat, so an 18 degree slope cut its runway, and walls never built anything.
  A slope doesn't weaken footing, it changes how far it takes to stop. Downhill gravity's with it, it needs more room, uphill or up a wall it needs less.
  Speed is measured across its support. Flattened to the world, going up a wall read as standing still.
  It only bounds as much as gravity presses it into its support. A bound off a wall is a fall.
- **Bounding is the feet throwing it, not a look.** Like a horse at a gallop, at speed it leaves the ground between steps.
  Feet only hold the body while they're planted and in reach. With none holding it, it can't steer, and gravity has it.
  A foot that lands ahead of the body while it's still up waits for the body to come down onto it. Overstretched used to mean lost, and every take off read as all three legs failing.
  Flying over a spot counts as reaching it, it can't steer up there to turn back for it.
  In the air the landing is the plan. The arc already says where it comes down, so the feet reach there, all at once, timed to land as the body does. The harder it's coming down, the wider its feet and the deeper it crouches, before it lands.
  A foot only looked for footholds in reach of its hip now. Mid air nothing is, so the feet dangled instead of reaching. Reaching for a landing, it's measured from where the hip will be when it's caught.
  The body's height is now a bound's as much as a choice. Asked about the ground at the lattice spot nearest the body, mid bound that was up where the legs barely reach the floor. Its footing, its runway and every spot it picked from there read as no support at once, and it bled its momentum every bound. The ground is asked about at the height it'd stand at by choice, never higher.
- **Think in springs.** Its legs are springs, along its support's up. Held, they take its weight and spring it toward the spot's height, as far as it's come across toward it. Across, the feet carry its velocity onto the brain's.
  How damped they are is how quick it really is, not how much it means to go. Calm, they settle it without a bounce. Flat out, every landing rebounds, and the landing loads the next bound.
  A foot it's leaving kicks it up once, the moment it lifts, a quick spring carries that out of reach of them all. That's all push off is.
  As a standing push, the leaving feet reaching further the whole time one held, it rode 60 taller for as long as it ran, and ran standing up.
  Steering used to hold its height too, a damper toward the spot, which threw away every landing, so it couldn't catch itself and fling forward.
  The spring aims at that height, not a measured one. Near a wall, the nearest surface is as often the wall as the floor.
  Aimed at the spot itself, at speed a spot up on a roof ~500 ahead lifted it there at once, head high, legs straight, and it stalled. In step with progress across, height comes as it gets there.
  Progress along the 3D line between broke on a spot straight below, it never got any closer, and it hung over it forever. Across has no such spot, with nothing to cross it goes straight to the height.
  A force with its own number, the lerp soaked up a fifth of every think. Feet driven in on every push anchored it mid sprint, it never committed. A pushing foot grips by pressing in, impaling is only ever strategic.
  The gait still comes from momentum, so it commits its stride to where it's going. Only the bounce comes from real speed, only past the fastest it goes calm.
  Not springs yet, on purpose. The feet holding its speed back, as a pull toward each trailing foot, would replace the hard-won fix for the body outrunning its feet on a wall. A yaw spring's built up spin could keep turning it while the legs are already straining. The client's dip on every foot landing is walking's life, only the dip after a bound is the spring's now.
- **A step has to be worth it.** Unless a foot's out of reach, folded or dangling, it only steps to land meaningfully cheaper, priced the same way the planted foot is. Weighed on distance alone, pain and weak surfaces were undone.
  A foot with nowhere better keeps holding, only one out of reach lets go.
- **Not built: momentum that's momentum.** At speed it swept past spots it picked off its heading, and crabbed sideways back to them.
  The 0 to 1 it calls momentum is intent, how far it lets go, and has no direction. Its velocity is its momentum, and nothing treats it as something that resists turning, the feet ease onto any direction at a flat rate, at any speed.
  Feet with limited grip would give it a turning circle, speed squared over grip, so turning hard means braking first. The picker would know that circle, a spot inside it can't be reached at this speed. A spot it swept past beside it would be picked again from where it is, not crabbed back to. The intent would be renamed for what it is.
- **Optional, not built: a passive tier carried by the walk anim.** For striders that haven't found anyone yet, the authored walk cycle carries everything, legs included, paced by distance so every client's in step. Nothing fights it, unlike mixing the walk with our steps.
  Its spots are the same lattice at stride resolution, not a second system: a body hull and three traces down where the walk puts the feet, cached and shared like support's.
  The navmesh is the wrong question for something that strides over fences and can't fit a corridor. It's only a map of definitely walkable space, for where to wander to.
  Waking up hands the feet to the full tier where the walk had them, or scrambles, and builds the full lattice only where it hunts.
- **The anims stop at the hips.** They give the body and head life: idles, aim, gestures, one off attacks.
  The legs are all ours, the steps are planned from where it's going, the same on every surface.
  What the body does while walking comes from the steps, not from an anim.
  The body bone sits on the entity's origin, offset by the posed root's real height.
- **Credit.** https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860
  The author gave permission, the anims included.

---

## Dead ends

### Brain and body

- **The flight navigator can't drive a SENT.** It steers by path_track, `SetTrack` and `m_flPathMaxSpeed`, the engine NPCs' pather.
  Its steering is also built for open air 300 to 2200 units off the ground.
- **A greedy walker, for dead ends.** It picks the cheapest supported spot nearby, so a deep dead end traps it. That's what A* is for.
  Walls weren't that. It was blamed for every failed climb, and every one was something else, see Look before guessing.
- **Hops of one size.** A wall holds it in a band ~100 deep, hops of only 3 cells could step clean over it. It weighs every distance out to the hop.
- **Rewarding a spot for holding better than the world.** Impaled feet push the score past 1, a reward for that paid it to stay by them.
  The feet never got far enough from home to step, the body never left the feet. Impaled feet raise where it can stand, they never make a spot cheaper.
- **A cruise height.** One height it tries to hold everywhere. It stood tall on walls, where it should hug.
- **Goals measured only across their surface.** Standing anywhere under a ceiling goal counted as arrived.
- **Leaning the body to the footholds' up.** On a wall it tipped back to stare up the wall.
- **Noclip bodies.** The MVP moves with `MOVETYPE_NOCLIP`, which goes straight through players.

### Footholds and support

- **A grid of only up facing footholds.** It has no walls, so it can't climb.
- **Pass/fail support.** It can't express "possible but weak", so overhangs became a score.
- **Building the whole map up front.** At 35 units a big map is around a million columns, seconds of traces and tens of MB.
- **Back faces.** Displacements are one sided, hit from under they read as a ceiling lying on the floor.
- **A foothold behind a wall.** One within reach can be on the far side of it. Trace before letting it count.
- **Support that ignores height.** Reach depends on how crouched it is. Standing tall, the legs barely spread at all.
- **Surface weights and a lever.** Each foothold held by which way it faced, and how high it held was score × grip over how hard gravity levered it off. It never asked where its weight was against its feet. Statics does.

### Legs

- **Hips in one frame, homes in another.** Reach was worked out as if they were the same, so on a wall the hind's home was out of reach, every time.
- **Standing as tall as the legs reach.** The model's rest pose has its legs at 98% of their reach, straight.
  Any move overstretched a foot, so every step was a reaction, the hind's most of all.
- **Letting go when there's nowhere better.** A foot that still held was dropped.
- **Re-stepping toward a home with nothing near it.** A leg stepped forever, and the others never got a turn.
- **Tracing only the cheapest few footholds.** A window's frames blocked them all, and the floor below was never tried.
- **One plane under the body, across up.** At a corner up tilts, and the plane through it is imaginary, a home landed up on the windows.
  Height measured straight down that up hit the same plane, far past both surfaces, so every spot into a corner read too high and it never started up a wall.
  Height is to the nearest surface holding it, and a home is where the leg meets a real one.
- **A tripod rhythm.** A fixed step order would hide the legs having no room, not fix it.

### Anims

- **The engine playing the model's sequences.** The baked anims are the model's own, but engine animation would fight the bones we set.
  Every anim plays in Lua, from the baked data.
- **Playing the walk anims.** Their upper body is mostly bob, and it fought the legs, so it stuttered around.
  They're also floor only, and paced by body speed, so they pull back toward the body towing the legs.
  Their timings and swing shapes are still worth reading as numbers.
- **Treating `a_idle_low` as a loop.** It's a crouch, standing to low. Its last frame is the low pose.
- **Placing the body by the anims' average root height.** The crouch drops the root ~280, so blending it in lifted the body ~100.

---

## Inspirations

Take what they learned, not how they did it.

### The engine strider (npc_strider.cpp)

- **Height as a weapon.** `GetWeaponLosZ` scans down through its height range until its gun can see the target, then crouches to that height.
  It peeks under cover, and it's the most menacing thing it does.
- **Lowering on slopes.** It looks one stride ahead, and drops the body when the ground ahead is lower, so the legs keep reaching.
- **Bone followers on the legs.** Props bounce off them.
- **Footsteps from the feet.** Sound and dust at each foot, when it lands.
- **The cannon's wind up.** It aims, holds, then fires, and the blast lands a beat after the beam.

### The LVS strider (3835556860)

- **The anims.** 66 of them, baked out of the model.
  - Idles high and low, crouch, stand, deploy, sleep.
  - Walk, fast walk and low walk, in 8 directions each.
  - Aim poses, flinches, dodges, stomps, flicks, surprise.
  - The `ext_*` ones its code asks for (run, hops, rock crack, the twitches) aren't in the addon.
- **The anim drives everything but the legs.** Its pose sets the body and head, the IK only moves the feet onto real footholds.
  The IK keeps the anim's knee direction.
- **Steps happen on the walk cycle's beat.** Each leg's lift and land are fixed points in the cycle, `R.CONTACTS`, with a stride per gait, `R.STRIDE`.
- **Body height from the planted feet.** A plane through the three feet, capped by how far each leg can reach.
- **The body sags when a foot's too far to reach.**
- **A feel for the body.** A PD controller pulls it toward where it should be, with gravity on whenever the legs aren't holding it.
- **A handful of numbers per foot.** The client works the swing out itself, so nothing gets sent every frame.
- **Swings that clear obstacles.** `SwingClear` lifts a swinging foot over whatever's between where it was and where it's going.
- **Its leg numbers.** The hip and rest foot positions, and the thigh and shin lengths, come from its rig tables in `sh_rig.lua`.

### The glee helicopter (glee_flight)

- **Speed is earned by room to stop.** It looks along where it's going, further the faster it goes, and only takes the speed it has clear air for.
- **It slows for the goal** well before it gets there.
- **Top speed is for big open stretches.** Anywhere smaller it blitzes in faster than it can stop.
- **Randomness beats a grid.** A fan of random directions, each pick, never aligns to anything, so it never zig-zags along one.
- **A graded fan, not a cone.** The first samples tight on its heading, each next one wider, so a pick always has both, and never comes up empty.
- **Aimed halfway between where it's going and where it wants to be.** Its velocity alone, a wrong heading would keep itself.
- **Biased by real speed.** Slow, it scatters all round, the heading only matters once it's moving.
- **Two spots every pick, besides the fan.** Straight at the goal, the fan alone would never line up with it, and its last best, so it doesn't change its mind every pick.
