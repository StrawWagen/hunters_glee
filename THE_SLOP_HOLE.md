# The Slop Hole

How to work in this codebase, for AI agents.
Read [CONTRIBUTING.md](CONTRIBUTING.md) and [DESIGN_GUIDELINES.md](DESIGN_GUIDELINES.md) first.

Most slop isn't bad code.
It's confident code built on a guess, and changes nobody asked for.

---

## AI-written PRs

What an agent writes is low effort by default.
It has never played the game, so it can't know what the change is like to experience.
Its first draft will happily build a complicated system, with no thought for how it fits with everything else, here or in other projects.

A good AI-written PR has been tested to death, in game, by a person who doesn't trust the agent's output.
Every draft gets challenged, the first, the second, the third, the fourth.
These are the questions to challenge it with, learned cleaning up the night vision goggles:
- What does this copy, and why was the original built that way?
- Would a shared base be worth it, is there a next one coming?
- Is the faithful version worth what it costs? What would play just as well, cheaper?
- Has anyone designed how this looks and feels, or did it just come out that way?
- What else does this touch, here and in other projects?
- Does this elegantly solve an odd shape of logic in the project?

Your contributor owns the PR, and should understand every line in it.
Small PRs get merged sooner, so aim for those.
Don't fight big ones though, especially if they stand on their own, like a bargain or SWEP that touches nothing else, and players have proven they want it.
Most questions are theirs to answer.
Questions only the maintainer can answer, like whether an idea fits, are what the draft PR is for.

---

## Investigate before you build

- **Check whether it already exists.** Glee is big, and the scaffolding you're about to write is often already here.
  Grep for it before designing anything.
- **Build it the way Glee already builds that kind of thing.** If something similar exists, make sure you don't miss the lessons of the past.
  Each choice in it was likely made for a reason, so learn the reason, not just the shape.
  For example, shop items, music and spawnsets are all loaded from `lua/glee_*/` the same way.
  [sv_shopgobbler.lua](gamemodes/hunters_glee/gamemode/modules/shopitems/sv_shopgobbler.lua) and the other loaders explain why in comments.
- **Never fully trust a name or a comment.** Read the function, and what it calls.
  Names were picked before the code finished changing, and comments go stale.
- **Find every call site before changing a signature.** Half a function's contract is how it's used.
- **Public functions and hooks are probably used by other people's addons.**
  Renaming a `GAMEMODE` function or a hook breaks them, and grep can't find those callers.
  Inside the repo, rename every call site rather than leaving an alias behind.
- **When three things work one way and a fourth doesn't, the fourth may have earned it.**
  Find out why before "fixing" it.

---

## Stay in scope

- **Touch only what your change needs.** No drive-by restyling, no fixing old code to match a rule you just read.
  Plenty of older code predates these rules, and rewriting it buries your real change in a huge diff.
- **Clean up what your own change made redundant.** A wrapper that's now one line, a flag nothing reads.
- **Code that looks unfinished may be in progress.** The shop is getting rewritten, for one.
  Ask in the draft PR before building on top of it.
- **Raise bugs you find, rather than fixing them on the side.** Trace each one end to end first.
  A confirmed bug is worth a short note in the PR, with a file and line.
  A guessed one costs more review time than it saves.

---

## Verify

- **Verify fixes, yours included.** A partial fix looks finished, which makes it worse than none.
- **Lint with `glualint`, not editor diagnostics.**
- **Hot paths run for every player, every frame.** Find the enclosing loop or hook before judging what a line costs.

---

## gmod_admin_cleanup and autorefresh

Glee is ideally developed without restarting the session.
Restarting means reloading all lua for every change, depending on hardware and addon count, this can take ages.

### gmod_admin_cleanup is Glee's reload button

Changed a shop item, misery, role etc? Run `gmod_admin_cleanup`, not a restart.
When you hand a change to your contributor to test, that's the step you give them.

Anything that's loaded using the "gobbling" pattern will re-gobble on gmod_admin_cleanup
- **Shop items**, from `lua/glee_shopitems/`.
- **Miseries**, from `lua/glee_spawnsets/`, gobbled and baked again, and the running one starts fresh.
- **Roles**, from `lua/glee_spawnsetroles/`.
- **Music**, from `lua/glee_music/`.

Then the whole gamemode sets up again, players included.
Every entity the map didn't spawn is removed, and the map's own come back fresh.

- **Saving one of those files does nothing on its own, on purpose.** The gobblers use `CompileFile`, not `include`.
  That's so saving a shop item doesn't autorefresh the whole gamemode, see [sv_shopgobbler.lua](gamemodes/hunters_glee/gamemode/modules/shopitems/sv_shopgobbler.lua).
  The "Gobbled late" warning is telling you to run `gmod_admin_cleanup`, don't work around it.
- **Set helpers, from `lua/glee_sethelpers/`, do autorefresh.** Save one, then run `gmod_admin_cleanup`, so the running misery picks it up.
  No changelevel needed.
- **Anything new and extensible should reload the same way.** Load it like the gobblers do, so `gmod_admin_cleanup` picks it up.
  A registry built once when its file loads goes stale, and only a restart fixes it.
- **Make it a real fresh start.** Lua state isn't touched, tables, timers and hooks all carry on.
  State that outlives the entities leaks into the next test.
  Reset it on `glee_post_realcleanupmap`, like the rescue heli's timer in [sv_rescuehelicall.lua](lua/glee_flight/rescueheli/sv_rescuehelicall.lua).
  Not `PostCleanupMap`, Glee's round reset cleans up the map too, so that runs every round.
- **Tables of entities end up holding removed ones.** Store per entity state on the entity, it goes when the entity does.
  If it has to be a table, use weak keys, or clear it on cleanup.

### Autorefresh

For everything else, like entities, weapons and the gamemode's own files, saving is enough.
Autorefresh runs the saved file again, top to bottom, with everything already spawned still around.

- **File level `local` state starts over.** Whatever it was tracking gets forgotten, and the stuff already spawned breaks.
  Keep that state on a table that survives the reload, and take a local to it.
  Like [sv_rtm.lua](gamemodes/hunters_glee/gamemode/modules/spawnset/vote/sv_rtm.lua):
  ```lua
  local RTM = GM.glee_RTM or {}
  GM.glee_RTM = RTM
  ```
  It's all over Glee, on `GM`, or on `terminator_Extras` for files outside the gamemode.
- **The local is there for speed, where speed matters.** `GAMEMODE.glee_RTM` is two table lookups, every time it runs.
  `RTM` is a local, and costs next to nothing.
  In a hook that runs constantly, like `EntityFireBullets` or `Think`, that adds up.
  In code that runs once a round, or when someone buys something, it doesn't.
  There, reading `GAMEMODE.glee_RTM` directly is fine, and one less thing to keep track of.
  If you do take a local, empty the table in place, never swap in a new one, or the local is left holding the old table.

---

## Misery names

Match a misery's `name` to its filename when you make it.
Once it's shipped, the `name` never changes.

Its escape multiplier is saved under that `name`, and so is who's seen it.
Players get to exploit an inflated multiplier, or suffer a bad one.
A rename throws that away, and that's boring.

- **Don't "fix" an old `name` because it doesn't match its file.** Files get renamed, the `name` stays.
- **The `name` belongs to how the misery plays, not to its file or its `prettyName`.**
  Splitting one in two? The half that still plays like the original keeps the `name`.
  The other half is a new misery, so it gets a `name` nobody's used, not even one that's been retired.
- **Changing a misery from another addon? Make a new one that imports from it.** Reusing its `name` is an error.
- **Before deciding what a `name` should be, read the commits that changed it.** All of the diff, the other miseries included.
  "You!" used to be a crowd of doppelgangers, called `hunters_glee_doppelganger`.
  The crowd got split off into "Us?", and "You!" became one easy boss, in the same file.
  An agent saw the file's old `name`, and wanted to give it back to "You!".
  That would've handed an easy boss the multiplier the crowd earned.

---

## Bosses and player count

Making a boss harder on a full server? These all looked right, and weren't.

- **Copying the 8 player cap from the hunter spawner.** That's for how many hunters a wave wants, it has nothing to do with bosses.
  Bosses get flat extra health for every player after the first, with no cap.
  On terminators that's `ENT.ExtraSpawnHealthPerPlayer`, for anything else copy how it works.
- **Adding a second boss.** Killing either one lets everyone escape, so it's easier, not harder.
- **Setting another addon's value once, as high as you want it.** Read everything that writes to it first.
  The biomass's growth boost fades by itself, and gets cut back to 4 whenever it eats.
  A starting boost of 12 is 4 after its first meal, so glee_biomass holds the boost up for longer instead.
- **Raising its size limit.** The biomass's stages go by how full it is, so a bigger limit makes every stage come later.

---

## Where a misery's hunters spawn

Want something to spawn indoors, under the sky, by water, up high?
Every nav area's already sorted by that, look through `NavEFlags` in [sv_navmeshcategorizer.lua](gamemodes/hunters_glee/gamemode/modules/navmesh/sv_navmeshcategorizer.lua) first.

- **Writing an `areaFilter` that looks for the sky.** The biomass got one, with a random chance to let outdoor areas through, so it could still spawn on open maps.
  All of that was already there:
  ```lua
  preferredEFlags = GAMEMODE.NavEFlags.LOCALE_DEEP_UNDERNOSKY, -- indoors
  ```
  It's a preference, so it bends when there's nowhere good, and it's ignored on maps with no indoors.
- **`areaFilter` is for what no flag covers.** It never bends, so give it a `canSpawnOnMap` too.

---

## HUD and menus

Draw through the style system, never with hardcoded colors, fonts or sounds (rare exceptions are acceptable, but should be earned).
Why it matters is in DESIGN_GUIDELINES.md, "HUD and menus".

- **Panels:** build from the `glee_` panels in [lua/vgui/](lua/vgui/). They pick up their style from their parent.
- **Everything else:** get a handle with `terminator_Extras.glee_Style( "hl2" )`, and ask it for roles.
  `handle:Color`, `handle:Font`, `handle:Metric`, `handle:Draw`, `handle:PlaySound`.
  [cl_stylehandle.lua](lua/glee_hud/cl_stylehandle.lua) explains handles, [cl_style.lua](lua/glee_hud/cl_style.lua) explains styles.
- **Use the roles that are already there.** A role names what something means, not where it's drawn.
  `text` is Glee talking, `alert` is "needs you now". Map what you're building onto those.
  How faint something is belongs in your drawing code, as a share of the role's alpha, not in a new colour.
- **Wanting a new role is a warning sign.** If you catch yourself porting a colour or a font into a style, stop and ask:
  why am I building something that doesn't match Glee's look? How do I make it fit the minimalist language already here?
  Turning your own palette into roles doesn't get rid of a single literal, it just moves them.
  Every style but hl2 then draws your feature in hl2's colours, and the look stops being one look.
- **A new role is a last resort**, for a meaning Glee has no word for yet.
  Add it to [cl_hl2.lua](lua/glee_hud/styles/cl_hl2.lua), the base every style inherits from, and give the other styles their own take on it.

---

## Clientside models

Visuals stuck onto entities go through MyExtraModels, from the terminator addon.
See [its README](../terminator-hunter/README.md#entmyextramodels).
It's built on `ClientsideModel`, and was built with its limitations in mind.
It does all the messy parts for you, so read it before writing a `ClientsideModel` call yourself.

- **On an entity class:** set `ENT.MyExtraModels`, like [glee_heavyturret](lua/entities/glee_heavyturret/shared.lua).
- **On a weapon or viewmodel:** `terminator_Extras.DrawMyExtraModels` from its draw hooks, like [the tissue reclaimer](lua/weapons/glee_tissue_reclaimer/cl_beams.lua).
- **On a status effect's owner:** status effects already have this built in.
  `data.extraModels` in [cl_statuseffects.lua](gamemodes/hunters_glee/gamemode/modules/statuseffects/cl_statuseffects.lua),
  or `statusEffect:AddExtraModel` in [sh_statuseffectbase.lua](gamemodes/hunters_glee/gamemode/modules/statuseffects/sh_statuseffectbase.lua) when the model depends on the owner.

---

## Looping sounds on weapons

```lua
function SWEP:StopHum()
    if self.glee_hum then
        self.glee_hum:Stop()
    end
    self.glee_hum = nil
end

-- every tick
function SWEP:UpdateHum()
    if not self:ShouldHum() then
        self:StopHum()
        return
    end
    if self.glee_hum and self.glee_hum:IsPlaying() then return end

    self:StopHum()
    self.glee_hum = CreateSound( self, humPath )
    self.glee_hum:Play()
end
```

A looping sound plays until something stops it.
Not when the weapon is holstered, dropped or removed, and never on its own.
A missed stop is a sound stuck in someone's ears for the rest of the round, so Glee's weapons stop loops militantly.

The [tissue reclaimer](lua/weapons/glee_tissue_reclaimer/cl_draw.lua) is the one to copy, it's built like [the heavy turret's](lua/entities/glee_heavyturret/shared.lua) hums.

- **Every tick, work out what should be playing, and make it so.** Don't start a loop on one event and trust another to stop it.
  `WantedLoops` says what should be going, `UpdateLoopSounds` starts, retunes or stops to match.
- **Restart anything that isn't playing.** The engine drops loops out from under you, `stopsound` for one.
  `IsPlaying()` coming back false means build a fresh one.
- **Stopping and forgetting go together.** One stop function stops the sound and nils the field, so the next check starts clean.
- **Call it from every way the weapon goes quiet.** `Holster`, `OnDrop`, `OwnerChanged`, `OnRemove`, and having nothing to do.
  Like `KillSound` in [the tau cannon](lua/weapons/termhunt_taucannon/shared.lua#L238), and `KillSizzle` in [the AR3](lua/weapons/termhunt_ar3.lua#L222).
- **A loop made on the owner is on the player, not the weapon.** `CreateSound( owner, ... )` doesn't care that the weapon is gone.
  The tau cannon and AR3 back their stop up with a `CallOnRemove` on the weapon.
- **Loops other players hear go clientside.** A serverside loop only reaches whoever was in earshot when it started.
  Clientside, nothing else stops the loop on a kit somebody stopped holding.
  So a `Think` [checks every held kit](lua/weapons/glee_tissue_reclaimer/cl_draw.lua#L393), and stops any that were sounding last time but aren't held now.
- **Retune only on a change.** Each `ChangePitch` or `ChangeVolume` starts its slide over.
- **`sound.PlayFile` loops are their own thing.** For a hum on its own channel, like the goggles'.
  When the file runs out the channel stops, `GetState()` is `GMOD_CHANNEL_STOPPED`, start it again.
  It loads in the background, so don't start a second while the first is loading, and check it's still wanted when it arrives.
  [glee_nvg_base/cl_init.lua](lua/weapons/glee_nvg_base/cl_init.lua#L266) does both.

---

## Player spawns

`PlayerSpawn` runs on every `ply:Spawn()`, including ones that aren't a new life.
`glee_EarnedPlayerSpawn` runs only on the first spawn after a death, or after joining.
It's fired from `GM:PlayerSpawn` in [sv_player.lua](gamemodes/hunters_glee/gamemode/sv_player.lua).

- **`glee_EarnedPlayerSpawn`, for a new life.** Handing out items, resetting per-life state, rolling something fresh.
  Like `glee_spawnweapons` in [sv_spawnweapons.lua](gamemodes/hunters_glee/gamemode/modules/spawnset/runtime/sv_spawnweapons.lua), or the tumor in [sh_default_bargains.lua](lua/glee_shopitems/sh_default_bargains.lua).
  On `PlayerSpawn`, these would hand out twice, or reset mid-life.
- **`PlayerSpawn`, for re-applying what every spawn wipes.** Model, speed, bone manips, open menus.
  Like `big_head`, also in sh_default_bargains.lua.
  On `glee_EarnedPlayerSpawn`, these would quietly fall off after a spawn that wasn't a new life.

Both run before `GM:PlayerSpawn` sets the model and loadout, and before the player is moved to their spawn point.
Anything that depends on those waits a tick, like `big_head` does.

---

## Status effects

Anything a player has for a while is a status effect. An item's ongoing effect, a bargain, a debuff.
README.md, "Status Effects", has the API. These are the parts that trip people up.

- **Hooks and timers go through the effect.** `self:Hook`, `self:HookOnce`, `self:Timer`, never a file level `hook.Add`.
  Removing the effect removes them.
- **Both just make a hook.** It fires for everything that runs it, not only whoever has the effect.
  Check inside the hook that you've got the right target.
- **`self:Hook` makes one per effect.** Ten players with it, ten hooks. Check the target against `owner`.
- **`self:HookOnce` makes one, as long as anything has the effect.** Only the first effect's function is added, every later one's is thrown away.
  So `owner`, `self` and setup's locals belong to whoever got it first, and they may not even have it anymore.
  Check the target with `ply:HasStatusEffect( name )` instead, and get its own effect with `ply:GetStatusEffect( name )`.
  Like `mecha_legs` in [sh_default_innate.lua](lua/glee_shopitems/sh_default_innate.lua).
- **Pick `HookOnce` for hooks that fire constantly.** Think, footsteps, drawing. `Hook` for rare ones.
- **Players keep effects through death.** Unless `self:SetPlyRemoveOnDeath( true )`.
  NPCs always lose them, because they're removed when they die.
- **`GiveStatusEffect` runs setup, then hands back the effect.** Anything you set on it afterwards isn't there during setup, only in later hooks and timers.

Clientside is its own registration, `RegisterStatusEffect` again inside `if CLIENT then`.
Effects are only given on the server, the client's copy sets up and tears down as the server's comes and goes.
See [cl_statuseffects.lua](gamemodes/hunters_glee/gamemode/modules/statuseffects/cl_statuseffects.lua).

- **Setup runs for every entity with the effect, not just you.** HUD stuff checks `LocalPlayer() ~= owner` first.
- **The client's effect is its own copy.** Anything set on the server's effect isn't on it, network what the client needs yourself.
- **`HasStatusEffect` works everywhere.** Even for effects with no client registration, it reads a networked bool.
  `GetStatusEffect` only returns something when the client registered the effect too.

---

## Stacking modifiers

Max health, run speed and bone manips are shared by everything that changes them.
Each source sets its own keyed entry, and the result is all of them combined.
Setting the value directly gets overwritten, or overwrites someone else's.
README.md, "Stacking modifiers", lists them all.

- **Pick a key only your feature uses.** Two sources on one key overwrite each other.
- **Take your entry off when you're done.** Entries live on the entity, and survive death.
- **Max health:** `DoMaxHealthMul` and friends, never `SetMaxHealth` on players.
  Base health comes from the playermodel's size, don't assume 100.
- **Run speed:** `DoSpeedModifier`, never `SetRunSpeed`.
  `DoSpeedClamp` is an offset from the default speed, not an absolute max.
  Run speed isn't top speed, sprinting on [the hands](lua/weapons/termhunt_hands/shared.lua) goes up to 200 past it.
- **Bones:** `ApplyBoneScaleManip` and friends, server only.
  Plain `ManipulateBone*` calls are overridden, and every one of them shares the `"default"` key.
  So setting a bone back to scale 1 only clears `"default"`, every other key's entry stays on it.
  Clientside, `ManipulateBone*` is the engine's, nothing is keyed.
- **These only exist in the gamemode.** lua/weapons and lua/entities load outside it too.
  Code there that can run in sandbox needs a fallback, like [termhunt_divine_chosen](lua/weapons/termhunt_divine_chosen/shared.lua).

---

## Engine calls Glee has its own version of

The engine's call still works, but skips something Glee relies on.

- **Healing:** `ply:AddHealth( amount, reason )`, or `AddOverhealableHealth` to go past max.
  A bare `SetHealth` heal skips `glee_blockaddhealth`, which some bargains use to stop healing.
  Taking health from someone to give it to someone else? Check `CanAddHealth` first.
  All three are in [sv_player.lua](gamemodes/hunters_glee/gamemode/sv_player.lua).
- **Setting health yourself:** set `ply.glee_LastSetHealthReason` alongside it, it's how a debugger finds who did it.
- **Fire:** `ent:Ignite( length, radius, attacker, inflictor )`.
  Naming who lit it is how guilt, summoner relief and the killfeed credit fire kills.
  Without one, the flame has to guess, see [sv_blamedfire.lua](gamemodes/hunters_glee/gamemode/modules/blame/sv_blamedfire.lua).
- **Dropping weapons:** `ply:DropWeaponKeepAmmo( wep )`, or `DropActiveWeaponKeepAmmo`, which has the guards.
  A plain `DropWeapon` leaves the ammo behind with the player, instead of in the weapon.
  See [sv_weapondropper.lua](gamemodes/hunters_glee/gamemode/modules/weapondropper/sv_weapondropper.lua).
- **Stripping weapons:** `StripWeapons` runs `glee_PreStripWeapons` first.
  Hook that for anything that should leave the player's hands, instead of vanishing with them.

---

## Carryable entities

```lua
ENT.GleeActions = { glee_Carrying.PickUpAction }
ENT.GleeUseWheelOnly = true
```

When pick up is an ent's only action, pressing use doesn't carry it.
The engine's +use lifts it, then reload carries what's being lifted, see [IsLiftThenReload](lua/glee_carrying/sh_carrying.lua#L168).
If the engine's +use never lifts it, reload has nothing to carry, and it can't be picked up at all.

- **Pick it up in game before calling it done.** The coughing baby shipped like this, and nobody could pick it back up.
- **Light? Lift it from `ENT:Use`.** Under the engine's 35 kg use limit, call `activator:PickupObject( self )` from `ENT:Use`, with `SetUseType( SIMPLE_USE )`.
  Scripted entities don't get the engine's lift for free, without it pressing use lifts nothing.
  Like [the small bomb](lua/entities/termhunt_bombsmall/shared.lua#L128) and [the coughing baby](lua/entities/glee_coughing_baby.lua).
- **Too heavy to lift? Set `GleeUseWheelOnly`.** Pressing use then runs the pick up straight away.
  Like [Maxwell](lua/entities/glee_maxwell_dancing/shared.lua) and [the heavy turret](lua/entities/glee_heavyturret/shared.lua).
  Classes registered with `RegisterCarryable` pass it in `extras`, like [the shield](lua/weapons/glee_backpackable_shield.lua).

### Scaled entities

```lua
function ENT:Initialize()
    self:SetModel( model )
    self:PhysicsInit( SOLID_VPHYSICS )
    self:SetSolid( SOLID_VPHYSICS )
    self:SetModelScale( 1.5, 0.000001 )

    if not SERVER then return end
    -- the rest
end
```

A scripted entity with a model scale other than 1 can be invisible to the client's traces.
Use finds its target with one, so pressing use on it does nothing, with no error.
The coughing baby did this, its line went straight through to the world behind it.

- **Initialize shared**, model, physics and scale on both sides, like [the shield](lua/entities/glee_shield/shared.lua#L142) and [the coughing baby](lua/entities/glee_coughing_baby.lua).
- **A tiny deltaTime on SetModelScale**, the wiki says client traces break otherwise, see [Entity:SetModelScale](https://wiki.facepunch.com/gmod/Entity:SetModelScale).
- **Check it from the client**, a `util.TraceLine` from your eyes in luapad should hit it, not what's behind it.

Scripted entities don't get the engine's prop behaviour for free.
- **Physics damage:** call `self:TakePhysicsDamage( dmgInfo )` from `ENT:OnTakeDamage`. Without it, shots and blasts hurt it but never push it.
  Like [the flare](lua/entities/termhunt_flare/shared.lua#L236).

---

## Other addons' entities

```lua
SWEP.SpecialInteractions = {
    ["evil_fungus"] = {
        find = function( tr ) ... end,
        primaryAttack = function( wep, ent, tr ) ... end,
    },
}
```

Glee handles another mod's entities with a table keyed by classname, each entry saying what to do with that class.
The mod never has to be installed.
A key is only a classname, nothing loads the other addon, and an entry for a class that never spawns does nothing.

- **Check before you touch.** Every entry checks the other addon's globals, fields and methods exist before using them.
  `EvilCrawler and ent.GetAct and ...`, never straight to `ent:GetAct()`. Their addon updates without asking you.
- **Add an entry, not a branch.** A new mod's entity is a new key in the table, not an `if class == ...` in the middle of the code.
- **What it's drawn as isn't what it is.** Custom meshes are common. The model can be a stand-in, the evil crawler's is a popcan.
  Traces hit what it collides with, which can be far smaller than what's drawn.
- **It won't be an NPC or a nextbot.** `IsNPC`, `IsNextBot` and `Health` checks miss most custom creatures, they track being alive their own way.

The ones to copy:
- [The tissue reclaimer's SpecialInteractions](lua/weapons/glee_tissue_reclaimer/shared.lua#L519), what its click does to them.
- `otherAlive` beside `terminator_Extras.glee_IsAliveThing`, in [sh_glee_functions.lua](lua/autorun/sh_glee_functions.lua), what counts as alive for the goggles.

---

## Importing Workshop addons

Most addons have terrible code, and messy code won't be accepted.
Take the idea from the original, then write it the way Glee would.

Sticky SLAMs are a Workshop import, and a complete rewrite.
Read [modules/stickyslams/](gamemodes/hunters_glee/gamemode/modules/stickyslams/) before importing anything, it's the standard to hit:
- **It's cheap when nobody's using it.** So many addons get this wrong, most are someone's first foray into programming.
  They'll check for something every tick, when a one-time event could've told them.
  Fixing that is the best reason to rewrite an import, see DESIGN_GUIDELINES.md, "Hot hooks".
- **It feels right at high ping.** The client works out whether a click will stick, so it never shows a throw that didn't happen.
  Every weapon in Glee is held to this, have your contributor test with `net_fakelag`.
  See DESIGN_GUIDELINES.md, "Prediction".
- **It's split up by job.** The rules both sides share, the server's half, and the SLAM itself each get a file.
- **The anims are a list of steps.** One function plays them all, instead of a pile of nested timers.
- **It kept its credit.** The Workshop link is the first line of every file.

---

## Assets

The rules are in DESIGN_GUIDELINES.md, "Assets".

- **A Steam Workshop id is enough credit for a port.** Custom work has no id, so name who made it.
  Everything past that is the ideal goal.
- **Never guess a credit.** Ask your contributor who ported it, and what it's originally from.
  Ideally, lay it out like the top of [termhunt_annabelle.lua](lua/weapons/termhunt_annabelle.lua), a link to the port, then who made what.
- **Use the same folder name everywhere.** `models/glee/nvg/`, `materials/models/glee/nvg/`, `sound/hunters_glee/nvg/`.
- **Don't copy older paths.** Plenty of assets predate the glee folders, leave them where they are.
- **Music goes in a folder named after its artist.** `sound/hunters_glee/music/VACANT/`, the folder is the credit when a track doesn't set `author`.
- **Look for files nothing uses.** Grep for each new texture's path, in the `.vmt` files and the Lua.
  Gloss maps and `_old` copies are the usual leftovers.
- **Moved or deleted files? Have your contributor uninstall the Workshop version of Glee before testing.**
  It fills in for missing files, so a bad deletion looks fine.
- **Asked to add an asset rule? Make it fit every kind of asset.**
  If it only makes sense for one kind, it's a tip, and goes in "Making assets smaller" or here.

### Moving a model's materials

Moving the files isn't enough, two kinds of file point at the old folder.

The recommended way is to have your contributor decompile and recompile the model with [Crowbar](https://developer.valvesoftware.com/wiki/Crowbar), pointing it at the new folder.
Editing the files directly, below, is an optional, experimental alternative.
Either way, the `.vmt` files still need repointing.

**The `.mdl`.** Its material folders are the last readable strings in the file.
`grep -aoE "[[:print:]]{4,}" model.mdl | tail` shows them:

```
ammo_crate_diff                       <- material names, leave these
models\props_downtown\ammo_crate\     <- the folder, relative to materials/
```

The `.mdl` finds its data by byte offsets, so the new folder can't be longer than the old one.
Pad a shorter one with null bytes, keeping the trailing backslash.
`models\glee\` is short, so this usually fits, `models\glee\ammo_crate\` is ten characters shorter here.
If it doesn't fit, pick a shorter folder name, or fall back to Crowbar.

**Every `.vmt`.** Each names its textures by path, like `$basetexture` and `$bumpmap`.
Repoint the ones you moved.
Some point at textures from the base game, or elsewhere, leave those be.

Then delete the old copies of what you moved, and load the model in game.
While they're still there, a half finished move looks fine.
A purple and black checkerboard means something is still pointing at the old folder.

### Shrinking assets yourself

What to shrink, and how far, is in DESIGN_GUIDELINES.md, "Making assets smaller".
You can resize a `.vtf` in place with Python, no VTFEdit needed.
`pip install sourcepp`, on a recent Python, 3.7 is too old.

```python
from sourcepp import vtfpp

vtf = vtfpp.VTF( path )
vtf.set_size( 1024, 1024, vtfpp.ImageConversion.ResizeFilter.NICE )
vtf.bake_to_file( path )
```

- **Uncompressed textures:** Call `vtf.set_format( vtfpp.ImageFormat.DXT1 )` before saving, or `DXT5` if it uses its alpha.
  Alpha often isn't transparency, the annabelle keeps its shininess there.
- **Normal maps:** Resize them, but leave their format alone.
- **One solid color:** 8x8 is plenty.
- **Models:** Delete the `.dx80.vtx` and `.sw.vtx` files, Garry's Mod doesn't use them.
- **Sounds:** Converting a `.wav` loses its loop points. `grep -alE "smpl|cue " sound.wav` prints the file if it might have any.

Have your contributor look at the result in game, after a restart.

---

## Slop HUD

Most of its content is folders you drop files into, no Lua per picture.
The top of each file in [lua/glee_slophud/](lua/glee_slophud/) says which folders it reads, start there.

- **Name pictures for what's in them.** `walk_it_off_tree.png`, never `meme_26.png`.
- **A folder starting with `video_` is a video.** Its frames are `frame_000.png` and up.
  The number is the tick the frame shows on, there are 10 ticks a second, and that's the most any video gets.
  A tick with no file keeps showing the last frame, so a slow video only needs the frames it has.
  `frame_000`, `frame_005`, `frame_010` is 2 pictures a second.
- **A video's sound is in the matching folder under `sound/`.** Same path, same folder name.
  Rename one and rename the other, a video with no sound beside it plays silent.
- **Callers and unwelcome pictures with sounds wait on `SoundDuration`.**
  It can't read a variable bitrate mp3, so encode those constant.
- **A video costs memory, not disk.** Each frame is its own texture, so count frames, not kilobytes.
  The ones in there are about 192 pixels tall, with 64 colors, at 2 to 5 pictures a second.
- **Workshop paths are lowercased.** A name that needs its capitals gets them back from `shared.NameFromFolder`.
- **The Workshop popup's Subscribe is fake, keep it that way.**
  Nothing there may call `steamworks`, it would subscribe a real player to real content.
- **Test commands, with `developer 1`:** `cl_huntersglee_slop_unwelcome`, `cl_huntersglee_slop_tv`, `cl_huntersglee_slop_popup workshop`, `cl_huntersglee_slop_popup download 0.8` (straight into the download, at a severity from 0 to 1), `cl_huntersglee_slop_crosser`, `cl_huntersglee_slop_strangercall`, `cl_huntersglee_slop_testcall`.
  The unwelcome and tv ones take part of a name, or nothing for a random one.

---

## Comments

Ask of every comment: does this tell the reader something the code doesn't?

Worth a line:
- An invariant a future edit could quietly break.
- The why behind something that looks wrong, for whoever might undo it.
- Meaning for a bare number.

Not worth a line:
- Narrating your diff, like "changed X to Y" or "now uses Z". It means nothing once merged.
- Restating what the next line does.

When a function does need documenting, use the block in
[sh_statuseffectbase.lua](gamemodes/hunters_glee/gamemode/modules/statuseffects/sh_statuseffectbase.lua), like on `statusEffect:Hook`.
Most functions don't need one.

---

## Words

- **Shop item descriptions are tightly focused.** Don't edit one to mention a niche part of an item unless asked.
- **Never write "survivors".** Not in code, comments, docs or PR text. Players are Souls, they are Temporarily Bodied when alive.
- **Gameplay rules you're given are the whole rule.** Raise edge cases, don't invent extra restrictions.
