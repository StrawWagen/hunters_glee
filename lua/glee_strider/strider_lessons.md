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
A floor holds it tall, a wall makes it hug, a ceiling makes it cling.
Within what holds, its needs pick the height.

How wide it stands is the same kind of choice.
The legs say how wide they can reach, its needs pick a stance within that.

The legs want room to bend.
Standing as tall as they reach leaves them straight, and then every move is a reaction.

### Look before guessing

Every stuck state so far was something a guess missed, and a debug view showed in one screenshot.
Make the system show its reasons, then read them.
`huntersglee_debug_strider`, `_striderlegs`, `_stridersupport`, `_striderfootholds`, and `_striderbones` on the client.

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
- **Overhangs are possible, they just hold less.** Each foothold is weighted by its surface, one curve from floor to ceiling.
  Floor 1, ceiling 0.25. The wall's weight is still a knob.
  A sector's value is its best foothold, not a sum, so a densely sampled ceiling can't add up to a floor.
- **Its own feet are part of its support.** The world's footholds are cached per spot, shared by every strider, its planted feet are added on top each time it picks.
  An impaled foot is driven in along the leg, floor, wall or ceiling. It's anchored, so it holds 1.5 whichever way its surface faces.
  The brain decides it, with the same question it asks of every spot. It picks as if any planted foot could be impaled, then impales only the fewest the spot it took needs, and waits for them to go in.
  A foot is anchored exactly as long as the plan needs it, it only steps if it's overstretched or folded. Then it's a normal foot again, it just pulls out first.
  Only making a wanted foot reluctant let it step anyway, toward its home, while the brain waited for it to go in. It pulled out, impaled again, forever.
  A trailing foot can't reach the spot ahead, so it's never asked to anchor only to be dragged.
  Feet deciding for themselves, by surface, by brace, by being near home, impaled feet that were about to go stale, and missed the floor at the base of a wall.
  A multiplier on the facing weight left a ceiling nearly worthless.
  So the climb plans itself, impaling here is what makes the next spot up hold. The steps closing in are the taps before it. Brush only.
- **How high support holds it is a lever.** Past MinHeight, score × grip over how hard gravity levers it off.
  A flat floor has no lever, so only the legs limit it.
- **Leg geometry lives in one place,** `sh_striderlegs.lua`. Support, the gait and the bones all derive from it.
- **A home is measured from its own hip.** Both where they'll be with the body at the plan, in the support's frame.
  The hips ride the upright body, the homes sit on the support, keep them in one calculation.
- **A step closes in on where it lands.** A stepping foot keeps looking for a better landing as the plan moves.
  How far it can still change its mind shrinks to nothing as the step goes on. The client eases onto each new landing.
- **The stance turns with the body, and turning drags.** The head can always try to aim any way, but the hips swing off the planted feet, and they slow the turn.
  Turning around on a wall is hard work, the legs shuffle round. Freeing the stance from the head smoothed that away, don't.
  Only the yaw counts. Facing away from a wall the head's pitch was all that was left of its facing, and it put the hind up the wall.
  The hind hurts to put above its hip, it only goes up when nothing else will do.
- **The body only goes as fast as its feet let it.** A foot it's leaving behind slows it as that foot nears full reach.
  Flown at a set speed, it outran one step at a time, and on a wall it dragged the hind to full reach while the others waited their turn.
  Bracing only goes part way to the widest stance, homes at the edge of reach leave no slack to move at all.
- **A step has to be worth it.** Unless a foot's out of reach, folded or dangling, it only steps to land meaningfully nearer home.
  A foot with nowhere better keeps holding, only one out of reach lets go.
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
- **A greedy walker.** It picks the cheapest supported spot nearby, so a deep dead end traps it.
  Walls are its worst case, getting up one means going lower and sideways first, so it never gets pulled up. That's what A* is for.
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
