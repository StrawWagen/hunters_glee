# Hunter's Glee Design Guidelines

What fits in Glee, and how to build it so it lasts.
These are the best practices that have worked well for the project so far.

---

## Does it fit the gamemode?

The best ideas make escaping feel even more meaningful.
Escaping is the miserable struggle at the heart of Glee.

For changes proposed to the project itself, it's worth looking at them from every angle.
Game design, balance, how players might abuse it, what it does to a round, and to the rounds after.

Money printers are a good cautionary tale.
They turned DarkRP into a money printer defense gamemode, and the RP got lost along the way.
It's worth asking whether an idea pulls players away from the struggle to escape.

This matters most for contributions directly to Glee.

### Miseries can be brutal

A misery can be extremely hard to win, and Glee gladly makes room for ones that are.
The more people die to one, the higher its escape multiplier climbs.
So whoever finally beats it, gets paid for it.
Don't soften one because it looks unwinnable, make it rarer.
That's `chanceToBeVotable`, the percent chance it shows up in the vote. Most brutal ones sit at 0.5 or below.

### Treadmills in disguise

Some ideas quietly sign us up for more work every time something else gets added.
Those usually also mean it won't work with third party addons.

Say someone suggests an innate that detects landmines.
The first thought is a list of every landmine class.
But a "landmine" in Garry's Mod can be anything.
At most it'll have "mine" somewhere in its model or classname, and probably explode on death.
There are at least five different ways to make something explode on death, and classnames are never consistent.
The list would mean every addition after it, gets even more work.

[Sixth sense](lua/glee_shopitems/sh_sixthsense.lua) is a treadmill like this, and it's still in.
They can be added, they just need to be very worth it, like sixth sense is.

### Map treadmills

Ideas that need things placed by hand in certain maps won't be accepted.
This is the one hard rule here.

Adding a new map to a server should only ever take three steps:
1. Spawn into the map and fly around. Is it decent, or terrible?
2. Navmesh it with navmesh_optimizer, and make sure all the ladders and vents are generated. Optimize and save.
3. Load back into the map in the hunters_glee gamemode, and let it patch the map.
   If that takes too long, connect big groups of navareas. Save.

Anything that adds a fourth step is a treadmill for every server, on every map.

Say someone suggests bursting steam pipes.
They'd have to spawn randomly, on any map.
That means traces across the whole map, hunting for materials with "pipe" in the name,
and it'd still get it wrong somehow.
If an idea can't work on any map without hand placement, it doesn't fit.

---

## Where to start

Bargains and Miseries (spawnsets) are the most expandable systems.
They make great first PRs.

- Miseries: README, "Adding Spawnsets". Examples live in [lua/glee_spawnsets/](lua/glee_spawnsets/).
- Bargains and other shop items: README, "Adding Shop Items".

### Things the dead and escaped can spawn

The most valuable place to add something, and the most challenging.
Being dead is the most interesting and novel part of Glee, the ghost shop especially.

The dead shop has two kinds of item.
- **Sacrifices** can be profitable, they can make ghosts money.
- **Gifts** are ways for ghosts to apply influence.

The best of either are neutral parties, that get the living interacting.
They're also the hardest to come up with.
A Door Locker can help someone fleeing a hunter, or trap them.
Supplies help whoever gets there first. (A player, or a terminator?)
ETC.

Abuse is usually handled with cost, not hard caps.
Placing near the living, near clutter, or over and over gets more expensive.

Escaped players get **[Horrors](lua/glee_shopitems/sh_default_horrors.lua)**, on top of the rest of the dead shop.
They have the power to end or continue the round at will.
Every Horror is a reward for escaping, the most difficult part of Glee.
Horrors should reward their escaped placers with power or profit. (both at once?)

Most dead shop items are built on `screamer_crate`, see [sh_default_hauntingitems.lua](lua/glee_shopitems/sh_default_hauntingitems.lua)
and `shopHelpers.setupPlacable` in the README.

### Shop real estate

> Remove this section after the shop rewrite.

The shop is crowded right now.
Each new item, mutations included, makes the other options a little less valuable.
Bargains, Miseries and bank items don't have this problem.

### Bind real estate

Free keybinds are scarce too.
An addition that takes up a bind works best when it solves some bigger existing problem.

---

## Finding the right home for it

Glee often already has a system for what you're after.
Building on it tends to go better than a standalone autorun file.

Randomly spawning things is a good example, there are three ways:
- **Terminator events**, `lua/terminator_events/`, for rare spawns in the background.
- **The generic spawner**, `GAMEMODE:RandomlySpawnEntTbl`, for fire and forget random SENT spawns.
  See the example at the bottom of [sv_genericspawner.lua](gamemodes/hunters_glee/gamemode/modules/proceduralspawner/sv_genericspawner.lua).
- **The procedural spawner**, `GAMEMODE:addProceduralSpawnJob`, the full API the generic spawner is built on.
  It gives you real control over where and how things spawn.
  The beartrap, crate and flare spawners next to it are working examples.

Often the whole change fits in one hook, or one new folder in `gamemode/modules/`.

### Inside the gamemode, or outside it

- `gamemodes/hunters_glee/` holds Glee-specific code, and the entities that only make sense in Glee.
- `lua/` holds what should also work outside Glee.

Glee's weapons live in `lua/weapons/` so players can use them in sandbox and other gamemodes.
Support out there is limited, but the weapons themselves should work.
Some are tied to Glee's systems by design, like the tissue reclaimer, and that's fine.

### HUD and menus

Everything Glee draws on screen goes through the style system, in [lua/glee_hud/](lua/glee_hud/).
It's what gives Glee one consistent look, the HL2 HUD while alive, soulthought while dead.
A color, font or sound changed in a style changes everywhere that uses it.
High contrast mode and switching styles on death come along for free.

A hardcoded `Color()` or font opts out of all of that, and becomes one more thing to hunt down next time the look changes.

### Flashing lights

Anything that flashes or strobes has to respect the "Flashing lights" setting.
Check `terminator_Extras.glee_FlashingLightsOn()` before drawing it.
With it off, leave the flashing out, or hold it still.

### Assets

Models, textures, sounds, particles, icons, this goes for all of them.

**Credit everyone.**
Whoever ported it to Garry's Mod, then the original author, or the game it came from.
Anyone who made custom parts for Glee gets credited too.
It goes at the top of the Lua file that uses it, [termhunt_annabelle.lua](lua/weapons/termhunt_annabelle.lua) is a good example.

**Keep it in a glee folder.**
That's `models/glee/`, `materials/models/glee/`, `sound/hunters_glee/` and `particles/glee/`.
It means we rarely conflict with other addons.
Icons are named after their class instead, see [Icons](README.md#icons).
Overriding the base game's files, or another addon's, is best avoided.

Models remember where their materials are, so moving the files isn't enough.
Recompile the model with [Crowbar](https://developer.valvesoftware.com/wiki/Crowbar), pointed at the new folder.

**Only bring what it needs.**
Every player downloads all of Glee, so every megabyte counts.
Around 1 to 5 MB is ideal, for everything you're adding.
That's a target to hit, not a hard limit.
Ported addons often come with files nothing uses, leave those behind.

Big additions can still be worth it, the music update was.
Custom work made for Glee gets more room too.
They just need to earn their size.

**Test it on its own.**
Other addons can quietly fill in for missing files, like the one you ported from, or the Workshop version of Glee.
It'll look fine to you, and broken to everyone else.
Uninstall them first, then check with `whereis materials/path/to/file.vtf` in console.
It should only find your copy, or nothing if you deleted the file.

#### Making assets smaller

Find the cheapest fix for the asset in front of you.
Keep it the same type of file, don't convert it just to make it smaller.
Lowering the resolution is almost always the biggest win.

- **Textures:** A 4k texture is never needed in a game this old.
  1024 is a ceiling for a viewmodel, like the AR3's, not a target.
  Things seen from across a room can go much lower.
  [VTFEdit](https://nemstools.github.io/pages/VTFLib-Download.html) resizes a `.vtf`, keep it a power of two.
  Save as DXT1, or DXT5 if it has alpha, not uncompressed `BGRA8888`.
  DXT can smear normal maps, so check those in game.
  One that's already DXT at a sensible size is done, leave it.
- **PNGs:** Resize and compress them, they don't need to become a `.vtf`.
  Icons have their own process, see [Making an icon](README.md#making-an-icon).
- **Sounds:** The exception, `.ogg` or `.mp3` instead of `.wav` is fine, but seamless loops may need to stay `.wav`.
  Source only plays certain bitrates, so test every converted sound in game.
- **Models:** Don't try to compress them, it's not worth the pain.
  Pick ones from authors who understand model optimisation.

### New enemies

New enemies work best built on the terminator base, `ENT.Base = "terminator_nextbot"`.
Spawnsets, the shop, status effects and plenty more expect it.
[terminator_nextbot_infernalskeleton.lua](lua/entities/terminator_nextbot_infernalskeleton.lua) is a working example.

---

## Things that break quietly

### Prediction

Every weapon in Glee feels as close to perfect as it can at 100 ping, even 200.
It'd be great to keep that streak going.

`net_fakelag 50` in console simulates 100 ping, `net_fakelag 100` simulates 200, and 0 turns it back off.
Test in a multiplayer game, singleplayer doesn't predict anything.

Movement mechanics are especially fickle with prediction, so they're worth extra testing.
Sprinting on [the hands](lua/weapons/termhunt_hands/shared.lua) is the one to learn from.
While the client waits on the server, it runs the same moves over and over.
So sprinting only saves its new speed the first time, or laggy players would speed up too fast.
It's the example for hot hooks too, right below.

### Hot hooks

A hook that runs all the time costs something every frame, for every player.
`GM:Move` and its family, `Think`, `Tick`, `OnEntityCreated`, `EntityTakeDamage`, things like that.
That's easy to miss alone in sandbox, but Glee has to run with 24 players online.

**Look for a one-time event first.**
When a player dies, `PlayerDeath` sets off their [sticky SLAMs](gamemodes/hunters_glee/gamemode/modules/stickyslams/sv_stickyslams.lua), so no SLAM has to keep checking on its owner.

**No event for it? Bail early.**
Sticky SLAMs need to see every player's clicks, every tick.
So the first thing that hook does is check for a held SLAM, and stop there for everyone else.

Use termhunt_hands's running code as an example of correctly managed expensive logic that always runs in the background.
