# Proposal — Extensible Architecture (extend), round 2

### Architecture Overview

Stage 0 is four project files, a `class_name` of constants, and a code-built arena. Run numbers that the shop changes live on the nodes `reload_current_scene()` frees: gun numbers on the one child that will carry `weapon.gd`, cover bonus on `wave_manager.gd`. There is no autoload, no `static var`, and no `Config.reset()`.

The only weapon seam is that script. `player.gd` creates one child and attaches `weapon.gd`. That node owns this run's magazine, reserve, reload time, and upgrade levels, and it stamps each shot armor-piercing or raw. No base class, no registry, no second script, no weapon interface.

This round keeps that shape and closes the round-1 splits. Layers follow the spec list from bit 1: `world` 1, `player` 2, `enemy` 4, `cover` 8, `player_bullet` 16, `enemy_bullet` 32. Movement masks scan `world` and `cover` only. Bullet masks are locked now; the ray-versus-`Area3D` detector is deferred. Stage 0 does not pause and does not add a process-mode node. `main._ready` clears `paused` and the mouse mode, because both survive a scene reload. The template icon is deleted and the icon setting is empty. `main.gd` preloads `config.gd` by path.

### Key Components and Responsibilities

#### Stage 0 file list

| Path | Responsibility |
| --- | --- |
| `res://project.godot` | `run/main_scene` is `res://scenes/main.tscn`. No `[autoload]`. No gameplay actions under `[input]`. `application/config/icon` empty. `rendering/environment/defaults/default_environment` empty. Physics layer names in Project Settings stay blank. |
| `res://scenes/main.tscn` | One `Node3D` root with `res://scripts/main.gd` attached. No children stored in the file. Saved by the editor so the script uid matches, or written with a path-only script reference and no uid. |
| `res://scripts/main.gd` | Preloads `config.gd` by path, registers input, clears pause and mouse flags, builds the arena from code. |
| `res://scripts/config.gd` | `class_name Config`, `extends Object`. Constants only. |

Folders: `res://scripts/` and `res://scenes/`. `icon.svg` and `icon.svg.import` are deleted. `default_env.tres` is not created. Nothing else is preloaded.

#### Deferred files

Create these when the stage that implements them starts. No empty stubs. No extra scenes. No `camera.gd`. No second weapon script.

- `player.gd` — hit points and movement. Creates one child and attaches `weapon.gd`. Asks that child whether a reload is in progress and multiplies speed by `RELOAD_MOVE_SPEED_MULT`. Does not store ammo or the reload enum.
- `weapon.gd` — the only seam. Magazine size, rounds in the magazine, reserve, reload time, both upgrade levels, the reload-in-progress flag, and the armor-piercing or raw stamp. The enum state machine is written here later and is not designed in this debate.
- `enemy_runner.gd` — movement on the actor mask. Melee stays inside this script. No melee layer.
- `enemy_shooter.gd` — stamps enemy bullets. No ricochet.
- `bullet.gd` — reads the stamp, uses the bullet mask from this lock, applies the spec hit outcomes. The detector type is chosen in the weapon debate.
- `cover.gd` — one static body. Current HP only.
- `wave_manager.gd` — `cover_hp_bonus` for the run, starting at 0. Spawns and restores covers.
- `shop.gd` — spends reserve by calling the weapon node, and applies the cover purchase by calling the wave manager. Does not own a second copy of the numbers.
- `hud.gd` — end-of-run presentation. Restart from here is `reload_current_scene()`.

The seam, in one ownership sentence: `player.gd` parents one `weapon.gd`. On entering the tree that node copies `MAGAZINE_SIZE`, `RESERVE_AMMO`, and `RELOAD_TIME`, with both levels at 0. A reload purchase sets reload time to `RELOAD_TIME` times `RELOAD_TIME_MULT_PER_LEVEL` raised to the level, using power, so level 0 is the base, level 1 is 0.8, and level 2 is 0.64. A magazine purchase sets magazine size to `MAGAZINE_SIZE + MAGAZINE_BONUS * magazine_level`, capped by `MAGAZINE_LEVEL_MAX`. The shop calls those two purchases on this node. The weapon writes its own fields and spends its own reserve. Scene reload frees the child. There is no weapon interface.

#### `config.gd` shape

`Config` is a global class, not a node and not an autoload. No `var`, no `static var`, no `_ready`. Scripts read `Config.NAME`. `main.gd` also preloads `res://scripts/config.gd` by path so a cold global-class cache still parses the file under `godot --headless --quit`.

Runtime upgrades do not live in this file. A `const` cannot be assigned. The starting number and the run's current number are different values.

Spec names stay as written. `RELOAD_MOVE_SPEED_MULT` is the spec's name for the reload speed coefficient. Layer consts use the spec words `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`. They are not renamed.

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
| `LAYER_WORLD` | 1 | Spec order, layer 1 | Bodies from Stage 0 on |
| `LAYER_PLAYER` | 2 | Spec order, layer 2 | Later bodies |
| `LAYER_ENEMY` | 4 | Spec order, layer 3 | Later bodies |
| `LAYER_COVER` | 8 | Spec order, layer 4 | Later bodies |
| `LAYER_PLAYER_BULLET` | 16 | Spec order, layer 5 | Later detectors |
| `LAYER_ENEMY_BULLET` | 32 | Spec order, layer 6 | Later detectors |
| `MASK_NONE` | 0 | Locked | Floor, walls, cover |
| `MASK_MOVE` | `LAYER_WORLD \| LAYER_COVER` = 9 | Locked | Player and enemy |
| `MASK_PLAYER_BULLET` | `LAYER_WORLD \| LAYER_ENEMY \| LAYER_COVER` = 13 | Locked | Player-bullet detector |
| `MASK_ENEMY_BULLET` | `LAYER_WORLD \| LAYER_PLAYER \| LAYER_COVER` = 11 | Locked | Enemy-bullet detector |
| `PLAYER_HP` | 100 | Provisional | `player.gd` |
| `MOVE_SPEED` | 6 | Provisional | `player.gd` |
| `RELOAD_MOVE_SPEED_MULT` | 0.6 | Name is spec. Value is provisional | `player.gd` |
| `MAGAZINE_SIZE` | 6 | Provisional | `weapon.gd` |
| `MAGAZINE_BONUS` | 2 | Spec | `weapon.gd` |
| `MAGAZINE_LEVEL_MAX` | 1 | Spec | `weapon.gd` |
| `RESERVE_AMMO` | 24 | Provisional | `weapon.gd` |
| `RELOAD_TIME` | 1.5 | Provisional seconds | `weapon.gd` |
| `RELOAD_TIME_MULT_PER_LEVEL` | 0.8 | Spec (−20%) | `weapon.gd` |
| `RELOAD_LEVEL_MAX` | 2 | Spec | `weapon.gd` |
| `COVER_HP` | 3 | Provisional | Covers, via the wave manager |
| `COVER_HP_BONUS` | 1 | Spec | Wave manager, once |
| `AP_BOUNCE_MAX` | 2 | Spec. Two bounces, then the next wall or cover ends the shot | `bullet.gd` |
| `AP_DAMAGE` | 2 | Provisional | `bullet.gd` |
| `RAW_DAMAGE` | 1 | Provisional | `bullet.gd` |
| `WAVE_COUNT` | 3 | Spec | `wave_manager.gd` |

Bit value of 1-based layer `n` is `1 << (n - 1)`. That puts the spec list on layers 1 through 6. Mask consts are those layer consts combined. The decimal is the value of that expression. It is not a second, unrelated literal. Action-name strings are not consts. They live in the one registration function in `main.gd`.

| Starting const | Runtime state | Owner | Who writes it during a run |
| --- | --- | --- | --- |
| Magazine size, reload time, reserve, both level caps | Levels, current magazine size, current reload time, rounds in the magazine, reserve | `weapon.gd` | Copied when the node enters the tree, levels at 0. The shop calls this node. The node spends reserve and writes its own fields from the consts. |
| Player HP, move speed | Current HP | `player.gd` | Damage, and a fresh copy on spawn. While the weapon reports a reload, speed is multiplied by `RELOAD_MOVE_SPEED_MULT`. |
| Cover HP, cover bonus +1 | `cover_hp_bonus`, starting at 0 | `wave_manager.gd` | The shop calls this node once. The field becomes `COVER_HP_BONUS`. It does not live on the weapon. |
| That sum | Current HP of one piece | Each `cover.gd` | Spawn and the between-wave restore of intact covers assign current HP from `COVER_HP + cover_hp_bonus`. The assignment is not an increment. Current HP is the only per-piece state. |
| AP bounce cap | Bounces used, and the AP or raw stamp | That bullet | `weapon.gd` stamps the shot. `bullet.gd` counts bounces. Both die with the bullet. |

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

Spec outcomes the later bullet script produces once a hit is known. Enemy hits do not spend a bounce.

| Hit | AP stamp | Raw stamp | Enemy bullet |
| --- | --- | --- | --- |
| Enemy | Damage, stay alive, keep direction | Damage, despawn | Not in the mask |
| Player | Not in the mask | Not in the mask | Damage, despawn |
| Cover, while bounces used is below `AP_BOUNCE_MAX` | Bounce, no damage | Despawn, no damage | Damage, despawn |
| World, while bounces used is below `AP_BOUNCE_MAX` | Bounce, no damage | Despawn | Despawn, no bounce |
| World or cover after `AP_BOUNCE_MAX` bounces | Despawn, no damage | Already gone | Already gone |

Runners melee inside `enemy_runner.gd`. That adds no layer and does not add `player` or `enemy` to `MASK_MOVE`. Bullet versus bullet is not in either bullet mask. Aim is a mathematical intersect with the floor plane at player height. It is not a physics query and it is not a row in this table.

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

### Data Flow and Interactions

Stage 0: `main.gd` reads the visual and layer consts, guards input, clears pause and the mouse mode, and builds the static arena. No other script runs.

Later, still one scene. The player reads move consts and applies `RELOAD_MOVE_SPEED_MULT` while the weapon reports a reload. The weapon copies its consts into its own fields and stamps AP or raw. The shop, between waves and without a scene reload, calls the weapon for a reload purchase or a magazine purchase, and calls the wave manager for the cover bonus. `bullet.gd` applies the response table using the mask from this lock. `enemy_shooter.gd` stamps enemy bullets. Restore and spawn read `COVER_HP + cover_hp_bonus`. Defeat or victory calls `reload_current_scene()`. The new `_ready` clears pause and the mouse mode and builds fresh owners from consts.

No event bus. References to the weapon and the wave manager die with the scene. The shop does not write gun fields, and the weapon is not told about cover.

### Architectural Patterns and Rationale

- **Const class, scene-owned run state.** `reload_current_scene()` frees the current scene and does not free an autoload. Shop mutations live on the weapon node and the wave manager, which are in that scene. Starting numbers stay `const` because the next run copies them again. A `reset()` beside the reload would be a second mechanism the reload can skip.
- **One script seam.** The spec already names `weapon.gd`. Gun formulas, the stamp, and the later enum stay in that file. A weapon interface would be a second type for a second gun this prototype does not have.
- **Full bitmask replace.** Spec order puts `world` on the engine default bit. The replace is what keeps a player off that bit. The layer list is closed at six names.
- **Code-built nodes under one root.** The spec allows one minimal `main.tscn`. Entity scenes and a process-mode container are extra files or extra nodes Stage 0 acceptance does not instantiate.
- **Masks now, detector later.** The faction rule is which bits are in the mask. Ray versus `Area3D` does not change those bits, so Stage 0 can ship without choosing it.

### Non-Functional Considerations

#### Scalability and Performance

One player, one arena, three waves, one machine. Stage 0 builds a handful of primitive meshes and five static bodies. Shadows are off. The design does not add a process, a server, or a pooling scheme. The solo schedule is the limit that matters: four source files, and no framework to maintain before the interrupted-reload test exists.

#### Security

The prototype is a local process. It has no network session, no accounts, and no save file. Run state that must not leak into the next attempt is kept off autoloads and off `static var`, so a scene reload is the whole restart. There is no credential store to protect.

#### Maintainability and Evolvability

A second weapon, when it exists outside this prototype, replaces or siblings the one `weapon.gd` child and reuses `LAYER_PLAYER_BULLET` and `MASK_PLAYER_BULLET`. It does not get a new layer, a base class, or a registry. Shop coefficients and layer bits already have one file, so a later balance change edits `config.gd` and not the call sites. The deferred detector reads the same mask consts, so the weapon debate cannot invent a second numbering.

#### Operational Concerns

Acceptance is a windowed launch that shows the dark arena from about 60° above the spawn, plus `godot --headless --quit` with no parse errors and no missing resources. Headless loads `main.gd` and the preloaded `config.gd`. It fails a dangling icon path, a dangling environment path, a parse error, and `add_action` of a built-in name on first boot. It does not render, so the window check is what catches a black frame, a camera under the floor, and a camera aimed at the sky. No test harness, no `--import`, no CI job. The icon file is deleted and the setting is empty, so a cold import cache has nothing to miss.

#### Regulatory/Compliance (if applicable)

Not applicable. Single-player prototype, no accounts, no persisted personal data.

### Key Challenges and Trade-offs

Putting `world` on bit 1 means a forgotten layer assign is a silent wall hit, not a fall through the floor. The unused-bit sentinel is dropped because the spec list starts at `world`, and a hole plus a replace rule was two mechanisms for one mistake. The replace rule is the guard Stage 0's floor already demonstrates.

`paused` and the mouse mode survive the reload the spec uses as a full restart. Clearing them in `main._ready` uses the script Stage 0 already runs. An Arena node with `PROCESS_MODE_ALWAYS` on the root would add a node and would keep Inherit children simulating during the pause the spec asks for later.

Deferring the detector leaves bounce geometry to the weapon debate. The masks and the spec outcomes are enough for Stage 0, because Stage 0 spawns no bullet. A clearance const or a skin const written now would pretend that debate is finished.

Provisional magnitudes (HP, speeds, magazine, reserve, reload seconds, damages, colors, arena size) are not spec. Their names and this column are the lock, so the first logic script does not inline a second set. Spec coefficients in the table above are the spec's values. `RELOAD_MOVE_SPEED_MULT` keeps the spec's name. Its 0.6 is provisional.

#### Round-1 open issues, closed

| Open issue | Lock |
| --- | --- |
| Collision bit values | Spec order. `LAYER_WORLD` 1, `LAYER_PLAYER` 2, `LAYER_ENEMY` 4, `LAYER_COVER` 8, `LAYER_PLAYER_BULLET` 16, `LAYER_ENEMY_BULLET` 32. No unused bit. Full integer assign on every body, including the floor. |
| Actor mask table | Both factions use `MASK_MOVE` = 9 (`world \| cover`). They do not scan each other. `MASK_PLAYER_BULLET` = 13. `MASK_ENEMY_BULLET` = 11. Enemy-versus-enemy stays off. |
| Pause, process mode, reload of non-scene state | Root stays Inherit. No Arena node. No `PROCESS_MODE_ALWAYS` in Stage 0. No pause toggle in Stage 0. `main._ready` sets `paused` false and the cursor visible. Defeat and victory call `reload_current_scene()` only. |
| Stage 0 files and headless parse | Four files. Delete `icon.svg` and clear the icon setting. Preload `config.gd` by path. `default_environment` empty. Editor-saved `main.tscn`, or a path-only script reference with no hand-written uid. |
| Template input overlap | On first registration, erase stored physical W A S D and Escape from `ui_up`, `ui_left`, `ui_down`, `ui_right`, and `ui_cancel` by walking `action_get_events`. Do not edit `project.godot`. `has_action` skips both `add_action` and `action_add_event`. |
| Bullet detector | Masks and the non-blocking rule are locked. Ray versus `Area3D`, shooter exclude, once-per-body, clearance, and bounce skin are deferred to the weapon debate. The chosen detector assigns the table mask. |
| `config.gd` contents and who writes upgrades | Spec coefficients and the provisional column above are in `config.gd` now. Names from this table are the names. The weapon node applies gun purchases and spends reserve. The wave manager applies the cover bonus. The shop calls those two nodes and does not assign their fields. |
| Arena mesh | `BoxMesh` floor on the root, top at y = 0. Wall length is the floor side plus `WALL_THICKNESS`. No Arena parent. No `PlaneMesh`. |

Nothing in that list remains disputed.

#### Rejected alternatives

- **Autoload `Config`, or `static var` on the class, holding magazine, reload time, or cover bonus.** Both survive `reload_current_scene()`. Autoload `_ready` does not run again.
- **Autoload that only holds consts.** `class_name` already exposes them. A process-lifetime slot is a place a later `var` would hide.
- **`Config.reset()` beside the scene reload.** The spec's restart is the reload.
- **Writing shop results into `config.gd`, or letting the shop assign weapon fields.** Consts are the starting numbers. The weapon writes its own fields, so the −20% and the +2 stay in `weapon.gd`.
- **Storing the cover bonus on each living cover, or on the weapon.** A later wave's bodies would copy the bare const. Cover does not move onto the gun.
- **Deferring the spec coefficients until the first logic script.** That script would inline 0.8, 2, and 3. They are consts in this lock.
- **Renaming `RELOAD_MOVE_SPEED_MULT`, or renaming the six layer words.** Those names are the spec's.
- **Action-name consts in `config.gd`.** Gameplay numbers and layer bits belong there. The seven action strings have one writer, the registration function.
- **Gameplay actions edited into `project.godot`.** Forbidden. The same names would then collide with `add_action`.
- **`add_action` with no guard.** Errors on the second `_ready`.
- **A guard that skips `add_action` and still calls `action_add_event`.** A non-equal event appends. One press fires twice.
- **Reusing one `InputEvent` across bindings.** Mutating the stored object overwrites the binding.
- **Registering pause as `ui_cancel`.** That name already exists. A fresh process fails `add_action`.
- **Leaving physical WASD and Escape on the built-in `ui_*` actions.** One key then runs UI focus and gameplay together.
- **An input autoload.** The guard in `main.gd` is enough.
- **`PROCESS_MODE_ALWAYS` on the root, an Arena container, or a pause toggle in Stage 0.** Always on an ancestor keeps the fight simulating. The container is a node the spec does not name. Stage 0 acceptance does not pause.
- **Capturing the mouse.** The aim ray and the shop need a visible cursor. `main._ready` sets that mode because the mode survives reload.
- **Per-entity `.tscn` files, or children saved inside `main.tscn`.** One minimal main scene. Code builds the nodes.
- **Keeping `icon.svg` referenced, or leaving the file on disk after clearing the setting.** Headless quit does not wait for the import cache. The setting is empty and the file is deleted. Fewer files, and no imported asset.
- **A referenced `default_env.tres`.** The environment is built in code.
- **Empty Stage 0 stubs, including an empty `weapon.gd`.** The headless scene must not depend on them.
- **A weapon base class, event bus, resource database, weapon registry, weapon interface, or a second weapon script.** Out of scope. The seam is `weapon.gd` only.
- **Reload logic or gun numbers inside `player.gd`.** The spec's weapon file would then be unused.
- **Bit 1 left unused, or a seventh layer for a second gun or for armor-piercing.** Spec order starts at `world`. Both shot types share mask 13.
- **`set_collision_layer_value` on a fresh body.** Bit 1 stays on. With `world` on bit 1 the body is world plus the added bit.
- **Player and enemy masks that scan each other.** The spec says covers and walls block movement. Body-blocking is the movement choice this debate leaves to Stage 3. `MASK_MOVE` does not include either faction.
- **Blocking bullet bodies.** Pierce would no longer be the stamp.
- **Locking `intersect_ray` or `Area3D`, a shooter exclude list, a once-per-body registry, `BULLET_CLEARANCE`, or `BOUNCE_SKIN` in this debate.** The masks are stated without them. The weapon debate adds a const to this same file if the detector it picks needs a number. That number is not inlined in `bullet.gd`.
- **A `PlaneMesh` floor, or a floor parented under an Arena node.** The visible floor is the same `BoxMesh` as the collider, shifted so its top is y = 0, parented to the root.
- **Walls the length of the floor only.** The corner gap is `WALL_THICKNESS`. Length adds that thickness.
- **Positive `rotation.x` of 60 degrees, or a camera placed below the spawn.** The window shows the clear color or the underside of the floor. Headless quit does not catch it.
- **Choosing `NavigationAgent3D` versus sliding here.** Both need bodies that scan world and cover. No navigation region in Stage 0.

### Optional: Technology Choices

Godot 4.x. GDScript with explicit static types. No C#. Meshes are `BoxMesh` only in Stage 0, with `StandardMaterial3D` and `Environment` created in code. No imported mesh, no `.tres`, no external asset. The power that scales reload time is exponentiation. Bitwise XOR is a different operator and would make the −20% coefficient a wrong duration.

### Requirements Coverage

| Major requirement | Where this proposal meets it |
| --- | --- |
| Lock the scene and script layout before gameplay code. One minimal `main.tscn`. Nodes built in code | Stage 0 file list and the arena tree. No entity scenes, no stubs |
| Every gameplay number and every layer bit lives in `config.gd`. Shop changes to reload time, magazine size, and cover HP do not survive a scene reload | Const class, owner table, weapon methods, cover bonus on the wave manager. No autoload residue |
| Bits for `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`, in that order. Bullets miss their owner faction. AP pierces enemies and bounces off walls and cover without damaging cover, at most twice. Raw shots vanish on walls and cover. Enemy shots damage the player and cover | Bits 1, 2, 4, 8, 16, 32. Masks 9, 13, and 11. Response table. Non-blocking detector. Detector type deferred |
| Arena from code: floor, four walls, directional light, weak environment, camera about 60° above the spawn | Arena section. Elevation and `look_at`. Closed corners. Named colors |
| `InputMap.add_action` in code. A second `_ready` must not fail or double a binding. Do not hand-edit the input map | Input section, including the runtime erase of template key events |
| A place for `weapon.gd` and a later enum, without designing that machine or a second-weapon interface | Deferred file and the one-child ownership sentence |
| Stage 0 acceptance, including `godot --headless --quit` with no parse or missing-resource errors | Preload, deleted icon, empty icon setting, empty default environment, editor-saved scene |
| Scene reload fully restarts the run, including flags that survive the reload | Owners die with the scene. `main._ready` clears `paused` and the mouse mode |
| Do not add the second weapon, menus, audio, saves, or a weapon framework | Seam paragraph and rejected alternatives |
| Typed GDScript, Godot 4, primitives only | Arena materials. No C#, no imported meshes |
| Simplest lock that still restarts a run and keeps gun numbers off the player | Four files. Extensibility is which node owns the magazine |

#### Assumptions

- Shop upgrades apply between waves without a scene reload. Only defeat and victory reload the scene.
- The cover purchase is the spec's single +1, stored as a run total on the wave manager, not a per-cover write.
- Enemy bullets despawn on walls and do not bounce.
- Combat and visual numbers marked provisional are not spec. Their names and this column are.
- The weapon debate may add detector consts to `config.gd`. It may not add a layer, a second config file, or a literal in `bullet.gd`.
- Mouse aim does not need an `InputMap` action, and it needs a visible cursor.
- `RELOAD_MOVE_SPEED_MULT` is the spec's name. The value 0.6 is provisional.

#### Confirmation

All major requirements above are addressed inside the Stage 0 file list, the const-only `Config`, node-owned upgrades, the six layer bits in spec order, the mask table, the code-built arena, and the guarded input registration. The eight round-1 open issues are closed in the table above. No out-of-scope feature is added. The only weapon seam is `weapon.gd`. No issue is marked disputed.
