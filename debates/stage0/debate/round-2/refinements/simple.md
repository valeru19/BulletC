# Simple Prototype — Round 2 Refinement

Stance: same four-file Stage 0. `config.gd` is still one class of constants. The new spec list is copied into that file under the names it already uses. The arena still adds only the geometry it reads. No shop prices. No second ricochet name. No new file, autoload, scene, or weapon type.

## Critique responses

### Extend (`extend-on-simple.md`)

Accepted. The deferred-file sentence that said `weapon.gd` "is not a seam for a second weapon" is removed. `player.gd` still parents one `weapon.gd`. That node still owns levels, reload time, magazine size, rounds in the magazine, reserve, and the bullet stamp. The shop still calls it. Cover bonus still lives on `wave_manager.gd`. That boundary is the only seam a later second weapon may use.

Not added, because the same critique forbids them and the out-of-scope list forbids them: a weapon type, a second script, a Stage 0 stub of `weapon.gd`, a second bullet layer, a global magazine, an interface, an event bus. Dropping the denial does not grow the design.

### Critic (`critic-on-simple.md`)

Accepted, on the five edge cases. They stay closed. No reload harness, no second scene, no unused bit 1, no seventh layer.

- Second `_ready` skips `add_action` and `action_add_event` together when `has_action` is already true. Template W, A, S, D, and Escape are erased by walking stored `ui_*` events. `project.godot` is not hand-edited. `load_from_project_settings()` is not called.
- Every `main._ready` sets `paused = false` and visible mouse mode before the arena is built. Death and victory reload from code that is still running. The root stays Inherit. The later pause reader is an Always child and is not an ancestor of actors.
- Floor and walls assign `collision_layer` and `collision_mask` as full integers, including mask 0. `set_collision_layer_value` and `set_collision_mask_value` stay forbidden.
- `application/config/icon` is cleared. `icon.svg` and `icon.svg.import` are deleted. `default_environment` is empty. `main.gd` preloads `config.gd` by path. `main.tscn` is editor-saved, or a path-only script reference with no hand-written uid.
- `MASK_PLAYER_BULLET` is 13 and omits the player. `MASK_ENEMY_BULLET` is 11 and omits the enemy. The detector stays deferred and must pass those masks.

The column disagreement is settled by `context/04-spec-numbers.md`, which arrived after that critique. The critic's default was the smaller column, with combat magnitudes and a ricochet const left unnamed. That default is rejected. The authority file says Stage 0 creates `config.gd` and those constants exist even when the arena does not read them. Their names and values are copied below and are not renamed.

Still rejected, in line with that same file and with the critic's refusal of invented names: shop price constants, upgrade-magnitude constants, bullet-skin, bounce-skin, clearance, and `AP_BOUNCE_MAX`. `AP_MAX_RICOCHETS = 2` is the only ricochet constant. Extend's other spellings (`RELOAD_TIME_MULT_PER_LEVEL`, `RELOAD_LEVEL_MAX`, `MAGAZINE_LEVEL_MAX`) are not adopted. Those upgrade magnitudes are not in the spec-number list. Stage 5 adds them to this same file. Stage 0 does not invent a spelling for them.

## Simplified Design

### Stage 0 file list

| Path | Role |
| --- | --- |
| `project.godot` | `run/main_scene` is `res://scenes/main.tscn`. No `[autoload]` entries. No gameplay keys added under `[input]`. Template `ui_*` entries may stay; overlapping keys are removed at runtime. No 3D physics layer names. `application/config/icon` cleared. `rendering/environment/defaults/default_environment` empty. Renderer and physics engine stay at the engine default. |
| `res://scenes/main.tscn` | The only scene. One node: `Node3D` named `Main`, with `res://scripts/main.gd` attached. No child nodes in the file. |
| `res://scripts/main.gd` | `extends Node3D`. Explicit static types. Clears pause and mouse capture, registers input, builds the arena. Preloads `res://scripts/config.gd` by path and reads constants from that preloaded script. |
| `res://scripts/config.gd` | `class_name Config`, `extends Object`. Constants only. |

Not in the project: `icon.svg`, `icon.svg.import`, `default_env.tres`, any hand-copied `.uid`, the `.godot` import cache as a source file.

Folders: `res://scripts/` and `res://scenes/`. Four source files. `class_name Config` is how later scripts name the class. The path preload is what a cold class cache still parses. The scene file attaches `main.gd` only. Later gameplay nodes are the script itself, created with `.new()` and `add_child`. No entity `.tscn`, no `set_script`, no stub. The root stays Inherit. Stage 0 does not set `process_mode` and does not create a container.

### Deferred files

Names only. Do not create them in Stage 0. `main.gd` must not reference them.

| File | Appears when | Owns |
| --- | --- | --- |
| `player.gd` | Player and movement | `CharacterBody3D`. `current_hp` copied from `PLAYER_MAX_HP`. Speed is `PLAYER_SPEED`. Creates one child, `weapon.gd`. Polls movement only. Asks the weapon whether a reload is in progress and multiplies speed by `RELOAD_MOVE_SPEED_MULT`. |
| `weapon.gd` | Shooting and the reload dilemma | The one gun, and the only seam a later second weapon may use. Levels, derived reload time and magazine size, rounds in the magazine, reserve. Applies shop purchases once Stage 5 has added the upgrade consts to `config.gd`. Polls fire and reload. Stamps each bullet. The enum state machine lives here and is not designed in this debate. |
| `bullet.gd` | Shooting | One shot. Reads the stamp. Uses the player-bullet or enemy-bullet mask. Reads `BULLET_SPEED` or `ENEMY_BULLET_SPEED`, `AP_DAMAGE` or `RAW_DAMAGE` or `SHOOTER_DAMAGE`, and `AP_MAX_RICOCHETS` for an armor-piercing player shot. Does not read the reload enum. The detector algorithm is chosen in the weapon debate. |
| `enemy_runner.gd` | Enemies | Melee runner. Reads `RUNNER_HP`, `RUNNER_SPEED`, `RUNNER_MELEE_DAMAGE`, `RUNNER_MELEE_COOLDOWN`. Movement uses `MASK_MOVE`. The melee check is Stage 3. No new layer. |
| `enemy_shooter.gd` | Enemies | Ranged shooter. Reads `SHOOTER_HP`, `SHOOTER_SPEED`, `SHOOTER_RANGE`, `SHOOTER_FIRE_INTERVAL`. Spawns bullets with the enemy-bullet mask and no ricochet. |
| `wave_manager.gd` | Waves and between-wave flow | Reads `WAVE_COUNT`, the wave-count consts, `SPAWN_INTERVAL`, and `AMMO_PER_KILL`. Spawns enemies and cover under the root. Holds `cover_hp_bonus` for the run. Applies the cover purchase once Stage 5 has added that const. Restores intact covers. Does not parent the gun. |
| `cover.gd` | Destructible cover | `StaticBody3D`. `current_hp` starts at `COVER_HP` plus the wave manager's bonus. |
| `shop.gd` | Shop between waves | Spends reserve by calling the weapon. Asks the weapon to apply a reload or magazine purchase. Asks the wave manager to apply the cover purchase. Does not write those fields and does not contain the formulas. |
| `hud.gd` | Juice and win/lose | Pause is not this script. Restart calls `reload_current_scene()` while the tree is still simulating. |

The shop receives two references from the wave manager that opens it: the player's weapon child, and the wave manager. The second reference is only the cover purchase. Two references, no event bus.

### config.gd shape

A class of constants. Not an autoload. Every value is a `const`. No `var`. No `static var`. Logic reads `Config.NAME` and does not assign to `Config`.

Godot does not free autoloads on `SceneTree.reload_current_scene()`. A `static var` lives for the process too. Node-owned copies die with the scene. There is no `reset()`.

`reload_current_scene()` frees the player, the weapon, covers, and the wave manager, then instances `main.tscn` again. New nodes copy the constants. `SceneTree.paused` and `Input.mouse_mode` survive the reload. Every `main._ready` sets `paused = false` and visible mouse mode. This prototype never captures the mouse. Death and victory do not pause first. They reload from code that is still running.

**Runtime upgrades.** The only runtime mutations are the Stage 5 shop: reload time −20% per level, max 2; magazine size +2, one level; cover bonus HP +1, with intact covers restored between waves. Those magnitudes are not in `04-spec-numbers.md`. Stage 0 does not invent consts for them. Stage 5 adds them to this same file. Until that stage, the weapon's starting reload time is `RELOAD_TIME`, the starting magazine is `MAG_SIZE`, reserve starts at `START_RESERVE`, and cover HP is `COVER_HP`.

When Stage 5 adds the consts, the writers stay as they are. `weapon.gd` copies the bases when it enters the tree, stores the levels, recomputes derived reload time and magazine size, and spends reserve. The power operator is `**`. GDScript `^` is bitwise XOR. `wave_manager.gd` holds `cover_hp_bonus`, starting at 0, and sets it from the Stage 5 cover-bonus const once. The assignment is not an increment. The shop calls those two nodes and does not write the fields. Between waves the scene stays loaded, so the purchased copies remain. A scene reload frees them.

**Spec constants.** Names and values from `04-spec-numbers.md`. Not renamed. Present in Stage 0 even though `main.gd` does not read them. No dummy reads are added to force a use.

| Const | Value |
| --- | --- |
| `PLAYER_MAX_HP` | `100` |
| `PLAYER_SPEED` | `6.0` |
| `RELOAD_MOVE_SPEED_MULT` | `0.5` |
| `MAG_SIZE` | `6` |
| `START_RESERVE` | `12` |
| `RELOAD_TIME` | `2.5` |
| `FIRE_INTERVAL` | `0.25` |
| `AP_DAMAGE` | `2` |
| `RAW_DAMAGE` | `1` |
| `AP_MAX_RICOCHETS` | `2` |
| `BULLET_SPEED` | `30.0` |
| `RUNNER_HP` | `2` |
| `RUNNER_SPEED` | `3.5` |
| `RUNNER_MELEE_DAMAGE` | `10` |
| `RUNNER_MELEE_COOLDOWN` | `1.0` |
| `SHOOTER_HP` | `2` |
| `SHOOTER_SPEED` | `2.0` |
| `SHOOTER_RANGE` | `12.0` |
| `SHOOTER_FIRE_INTERVAL` | `1.5` |
| `SHOOTER_DAMAGE` | `8` |
| `ENEMY_BULLET_SPEED` | `14.0` |
| `AMMO_PER_KILL` | `2` |
| `COVER_HP` | `3` |
| `SPAWN_INTERVAL` | `0.8` |

The same section states three waves and their contents, without giving those counts a name. They are consts so the numbers live in this file:

| Const | Value | Spec line |
| --- | --- | --- |
| `WAVE_COUNT` | `3` | 3 waves |
| `WAVE_1_RUNNERS` | `6` | Wave 1: 6 runners |
| `WAVE_2_RUNNERS` | `6` | Wave 2: 6 runners |
| `WAVE_2_SHOOTERS` | `2` | Wave 2: 2 shooters |
| `WAVE_3_RUNNERS` | `8` | Wave 3: 8 runners |
| `WAVE_3_SHOOTERS` | `4` | Wave 3: 4 shooters |

Wave 1 has no shooter count in the spec. There is no `WAVE_1_SHOOTERS` const. Zero is the absence of that const, not a invented `0`.

**Geometry Stage 0 actually reads.** Not in the spec. One set, already enough for the dark box. A later change replaces the literal here only.

| Const | Value | Read by |
| --- | --- | --- |
| `PLAYER_SPAWN` | `Vector3(0, 0, 0)` | Camera target. Feet on the floor. No `Marker3D`. |
| `ARENA_HALF_EXTENT` | `20.0` | Floor is 40×40. Wall length uses the span. |
| `WALL_HEIGHT` | `3.0` | Walls rise from y = 0. |
| `WALL_THICKNESS` | `1.0` | Wall boxes. Corner overlap. |
| `FLOOR_THICKNESS` | `1.0` | Floor box. Top at y = 0. |
| `CAMERA_DISTANCE` | `24.0` | Distance along the view line. Height is `distance * sin(pitch)`. Back offset is `distance * cos(pitch)`. |
| `CAMERA_PITCH_DEGREES` | `60.0` | Elevation above the horizontal, looking down at the spawn. |
| `BACKGROUND_COLOR` | `Color(0.02, 0.02, 0.025)` | Environment background. |
| `AMBIENT_COLOR` | `Color(0.25, 0.25, 0.3)` | Ambient color. |
| `AMBIENT_ENERGY` | `0.35` | Weak environment. |
| `SUN_ENERGY` | `0.85` | The one directional light. |
| `SUN_YAW_DEGREES` | `45.0` | Light crosses the arena. |
| `SUN_PITCH_DEGREES` | `-40.0` | Downward. |
| `FLOOR_COLOR` | `Color(0.08, 0.08, 0.09)` | Floor material. |
| `WALL_COLOR` | `Color(0.14, 0.14, 0.16)` | Wall material. |

Layer and mask constants live in this file too. They are below. Action-name strings do not. They are not gameplay numbers.

Not in the file: shop prices, reload-scale, reload max level, magazine bonus, magazine max level, cover bonus HP, cover size, a bullet-skin const, a bounce-skin const, a clearance const, `AP_BOUNCE_MAX`. `AP_MAX_RICOCHETS` is the ricochet cap. Armor-piercing shots ricochet off walls and cover that many times and do not damage cover.

### Collision layers and mask table

Godot 4 stores a layer as a bit: 1-based layer `n` has value `1 << (n - 1)`. Stage 0 and later code assign `collision_layer` and `collision_mask` as the full value and overwrite the engine default. They do not call `set_collision_layer_value` or `set_collision_mask_value`. Those calls leave every other bit, and they take a layer index, so a bit value such as 16 would enable layer 16.

Spec list order is the bit order. Index 1 is `world`. A new `CollisionObject3D` is layer 1 and mask 1. A body that skips the full replace is already `world`, and the player-bullet mask includes `world`, so it is reported as a wall. The floor assigns both integers even though its default layer is already bit 1.

Object A detects object B only when B's layer is in A's mask. Friendly fire is off in both directions. Static floor, walls, and cover scan nothing.

| Name | 1-based index | Bit value |
| --- | --- | --- |
| `LAYER_WORLD` | 1 | 1 |
| `LAYER_PLAYER` | 2 | 2 |
| `LAYER_ENEMY` | 3 | 4 |
| `LAYER_COVER` | 4 | 8 |
| `LAYER_PLAYER_BULLET` | 5 | 16 |
| `LAYER_ENEMY_BULLET` | 6 | 32 |

Mask constants are the OR of those layer consts. The integer is the value of that expression, not a second literal.

| Scanner | Mask constant | Expression | Evaluates to | Scans |
| --- | --- | --- | --- | --- |
| world (floor and walls) | none | `0` | 0 | Nothing. It only gets scanned. |
| cover | none | `0` | 0 | Nothing. It only gets scanned. |
| player | `MASK_MOVE` | `LAYER_WORLD \| LAYER_COVER` | 9 | Floor, walls, cover. |
| enemy | `MASK_MOVE` | `LAYER_WORLD \| LAYER_COVER` | 9 | Floor, walls, cover. |
| player bullet | `MASK_PLAYER_BULLET` | `LAYER_WORLD \| LAYER_ENEMY \| LAYER_COVER` | 13 | Walls and floor, enemies, cover. Not the player. |
| enemy bullet | `MASK_ENEMY_BULLET` | `LAYER_WORLD \| LAYER_PLAYER \| LAYER_COVER` | 11 | Walls and floor, the player, cover. Not enemies. |

Not in any mask: either bullet layer, or the scanner's own faction. Bullets do not scan bullets. Player and enemy do not scan each other.

What the lock gives later stages, without picking their algorithms:

- Walls, floor, and cover block the player and enemies. Factions do not block each other. Enemies do not block other enemies. Runners still melee the player. That check is Stage 3 and gets no layer. If a playtest needs bodies to separate, Stage 3 edits `MASK_MOVE` in this file.
- A bullet is a detector, not a blocking body. `CharacterBody3D` and `RigidBody3D` on these masks stop on the first solid and make pierce a physics accident. Area versus ray is not chosen. Both can use `MASK_PLAYER_BULLET` or `MASK_ENEMY_BULLET`. A query left on the default all-layer mask is not using the table.
- One `LAYER_PLAYER_BULLET` covers raw and armor-piercing. The weapon writes the kind onto the shot. On an enemy: both kinds can damage; armor-piercing stays alive; a raw shot ends. On world or cover: a raw shot ends with no cover damage; armor-piercing ricochets up to `AP_MAX_RICOCHETS` and never damages cover. The layer tells cover from world so enemy shots can damage cover and not walls.
- Enemy shots damage the player and cover, then end. They end on world with no ricochet and no pierce.
- Aim is a ray from the camera through the cursor, intersected with the horizontal plane at player height. No collision layer.

Navigation is not chosen. No `NavigationRegion3D` in Stage 0. Project Settings layer names are omitted.

### Arena construction

`_ready` order: `paused = false`; mouse mode visible; strip overlapping template keys; register gameplay actions if they are absent; build. The root's `process_mode` is not assigned. Sizes, colors, energies, and light angles come from `Config`. Combat consts are not read here.

Nodes created with `.new()`, parented to `Main`:

1. `WorldEnvironment` with an `Environment` created in code. Background is `BACKGROUND_COLOR`. Ambient source is a color (`AMBIENT_COLOR`, `AMBIENT_ENERGY`). No sky resource and no texture.
2. `DirectionalLight3D`. Yaw `SUN_YAW_DEGREES`, pitch `SUN_PITCH_DEGREES`, energy `SUN_ENERGY`. Shadows off.
3. `Camera3D`, `current = true`. It sits on the +Z side of `PLAYER_SPAWN`, at `CAMERA_PITCH_DEGREES` above the horizontal, `CAMERA_DISTANCE` along that view line, and looks at `PLAYER_SPAWN`. Yaw is fixed. It does not follow the mouse. Stage 0 has no player. Stage 1 moves this same camera in translation only. No `camera.gd`. Movement stays on world X/Z.
4. Floor: one `StaticBody3D`. `collision_layer` is `LAYER_WORLD`. `collision_mask` is 0. Both assigned as the full value. Child `CollisionShape3D` with a `BoxShape3D` of size `(extent * 2, FLOOR_THICKNESS, extent * 2)`, top at y = 0, so the body origin is half the thickness below the walk plane. Child `MeshInstance3D` with a `BoxMesh` of that size, the same origin, and a `StandardMaterial3D` set to `FLOOR_COLOR`.
5. Four walls, one `StaticBody3D` each. Same layer and mask as the floor. Each has a `CollisionShape3D` / `BoxShape3D` and a `MeshInstance3D` / `BoxMesh` with `WALL_COLOR`. Height is `WALL_HEIGHT`, rising from y = 0. Thickness is `WALL_THICKNESS`. Each wall's length is the arena span plus the thickness, so the corners meet.

No player, no cover, no HUD, no spawn marker. Materials and the environment are created in code. No `.tres`, no imported mesh.

### Pause

Stage 0 registers `pause` and does not toggle it. The root stays Inherit. When pause is implemented, still inside `main.gd`: a child `Node`, `PROCESS_MODE_ALWAYS`, not a parent of the player, enemies, bullets, or cover. That node is the only reader of `pause`. It toggles `SceneTree.paused`. Actors stay children of `Main` and freeze. `main._ready` still clears `paused` and the mouse mode on every load, including Stage 0.

### Input registration

Registration runs in `main.gd` `_ready`. There is no input autoload. The `[input]` section is not hand-edited. Action names are strings in this function only. `config.gd` does not copy them.

| Action | Control | Meaning |
| --- | --- | --- |
| `move_forward` | W | World −Z |
| `move_back` | S | World +Z |
| `move_left` | A | World −X |
| `move_right` | D | World +X |
| `fire` | left mouse button | Fire. The weapon polls it. The same action interrupts a reload. |
| `reload` | R | Start reload. The weapon polls it. |
| `pause` | Escape | The Always child toggles `SceneTree.paused`, once that child exists. Stage 0 only registers the name. |

Aim is not an action. The player polls movement. The weapon polls fire and reload. Only the pause node reads pause.

`InputMap` is process-global. `reload_current_scene()` runs `_ready` again and does not clear the map. `add_action` errors when the name exists, and GDScript continues. `action_add_event` returns only on an exact event match, and it rewrites device 0 to the keyboard or mouse id after that check, so a second device-0 event stacks. Headless `--quit` runs `_ready` once. The guard is still the whole registration.

Every `_ready`:

1. For `ui_up`, `ui_down`, `ui_left`, `ui_right`, and `ui_cancel`, walk `action_get_events`. Erase a stored event whose physical keycode or keycode is W, A, S, D, or Escape. Leave arrows, Enter, and non-key events. After the first run the walk erases nothing. The file is not hand-edited.
2. If `InputMap.has_action` is already true for a gameplay name, skip both `add_action` and `action_add_event` for that name.

Scripts are not `@tool`. Gameplay code never calls `InputMap.load_from_project_settings()`. WASD is world axes. The camera basis is not the movement basis.

### Acceptance

`godot --headless --quit` with `run/main_scene` set, after the icon path is clear and `icon.svg` is gone. Startup loads `main.tscn`, parses `config.gd` through the path preload, runs `_ready`, builds primitives and an `Environment`, and exits. That command does not reload the scene and does not prove pause, restart, or faction masks. Those hold by the rules above. No test harness is added.

## Reductions Made

- Removed the denial that `weapon.gd` is a seam. Ownership sentences are unchanged. Safe: no type, file, layer, or stub was added. The out-of-scope list already limits a second weapon to that one named script, and this prototype still does not build the second weapon.
- Removed the reservation protocol for the numbers in `04-spec-numbers.md`. They are consts in the Stage 0 file, unread by the arena. Safe: still one file, still no logic script full of literals, and `main.gd` does not gain dummy reads. The path preload parses them.
- Removed Stage 0 consts for the shop upgrade magnitudes that the round 2 proposal had locked (`0.8`, max 2, magazine +2, one magazine level, cover +1). Safe: Stage 0 has no shop. `04-spec-numbers.md` says those magnitudes are not in the list and Stage 5 adds them to this file. Inventing a spelling now only creates a name the next debate would have to keep. Neither `RELOAD_TIME_PER_LEVEL_SCALE` nor extend's `RELOAD_TIME_MULT_PER_LEVEL` is in the file.
- Removed `AP_MAX_RICOCHETS` from the banned-name list. It is in the file, value `2`. `AP_BOUNCE_MAX` stays out. One ricochet const.
- Did not add a reload harness, a container, an unused collision bit, a second scene, a fifth source file, or a weapon stub. The critic asked for none of those.

### Remaining Justifications

- The input guard, the template-key walk, the `_ready` pause and mouse clears, the full layer assign, the path preload, and the cleared icon stay. The critic closed those five cases and said not to re-prove them. Each one is the smallest fix for a real engine behavior: `add_action` errors, device-0 events stack, `paused` survives reload, a fresh body is layer 1 and mask 1, a non-empty icon path opens a file.
- Geometry consts stay, even though `04-spec-numbers.md` does not list them. The arena reads every one of them. A literal in `main.gd` would break the one-file number rule. No geometry const was added that the arena does not read. There is no camera-yaw const: the camera sits on +Z and looks at the spawn.
- Combat consts stay in the file even though `main.gd` does not read them. `04-spec-numbers.md` requires that. The critic's smaller column is the point this refinement refuses.
- Mask `0` on floor, walls, and cover stays an empty mask, not a fourth mask const. It is the absence of bits. The three scanner masks are the ORs.
- The Always pause leaf stays later, inside `main.gd`. Shipping Always on the root in Stage 0 would make the first real pause fail to pause. A container whose only job is to undo that flag is still unnecessary.
- Factions still do not body-block. `MASK_MOVE` is world and cover. Melee is Stage 3. Body-blocking now would turn the reload test into a pinning problem the spec does not ask for.

## Stepwise Plan

1. **Stage 0.** The four files. Icon cleared. Every spec const and the wave counts above. The geometry set above. The six layer bits and three mask expressions. Guarded input. Template-key erase. Dark arena. Root left on Inherit. Pause registered and not toggled. Acceptance is launch, a visible dark arena, a clean console, and `godot --headless --quit`. That command is not proof of reload.
2. **Later stages add the one named script they need**, spawned with `.new()` under the root, reading `Config` consts, assigning the full layer and mask. Player, then the weapon child and the bullet. The reload enum is designed inside `weapon.gd`. The detector is designed there, using the masks and `AP_MAX_RICOCHETS`. Then enemies and waves, then cover, then the shop, then HUD. The Always pause child is created in `main.gd` in the stage that implements pause. Between-wave shop does not reload the scene. Death and victory reload while the tree is simulating.
3. **Stage 5** adds shop prices and the upgrade-magnitude consts to this same `config.gd`. The weapon and the wave manager apply them. The shop only calls them. No second config file.
4. **A second weapon is after this prototype.** It uses the `weapon.gd` seam. This prototype does not grow a type, a layer, or a global magazine for it.

## Expected Outcome

One person can type Stage 0 from this file alone: four paths, one const class, six bits, three masks, seven actions, five bodies. The spec numbers are already spelled, so the weapon stage does not invent `MAG_SIZE` or a second ricochet name. The shop stage adds only the prices and upgrade magnitudes that are still absent. Nothing in Stage 0 exists to maintain except the consts and the arena the acceptance command shows.

## Rejected alternatives

- **Autoload `config.gd` with `var` current stats and `reset()`.** Autoloads survive `reload_current_scene()`. Node-owned copies die with the scene. Two restart mechanisms are one too many.
- **Leaving the spec combat numbers out of Stage 0 until a script reads them.** `04-spec-numbers.md` puts them in the file Stage 0 creates. A reservation list is a second protocol on top of the const class.
- **`AP_BOUNCE_MAX`, or any rename of `AP_MAX_RICOCHETS`.** The spec name is `AP_MAX_RICOCHETS` and the value is `2`. A second name is two caps for one rule.
- **Bullet-skin, bounce-skin, and clearance consts.** The spec does not name them. The detector debate can add one const to this file if a script would otherwise hide a literal. This debate does not invent the name.
- **Shop price consts, and Stage 0 spellings for the −20% scale, the level caps, the magazine bonus, and the cover bonus.** Those magnitudes are not in the spec-number list. Stage 5 adds them here. Locking either agent's spelling now is an invented name.
- **`WAVE_1_SHOOTERS = 0`.** The spec does not state a shooter count for wave 1.
- **A weapon interface, a stub `weapon.gd`, or a second bullet layer, as the price of calling `weapon.gd` a seam.** The seam is the deferred script the spec already names. The denial sentence was the only change extend asked for.
- **Leaving bit 1 unused.** Spec order puts `world` on bit 1. The full assign is the guard. The hole was a second guard.
- **Player and enemy masks that scan each other.** Covers and walls block movement. Melee does not have to be `move_and_slide` against the other body.
- **Always on the root, plus a pausable container.** The container existed only to cancel the root flag. The later Always node is a leaf.
- **Keeping `icon.svg`.** Clear the key and delete the file.
- **Relying on `class_name` alone for the headless parse.** A cold global-class cache skips the file. The path preload is the parse.
- **Not erasing template WASD and Escape, or hand-editing `[input]`.** The spec forbids the file edit. Leaving Escape on `ui_cancel` makes pause and GUI cancel the same key.
- **The shop writing `reload_time` and `magazine_size`.** The weapon applies the formulas. The shop calls it.
- **Locking ray versus area in Stage 0.** The masks and `AP_MAX_RICOCHETS` are enough. The bullet is not a solid body.
- **A `PlaneMesh` floor over a separate box.** One `BoxMesh` matches the `BoxShape3D`.
- **`InputMap.load_from_project_settings()` on reload, guarding only `add_action`, or reusing `ui_cancel` for pause.** The second stacks events or restores the template keys. Pause is the `pause` action.
- **Naming the six layers in Project Settings as well as in `config.gd`.** Two sources of truth.
- **Pausing on death, then reloading from a paused frame.** Pausable code does not run while paused.
- **A reload test harness.** The critic's five cases are already specified. Headless `--quit` stays the Stage 0 command.

## Requirements Coverage

### Major requirements

| Requirement | Where this refinement fulfills it |
| --- | --- |
| Lock scene and script layout before game code. | Stage 0 file list and deferred-files table. Only `main.tscn` attaches a script. Later nodes are `.new()` of the named script. |
| `config.gd` is an autoload or a class of constants. Starting numbers stay in that file. Reload time, magazine size, and cover HP change at runtime. A scene reload restores HP, ammo, magazine, reload time, and cover HP. | Class of `const` only. Every named spec number is in the file now, including `RELOAD_TIME`, `MAG_SIZE`, `START_RESERVE`, `PLAYER_MAX_HP`, and `COVER_HP`. Upgrade magnitudes are added to this file in Stage 5. The weapon recomputes them. Cover bonus lives on the wave manager. Reload frees the scene. `_ready` clears `paused` and the mouse mode. |
| Exact bits and the mask matrix. Bullets miss their owner. Armor-piercing shots pierce enemies and bounce off walls and cover. Raw shots disappear on walls and cover. | Bits 1, 2, 4, 8, 16, 32. Masks 9, 13, 11. One player-bullet layer. Stamp plus `AP_MAX_RICOCHETS`. Detector deferred. Bullets are not blocking bodies. |
| Arena from code, scenes, or a hybrid. Only one minimal `main.tscn`. | One root scene. Arena built in `main.gd`. |
| Godot 4, GDScript, explicit static types, no C#. | `main.gd` and `config.gd` only. |
| No external assets. | Primitives, `StandardMaterial3D`, `Environment`, light, camera. Icon svg removed. |
| Named paths under `res://scripts/` and `res://scenes/main.tscn`. | File list. |
| Build as many nodes as possible from code. | Arena node list. |
| Every gameplay number, including layer numbers, lives in `config.gd`. | Spec table, wave-count table, geometry table, layer table. Masks are ORs. Shop prices are absent because the spec-number file says Stage 5 adds them. |
| Register actions with `InputMap.add_action`. Do not hand-edit the input map. | Input section. `has_action` skips both calls. Template overlaps erased at runtime. |
| The six physics layers are defined now. | Bit table in spec list order. |
| Weapon logic will be one enum state machine in `weapon.gd`. Do not design it here. | Deferred file. The player only asks whether a reload is in progress. |
| Stage 0 is the project, folders, `config.gd`, input, and a dark arena. Headless: `godot --headless --quit`. | File list, arena construction, icon cleared, config preloaded by path. |
| Do not implement Stages 1–6. Do not add out-of-scope features. | Stepwise plan. No shop, no second weapon, no menus, no audio, no saves. |
| Runners melee the player. Covers and walls block movement. Do not pick the AI method. | `MASK_MOVE` is world and cover. |
| Camera about 60°, no mouse yaw. WASD world-relative. Mouse aim hits the floor plane at player height. | Camera placement. `CAMERA_PITCH_DEGREES` is 60. Aim is a plane test. |
| Esc pauses with `get_tree().paused`, minimally. | `pause` is registered. The later reader is an Always child. The root stays Inherit. Template Escape is removed from `ui_cancel`. |
| While reloading, speed is multiplied by `RELOAD_MOVE_SPEED_MULT`. | Const value `0.5`. The player applies it when a reload is in progress. |
| Between waves the cursor is free. | Mouse stays visible. `_ready` sets visible mode on every load. |
| Simplest design that tests the interrupted-reload hypothesis. | Four files. The spec list is data in the const class, not a new subsystem. |

### Assumptions

- Enemy bullets stop on walls and do not ricochet or pierce. They damage the player and cover.
- Enemies do not block the player or each other. `MASK_MOVE` is the expression a later playtest can edit.
- Mouse aim is a geometric plane test.
- Bullets are detectors. Area versus ray is not assumed.
- The wave-count identifiers above are the counts from the spec prose. They do not rename a name the spec already gave.
- Geometry magnitudes are the one set the arena reads. Spec coefficients in the named table are locked. Shop prices and upgrade magnitudes are not locked.
- The Godot project template contains `ui_*` actions bound to WASD and Escape. Runtime removes the overlapping key events. The file is not hand-edited.
- Cover size is not known. It is not a Stage 0 geometry read. The stage that builds cover adds that const to this file if the mesh would otherwise hide a literal.
- `class_name Config` is how later scripts name the file. Stage 0's headless parse is the path preload.

### Confirmation

Every major requirement has a place above. The extend critique is accepted as a sentence change. The critic's five cases stay closed without a harness. The spec-number file fills the const class. Nothing is left disputed. Headless `--quit` is necessary for Stage 0 and is not sufficient proof of restart, input reload, or faction masks.
