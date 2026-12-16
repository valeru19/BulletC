# Simple Prototype — Round 2 Proposal

Stance: the smallest Godot 4 structure that still meets the written spec and can test one hypothesis — is it fun to lose a round because a reload was interrupted. Four source files. No autoload, no second scene, no stub scripts, no weapon interface. This advances the round 1 refinement. It does not start a new architecture.

Round 1 left eight open issues. Each one is closed below by the tie-break: fewer files, and closer to the written spec. Spec layer order is `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`. Spec constant names are not renamed. Bullet-skin and bounce constants the spec does not name are not added. The bullet flight algorithm is not required to finish Stage 0.

## Core Idea

`config.gd` is a `class_name` of constants, not an autoload. `main.tscn` is a root `Node3D` plus `main.gd`. That script preloads `config.gd` by path, registers input, then builds a dark arena from primitives. Run mutations live on the gameplay nodes later stages create. `reload_current_scene()` frees those nodes, so the next run starts from the constants. There is no `reset()`.

Collision is six layer constants in spec list order, starting at engine bit 1, and three mask constants that are ORs of those layers. Movement scans world and cover only. One weapon script later. One player-bullet layer. Raw versus armor-piercing is a stamp the weapon writes on the shot. Whether that shot is an area or a ray is deferred.

## Minimal Architecture

### Stage 0 file list

| Path | Role |
| --- | --- |
| `project.godot` | `run/main_scene` is `res://scenes/main.tscn`. No `[autoload]` entries. No gameplay keys added under `[input]`. The template `ui_*` entries may stay in the file; overlapping keys are removed at runtime. No 3D physics layer names. `application/config/icon` cleared. `rendering/environment/defaults/default_environment` empty. Renderer and physics engine stay at the engine default. |
| `res://scenes/main.tscn` | The only scene. One node: `Node3D` named `Main`, with `res://scripts/main.gd` attached. No child nodes in the file. Saved by the editor, or written with a path-only script reference and no uid. |
| `res://scripts/main.gd` | `extends Node3D`. Explicit static types. Clears pause and mouse capture, registers input, builds the arena. Preloads `res://scripts/config.gd` by path and reads constants from that preloaded script. |
| `res://scripts/config.gd` | `class_name Config`, `extends Object`. Constants only. |

Not in the project: `icon.svg`, `icon.svg.import`, `default_env.tres`, any `.uid` that was hand-copied, the `.godot` import cache as a source file.

Folders: `res://scripts/` and `res://scenes/`. Nothing else. Four source files. No fifth file, no autoload, no entity scene.

`class_name Config` remains so later scripts can name the class. Stage 0 does not trust `.godot/global_script_class_cache.cfg`. A cold cache can hide a parse error in `config.gd` if `main.gd` only mentions the global name. The path preload is what `godot --headless --quit` actually parses. It is not a new file.

How nodes get scripts: the scene file attaches `main.gd` only. Every later gameplay node is the script itself (`class_name`, `extends` the node type it is), created with `.new()` and `add_child`. No entity `.tscn`, no `set_script`, no stub ahead of the stage that needs it.

The root stays on the engine default process mode, Inherit, which follows the window and is pausable. Stage 0 does not set `process_mode`. It does not create a container node.

### Deferred files

Names only. Do not create them in Stage 0. `main.gd` must not reference them.

| File | Appears when | Owns |
| --- | --- | --- |
| `player.gd` | Player and movement | `CharacterBody3D`. Current HP, copied from the player-HP const added to `config.gd` in that stage. Creates one child, `weapon.gd`. Polls movement only. Asks the weapon whether a reload is in progress and multiplies speed by `RELOAD_MOVE_SPEED_MULT`. |
| `weapon.gd` | Shooting and the reload dilemma | The one gun. Levels, derived reload time and magazine size, rounds in the magazine, reserve. Applies shop purchases. Polls fire and reload. Stamps each bullet. The enum state machine lives here and is not designed in this debate. |
| `bullet.gd` | Shooting | One shot. Reads the stamp the weapon wrote. Uses the player-bullet mask. The detector algorithm is chosen in the weapon debate, not here. |
| `enemy_runner.gd` | Enemies | Melee runner. Movement uses the actor mask. The melee check is chosen in that stage. It gets no new layer. |
| `enemy_shooter.gd` | Enemies | Ranged shooter. Spawns bullets the same way, with the enemy-bullet mask and no ricochet. |
| `wave_manager.gd` | Waves and between-wave flow | Spawns enemies and cover under the root. Holds `cover_hp_bonus` for the run. Applies the cover purchase. Restores intact covers. Does not parent the gun. |
| `cover.gd` | Destructible cover | `StaticBody3D`. `current_hp` of that piece. |
| `shop.gd` | Shop between waves | Spends reserve by calling the weapon. Asks the weapon to apply a reload or magazine purchase. Asks the wave manager to apply the cover purchase. Does not write those fields and does not contain the formulas. |
| `hud.gd` | Juice and win/lose | Pause is not this script. Restart from here calls `reload_current_scene()` while the tree is still simulating. |

The shop receives two references from the wave manager that opens it: the player's weapon child, and the wave manager. The second reference is only the cover purchase. Two references, no event bus. `weapon.gd` is the spec's named script for the one gun. It is not a seam for a second weapon.

### config.gd shape

**Autoload versus class.** A class of constants. Not an autoload.

Godot does not free autoloads on `SceneTree.reload_current_scene()`, and an autoload `_ready` runs once per process. A `static var` lives for the process too. Defeat and victory restart by reloading the scene. Starting HP, ammo, magazine size, reload time, and cover HP must come back. If the current values sit on an autoload or a static variable, they survive unless some other call resets them. That call is a second mechanism. Node-owned copies die with the scene.

**const versus var.** Every value in `config.gd` is a `const`. No `var`. No `static var`. Logic reads `Config.NAME` and does not assign to `Config`.

**What Stage 0 puts in the file.** Numbers Stage 0 reads, the six layer bits, the three mask expressions, and the coefficients the spec already states. A number the spec does not state, and that no Stage 0 script reads, is not given a pretend value. The stage that first reads it adds one `const` to this same file. It does not add a second config file, and it does not leave a literal in a logic script.

**Where runtime upgrades live.** The only runtime mutations in the spec are the Stage 5 shop: reload time −20% per level, max 2; magazine size +2, one level; cover bonus HP +1, with intact covers restored between waves.

- `weapon.gd` copies the starting numbers when it enters the tree. `reload_level` starts at 0. `reload_time` is `RELOAD_TIME` times `RELOAD_TIME_PER_LEVEL_SCALE` raised to that level, using `**`. GDScript `^` is bitwise XOR and is not the operator. Level 0 is the base time, level 1 is 0.8 of base, level 2 is 0.64 of base. `magazine_level` starts at 0. `magazine_size` is `MAGAZINE_SIZE + MAGAZINE_BONUS * magazine_level`, capped by `MAGAZINE_MAX_LEVEL`. Reserve starts at the reserve const. Rounds in the magazine start at `MAGAZINE_SIZE`. The weapon recomputes the derived numbers when a purchase increments a level. The shop calls that method. The shop never writes the fields.
- `wave_manager.gd`: `cover_hp_bonus` starts at 0. The cover purchase sets it to `COVER_HP_BONUS` once. Restored and newly spawned intact covers use the cover-HP const plus `cover_hp_bonus`. The assignment is not an increment, so a second restore does not stack another +1.
- `cover.gd`: `current_hp` of that body, from the formula above.
- `player.gd`: `current_hp` starts at the player-HP const.

`RELOAD_TIME`, `MAGAZINE_SIZE`, the reserve const, the player-HP const, and the cover-HP const are added to `config.gd` in the stage that first reads them. Their magnitudes are not locked here. The spec does not state them. Locking 1.2 against 1.5 would invent a spec value.

Between waves the scene stays loaded, so the weapon and the wave manager keep the purchased copies. A scene reload frees them.

**How scene reload resets them.** `reload_current_scene()` frees the current scene, including the player, the weapon, covers, and the wave manager, then instances `main.tscn` again. New nodes copy the constants. `Config` has no mutable state and no `reset()`.

`SceneTree.paused` and `Input.mouse_mode` are not scene state. They survive the reload. Every `main._ready` sets `paused = false` and visible mouse mode. This prototype never captures the mouse. Aim is a cursor ray, and the shop needs a free cursor. Death and victory do not pause the tree. They call `reload_current_scene()` from code that is still running. They do not pause first and wait for a pausable frame.

**Constants locked now.** Spec coefficients use the names already fixed in round 1. They are not renamed.

| Const | Value | Why it is locked |
| --- | --- | --- |
| `CAMERA_PITCH_DEGREES` | `60.0` | Spec. Elevation above the horizontal, looking down at the spawn. |
| `WAVE_COUNT` | `3` | Spec. Survive 3 waves. |
| `RELOAD_TIME_PER_LEVEL_SCALE` | `0.8` | Spec. −20% per level. |
| `RELOAD_TIME_MAX_LEVEL` | `2` | Spec. Max 2. |
| `MAGAZINE_BONUS` | `2` | Spec. +2 magazine size. |
| `MAGAZINE_MAX_LEVEL` | `1` | Spec. One level. |
| `COVER_HP_BONUS` | `1` | Spec. +1 cover HP. |

Provisional literals Stage 0 actually reads. Same file, same rule. A later change replaces the literal here only.

| Const | Provisional value | Why it is here |
| --- | --- | --- |
| `PLAYER_SPAWN` | `Vector3(0, 0, 0)` | Feet on the floor. Camera target. No `Marker3D`. |
| `ARENA_HALF_EXTENT` | `20.0` | Floor is 40×40. |
| `WALL_HEIGHT` | `3.0` | Above head height so the box reads. |
| `WALL_THICKNESS` | `1.0` | |
| `FLOOR_THICKNESS` | `1.0` | Box under the walk plane. Top at y = 0. |
| `CAMERA_DISTANCE` | `24.0` | Along the view line. Height is `distance * sin(pitch)`, back offset is `distance * cos(pitch)`. |
| `BACKGROUND_COLOR` | `Color(0.02, 0.02, 0.025)` | |
| `AMBIENT_COLOR` | `Color(0.25, 0.25, 0.3)` | |
| `AMBIENT_ENERGY` | `0.35` | Weak environment. |
| `SUN_ENERGY` | `0.85` | One directional light. |
| `SUN_YAW_DEGREES` | `45.0` | Light crosses the arena. |
| `SUN_PITCH_DEGREES` | `-40.0` | Downward, not straight overhead. |
| `FLOOR_COLOR` | `Color(0.08, 0.08, 0.09)` | |
| `WALL_COLOR` | `Color(0.14, 0.14, 0.16)` | Slightly lighter than the floor so the box reads. |

Names reserved for the stage that first reads them. No value is locked, because the spec states no magnitude. The spelling is locked so a later file cannot rename a spec name:

- `RELOAD_MOVE_SPEED_MULT` — while reloading, the player multiplies speed by this. The spec names this constant. Do not rename it.

Added in the same file when first used, with whatever tuning literal that stage picks: player HP, move speed, magazine size, reserve ammo, reload time, cover HP, cover size, damage, fire interval, enemy HP, wave contents, shop prices. Not a literal in a logic script. Not a second config file.

Not added, because the spec does not name them: a bullet-skin constant, a bounce-skin constant, a bullet-clearance constant, `AP_MAX_RICOCHETS`, `AP_BOUNCE_MAX`. The ricochet rule stays the spec sentence: armor-piercing shots ricochet off walls and cover up to 2 times and do not damage cover. The weapon debate may add one const to this file if the implementation needs a name. This debate does not invent that name.

Layer and mask constants live in this file too. Action-name strings do not. They are not gameplay numbers. The registration function in `main.gd` is the only list.

### Collision layers and mask table

Godot 4 stores a layer as a bit: 1-based layer `n` has value `1 << (n - 1)`. `collision_layer` and `collision_mask` take that bitmask. Stage 0 and later code assign the full properties and overwrite the engine default. They do not call `set_collision_layer_value` or `set_collision_mask_value` to add a bit. Those calls leave every other bit, including bit 1.

Spec list order is the bit order. Index 1 is `world`. There is no unused hole. A new `CollisionObject3D` is layer 1 and mask 1, so a body that skips the full replace is already `world`. The player-bullet mask includes `world`, so that body is reported as a wall. The replace is mandatory on every body, including the Stage 0 floor and walls, even though the floor's default layer is already 1. Skipping it on the floor looks correct and teaches the wrong pattern.

Documented detection rule (`CollisionObject3D`): object A detects object B only when B's layer is in A's mask. Friendly fire is off in both directions. Static floor, walls, and cover scan nothing. The mover or the bullet scans them.

Bit constants in `config.gd`:

| Name | 1-based index | Bit value |
| --- | --- | --- |
| `LAYER_WORLD` | 1 | 1 |
| `LAYER_PLAYER` | 2 | 2 |
| `LAYER_ENEMY` | 3 | 4 |
| `LAYER_COVER` | 4 | 8 |
| `LAYER_PLAYER_BULLET` | 5 | 16 |
| `LAYER_ENEMY_BULLET` | 6 | 32 |

Mask constants are the OR of those layer consts. The integer column is the value of that expression. It is not a second literal in `config.gd`.

| Scanner | Mask constant | Expression | Evaluates to | Scans |
| --- | --- | --- | --- | --- |
| world (floor and walls) | none | `0` | 0 | Nothing. It only gets scanned. |
| cover | none | `0` | 0 | Nothing. It only gets scanned. |
| player | `MASK_MOVE` | `LAYER_WORLD \| LAYER_COVER` | 9 | Floor, walls, cover. |
| enemy | `MASK_MOVE` | `LAYER_WORLD \| LAYER_COVER` | 9 | Floor, walls, cover. |
| player bullet | `MASK_PLAYER_BULLET` | `LAYER_WORLD \| LAYER_ENEMY \| LAYER_COVER` | 13 | Walls and floor, enemies, cover. Not the player. |
| enemy bullet | `MASK_ENEMY_BULLET` | `LAYER_WORLD \| LAYER_PLAYER \| LAYER_COVER` | 11 | Walls and floor, the player, cover. Not enemies. |

Not in any mask: either bullet layer, or the scanner's own faction. `player_bullet` does not scan `player`, and `player` does not scan `player_bullet`. `enemy_bullet` does not scan `enemy`, and `enemy` does not scan `enemy_bullet`. Bullets do not scan bullets. Player and enemy do not scan each other.

What this lock gives later stages, without picking their algorithms:

- Walls, floor, and cover block the player and enemies. The spec requires that. It does not require the factions to block each other, and it does not require enemies to block other enemies. Both stay off. Runners still melee the player. The melee check is Stage 3. It does not get a layer, and it is not folded into a bullet mask. If a playtest needs bodies to separate, Stage 3 edits `MASK_MOVE` in this file. No new file.
- A bullet is a detector, not a blocking body. `CharacterBody3D` and `RigidBody3D` on these masks stop on the first solid and make pierce a physics accident. The mask cannot say "pierce" if the body is solid. Area versus ray is not chosen. Both can use `MASK_PLAYER_BULLET` or `MASK_ENEMY_BULLET`. A query left on the default all-layer mask is not using the table. That default is deferred with the detector, and the mask value it must pass is locked now.
- One `LAYER_PLAYER_BULLET` covers raw and armor-piercing. The weapon writes the kind onto the bullet when it spawns the shot. `bullet.gd` reads the stamp and does not read the reload enum. On an enemy: both kinds can damage; armor-piercing stays alive (pierce); a raw shot ends. On world or cover: a raw shot ends with no cover damage; armor-piercing ricochets up to 2 times and never damages cover. The layer tells cover from world so enemy shots can damage cover and not walls.
- Enemy shots damage the player and cover, then end. They end on world with no ricochet and no pierce. Ricochet and pierce belong to armor-piercing player shots only.
- Aim is not this query. Mouse aim is a ray from the camera through the cursor, intersected with the horizontal plane at player height. No collision layer. It is not a physics query left on the default mask.

Navigation is not chosen here. A navigation agent and straight-line sliding both need bodies that scan world and cover. The mask table does not depend on that choice. No `NavigationRegion3D` in Stage 0.

Project Settings layer names are omitted. The consts are the only copy of the six names.

### How main.gd builds the arena

`_ready` runs in this order: `paused = false`; mouse mode visible; strip overlapping template keys; register gameplay actions if they are absent; build. Every size, color, energy, and light angle comes from `Config`. The root's `process_mode` is not assigned.

Nodes created with `.new()`, parented to `Main`:

1. `WorldEnvironment` with an `Environment` created in code. Background is a solid color (`BACKGROUND_COLOR`). Ambient source is a color (`AMBIENT_COLOR`, `AMBIENT_ENERGY`). No sky resource and no texture.
2. `DirectionalLight3D`. Yaw is `SUN_YAW_DEGREES`, pitch is `SUN_PITCH_DEGREES`, energy is `SUN_ENERGY`. Shadows are off. Acceptance is a dark arena with lighting visible. Shadows are juice.
3. `Camera3D`, `current = true`. It sits on the +Z side of `PLAYER_SPAWN`, at `CAMERA_PITCH_DEGREES` above the horizontal, `CAMERA_DISTANCE` along that view line, and looks at `PLAYER_SPAWN`. Yaw is fixed. It does not follow the mouse. Stage 0 has no player, so the camera does not follow yet. Stage 1 moves this same camera in translation only, same pitch, no yaw, and does not add `camera.gd`. Movement input stays on world X/Z, so follow cannot become camera-relative.
4. Floor: one `StaticBody3D`. `collision_layer` is `LAYER_WORLD`, `collision_mask` is 0, both assigned as the full value. Child `CollisionShape3D` with a `BoxShape3D` of size `(extent * 2, FLOOR_THICKNESS, extent * 2)`, top at y = 0, so the body origin is half the thickness below the walk plane. Child `MeshInstance3D` with a `BoxMesh` of that same size, the same origin, and a `StandardMaterial3D` set to `FLOOR_COLOR`. One box is the visible floor and the collider. The visual top matches the walk plane.
5. Four walls, one `StaticBody3D` each. Same layer and mask as the floor. Each has a `CollisionShape3D` / `BoxShape3D` and a `MeshInstance3D` / `BoxMesh` with `WALL_COLOR`. Height is `WALL_HEIGHT`, rising from y = 0. Thickness is `WALL_THICKNESS`. Each wall's length is the arena span plus the thickness, so the corners meet.

No player, no cover, no HUD, no spawn marker. The spawn is the vector the camera looks at.

Materials and the environment are created in code. No `.tres`, no imported mesh, no external asset. With the icon path cleared and `icon.svg` deleted, headless startup has no missing resource and no unused asset file.

### Pause and the process mode

Stage 0 registers the pause action and does not toggle pause. Acceptance is the arena, not Esc. The root stays Inherit. An `PROCESS_MODE_ALWAYS` ancestor would keep every Inherit child simulating, so the root is not set to Always, and Stage 0 does not insert a container to undo that.

When pause is implemented, still inside `main.gd`, with no new file: a child `Node` is created, `PROCESS_MODE_ALWAYS`, and it is not a parent of the player, enemies, bullets, or cover. That node is the only reader of the pause action. It toggles `SceneTree.paused`. Actors stay children of `Main` and inherit pausable, so they freeze. A pausable node cannot see the second Esc, so the toggle cannot live on the root once the root is the parent of actors.

`main._ready` still clears `paused` and the mouse mode on every load, including Stage 0. Those two flags are the non-scene state a reload does not free. The clear is two assignments in the script that already runs. It is not an autoload and not a `reset()` on `Config`.

### Input registration

Registration runs in `main.gd` `_ready`. There is no input autoload. The `[input]` section is not hand-edited. Action names are strings in this function only. Later readers use the same spellings. A misspelled read errors. `config.gd` does not copy them.

| Action | Control | Meaning |
| --- | --- | --- |
| `move_forward` | W | World −Z |
| `move_back` | S | World +Z |
| `move_left` | A | World −X |
| `move_right` | D | World +X |
| `fire` | left mouse button | Fire. The weapon polls it. The same action interrupts a reload. No separate interrupt action. |
| `reload` | R | Start reload. The weapon polls it. |
| `pause` | Escape | The Always child toggles `SceneTree.paused`, once that child exists. Stage 0 only registers the name. |

Aim is not an action. It is the cursor against the player-height plane. The camera does not yaw. The player polls movement. The weapon polls fire and reload. Only the pause node reads pause. One reader per action, so a press is not handled twice.

`InputMap` is process-global. `reload_current_scene()` runs `_ready` again and does not clear the map. `add_action` hits an error when the name exists, and GDScript continues, so a second `_ready` would print an error and still build the arena. `action_add_event` returns only when the event is an exact match, and it rewrites device 0 to the keyboard or mouse id after that check. A second device-0 event is not an exact match for the stored event, so it stacks. Headless `--quit` never runs that second `_ready`. The guard is still the whole registration.

Every `_ready`:

1. For `ui_up`, `ui_down`, `ui_left`, `ui_right`, and `ui_cancel`, walk `action_get_events`. Erase a stored event whose physical keycode or keycode is W, A, S, D, or Escape, on the action that template bound to that key. Leave arrows, Enter, and non-key events. Walking the stored events avoids the device-id mismatch. After the first run the keys are already gone, so the walk erases nothing. The `[input]` section of `project.godot` is not hand-edited. The spec forbids that edit. It does not forbid a runtime erase.
2. If `InputMap.has_action` is already true for a gameplay name, skip both `add_action` and `action_add_event` for that name. The first `_ready` of the process adds each action and its single event. Later `_ready` calls see the names and do not add.

Scripts are not `@tool`. Gameplay code never calls `InputMap.load_from_project_settings()`, which would wipe actions that exist only in code and bring the template keys back.

WASD is world axes. The camera basis is not the movement basis. Stripping those keys from `ui_*` is what keeps a focused shop control from moving focus on the same press the player reads as movement, and what keeps Escape from taking the GUI cancel path as well as pause.

### Non-Functional Considerations (Simplified)

The problem does not ask for scale-out or a security boundary. One player, one process, no saves, no network.

#### Maintainability

One constants file, one scene script, one mask table. A new spec number is a new const in that file. A new entity is one of the named scripts, created when that stage starts, parented under the root, with its layer and mask assigned in full.

#### Operational Concerns

Acceptance is `godot --headless --quit` with `run/main_scene` set, after the icon path is clear and `icon.svg` is gone. Startup loads `main.tscn`, parses `config.gd` through the path preload, runs `_ready`, builds built-in primitives and an `Environment`, and exits. There is no autoload and no preload of a missing script. That command does not reload the scene and does not prove pause. Restart safety is the const class, the node-owned upgrades, the `has_action` guard, and the `_ready` pause and mouse reset.

## Simplifications

Each open issue from the round 1 verdict, and the lock that closes it:

1. **Collision bits.** Closed. Spec order, bit 1 is `world`: `LAYER_WORLD` 1, `LAYER_PLAYER` 2, `LAYER_ENEMY` 4, `LAYER_COVER` 8, `LAYER_PLAYER_BULLET` 16, `LAYER_ENEMY_BULLET` 32. The unused-bit hole is dropped. It was a second mechanism for a mistake the full bitmask replace already has to prevent. With `world` on bit 1, a forgotten body is a wall. The floor and walls still assign both integers.
2. **Actor masks.** Closed. Player and enemy both use `MASK_MOVE` = `LAYER_WORLD | LAYER_COVER` (9). They do not scan each other. Enemy-versus-enemy stays off, and it is no longer disputed. Bullet masks keep the same meaning and take the new bits: player bullet 13, enemy bullet 11. Neither scans its owner faction.
3. **Pause, process mode, reload of non-scene state.** Closed. Stage 0 leaves the root on Inherit, does not build a container, and does not toggle pause. The later toggle is one child `Node` in `main.gd`, Always, not an ancestor of actors. Every `_ready` sets `paused = false` and visible mouse mode, because those two flags survive `reload_current_scene()`. Death and victory reload while the tree is simulating. They do not pause first.
4. **File list and headless parse.** Closed. `icon.svg` is deleted and `application/config/icon` is cleared. An unused svg is an extra file. A referenced svg is an asset the spec does not ask for. `main.gd` preloads `config.gd` by path so a cold class cache still parses it. Still four source files.
5. **Template input overlap.** Closed. `main._ready` walks the stored `ui_*` events and erases W, A, S, D, and Escape. `project.godot` is not hand-edited. Leaving Escape on `ui_cancel` makes pause and GUI cancel the same key once the shop has focus.
6. **Bullet detector.** Closed by deferral. Masks are locked. The bullet is not a blocking body, because a solid body cannot pierce on this mask. Area versus ray, a shooter exclude list, a once-per-body registry, skin, and clearance are not locked. The weapon debate picks the detector. No bullet-skin or bounce constant is named here.
7. **config.gd contents and who writes upgrades.** Closed. Spec coefficients and the numbers Stage 0 reads are consts now, under the round 1 names. Unnamed tuning (HP, magazine size, reserve, reload seconds, speeds, cover HP) is added when first read, so 1.2 is not locked against 1.5. `RELOAD_MOVE_SPEED_MULT` keeps that spelling. Action names are not consts. The shop calls the weapon and the wave manager. The weapon applies the formulas with `**` and spends reserve. The shop does not write `reload_time` or `magazine_size`.
8. **Arena mesh.** Closed. The floor is a `BoxMesh` plus a matching `BoxShape3D`, top at y = 0, parented to the root. The `PlaneMesh` plus a separate box is two floors. Wall length is the arena span plus the thickness, so the corners meet. That is one construction rule, not a new file.

No file was added. The icon was removed, not replaced. The path preload is one reference inside `main.gd`.

## Phased Path

1. **Stage 0.** The four files, the cleared icon, the constants above, the guarded input map, the template-key erase, the dark arena, the root left on Inherit. Pause is registered and not toggled. Acceptance: the project launches, the arena is visible, the console has no parse or missing-resource errors, and `godot --headless --quit` is clean. That command is not claimed to prove reload, pause-unpause, or collision.
2. **Each later stage adds the one named script it needs**, spawned with `.new()` under the root, reading constants, assigning its full layer and mask. The stage that first needs a tuning number adds that const to `config.gd`. Player, then the weapon child and the bullet. The reload enum is designed inside `weapon.gd`. The bullet detector is designed there too, using the masks locked here. Then enemies and waves, then cover, then the shop calling the weapon and the wave manager, then HUD. The Always pause child is created in `main.gd` in the stage that implements pause. Between-wave shop does not reload the scene. Death and victory reload while the tree is simulating.
3. **A second weapon is after this prototype.** This prototype does not grow a type, a layer, or a global magazine for it.

## Risks of Simplicity

- Bit 1 is `world`. A body that never replaces its layer is a wall, and a player bullet will report it. The full assign is the only guard. Stage 0 does it on the floor and the four walls so the pattern is the one later bodies copy.
- `godot --headless --quit` loads the scene once. It cannot catch a duplicate `add_action`, a paused tree, a captured mouse, or a shop bonus left on a static variable. No test harness is added. Those states are unreachable by the rules above, or they are cleared in `_ready`. A green run proves this file list parses and has no missing resource. It does not prove restart.
- Esc does nothing in Stage 0. The action exists. The toggle waits until the Always child can be added without parenting the actors. Shipping Always on the root in Stage 0 would make the first real pause fail to pause.
- Deferring the detector means Stage 0 cannot show a ricochet. Stage 0 does not have bullets. The mask the later detector must pass is already one expression.
- Factions do not body-block. Overlapping runners can stack until Stage 3 changes `MASK_MOVE` or picks a melee check. That is one expression, not a rewrite. Body-blocking now would turn the reload test into a pinning problem the spec does not ask for.
- Unnamed tuning is not in the file yet. The risk is a literal sneaking into `player.gd`. The rule is that the same file gains the const in that stage, before the logic script is allowed to run.

## What We're NOT Building (YAGNI)

- An autoload `config.gd`, a `static var`, or a `reset()`.
- A second scene, entity `.tscn` files, empty copies of the nine deferred scripts, `camera.gd`, `Marker3D`, `NavigationRegion3D`.
- A weapon interface, resource database, event bus, or weapon base class. A second weapon.
- An unused collision bit, a seventh layer, or a distinct layer for armor-piercing shots.
- Stored mask integers beside the layer bits. The mask const is the OR.
- `PROCESS_MODE_ALWAYS` on the root, and a container node whose only job is to undo that flag.
- A Stage 0 pause toggle, a pause script file, and a test that reloads the scene.
- Action-name constants in `config.gd`.
- Pretend spec values for HP, magazine size, reserve, reload seconds, move speed, or cover HP.
- `BULLET_SKIN`, `BOUNCE_SKIN`, `BULLET_CLEARANCE`, `AP_MAX_RICOCHETS`, `AP_BOUNCE_MAX`.
- A locked `intersect_ray`, a locked `Area3D`, a shooter exclude list, or a once-per-body registry.
- `icon.svg`, `default_env.tres`, Project Settings layer names, hand-edited `[input]`.
- Menus, audio, saves, localization, and everything else in the out-of-scope list.

Rejected alternatives, and why:

- **Autoload `config.gd` with `const` bases, `var` current stats, and `reset()` from `main._ready`.** Autoloads are not replaced with the current scene. The run would keep shop upgrades unless every restart path called `reset()`. Node-owned copies reset because the scene is freed.
- **Leaving bit 1 unused.** Closer to the spec is the list order, with `world` on bit 1. The hole was a second guard on top of the full replace.
- **Player and enemy masks that scan each other.** The spec says covers and walls block movement, and runners melee the player. Melee does not have to be `move_and_slide` against the other body. That choice is Stage 3. `MASK_MOVE` does not depend on it.
- **Always on the root in Stage 0, with a pausable child container.** That container existed only to cancel the root flag. Stage 0 does not pause. The later Always node is a leaf, so no container is required.
- **Keeping `icon.svg` because `project.godot` points at it.** Clear the key and delete the file. Fewer files, and the acceptance command has nothing to miss.
- **Relying on `class_name` alone for the headless parse.** A cold global-class cache skips the file. The path preload is the parse.
- **Not erasing template WASD and Escape.** Esc would still fire `ui_cancel`. Hand-deleting the keys in `project.godot` is the edit the spec forbids.
- **The shop writing `reload_time` and `magazine_size` onto the weapon.** Two writers for the reload decision. The weapon applies the formulas. The shop calls it.
- **Locking ray versus area, skin, and a named bounce cap now.** Stage 0 has no bullet. The mask is enough to build the floor. The spec does not name those constants.
- **A `PlaneMesh` floor over a separate box.** The visible floor and the collider were two shapes. One `BoxMesh` matches the `BoxShape3D`.
- **Hand-written `[input]`, `InputMap.load_from_project_settings()` on reload, guarding only `add_action`, reusing `ui_cancel` for pause.** The second stacks events or restores the template keys. Pause is the `pause` action.
- **Naming the six layers in Project Settings as well as in `config.gd`.** Two sources of truth.
- **Pausing on death and reloading from a later paused frame.** Pausable code does not run while paused. Restart is a reload from code that is running, plus the `_ready` clear.

## Summary

Stage 0 is one scene, one scene script, and one constants class. The open collision table is now the spec's layer order and one movement mask, `world | cover`. The open pause design is a pausable root, a later Always leaf in the same script, and two flag clears in `_ready`. The open detector is deferred, with the masks and the non-blocking-bullet rule locked so Stage 0 can assign the floor. Spec coefficients stay. Invented bullet constants and invented tuning magnitudes do not. Nothing was added that a solo developer has to maintain besides consts and the gun script the spec already names.

## Requirements Coverage

### Major requirements

| Requirement | Where this proposal fulfills it |
| --- | --- |
| Lock scene and script layout before game code: Stage 0 files, later files, how nodes get scripts. | Stage 0 file list and deferred-files table. Only `main.tscn` attaches a script. Later nodes are `.new()` of the named script. The weapon is a child of the player. Actors are parented under the root. |
| `config.gd` is an autoload or a class of constants; starting numbers stay in that file; reload time, magazine size, and cover HP change at runtime; a scene reload restores HP, ammo, magazine, reload time, and cover HP. | Class of `const` only. Spec coefficients are in the file now. Unnamed bases are added to that file when first read. The weapon recomputes reload time with `**` and magazine size with the additive formula. Cover bonus lives on the wave manager. Reload frees the scene. `_ready` clears `paused` and the mouse mode. |
| Exact bits for `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`, and who collides with or detects whom. Bullets miss their own faction. Armor-piercing shots pierce enemies and bounce off walls and cover. Raw shots disappear on walls and cover. | Spec-order bit table, 1 through 32. Mask expressions, evaluated 9, 13, and 11. Friendly fire off in both directions. One player-bullet layer. Stamp chooses pierce and ricochet. Detector algorithm deferred. Bullets are not blocking bodies. |
| Arena from code, from scenes, or a hybrid. Only one minimal `main.tscn`. | One root scene. Everything else built in `main.gd`. |
| Godot 4, GDScript, explicit static types, no C#. | `main.gd` and `config.gd` only. |
| No external assets. Primitives and materials only. | `BoxMesh`, `BoxShape3D`, `StandardMaterial3D`, `Environment`, `DirectionalLight3D`, `Camera3D`. Icon svg removed. No `default_env.tres`. |
| Named paths under `res://scripts/` and `res://scenes/main.tscn`. | File list. |
| Build as many nodes as possible from code. | Arena node list. No extra scenes. |
| Every gameplay number, including layer numbers, lives in `config.gd`. No magic numbers in logic. | Constants tables. Masks are ORs of the layer consts. Light angles are consts. Numbers not yet read are added to this file in the stage that reads them, not inlined. |
| Register actions with `InputMap.add_action`. Do not hand-edit the input map. | Input section. Full `has_action` guard. Template overlaps erased at runtime from the events Godot stored. |
| The six physics layers are defined now and reused later. | Bit table in spec list order. |
| Weapon logic will be one enum state machine in `weapon.gd`. Do not design it here. | Deferred file. The player only asks whether a reload is in progress. The weapon alone polls fire and reload and stamps the bullet. |
| Stage 0 is the project, folders, `config.gd`, input, and a dark arena: floor, four walls, one directional light, weak environment, camera about 60° above the spawn. Launch shows the arena. Console clean. Headless: `godot --headless --quit`. | File list, arena construction, icon key cleared, config preloaded by path. The command is not treated as proof of reload. |
| Do not implement Stages 1–6. Do not add out-of-scope features. | Phased path. Stage 0 stops at input registration and the arena. |
| Runners melee the player. Covers and walls block movement. Do not pick the AI method unless the matrix depends on it. | `MASK_MOVE` is world and cover. Melee and navigation are deferred. The matrix does not depend on them. |
| Camera angled top-down, no mouse yaw. WASD world-relative. Mouse aim hits the floor plane at player height. | Camera placement. Aim is a plane test. |
| Esc pauses with `get_tree().paused`, minimally. | Action `pause` is registered in Stage 0. The later reader is an Always child that does not parent actors. The root stays Inherit. Template Escape is removed from `ui_cancel`. `_ready` clears `paused`. |
| While reloading, speed is multiplied by `RELOAD_MOVE_SPEED_MULT`. | Name reserved, not renamed. The player asks the weapon whether a reload is in progress and applies that const when the stage adds it. |
| Between waves the cursor is free for the shop. | Mouse stays visible. `_ready` sets visible mode on every load. No capture. |
| Simplest design that lets one person test the interrupted-reload hypothesis in 3–4 weeks. | Four files. No autoload, no second scene, no stub, no weapon framework, no detector lock, no invented bullet constants. |

### Assumptions

- Enemy bullets stop on walls and do not ricochet or pierce. They damage the player and cover. The spec states the damage. It does not give them a ricochet.
- Enemies do not block the player or each other. Locked. `MASK_MOVE` is the default a later playtest can edit.
- Mouse aim is a geometric plane test.
- Bullets are detectors, not solid bodies. Area versus ray is not assumed.
- "Up to 2 times" stays the spec sentence. This proposal does not split it into a named deflection count or a skin distance.
- Provisional Stage 0 magnitudes are tuning literals for the arena the acceptance command shows. Their names and the rule that they live only in `config.gd` are locked. Spec coefficients are locked. Unnamed combat magnitudes are not locked.
- The Godot project template contains `ui_*` actions bound to WASD and Escape. Gameplay does not read those actions. Runtime removes the overlapping key events. The file is not hand-edited.
- Shop prices and cover size are not known yet. They become consts when those stages start.
- `class_name Config` is how later scripts name the file. Stage 0's headless parse is the path preload, not the class cache.

### Confirmation

Every major requirement has a concrete place above. None of them requires an autoload, a second scene, a stub script, a second-weapon abstraction, or a bullet-flight algorithm. The eight open issues are closed in Simplifications. Nothing is left disputed. Headless `--quit` is necessary for Stage 0 and is not sufficient proof of restart, input reload, or faction masks.
