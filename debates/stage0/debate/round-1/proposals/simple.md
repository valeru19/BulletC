# Simple Prototype — Round 1 Proposal

Stance: the smallest Godot 4 structure that still meets the written Stage 0 spec and leaves an obvious file for each later script. One gun, one arena, one run. The thing under test is whether it is fun to lose a round because a reload was interrupted. Anything that does not help a solo developer test that in 3–4 weeks is out.

## Core Idea

Four source files. `config.gd` is a `class_name` of constants and is not an autoload. Run mutations (reload time, magazine size, cover bonus HP, plus HP and ammo) live on the gameplay nodes that later stages already have to create. `reload_current_scene()` frees those nodes, so a new run starts from the constants with no reset function. `main.tscn` is a root `Node3D` plus `main.gd`. That script registers input once and builds the dark arena from primitives. Collision layers are six bitmask constants and one mask table. There is one weapon script later, no weapon interface, and no second bullet layer.

## Minimal Architecture

### Stage 0 file list

Exact paths that exist when Stage 0 is done:

| Path | Role |
| --- | --- |
| `project.godot` | Project file. `run/main_scene` is `res://scenes/main.tscn`. No `[autoload]` entries. No gameplay keys under `[input]`. No 3D physics layer names. Renderer and physics engine stay at the engine default. |
| `res://scenes/main.tscn` | The only scene. One node: `Node3D` named `Main`, with `res://scripts/main.gd` attached. No child nodes in the file. |
| `res://scripts/main.gd` | `extends Node3D`. Registers input, then builds the arena. Explicit static types. |
| `res://scripts/config.gd` | `class_name Config`, `extends Object`. Constants only. |

Folders: `res://scripts/` and `res://scenes/`. Nothing else.

`config.gd` extends `Object`, so it is not a `Node` and cannot be added to the autoload list without changing its base type. `main.gd` reads it as the global class `Config`. The Stage 0 acceptance command loads `main.tscn`, which references both scripts, so `godot --headless --quit` parses them. `main.gd` does not preload any script that does not exist yet.

How nodes get scripts: the scene file attaches `main.gd` and only `main.gd`. Every later gameplay node is the script itself (`class_name`, `extends` the node type it is) created with `.new()` and `add_child`. No entity `.tscn`, no `set_script` indirection, no stub created ahead of the stage that needs it.

### Deferred files

Names only. Do not create them in Stage 0, empty or otherwise. `main.gd` must not reference them.

| File | Appears when that stage starts | Owns |
| --- | --- | --- |
| `player.gd` | Player and movement | `CharacterBody3D`. Current HP, initialized from `Config.PLAYER_HP`. |
| `weapon.gd` | Shooting and the reload dilemma | The one gun. Magazine size, reload time, upgrade levels, rounds in the magazine, reserve ammo. The later enum state machine lives here and is not designed in this debate. |
| `bullet.gd` | Shooting | Detector for one shot. Raw versus armor-piercing is data on that shot, not a second script or a second layer. |
| `enemy_runner.gd` | Enemies | Melee runner. |
| `enemy_shooter.gd` | Enemies | Ranged shooter. |
| `wave_manager.gd` | Waves and between-wave flow | Spawns enemies and cover, restores intact covers, holds `cover_hp_bonus` for the run. |
| `cover.gd` | Destructible cover | `StaticBody3D`. Current HP of that piece. |
| `shop.gd` | Shop between waves | Spends reserve ammo and writes the three run upgrades onto `weapon.gd` and `wave_manager.gd`. |
| `hud.gd` | Juice and win/lose | Pause display and end-of-run presentation. |

`main.gd` (this stage) or `wave_manager.gd` (later) is the parent that calls `.new()`. The shop receives the weapon and the wave manager by direct reference from whoever opens it. Two references, no event bus.

### config.gd shape

**Autoload versus class.** A class of constants. Not an autoload.

Godot 4 does not free autoloads on `SceneTree.reload_current_scene()`, and an autoload `_ready` runs once per process. The same is true of a `static var`: it lives for the process, not for the scene. Defeat and victory restart the run by reloading the scene. Starting HP, ammo, magazine size, reload time, and cover HP must come back. If those current values sit on an autoload or a static variable, they survive the reload unless some other call remembers to reset them. That call is a second mechanism the spec does not need.

**const versus var.** Every value in `config.gd` is a `const`. No `var`. No `static var`.

The file holds authored starting numbers, layer bits, action names, and the shop coefficients the spec already states. Logic reads `Config.NAME`. It does not assign to `Config`.

**Where runtime upgrades live.** The spec's only runtime mutations of those numbers are the Stage 5 shop: reload time −20% per level, max 2 levels; magazine size +2, one level; cover bonus HP +1, and intact covers are restored between waves. Those current values are instance variables on nodes that belong to the current scene:

- `weapon.gd`: `reload_time` starts at `Config.RELOAD_TIME` and becomes `Config.RELOAD_TIME * (Config.RELOAD_TIME_PER_LEVEL_SCALE ^ level)` for level 0..2. `magazine_size` starts at `Config.MAGAZINE_SIZE` and becomes `Config.MAGAZINE_SIZE + Config.MAGAZINE_BONUS * level` for level 0..1. Reserve ammo and the rounds currently in the magazine start from `Config.RESERVE_AMMO` and `Config.MAGAZINE_SIZE`. The shop spends reserve and writes the upgraded copies here. Interrupting a reload reads the same weapon.
- `wave_manager.gd`: `cover_hp_bonus` starts at 0. The shop adds `Config.COVER_HP_BONUS` once. Restored and newly spawned intact covers use `Config.COVER_HP + cover_hp_bonus`. This variable sits on the wave manager because that node already lives for the whole run and already restores covers between waves. The shop UI does not stay in the tree during combat.
- `cover.gd`: `current_hp` of that body, initialized from the formula above. This is per-piece damage, not a second config.
- `player.gd`: `current_hp` starts at `Config.PLAYER_HP`.

Between waves the scene stays loaded, so the weapon and the wave manager keep the purchased copies. That is the persistence the shop needs.

**How scene reload resets them.** `reload_current_scene()` frees the current scene, including the player, the weapon, covers, and the wave manager, then instances `main.tscn` again. The new nodes initialize from the constants. There is no `reset()` on `Config`, because `Config` has no mutable state. The future restart call site (hud or death, not Stage 0) sets `SceneTree.paused = false` and then reloads. `paused` lives on the tree, outside the scene, so a reload during pause would otherwise come back still paused.

**Constants the file must contain.** Names and const-ness are locked. Coefficients taken from the spec are locked. Magnitudes the spec does not quantify are provisional tuning literals: Stage 0 may paste them, and any later change replaces the literal in this file only.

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
| `AP_MAX_RICOCHETS` | `2` |

Provisional literals, same file, same rule:

| Const | Provisional value | Why it is here |
| --- | --- | --- |
| `PLAYER_HP` | `100` | Restart restores starting HP. |
| `MAGAZINE_SIZE` | `6` | Shop and restart. |
| `RESERVE_AMMO` | `24` | Shop spends it; restart restores it. |
| `RELOAD_TIME` | `1.2` | Seconds. Shop scales this. |
| `MOVE_SPEED` | `6.0` | Base the reload multiplier applies to. |
| `RELOAD_MOVE_SPEED_MULT` | `0.6` | Spec: while reloading, speed is multiplied by this. |
| `COVER_HP` | `3` | Shop bonus adds to this. |
| `PLAYER_SPAWN` | `Vector3(0, 0, 0)` | Camera target. Stage 1 spawns the player here. No `Marker3D`. |
| `ARENA_HALF_EXTENT` | `20.0` | Floor is 40×40. |
| `WALL_HEIGHT` | `3.0` | Above later bullet height so walls can stop shots. |
| `WALL_THICKNESS` | `1.0` | |
| `FLOOR_THICKNESS` | `1.0` | Collision box under the visual plane. Top at y = 0. |
| `CAMERA_DISTANCE` | `24.0` | Along the view line. Height is `distance * sin(pitch)`, back offset is `distance * cos(pitch)`. |
| `BACKGROUND_COLOR` | `Color(0.02, 0.02, 0.025)` | |
| `AMBIENT_COLOR` | `Color(0.25, 0.25, 0.3)` | |
| `AMBIENT_ENERGY` | `0.35` | Weak environment. |
| `SUN_ENERGY` | `0.85` | One directional light, dark but readable. |
| `FLOOR_COLOR` | `Color(0.08, 0.08, 0.09)` | |
| `WALL_COLOR` | `Color(0.14, 0.14, 0.16)` | Slightly lighter than the floor so the box reads. |

Any further gameplay number (damage, fire interval, enemy HP, wave contents) is a new `const` in this same file in the stage that first uses it. It is not a literal in a logic script and not a second config file.

Action-name constants and layer constants are listed in the sections below. They live in this file too.

### Collision layers and mask table

Godot 4 stores a layer as a bit: 1-based layer `n` has value `1 << (n - 1)`. `collision_layer` and `collision_mask` take that bitmask. `set_collision_layer_value` / `set_collision_mask_value` take the 1-based index, 1..32, not the bit value. Stage 0 and later code assign the full bitmask properties and overwrite the engine default (layer 1 and mask 1 on every new body). They do not OR a bit onto the default. World occupies bit 1, so a forgotten default body would be treated as world.

Documented detection rule (Godot 4 `CollisionObject3D`): object A detects object B only when B's layer is in A's mask. The older mental model is an OR of both directions. This table satisfies both for the contacts that must not happen: friendly fire is off in both directions, so neither rule reports a hit. Contacts that must happen are expressed on the scanner's mask, which is what the current docs require. Static floor, walls, and cover scan nothing; the mover or the bullet scans them. That matches the official 3D tutorial, where the ground mask is cleared and the character scans the world.

Bit constants in `config.gd`:

| Name | 1-based index | Bit value |
| --- | --- | --- |
| `world` | 1 | 1 |
| `player` | 2 | 2 |
| `enemy` | 3 | 4 |
| `cover` | 4 | 8 |
| `player_bullet` | 5 | 16 |
| `enemy_bullet` | 6 | 32 |

Mask constants, also in `config.gd`, as the OR of those bits:

| Scanner | Mask bits | Integer | Scans |
| --- | --- | --- | --- |
| `world` (floor and walls) | none | 0 | Nothing. It only gets scanned. |
| `cover` | none | 0 | Nothing. It only gets scanned. |
| `player` | world, enemy, cover | 13 | Floor, walls, cover, enemies. |
| `enemy` | world, player, cover | 11 | Floor, walls, cover, the player. |
| `player_bullet` | world, enemy, cover | 13 | Walls/floor, enemies, cover. |
| `enemy_bullet` | world, player, cover | 11 | Walls/floor, the player, cover. |

Not in any mask: `player_bullet` does not scan `player`, and `player` does not scan `player_bullet`. `enemy_bullet` does not scan `enemy`, and `enemy` does not scan `enemy_bullet`. Bullets do not scan bullets. Nobody scans their own layer except where the table says so (nobody does).

What that gives the later stages, without designing their algorithms:

- Walls and floor block the player and enemies. Cover blocks both. Runners melee by contact: each body scans the other, so `move_and_slide` stops both directions. No melee layer and no melee area.
- Bullets are detectors (`Area3D`, or a `Node3D` moved in code that queries the same mask). They are not `RigidBody3D`. A solid body that scans enemies would stop on them, which breaks armor-piercing pierce, and physics bounce cannot express "at most two ricochets, no cover damage, raw shots delete on impact."
- One `player_bullet` layer covers raw and armor-piercing. The shot's type is data on `bullet.gd`. On an enemy: both types can damage; armor-piercing stays alive and keeps its direction (pierce); a raw shot ends. On world or cover: a raw shot ends; armor-piercing ricochets up to `AP_MAX_RICOCHETS` and never damages cover, including the impact that ends it after the second bounce. The layer tells cover from world so enemy shots can damage cover and not walls.
- Enemy shots damage the player and cover, then end. They end on world without ricochet and without piercing. The spec gives ricochet and pierce to armor-piercing player shots only.
- Aim is not a physics query. The spec's mouse aim is a ray from the camera through the cursor intersected with the horizontal plane at player height. That plane test uses no collision layer, so the thin floor box cannot make aiming miss.

**Disputed, with the simpler default:** whether enemies scan the enemy layer. Default: they do not (mask stays 11). The spec requires covers and walls to block movement, and requires runners to meet the player. It does not require enemies to block each other. Leaving the bit off avoids crowd-physics stuck cases in the same week as the reload test. If stacked runners make melee unreadable, Stage 3 turns that one bit on in `config.gd`. No new file.

Navigation is not chosen here. A navigation agent and straight-line sliding both need bodies that scan world and cover. The mask table does not depend on that choice. No `NavigationRegion3D` in Stage 0.

Project Settings layer names are omitted. The bitmask constants are the only copy of the six names. Six layers do not need a second list that can drift.

### How main.gd builds the arena

`_ready` does two things, in order: register input, then build. All sizes, colors, and energies come from `Config`.

Nodes created under the `Main` root, all with `.new()`:

1. `WorldEnvironment` with an `Environment` created in code. Background mode is a solid color (`BACKGROUND_COLOR`). Ambient source is a color (`AMBIENT_COLOR`, `AMBIENT_ENERGY`). No sky resource and no texture file.
2. `DirectionalLight3D`, rotated so the light crosses the arena rather than sitting straight overhead. Energy is `SUN_ENERGY`. Shadows are off. Shadows are juice, and Stage 0 acceptance is "a dark arena with lighting is visible."
3. `Camera3D`, `current = true`. It sits on the +Z side of `PLAYER_SPAWN`, at `CAMERA_PITCH_DEGREES` above the horizontal, `CAMERA_DISTANCE` along that view line, and looks at `PLAYER_SPAWN`. Yaw is fixed. It does not follow the mouse. Stage 0 has no player, so the camera does not follow yet. Stage 1 moves this same camera in translation only, same pitch, no yaw, and does not add `camera.gd`. Movement input stays on world X/Z even after that camera exists, so follow cannot quietly become camera-relative.
4. Floor: one `StaticBody3D`. `collision_layer` = world bit, `collision_mask` = 0. Child `CollisionShape3D` with a `BoxShape3D` of size `(extent * 2, FLOOR_THICKNESS, extent * 2)`, placed so the top is y = 0. Child `MeshInstance3D` with a `PlaneMesh` of the same XZ size and a `StandardMaterial3D` set to `FLOOR_COLOR`. The plane is the visible floor. The box is what characters stand on. `PlaneMesh` has no collision.
5. Four walls, one `StaticBody3D` each (north, south, east, west). Same layer and mask as the floor. Each has a `CollisionShape3D` / `BoxShape3D` and a `MeshInstance3D` / `BoxMesh` with `WALL_COLOR`. Height is `WALL_HEIGHT`, rising from y = 0. Thickness is `WALL_THICKNESS`. Each wall's length is the arena span plus the thickness so the corners meet. They sit on the four edges of the floor.

No player, no cover, no HUD, no spawn marker. The spawn is the vector constant the camera looks at.

Materials and the environment are created in code. No `.tres`, no imported mesh, no external asset. Headless startup therefore has no missing resources.

### Input registration

Action-name constants live in `config.gd`. Registration runs in `main.gd` at the start of `_ready`. There is no input autoload and no edit to the `[input]` section of `project.godot`.

| Constant | Control | Meaning |
| --- | --- | --- |
| `move_forward` | W | World −Z |
| `move_back` | S | World +Z |
| `move_left` | A | World −X |
| `move_right` | D | World +X |
| `fire` | left mouse button | Fire. The same action, later, interrupts a reload. No separate interrupt action. |
| `reload` | R | Start reload. |
| `pause` | Escape | Toggle `SceneTree.paused`. |

Aim is not an action. It is the cursor ray against the player-height plane, read from the mouse position when the player exists. The camera does not yaw.

`InputMap` is process-global. `reload_current_scene()` runs `main.gd` `_ready` again and does not clear the map. `InputMap.add_action` fails the call when the name already exists. `action_add_event` appends another event and does not replace the previous one, so a guard around `add_action` alone would stack a duplicate key on every restart.

The guard covers the whole registration of one action. If `InputMap.has_action` is already true for that name, `main.gd` skips both `add_action` and `action_add_event`. The first `_ready` of the process registers each action and its single event. Every later `_ready` sees the names and does nothing. Scripts are not `@tool`, so the editor does not poll these actions outside play.

The engine template's `ui_*` actions, including Escape on `ui_cancel`, stay as the template wrote them. Gameplay code reads only the seven constants above and never calls `InputMap.load_from_project_settings()`, which would wipe actions that exist only in code.

WASD is applied as world axes. The camera's basis is not the movement basis.

### Non-Functional Considerations (Simplified)

#### Maintainability

One constants file, one scene script, and one mask table are the whole architecture a solo developer has to keep in their head while tuning the reload dilemma. A new number is a new const. A new entity is one of the named scripts, created when that stage starts.

#### Operational Concerns

Acceptance is `godot --headless --quit` with `run/main_scene` set. Startup loads `main.tscn`, runs `_ready`, builds only built-in primitives and an `Environment`, and exits. There is no autoload, no preload of a missing script, and no external resource to fail.

## Simplifications

- Restart is "the scene was freed," tied to the spec's reload-on-defeat rule, instead of a reset function that must be kept in step with shop upgrades.
- Friendly fire, pierce, and ricochet are one bullet layer plus later shot data. A second layer would be a second-weapon split the out-of-scope list forbids.
- Input safety is `has_action` around the whole add, because `main._ready` is already the script Stage 0 runs. A singleton whose only job is to run once is an extra file.
- The arena's physics bodies exist in Stage 0, so later movement does not throw away a visual diorama and rebuild the same floor.
- Enemy-versus-enemy blocking is off until a playtest shows it matters. One bit, no structure change.
- Project physics layer names are skipped so the bit constants cannot diverge from a second list.

## Phased Path

1. **Stage 0 (this lock).** The four files, the constants, the guarded input map, the dark arena. Acceptance: the project launches, the arena is visible, the console has no parse or missing-resource errors, and `godot --headless --quit` is clean.
2. **Each later stage adds the one named script it needs**, spawned with `.new()`, reading constants, keeping run state on the node. Player, then weapon and bullet (the reload state machine is designed there, in `weapon.gd`, as one enum), then enemies and waves, then cover, then the shop writing the three upgrades, then HUD. Between-wave shop does not reload the scene. Death and victory do.
3. **A second weapon, if it ever exists, comes after this prototype** and changes `weapon.gd`. This prototype does not grow a seam for it.

## Risks of Simplicity

- Shop code must touch the weapon and the wave manager directly. That is two references passed in when the shop opens. A forgotten reference is a Stage 5 bug, visible the first time a purchase does nothing. It does not leak into the next run.
- The inspector shows "Layer 1" rather than "world." The bit table in `config.gd` is the map. Assigning a full mask, not toggling the default, is the rule that keeps a missed setup from silently counting as world.
- Enemies can overlap while their mutual bit is off. Acceptable until melee is in the game; the fix is the disputed bit above.
- `class_name Config` resolves because the main scene loads it with the project. The acceptance command is that project launch, not a loose script run outside the project.
- A later `static var` or autoload "for convenience" would bring the reload leak back. The shape forbids both.

## What We're NOT Building (YAGNI)

Out of scope, and also absent here: story, a second weapon, a round timer, an open world, multiplayer, complex AI, saves, a main menu, sound, external assets, a settings screen, localization, an event bus, a resource database, a weapon interface.

Also omitted because this prototype does not need them yet: empty copies of the deferred scripts, entity scenes, a camera script, a spawn marker, a navigation region, an input autoload, a config autoload, a `reset()` method, a separate armor-piercing layer, a separate interrupt-reload action, physics-material bounce, shadows, and Project Settings layer names.

## Rejected Alternatives

- **Autoload `config.gd` with `const` bases and `var` current stats, plus `reset()` from `main._ready`.** Rejected. Autoload state and `_ready` survive `reload_current_scene()` (Godot documents that autoloads are not replaced with the current scene). The run would keep shop upgrades unless every restart path called `reset()`. Node-owned copies reset because the scene is freed. The spec allows either an autoload or a class of constants; the class is the one that makes the written restart rule true without a second mechanism.
- **`static var` on `Config` for the three upgrades.** Rejected for the same reason. A static variable is process-lifetime state wearing a constants file.
- **An autoload whose only job is to register input once.** Rejected. `InputMap.has_action` in the script that already runs on load is the whole fix. `InputMap` is already process-global.
- **Hand-written `[input]` in `project.godot`.** Rejected. The spec requires `InputMap.add_action` so the project file is not hand-edited for input.
- **Guarding only `add_action` and always calling `action_add_event`.** Rejected. Events would duplicate on every scene reload, so one key press would count twice. The published "add inputs in code" recipe that guards only `add_action` has this hole. The skip wraps both calls.
- **`InputMap.load_from_project_settings()` on reload.** Rejected. It clears the runtime map and reloads project settings, which do not contain these actions.
- **Entity `.tscn` files for floor, walls, player, or bullets.** Rejected. The spec allows one minimal `main.tscn` and says hand-written scenes break easily. Code creates the nodes.
- **A weapon interface, resource database, or event bus "so a second gun is easy."** Rejected. The out-of-scope note forbids that unless the reload test requires it. The spec already names the only seam: `weapon.gd`.
- **A distinct collision layer for armor-piercing shots.** Rejected. Pierce and ricochet are per-shot behavior on the one player-bullet layer. A second layer is a second weapon in disguise.
- **`RigidBody3D` bullets with a bounce material.** Rejected. The mask table assumes detectors. Solid physics cannot pierce enemies, cap ricochets at two, spare cover, and delete raw shots on walls with one setup.
- **Naming the six layers in Project Settings as well as in `config.gd`.** Rejected. Two sources of truth for a six-row table.
- **`NavigationRegion3D` baked in Stage 0.** Rejected. The AI method is a later debate, and both options use the same world and cover masks. A baked region is another asset to break the headless check.
- **`Marker3D` spawn and `camera.gd`.** Rejected. The spawn is a `Vector3` const. The Stage 0 camera is placed once in `main.gd`.
- **Creating the nine deferred scripts now as empty files.** Rejected. They are stubs. Headless acceptance does not need them, and `main.gd` would be tempted to preload them.
- **A floor that is only a `PlaneMesh`.** Rejected as the collision story. The visual plane stays; the `StaticBody3D` and box are what later movement stands on, so Stage 0 builds the real arena once.
- **Reusing the template `ui_cancel` action for pause.** Rejected. Gameplay actions are registered in code. The template map is left untouched and unread.

## Summary

Stage 0 is `project.godot`, `scenes/main.tscn`, `scripts/main.gd`, and `scripts/config.gd`. `Config` is a non-Node class of constants, including the six layer bits and the seven action names. Shop upgrades and spendable ammo live on `weapon.gd` and `wave_manager.gd` when those files exist, and a scene reload throws them away. `main.gd` builds a floor, four walls, a dim environment, one directional light, and a 60° camera, and it registers each input action only when `InputMap.has_action` is false. That is enough to implement Stage 0 and to test the reload dilemma without a second architecture pass.

## Requirements Coverage

### Major requirements

| Requirement | Where this proposal fulfills it |
| --- | --- |
| Lock scene and script layout before game code: Stage 0 files, later files, how nodes get scripts. | Stage 0 file list and deferred-files table. Only `main.tscn` attaches a script. Later nodes are `.new()` of the named script. |
| `config.gd` is an autoload or a class of constants; starting numbers stay in that file; reload time, magazine size, and cover HP change at runtime; a scene reload restores HP, ammo, magazine, reload time, and cover HP. | Class of `const` only. Runtime copies on `weapon.gd`, `wave_manager.gd`, `player.gd`, and `cover.gd`. Reload frees the scene. Shop formulas use only constants (`0.8`, max level 2, magazine +2, cover +1). |
| Exact bits for `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`, and who collides with or detects whom. Bullets miss their own faction. Armor-piercing shots pierce enemies and bounce off walls and cover. Raw shots disappear on walls and cover. | Bit table and mask table. Friendly fire is off in both directions. One player-bullet layer; pierce, ricochet cap, and "no cover damage" are shot behavior on `bullet.gd`, enabled by that mask. |
| Arena from code, from scenes, or a hybrid. Only one minimal `main.tscn`. | Hybrid in the only way the spec allows: one empty-root scene, everything else built in `main.gd`. |
| Godot 4, GDScript, explicit static types, no C#. | `main.gd` and `config.gd` only. Typed GDScript. |
| No external assets. Primitives and materials only. | `PlaneMesh`, `BoxMesh`, `BoxShape3D`, `StandardMaterial3D`, `Environment`, `DirectionalLight3D`, `Camera3D`. |
| Named paths under `res://scripts/` and `res://scenes/main.tscn`. | File list uses those paths and the expected later script names. |
| Build as many nodes as possible from code. | Arena node list. No extra scenes. |
| Every gameplay number, including layer numbers, lives in `config.gd`. No magic numbers in logic. | Constants tables, mask integers, action names. Later numbers are new consts in the same file. |
| Register actions with `InputMap.add_action`. Do not hand-edit the input map. | Input section. Full `has_action` guard so reload does not duplicate events. |
| The six physics layers are defined now and reused later. | Bit table is the permanent assignment. |
| Weapon logic will be one enum state machine. Do not design it here. Leave a place for `weapon.gd`. | Deferred file. No states, no second weapon API. |
| Stage 0 is the project, folders, `config.gd`, input, and a dark arena: floor, four walls, one directional light, weak environment, camera about 60° above the spawn. Launch shows the arena and the console is clean. Headless: `godot --headless --quit`. | File list, arena construction, operational note. No preload of missing files. |
| Do not implement Stages 1–6. Do not add out-of-scope features. | Phased path and YAGNI. Stage 0 `main.gd` stops at input plus arena. |
| Runners melee the player. Covers and walls block movement. Do not pick the AI method unless the matrix depends on it. | Player and enemy masks. Navigation explicitly deferred. |
| Camera is angled top-down, does not yaw with the mouse. WASD is world-relative. Mouse aim hits the floor plane at player height. | Camera placement and the aim note. Movement reads world axes. |
| Esc pauses with `get_tree().paused`, minimally. | `pause` action. Restart clears `paused` before reload so the tree flag cannot pin the next run. |
| While reloading, speed is multiplied by `RELOAD_MOVE_SPEED_MULT`. | Constant in `config.gd`. Applied later by `weapon.gd` / `player.gd`, not by a new system. |
| Between waves the cursor is free for the shop. | No mouse capture in Stage 0. Aim needs a visible cursor. Shop is a later script, same scene, so the cursor mode is a later assignment on the same tree, not a menu scene. |
| Simplest design that lets one person test the interrupted-reload hypothesis in 3–4 weeks. Prefer it over extensibility that adds files, autoloads, or patterns. | Core idea, rejected autoload, rejected weapon framework, nine scripts deferred until their stage. |

### Assumptions

- Enemy bullets stop on walls and do not ricochet or pierce. The spec only defines that behavior for armor-piercing player shots. They do damage the player and cover, as specified.
- Enemies do not block each other. Marked disputed above. Default is the spec-closest mask.
- Mouse aim is a geometric plane test, not a physics raycast. Taken from the spec's wording (a ray through the cursor hits the floor plane at player height).
- Bullets are detectors rather than rigid bodies. Decided, not left open, because the mask table and pierce rule depend on it.
- Provisional magnitudes (HP, ammo, seconds, arena size, colors, light energy, base move speed, reload speed multiplier) are tuning literals. Their names and the rule that they live only in `config.gd` are locked. Spec coefficients are locked at the values in the table.
- The Godot project template may already contain `ui_*` actions. Gameplay does not read them and does not edit that section.
- Stage 0 does not capture the mouse. A visible cursor is what the aim ray needs, and the shop later needs the cursor free without a mode architecture.

### Confirmation

Every major requirement above has a concrete place in this proposal. None of them requires an autoload, a second scene, a stub script, or a second-weapon abstraction. The open point is the enemy-versus-enemy mask bit, default off.
