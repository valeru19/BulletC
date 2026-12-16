# Extensible Architecture — Critique of Simple Prototype (Round 1)

Stance: the only legal seam for a later second weapon is `weapon.gd`, the script the spec already names. This critique does not ask for that weapon, a base class, an event bus, a resource database, a second bullet layer, an autoload, or any Stage 0 file beyond the four this proposal already lists.

## Requirements Check

The proposal's Requirements Coverage section meets the written Stage 0 majors: one `main.tscn`, nodes built in code, `config.gd` as a `class_name` of constants, the six layer bits and a mask table, guarded `InputMap.add_action`, no hand-edited input map, deferred scripts not created as stubs, and a dark arena whose headless load does not preload missing files.

These majors stay intact and must not be "simplified" away:

- Scene reload restores HP, ammo, magazine size, reload time, and cover HP because those values live on nodes `reload_current_scene()` frees. Godot replaces `current_scene` only. Autoloads are not reloaded and their `_ready` does not run again ([SceneTree](https://docs.godotengine.org/en/stable/classes/class_scenetree.html), [Singletons](https://docs.godotengine.org/en/stable/tutorials/scripting/singletons_autoload.html)). A `Config` autoload or a `static var` would keep shop upgrades after death. Rejecting both is required, not optional.
- Bullets miss their owner faction. Armor-piercing and raw shots share one `player_bullet` layer. A second layer would be a mask rewrite the moment a second gun exists, and it is not needed to test the interrupted reload.
- Stage 0 does not create `weapon.gd`. The seam is an ownership rule applied when the gun is written, not an empty file.

What the coverage table does not lock is who parents the gun, who writes the upgraded numbers, and who stamps raw versus armor-piercing. Those three choices decide whether a later second weapon edits `weapon.gd` or rewrites `player.gd`, `shop.gd`, `wave_manager.gd`, and `bullet.gd`. The proposal's own phased path says the second weapon "changes `weapon.gd`" and, in the next sentence, "this prototype does not grow a seam for it." The deferred-file table already names the seam. The rest of the design does not use it.

## Architectural Strengths

- `Config` is constants only. Magazine, reload time, upgrade levels, rounds in the magazine, and reserve ammo are listed as fields of `weapon.gd`. That is the right cluster for the hypothesis: interrupt a reload and spend reserve, or finish it and fire armor-piercing. Restart works because the weapon node dies with the scene. No `reset()`.
- Cover bonus HP is not stored on the gun. `wave_manager.gd` holds `cover_hp_bonus` for the run, and newly spawned or restored covers read `Config.COVER_HP + cover_hp_bonus`. The wave manager lives across the shop and dies on scene reload. Cover rules therefore do not have to move when the gun script changes.
- One `player_bullet` bit (16) and mask 13 (`world | enemy | cover`). Friendly fire is off in both directions. Detection in Godot 4 is one-directional: an `Area3D` reports a body only when that body's layer is in the area's mask ([Area3D](https://docs.godotengine.org/en/stable/classes/class_area3d.html)). Omitting `player` from the player-bullet mask is what keeps a later gun from hitting its owner, provided that gun still uses this mask. Rejecting a distinct armor-piercing layer and rejecting `RigidBody3D` bullets is what keeps pierce from requiring a new mask.
- Input registration skips both `add_action` and `action_add_event` when `has_action` is already true, in `main.gd`, with no input autoload. Fire is the interrupt. No second action that would later become a weapon-switch key.
- No entity scenes, no stubs, no Project Settings layer list beside the constants. Stage 0 stays four files.

## Weaknesses and Risks

### The parent of `weapon.gd` is the wave system or the scene root

The deferred-file section says `main.gd` or `wave_manager.gd` "is the parent that calls `.new()`," and the shop "receives the weapon and the wave manager by direct reference from whoever opens it." That sentence is fine for enemies and covers. It is the wrong parent for the gun.

`player.gd` is a separate script the spec already names. If the wave manager or `main.gd` parents the weapon, the player has to find "the gun" through that parent. A second weapon then edits the parent, the lookup, and the shop's single reference. Those edits are not inside `weapon.gd`. The reload-speed line in the requirements table makes the same split: the multiplier is "applied later by `weapon.gd` / `player.gd`." If `player.gd` stores reload time, or branches on the reload enum, the state machine the spec reserves for `weapon.gd` leaks into movement. A second weapon then rewrites player movement to decide which gun is reloading.

### The shop writes derived gun numbers

The shop "writes the three run upgrades onto `weapon.gd` and `wave_manager.gd`." Writing `cover_hp_bonus` on the wave manager matches that value's lifetime. Writing `reload_time` and `magazine_size` from the shop does not match the seam.

The proposal puts the formulas next to the weapon fields (`RELOAD_TIME * scale ^ level`, `MAGAZINE_SIZE + bonus * level`) but names the shop as the writer of "the upgraded copies." The shop then knows the weapon's field names, the level caps, and the formulas. A later gun with different bases — still constants in the same `config.gd`, not a second config file — changes `shop.gd`'s assignments. The interrupt path "reads the same weapon," which is right, while the purchase path treats the weapon as a bag of fields, which is a second owner of the same state.

### Shot type is "data on the shot" with no writer

"Raw versus armor-piercing is data on that shot, not a second script or a second layer." The rejection of a second layer is correct. The missing sentence is that `weapon.gd` is the only writer of that flag, at the moment it spawns the bullet, from the reload decision it owns.

If `bullet.gd` or `player.gd` infers the flag by inspecting reload state, the enum leaks out of `weapon.gd`. The next gun then adds branches in `bullet.gd`. That is how a faction mask (bit 16, mask 13) gets "fixed" by a new layer so the bullet script can tell the guns apart. The mask table would be rewritten even though the spec's layer list is closed.

## Improvement Suggestions

No new file, autoload, interface, or layer.

- `player.gd` creates one child and attaches `weapon.gd`. `main.gd` and `wave_manager.gd` do not parent the gun and do not store gun numbers. The shop's two references stay: that child, and the wave manager. The second reference is only for cover bonus.
- `weapon.gd` copies magazine size, reload time, reserve, and both levels from `Config` when it enters the tree. The shop spends reserve by calling that node and asks it to apply the reload purchase or the magazine purchase. The weapon applies the spec formulas. The shop does not assign `reload_time` or `magazine_size`.
- While reloading, the player asks that same child whether a reload is in progress and multiplies speed by `Config.RELOAD_MOVE_SPEED_MULT`. The player does not keep a copy of reload time or the enum.
- `weapon.gd` stamps armor-piercing or raw on the bullet it spawns. `bullet.gd` reads the stamp and uses the existing mask 13. It does not choose the gun. A later weapon uses `player_bullet` and the same stamp. No new bit.
- Leave `cover_hp_bonus` on `wave_manager.gd`. Do not move it onto the weapon to "keep upgrades together." Cover is not the gun. Putting it on `weapon.gd` would make a second weapon inherit cover rules.

Explicitly not suggested: a weapon base class, a registry, an autoload magazine "shared by both guns," a `static var`, a second `player_bullet` layer, or creating `weapon.gd` in Stage 0.

## Critical Issues

The field list on `weapon.gd` is the seam. The parent sentence and the shop-side writes move gun identity back out of it.

If those stay as written, the first second weapon cannot stop at `weapon.gd`. It has to change whoever calls `.new()` (main or wave manager), the shop's direct field writes and formulas, the player if movement owns any reload fact, and `bullet.gd` if it is the one that decides raw versus armor-piercing. Any of those call sites can "solve" the split by adding a layer or a global magazine. Both of those break a major constraint: the six layers are already closed, and a global magazine survives `reload_current_scene()` so the next run is no longer the interrupted-reload test.

The mask integers themselves (world 1, player 2, enemy 4, cover 8, player bullet 16, enemy bullet 32; player-bullet mask 13) do not need a rewrite and must not be opened to make the seam look cleaner.

## Overall Assessment

The Stage 0 shape is sound: four files, const `Config`, node-owned run state, one faction mask per bullet side, input guarded in `main.gd`. That is the right base for a 3–4 week test.

It is not yet true that a second weapon "changes `weapon.gd`" and nothing else. Lock the player as the only parent, the weapon as the only writer of its upgrades and of the shot stamp, and the wave manager as the only owner of cover bonus. That is the seam the proposal already named. It adds no file and no pattern the reload test does not already need, because the shop and the reload dilemma have to touch those numbers anyway.
