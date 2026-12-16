# Simple Prototype — Round 1 Refinement

Stance: the smallest Godot 4 structure that still meets the written spec and can test one hypothesis — is it fun to lose a round because a reload was interrupted. Four source files. No autoload, no second scene, no stub scripts, no weapon interface. Critiques that remove a real failure of that test are in. Critiques that add a second mechanism or a future-weapon framework are out.

## Critique Disposition

### Extensible Architecture

Accepted as ownership of the one gun this prototype already has. Rejected as a second-weapon architecture. A second weapon is out of scope. These rules stay because the reload decision, the speed multiplier, and the shop purchases are the hypothesis, and each number has one writer.

- **Accepted.** `player.gd` creates one child and attaches `weapon.gd`. `main.gd` and `wave_manager.gd` do not parent the gun and do not store gun numbers. The gun moves with the player. A second parent would be a lookup the reload test does not need.
- **Accepted.** On entering the tree, `weapon.gd` copies magazine size, reload time, reserve, rounds in the magazine, and both upgrade levels from `Config`. The shop spends reserve by calling that node and asks it to apply the reload purchase or the magazine purchase. The weapon applies the formulas. The shop does not assign `reload_time` or `magazine_size`.
- **Accepted.** While reloading, the player asks that child whether a reload is in progress and multiplies speed by `Config.RELOAD_MOVE_SPEED_MULT`. The player does not keep reload time or the enum. The enum stays inside `weapon.gd` and is not designed here.
- **Accepted.** `weapon.gd` is the only writer of raw versus armor-piercing, at the moment it spawns the bullet, from the reload decision it owns. `bullet.gd` reads the stamp and uses the player-bullet mask. It does not read the reload enum.
- **Accepted.** `cover_hp_bonus` stays on `wave_manager.gd`. The shop asks the wave manager to apply the one cover purchase. Cover rules do not move onto the gun.
- **Rejected.** Any reading where these sentences exist so a later second weapon "only edits `weapon.gd`." That weapon is not this prototype. The deferred file `weapon.gd` is the spec's named script for the one gun, not a seam to grow.

### Edge-Case Critic

- **Accepted.** `godot --headless --quit` loads the scene once and quits. It cannot catch a duplicate `add_action`, a paused tree, a captured mouse, or a shop bonus left on a static variable. No test harness is added. The bad states are made unreachable by the rules below, because that command will stay green anyway. A green run proves this file list parses and has no missing resource. It does not prove restart.
- **Accepted.** In `main.gd` `_ready`, remove the template key events that share keys with the gameplay actions: W off `ui_up`, A off `ui_left`, S off `ui_down`, D off `ui_right`, Escape off `ui_cancel`. Leave arrow keys, Enter, and joypad events on the `ui_*` actions. Do it by iterating `action_get_events` and erasing the events that are already stored. Building a fresh key event and hoping `action_erase_event` matches it fails the same way `action_add_event` stacks: Godot's exact-match check runs before device 0 is rewritten to the keyboard or mouse device id (`InputMap` source). The `[input]` section of `project.godot` is not hand-edited. The spec forbids that edit; it does not forbid a runtime erase.
- **Accepted.** The node that toggles pause is `PROCESS_MODE_ALWAYS`. That node is the `Main` root. A direct child `Node3D` named `Arena` is set to `PROCESS_MODE_PAUSABLE`, and the floor, walls, light, camera, and every later actor are parented there. Children of an ALWAYS node inherit ALWAYS, so the flag on `Main` alone would keep the player simulating during pause. The container is one node created in code, with no script and no new file. Defeat and victory still set `paused = false` and then reload, in the same call, while the tree is still simulating. They do not pause first and wait for a pausable `_physics_process` to reload. `main._ready` also sets `paused = false` every time, so a reload that does run cannot come back frozen. `_ready` runs while the tree is paused; the clear is what makes that load simulate.
- **Accepted.** `Input.mouse_mode` survives `reload_current_scene()`. This prototype never captures the mouse. Aim is a cursor ray, and the shop needs a free cursor. Every `main._ready` sets visible mode, so a later capture cannot pin the next run.
- **Accepted.** Layer index 1 stays unused and is in no mask. A new `CollisionObject3D` is layer 1 and mask 1. With `world` on that bit, a forgotten body is a wall: a raw shot dies on its owner, and an armor-piercing shot bounces off it without the script ever seeing the player layer. That is a silent failure of the shot the hypothesis is about. After the shift, a forgotten body collides with nothing and falls through the floor on the first step. `collision_layer` and `collision_mask` are assigned as the full mask expression. `set_collision_layer_value` is not used to add a layer, because it does not clear bit 1.
- **Accepted.** The bullet detector is one segment query: `PhysicsDirectSpaceState3D.intersect_ray`. It returns the nearest hit and a normal. The mask argument is the table mask. `PhysicsRayQueryParameters3D.collision_mask` and `PhysicsRayQueryParameters3D.create` both default to `4294967295` (every layer), so a forgotten mask hits the player even when the player's layer is correct. `hit_from_inside` stays at its default `false`. The docs state that enabling it reports a hit at the origin with normal `Vector3(0, 0, 0)`, which makes a bounce reverse nothing. Shot origins use `BULLET_CLEARANCE` above the floor top. After a hit, the next segment starts `BULLET_SKIN` along the outgoing direction, so the same panel is not the nearest hit again. Both numbers are consts in `config.gd`.
- **Accepted.** Ricochet means two deflections. The next wall or cover contact after that despawns the shot. Armor-piercing never damages cover, including that killing contact. Enemy hits do not spend a ricochet. One segment, nearest hit only: an enemy in front of a cover is damaged, the shot continues past that point, and the cover still bounces. An unordered overlap list is not the detector.
- **Accepted.** `application/config/icon` is cleared and the template `icon.svg` (and its `.import`, if present) is deleted. A new Godot 4 project points that key at `res://icon.svg`. Startup loads it. With the svg removed and no `.godot/imported` cache, `godot --headless --quit` reports a missing resource before `_ready`. Keeping the svg reintroduces an imported asset, and `--quit` does not wait for import. `rendering/environment/defaults/default_environment` stays empty. A leftover path there is loaded at scene start even though `main.gd` builds its own `WorldEnvironment`. `main.tscn` is saved by the editor so the script uid matches `main.gd`, or it is written with a single path `ext_resource` and no uid. A hand-written uid that does not match fails the load on 4.4 and later.
- **Accepted.** Mask consts are the OR of the named layer consts. The integers in the table below are what those expressions evaluate to. They are not stored. Storing `26` beside the bits lets a later edit of a bit leave the old integer in place.
- **Accepted.** The reload scale is a power. GDScript `^` is bitwise XOR. `**` is power. The formula in `weapon.gd` is `RELOAD_TIME` multiplied by `RELOAD_TIME_PER_LEVEL_SCALE` raised to the level with `**`. Level 0 leaves the base time. Copying the original proposal's `^` makes the timing test a type error or a nonsense duration.
- **Accepted.** The directional light's yaw and pitch are consts next to `SUN_ENERGY`. A hardcoded Euler in `main.gd` is a magic number.
- **Rejected.** A second acceptance command, a driver script, or a reload scene whose only job is to prove the input guard. The spec names `godot --headless --quit`. The guard is still required. The command is not treated as proof of it.
- **Rejected.** Excluding the shooter's RID on the ray. The faction rule is the mask: player bullets do not scan the player, enemy bullets do not scan enemies. `create` defaults the mask to every layer; passing the table mask is the fix. An exclude list is a second list, and it hides a wrong mask instead of letting that bug show.
- **Rejected.** `Area3D` as the hit path, including "area for damage plus another query for the normal." `body_entered` passes the body and no normal, and an overlap held across frames would re-apply damage every tick. Two detectors can disagree. One segment ray is the detector. Bullets are not `RigidBody3D`.
- **Rejected.** A once-per-body registry. Advancing the next segment past the hit is what stops per-tick damage. A later bounce that reaches the same enemy again is a second hit. A set of visited bodies is state the spec does not ask for.
- **Rejected.** A cover-thickness const in Stage 0. A segment that crosses a panel does not depend on thickness the way a position check does. The cover's size becomes a const in `config.gd` when `cover.gd` is created. No cover exists in Stage 0.
- **Rejected.** `RayCast3D` as the bullet. Its default mask is layer 1, not the table, and `hit_from_inside` on that node has the same zero normal. It is also another node to keep alive. The query is a direct `intersect_ray`.

## Simplified Design

Four source files. `config.gd` is a `class_name` of constants, not an autoload. Run mutations live on the gameplay nodes later stages create. `reload_current_scene()` frees those nodes, so the next run starts from the constants. There is no `reset()`. `main.tscn` is a root `Node3D` plus `main.gd`. That script registers input, then builds the dark arena from primitives. Collision is six layer consts, with engine layer 1 left empty, and mask consts that are ORs of those layers. One weapon script later. One player-bullet layer. Raw versus armor-piercing is a stamp the weapon writes on the shot.

### Stage 0 file list

| Path | Role |
| --- | --- |
| `project.godot` | `run/main_scene` is `res://scenes/main.tscn`. No `[autoload]` entries. No gameplay keys added under `[input]`. The template `ui_*` entries may stay in the file; overlapping keys are removed at runtime. No 3D physics layer names. `application/config/icon` cleared. `rendering/environment/defaults/default_environment` empty. Renderer and physics engine stay at the engine default. |
| `res://scenes/main.tscn` | The only scene. One node: `Node3D` named `Main`, with `res://scripts/main.gd` attached. No child nodes in the file. Saved by the editor, or written with a path-only script reference and no uid. |
| `res://scripts/main.gd` | `extends Node3D`. Explicit static types. Sets process mode, clears pause and mouse capture, registers input, builds the arena. |
| `res://scripts/config.gd` | `class_name Config`, `extends Object`. Constants only. |

Not in the project: `icon.svg`, `icon.svg.import`, `default_env.tres`, any `.uid` that was hand-copied, the `.godot` import cache as a source file.

Folders: `res://scripts/` and `res://scenes/`. Nothing else.

`config.gd` extends `Object`, so it cannot be added to the autoload list without changing its base type. `main.gd` reads the global class `Config`. The acceptance command loads `main.tscn`, which references both scripts, so both are parsed. `main.gd` does not preload a script that does not exist yet.

How nodes get scripts: the scene file attaches `main.gd` only. Every later gameplay node is the script itself (`class_name`, `extends` the node type it is), created with `.new()` and `add_child`. No entity `.tscn`, no `set_script`, no stub ahead of the stage that needs it.

The tree `main.gd` builds:

- `Main` — `PROCESS_MODE_ALWAYS`. Reads the pause action in `_unhandled_input` and toggles `SceneTree.paused`. Does not parent the gun.
- `Arena` — child `Node3D`, `PROCESS_MODE_PAUSABLE`, no script. Everything that should freeze is parented here, including later actors. Their default inherit mode then follows `Arena`, not `Main`.

### Deferred files

Names only. Do not create them in Stage 0. `main.gd` must not reference them.

| File | Appears when | Owns |
| --- | --- | --- |
| `player.gd` | Player and movement | `CharacterBody3D`. `current_hp` from `Config.PLAYER_HP`. Creates one child, `weapon.gd`. Polls movement only. Asks the weapon whether a reload is in progress. |
| `weapon.gd` | Shooting and the reload dilemma | The one gun. Levels, derived reload time and magazine size, rounds in the magazine, reserve. Applies shop purchases. Polls fire and reload. Stamps each bullet. The enum state machine lives here and is not designed in this debate. |
| `bullet.gd` | Shooting | One shot. Reads the stamp the weapon wrote. Moves and runs the segment query with the table mask. |
| `enemy_runner.gd` | Enemies | Melee runner. |
| `enemy_shooter.gd` | Enemies | Ranged shooter. Spawns bullets the same way, with the enemy-bullet mask and no ricochet. |
| `wave_manager.gd` | Waves and between-wave flow | Spawns enemies and cover under `Arena`. Holds `cover_hp_bonus` for the run. Applies the cover purchase. Restores intact covers. Does not parent the gun. |
| `cover.gd` | Destructible cover | `StaticBody3D`. `current_hp` of that piece. |
| `shop.gd` | Shop between waves | Spends reserve by calling the weapon. Asks the weapon to apply a reload or magazine purchase. Asks the wave manager to apply the cover purchase. Does not write those fields and does not contain the formulas. |
| `hud.gd` | Juice and win/lose | Pause is already handled by `Main`. This script is end-of-run presentation. Restart from here sets `paused = false` and reloads in the same call. |

The shop receives two references from the wave manager that opens it: the player's weapon child, and the wave manager. The second reference is only the cover purchase. Two references, no event bus.

### config.gd shape

**Autoload versus class.** A class of constants. Not an autoload.

Godot does not free autoloads on `SceneTree.reload_current_scene()`, and an autoload `_ready` runs once per process. A `static var` lives for the process too. Defeat and victory restart by reloading the scene. Starting HP, ammo, magazine size, reload time, and cover HP must come back. If the current values sit on an autoload or a static variable, they survive unless some other call resets them. That call is a second mechanism. Node-owned copies die with the scene.

**const versus var.** Every value in `config.gd` is a `const`. No `var`. No `static var`. Logic reads `Config.NAME` and does not assign to `Config`.

**Where runtime upgrades live.** The only runtime mutations in the spec are the Stage 5 shop: reload time −20% per level, max 2; magazine size +2, one level; cover bonus HP +1, with intact covers restored between waves.

- `weapon.gd` copies the starting numbers when it enters the tree. `reload_level` starts at 0. `reload_time` is `RELOAD_TIME` times `RELOAD_TIME_PER_LEVEL_SCALE` raised to that level, using `**`. Level 0 is the base time, level 1 is 0.8 of base, level 2 is 0.64 of base. `magazine_level` starts at 0. `magazine_size` is `MAGAZINE_SIZE + MAGAZINE_BONUS * magazine_level`, capped by `MAGAZINE_MAX_LEVEL`. Reserve starts at `RESERVE_AMMO`. Rounds in the magazine start at `MAGAZINE_SIZE`. The weapon recomputes the derived numbers when a purchase increments a level. The shop never writes the fields.
- `wave_manager.gd`: `cover_hp_bonus` starts at 0. The cover purchase sets it to `COVER_HP_BONUS` once. Restored and newly spawned intact covers use `COVER_HP + cover_hp_bonus`.
- `cover.gd`: `current_hp` of that body, from the formula above.
- `player.gd`: `current_hp` starts at `PLAYER_HP`.

Between waves the scene stays loaded, so the weapon and the wave manager keep the purchased copies. A scene reload frees them.

**How scene reload resets them.** `reload_current_scene()` frees the current scene, including the player, the weapon, covers, and the wave manager, then instances `main.tscn` again. New nodes copy the constants. `Config` has no mutable state and no `reset()`. `paused` and `Input.mouse_mode` live outside the scene. The restart call sets `paused = false` and then reloads, in the same call, while the simulator is still running. `main._ready` sets `paused = false` and visible mouse mode again, so a reload cannot resume frozen or captured. Headless `--quit` never performs this reload. The rules are what keep the bad state unreachable.

**Constants.** Names and const-ness are locked. Spec coefficients are locked. Magnitudes the spec does not quantify are provisional tuning literals: Stage 0 may paste them, and any later change replaces the literal in this file only.

Locked from the spec:

| Const | Value |
| --- | --- |
| `CAMERA_PITCH_DEGREES` | `60.0` (elevation above the horizontal) |
| `WAVE_COUNT` | `3` |
| `RELOAD_TIME_PER_LEVEL_SCALE` | `0.8` |
| `RELOAD_TIME_MAX_LEVEL` | `2` |
| `MAGAZINE_BONUS` | `2` |
| `MAGAZINE_MAX_LEVEL` | `1` |
| `COVER_HP_BONUS` | `1` |
| `AP_MAX_RICOCHETS` | `2` (two deflections, then the next wall or cover contact ends the shot) |

Provisional literals, same file, same rule:

| Const | Provisional value | Why it is here |
| --- | --- | --- |
| `PLAYER_HP` | `100` | Restart restores starting HP. |
| `MAGAZINE_SIZE` | `6` | Shop and restart. |
| `RESERVE_AMMO` | `24` | Shop spends it; restart restores it. |
| `RELOAD_TIME` | `1.2` | Seconds. The weapon scales it with `**`. |
| `MOVE_SPEED` | `6.0` | Base the reload multiplier applies to. |
| `RELOAD_MOVE_SPEED_MULT` | `0.6` | While reloading, the player multiplies speed by this. |
| `COVER_HP` | `3` | Cover bonus adds to this. |
| `PLAYER_SPAWN` | `Vector3(0, 0, 0)` | Feet on the floor. Camera target. No `Marker3D`. |
| `ARENA_HALF_EXTENT` | `20.0` | Floor is 40×40. |
| `WALL_HEIGHT` | `3.0` | Above shot height so walls can stop shots. |
| `WALL_THICKNESS` | `1.0` | |
| `FLOOR_THICKNESS` | `1.0` | Collision box under the visual plane. Top at y = 0. |
| `BULLET_CLEARANCE` | `1.0` | Shot origin this far above the floor top. Keeps the segment out of the floor box. |
| `BULLET_SKIN` | `0.05` | Advance along the outgoing direction after a hit before the next segment. Stops a bounce from spending both ricochets on one panel. |
| `CAMERA_DISTANCE` | `24.0` | Along the view line. Height is `distance * sin(pitch)`, back offset is `distance * cos(pitch)`. |
| `BACKGROUND_COLOR` | `Color(0.02, 0.02, 0.025)` | |
| `AMBIENT_COLOR` | `Color(0.25, 0.25, 0.3)` | |
| `AMBIENT_ENERGY` | `0.35` | Weak environment. |
| `SUN_ENERGY` | `0.85` | One directional light. |
| `SUN_YAW_DEGREES` | `45.0` | Light crosses the arena. |
| `SUN_PITCH_DEGREES` | `-40.0` | Downward, not straight overhead. |
| `FLOOR_COLOR` | `Color(0.08, 0.08, 0.09)` | |
| `WALL_COLOR` | `Color(0.14, 0.14, 0.16)` | Slightly lighter than the floor so the box reads. |

Any further gameplay number (damage, fire interval, enemy HP, wave contents, shop prices, cover size) is a new `const` in this same file in the stage that first uses it. It is not a literal in a logic script and not a second config file.

Action-name constants and layer constants live in this file too.

### Collision layers and mask table

Godot 4 stores a layer as a bit: 1-based layer `n` has value `1 << (n - 1)`. `collision_layer` and `collision_mask` take that bitmask. Stage 0 and later code assign the full properties and overwrite the engine default. They do not OR a bit onto layer 1.

Index 1 (bit 1) is unused for the whole prototype. It is not a const, so it cannot be ORed in by habit. No mask includes it. No body assigns it. A fresh body left on the default then scans only other forgotten bodies and is scanned by nobody in this table. The first walk falls through the floor. That is the visible failure. It is not an armor-piercing bounce off the owner.

Documented detection rule (`CollisionObject3D`): object A detects object B only when B's layer is in A's mask. Friendly fire is off in both directions, so neither reading of an old OR-of-both-masks habit reports a hit. Static floor, walls, and cover scan nothing. The mover or the bullet scans them.

Bit constants in `config.gd`:

| Name | 1-based index | Bit value |
| --- | --- | --- |
| unused engine default | 1 | 1 (no const) |
| `LAYER_WORLD` | 2 | 2 |
| `LAYER_PLAYER` | 3 | 4 |
| `LAYER_ENEMY` | 4 | 8 |
| `LAYER_COVER` | 5 | 16 |
| `LAYER_PLAYER_BULLET` | 6 | 32 |
| `LAYER_ENEMY_BULLET` | 7 | 64 |

Mask constants are the OR of those layer consts. The integer column is the value of that expression today. It is not a literal in `config.gd`. The old integers 13 and 11 belonged to the rejected layout that put `world` on bit 1. They are void.

| Scanner | Mask expression | Evaluates to | Scans |
| --- | --- | --- | --- |
| world (floor and walls) | none | 0 | Nothing. It only gets scanned. |
| cover | none | 0 | Nothing. It only gets scanned. |
| player | `LAYER_WORLD \| LAYER_ENEMY \| LAYER_COVER` | 26 | Floor, walls, cover, enemies. |
| enemy | `LAYER_WORLD \| LAYER_PLAYER \| LAYER_COVER` | 22 | Floor, walls, cover, the player. |
| player bullet | `LAYER_WORLD \| LAYER_ENEMY \| LAYER_COVER` | 26 | Walls and floor, enemies, cover. |
| enemy bullet | `LAYER_WORLD \| LAYER_PLAYER \| LAYER_COVER` | 22 | Walls and floor, the player, cover. |

Not in any mask: bit 1, either bullet layer, or the scanner's own layer. `player_bullet` does not scan `player`, and `player` does not scan `player_bullet`. `enemy_bullet` does not scan `enemy`, and `enemy` does not scan `enemy_bullet`. Bullets do not scan bullets.

What later stages get from this, without their algorithms being designed here:

- Walls, floor, and cover block the player and enemies. Runners melee by contact: each body scans the other, so `move_and_slide` stops both ways. No melee layer and no melee area.
- A bullet is a `Node3D` that moves and calls `intersect_ray` for the segment it just traveled. The query is created with the table mask as the mask argument, `hit_from_inside` left false, `collide_with_bodies` true, and `collide_with_areas` false. The ray default of all layers is never left in place. The shooter's RID is not an exclude list.
- The origin's Y is `BULLET_CLEARANCE` above the floor top (y = 0), XZ from the shooter. The floor box therefore is not the first hit.
- One `LAYER_PLAYER_BULLET` covers raw and armor-piercing. The weapon writes the kind onto the bullet. On an enemy: both kinds can damage, the segment's next start is `BULLET_SKIN` past that hit in the same direction, armor-piercing stays alive (pierce), a raw shot ends. On world or cover: a raw shot ends with no cover damage; armor-piercing reflects if it has a deflection left, otherwise it ends, and it never damages cover. The layer tells cover from world so enemy shots can damage cover and not walls.
- `AP_MAX_RICOCHETS` is two deflections. The contact that ends the shot after those two is not a third deflection. Enemy hits do not decrement the count.
- After a world or cover hit that still has a deflection left, the next segment starts `BULLET_SKIN` along the reflected direction. That is what keeps both ricochets from landing on the same panel.
- Enemy shots damage the player and cover, then end. They end on world with no ricochet and no pierce. Ricochet and pierce belong to armor-piercing player shots only.
- Aim is not this query. Mouse aim is a ray from the camera through the cursor, intersected with the horizontal plane at player height. No collision layer. The floor box cannot make aiming miss.

**Disputed, with the simpler default:** whether enemies scan the enemy layer. Default: they do not. The enemy mask stays `LAYER_WORLD | LAYER_PLAYER | LAYER_COVER`. The spec requires covers and walls to block movement and runners to meet the player. It does not require enemies to block each other. Leaving the bit off avoids crowd stuck-cases in the same weeks as the reload test. If stacked runners make melee unreadable, Stage 3 adds `LAYER_ENEMY` to that one mask expression in `config.gd`. No new file.

Navigation is not chosen here. A navigation agent and straight-line sliding both need bodies that scan world and cover. The mask table does not depend on that choice. No `NavigationRegion3D` in Stage 0.

Project Settings layer names are omitted. The consts are the only copy of the six names.

### How main.gd builds the arena

`_ready` runs in this order: `process_mode` on `Main` to ALWAYS; `paused = false`; mouse mode visible; strip overlapping template keys; register gameplay actions if they are absent; build. Every size, color, energy, and light angle comes from `Config`.

Nodes created with `.new()`, under `Arena` except `Arena` itself:

1. `Arena`, child of `Main`, `PROCESS_MODE_PAUSABLE`.
2. `WorldEnvironment` with an `Environment` created in code. Background is a solid color (`BACKGROUND_COLOR`). Ambient source is a color (`AMBIENT_COLOR`, `AMBIENT_ENERGY`). No sky resource and no texture.
3. `DirectionalLight3D`. Yaw is `SUN_YAW_DEGREES`, pitch is `SUN_PITCH_DEGREES`, energy is `SUN_ENERGY`. Shadows are off. Acceptance is a dark arena with lighting visible. Shadows are juice.
4. `Camera3D`, `current = true`. It sits on the +Z side of `PLAYER_SPAWN`, at `CAMERA_PITCH_DEGREES` above the horizontal, `CAMERA_DISTANCE` along that view line, and looks at `PLAYER_SPAWN`. Yaw is fixed. It does not follow the mouse. Stage 0 has no player, so the camera does not follow yet. Stage 1 moves this same camera in translation only, same pitch, no yaw, and does not add `camera.gd`. The camera is parented under `Arena`, so follow freezes while paused. Movement input stays on world X/Z, so follow cannot become camera-relative.
5. Floor: one `StaticBody3D`. `collision_layer` is `LAYER_WORLD`, `collision_mask` is 0. Child `CollisionShape3D` with a `BoxShape3D` of size `(extent * 2, FLOOR_THICKNESS, extent * 2)`, top at y = 0. Child `MeshInstance3D` with a `PlaneMesh` of the same XZ size and a `StandardMaterial3D` set to `FLOOR_COLOR`. The plane is the visible floor. The box is what characters stand on. `PlaneMesh` has no collision.
6. Four walls, one `StaticBody3D` each. Same layer and mask as the floor. Each has a `CollisionShape3D` / `BoxShape3D` and a `MeshInstance3D` / `BoxMesh` with `WALL_COLOR`. Height is `WALL_HEIGHT`, rising from y = 0. Thickness is `WALL_THICKNESS`. Each wall's length is the arena span plus the thickness so the corners meet.

`Main` also toggles pause when the pause action is pressed in `_unhandled_input`. That is Stage 0 input, not a menu. No player, no cover, no HUD, no spawn marker. The spawn is the vector the camera looks at.

Materials and the environment are created in code. No `.tres`, no imported mesh, no external asset. With the icon path cleared, headless startup has no missing resource.

### Input registration

Action-name constants live in `config.gd`. Registration runs in `main.gd` `_ready`. There is no input autoload. The `[input]` section is not hand-edited.

| Constant | Control | Meaning |
| --- | --- | --- |
| `ACTION_MOVE_FORWARD` | W | World −Z |
| `ACTION_MOVE_BACK` | S | World +Z |
| `ACTION_MOVE_LEFT` | A | World −X |
| `ACTION_MOVE_RIGHT` | D | World +X |
| `ACTION_FIRE` | left mouse button | Fire. The weapon polls it. The same action interrupts a reload. No separate interrupt action. |
| `ACTION_RELOAD` | R | Start reload. The weapon polls it. |
| `ACTION_PAUSE` | Escape | `Main` toggles `SceneTree.paused`. |

Aim is not an action. It is the cursor against the player-height plane. The camera does not yaw. The player polls movement. The weapon polls fire and reload. Only `Main` reads pause. One reader per action, so a press is not handled twice.

`InputMap` is process-global. `reload_current_scene()` runs `_ready` again and does not clear the map. `add_action` hits `ERR_FAIL_COND_MSG` when the name exists and returns; GDScript then continues, so a second `_ready` would print an error and still build the arena. `action_add_event` returns only when the event is an exact match, and it rewrites device 0 to the keyboard or mouse id after that check. A second device-0 event is not an exact match for the stored event, so it stacks. Headless `--quit` never runs that second `_ready`. The guard is still the whole registration.

Every `_ready`:

1. For `ui_up`, `ui_down`, `ui_left`, `ui_right`, and `ui_cancel`, walk `action_get_events`. Erase a stored event whose physical keycode or keycode is W, A, S, D, or Escape, on the action listed above for that key. Leave arrows, Enter, and non-key events. Walking the stored events avoids the device-id mismatch. After the first run the keys are already gone, so the walk erases nothing.
2. If `InputMap.has_action` is already true for a gameplay name, skip both `add_action` and `action_add_event` for that name. The first `_ready` of the process adds each action and its single event. Later `_ready` calls see the names and do not add.

Scripts are not `@tool`. Gameplay code reads only the seven constants and never calls `InputMap.load_from_project_settings()`, which would wipe actions that exist only in code and bring the template keys back.

WASD is world axes. The camera basis is not the movement basis. Stripping those keys from `ui_*` is what keeps a focused shop control from moving focus on the same press the player reads as movement, and what keeps Escape from taking the GUI cancel path before `Main` sees pause.

### Non-functional notes

One constants file, one scene script, one mask table. A new number is a new const. A new entity is one of the named scripts, created when that stage starts, parented under `Arena`, with its layer and mask assigned in full.

Acceptance is `godot --headless --quit` with `run/main_scene` set, after the icon path is clear and `icon.svg` is gone. Startup loads `main.tscn`, runs `_ready`, builds built-in primitives and an `Environment`, and exits. There is no autoload and no preload of a missing script. That command does not reload the scene. Restart safety is the const class, the node-owned upgrades, the `has_action` guard, the `_ready` pause and mouse reset, and the ALWAYS root. Review of those rules is the check. The command is not a substitute for it.

## Reductions Made

- Bullet detection was "an `Area3D`, or a `Node3D` that queries." It is now one segment ray. The area path cannot ricochet, and a second query beside an area is two answers for one hit.
- The gun's parent was "`main.gd` or `wave_manager.gd`." It is now the player only. One owner, no lookup through the wave system.
- The shop no longer writes derived gun numbers or contains the scale formulas. The weapon computes them. The shop calls the weapon and the wave manager.
- Mask integers are not consts. The OR expression is the only stored mask. The previous 13 and 11 are gone with the old bit layout.
- The reload formula no longer uses `^`. One operator, `**`, in the weapon, next to the const it scales.
- The light direction is no longer an undescribed Euler in `main.gd`. Two consts.
- No file was added. `Arena` is a node `main.gd` creates. Pause did not grow a script. The icon was removed, not replaced.

## Remaining Justifications

These stayed, because dropping them breaks a major requirement:

- **The const class, with upgrades on nodes.** An autoload or a `static var` survives `reload_current_scene()`. Restart would keep shop upgrades. The class is the option the spec allows that makes reload itself the reset.
- **Layer 1 left empty.** Assigning a full mask on every body is still required. The empty bit is what makes a missed assignment a fall through the floor instead of a false wall. It is one unused index, not a new layer name in Project Settings.
- **`BULLET_CLEARANCE` and `BULLET_SKIN`.** The floor is `world` and occupies y = 0 under the spawn. A shot at that height overlaps the floor. A bounce that restarts on the contact point spends both ricochets inside one panel, so the armor-piercing round the player waited for dies like a raw shot. Both are gameplay numbers, so they belong in `config.gd` whether or not the critique had named them.
- **`Arena` plus ALWAYS on `Main`.** Escape has to unpause. A pausable `Main` stops receiving input after the first press, and death code in `_physics_process` then never runs, so the "clear `paused`, then reload" call never happens. ALWAYS on the root without a pausable parent would also keep later actors simulating. The child node is the smaller fix.
- **Runtime erase of the overlapping template keys.** Leaving them makes Esc hit `ui_cancel` while the shop is focused, and makes WASD move UI focus. Hand-deleting them in `project.godot` is the edit the spec forbids.
- **The weapon as the only writer of its numbers and of the shot stamp.** The interrupted reload is a timing choice that produces one of two shots. If the shop writes `reload_time`, or `bullet.gd` infers the stamp from the enum, the decision has two owners. That is the leak the hypothesis cannot afford. It is not a base class, a registry, or a second file.
- **Enemy-versus-enemy left off.** Still disputed. Default stays off until a playtest shows overlapping runners. Turning it on is an edit to one mask expression.

Explicitly not added, though a critique left the door open: a shooter exclude list, an `Area3D` beside the ray, a once-per-body set, a cover thickness const, a Stage 0 test that reloads the scene, a weapon base class, a second bullet layer, an autoload magazine, a `static var`.

## Stepwise Plan

1. **Stage 0.** The four files, the cleared icon, the constants, the guarded input map, the template-key erase, the ALWAYS root, the pausable `Arena`, the dark arena. Pause toggles on `Main`. Acceptance: the project launches, the arena is visible, the console has no parse or missing-resource errors, and `godot --headless --quit` is clean. That command is not claimed to prove reload, pause-unpause, or collision.
2. **Each later stage adds the one named script it needs**, spawned with `.new()` under `Arena`, reading constants, assigning its full layer and mask. Player, then the weapon child and the bullet (the reload enum is designed there, inside `weapon.gd`). Then enemies and waves, then cover, then the shop calling the weapon and the wave manager, then HUD. Between-wave shop does not reload the scene. Death and victory set `paused = false` and reload in the same call.
3. **A second weapon is after this prototype.** This prototype does not grow a type, a layer, or a global magazine for it.

## Expected Outcome

Stage 0 is still one scene, one scene script, and one constants class. The reload test has one writer for reload time and for the shot that reload chooses, a mask that cannot treat the player as a wall by default, a segment query that can actually bounce, and a pause key that can unpause. Those were holes that would have made a lost reload look like a physics bug. Nothing was added that a solo developer has to maintain besides consts, one child node, and a clearer owner for the gun they were already going to write.

## Rejected Alternatives

- **Autoload `config.gd` with `const` bases, `var` current stats, and `reset()` from `main._ready`.** Rejected. Autoloads are not replaced with the current scene, and their `_ready` does not run again. The run would keep shop upgrades unless every restart path called `reset()`. Node-owned copies reset because the scene is freed.
- **`static var` on `Config` for the three upgrades.** Rejected. Process-lifetime state in the constants file. Headless `--quit` would not show it. The shape forbids it anyway.
- **An autoload whose only job is to register input once.** Rejected. `has_action` in the script that already runs on load is the whole fix.
- **Hand-written `[input]` in `project.godot`, including hand-deleting WASD and Escape from the template actions.** Rejected. The spec requires `InputMap.add_action` and forbids hand-editing the input map. The overlapping keys are erased at runtime.
- **Guarding only `add_action` and always calling `action_add_event`.** Rejected. Exact match runs before device-id normalization, so events stack on every scene reload and one key press counts twice.
- **`InputMap.load_from_project_settings()` on reload.** Rejected. It clears the runtime map, restores the template keys, and does not contain the gameplay actions.
- **Reusing `ui_cancel` for pause, or leaving template WASD in place.** Rejected. One Esc event would take the GUI cancel path while the shop is focused, and WASD would move focus. Pause on a pausable node cannot unpause.
- **Entity `.tscn` files, empty copies of the nine deferred scripts, `camera.gd`, `Marker3D`, `NavigationRegion3D`.** Rejected. One minimal `main.tscn`. Code creates the nodes. The spawn is a `Vector3`. The acceptance load must not preload a missing script. A baked navigation region is another asset that can fail the headless check.
- **A weapon interface, resource database, event bus, or weapon base class.** Rejected. The out-of-scope note forbids them. The one gun is `weapon.gd` parented to the player.
- **A distinct collision layer for armor-piercing shots, or moving `world` back onto bit 1.** Rejected. Pierce and ricochet are per-shot behavior on the one player-bullet layer. Bit 1 is the engine default; putting `world` there turns a forgotten body into a wall the armor-piercing shot bounces off.
- **Storing mask integers beside the layer bits.** Rejected. The mask const is the OR expression. The evaluated numbers in this document are documentation.
- **`RigidBody3D` bullets, `Area3D` bullets, or a `RayCast3D` node.** Rejected. Solid physics cannot pierce, cap ricochets at two, spare cover, and delete raw shots with one setup. `Area3D` has no normal. `RayCast3D` defaults to layer 1 and is an extra node. The detector is `intersect_ray` with the table mask.
- **`hit_from_inside`, or an exclude list containing the shooter.** Rejected. The first reports a zero normal. The second duplicates the mask. Clearance and the explicit mask are the rules.
- **Naming the six layers in Project Settings as well as in `config.gd`.** Rejected. Two sources of truth.
- **Keeping `icon.svg` or a `default_env.tres`.** Rejected. Both are resources the acceptance command will try to load. The icon key is cleared and the svg is deleted. The environment is built in code.
- **A floor that is only a `PlaneMesh`.** Rejected. The visual plane stays. The `StaticBody3D` and box are what later movement stands on.
- **Pausing on death and reloading from a later paused frame.** Rejected. Pausable code does not run while paused. Restart is a synchronous clear-then-reload from code that is running, plus the `_ready` clear.

## Requirements Coverage

### Major requirements

| Requirement | Where this refinement fulfills it |
| --- | --- |
| Lock scene and script layout before game code: Stage 0 files, later files, how nodes get scripts. | Stage 0 file list and deferred-files table. Only `main.tscn` attaches a script. Later nodes are `.new()` of the named script. The weapon is a child of the player. Actors are parented under `Arena`. |
| `config.gd` is an autoload or a class of constants; starting numbers stay in that file; reload time, magazine size, and cover HP change at runtime; a scene reload restores HP, ammo, magazine, reload time, and cover HP. | Class of `const` only. The weapon recomputes reload time with `**` and magazine size with the additive formula. Cover bonus lives on the wave manager. Reload frees the scene. `_ready` clears `paused` and the mouse mode, which the scene reload does not reset. |
| Exact bits for `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`, and who collides with or detects whom. Bullets miss their own faction. Armor-piercing shots pierce enemies and bounce off walls and cover. Raw shots disappear on walls and cover. | Bit table with index 1 unused. Mask expressions. Friendly fire off in both directions. One player-bullet layer. Segment ray, two deflections, skin, clearance, no cover damage. |
| Arena from code, from scenes, or a hybrid. Only one minimal `main.tscn`. | One root scene, everything else built in `main.gd`, including `Arena`. |
| Godot 4, GDScript, explicit static types, no C#. | `main.gd` and `config.gd` only. |
| No external assets. Primitives and materials only. | `PlaneMesh`, `BoxMesh`, `BoxShape3D`, `StandardMaterial3D`, `Environment`, `DirectionalLight3D`, `Camera3D`. Icon svg removed. No `default_env.tres`. |
| Named paths under `res://scripts/` and `res://scenes/main.tscn`. | File list. |
| Build as many nodes as possible from code. | Arena node list. No extra scenes. |
| Every gameplay number, including layer numbers, lives in `config.gd`. No magic numbers in logic. | Constants tables. Masks are ORs of the layer consts. Light angles, bullet clearance, and bullet skin are consts. The power operator is `**`. |
| Register actions with `InputMap.add_action`. Do not hand-edit the input map. | Input section. Full `has_action` guard. Template overlaps erased at runtime from the events Godot stored. |
| The six physics layers are defined now and reused later. | Bit table. Index 1 stays unused so the six never share the engine default. |
| Weapon logic will be one enum state machine in `weapon.gd`. Do not design it here. | Deferred file. The player only asks whether a reload is in progress. The weapon alone polls fire and reload and stamps the bullet. |
| Stage 0 is the project, folders, `config.gd`, input, and a dark arena: floor, four walls, one directional light, weak environment, camera about 60° above the spawn. Launch shows the arena. Console clean. Headless: `godot --headless --quit`. | File list, arena construction, icon key cleared. The command is not treated as proof of reload. |
| Do not implement Stages 1–6. Do not add out-of-scope features. | Phased path. Stage 0 stops at input, pause toggle, and the arena. |
| Runners melee the player. Covers and walls block movement. Do not pick the AI method unless the matrix depends on it. | Player and enemy masks. Navigation deferred. Enemy-versus-enemy disputed, default off. |
| Camera angled top-down, no mouse yaw. WASD world-relative. Mouse aim hits the floor plane at player height. | Camera placement. Aim is a plane test, not the bullet ray. |
| Esc pauses with `get_tree().paused`, minimally. | `Main` is ALWAYS and toggles pause. `Arena` is pausable. Template Escape is removed from `ui_cancel`. Restart clears `paused` before reload, and `_ready` clears it again. |
| While reloading, speed is multiplied by `RELOAD_MOVE_SPEED_MULT`. | Const in `config.gd`. The player asks the weapon whether a reload is in progress and applies the const. The player does not copy reload time. |
| Between waves the cursor is free for the shop. | Mouse stays visible. `_ready` sets visible mode on every load. No capture. |
| Simplest design that lets one person test the interrupted-reload hypothesis in 3–4 weeks. | Four files. No autoload, no second scene, no stub, no weapon framework. Extra consts and the `Arena` node exist because without them the strong shot and the pause key fail. |

### Assumptions

- Enemy bullets stop on walls and do not ricochet or pierce. They damage the player and cover.
- Enemies do not block each other. Disputed. Default is the mask above.
- Mouse aim is a geometric plane test.
- Bullets are segment rays, not rigid bodies and not areas. Locked, because pierce, the normal, and the mask default depend on it.
- "Up to 2 times" means two deflections, then death on the next wall or cover impact, with no cover damage on any of those impacts. Locked in this refinement so a playtest can tell a working armor-piercing shot from a raw one.
- Provisional magnitudes are tuning literals. Their names and the rule that they live only in `config.gd` are locked. Spec coefficients are locked.
- The Godot project template contains `ui_*` actions bound to WASD and Escape. Gameplay does not read those actions. Runtime removes the overlapping key events. The file is not hand-edited.
- Shop prices and cover size are not known yet. They become consts when those stages start.
- `class_name Config` resolves because the project loads. The acceptance command is that launch.

### Confirmation

Every major requirement has a concrete place above. None of them requires an autoload, a second scene, a stub script, or a second-weapon abstraction. The open point is the enemy-versus-enemy mask bit, default off. Headless `--quit` is necessary for Stage 0 and is not sufficient proof of restart, input reload, or faction masks.
