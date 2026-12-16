### Architecture Overview

Stage 0 is one Godot 4 process, one scene, and four source files. `config.gd` is a `class_name` of constants, not an autoload. Every number that a run is allowed to change (magazine size, reload time, cover HP, player HP, reserve ammo) is copied onto the node that owns it when that node enters the tree. Defeat and victory call `SceneTree.reload_current_scene()`, which frees those nodes and builds new ones from the constants, so the run restarts without a reset function.

The only seam for a later second weapon is the script the spec already names: `weapon.gd`. The player asks that one child to fire, start a reload, or interrupt a reload. The weapon owns the magazine, the reserve, the reload timer, the upgrade counts, and the later enum state machine, and it stamps each bullet as piercing or raw. A second weapon replaces that script and adds constants in the same file. It does not rewrite player movement, collision bits, shop call sites, or the restart path. This proposal does not add that weapon, a base class, a registry, menus, audio, or saves.

### Key Components and Responsibilities

#### Stage 0 file list

These paths exist for Stage 0 and nothing else is preloaded:

| Path | Responsibility |
| --- | --- |
| `res://project.godot` | Points `run/main_scene` at `res://scenes/main.tscn`. No `[autoload]` entry. No gameplay actions under `[input]`. Physics layer names in Project Settings are left unnamed so `config.gd` stays the only map. |
| `res://scenes/main.tscn` | One `Node3D` root with `res://scripts/main.gd` attached. No children stored in the file. |
| `res://scripts/main.gd` | Registers input, then builds the arena from code. |
| `res://scripts/config.gd` | `class_name Config`, `extends Object`. Constants only. |
| `res://scripts/`, `res://scenes/` | The two folders the spec names. |

If the engine template references `icon.svg`, keep that generated file so `godot --headless --quit` does not report a missing icon. Add no other asset. Stage 0 does not preload any deferred script, so a missing later file cannot fail the headless check.

#### Deferred files

Create these when the stage that implements them starts. Do not add empty stubs in Stage 0. No extra scenes.

- `player.gd`
- `weapon.gd`
- `enemy_runner.gd`
- `enemy_shooter.gd`
- `bullet.gd`
- `cover.gd`
- `wave_manager.gd`
- `shop.gd`
- `hud.gd`

`player.gd`, when it is written, creates one child in code and attaches `weapon.gd`. `main.gd` never contains gun logic. Bullets, covers, enemies, the wave manager, the shop, and the HUD are also created in code under the same root.

#### `config.gd` shape

`Config` is a global class, not a node and not an autoload. Scripts read `Config.LAYER_PLAYER` without instancing it. There is no `project.godot` autoload entry and no `_ready`.

Every field is `const`. There are no `var` fields. Godot will not let shop code assign over a const, which is the point: the starting number and the upgraded number are different values with different lifetimes.

| Constant group | Locked now | Read by |
| --- | --- | --- |
| Layer bits and mask values below | Yes | Every body, from Stage 1 on. Stage 0 assigns the world mask on the floor and walls. |
| Arena, camera, light, and dark colors below | Yes | `main.gd` in Stage 0. |
| Spec upgrade rules: reload ×0.8 per level, max 2 levels; magazine +2, max 1 level; cover +1 HP; AP bounces ≤ 2; 3 waves | Yes, as consts | `weapon.gd`, `cover.gd`, `wave_manager.gd` when those files exist. |
| Bases the spec does not number (player HP, move speed, reload move multiplier, base magazine, base reserve, base reload seconds, base cover HP, raw damage, AP damage) | Names only. The stage that first reads one adds it as a `const` in this same file in that same change. | The owning script. Not inlined. |

Stage 0 arena constants (visual sizes the spec leaves open; change them only in this file):

| Const | Value | Role |
| --- | --- | --- |
| `ARENA_HALF_EXTENT` | 20 | Floor half-size. |
| `FLOOR_THICKNESS` | 0.5 | Collider extends downward from y = 0. |
| `WALL_HEIGHT` | 4 | Walls cross actor height. |
| `WALL_THICKNESS` | 1 | Wall box depth. |
| `CAMERA_PITCH_DEGREES` | 60 | Spec angle, below the horizon, looking at the spawn. |
| `CAMERA_DISTANCE` | 16 | Distance from spawn to camera. |
| `SPAWN` | origin | Camera target. No player yet. |
| `LIGHT_ENERGY` | 0.35 | Weak directional light. |
| `AMBIENT_ENERGY` | 0.08 | Dark environment. |

Runtime upgrades do not live in `config.gd`. They live on the owner:

| Starting const | Runtime fields | Owner | Who writes them during a run |
| --- | --- | --- | --- |
| Magazine size, reload time, reserve ammo, the two upgrade caps | Current magazine size, current reload time, reserve, magazine level, reload level, and the reload enum (designed later, stored here) | The `weapon.gd` node | `shop.gd` calls methods on that node. The weapon copies the consts when it enters the tree. |
| Cover HP, cover bonus +1 | `max_hp`, current HP | Each `cover.gd` node | Shop adds +1 to living covers and restores HP only on covers that are still intact. |
| Player HP | current HP | The `player.gd` node | Damage and the fresh copy on spawn. |
| AP bounce cap | bounces used | That bullet instance | `bullet.gd`. Dies with the bullet. |

A second weapon is a second node with its own fields, initialized from its own consts. It does not share the first weapon's magazine variable, because that variable was never global.

How a scene reload resets them: `reload_current_scene()` replaces `current_scene` only. Autoload nodes are children of the root viewport, not of the current scene, so they survive, and their `_ready` does not run again ([Singletons (Autoload)](https://docs.godotengine.org/en/stable/tutorials/scripting/singletons_autoload.html), [reload does not touch autoloads](https://forum.godotengine.org/t/reloading-game/123844)). This design has no autoload gameplay state. The reload frees the player, the weapon, the covers, and the bullets. The new scene's `_ready` builds new nodes, and each owner copies the consts again. Shop upgrades applied mid-run are gone. Between waves the scene stays loaded, so shop changes persist until defeat or victory. No `Config.reset()` exists, and none is required.

#### Collision layer bits and mask table

Godot 4 has 32 layers. Layer `n` (1-based, the index `set_collision_layer_value` expects) has bit value `1 << (n - 1)`. Layer 1 is bit value 1. A fresh `CollisionObject3D` starts at `collision_layer = 1` and `collision_mask = 1`, which is already `world`. Assign the full integer from the table. Do not call `set_collision_layer_value` on a fresh body to "add" a layer: enabling layer 2 that way leaves layer 1 on, so the body is also `world` ([Physics introduction](https://docs.godotengine.org/en/stable/tutorials/physics/physics_introduction.html)). A player who is accidentally still on `world` is hit by bullets that scan walls.

| Name | 1-based layer | Bit value |
| --- | --- | --- |
| `world` | 1 | 1 |
| `player` | 2 | 2 |
| `enemy` | 3 | 4 |
| `cover` | 4 | 8 |
| `player_bullet` | 5 | 16 |
| `enemy_bullet` | 6 | 32 |

| Object | Layer bit | Mask bits | Mask value | Blocked or detected by this mask |
| --- | --- | --- | --- | --- |
| Floor and walls (`StaticBody3D`) | 1 | none | 0 | Movers that scan `world` stop on them. |
| Player (`CharacterBody3D`, later) | 2 | world, enemy, cover | 13 | Walls, covers, runners. Not bullets. |
| Enemy (`CharacterBody3D`, later) | 4 | world, player, cover | 11 | Walls, covers, the player (melee contact). Not bullets. |
| Cover (`StaticBody3D`, later) | 8 | none | 0 | Player and enemy stop on it. Bullets detect it. |
| Player-bullet detector | 16 | world, enemy, cover | 13 | Walls, covers, enemies. Not the player. Not enemy bullets. |
| Enemy-bullet detector | 32 | world, player, cover | 11 | Walls, covers, the player. Not enemies. Not player bullets. |

An `Area3D` reports a body only when that body's layer is in the area's mask ([Area3D](https://docs.godotengine.org/en/stable/classes/class_area3d.html)). Character masks therefore omit both bullet layers, and bullet masks omit their owner faction. Friendly fire is prevented by the mask, not by a special case that a second weapon could forget. Bullets are detectors, not blocking bodies. A blocking bullet whose mask included `enemy` would stop inside the first enemy, so armor-piercing could not pierce without a second mask. One player-bullet mask both sees enemies and lets the script keep flying.

The detector query (area or ray) is chosen inside `bullet.gd` when that file is written. Either query uses the mask above. The hit response is a flag the spawner stamps, not a layer:

| Hit | AP flag, stamped by `weapon.gd` | Raw flag, stamped by `weapon.gd` | Enemy bullet, stamped by `enemy_shooter.gd` |
| --- | --- | --- | --- |
| Enemy | Damage, stay alive | Damage, despawn | Not in the mask |
| Player | Not in the mask | Not in the mask | Damage, despawn |
| Cover | Bounce, no damage | Despawn, no damage | Damage, despawn |
| World (walls) | Bounce, no damage | Despawn | Despawn |

AP bounce count lives on the bullet and stops at the const 2, then the bullet despawns. Enemy bullets do not bounce. Runners melee through the player/enemy body contact; that does not add a layer. A later second player weapon stamps the same AP or raw flag and uses `player_bullet`. No new layer and no mask edit.

Floor and walls share `world`. The floor collider occupies y ≤ 0. Later actor and bullet shapes stay above y = 0, so they meet walls and not the floor. That is a shape rule, not a seventh layer.

#### How `main.gd` builds the arena

`_ready` does two things, in order: register input, then build nodes with `Node3D.new()`, `StaticBody3D.new()`, `MeshInstance3D.new()`, and the other primitive constructors. `main.tscn` contributes only the root.

The tree Stage 0 creates:

- Root `Node3D`.
- Floor: `StaticBody3D`, layer bit 1, mask 0. Child `CollisionShape3D` with a `BoxShape3D` whose top is y = 0 and whose thickness is `FLOOR_THICKNESS` downward. Child `MeshInstance3D` with a `BoxMesh` and a `StandardMaterial3D` (dark albedo, no texture).
- Four walls: the same body/shape/mesh stack, `BoxMesh` sized from `WALL_HEIGHT` and `WALL_THICKNESS`, placed just outside the four floor edges, same layer and mask as the floor.
- `DirectionalLight3D`, energy `LIGHT_ENERGY`, aimed down across the floor. Shadows off.
- `WorldEnvironment` with an `Environment`: background a flat near-black color, ambient energy `AMBIENT_ENERGY`. No sky resource.
- `Camera3D`, `current` true, placed `CAMERA_DISTANCE` from `SPAWN` and aimed at `SPAWN` so the view is 60° below the horizon. No yaw. Not parented to a player, because Stage 0 has no player.

No capsule, enemy, cover, HUD, or weapon node is created. Later stages add those as further children of this same root, in code, inside this same script's construction path: covers, then the player (who attaches `weapon.gd`), then the wave manager, HUD, and shop. Their algorithms are out of this debate.

#### Where input is registered

Registration lives in `main.gd`, at the start of `_ready`. It does not live in `config.gd`, in `project.godot`, or in an autoload.

| Action | Event |
| --- | --- |
| `move_forward` | Physical key W |
| `move_back` | Physical key S |
| `move_left` | Physical key A |
| `move_right` | Physical key D |
| `fire` | Left mouse button |
| `reload` | Physical key R |
| `pause` | Physical key Escape |

Mouse aim is not an action. It is a ray from the camera through the cursor onto the plane at player height, added with the player, not in Stage 0. WASD stays world-relative because the camera never yaws.

`InputMap` is an engine singleton. It survives `reload_current_scene()` the same way an autoload does, and `main.gd` `_ready` runs again on every reload. `InputMap.add_action` fails with `InputMap already has action "..."` when the name exists (`ERR_FAIL_COND_MSG` in `input_map.cpp`). The guard is: if `InputMap.has_action` is already true, skip both `add_action` and `action_add_event` for that name. Skipping only `add_action` would still stack a second event on every reload, so one click would fire twice. The first process launch finds none of these names, because `project.godot` does not define them. Built-in `ui_*` actions are left alone.

Pause behavior (`get_tree().paused`) is not implemented in Stage 0. The action is registered now so pause is not added from a second call site later. No pause menu.

### Data Flow and Interactions

Stage 0: `main.gd` reads arena and layer consts, guards input registration, and builds the static arena. Nothing else writes state.

Later, still one scene: the player reads move consts and, while the weapon reports a reload in progress, multiplies speed by the reload move const. The weapon reads its consts into its own fields, owns the reload decision, and spawns a bullet with the AP or raw stamp. `bullet.gd` applies the response table and the layer masks. `enemy_shooter.gd` stamps enemy bullets. Shop, between waves and without a scene reload, spends reserve by calling the weapon and adds cover HP by calling each living cover. Defeat or victory calls `reload_current_scene()`. The new `main.gd` `_ready` builds a fresh arena and fresh owners from consts. Input registration sees existing actions and does nothing.

No event bus. The shop and the player hold references to nodes this scene created. Those references die with the scene, which is the restart.

### Architectural Patterns and Rationale

This is one local scene, not a set of services.

- **Const table.** `class_name Config` gives every script one read path for starting numbers and layer bits. An autoload is the wrong lifetime: it is the process, and a run is the scene.
- **State owned by the node the reload frees.** Magazine, reload time, and cover HP follow the scene. Restart is the reload the spec already requires. A reset function on a singleton would be a second mechanism that `reload_current_scene()` does not call.
- **One existing script boundary.** `weapon.gd` is the seam. The player does not own gun numbers or the reload state machine. The second weapon, when it exists outside this prototype, is another script on that child plus consts in `config.gd`. Collision bits, `bullet.gd`'s response table, and the restart stay put.

The weapon enum state machine is not designed here. The file and the fields it will own are the only reservation.

### Non-Functional Considerations

#### Scalability and Performance

One player, one arena, three waves, one machine. Nothing is split across processes, and no autoload is added to "scale" a second gun. The second gun is another node with the same mask value 13 on its bullets. Stage 0 builds a handful of primitive meshes and five static bodies once per launch. Headless quit does not load deferred scripts or external resources.

#### Security

Not applicable. Offline single player, no accounts, no network, no saves.

#### Maintainability and Evolvability

Gun rules stay in `weapon.gd`. Faction rules stay in the mask table. Starting numbers stay in `Config` consts. A second weapon does not reopen `player.gd`'s movement, `main.gd`'s arena, or the collision bits. Adding files, a weapon interface, or a resource database now would be extra surface the 3–4 week test does not need, so those are rejected below. Stage 0's file list is the minimum the acceptance check can load.

#### Operational Concerns

Acceptance is a windowed launch that shows the dark arena, plus `godot --headless --quit` with no parse errors and no missing resources. That holds only if `main.tscn` references `main.gd` alone, materials are built in code, and input registration cannot error on a second `_ready`. There is no autoload script to forget to reset, and no missing-script autoload to fail the quit check. Shadows are off so the Stage 0 tree stays a light, a camera, an environment color, and the arena meshes.

#### Regulatory/Compliance (if applicable)

Not applicable.

### Key Challenges and Trade-offs

The useful extensibility in this prototype is ownership, not more files. Putting the magazine on an autoload would make the second weapon a rewrite of `Config`. Putting it on `weapon.gd` makes the second weapon a new script. The cost is that shop code must call the weapon node instead of writing a global. That node is a child of the only scene, so the reference is local, and it dies on reload, which is what a full restart requires.

Bullets as detectors, with pierce decided by a flag, keep a single `player_bullet` layer. The cost is that `bullet.gd` must implement bounce and despawn. That work belongs to the shooting stage either way. Locking a blocking body now would force a new layer or a new mask when AP has to pass through enemies.

Sharing `world` between floor and walls avoids a layer the spec does not name. The cost is the shape rule: the floor collider stays at or below y = 0. Breaking that rule makes every bullet hit the floor at spawn.

#### Rejected alternatives

- **Autoload `Config` with `var` magazine, reload time, and cover HP.** Those vars survive `reload_current_scene()`, and autoload `_ready` does not run again, so a restart would keep shop upgrades unless some other call reset them. One global magazine is also shared by every weapon, so a second weapon rewrites `Config`.
- **Autoload that only holds consts.** `class_name` already exposes the consts. The autoload node still lives for the process and is the place a later `var` would hide. It adds a `project.godot` entry Stage 0 does not need.
- **Resetting that autoload from its `_ready`.** `_ready` will not run on scene reload, so the reset would not run on the path the spec uses for defeat and victory.
- **Writing upgrades back into `config.gd`.** Constants are the starting numbers. They are not the run.
- **Input actions edited into `project.godot`.** Forbidden, and the same names would then collide with `add_action`.
- **`add_action` with no `has_action` guard, or a guard that does not also cover `action_add_event`.** The first errors on reload. The second stacks events so one press fires twice.
- **An input autoload whose `_ready` runs once per process.** It would avoid the guard and add a singleton. The guard in `main.gd` is enough.
- **Per-entity `.tscn` files, or children saved inside `main.tscn`.** The spec allows one minimal main scene and says hand-written scene files break easily. Code builds the nodes.
- **Empty Stage 0 stubs, including an empty `weapon.gd`.** The headless scene must not depend on them. The seam is the ownership rule, applied when the gun is actually written.
- **A weapon base class, event bus, resource database, or weapon registry.** Out of scope. They are not required to test an interrupted reload, and the spec allows only the `weapon.gd` boundary.
- **Reload logic inside `player.gd`.** A second weapon then rewrites the player. Rejected.
- **A separate layer for AP versus raw, or a separate floor layer.** The named layer list is closed. AP versus raw is the stamp from `weapon.gd`. The floor is `world` plus the y ≤ 0 shape rule.
- **Blocking bullet bodies.** They cannot both collide with enemies and pierce enemies on one mask.
- **Choosing `NavigationAgent3D` versus sliding here.** The mask does not depend on it. Enemy-versus-enemy contact is left off (see disputed).

#### Disputed, with the default

- **Enemy versus enemy blocking.** The spec says walls and covers block movement, and runners melee the player. It does not say enemies block each other. Default: `MASK` for enemies stays 11, without the enemy bit. Stage 3 can OR in bit 4 without a new layer if overlapping runners are a problem. Simpler spec-closest option: off.
- **Unspecified combat bases** (HP, magazine count, reload seconds, damages). Not invented here. Default: add each as a `const` in `config.gd` in the change that first reads it. Simpler spec-closest option: one const file, no placeholder balance passed off as spec.
- **Area versus ray for bullet detection.** Default: decide inside `bullet.gd` at the shooting stage. Both use the masks above. Locked now: the bullet is not a blocking body.

### Optional: Technology Choices

Godot 4, GDScript with explicit static types, no C#. Meshes are `BoxMesh` only in Stage 0 (`PlaneMesh` is unnecessary because the floor is a box). Materials are `StandardMaterial3D` created in code. No C# and no imported assets.

### Requirements Coverage

#### Major requirements

| Requirement | Where this proposal meets it |
| --- | --- |
| Lock scene and script layout before game code, with one minimal `main.tscn` and nodes built in code | Stage 0 file list, deferred list, arena tree. No entity scenes. |
| `config.gd` holds every gameplay number and the layer numbers; starting numbers survive as the source when shop changes magazine, reload time, and cover HP; a scene reload restores HP, ammo, magazine, reload time, and cover HP | Const class, owner table, reload paragraph. No autoload residue. |
| Exact bits for `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`; bullets miss their own faction; AP pierces enemies and bounces off walls and cover without damaging cover; raw bullets vanish on walls and cover; enemy bullets damage the player and cover | Bit table, mask table, response table, floor shape rule, full-integer assignment so the default layer 1 cannot leak. |
| Arena from code under the one allowed scene: floor, four walls, directional light, weak environment, camera about 60° over the spawn | Arena section. |
| Actions registered with `InputMap.add_action`, not by editing `project.godot`; a second `_ready` must not fail | Input section. `has_action` covers both the action and its events. |
| A place for `weapon.gd` and a later single enum state machine, without designing that machine | Deferred file plus the ownership seam. The enum is named as a field the weapon will own, not specified. |
| Stage 0 only: project, folders, config, input, dark arena. Headless quit has no parse or missing-resource errors | File list and operational section. No deferred preload. |
| Do not add the second weapon, menus, audio, saves, or a weapon framework | Rejected alternatives. The seam is `weapon.gd` only. |
| Typed GDScript, Godot 4, primitives only | Technology choices and arena materials. |
| Simplest design that still will not rewrite the gun boundary | No extra files beyond Stage 0. Extensibility is which node owns the magazine. |

#### Assumptions

- Shop upgrades apply to live nodes between waves. Only defeat and victory reload the scene. The spec's "intact covers are restored between waves" is a shop/cover step, not a scene reload.
- Enemy bullets despawn on walls and do not bounce. The spec states ricochet for AP player bullets only.
- Enemy-versus-enemy collision stays off until a later stage asks for it.
- Combat bases the spec does not number are added later as consts, not stored as magic numbers and not invented in this debate.
- Mouse aim does not need an `InputMap` action.
- A template `icon.svg` may remain if `project.godot` already references it.
- Bullet query shape (area or ray) can wait; the mask and the non-blocking detector cannot.

#### Confirmation

All major requirements above are addressed inside the Stage 0 file list, the const-only `Config`, node-owned upgrades, the six layer bits, the mask and response tables, code-built `main.gd`, and the guarded input registration. No major requirement is left unimplemented by this design, and no out-of-scope feature is added to satisfy one.
