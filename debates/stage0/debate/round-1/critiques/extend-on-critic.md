# Extensible Architecture — Critique of Edge-Case Critic (Round 1)

Stance: the only legal seam for a later second weapon is `weapon.gd`. This critique does not ask for that weapon, a test harness, a weapon interface, an event bus, a resource database, a second bullet layer, or an autoload. The critic's failure list (duplicate actions, autoload residue, own-faction hits, pierce versus solid bodies, headless false passes) is the right list. The baseline then puts the gun's data on three different owners, so the seam it names is not the seam it builds.

## Requirements Check

The Requirements Coverage table hits the Stage 0 majors that this baseline is for: one scene, code-built arena, `class_name Config` of constants, no autoload, `preload` of `config.gd` so a missing class cache cannot hide a parse error, six named layers, bullets as areas, `has_action` before `add_action`, no `ui_cancel` re-registration, `camera.current`, and no stubs.

These majors are met and must not be weakened:

- Defeat and victory are `reload_current_scene()` with no `reset()`. Autoload and `static var` state survive that call because only `current_scene` is replaced, and autoload `_ready` does not run again. Keeping upgrades off `Config` is mandatory. A shared autoload magazine would also be one magazine for every future weapon, so it fails both the restart rule and the seam.
- Own-faction hits are prevented on the scanner's mask. Godot 4 areas detect a body only when the body's layer is in the area's mask ([Area3D](https://docs.godotengine.org/en/stable/classes/class_area3d.html)). Player-bullet mask 26 omits `player`. Enemy-bullet mask 22 omits `enemy`. That is the contract a second gun must reuse, not replace.
- `weapon.gd` is not designed here and is not created in Stage 0. Empty stubs stay rejected.

Inadequately covered, against the same spec the table cites:

- The shop spends reserve ammo to change reload time and magazine size. Those three numbers are one gun's run state. The baseline puts reload time and magazine size on the weapon and "player HP and ammo" on the player. The shop is then described as writing "the weapon node and the live cover nodes," with no writer for the reserve it spends. The interrupted-reload decision (spend reserve now, or finish the reload) does not have its data in the one script reserved for that decision.
- Cover bonus HP is a run-scoped mutation of a config number, like magazine size, and intact covers are restored between waves. The baseline stores the bonus only as `max_hp` on covers that already exist at purchase time, and it forbids any later reader. Covers spawned for a later wave have no legal source for +1. The next stage will invent a store. If that store is the weapon or an autoload, either the seam or the restart rule breaks.
- "Leave a place for `weapon.gd`" is satisfied as a filename. It is not satisfied as data ownership. The later enum cannot live in one script if reserve lives on the player and the shot response is chosen in `bullet.gd`.

## Architectural Strengths

- Process-lifetime state is refused with the right evidence. Node fields die on scene reload. Between waves the scene stays, so a purchase can last the run without a global. Cached autoload pointers to scene nodes are called out as dangling. That constraint is what keeps a second weapon from "sharing" stats through `Config`.
- Faction masks, not weapon masks. `player_bullet` is bit 32, mask `enemy | cover | world` (26). Raw and armor-piercing share it so pierce stays a response, not a missing mask. A solid bullet body is rejected because it would stop on the first enemy. Cover stays a `StaticBody3D` with mask 0 so actors still walk into it. Bullets do not scan bullets. Aim is the floor plane, not a physics ray on the default all-layer mask. None of that needs a new row when another player gun appears, as long as that gun keeps bit 32 and mask 26.
- `MASK_ACTOR_MOVE` is `world | cover` only. Runners melee with a separate area whose mask is `player` and whose layer is empty. That area is not a seventh named layer and it is not a weapon channel. Movement blocking stays walls and cover, which is what the spec requires.
- Input is one function on `main._ready`. Pause is a new action, not `ui_cancel`. `main` is `PROCESS_MODE_ALWAYS` so a later Esc toggle is still reachable while the tree is paused. Stage 0 does not pause. No second fire binding.
- Headless limits are stated honestly. `godot --headless --quit` does not prove darkness, `camera.current`, or the reload guard. The baseline does not answer that with a test framework.

## Weaknesses and Risks

### Gun economy is split across `player.gd` and `weapon.gd`

"Reload time and magazine size live on the weapon node." "Player HP and ammo live on the player node." Restart still works: the player node is freed with the scene, so ammo does not leak. Ownership does not work.

The hypothesis is one decision inside one gun: finish the reload, or interrupt it and consume reserve. Magazine contents, magazine size, reload time, and reserve are that decision's state. With reserve on the player, `weapon.gd` must reach into `player.gd` to spend a round, and the shop must write a third node the baseline never names. A second weapon then rewrites `player.gd` (whose reserve, which magazine) and `shop.gd` (which node it spends). The file the baseline calls "the only later seam" does not own the spend.

Player HP on `player.gd` is fine. It is not a gun number. Reserve is.

### Cover bonus has the instance's lifetime, not the run's

"Cover HP lives on each cover node, copied from the cover const (plus the bonus already written onto that cover when it was purchased). Restoring intact covers between waves writes that node's own max back. It does not read a surviving global."

That is correct for a cover that already exists and is only healed. It is not correct for a cover `wave_manager.gd` spawns on a later wave, after the shop has already sold +1. The wave gap does not reload the scene, so intact covers keep their max. New covers are not those nodes. They are created from the const unless some scene-owned field still says +1.

The baseline also says a later stage must not invent "a hidden global" to reach this. The forbidden fix is an autoload or a `static var`, and that ban is right: either would survive death and the next run would not be the starting cover HP. The missing fix is not a global. `wave_manager.gd` already lives for the run, already spawns and restores covers, and already dies on `reload_current_scene()`. The bonus belongs there, and each cover copies it at spawn or restore.

If that field is never named, the shop's only durable gun node is the weapon. The bonus will land on `weapon.gd` because that is who the shop already writes. A second weapon then carries cover HP, and cover changes rewrite the gun.

### `bullet.gd` chooses the gun, and layer 1 looks like a free slot

"Armor-piercing and raw rounds share `player_bullet` and mask 26. … `bullet.gd` (later) chooses the response." The shared mask is right. The chooser is wrong. The response table is faction behavior (pierce enemy, bounce off world and cover, no cover damage, raw despawn). Which row a shot uses is the weapon's reload outcome. If `bullet.gd` decides, a different gun adds branches there. The usual shortcut is a new layer so the bullet script can tell the guns apart.

Layer index 1 is left unused so a forgotten body falls through the floor instead of counting as world. That is a good loud failure for Stage 0 bodies. It is also an unnamed bit. Nothing in the baseline says gameplay code must never assign it. A later weapon can take "unused default" as its bullet layer, and the mask matrix gains a row. The six names in the spec are a closed set. The unused bit is a trap for the engine default, not capacity for a second gun.

The melee area does not cause this. Its empty layer keeps it out of mask 26. Leave it. Do not fold it into the bullet masks to "simplify," and do not give it a named layer.

## Improvement Suggestions

No new file, autoload, interface, layer, or test runner.

- `player.gd` creates one child with `weapon.gd`. That node owns reserve, rounds in the magazine, magazine size, reload time, both upgrade levels, and the reload-in-progress fact. The player owns HP only. Movement asks the child whether a reload is in progress and multiplies by the reload speed const once that const exists in `config.gd`. The player does not store ammo.
- The shop calls that one child for the reload purchase and the magazine purchase. The weapon spends its own reserve and applies the spec coefficients from `Config` (×0.8, max 2; magazine +2, max 1). The shop does not assign those fields and does not write ammo on the player.
- `wave_manager.gd` holds the run's cover bonus, starting at 0. The shop adds the +1 there, once. Spawning a cover and restoring an intact cover set that cover's max from `Config` cover HP plus this field. The weapon is not told about cover. Do not add a `Config` var or a `static var` to remember the bonus: both outlive the scene.
- `weapon.gd` stamps armor-piercing or raw when it spawns the shot. `bullet.gd` reads the stamp, uses mask 26, and does not inspect reload state. Enemy shots stay mask 22, stamped by `enemy_shooter.gd`. Layer 1 stays unused and is not a named gameplay const. A later player weapon uses bit 32 and mask 26. No new bit, including the unused one.
- Keep `PROCESS_MODE_ALWAYS`, the `config.gd` preload, physical WASD, and the single `pause` action. They do not affect the seam. Do not add a weapon-switch action.

Explicitly not suggested: a weapon base class, a bus, a registry, an autoload run state, a second armor-piercing layer, moving cover bonus onto the weapon, or a Stage 0 stub of `weapon.gd`.

## Critical Issues

Two ownership errors will force edits outside `weapon.gd` as soon as the reload dilemma or the shop is implemented, before any second weapon exists.

First, reserve on the player splits the interrupt transaction. The enum reserved for `weapon.gd` cannot spend ammo without `player.gd`. Pulling reserve back later is a rewrite of upgrade state. Leaving it on the player means the second weapon rewrites the player and the shop, which is the outcome this seam exists to avoid.

Second, cover +1 stored only on covers alive at purchase time cannot feed the next wave's new covers. The stage that spawns those covers will add a store. The two nearby places to put it are the weapon (wrong owner, couples the gun to cover) and an autoload or `static var` (wrong lifetime: `reload_current_scene()` will not clear it, so the next run keeps the bonus and the interrupted-reload test is a different game). Name `wave_manager.gd` now so neither mistake is the path of least resistance.

The mask numbers (world 2, player 4, enemy 8, cover 16, player bullet 32, enemy bullet 64; actor mask 18; player-bullet mask 26; enemy-bullet mask 22) are not the defect. Replacing them with a per-weapon layer would be.

## Overall Assessment

The baseline is the right restart and collision contract: const `Config`, scene-owned mutations, full bitmask replace, areas for bullets, one player-bullet mask for both shot types, headless treated as a load check. Those choices should stand.

The gun does not have one owner. Ammo is on the player, purchases are written from the shop, shot policy is chosen in `bullet.gd`, and the cover bonus has no run-scoped home inside the scene. Correcting that is four ownership sentences on scripts the spec already names. It does not add a framework, and it does not open the layer table.
