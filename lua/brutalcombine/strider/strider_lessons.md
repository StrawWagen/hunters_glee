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

A body flown to its goal with legs chasing it looks like a head dragging its legs.
A strider is a load, held up and moved by its legs. Planted feet don't move, stepping is how it gets anywhere.
The engine strider has the same flaw, its origin flies the air graph and ikrules fake the planted feet. Don't copy that.

### Feet go where it's about to need them

Stepping in reaction, a foot always hurries to catch up.
Where it's going next decides where each foot lands.

### A foot is a spike, not a point

A point can land anywhere at any angle, and on walls the spikes went in sideways.
A foot has an axis, its shin, knee to foot. It goes in along that, comes out along it, and only bites driven in near straight.
How it steps and how it holds follow from that.

### Climbing and standing are one thing

Any idea that treats them separately fails, instantly.
Nothing gets a built in "up". Up comes from the footholds in reach: world up on a floor, the wall's normal on a wall, diagonal in a corner.
That up is for support and reach, not for where the body faces.

### Height, stance and facing are choices, not settings

Where it can be held shrinks toward a structure as the support weakens, a floor holds it tall, a wall makes it hug, a ceiling makes it cling.
Within what holds, its needs pick the height, how wide it stands, and which way it points.
The legs want room to bend. Standing as tall as they reach leaves them straight, and every move becomes a reaction.

### Not a mode, not a threshold, in the body

Everything that switched at a line it could see jumped the moment it crossed. Feet driving in at 0.75 momentum doubled their push at once.
Every number slides with what drives it. Hysteresis is a mode too, see The body points any way.
The fight is the exception. The gunship's pacing is its phases, and that's why it reads. Phases choose wants, carrots and urgency, the body only ever weighs them.

### A carrot, not a goal

A goal on the ground, reached and forgotten, made it squat over every one, and needed guards so a moving goal didn't churn its memory.
The gunship never had a goal. Its brain hands the navigator a carrot every think, and the carrot keeps moving. Ours does the same, the spot picker is the navigator.

### Quiet, owed, telegraph, punctuation

Both the E2 and the gunship pace the big shot the same way. Long quiet, then a shot's owed, then it's loud about committing, then the blast, then quiet again.
Every big shot has a reason the player can read: the clock ran out, they hurt it, they bunched up, they hid where its gun can't reach.
A cooldown that fires the moment it's ready is a rhythm, not punctuation. It was 2 to 5 times the E2's rate, and every shot stopped its walk.

### A sound says what it's doing

Sounds are there to tell the player something: an idea, what it means to do next, what it's doing now.
That's all that matters about them. A sound that tells them nothing is only noise.

### Change a rate, find what was tuned to the old one

Every step once took 0.45s. Step spacing, an extra foot up when one overstretched, swings re-planned on every move, all were only right for short steps, and all broke at once when steps took their time.
Cut them, don't add rules on top. Ask what they stood in for, and measure that.

### Name a part by what it moves

"The head" meant the body's look to one of us, and the ball gun to the other. Three changes went to the wrong one, a band on the ball gun, its pitch taken away, then put back.
The body looks, the ball gun aims, the cannon points where the body does. Name things for what they move, and when a request could mean either, ask which.

### Look before guessing

Every stuck state so far was something a guess missed and a debug view showed in one screenshot.
`huntersglee_debug_strider`, `_striderlegs`, `_stridersupport`, `_striderfootholds`, `_striderskewer`, `_striderbones` on the client, `_strider_seed` to repeat a fan, `_stridertiming` for where the time goes.
- Find what makes it fail, not what makes it look bad. "Unconfident" was the body outrunning its feet.
- The wall climb looked like the greedy picker needing A*. It was a height to an imaginary plane, a band thinner than a hop, and a body faster than its feet.
- A label's numbers say which plan made it. A swing reading 1.30s was a calm ground step, not a landing's.
- When labels can't tell two causes apart, add the label that does, before fixing either.
- A story built from a screenshot is still a guess. Ask what's on screen when it's ambiguous.
- Labels stack at one point, drawn for one think and a hair, or every label ghosts a step behind.
- An error about a field the code doesn't have is old code still running. Deleted and moved files stay loaded until a restart, the old `lua/glee_strider/` threw `looks` nil and `ComfortHeight` a number long after it was gone. Restart before chasing it. A new file, include or entity class needs one too.

---

## Settled

Not seen in game yet: feet as spikes, our knees everywhere, pull out swing stab, the gait from drive speed, hunting, who it fights by npc class, armed threats, the calm strider, threat and prey, the orbit, the owed cannon, its recoil and bracing for it, grip and impale, homes in the facing it means, the pinned foot first, carrots, standing tall at speed, base_ai, crossing costs, turn drag, the held-feet slowing, and everything in The body points any way.

### The entity

- **A custom SENT on base_ai.** Not npc_strider, not terminator_nextbot, its locomotion would fight ours. No capabilities, no schedules, `isTerminatorHunterChummy = "combine"`.
  It thinks on a timer like the gunship, so it checks ai_disabled and ai_ignoreplayers itself.
- **Always spawnable.** Loaded from `autorun/sh_brutalcombine.lua`, `glee_test_strider`, `glee_strider_goto` sets a carrot.
- **Brutal Combine Units.** It's being lifted out of glee into its own project. Folder roots say so, `lua/brutalcombine/`, file names don't. Entity classes and `glee_*` globals wait for the move. Everything stays under `terminator_Extras`, a short global of its own would clash with other addons.
- **The combine heavies share a core,** `lua/brutalcombine/core/`. Memory and sightings, health segments, the damage cap and floor, spite, grudges and rage. The gunship's code is the source of truth, each creature passes its own config.
- **Autorefresh reaches striders already out.** Each Setup fills only what's missing, every file re-runs its own. Per-field "spawned before an autorefresh" guards spread everywhere, don't. Callbacks go through the table. Only a new NetworkVar needs a respawn.
- **Leg geometry lives in one place,** `sh_striderlegs.lua`, from LVS's rig. Support, gait and bones derive from it.
- **Every number to tune it, how it moves and how it fights, lives in `sh_stridercfg.lua`,** grouped by what it changes, the way the gunship's cfgs sit in `sv_gunship.lua`. Named for what they are, with units, never words coined while building it. Saving it reaches every file, it refills the same tables.
- **Every sound and effect is one `strider.*FX` function,** the cfg's last block. A sound script played on an entity ignores the level, pitch and channel it's given, so its files are played raw. Only its showpieces and unmissable cues go to every targetable player, the alert, the hunt call, committing to the cannon, its death. Everything else is the engine's earshot of where it plays, everything everywhere is noise. An effect's origin is who it's sent to, so every one sets it.
- **A footstep is as loud and deep as the foot hit,** one sound sliding with the hit, not tiers.
- **Its legs don't stop for walls, they tear through them,** `cl_striderscrape.lua`. Not fixed, made heavy. Where each drawn shin goes into a surface and comes out is traced every frame, not the thighs, they clip through telephone poles and carving them only pointed it out, as that moves it's cutting, showers of debris, dust, a shake, a tearing sound, bigger the faster.
  Gouges are bullet holes scaled up with `util.DecalEx`, the boomer's, a plain one read as a stitch. Spaced further apart than the showers, decals are capped map wide, one every shower wiped every other decal in seconds. Its tearing sits under its own sounds, at full volume it drowned them out. Breaking into one punches through. Where a step lifts or lands is the footstep's, a foot on a flat floor isn't a wall. Every landing still leaves a gouge, bigger for an impale, the client spots the landing from the networked step, the server can't scale a decal. DecalEx's normal is which way the decal's width runs, not the surface's, given the surface normal every gouge came out turned the same way. Sand's the exception, never turned, its normal map is a divot lit from one side. Wallpaper and plaster can be dirt, so a dirt wall that isn't a displacement gets concrete stacked on a bigger sand, a building's walls are concrete under the paint, a cliff stays sand.
- **Solid like npc_strider, from its pieces.** A `glee_strider_part` physics shadow for the body, each thigh and each shin, `sv_stridersolid.lua`. Solid to players and everything, it's an unstoppable force. The server's bones are never posed, so they follow the legs as both sides work them out, not bones.
  The server's hitboxes sit on those unposed bones, that's why bullets went straight through it. `CreateBoneFollowers` follows them too.
- **A piece is owned by the strider.** A trace that filters the strider skips them, its guns shoot past its own legs. What hurts a piece hurts the strider, but a blast only throws it, its damage comes through the strider itself, once. Sight sees through them, as it does the strider, an npc's sight would stop at a leg and think it hidden.
  npc_strider's followers report the strider as what a trace hit, lua can't, so masks without `CONTENTS_MONSTER` pass through them instead. `ENT:TestCollision` only runs on anim entities, the strider is ai, the pieces carry it.
  Owned, a blast reaches the strider through them, `RadiusDamage` skips a blocker its target owns. Unowned, a piece that heavy soaks up the whole blast.
- **A shadow slides into players, it doesn't shove them.** Anyone a piece overlaps is shoved out sideways, never into the floor. Shoving was all a leg did to someone, carebear, now it's only what's left of whoever survives the hit.
- **A leg is always a weapon,** not an attack mode. Whatever a piece meets, moving through it fast enough, it hits, prop_sharpness's damage, speed past the least times sharpness. Near a shin's tip, going along it within prop_sharpness's 0.75 cone, it stabs, anywhere else, the body included, it clubs. A stray swing kills.
  - prop_sharpness is the lessons, never a dependency. Most of it is working backwards from a rigid prop's collisions, the strider knows its legs exactly, every point's speed is last think's joints against this one's.
  - Two shadows meeting report nothing, players and npcs are shadows. Contact is the pieces' box query, capsule against hull, the same one that shoves.
  - No sweep, a leg fast enough passes between thinks. Not worth a perfect fix.
  - It spares nobody, allies included. Calm, its feet step round them, enraged it warns them off with danger hints, under its body and where each step lands.
- **The skewered are pinned to a leg and how far up its shin,** `sh_striderskewer.lua`, not welded, a strider isn't rigid. A stab stamps the living, dying soon after, whatever ragdoll they become is pinned, client or server, prop_sharpness's handoff. Each frame from the legs both sides agree on.
  The leg changing speed along the shin harder than it grips slides them, off the foot they fall off. The ground pushes them up the shin. Every one already on a leg weakens the next, client ragdolls pile far higher, a new server one shakes the rest loose. Lag wears pins out.
- **A foot lands through anyone,** onto what's under them. The landing trace had `CONTENTS_MONSTER`, a foot aimed under someone would have stood on their head.
- **Its pieces go before it ragdolls,** npc_strider's lesson, a ragdoll spawned inside them is flung.

### Hunting

- **The gunship's brain, walked.** `sv_striderhunt.lua` only ever calls SetCarrot, SetCrouchToSee, SetLook, SetUrgency, SetPace, SetWary, SetUnderfoot and SetStabTarget.
  Memory, sightings, spite, rage, health per player, a damage cap and floor.
  Its own cannon blast reaches past its closest shot, so it ignores its own damage. Bullets do nothing to it, not even make it angry.
- **Who it fights is the combine's.** `SetNPCClass( CLASS_COMBINE )`, and `Disposition`: players, rebels, zombies, whatever the combine hate. Anything else that hurts it, and other teams on sight.
  Fighting npcs only once they'd hurt it was the terminators', ported blind. A strider wants them all dead.
- **Threat or prey.** A threat is armed, holding any weapon but its hands, or has blown up an npc this session. Everyone else is prey, unarmed players, citizens, zombies. Threats always come first.
  Hurting it once made you a threat forever. Grudges only feed its rage now.
- **The calm strider,** `npc_strider_calm`, one flag. It leaves unarmed players and citizens alone, like hl2's opening.
- **A lone threat gets walked into.** The carrot's where they're going, close it settles right over them. Wary, it crouches to run.
  Any distance it kept from a player made it feel unthreatening. A minimum range is mercy, it keeps none.
  Lost, it goes to where it last saw them. Long gone, it homes straight in. Nobody, it walks to what it heard.
- **The gunship's orbit is for what it can't stand over.** Vehicles, anything big, three or more together.
  A carrot ahead at an angle off the line to them, flipping round when it'd lose sight, the radius shrinking where it keeps losing them.
  A wall isn't in the orbit's way, it climbs it. Only the edge of the world flips it. Lost, it circles where it last saw them, tight.
- **No band in yaw.** Keeping a threat within 45 degrees of its front let it stand at an angle to someone out in the open, it looked lost. It looks straight at them, heavy.
- **A band in pitch.** Its anims are made for looking level, pitched straight at someone below it stared down at its feet. It looks at them 45 down to 75 up, past that toward them from the edge. Hurt, the band opens up into a stare.
  The cannon has no band, it only points where the body does.
- **Calm, it turns like a turret.** Round level on its feet, then tips. Pulled straight there, the quickest way to someone behind and below was a somersault through underneath. Angry, it whips straight at them, banked spite blends between.
  Straight behind, either way round is as near, it keeps turning the way it already is.
- **Prey gets walked over.** Tall, at ease, a line through as many as it can, held until it's past them, then back over whoever's still up.
- **Its feet go for prey.** The enemy finder hands the brain who it'd stab and who it'd spare, a foothold inside one of them costs less, or more, and a step onto prey impales. It only stabs as it walks, a foot steps when it's far from home. It spares only as much as it stands steady, thrown, landing, or enraged it steps where it must.
- **Skewering is on a clock.** For a few seconds it stabs at who it's after with the foot nearest them, then lets them be a while, angrier it's sooner and longer. Impale, miss, the nearest foot, often the one that missed, wrenches out and goes again.
  It steers onto them until the stab starts, the top of the arc, then it's committed, players move. A low arc from right beside them sweeps through them, that's fine, a club kills too.
  Only with the other two feet down and holding, one at a time, never thrown or landing. The one that stabs goes from wherever it is, planted, mid step, or dangling.
- **The cannon is owed, never on a cooldown.** The duel clock owes a shot, 45 seconds healthy down to 20 nearly dead. Spite, losing a third of its health, a crowd, or its gun gone quiet owe one sooner, never within seconds of the last.
  A lost third that came too soon after a shot is kept until it can owe one. Noted as it happened, it was swallowed.
  Up close is for stomping. Inside 600 it only shells someone nearly dead or spiteful, and the cannon doesn't lean for a shot it won't take.
  Stomping ends the duel, its clock and anything owed. Prey isn't shelled.
  Owed, the cannon leans their way, light, it keeps coming. It commits only once the shot's already there: planted, the cannon heavy, the E2's telegraph, metal groaning and an alert dropping from a shriek.
  npc_strider's SCHED_STRIDER_RANGE_ATTACK2: it faces them until it's square, holds a second, and until its feet are dug in, charges 1.25, fires, stays planted a second. Its fire anim is 1.43s, the same.
  The hold counted from committing, while it was still turning, and the shot came too fast.
  A shot it loses is still owed, it looks again on the E2's 3 second tick.
- **The ball gun stitches, brutally.** npc_strider walks a burst in from beside and under them and only the last few land. Not brutal. Ours walks in over the first half, the second half's on them.
  Each burst goes to someone else it can see, nearest first. Someone who just ducked gets their cover shot up, over their head and to the side.
  It sees for the gun from the muzzle, props and all, a burst never starts into a crate. Mid burst, someone ducking just behind cover gets where it last saw them shot up, the cover takes it. Deep behind it, they're lost, the burst ends. It used to follow them through the wall, every tracer showed where they hid. Shots into cover don't count as fighting, hiding brings the cannon sooner.
  The head turns at npc_strider's 360 a second yaw, 180 pitch, it follows the stitch.
- **The ball gun turns the head bone.** The model's aim poses only turn the head bone about its own axes, so the client turns it there, stopping where the poses stop. It rests 47 degrees down and barely reaches past level.
  It always aims fully at them, only the body's look has a band.
  It cheats, `aimConeBreakCheat`, it shoots 1.25 times further round than the head turns. At the poses' reach alone, anyone who jumped was out of it.
- **Anger stands it taller.** Half angry it stands at comfort height, where its legs still bend, calmer lower, angrier it looms, legs working stretched. Hurt is anger, through urgency. Low on health it used to slump.
- **Spite builds faster than it's hurt.** Each point of damage banks 1.5, in its bottom third 2.5, so the cannon comes more often. The core's `combine.GainSpite` is the gunship's too, the strider scales what it hands it.
- **Nearly dead, the ball gun never stops.** The e2's `EnableAggressiveBehavior`, bursts back to back, each still walking in and picking who's next. They're free, spending spite on each drained it before the cannon ever came. Lining up the cannon, it fires a tier up, never full auto.
- **Vehicles.** Someone in one is owed the cannon, the e2's. How high they sit decides the rest, the driver or the vehicle, whichever's higher off the world: low, a car, it towers over them and walks straight onto them, high, a mech, its feet can't reach, it circles and doesn't skewer. Measured every second and a half, not every decide.
- **A committed shot is its own.** The e2's bullseye, it lives for the commit. It's for whoever earned it, it follows them while it sees them and holds on where they were when it doesn't. The hunt switching to someone else, or the sighting going stale, doesn't call it off. Staleness only gates starting one. Rechecked every decide, it ran out mid squaring and impaling, it never shelled anyone it had lost.
- **Spiteful, it blasts where they were, once.** Every sighting earns one blast at its spot. Out of sight and spiteful, it takes it, then that spot's blasted, they're not there, it never shells it again. Seen again, a new one's earned.
- **Lost a while, it backs off.** Under 10 seconds since it saw them, or had them underfoot, it keeps poking where they were, windows and all. Past it, it circles wide for another way to look at them, past the cannon's closest. It searches for 90 seconds before homing in.
- **A kill, then a taunt.** Its legs kill someone, three seconds later it calls out over them, the e2's.
- **A hit stings.** `hunt.Hurt`, for a while after a hit it acts a third of its health more hurt, a tier, longer the more hurt it is. Urgency, pace and the ball gun's bursts all read it. One tier, not furious, fury is earned with spite.
- **Height as a weapon.** It caps the height it wants at the tallest its gun sees them from. Peeking under, never over.
  It holds a crouch 5 seconds, npc_strider's. Crouched it saw them, so the next look dropped the cap, and it bobbed twice a second.
  Apart from where it walks, the spots it picks aren't priced by sight, that's a trace for each of ~100 a pick. It only crouches over where it stands.
- **The terminator's three speeds.** Walk, move, run. Healthy it walks and moves, by half health, or raging, it moves and runs. Momentum picks within the pair.
  Chasing someone it can't see adds 0.3 pace. The terminator's straight to run made it 2.7 times as fast the moment they broke sight, calm.
- **Cues.** Under a third of its health it groans, and its hips spark as its feet lift and land. Sparks off a random spot on the body matched no jerk and no failing part, so they're the client's, at the hip of the moving leg, the server only networks how likely. Losing a threat, it calls the hunt a second later.
- **Weakened.** `weakenedWithinHits` of its hardest hits from death, `hunt.Weakened`, the floor keeps it off till minLife's up. Urgency and pace drop to 0, whatever it's feeling, weakened's first in both if chains, ahead of rage. `strider.SetWeak` softens the springs that are already there, the lifted-foot sag, landing bump and kick brace, so it rocks on every step, no wobble of its own. Every shot goes into the cannon, owed every decide, no soonest-after-shot wait, and where it last saw them too.
- **The warp cannon is shared,** `glee_warpcannon`, the gunship's belly hands it one too. It asks its owner's gun where it fires from, where a shot lands, how it recoils.
  Recoil throws it back and rears it up, a kick at the muzzle. A shove into velocity alone eased out in a quarter second, a nudge.
- **Only a blast at its body hurts it,** npc_strider's gate, stronger than 50, within 200 of its body. Its legs are never targets, a rocket there doesn't even make it angry.
- **Every blast throws it,** `strider.ApplyKick`, kicked at the nearest part it reached, the cannon's recoil is one too. Only the hardest each think lands, a blast reaches its body and every piece at once. After a kick it braces, as for a shove half the kick's, easing off, for as long as the kick says, a blast's longer than its own recoil's. Still taking it, any foot it impales goes one at a time, at a gallop it lifted every foot at once, the opposite of bracing. The cannon's three at once comes before its kick.

### Footholds and support

- **Footholds are a lattice.** Every 35 units, traced along all three axes both ways, every front face hit. Brush only, built lazily around striders, kept. They're candidates, a live trace lands the real foot, props count.
- **Legs go straight through glass.** No footholds on it, and every trace that checks where a leg can go sees past it, `footholds.LegTrace`. Glass is the one world surface that breaks, and footholds are kept for the map, one on a window outlived the window. A leg through a window shatters it. The body's own traces still stop at glass. Not seen in game yet.
- **A* nodes are body positions,** footholds only score them. On the 3D lattice, height is which spot it picks.
- **One support test, everything reads it.** Reachable footholds flattened across up, into 12 angle bins. It holds if some turn puts a foothold under each leg, 120 degrees apart. A pole fills one bin and fails for free.
  Bins rank by the feet's own price, `support.FootholdPrice`. Ranked on weight, a degree flatter grass far off won every bin, and the open grass under its feet read weak.
  The world's footholds reach from the body's centre, the legs' from the hips ~30 below. Its own planted feet reach from their hips at the spot.
- **Overhangs hold less, they aren't refused.** One weight curve, floor 1 to ceiling 0.25. A sector's value is its best foothold, not a sum.
- **How high support holds it is a lever,** score times grip over how hard gravity levers it off. A floor has none.
- **Over its feet is a nudge, not part of holding.** Gravity through the body inside its footholds, a small cost when it isn't. A wall always pays it, so it only tips close calls.
- **Its own feet are support.** Planted feet are added to the cached world each pick, any way up a gripping foot holds 1.2, an impaled one 1.8, Grip in `sh_stridercfg.lua`.
  Grip is pressing in where it landed, it only waits a moment. Impale is a step of its own, a long hard stab, it costs a step and two feet holding the body meanwhile.
  An anchor holds in full driven in within 45 degrees of straight, fading to a plain foothold lying along the surface, `legs.AnchorHolds`.
  It picks as if any planted foot could be impaled. The cheapest few spots are priced with what anchoring them costs, so it leans to spots that need less, then it waits for the feet. A wanted foot is an anchor, it only steps if it must.
  Feet deciding for themselves, by surface, brace or home, went stale and missed the floor at a wall's base. A reluctant wanted foot stepped anyway, forever.
  Coming out of an anchor is the start of its next step, along its spike, slower out of an impale. A wait of its own before stepping had to be forced to step after, or a wanted foot anchored where it stood, and pulled out again, forever.
  Anchoring is only strategic. Driven in on every push, it anchored mid sprint.
  A foot that sank in by itself after landing was free, nothing earned the hold. An impale is a step it has to take.
- **Score spots ahead.** A pick weighs ~100 spots, scored on demand it hitched. It scores the next pick's spots on the way, a couple of ms a think.

### Legs

- **A home is measured from its own hip,** both at the plan, facing where it means to, in the support's frame. Two frames made the hind's home unreachable on walls.
- **A foot lands on a real surface.** Height is to the nearest surface holding it, a home is where the leg meets one. One plane across up was imaginary at a corner.
  Holding it means the footholds its support's bins took, ranked as the feet rank them, or straight down up. The nearest foothold of any surface read a wall or an overhang beside it as what it stood over, and the gap under a bridge was too low to go through.
  The plane's home goes onto the surface along up first, keeping how far out it is, then the leg's trace only cuts it short. Traced along the leg alone, near a wall the plane tilted under the floor on the far side, the far foot's home met the floor under the body, and it never reached out.
- **A step has to be worth it.** A foot only steps to land cheaper than where it stands, priced the way the planted foot is. Meaningfully cheaper, unless it must step.
  Must and hurried are two flags. Pinning a turn or impaling, it must go. Only overstretched, folded or dangling, it also hurries.
  Must skipping the check entirely, a pinned foot stepped to where it stood, still pinned, forever, need 1.90, swing 0.
  A foot with nowhere better keeps holding, only one out of reach lets go.
- **Pain is cost, never refusal.** Stretch past room to bend, the hind above its hip, a foot across the body from its hip (`legs.Outward`, from the body now and at the plan). Priced on home alone, a foot crept along the edge of reach forever.
- **A foot lifts only while enough stay down,** counted in feet holding it, not time. A foot holding nothing always goes first.
- **A step's time means something.** Length over a foot speed, quicker and lower when hurried. Moving, a foot keeps up with the body, the feet take turns, so it swings ~3x the body's speed. At the calm pace alone it walked off its feet.
- **A step is pull out, swing, stab, each only as long as it needs.** `legs.SwingPoint`, both sides.
  Only an anchored foot pulls out, back along the spike it's in, as deep as it was. A swing about the hip, folding in toward it, that's how it rises. The stab along the spike it lands on, with the body at the plan, fastest as it hits, it takes the step's time its length needs.
  How long the stab is comes from real things, the longest any asks: the gait, an impale's with nowhere to go, short walking, none running; a wall or ceiling, a grip's; a wanted anchor.
  Walking it sweeps, stops over the spot, and taps down quick, the stock walk's shape, at the spike's angle. Running it glances straight in, still speeding up, like the old swing with its end sped up. A longer stab folds in higher, and stops over the spot first.
  Every step stabbing, sprinting on flat ground stabbed for grip it didn't need. The old swing, a lerp plus a lift, stopped dead along the ground as it landed.
  A straight line bowed out between the ends lifted feet off the surface, not the hip, and an impale rose 220 straight up.
  The landing kick is how fast the foot hit, `legs.LandSpeed`, the stab's or the swing's.
- **A swing is planned once, as the step starts.** Its shape weighed, how far it folds in and out to either side, against the body, its own hip, the other legs and the world, all where they'll be by then. Nothing refused. Checked along every stretch, not points, a long swing passed between two, through the body.
- **A step closes in on where it lands,** less as it goes, keeping the shape and stab it set out with, until it stabs, or the last of the step with no stab. Re-planned per move, the legs looked low frame rate. Moved mid stab, it'd swipe sideways. One foot looks a think, the one due longest, every stepping foot looking in the same think stacked their searches into ~30ms spikes.
- **Taking off mid step, a foot reaches for the landing,** once a flight, timed to the body. A calm swing kept for ground the body left folded the leg.
- **An impale is the long hard end of a step.** It folds in high, and stabs from 180 back, a third of the step, cubed so it's fastest as it hits. Under a ceiling it stabs from as far back as there's room.
  It never closes in, it's set on where it was wanted.
  A dangling foot just reaches, it impales where it landed afterward. Landing, the feet are timed to the body, they impale once it's down.
  Pulling out takes three times a grip's.
- **Knees: one rule, both sides,** `legs.KneePole`, `legs.SolveKnee`. Out from the body, a little up. Bones built from two of their own axes, a shortest-way turn spun the leg. A knee almost along the leg leans on last frame's.
  A standing leg runs near straight down, so up mostly cancels along it. With up leading, the knee swung round the leg as the foot moved.
  The knee can't go above the hip standing, the hip's further over the floor than the shin is long. The pole only picks which way round the leg it bends.
- **The stance turns with the body, and turning drags.** Freeing the stance from the head smoothed the shuffle away, don't.
  Its frame is where the body means to face, flattened across its support, that facing's up flattened when there's no front left. On a floor that's the yaw. Facing away from a wall, the old aim nod was all that was left of its front, and it put the hind up the wall.
  Framed on where the body faces now, homes only moved once the turn had dragged the feet behind, and it pinned itself at a crawl.
- **The foot pinning a turn steps first.** The one furthest behind holds the whole turn back. Ranked on distance from home alone, any other foot could go before it, and an anchored one never went at all.
  Held back fully it must step, anchored or not.
  Behind is measured against the home it steps to, `plan.homes`, shared by the turn and the legs. Against the model's rest foot, a wide stance's home sat past the limit, and stepping home never freed it.
  It steps ahead of its home, by the turn its wants ask for over a step, never more than a step. Stepped just home, it was pinned again a moment later, and tapped.

### Moving

- **The body only goes as fast as its feet let it.** Each a slack 0 to 1, the slowest wins, and it never quite stops:
  a planted foot it's leaving nearing full reach, coming over a planted foot, held by fewer feet than its gait keeps down.
  Flown at a set speed it outran its steps, dragged the hind on walls, and climbed a building 1400 past its feet.
  Only planted feet in reach hold it, for support, slack and lift. A stepping foot holds nothing, that's what lets it fly over part of a step.
- **How it walks is momentum, not a mode.** It builds while footing is firm, the runway's clear for its stopping distance, and it's heading straight. It bleeds fast when any fails. The carrot's never a place to stop, only planting stops it.
  Not the feet keeping up, that was a loop. Firm is how strongly it's held, any surface. Slope changes stopping distance, not footing. Speed is measured across its support. Urgency only caps it.
  The gait is from how fast it means to go, the drive speed, 0 with nowhere to go, not momentum. Momentum is within the pace's pair, flat out at a mere move strode, two feet up at 200.
  Never from how fast it really goes, standing still stabbed long, the slow steps held the body back, and it never got up to speed.
  Every number that changes with speed is a row in Gait, one value at each of GaitSpeeds, in `sh_stridercfg.lua`. Per-number curves of speed points were dense and hard to scan.
- **The far spots are the helicopter's fan, across its support.** Places, not points, each taken to the height it wants there, so it follows slopes. Graded, aimed halfway between where it's going and where it wants to be, leaning in with real speed, plus the carrot and its last pick. The full grid close in.
- **Spots cost from the ground under them.** From the spot itself, every unit taller was a unit further from a carrot on the floor. Close to the carrot, across what holds it, it settles.
  The helicopter's 3D scatter landed in the air or the floor. A hard cone came up empty and stalled.
- **Think in springs.** Its legs spring it along its support's up toward the spot's height, as far as it's come across toward it. Across, the feet ease its velocity onto the brain's.
  How damped is how quick it really is: calm settles, flat out every landing rebounds. A leaving foot kicks it up once as it lifts, that's push off. Held up the whole stride, it ran standing up.
  Aimed at the spot itself, it leapt to rooftops, straight legged. Along the 3D line, it hung over spots below forever.
- **Bounding is the feet throwing it.** Nothing held, it can't steer, gravity has it. A foot landing ahead waits for the body. Flying over a spot counts as reaching it.
  In the air the landing is the plan, the feet reach for it all at once, wider and deeper the harder it lands. The ground is asked about at the height it'd stand at by choice, never mid bound.
- **Running is a gallop.** Big strides, a foot nearly due follows one already up, a beat behind the last to lift, so the feet fall in one after another and it bounds. All at once, it pronked. A leaving foot kicks it up and on, and flat out the feet are slow to pull it back, so the fling carries through the stride.
  Every foot up only where gravity presses it into its support, off a wall a bound is a fall. A bound's landing under `softLandingSpeed` is just the springs, its feet keep their own steps. Braced every stride it crouched and splayed, and timing every foot to the landing put them back in step, so it pronked.
  The feet plan around where the body will be as they land, `planAheadSeconds`, never the spot it's headed for. At a run that spot is ~400 ahead, plus the landing lead, so the resting spots were out of reach, every foot landed already due, and it flailed.
  It only bounds as much as gravity presses it into its support, a bound off a wall is a fall.
- **A shove it sees coming, it digs in for.** `strider.ExpectForce`, by name, anything can slot one in. Its cannon does from squaring up until it's recovered.
  A foot the shove presses into its surface holds by itself, every other comes down to impale, and it waits for them like any spot that needs them.
  Only for a shove harder than the springs take, a landing's `softLandingSpeed`, softer it only crouches and spreads. Any shove at all dug every foot in, a kick's brace easing off kept it re-impaling for its whole length, rooted.
  Waiting on its feet it still crouches toward the height it wants, never rises, a foot going in could be left overstretched. Held completely still, a rocket's hit couldn't even make it duck.
  The cannon asks for every foot impaled, and charges once two are all the way in. Stabs, then the charge with the last still coming down, that's the telegraph.
  It doesn't wait for all three.
  It crouches to its running height and spreads its feet, as much as a landing that hard would.
- **Hurt, it bobs and weaves.** The e2's. Fighting a threat, acting under 3/4 health, the hunt flips `strider.SetWeave` between crouched as low as it runs and as tall as it stands, quicker the more hurt, 6 seconds down to half of one. Each flip picks again at once, then it gets there at its own eased pace. The players time their shot to it.
  It replaced dodging each rocket's path, through the pick, the height that missed the path most and a cost near it. It never read in practice. Before that, a dodge on its own pulled it there at full stiffness and it flew off its feet, and crouching to brace for one put its body in the way.
- **With nobody to shoot, it shoots the rocket down.** Every ball gun round is airboat damage, `GLEE_STRIDER_BALLGUN`, what rockets take. Someone it can see comes first, the gunship's distracted by rockets, the strider only when the enemy's far off or out of sight. Nearly dead, the next rocket could finish it, so it comes before anyone, it breaks off a burst for one.
- **Its height eases.** A spot straight up or down had all its height at once, the springs flung it. Its height moves only as fast as it moves across, plus a little. Kept as a point, a height along up is a dot with the world position, its up wobbling a degree moved it tens of units, and it sank.
  - It learns rockets from blasts it takes. The inflictor won't say, it's the rocket, or the launcher in someone's hands. What was at the blast, moving, and gone the tick after, was the rocket. `rpg_missile` hurts first, then removes itself, so it's checked a tick later.
  - A rocket is its class and its model. One explosive barrel would have taught it `prop_physics`.
  - No scans, a server can have 8000 props. `FindByClass` walks every entity, `FindInSphere` builds a table of thousands. `OnEntityCreated` costs per spawn, not per prop, and it's only hooked while a strider's out and something's learned, the terminator's `oneterm_exists`/`noterms_exist`.

### The body points any way, from wants and legs

`sv_striderorientation.lua`. Forward and up vectors throughout, Euler angles break near upside down.
Small angles clamped to 8 degrees under an upright heading couldn't look up at someone above it, or hang from an overhang.

- **Two orientations.** Where it means to face, and where its body is. Held feet spring its hips toward where they'd be facing that, everything else kicks it off.
  One rotation alone only has the wants to spring toward, light ones would let a landing knock it way off. The wants turn where it means to face, never the body, or every kick folds into it.
- **Every want is an axis, a direction and a weight,** per radian off, all summed into one turn.
  - Heavy: looking straight at a threat, the cannon's own axis square to them once it's committed.
  - Light: looking at prey, the cannon toward a threat while it's owed a shot, facing where it's going, facing the wall it's on, upright (half on a wall, none under a ceiling, nothing else held its roll), upside down from feet above it.
  - Head first, body for the rest. Anything above level, the body has to look up at.
  - Upright and a look settle between them. Duelling someone above, it got ~80% of the way up, and the ball gun barely reaches past level. Looking up, upright only keeps its roll.
  - No band, room where nothing pulls. Squaring up once they left one was hysteresis, a mode. The light look brings it the rest of the way.
- **When it isn't a good idea, the legs say so, not a rule.**
  - Turning about any axis drags: the hips swinging off planted feet, a foot falling ~60 degrees behind round it.
  - A held leg heading back against its hip's own way out is coming through the body, it pushes the body round. Under a ceiling that's what flips it.
  - Not "underside toward the support", see Leaning the body to the footholds' up.
  - At speed it should hold steady, `legs.PlannedHip` puts the hips where it means to face, nothing plans the turn between. Only the drag holds it so far.
- **Kicks are spin.** The landing kick, a lifted hip's sag along gravity, its feet's push, `body.Kick` for anything new. A canned landing bump had nothing under it.
- **Hip springs are stiff along the support's up, soft across.** A leg pivots on its foot. Stiff every way, the hips ~30 under its middle held its pitch so a lifted corner barely sagged.

### Anims

- **The anims stop at the hips.** Idles, aim, gestures for the body and head. The legs and the walk's body motion are ours, from the steps.
- **Most are delta anims,** POST, turned about the bone's own axes. `anims.Add` only blends whole poses.
- **The body bone sits on the entity's origin,** offset by the posed root's real height.
- **Credit.** https://steamcommunity.com/sharedfiles/filedetails/?id=3835556860, permission given, anims included.

---

## Not built

- **Momentum that's momentum.** At speed it sweeps past spots and crabs back. The 0 to 1 is intent and has no direction. Feet with limited grip would give a turning circle, speed squared over grip, and the picker would know it. Rename the intent then.
- **How much it wants to move, apart from momentum.** Momentum's low wherever the ground holds it back, so it can't stand in for "going nowhere". The urgency cap is most of it, it lacks whether there's a carrot. Standing taller idle means feet in under it, homes first, never a taller number, no special case.
- **A* for long distances.** A lazy navmesh walker, and a full wall sticking pathfinder for when the enemy gets clever. It hands the hunt a carrot. The greedy picker is trapped by deep dead ends, and with no goal there's no revisit cost to wander out of shallow ones either.
- **Carrying what it stabs.** A medium prop stuck to the leg, carried, shaken or pushed off. A weld to a piece works on the server, the piece is recreated sometimes, and a weld to 50000 mass never breaks.
- **Digging through doors.** Lost behind a door, it walks over, finds no way on, and stabs round there, the terminator's helpers knock the door off its hinges. Doors and frozen props report no physics contact, they need the stab.
- **A braced hit throwing it less.** Bracing for a rocket only changes its stance, a new rule.
- **Holding steady mid stride while it turns.** `legs.PlannedHip` jumps to where it means to face, only the drag holds it.
- **A charge for a shot that never comes.** Owed forever it just keeps coming, the gunship bombs instead. A charge through them is the natural punctuation.
- **A passive tier carried by the walk anim.** Idle striders on the authored walk, paced by distance, the same lattice at stride resolution. The navmesh only says where to wander. Waking hands the feet over, or scrambles.

---

## Dead ends

### Brain and body

- **The flight navigator.** It steers by path_track, and for open air 300 to 2200 off the ground.
- **Hops of one size.** A wall band ~100 deep, 3 cell hops stepped clean over it.
- **Rewarding a spot for holding better than the world.** It stayed by its anchored feet forever.
- **A cruise height.** It stood tall on walls.
- **Goals measured only across their surface.** Anywhere under a ceiling goal counted. Carrots measure across and keep the reach.
- **Goals, reached and forgotten.** See A carrot, not a goal.
- **A cannon cooldown.** See Quiet, owed, telegraph, punctuation.
- **The engine strider's source as a reference for how it moves or fights.** Few lessons apply, the E2 and the gunship hold them. Its sounds, effects and physics are still worth reading.
- **Leaning the body to the footholds' up.** On a wall it stared up the wall.
- **Noclip bodies.** Straight through players.

### Footholds and support

- **Only up facing footholds.** No walls, no climbing.
- **Pass/fail support.** Can't say "possible but weak".
- **Building the whole map up front.** A million columns, seconds, tens of MB.
- **Back faces.** Displacements hit from under read as a ceiling on the floor.
- **A foothold behind a wall.** Trace before it counts.
- **Support that ignores height.** Standing tall, the legs barely spread.
- **Statics as the support test.** It fed every cost and pose, bare walls read as falling. A fix for one pose belongs in a cost term.

### Legs

- **Standing as tall as the legs reach.** The rest pose is at 98% reach, every move overstretched.
- **Letting go with nowhere better, re-stepping toward a home with nothing near, tracing only the cheapest few footholds.**
- **A tripod rhythm.** It hides the legs having no room.
- **Fixed step times, a cap on feet in the air, shortest-way bone turns, re-planned swings.** See Legs.
- **The anim's knees on a floor. Knees leading up over the body, or off the foot's surface.** See Knees.
  The surface in the knee rule fed the spike's axis, which priced footholds, so a drawing choice decided where feet landed.
- **Swings as world bows, an impale lifted straight off its surface.** See Every step is pull out, swing, stab.

### Anims

- **The engine playing sequences.** It fights the bones we set.
- **Playing the walk anims.** Their bob fought the legs, they're floor only, and paced by body speed. Their timings are still worth reading.
- **`a_idle_low` as a loop.** It's a crouch, its last frame is the low pose.
- **The anims' average root height.** The crouch drops the root ~280.

---

## Inspirations

Take what they learned, not how they did it.

### The engine strider (npc_strider.cpp)

https://github.com/ValveSoftware/source-sdk-2013/blob/master/src/game/server/hl2/npc_strider.cpp
Fair before brutal, take its timings, not its mercy. Its grace periods, missing on purpose, and pausing for player rockets are out.

- **Height as a weapon,** `GetWeaponLosZ`, crouch until the gun sees.
- **Lowering on slopes,** one stride ahead.
- **Bone followers,** props bounce off them, every hit passed to the strider, sight through them.
- **Footsteps from the feet,** sound and dust on landing.
- **The cannon's wind up,** aim, hold, beam, then the blast a beat later.

### The LVS strider (3835556860)

- **66 baked anims.** Idles, crouch, walks in 8 directions, aim poses, flinches, gestures. Its `ext_*` ones aren't in the addon.
- **The anim drives everything but the legs.** IK moves feet onto footholds, keeping the anim's knee.
- **Steps on the walk cycle's beat,** `R.CONTACTS`, `R.STRIDE`.
- **Body height from a plane through the feet,** capped by reach, sagging when a foot's too far.
- **Steps move the body.** A 4 unit dip on a 500 tall body, so it still glided. Ours is the server's kicks, only the lean off a lifted foot is still drawn.
- **A PD controller body,** gravity whenever the legs aren't holding.
- **A handful of numbers per foot,** the client works out the swing.
- **`SwingClear`** lifts a foot over what's in its way.
- **Its rig numbers,** hips, rest feet, thigh and shin, `sh_rig.lua`.

### The terminators

- **Teams are declared,** `isTerminatorHunterChummy`.
- Not their "players only, npcs once they hurt it", see Who it fights is the combine's.

### The glee gunship (lua/glee_flight/gunship/)

The closest thing to the strider. Get it close to this, its pacing is the best we have.
- Combine team, 37 second memory, sightings per target, spite and grudges and rage, rockets get its attention, health segments tune everything, a damage cap and floor.
- **The belly cannon is the strider's warp cannon,** c_strider.cpp's visuals and timings.
- **Attacks are owed, not cooled down.** The duel clock owes one, spite, a lost third, a crowd or a quiet gun owe one sooner, the cannon pays it when it has a shot.
  Its belly cannon still has a cooldown of its own between shots, the strider's cannon doesn't.
- **The orbit is a carrot.** Never aimed at the circle, an angle off the center line, sight checked along the heading, the radius adapting.
  Right for a flier, its standoff is the fight. Walked against one player, the standoff was all they felt.

### The squad creator E2 (data/expression2/squad_creator_template.txt)

Where this project started. The E2 spawns the engine strider, heavily scripted, and adds to it: the cannon, stepping on enemies, a paced bossfight, and more.
The gunship and this strider both use a port of its cannon.
Its firing logic inspired the gunship's cannon. Its sounds and warm up are ground truth, little else strider related carries over.
- **Pacing.** A 3 second tick, a cannon shot due every 15 ticks, 8 once badly hurt. Events jump the queue. It only takes a shot it already has, and keeps walking meanwhile.
- **Committing is the only stop, and it's loud.** `metal_stress1` at pitch 60, `NPC_Strider.Alert` swept from 120 to 100 over a second.
- **An alert on a new target,** or one more than 1000 from the last.
- **The ball gun was the engine's minigun,** pointed with `SetMinigunTarget`, 4 seconds of it at players, 2 at npcs, every 4 ticks healthy, 2 under 3/4 health, every tick under half. Damage x3, x2.2 under half.

### The glee helicopter

- **Speed is earned by room to stop,** looking further the faster it goes, slowing for the goal early.
- **A random graded fan beats a grid,** aimed halfway between where it's going and where it wants to be, biased by real speed, plus the goal and its last best.

