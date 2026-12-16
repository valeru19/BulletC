# Refinement — Extensible Architecture (extend), round 2

### Updated Architecture Overview

Stage 0 is still four project files, a `class_name` of constants, and a code-built arena. The weapon seam is still `weapon.gd` only: `player.gd` parents one child with that script. There is no autoload, no `static var`, no `Config.reset()`, no second weapon, and no weapon interface.

What changed is the constant list. `context/04-spec-numbers.md` is authoritative. Every name and value in that file is a `const` in `config.gd` when Stage 0 creates the file, including combat numbers `main.gd` does not read. Retired names from the round-2 proposal are gone, in particular `AP_BOUNCE_MAX`. The ricochet cap is `AP_MAX_RICOCHETS` and it is the only ricochet constant. Shop prices and shop upgrade magnitudes are not declared. Stage 5 adds those constants to this same file.

The five edge cases the critic already closed stay closed: input guard, pause and cursor cleared in `main._ready`, full integer layer and mask assign, empty icon path with the svg deleted, bullet masks 13 and 11.

### Revised Components and Changes

#### Stage 0 file list

| Path | Responsibility |
| --- | --- |
| `res://project.godot` | `run/main_scene` is `res://scenes/main.tscn`. No `[autoload]`. No gameplay actions under `[input]`. `application/config/icon` empty. `rendering/environment/defaults/default_environment` empty. Physics layer names in Project Settings stay blank. |
| `res://scenes/main.tscn` | One `Node3D` root with `res://scripts/main.gd` attached. No children stored in the file. Saved by the editor so the script uid matches, or written with a path-only script reference and no uid. |
| `res://scripts/main.gd` | Preloads `config.gd` by path, registers input, clears pause and mouse flags, builds the arena from code. Reads only the geometry, light, color, and camera constants. |
| `res://scripts/config.gd` | `class_name Config`, `extends Object`. Constants only. Holds every constant from `04-spec-numbers.md`, the six layer bits, the four masks, and the geometry set below. |

Folders: `res://scripts/` and `res://scenes/`. `icon.svg` and `icon.svg.import` are deleted. `default_env.tres` is not created. Nothing else is preloaded.

#### Deferred files

Create these when the stage that implements them starts. No empty stubs. No extra scenes. No `camera.gd`. No second weapon script.

- `player.gd` — hit points and movement. Creates one child and attaches `weapon.gd`. Asks that child whether a reload is in progress and multiplies `PLAYER_SPEED` by `RELOAD_MOVE_SPEED_MULT`. Does not store ammo or the reload enum.
- `weapon.gd` — the only seam. Magazine size, rounds in the magazine, reserve, reload time, fire interval, both upgrade levels, the reload-in-progress flag, and the armor-piercing or raw stamp. The enum state machine is written here later and is not designed in this debate.
- `enemy_runner.gd` — movement on the actor mask. Melee stays inside this script and reads the runner constants. No melee layer.
- `enemy_shooter.gd` — stamps enemy bullets. No ricochet. Reads the shooter constants.
- `bullet.gd` — reads the stamp and the faction, uses the bullet mask from this lock, applies the hit table. Reads `AP_DAMAGE`, `RAW_DAMAGE`, `AP_MAX_RICOCHETS`, `BULLET_SPEED`, `SHOOTER_DAMAGE`, and `ENEMY_BULLET_SPEED` from `Config`. The detector type is chosen in the weapon debate.
- `cover.gd` — one static body. Current HP only.
- `wave_manager.gd` — `cover_hp_bonus` for the run, starting at 0. Spawns from the wave constants and restores covers. On a kill, asks the weapon node to add `AMMO_PER_KILL` to that node's reserve.
- `shop.gd` — later. Spends reserve by calling the weapon node, and applies the cover purchase by calling the wave manager. Does not own a second copy of the numbers. Does not exist in Stage 0, and Stage 0 declares no price.
- `hud.gd` — end-of-run presentation. Restart from here is `reload_current_scene()`.

The seam, in one ownership sentence: `player.gd` parents one `weapon.gd`. On entering the tree that node copies `MAG_SIZE`, `START_RESERVE`, `RELOAD_TIME`, and `FIRE_INTERVAL`, with both upgrade levels at 0, and it stamps each shot armor-piercing or raw. A shop purchase, when Stage 5 exists, is a call on this node. The node spends its own reserve and writes its own fields. Scene reload frees the child. There is no weapon interface and no second script.

Stage 5 adds the reload-scale, magazine-bonus, magazine-cap, cover-bonus, and price constants to this same `config.gd` in the change that first reads them. Until then `weapon.gd` and `shop.gd` do not contain 0.8, +2, a level cap, or a price as a literal, and Stage 0 does not declare those names. The cover bonus field on the wave manager still starts at 0 so a later wave reads `COVER_HP + cover_hp_bonus` without a second store.

#### `config.gd` shape

`Config` is a global class, not a node and not an autoload. No `var`, no `static var`, no `_ready`. Scripts read `Config.NAME`. `main.gd` also preloads `res://scripts/config.gd` by path so a cold global-class cache still parses the file under `godot --headless --quit`.

Runtime upgrades do not live in this file. A `const` cannot be assigned. The starting number and the run's current number are different values. Names below are the spec's names. They are not renamed.

Spec gameplay constants, all present in Stage 0 even where the arena script does not read them:

| Constant | Value | Read by |
| --- | --- | --- |
| `PLAYER_MAX_HP` | 100 | `player.gd` |
| `PLAYER_SPEED` | 6.0 | `player.gd` |
| `RELOAD_MOVE_SPEED_MULT` | 0.5 | `player.gd`, while the weapon reports a reload |
| `MAG_SIZE` | 6 | `weapon.gd` |
| `START_RESERVE` | 12 | `weapon.gd` |
| `RELOAD_TIME` | 2.5 | `weapon.gd` |
| `FIRE_INTERVAL` | 0.25 | `weapon.gd` |
| `AP_DAMAGE` | 2 | `bullet.gd` for an armor-piercing stamp |
| `RAW_DAMAGE` | 1 | `bullet.gd` for a raw stamp |
| `AP_MAX_RICOCHETS` | 2 | `bullet.gd`. The only ricochet constant |
| `BULLET_SPEED` | 30.0 | `bullet.gd` for a player shot |
| `RUNNER_HP` | 2 | `enemy_runner.gd` |
| `RUNNER_SPEED` | 3.5 | `enemy_runner.gd` |
| `RUNNER_MELEE_DAMAGE` | 10 | `enemy_runner.gd` |
| `RUNNER_MELEE_COOLDOWN` | 1.0 | `enemy_runner.gd` |
| `SHOOTER_HP` | 2 | `enemy_shooter.gd` |
| `SHOOTER_SPEED` | 2.0 | `enemy_shooter.gd` |
| `SHOOTER_RANGE` | 12.0 | `enemy_shooter.gd` |
| `SHOOTER_FIRE_INTERVAL` | 1.5 | `enemy_shooter.gd` |
| `SHOOTER_DAMAGE` | 8 | `bullet.gd` for an enemy shot |
| `ENEMY_BULLET_SPEED` | 14.0 | `bullet.gd` for an enemy shot |
| `AMMO_PER_KILL` | 2 | Kill path calls `weapon.gd`, which adds this to its own reserve |
| `COVER_HP` | 3 | Covers, via the wave manager |
| `WAVE_COUNT` | 3 | `wave_manager.gd` |
| `WAVE_1_RUNNERS` | 6 | `wave_manager.gd` |
| `WAVE_1_SHOOTERS` | 0 | `wave_manager.gd`. Wave 1 lists runners only, so the spawner does not write a literal 0 |
| `WAVE_2_RUNNERS` | 6 | `wave_manager.gd` |
| `WAVE_2_SHOOTERS` | 2 | `wave_manager.gd` |
| `WAVE_3_RUNNERS` | 8 | `wave_manager.gd` |
| `WAVE_3_SHOOTERS` | 4 | `wave_manager.gd` |
| `SPAWN_INTERVAL` | 0.8 | `wave_manager.gd` |

`WAVE_COUNT` and the six wave-composition constants are identifiers for the spec's prose list (3 waves; wave 1 is 6 runners; wave 2 is 6 runners and 2 shooters; wave 3 is 8 runners and 4 shooters). The spec gave those counts no tokens. `SPAWN_INTERVAL` is the spec's name. No other wave names are used.

Layer and mask constants. Bit value of 1-based layer `n` is `1 << (n - 1)`.

| Constant | Value | Read by |
| --- | --- | --- |
| `LAYER_WORLD` | 1 | Bodies from Stage 0 on |
| `LAYER_PLAYER` | 2 | Later bodies |
| `LAYER_ENEMY` | 4 | Later bodies |
| `LAYER_COVER` | 8 | Later bodies |
| `LAYER_PLAYER_BULLET` | 16 | Later detectors |
| `LAYER_ENEMY_BULLET` | 32 | Later detectors |
| `MASK_NONE` | 0 | Floor, walls, cover |
| `MASK_MOVE` | `LAYER_WORLD \| LAYER_COVER` = 9 | Player and enemy |
| `MASK_PLAYER_BULLET` | `LAYER_WORLD \| LAYER_ENEMY \| LAYER_COVER` = 13 | Player-bullet detector |
| `MASK_ENEMY_BULLET` | `LAYER_WORLD \| LAYER_PLAYER \| LAYER_COVER` = 11 | Enemy-bullet detector |

Geometry, light, and color. Not in the spec. This is the one set Stage 0 reads. No further visual constants.

| Constant | Value | Read by |
| --- | --- | --- |
| `ARENA_HALF_EXTENT` | 20 | `main.gd` |
| `FLOOR_THICKNESS` | 0.5 | `main.gd` |
| `WALL_HEIGHT` | 4 | `main.gd` |
| `WALL_THICKNESS` | 1 | `main.gd` |
| `CAMERA_PITCH_DEGREES` | 60 | `main.gd`. The spec's angle above the horizontal |
| `CAMERA_DISTANCE` | 16 | `main.gd` |
| `SPAWN` | (0, 0, 0) | `main.gd`. Camera target. No marker node |
| `LIGHT_ENERGY` | 0.35 | `main.gd` |
| `AMBIENT_ENERGY` | 0.15 | `main.gd` |
| `LIGHT_ELEVATION_DEGREES` | 50 | `main.gd` |
| `LIGHT_YAW_DEGREES` | 35 | `main.gd` |
| `FLOOR_COLOR` | (0.25, 0.25, 0.27) | `main.gd` |
| `WALL_COLOR` | (0.18, 0.18, 0.20) | `main.gd` |
| `BACKGROUND_COLOR` | (0.02, 0.02, 0.03) | `main.gd` |

Not in `config.gd` at Stage 0: shop prices, reload scale, reload level cap, magazine bonus, magazine level cap, cover bonus, `AP_BOUNCE_MAX`, bullet-skin, bounce-skin, and any second ricochet name. Action-name strings are not constants. They live in the one registration function in `main.gd`.

| Starting const | Runtime state | Owner | Who writes it during a run |
| --- | --- | --- | --- |
| `MAG_SIZE`, `START_RESERVE`, `RELOAD_TIME`, `FIRE_INTERVAL` | Levels, current magazine size, current reload time, rounds in the magazine, reserve | `weapon.gd` | Copied when the node enters the tree, levels at 0. The shop calls this node. The node spends reserve and writes its own fields. The scale, bonus, cap, and price consts arrive in this file at Stage 5. |
| `PLAYER_MAX_HP`, `PLAYER_SPEED` | Current HP | `player.gd` | Damage, and a fresh copy on spawn. While the weapon reports a reload, speed is `PLAYER_SPEED * RELOAD_MOVE_SPEED_MULT`. |
| `COVER_HP` | `cover_hp_bonus`, starting at 0, and current HP of one piece | Wave manager holds the bonus. Each `cover.gd` holds current HP | The shop calls the wave manager once, in Stage 5, after that stage adds the bonus const. Spawn and the between-wave restore assign current HP from `COVER_HP + cover_hp_bonus`. The assignment is not an increment. |
| `AP_MAX_RICOCHETS`, `AP_DAMAGE`, `RAW_DAMAGE`, `BULLET_SPEED` | Ricochets used, and the AP or raw stamp | That bullet | `weapon.gd` stamps the shot. `bullet.gd` counts ricochets against `AP_MAX_RICOCHETS` and reads damage and speed from `Config`. Both die with the bullet. |
| `SHOOTER_DAMAGE`, `ENEMY_BULLET_SPEED` | Enemy shot | That bullet | `enemy_shooter.gd` spawns it. `bullet.gd` reads those two consts. No ricochet. |
| `AMMO_PER_KILL` | Added into the weapon's reserve | `weapon.gd` | The kill path calls the weapon. There is no second reserve on the wave manager. |
| Wave counts, `SPAWN_INTERVAL` | Spawn cursor for the current wave | `wave_manager.gd` | Read from `Config`. The cursor dies with the wave manager. |

Between waves the scene stays loaded, so the weapon fields and `cover_hp_bonus` persist. A destroyed cover does not take the bonus with it. The next wave's covers read the same sum.

Defeat and victory call `reload_current_scene()` and nothing else. The reload frees the player, the weapon, the wave manager, the covers, and the bullets. The new scene's `_ready` builds new owners, and each owner copies the consts again. `cover_hp_bonus` is 0 because the new wave manager starts at 0. Shop upgrades applied mid-run are gone. No `Config.reset()` exists. `paused` and `Input.mouse_mode` live outside the scene. `main._ready` sets `paused` false and the cursor visible, so a reload that began while paused comes back simulating, with a cursor the aim ray can use.

#### Collision layer bits and mask table

Godot 4 has 32 layers. A fresh `CollisionObject3D` starts at layer bit 1 and mask bit 1. Spec order uses that bit for `world`. Assign `collision_layer` and `collision_mask` to the full integer from the table on every body, including the Stage 0 floor and walls. Do not call `set_collision_layer_value` or `set_collision_mask_value`. Those take a 1-based layer index and leave every other bit set, so a player would stay on `world` as well as `player`. Passing a bit value such as 16 into the value-setter enables layer 16, not `player_bullet`.

A body that never replaces its layer is already `world`. The player-bullet mask includes `world`, so that body is reported as a wall. Own-faction exclusion does not save it. The floor still assigns layer `LAYER_WORLD` and mask `MASK_NONE` even though the default layer is already bit 1, so the call shape later stages copy is the full replace. A skipped mask on the floor leaves mask 1.

Movement is one-directional. Floor and cover use mask 0 and still stop a body whose mask includes their layer.

| Object | Layer bit | Mask | Detects or is stopped by |
| --- | --- | --- | --- |
| Floor and walls (`StaticBody3D`) | 1 `LAYER_WORLD` | 0 | Movers and shots that scan `world` |
| Player (`CharacterBody3D`, later) | 2 `LAYER_PLAYER` | 9 `MASK_MOVE` | Walls and covers. Not enemies. Not bullets |
| Enemy (`CharacterBody3D`, later) | 4 `LAYER_ENEMY` | 9 `MASK_MOVE` | Walls and covers. Not the player. Not other enemies. Not bullets |
| Cover (`StaticBody3D`, later) | 8 `LAYER_COVER` | 0 | Player, enemy, and bullets that scan `cover` |
| Player-bullet detector | 16 `LAYER_PLAYER_BULLET` | 13 `MASK_PLAYER_BULLET` | Walls, covers, enemies. Not the player. Not enemy bullets |
| Enemy-bullet detector | 32 `LAYER_ENEMY_BULLET` | 11 `MASK_ENEMY_BULLET` | Walls, covers, the player. Not enemies. Not player bullets |

Bullets are detectors, not blocking bodies. A `CharacterBody3D` or `RigidBody3D` whose mask includes `enemy` stops on the first enemy, and pierce stops being a choice the stamp can make. One `player_bullet` layer serves raw and armor-piercing. The stamp from `weapon.gd` is the difference. No seventh layer.

The detector that observes a hit is not chosen here. A ray and an `Area3D` can both use these masks. Whichever the weapon debate picks assigns `MASK_PLAYER_BULLET` or `MASK_ENEMY_BULLET` itself. A ray's default mask is every layer. An area's default mask is bit 1. Leaving either default in place ignores this table. The shooter's faction is kept out by the mask. An exclude list is not part of this lock.

Floor and walls share `world`. The floor collider occupies y ≤ 0 so actors stand on a top at y = 0. A detector that starts inside that volume will report the floor as a world hit. Separating floor from wall is not a new layer. The weapon debate chooses the remedy. This lock does not add a clearance const or a bounce-skin const.

Spec outcomes the later bullet script produces once a hit is known. Enemy hits do not spend a ricochet. `AP_MAX_RICOCHETS` is 2: a player armor-piercing shot may ricochet while ricochets used is below that const, and the next world or cover hit after that const despawns it.

| Hit | AP stamp | Raw stamp | Enemy bullet |
| --- | --- | --- | --- |
| Enemy | Damage `AP_DAMAGE`, stay alive, keep direction | Damage `RAW_DAMAGE`, despawn | Not in the mask |
| Player | Not in the mask | Not in the mask | Damage `SHOOTER_DAMAGE`, despawn |
| Cover, while ricochets used is below `AP_MAX_RICOCHETS` | Ricochet, no damage | Despawn, no damage | Damage `SHOOTER_DAMAGE`, despawn |
| World, while ricochets used is below `AP_MAX_RICOCHETS` | Ricochet, no damage | Despawn | Despawn, no ricochet |
| World or cover after `AP_MAX_RICOCHETS` ricochets | Despawn, no damage | Already gone | Already gone |

Runners melee inside `enemy_runner.gd` using `RUNNER_MELEE_DAMAGE` and `RUNNER_MELEE_COOLDOWN`. That adds no layer and does not add `player` or `enemy` to `MASK_MOVE`. Bullet versus bullet is not in either bullet mask. Aim is a mathematical intersect with the floor plane at player height. It is not a physics query and it is not a row in this table.

#### How `main.gd` builds the arena

`_ready` order: set `paused` false and the cursor visible, then register input, then build nodes. The preload is already resolved. The root `process_mode` stays the engine default, Inherit. `main.tscn` contributes only the root. Constructors are `Node3D`, `StaticBody3D`, `CollisionShape3D`, `MeshInstance3D`, `DirectionalLight3D`, `WorldEnvironment`, and `Camera3D`.

- Root `Node3D`. No pause handler. No child container for process mode.
- Floor: `StaticBody3D`, layer bit 1, mask 0, both assigned as the full integer. Child `CollisionShape3D` with a `BoxShape3D` whose top is y = 0 and whose thickness runs downward. Child `MeshInstance3D` with a `BoxMesh` and a `StandardMaterial3D` (albedo `FLOOR_COLOR`, no texture). The mesh is centered on its instance, so the instance origin is half `FLOOR_THICKNESS` below y = 0 and the visual top matches the collider.
- Four walls: the same body, shape, and mesh stack. Layer bit 1, mask 0. Height `WALL_HEIGHT`, thickness `WALL_THICKNESS`, rising from y = 0. Length is the floor side (`2 * ARENA_HALF_EXTENT`) plus `WALL_THICKNESS`, so each end passes the corner and meets the perpendicular wall. Inner face on the floor edge. Albedo `WALL_COLOR`.
- `DirectionalLight3D`, energy `LIGHT_ENERGY`, shadows off. Aimed by `look_at` toward the spawn from `LIGHT_ELEVATION_DEGREES` and `LIGHT_YAW_DEGREES`. Those consts are not assigned to a positive `rotation.x`.
- `WorldEnvironment` with an `Environment` built in code. Background `BACKGROUND_COLOR`. Ambient energy `AMBIENT_ENERGY`. No sky resource. `default_environment` stays empty, so startup does not load `default_env.tres`.
- `Camera3D`, `current` true. Elevation is `CAMERA_PITCH_DEGREES` above the horizontal through `SPAWN`: height is `CAMERA_DISTANCE * sin(pitch)`, back offset along +Z is `CAMERA_DISTANCE * cos(pitch)`. Then `look_at(SPAWN)`. No yaw. Not parented to a player. Stage 0 has no player. Stage 1 moves this same camera in translation only. No `camera.gd`.

No capsule, enemy, cover, HUD, weapon, or spawn-marker node. Later stages add their nodes as further children of this root, in code, in the stage that needs them.

#### Where input is registered

Registration lives in `main.gd` `_ready`, after the pause and mouse flags. It does not live in `config.gd`, in `project.godot`, or in an autoload.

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

On that same first-registration path, remove the overlapping built-in bindings by walking `action_get_events` and erasing the event object already stored on the action: physical W from `ui_up`, A from `ui_left`, S from `ui_down`, D from `ui_right`, and Escape from `ui_cancel`. Leave the `ui_*` actions in place, and leave arrow keys, Enter, and joypad events on them. `project.godot` is not edited. If the stored event is already absent, skip that erase. Later reloads skip this path because the gameplay actions already exist, and `InputMap` kept the erasures.

The `pause` action is registered now and is not read in Stage 0. The node that later toggles `get_tree().paused` uses `PROCESS_MODE_ALWAYS` and is not an ancestor of the player, the enemies, the bullets, or the arena. That node is not created in Stage 0, and it is not the root. Pause has no menu.

### Addressed Issues

#### Simple Prototype — drop the unread combat column and `AP_BOUNCE_MAX`

Accepted in part. The rule that Stage 0 must not invent a number the written spec does not state is right, and it now cuts the other way.

Accepted:

- `AP_BOUNCE_MAX` is dropped. It is not a spec name. The only ricochet constant is `AP_MAX_RICOCHETS` = 2.
- Shop prices are not declared. No price, cost, or shop-cost constant exists in Stage 0.
- Shop upgrade magnitudes are not declared. The round-2 proposal's `RELOAD_TIME_MULT_PER_LEVEL`, `RELOAD_LEVEL_MAX`, `MAGAZINE_BONUS`, `MAGAZINE_LEVEL_MAX`, and `COVER_HP_BONUS` are removed. `04-spec-numbers.md` says those magnitudes are not in the list and that Stage 5 adds them to this same file. The ownership stays: the weapon node writes gun fields, the wave manager holds `cover_hp_bonus` from 0, and the shop calls those nodes. The coefficients are not inlined in a logic script and are not given either naming set in Stage 0.
- No bullet-skin and no bounce-skin constant.

Rejected:

- Dropping `PLAYER_MAX_HP`, `PLAYER_SPEED`, `RELOAD_MOVE_SPEED_MULT`, magazine, reserve, `RELOAD_TIME`, `COVER_HP`, `AP_DAMAGE`, and `RAW_DAMAGE` because `main.gd` does not read them. `04-spec-numbers.md` states those names and values and says they belong in `config.gd` when Stage 0 creates that file. Leaving them out would make the first gameplay script inline a second set, which is the failure this lock exists to prevent.
- Leaving `RELOAD_MOVE_SPEED_MULT` without a value. The spec value is 0.5. The old provisional 0.6 is withdrawn.
- Keeping the old identifiers `PLAYER_HP`, `MOVE_SPEED`, `MAGAZINE_SIZE`, and `RESERVE_AMMO`. The spec names are `PLAYER_MAX_HP`, `PLAYER_SPEED`, `MAG_SIZE`, and `START_RESERVE`. Values that changed with the rename: speed coefficient 0.5, reserve 12, reload time 2.5.
- Deferring the ricochet cap until `bullet.gd` exists. The spec names `AP_MAX_RICOCHETS` now and forbids a renamed stand-in.
- Adopting a shorter column that omits `FIRE_INTERVAL`, `BULLET_SPEED`, the runner constants, the shooter constants, `AMMO_PER_KILL`, `SPAWN_INTERVAL`, and the wave composition. Those are in the authoritative list. Wave composition is stored under the identifiers in the table above because the spec stated the counts in prose.

The structure Simple called essential is unchanged: four files, const class, upgrades on the weapon node and the wave manager, spec-order bits, masks 9 / 13 / 11, full integer assign, bullets as detectors, detector type deferred, box floor, input guard, path preload, `_ready` clears `paused` and the cursor, no autoload, no `reset()`, no Arena, no Stage 0 pause toggle, no second-weapon type.

#### Edge-Case Critic — five checks closed; prefer Simple's smaller column and Simple's coefficient names

Accepted:

- The five behaviors stay as already specified. No reload harness, no second scene, no seventh layer, no unused bit 1, no autoload. `godot --headless --quit` remains the acceptance command. It does not render and it does not prove a second `_ready`. The window launch is what checks the camera and the lighting.
- Input guard, pause and cursor clear, full bitmask replace including the floor mask, deleted icon with an empty icon setting, and masks 13 and 11 are unchanged. The critic's description of those mechanisms matches this refinement.

Rejected:

- Defaulting the Stage 0 column to Simple's smaller set. That default was for a spec that did not state the combat magnitudes. `04-spec-numbers.md` now states them and requires them in `config.gd` at Stage 0. Headless quit still executes none of that column. The column is there so later scripts read `Config.NAME` instead of a literal. That is the major requirement "every gameplay number lives in `config.gd`".
- Defaulting coefficient identifiers to `RELOAD_TIME_PER_LEVEL_SCALE`, `RELOAD_TIME_MAX_LEVEL`, and `MAGAZINE_MAX_LEVEL`. Those names are not in `04-spec-numbers.md`. Stage 0 adopts neither Simple's names nor this proposal's old names, because the upgrade magnitudes themselves are deferred to Stage 5. Inventing either set now would lock a name the Stage 5 debate is told to add.

The extra combat column is not what makes the five checks pass. It is what makes the number requirement pass under the new spec. Both can be true: the checks stay closed, and the constants stay in the file.

### Remaining Open Questions

Nothing in the Stage 0 lock is disputed.

The combat-column disagreement is closed by `04-spec-numbers.md`, not left as a tie for the smaller column. The simpler option that matches the written spec is the full named list, in this one file, with shop prices and upgrade magnitudes absent until Stage 5.

The detector type, shooter exclude list, once-per-body handling, and any clearance number stay deferred to the weapon debate. That debate may add a const to this same file if the detector it picks needs a number. It may not add a layer, a second config file, a literal in `bullet.gd`, a skin const, or a second ricochet name. `AP_MAX_RICOCHETS` is already the ricochet cap.

Shop coefficient values are not an open architecture question. Where they will live is decided: this `config.gd`, read by `weapon.gd` and `wave_manager.gd`, written onto those nodes, cleared by `reload_current_scene()`. The numbers themselves wait for Stage 5 because the spec says so.

### Final Architectural Summary

Four files. `Config` is a const class, preloaded by path from `main.gd`. Every constant in `04-spec-numbers.md` is in that class under the spec name and value, plus six layer bits, four masks, and one geometry set. Shop prices and upgrade magnitudes are absent. `AP_BOUNCE_MAX` is absent. `AP_MAX_RICOCHETS` is the only ricochet constant.

Run mutations sit on the weapon node and on `cover_hp_bonus` in the wave manager. Both die on `reload_current_scene()`. `main._ready` clears `paused` and the mouse mode. Layers are 1, 2, 4, 8, 16, 32 in spec order. Masks are 0, 9, 13, and 11, assigned as full integers. The arena is one box floor and four walls under the root, a dim directional light, a code-built environment, and a camera 60° above the spawn. Input is registered in `main.gd` with a guard that skips both `add_action` and `action_add_event` when the action exists, and the first registration erases the overlapping template keys. The only weapon seam is `weapon.gd`.

### Rejected alternatives

- **Autoload `Config`, or `static var` on the class, holding magazine, reload time, reserve, or cover bonus.** Both survive `reload_current_scene()`. Autoload `_ready` does not run again.
- **Autoload that only holds consts.** `class_name` already exposes them. A process-lifetime slot is a place a later `var` would hide.
- **`Config.reset()` beside the scene reload.** The spec's restart is the reload.
- **Writing shop results into `config.gd`, or letting the shop assign weapon fields.** Consts are the starting numbers. The weapon writes its own fields.
- **Shop price constants, or Stage 0 constants for the −20% scale, the reload cap, the magazine +2, the magazine cap, or the cover +1.** `04-spec-numbers.md` excludes them. Stage 5 adds them to this file. Inlining those numbers in `weapon.gd` or `shop.gd` is the same mistake.
- **Keeping `AP_BOUNCE_MAX`, or any ricochet const besides `AP_MAX_RICOCHETS`.** The spec names one ricochet constant.
- **Renaming spec tokens** (`PLAYER_HP`, `MOVE_SPEED`, `MAGAZINE_SIZE`, `RESERVE_AMMO`, `RELOAD_TIME_PER_LEVEL_SCALE`, `RELOAD_TIME_MAX_LEVEL`, `MAGAZINE_MAX_LEVEL`, or a valueless `RELOAD_MOVE_SPEED_MULT`). Spec names and values are used as written. Upgrade names are not chosen in Stage 0.
- **Omitting a spec constant because Stage 0's arena does not read it.** The file is created in Stage 0, and the spec says the constants exist then.
- **A second reserve on the wave manager for `AMMO_PER_KILL`.** The weapon owns reserve. The kill path calls that node.
- **Storing the cover bonus on each living cover, or on the weapon.** A later wave's bodies would copy the bare const. Cover does not move onto the gun.
- **Action-name consts in `config.gd`.** The seven action strings have one writer, the registration function.
- **Gameplay actions edited into `project.godot`.** Forbidden. The same names would then collide with `add_action`.
- **`add_action` with no guard.** Errors on the second `_ready`.
- **A guard that skips `add_action` and still calls `action_add_event`.** A non-equal event appends. One press fires twice.
- **Reusing one `InputEvent` across bindings.** Mutating the stored object overwrites the binding.
- **Registering pause as `ui_cancel`.** That name already exists. A fresh process fails `add_action`.
- **Leaving physical WASD and Escape on the built-in `ui_*` actions.** One key then runs UI focus and gameplay together.
- **An input autoload.** The guard in `main.gd` is enough.
- **`PROCESS_MODE_ALWAYS` on the root, an Arena container, or a pause toggle in Stage 0.** Always on an ancestor keeps the fight simulating. Stage 0 acceptance does not pause.
- **Capturing the mouse.** The aim ray and the shop need a visible cursor. `main._ready` sets that mode because the mode survives reload.
- **Per-entity `.tscn` files, or children saved inside `main.tscn`.** One minimal main scene. Code builds the nodes.
- **Keeping `icon.svg` referenced, or leaving the file on disk after clearing the setting.** The setting is empty and the file is deleted.
- **A referenced `default_env.tres`.** The environment is built in code.
- **Empty Stage 0 stubs, including an empty `weapon.gd`.** The headless scene must not depend on them.
- **A weapon base class, event bus, resource database, weapon registry, weapon interface, or a second weapon script.** Out of scope. The seam is `weapon.gd` only.
- **Reload logic or gun numbers inside `player.gd`.** The spec's weapon file would then be unused.
- **Bit 1 left unused, or a seventh layer for a second gun or for armor-piercing.** Spec order starts at `world`. Both shot types share mask 13.
- **`set_collision_layer_value` on a fresh body.** Bit 1 stays on. With `world` on bit 1 the body is world plus the added bit.
- **Player and enemy masks that scan each other.** `MASK_MOVE` is world and cover only.
- **Blocking bullet bodies.** Pierce would no longer be the stamp.
- **Locking `intersect_ray` or `Area3D`, a shooter exclude list, a once-per-body registry, a clearance const, or a bounce-skin const.** The masks are stated without them.
- **A `PlaneMesh` floor, or a floor parented under an Arena node.** The visible floor is the same `BoxMesh` as the collider, shifted so its top is y = 0, parented to the root.
- **Walls the length of the floor only.** The corner gap is `WALL_THICKNESS`. Length adds that thickness.
- **Positive `rotation.x` of 60 degrees, or a camera placed below the spawn.** The window shows the clear color or the underside of the floor.
- **Choosing `NavigationAgent3D` versus sliding here.** Both need bodies that scan world and cover. No navigation region in Stage 0.
- **A reload harness or a second scene to prove the five closed edge cases.** Headless quit plus one window launch is the acceptance.

### Requirements Coverage

| Major requirement | Where this refinement meets it |
| --- | --- |
| Lock the scene and script layout before gameplay code. One minimal `main.tscn`. Nodes built in code | Stage 0 file list and the arena tree. No entity scenes, no stubs |
| Every gameplay number and every layer bit lives in `config.gd`. Shop changes to reload time, magazine size, and cover HP do not survive a scene reload | Every constant from `04-spec-numbers.md` is in the const class. Run copies live on the weapon and the wave manager. No autoload residue. No shop price const |
| Bits for `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`, in that order. Bullets miss their owner faction. AP pierces enemies and bounces off walls and cover without damaging cover, at most twice. Raw shots vanish on walls and cover. Enemy shots damage the player and cover | Bits 1, 2, 4, 8, 16, 32. Masks 9, 13, and 11. Hit table uses `AP_MAX_RICOCHETS`. Non-blocking detector. Detector type deferred |
| Arena from code: floor, four walls, directional light, weak environment, camera about 60° above the spawn | Arena section. One geometry set. Closed corners |
| `InputMap.add_action` in code. A second `_ready` must not fail or double a binding. Do not hand-edit the input map | Input section, including the runtime erase of template key events |
| A place for `weapon.gd` and a later enum, without designing that machine or a second-weapon interface | Deferred file and the one-child ownership sentence. Seam is `weapon.gd` only |
| Stage 0 acceptance, including `godot --headless --quit` with no parse or missing-resource errors | Preload, deleted icon, empty icon setting, empty default environment, editor-saved scene |
| Scene reload fully restarts the run, including flags that survive the reload | Owners die with the scene. `main._ready` clears `paused` and the mouse mode |
| Do not add the second weapon, menus, audio, saves, shop prices, or a weapon framework | Seam paragraph, constant tables, rejected alternatives |
| Typed GDScript, Godot 4, primitives only | Arena materials. No C#, no imported meshes |
| Use the authoritative spec names and values. Do not rename them. Do not keep `AP_BOUNCE_MAX` | Gameplay constant table. `AP_MAX_RICOCHETS` only |

#### Assumptions

- Shop upgrades apply between waves without a scene reload, once Stage 5 exists. Only defeat and victory reload the scene. Stage 0 does not declare the upgrade magnitudes or the prices.
- The cover purchase remains a single run total on the wave manager, starting at 0. The +1 constant is added to this file in Stage 5, not in Stage 0.
- Enemy bullets despawn on walls and do not ricochet. Their damage is `SHOOTER_DAMAGE`.
- `WAVE_1_SHOOTERS` is 0 because wave 1 lists runners only.
- The weapon debate may add a detector const to `config.gd`. It may not add a layer, a second config file, a ricochet alias, or a literal in `bullet.gd`.
- Mouse aim does not need an `InputMap` action, and it needs a visible cursor.

#### Confirmation

All major requirements above are addressed inside the Stage 0 file list, the const-only `Config` that includes every `04-spec-numbers.md` constant, node-owned upgrades, the six layer bits in spec order, the mask table, the code-built arena, and the guarded input registration. Shop prices are absent. There is no second weapon. The only weapon seam is `weapon.gd`. No issue is marked disputed.
