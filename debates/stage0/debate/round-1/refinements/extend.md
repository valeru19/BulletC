# Refinement — Extensible Architecture (extend), round 1

### Updated Architecture Overview

The Stage 0 lock stays four source files, a `class_name` of constants, and run state on the nodes `reload_current_scene()` frees. The second-weapon replacement contract is gone. The only seam is the script the spec already names: `weapon.gd`, created later as one child of the player, holding this run's magazine, reserve, and reload time.

Critiques that exposed a broken restart, an invisible arena, or a magic number are now part of the lock. The cover bonus lives on `wave_manager.gd` for the whole run. Layer bit 1 is unused, so a body left on the engine default is not a wall. The camera sits above the spawn at 60° and aims at it. Restart clears pause and the mouse mode. `main.gd` preloads `config.gd`, and `project.godot` does not load `icon.svg`.

### Revised Components and Changes

- **Seam.** One sentence of ownership replaces the replacement protocol, the method list, the enum field, and the upgrade-level schema. `player.gd` does not own gun numbers. No base class, registry, or second script.
- **Cover bonus.** `cover_hp_bonus` starts at 0 on `wave_manager.gd`. The shop adds `COVER_HP_BONUS` there. Restore and every new cover use `COVER_HP + cover_hp_bonus`. Per-cover state is current HP only.
- **Constants.** Spec-given coefficients, restart bases, Stage 0 colors, light aim, `BULLET_CLEARANCE`, and `BOUNCE_SKIN` are `const` in `config.gd` now. Values the spec does not number are marked provisional. There is still no `var` and no autoload.
- **Masks.** Bit 1 is never assigned and never scanned. `world` starts at bit 2. Actor movement is `world | cover` for both factions. Bullet masks still see the opposing faction, cover, and world. Mask integers are those ORs, not a second unrelated pair of literals.
- **Shots.** The detector is a nearest-hit query that returns a normal, with the table mask and the shooter excluded. After two bounces the next wall or cover despawns the shot and does not damage cover. One damage application per body per shot.
- **Arena.** Camera elevation plus `look_at`. Floor mesh shifted so its top is y = 0. Each wall is longer by `WALL_THICKNESS` so the corners are solid.
- **Input and restart.** `has_action` skips both `add_action` and `action_add_event`. Each binding is its own event object. The first registration removes physical WASD and Escape from the built-in `ui_*` actions. Restart sets `paused` false and the cursor visible before reload, and `main._ready` sets both again.
- **Headless.** Preload `config.gd` by path. Clear the icon setting. Leave `default_environment` empty. Let the editor save `main.tscn`.

### Addressed Issues

#### From Simple Prototype

| Critique | Verdict | Why |
| --- | --- | --- |
| The replacement protocol designs a second weapon the prototype does not have. | Accepted | Out of scope, and the decision rule rejects a pattern the interrupted-reload test does not need. The protocol is deleted. |
| Fire / reload / interrupt, the enum field, and upgrade-level counters design the state machine early. | Accepted | The problem allows a place for `weapon.gd` and forbids designing the machine. Those names are gone. |
| Shop coefficients and the wave count should wait until a reader exists. | Rejected | "Every gameplay number lives in `config.gd`" and "no magic numbers in logic" are major requirements. The spec already fixes −20% (max 2), magazine +2 (one level), cover +1, bounce cap 2, and 3 waves. A const with no Stage 0 reader is still one file. Adding it later, inside `weapon.gd`, is the leak. |
| Later-stage spawn order does not belong in `main.gd`. | Accepted | Stage 0 builds the arena. Later nodes are further children, created in the stage that needs them. |
| Skipping `action_add_event` guards a double-fire the engine already refuses. Use a fresh event object instead. | Partly accepted | A fresh `InputEvent` per binding is required, so one object is not mutated and added again. Calling `action_add_event` again on reload is still refused: equality is tested before device id 0 is normalized, so a non-matching event still appends. The `has_action` path skips both calls. |
| Player mask 13 and enemy mask 11 pick body-blocking and melee early, and they disagree with each other. | Accepted | Walls and covers are the spec's movement blockers. Both actors use the same move mask. Melee stays inside `enemy_runner.gd` at Stage 3 and adds no layer. |
| `main.gd` should preload `config.gd` so headless quit parses it. | Accepted | A cold global-class cache can quit without reading that file. One preload of a file that already exists closes the acceptance hole. No autoload. |
| Cut the seam down to the deferred filename. | Partly accepted | The replacement story is cut. The seam that stays is the spec's file: one child, this run's magazine, reserve, and reload time, freed by the scene reload. That ownership is what makes restart restore ammo without an autoload. |

#### From Edge-Case Critic

| Critique | Verdict | Why |
| --- | --- | --- |
| Cover +1 stored only on living covers disappears between waves when covers are destroyed or respawned. | Accepted | The bonus is one run-wide modifier. It lives on `wave_manager.gd`. Scene reload frees that node, so defeat and victory restore base HP without an autoload. |
| Restart bases and `RELOAD_MOVE_SPEED_MULT` are names only, so the first logic script will inline them. Stage 0 colors and light aim are also unnamed. | Accepted | Those consts exist in this lock. Provisional numbers are labeled. Later stages change the value in `config.gd` only. |
| "Below the horizon" and a positive X rotation point the camera under the floor or at the sky. Headless quit still passes. | Accepted | The const 60 is elevation above the horizontal. Position is height `distance * sin(pitch)` and back offset `distance * cos(pitch)`, then `look_at` the spawn. The const is not written to `rotation.x`. |
| A centered floor `BoxMesh` sticks above y = 0. Walls the length of the floor leave an open corner of `WALL_THICKNESS`. | Accepted | The mesh origin is shifted down by half the thickness. Each wall's length is the floor side plus `WALL_THICKNESS`. |
| `paused` and `Input.mouse_mode` survive `reload_current_scene()`. A pausable node cannot hear the second Esc. WASD and Escape are still `ui_*` bindings. | Accepted | Restart clears both flags before reload, and `main._ready` sets them again. The cursor stays visible because aim is a ray through the cursor. The node that later handles pause uses `PROCESS_MODE_ALWAYS` in that same change. Stage 0 does not add that handler. Physical WASD and Escape are removed from the built-in actions on first registration. |
| Bit 1 is the engine default. A body that never sets its layer is `world`, so bullets bounce off or die on their owner. A ray's default mask is every layer. | Accepted | Bit 1 is unused and is in no mask. Every body overwrites layer and mask with the full integer. The shot query assigns the table mask and excludes the shooter's RID. Excluding the owner is not a substitute for either rule. |
| `Area3D.body_entered` has no normal, so leaving area-versus-ray open makes bounce unimplemented. After the second bounce a fall-through can damage cover. Overlap can damage every frame. A query that starts on the surface spends both bounces on one panel. | Accepted | Locked now: nearest hit plus a normal, table mask, shooter excluded, one damage application per body per shot, `BOUNCE_SKIN` off the surface, and the impact after `AP_BOUNCE_MAX` despawns with no cover damage. `Area3D` signals are not the bounce path. |
| Keeping `icon.svg` still fails `godot --headless --quit` when the import cache is cold. A hand-written uid on `main.tscn` fails the same check. | Accepted | `application/config/icon` is empty. `default_environment` is empty. The editor saves the one scene so the uid matches `main.gd`. |
| The mask table of 13 and 11 should stay. | Rejected for actors, kept in meaning for bullets | Actor-versus-actor blocking is the AI choice this debate was told not to make. Bullet masks still detect the other faction, cover, and world. The integers 13 and 11 belonged to bit 1 as `world`; they are not reused after the shift. The new integers are the named ORs below. |

### Remaining Open Questions

- **Provisional balance and visual numbers** (HP, speeds, magazine, reserve, reload seconds, damages, colors, energies, arena size). The names and the file are locked. The spec does not give these values. Default: the provisional column in the const table. Change them only in `config.gd`.
- **NavigationAgent3D versus sliding.** Deferred to Stage 3. The mask does not depend on it.
- **Weapon enum states.** Not designed. They will be written inside `weapon.gd`.
- **Pause behavior.** No pause menu and no Stage 0 handler. The process-mode rule and the restart flags are locked for the change that reads the `pause` action.

Nothing else is left open. Where the two critiques disagreed, the option closer to the written spec is the one in the lock: constants exist before logic scripts, actor masks do not invent melee, and the shot query can actually bounce.

### Final Architectural Summary

#### Stage 0 file list

These paths exist for Stage 0. Nothing else is preloaded except `config.gd` from `main.gd`.

| Path | Responsibility |
| --- | --- |
| `res://project.godot` | `run/main_scene` is `res://scenes/main.tscn`. No `[autoload]`. No gameplay actions under `[input]`. `application/config/icon` empty. `default_environment` empty. Physics layer names in Project Settings stay blank; `config.gd` is the only map. |
| `res://scenes/main.tscn` | One `Node3D` root with `res://scripts/main.gd` attached. No children stored in the file. Saved by the editor so the script uid matches. |
| `res://scripts/main.gd` | Preloads `config.gd`, registers input, clears pause and mouse flags, builds the arena from code. |
| `res://scripts/config.gd` | `class_name Config`, `extends Object`. Constants only. |
| `res://scripts/`, `res://scenes/` | The two folders the spec names. |

`icon.svg` is not referenced. A template copy may sit on disk unused. No other asset.

#### Deferred files

Create these when the stage that implements them starts. No empty stubs. No extra scenes. No second weapon script.

- `player.gd`
- `weapon.gd`
- `enemy_runner.gd`
- `enemy_shooter.gd`
- `bullet.gd`
- `cover.gd`
- `wave_manager.gd`
- `shop.gd`
- `hud.gd`

The seam: when the shooting stage starts, `player.gd` creates one child in code and attaches `weapon.gd`. That node copies this run's magazine size, reserve, and reload time from `Config` when it enters the tree, and it stamps each bullet it spawns as armor-piercing or raw. The player script does not hold those numbers and does not contain the reload state machine. The shop, when it exists, writes the weapon's current magazine size and reload time. Scene reload frees the child. There is no base class and no registry.

#### `config.gd` shape

`Config` is a global class, not a node and not an autoload. No `project.godot` autoload entry, no `_ready`, no `var`, no `static var`. Scripts read `Config.NAME`. `main.gd` also preloads `res://scripts/config.gd` by path so a cold `.godot` cache still parses the file under `godot --headless --quit`.

Runtime upgrades do not live in this file. Shop code cannot assign over a `const`. The starting number and the run's current number are different values.

| Constant | Value | Status | Read by |
| --- | --- | --- | --- |
| `ARENA_HALF_EXTENT` | 20 | Provisional visual | `main.gd` |
| `FLOOR_THICKNESS` | 0.5 | Provisional visual | `main.gd` |
| `WALL_HEIGHT` | 4 | Provisional visual | `main.gd` |
| `WALL_THICKNESS` | 1 | Provisional visual | `main.gd` |
| `CAMERA_PITCH_DEGREES` | 60 | Spec. Elevation above the horizontal | `main.gd` |
| `CAMERA_DISTANCE` | 16 | Provisional visual | `main.gd` |
| `SPAWN` | (0, 0, 0) | Camera target. No marker node | `main.gd` |
| `LIGHT_ENERGY` | 0.35 | Provisional. Weak key light | `main.gd` |
| `AMBIENT_ENERGY` | 0.15 | Provisional. Dark, not a black frame | `main.gd` |
| `LIGHT_ELEVATION_DEGREES` | 50 | Provisional. Aims the light via `look_at` | `main.gd` |
| `LIGHT_YAW_DEGREES` | 35 | Provisional | `main.gd` |
| `FLOOR_COLOR` | (0.25, 0.25, 0.27) | Provisional dark gray | `main.gd` |
| `WALL_COLOR` | (0.18, 0.18, 0.20) | Provisional | `main.gd` |
| `BACKGROUND_COLOR` | (0.02, 0.02, 0.03) | Provisional near-black | `main.gd` |
| `LAYER_UNUSED` | 1 | Locked. Never assigned, never in a mask | Nobody |
| `LAYER_WORLD` | 2 | Locked | Bodies from Stage 0 on |
| `LAYER_PLAYER` | 4 | Locked | Later bodies |
| `LAYER_ENEMY` | 8 | Locked | Later bodies |
| `LAYER_COVER` | 16 | Locked | Later bodies |
| `LAYER_PLAYER_BULLET` | 32 | Locked | Later detectors |
| `LAYER_ENEMY_BULLET` | 64 | Locked | Later detectors |
| `MASK_NONE` | 0 | Locked | Floor, walls, cover |
| `MASK_MOVE` | `LAYER_WORLD \| LAYER_COVER` = 18 | Locked | Player and enemy |
| `MASK_PLAYER_BULLET` | `LAYER_WORLD \| LAYER_ENEMY \| LAYER_COVER` = 26 | Locked | Player-bullet query |
| `MASK_ENEMY_BULLET` | `LAYER_WORLD \| LAYER_PLAYER \| LAYER_COVER` = 22 | Locked | Enemy-bullet query |
| `PLAYER_HP` | 100 | Provisional | `player.gd` |
| `MOVE_SPEED` | 6 | Provisional | `player.gd` |
| `RELOAD_MOVE_SPEED_MULT` | 0.6 | Provisional. The spec names the multiplier | `player.gd` |
| `MAGAZINE_SIZE` | 6 | Provisional | `weapon.gd` |
| `MAGAZINE_BONUS` | 2 | Spec | Shop, when it writes the weapon |
| `MAGAZINE_LEVEL_MAX` | 1 | Spec | Shop |
| `RESERVE_AMMO` | 24 | Provisional | `weapon.gd` |
| `RELOAD_TIME` | 1.5 | Provisional seconds | `weapon.gd` |
| `RELOAD_TIME_MULT_PER_LEVEL` | 0.8 | Spec (−20%) | Shop |
| `RELOAD_LEVEL_MAX` | 2 | Spec | Shop |
| `COVER_HP` | 3 | Provisional | Covers, via the wave manager |
| `COVER_HP_BONUS` | 1 | Spec | Shop, once onto the wave manager |
| `AP_BOUNCE_MAX` | 2 | Spec | `bullet.gd` |
| `AP_DAMAGE` | 2 | Provisional | `bullet.gd` |
| `RAW_DAMAGE` | 1 | Provisional | `bullet.gd` |
| `WAVE_COUNT` | 3 | Spec | `wave_manager.gd` |
| `BULLET_CLEARANCE` | 0.5 | Provisional. Above y = 0, below `WALL_HEIGHT` | `bullet.gd` |
| `BOUNCE_SKIN` | 0.05 | Provisional. Next query starts off the surface | `bullet.gd` |

Bit value of layer `n` (1-based) is `1 << (n - 1)`. The mask columns are those bit constants ORed. The decimal is that OR, written out so Stage 0 does not invent a second integer.

| Starting const | Runtime state | Owner | Who writes it during a run |
| --- | --- | --- | --- |
| Magazine size, reload time, reserve | Current magazine size, current reload time, reserve | `weapon.gd` | Copied from consts when the node enters the tree. Shop writes the current magazine size and reload time between waves. |
| Player HP, move speed | Current HP | `player.gd` | Damage, and a fresh copy on spawn. While the weapon reports a reload, speed is multiplied by `RELOAD_MOVE_SPEED_MULT`. |
| Cover HP, cover bonus +1 | `cover_hp_bonus`, starting at 0 | `wave_manager.gd` | Shop adds `COVER_HP_BONUS` to this field. It does not write the upgrade onto whichever covers happen to be alive. |
| That sum | Current HP of one piece | Each `cover.gd` | Spawn and the between-wave restore of intact covers set current HP from `COVER_HP + cover_hp_bonus`. Current HP is the only per-piece state. |
| AP bounce cap | Bounces used, and the AP or raw stamp | That bullet | `weapon.gd` stamps the shot. `bullet.gd` counts bounces. Both die with the bullet. |

Between waves the scene stays loaded, so the weapon fields and `cover_hp_bonus` persist. A destroyed cover does not take the bonus with it. The next wave's covers read the same sum.

How a scene reload resets them: the restart path sets `paused` false and `Input.mouse_mode` visible, then calls `reload_current_scene()`. That call replaces `current_scene` only. This design has no autoload gameplay state and no `static var`, so nothing survives on the root viewport. The reload frees the player, the weapon, the wave manager, the covers, and the bullets. The new scene's `_ready` builds new owners, and each owner copies the consts again. `cover_hp_bonus` is 0 because the new wave manager starts at 0. Shop upgrades applied mid-run are gone. No `Config.reset()` exists.

`main._ready` also sets `paused` false and the cursor visible, because `_ready` still runs on a tree that was reloaded while paused. A restart that forgot the prefix cannot leave the new arena frozen or the cursor captured.

#### Collision layer bits and mask table

Godot 4 has 32 layers. A fresh `CollisionObject3D` starts at layer bit 1 and mask bit 1. Bit 1 is `LAYER_UNUSED`. It is never a gameplay layer. Assign the full integer from the table on every body, including the Stage 0 floor and walls. Do not call `set_collision_layer_value` to turn a layer on: that leaves bit 1 set.

A forgotten assignment then sits on an unscanned bit. Bullets do not treat that body as a wall. The shot query still has to set its own mask, because a ray's default mask is every layer and an area's default mask is bit 1.

Movement is one-directional. Floor and cover use mask 0 and still stop a body whose mask includes their layer.

| Object | Layer bit | Mask | Detects or is stopped by |
| --- | --- | --- | --- |
| Floor and walls (`StaticBody3D`) | 2 | 0 | Movers and shots that scan `world` |
| Player (`CharacterBody3D`, later) | 4 | 18 (`world`, `cover`) | Walls and covers. Not enemies. Not bullets |
| Enemy (`CharacterBody3D`, later) | 8 | 18 (`world`, `cover`) | Walls and covers. Not the player. Not other enemies. Not bullets |
| Cover (`StaticBody3D`, later) | 16 | 0 | Player, enemy, and bullets that scan `cover` |
| Player-bullet detector | 32 | 26 (`world`, `enemy`, `cover`) | Walls, covers, enemies. Not the player. Not enemy bullets |
| Enemy-bullet detector | 64 | 22 (`world`, `player`, `cover`) | Walls, covers, the player. Not enemies. Not player bullets |

Bullets are detectors, not blocking bodies. One `player_bullet` layer serves both shot types. Armor-piercing versus raw is the stamp from `weapon.gd`, which is the reload dilemma for this gun.

The query, written later inside `bullet.gd`, returns the nearest hit and a surface normal. It sets the mask from the table and excludes the shooter's RID. `Area3D.body_entered` is not the bounce path: that signal has no normal. The segment stays at or above `BULLET_CLEARANCE`, so a shared `world` floor is not the first hit. The next query starts `BOUNCE_SKIN` off the surface along the new direction. Each body takes damage at most once from a given shot.

| Hit | AP stamp | Raw stamp | Enemy bullet |
| --- | --- | --- | --- |
| Enemy | Damage once, stay alive | Damage once, despawn | Not in the mask |
| Player | Not in the mask | Not in the mask | Damage once, despawn |
| Cover, while bounces used is below `AP_BOUNCE_MAX` | Bounce, no damage | Despawn, no damage | Damage once, despawn |
| World, while bounces used is below `AP_BOUNCE_MAX` | Bounce, no damage | Despawn | Despawn, no bounce |
| World or cover after `AP_BOUNCE_MAX` bounces | Despawn, no damage | Already gone | Already gone |

Enemy bullets never bounce. Runners melee inside `enemy_runner.gd`. That adds no layer. Floor and walls share `world`. The floor collider occupies y ≤ 0. Later actor shapes and shot segments stay above y = 0, so they meet walls and not the floor.

#### How `main.gd` builds the arena

`_ready` order: set `paused` false and the cursor visible, preload already resolved, register input, then build nodes. `main.tscn` contributes only the root. Constructors are `Node3D`, `StaticBody3D`, `CollisionShape3D`, `MeshInstance3D`, `DirectionalLight3D`, `WorldEnvironment`, and `Camera3D`.

- Root `Node3D`.
- Floor: `StaticBody3D`, layer bit 2, mask 0. Child `CollisionShape3D` with a `BoxShape3D` whose top is y = 0 and whose thickness runs downward. Child `MeshInstance3D` with a `BoxMesh` and a `StandardMaterial3D` (albedo `FLOOR_COLOR`, no texture). The mesh is centered on its instance, so the instance origin is half `FLOOR_THICKNESS` below y = 0 and the visual top matches the collider.
- Four walls: the same body, shape, and mesh stack. Layer bit 2, mask 0. Height `WALL_HEIGHT`, thickness `WALL_THICKNESS`. Length is the floor side (`2 * ARENA_HALF_EXTENT`) plus `WALL_THICKNESS`, so each end passes the corner and meets the perpendicular wall. Inner face on the floor edge. Albedo `WALL_COLOR`.
- `DirectionalLight3D`, energy `LIGHT_ENERGY`, shadows off. Aimed by `look_at` toward the spawn from the elevation and yaw consts. Those consts are not assigned to a positive `rotation.x`.
- `WorldEnvironment` with an `Environment` built in code. Background `BACKGROUND_COLOR`. Ambient energy `AMBIENT_ENERGY`. No sky resource. The project setting `default_environment` stays empty, so startup does not load `default_env.tres`.
- `Camera3D`, `current` true. Elevation is `CAMERA_PITCH_DEGREES` above the horizontal through `SPAWN`: height is `CAMERA_DISTANCE * sin(pitch)`, back offset along +Z is `CAMERA_DISTANCE * cos(pitch)`. Then `look_at(SPAWN)`. No yaw. Not parented to a player. Stage 0 has no player.

No capsule, enemy, cover, HUD, weapon, or spawn-marker node. Later stages add their nodes as further children of this root, in code, in the stage that needs them.

#### Where input is registered

Registration lives at the start of `main.gd` `_ready`, after the pause and mouse flags. It does not live in `config.gd`, in `project.godot`, or in an autoload.

| Action | Event |
| --- | --- |
| `move_forward` | Physical key W |
| `move_back` | Physical key S |
| `move_left` | Physical key A |
| `move_right` | Physical key D |
| `fire` | Left mouse button |
| `reload` | Physical key R |
| `pause` | Physical key Escape |

Mouse aim is not an action. It is a ray from the camera through the visible cursor onto the plane at player height, added with the player. The cursor is not captured. WASD stays world-relative because the camera never yaws.

`InputMap` survives `reload_current_scene()`, and `_ready` runs again. `add_action` errors when the name exists. On the first process launch none of these names exist.

Guard, per action: if `has_action` is already true, skip `add_action` and skip `action_add_event`. If it is false, `add_action`, then `action_add_event` with a new event object used for that binding only.

On that same first-registration path, remove the overlapping built-in bindings by erasing the event object already stored on the action: physical W from `ui_up`, A from `ui_left`, S from `ui_down`, D from `ui_right`, and Escape from `ui_cancel`. Leave the `ui_*` actions in place, and leave arrow keys on them. Do not build a fresh event and hope it compares equal; device id is normalized after the equality test. If the stored event is already absent, skip that erase. Later reloads skip this path because the gameplay actions already exist, and `InputMap` kept the erasures.

Pause behavior is not implemented in Stage 0. The action is registered now so pause has one call site. The change that handles it sets that node's process mode to `PROCESS_MODE_ALWAYS` in the same change. No pause menu.

#### Data flow

Stage 0: `main.gd` reads the visual and layer consts, guards input, and builds the static arena.

Later, still one scene: the player reads move consts and applies the reload multiplier while the weapon reports a reload. The weapon copies its consts into its own fields and stamps AP or raw. `bullet.gd` applies the response table. `enemy_shooter.gd` stamps enemy bullets. The shop, between waves and without a scene reload, writes the weapon fields and adds `COVER_HP_BONUS` on the wave manager. Restore and spawn read `COVER_HP + cover_hp_bonus`. Defeat or victory clears pause and the mouse mode, then reloads the scene. The new `_ready` builds fresh owners from consts.

No event bus. References to the weapon and the wave manager die with the scene.

#### Rejected alternatives

- **Autoload `Config`, or `static var` on the class, holding magazine, reload time, or cover bonus.** Both survive `reload_current_scene()`. Autoload `_ready` does not run again, so a reset placed there never sees defeat or victory.
- **Autoload that only holds consts.** `class_name` already exposes them. The autoload is a process-lifetime slot a later `var` would hide, plus a `project.godot` entry Stage 0 does not need.
- **`Config.reset()` beside the scene reload.** The spec's restart is the reload. A second mechanism is one the reload does not call.
- **Writing shop results back into `config.gd`.** Consts are the starting numbers.
- **Deferring spec-given numbers until the first logic script.** That script inlines them. The consts are in this lock instead.
- **Storing the cover bonus on each living cover.** A dead set of covers, or a new wave's bodies, never saw the purchase. Restore from the base const wipes the +1.
- **Gameplay actions edited into `project.godot`.** Forbidden. The same names would then collide with `add_action`.
- **`add_action` with no guard.** Errors on the second `_ready`.
- **A guard that skips `add_action` and still calls `action_add_event`.** A non-equal event appends. One press fires twice.
- **Reusing one `InputEvent` across bindings or across reloads.** Mutating the stored object overwrites the binding.
- **Registering the pause action as `ui_cancel`.** That name already exists. A fresh process fails `add_action`, and headless quit reports it.
- **Leaving physical WASD and Escape on the built-in `ui_*` actions.** One key then runs UI focus and gameplay together.
- **An input autoload whose `_ready` runs once.** It avoids the guard by adding a singleton. The guard in `main.gd` is enough.
- **Capturing the mouse, or reloading without forcing the cursor visible.** The aim ray needs a cursor. A captured mode survives the reload and pins the next shot to screen center.
- **Reloading while `paused` is still true, with no clear in `_ready`.** The new arena builds and then does not process.
- **A `PROCESS_MODE_ALWAYS` node in Stage 0.** Pause is not implemented yet. The mode is set in the change that handles Esc, not as an empty stub now.
- **Per-entity `.tscn` files, or children saved inside `main.tscn`.** One minimal main scene. Code builds the nodes. A hand-written uid is rejected with them; the editor saves this one file.
- **Keeping `icon.svg` on `application/config/icon`.** Headless quit does not wait for the import cache. The setting is empty.
- **A referenced `default_env.tres`.** A leftover path loads at scene start. The environment is built in code.
- **Empty Stage 0 stubs, including an empty `weapon.gd`.** The headless scene must not depend on them.
- **A weapon base class, event bus, resource database, weapon registry, or a second weapon script.** Out of scope. The seam is `weapon.gd` only.
- **Reload logic or gun numbers inside `player.gd`.** The spec's weapon file is then unused, and a scene reload is no longer obviously the thing that drops the magazine.
- **`world` on bit 1.** That bit is the engine default. A missed assignment becomes a wall, and AP bounces off the owner.
- **A separate AP layer, a separate floor layer, or bullet-versus-bullet.** The named layer list is closed. The floor is `world` plus the y ≤ 0 shape rule and `BULLET_CLEARANCE`.
- **Blocking bullet bodies.** A body whose mask includes `enemy` stops on the first enemy, so pierce is no longer a script choice.
- **`Area3D.body_entered` as the bounce implementation.** No collision normal.
- **Positive `rotation.x = 60` or a camera placed below the spawn.** The window shows the clear color, or the underside of the floor. Headless quit does not catch it.
- **Choosing `NavigationAgent3D` versus sliding, or enemy-versus-enemy blocking, here.** The move mask does not need either. Both actors scan world and cover only.

#### Non-functional notes

One player, one arena, three waves, one machine. Stage 0 builds a handful of primitive meshes and five static bodies. Headless quit loads `main.gd` and the preloaded `config.gd`, no deferred scripts, and no icon. Shadows are off.

Acceptance is a windowed launch that shows the dark arena from about 60° above the spawn, plus `godot --headless --quit` with no parse errors and no missing resources. The window check is what catches a black frame, a camera under the floor, and a camera aimed at the sky. The headless check is what catches a parse error in `config.gd`, a dangling icon, a dangling environment, and a stale scene uid.

### Requirements Coverage

| Major requirement | Where this refinement meets it |
| --- | --- |
| Lock the scene and script layout. One minimal `main.tscn`. Nodes built in code | Stage 0 file list and the arena tree. No entity scenes, no stubs |
| Every gameplay number and every layer bit lives in `config.gd`. Shop changes to reload time, magazine size, and cover HP do not survive a scene reload. Starting numbers come back | Const class, owner table, cover bonus on the wave manager, reload paragraph. No autoload residue |
| Bits for `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`. Bullets miss their owner faction. AP pierces enemies and bounces off walls and cover without damaging cover, at most twice. Raw shots vanish on walls and cover. Enemy shots damage the player and cover | Bit table, mask table, response table including the post-cap row, query rules, floor shape, `BULLET_CLEARANCE` |
| Arena from code: floor, four walls, directional light, weak environment, camera about 60° above the spawn | Arena section. Elevation and `look_at`. Closed corners. Named colors |
| `InputMap.add_action` in code. A second `_ready` must not fail or double a binding | Input section |
| A place for `weapon.gd` and a later enum, without designing that machine | Deferred file and the one-child ownership sentence |
| Stage 0 acceptance, including headless quit with no parse or missing-resource errors | Preload, empty icon, empty default environment, editor-saved scene |
| Do not add the second weapon, menus, audio, saves, or a weapon framework | Seam paragraph and rejected alternatives |
| Typed GDScript, Godot 4, primitives only | Arena materials. No C#, no imported meshes |
| Simplest lock that still restarts a run and keeps gun numbers off the player | Four files. Extensibility is which node owns the magazine and which node owns the cover bonus |

#### Assumptions

- Shop upgrades apply between waves without a scene reload. Only defeat and victory reload the scene.
- The cover purchase is the spec's single +1, stored as a run total, not a per-cover write.
- Enemy bullets despawn on walls and do not bounce.
- Combat and visual numbers marked provisional are not spec. Their names are.
- A purchase counter inside `weapon.gd`, if Stage 5 needs one to enforce the spec caps, is an ordinary field of that node. This lock does not name shop methods.
- Mouse aim does not need an `InputMap` action, and it needs a visible cursor.

#### Confirmation

All major requirements above are addressed inside the Stage 0 file list, the const-only `Config`, node-owned upgrades including the run-wide cover bonus, the six layer bits with bit 1 left unused, the mask and response tables, the code-built arena, and the guarded input registration. No out-of-scope feature is added. The only weapon seam is `weapon.gd`.
