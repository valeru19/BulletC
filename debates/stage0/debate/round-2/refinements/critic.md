# Edge-Case Critic — Round 2 Refinement

Stage 0 stays a Godot 4 project: one scene, a `class_name Config` of constants, input registration in `main._ready`, and a dark arena built from code. No test framework, no CI, no autoload, no second weapon, no menus, no audio, no saves, no extra nodes. `context/04-spec-numbers.md` is authoritative for names and values. Stage 0 writes every one of those constants into `config.gd`. The arena does not have to read the combat ones.

## Revised Testing Strategy

Acceptance stays the spec's own check. `godot --headless --quit` loads `res://scenes/main.tscn`, runs `_ready` once, and quits. It fails a missing main scene, a bad script path, a parse error in `main.gd` or in `config.gd` preloaded by path, a project setting that still names a missing file, and `add_action` of a built-in name on first boot.

It does not render, so it cannot see darkness, `camera.current`, corner seams, or a mask. A fresh process builds `InputMap` once, so it cannot see the reload guard. No harness is added for those gaps. Each fact has one owner whose lifetime matches the fact: the constants in `config.gd`, the weapon node and `wave_manager` for shop upgrades, scanner masks for faction hits, and a full bitmask replace for the engine default.

`project.godot` does not set `application/config/icon` and does not set `rendering/environment/defaults/default_environment`. `icon.svg` and `default_env.tres` are not in the project. An SVG named by the icon setting is an imported resource. On a cold `.godot` cache, `godot --headless --quit` can report `Failed loading resource: res://icon.svg` while that file is present, because `--quit` does not wait for the import scan (Godot reports this class of failure for a referenced `icon.svg`). The acceptance command is `--quit`, not `--import`. Clearing both settings is what makes a clean console mean the arena scripts parsed. No imported asset is added, so `--import` stays unused.

## Changes Made

### Accepted

- **From Simple: drop `icon.svg` and `default_env.tres`.** Accepted. Keeping them was an edge-case fix for a dangling path. It does not cover the cold-cache import error, and it adds files the arena never loads. The required fix is to clear both project settings and not ship either file. A path left behind after a delete is still a missing-resource failure. The visible environment is the `WorldEnvironment` built in `_ready`.
- **From Simple and Extensible: do not erase template `ui_*` events.** Accepted and closed. Stage 0 registers `move_forward`, `move_back`, `move_left`, `move_right`, `fire`, `reload`, and `pause`. It does not walk `ui_up`, `ui_left`, `ui_down`, `ui_right`, or `ui_cancel`. The spec says to add actions in code and not to hand-edit the input map. `pause` and `ui_cancel` are different actions. The shop is specified as mouse buttons. An erase pass on every `_ready` is extra code for a clash the separate action already avoids. This is no longer disputed.
- **From Extensible: keep the `weapon.gd` seam as already drawn.** Accepted, unchanged. One child on the player, one writer of gun fields and of the shot stamp, mask 13 for both player shot kinds, cover bonus on `wave_manager`. No second weapon, no interface, no second bullet layer.

### Rejected

- **From Simple and Extensible: drop the combat, enemy, and wave table, and add those numbers only in the stage that first reads them.** Rejected. `context/04-spec-numbers.md` now names those constants and their values and says they all belong in `config.gd` even when Stage 0 arena code does not read the combat ones. Leaving them out would violate that file and the rule that gameplay numbers live in this one file. Other spellings (`MAGAZINE_SIZE`, `RESERVE_AMMO`, `PLAYER_HP`, `MOVE_SPEED`, `AP_BOUNCE_MAX`, `LAYER_WORLD`) are rejected because the authoritative names are fixed. Shop prices stay out. The same file says not to invent them; the Stage 5 debate adds prices later.
- **From Simple: leave `RELOAD_MOVE_SPEED_MULT` unvalued, and skip `AP_MAX_RICOCHETS`.** Rejected. The authoritative values are `0.5` and `2`. `AP_MAX_RICOCHETS` is the only ricochet constant. No skin, clearance, or renamed bounce constant is added.
- **From Extensible: treat the combat table as non-binding so `weapon.gd` may copy a different spelling later.** Rejected for the same reason. The gun stage copies these constants. Stage 0 does not create `weapon.gd`.

Shop coefficients stated in `problem.md` stay in this file now (reload scale `0.8`, max level `2`, magazine bonus `2`, magazine max level `1`, cover bonus `1`). Both critiques asked to keep those. They are not prices, and they are not extra magnitudes beyond that prose. `04-spec-numbers.md` does not give them names; these spellings are the file's labels for that prose so a later script cannot inline `0.8` or use `^`, which in GDScript is bitwise XOR. The weapon applies a power.

The round-1 claim that the starting magazine is armor-piercing "because the spec says so" is dropped. `04-spec-numbers.md` gives `MAG_SIZE` and `START_RESERVE` and does not name a starting round type. No const is invented for it.

## Expected Impact

`godot --headless --quit` on a cold tree parses `main.gd` and the preloaded `config.gd` and does not try to import an icon or open `default_env.tres`. The reload, mask, and corner cases stay checkable by the owners below, without a test scene. The interrupted-reload hypothesis uses the authoritative `RELOAD_TIME` `2.5`, `MAG_SIZE` `6`, `START_RESERVE` `12`, and `RELOAD_MOVE_SPEED_MULT` `0.5` when those stages exist, instead of stand-in magnitudes.

## Remaining Gaps

Headless stays green if `camera.current` is false, a wall is short, or a later body skips the bitmask replace. Those rules are construction rules because the command cannot see them. With `world` on bit 1, a forgotten replace is a silent self-hit that looks like a wall hit. An unused bit 1 would make that louder and would add a layer the spec does not name, so it stays rejected. Flight, melee detection, and the pause reader are deferred. A later stage can still break them by spawning a solid bullet, by adding a faction to the movement mask, or by flagging `main` as Always. Shop prices have no values here.

## Stage 0 file list

| Path | Role |
| --- | --- |
| `res://project.godot` | Names `res://scenes/main.tscn` as the main scene. No autoload entries. No custom `[input]` actions. `application/config/icon` is unset. `rendering/environment/defaults/default_environment` is unset. |
| `res://scenes/main.tscn` | Root `Node3D` with `main.gd` attached. No child nodes in the file. |
| `res://scripts/main.gd` | Arena, camera, light, input registration. Preloads `config.gd` by path. |
| `res://scripts/config.gd` | `class_name Config`. Constants only. |

Four source files. No `res://icon.svg`, no `res://default_env.tres`, no `res://assets/`, no `res://tests/`, no second scene. If a project generator writes the icon or the default environment, the same change deletes those files and clears both settings. A cleared setting with the file left behind is an unused file. A deleted file with the setting left behind fails the acceptance command.

`main.gd` loads config with `preload("res://scripts/config.gd")`. Any later script that reads `Config` preloads that same path. Headless then parses `config.gd` even when `global_script_class_cache.cfg` was never written.

## Deferred files

Do not create these in Stage 0. An empty stub is not parsed by headless unless something preloads it. The script that instances a node preloads that script by path.

- `player.gd` — current hit points, copied from `PLAYER_MAX_HP`. Creates one child with `weapon.gd`. While that child reports a reload, speed is `PLAYER_SPEED` multiplied by `RELOAD_MOVE_SPEED_MULT`. The player does not store ammo.
- `weapon.gd` — the only later seam. Owns the gun's run state and stamps each shot. This debate does not design its enum.
- `enemy_runner.gd` — movement uses the actor mask. Melee detection is chosen in that stage. No melee layer.
- `enemy_shooter.gd` — stamps enemy shots.
- `bullet.gd` — created in the shooting stage. Reads the stamp and uses the bullet mask. The flight algorithm is not chosen here.
- `cover.gd` — static body. Max hit points assigned from `COVER_HP` plus the wave manager's bonus.
- `wave_manager.gd` — holds the run's cover bonus. Spawns covers and restores intact ones. Reads the wave-count constants.
- `shop.gd` — calls the weapon and the wave manager. Does not own a second copy of the numbers. Does not contain prices in Stage 0.
- `hud.gd`

No weapon interface, no second weapon script, no entity `.tscn`, no spawn marker, no pause-only node, no Arena parent.

## `config.gd` shape

`config.gd` is a `class_name Config` script of `const` values. It is not an autoload. It has no `var`, no `static var`, and no `reset()`.

Four groups live in this file from Stage 0 on.

1. Every constant in `04-spec-numbers.md`, under those names and values.
2. Labels for the wave figures that file states without identifiers, plus the shop coefficients `problem.md` states in prose.
3. The six layer bits and the three mask expressions.
4. The few arena constants Stage 0 actually reads.

Action-name strings are not consts. There is no `BULLET_SKIN`, `BOUNCE_SKIN`, `BULLET_CLEARANCE`, or second ricochet name.

### Authoritative constants (`04-spec-numbers.md`)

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

### Wave figures and shop coefficients

`04-spec-numbers.md` states three waves and the counts below, and names only `SPAWN_INTERVAL` among them. These labels exist so `wave_manager.gd` reads the file instead of literals. They do not rename a named constant.

| Const | Value |
| --- | --- |
| `WAVE_COUNT` | `3` |
| `WAVE_1_RUNNERS` | `6` |
| `WAVE_2_RUNNERS` | `6` |
| `WAVE_2_SHOOTERS` | `2` |
| `WAVE_3_RUNNERS` | `8` |
| `WAVE_3_SHOOTERS` | `4` |

Shop prose from `problem.md`. Not prices. Not in the authoritative name list. No price const is added.

| Const | Value | Prose it records |
| --- | --- | --- |
| `RELOAD_LEVEL_SCALE` | `0.8` | Reload time 20% lower per level. |
| `RELOAD_MAX_LEVEL` | `2` | Max 2 reload levels. |
| `MAG_BONUS` | `2` | Magazine size +2. |
| `MAG_MAX_LEVEL` | `1` | One magazine level. |
| `COVER_BONUS_HP` | `1` | Cover bonus HP +1. |

### Arena constants Stage 0 reads

One value each. A later change replaces the literal in this file only. `PLAYER_SPAWN` is the camera target. It is not named `SPAWN`, because `SPAWN_INTERVAL` is the authoritative spawn name.

| Const | Value | Why |
| --- | --- | --- |
| `ARENA_HALF_EXTENT` | `20.0` | Floor is 40 by 40. |
| `WALL_HEIGHT` | `3.0` | Walls rise from y = 0. |
| `WALL_THICKNESS` | `1.0` | Corner length uses this. |
| `FLOOR_THICKNESS` | `1.0` | Box from y = -1 to y = 0. |
| `PLAYER_SPAWN` | `Vector3(0, 0, 0)` | Camera target. No marker node. |
| `CAMERA_PITCH_DEGREES` | `60.0` | Elevation above the horizontal. |
| `CAMERA_DISTANCE` | `24.0` | Along the view line. |
| `BACKGROUND_COLOR` | `Color(0.02, 0.02, 0.025)` | Flat dark background. |
| `AMBIENT_COLOR` | `Color(0.25, 0.25, 0.3)` | Weak environment color. |
| `AMBIENT_ENERGY` | `0.35` | Weak environment. |
| `LIGHT_ENERGY` | `0.85` | One directional light. |
| `LIGHT_YAW_DEGREES` | `45.0` | Used with `look_at`. |
| `LIGHT_ELEVATION_DEGREES` | `40.0` | Down toward the spawn. |
| `FLOOR_COLOR` | `Color(0.08, 0.08, 0.09)` | Dark gray. |
| `WALL_COLOR` | `Color(0.14, 0.14, 0.16)` | Slightly lighter than the floor. |

### Who writes runtime upgrades

Runtime upgrades do not live in `config.gd`. They live on nodes the scene reload destroys.

- The weapon node holds reserve, rounds in the magazine, magazine size, reload time, reload level, magazine level, and whether a reload is in progress. Creation copies the constants. Reserve starts at `START_RESERVE`. Magazine size starts at `MAG_SIZE`. Levels start at 0, so reload time starts at `RELOAD_TIME`. The shop's two gun purchases are methods on this node. The method spends reserve and recomputes its own fields: reload time is `RELOAD_TIME` times `RELOAD_LEVEL_SCALE` raised to the level, and magazine size is `MAG_SIZE + MAG_BONUS * level`, capped by the max-level constants. The power is not the `^` operator. The shop does not assign `reload_time` or magazine size.
- `wave_manager` holds the cover bonus, starting at 0. The shop sets it to `COVER_BONUS_HP` once. It does not add 1 again if the field is already 1. Spawning a cover, and restoring an intact cover, assigns that cover's max from `COVER_HP + bonus`. The assignment is not an increment. Current hit points of an intact cover are set back to that max. The weapon is not given this field.
- Player hit points live on the player node, copied from `PLAYER_MAX_HP`.

Defeat and victory call `reload_current_scene()` and nothing else. The new scene's `_ready` sets `paused` to false and the mouse mode to visible, then builds. New gameplay nodes copy the constants again. The bonus field is 0 because the wave manager is new. An upgrade leaks into the next run only if something stores it outside the scene.

`paused` and the mouse mode are tree state, not scene state. `_ready` is the one writer that clears them. Pause skips process, physics, and input on pausable nodes. It does not skip `_ready` for the scene that was just instanced. The clear does not need an Always ancestor.

## Collision layer bits and mask table

Store bit values under the spec's layer names. Assign with `collision_layer` and `collision_mask` so the whole bitmask is replaced. The engine default on a new `CollisionObject3D` is layer 1, mask 1. `set_collision_layer_value` and `set_collision_mask_value` take a 1-based layer index and leave every other bit, including bit 1. Passing a bit value such as 16 into `set_collision_layer_value` enables layer 16, not `player_bullet`.

Godot 4 detection is one-directional. A notices B only when B's layer is in A's mask. `move_and_slide` uses the mover's mask.

`world` is bit 1 because that is the spec list order: `1 << (layer - 1)` for layers 1 through 6. A body that never replaces its layer is already on `world`. The player-bullet mask includes `world`, so that body is reported as a wall hit. Stage 0 floor and walls still assign both integers from these constants, even though the floor's default layer is already 1.

| Name | Bit | Who is on it |
| --- | --- | --- |
| `world` | 1 | floor and the four walls, static bodies |
| `player` | 2 | player body, later |
| `enemy` | 4 | runner and shooter bodies, later |
| `cover` | 8 | cover static bodies, later |
| `player_bullet` | 16 | player bullet detectors, later |
| `enemy_bullet` | 32 | enemy bullet detectors, later |

Mask constants are the OR of those bits. The integer is the value of that expression.

| Const | Expression | Value | Used by |
| --- | --- | --- | --- |
| `MASK_ACTOR_MOVE` | `world \| cover` | 9 | player and enemy |
| `MASK_PLAYER_BULLET` | `world \| enemy \| cover` | 13 | player shots |
| `MASK_ENEMY_BULLET` | `world \| player \| cover` | 11 | enemy shots |

| Object | Kind | Layer | Mask | What that mask is for |
| --- | --- | --- | --- | --- |
| Floor, walls | `StaticBody3D` | `world` (1) | 0 | They do not scan. Actors stop because the actor mask includes `world`. |
| Player | `CharacterBody3D`, later | `player` (2) | 9 | Walls and cover block walking. Enemies do not. |
| Enemy | `CharacterBody3D`, later | `enemy` (4) | 9 | Same movement rule. |
| Cover | `StaticBody3D`, later | `cover` (8) | 0 | Blocks actors because actors scan `cover`. |
| Player bullet | detector, later | `player_bullet` (16) | 13 | Detects enemies, cover, and walls. Does not include `player`. |
| Enemy bullet | detector, later | `enemy_bullet` (32) | 11 | Detects the player, cover, and walls. Does not include `enemy`. |

- Own-faction hits are prevented by the scanner's mask. The forbidden bits are `player` on mask 13 and `enemy` on mask 11. Putting `player_bullet` on the player's mask does not prevent a player body that is still on bit 1.
- Armor-piercing and raw rounds share `player_bullet` and mask 13. The weapon stamps the round. `bullet.gd` reads the stamp and does not read reload state. A later player gun, outside this prototype, reuses the same bit and the same mask. Removing `enemy` from the armor-piercing mask would make a pierce look like a miss.
- `MASK_ACTOR_MOVE` is `world | cover` for both factions. The spec's blockers are covers and walls. Runners melee the player. Melee has no layer and no slot in either bullet mask. Navigation is left to Stage 3. Both choices need bodies that scan `world` and `cover`.
- Bullet versus bullet is not in either bullet mask.
- Aim is a mathematical intersect of the camera ray with the floor plane at player height. It is not a physics query.
- `AP_MAX_RICOCHETS` is 2. Ricochets are off walls and cover. The contact after those two ends the shot and does not damage cover. Enemy hits do not spend a ricochet. How the next segment starts is the deferred flight algorithm. The per-shot list of enemies already damaged is part of that algorithm. It is not a node, a layer, or a const in Stage 0.

Stage 0 builds only the floor and walls, and it sets their layer to `world` and their mask to 0 by replacing the bitmask.

## How `main.gd` builds the arena

`main.tscn` is a root `Node3D` plus the script. `_ready` creates the rest in code. No authored `.tres`, no imported mesh, no navmesh, no marker, no Arena parent.

Order inside `_ready`: set `get_tree().paused` to false, set the mouse mode to visible, register input, then build. Every size, color, energy, and angle comes from `Config`.

- Root `process_mode` stays Inherit. Stage 0 does not set it and does not toggle `paused` when Escape is pressed. Registering `pause` is Stage 0. Implementing pause is the polish stage.
- `WorldEnvironment`, with an `Environment` built in code: background is `BACKGROUND_COLOR`, ambient is `AMBIENT_COLOR` at `AMBIENT_ENERGY`. No sky resource.
- `DirectionalLight3D`, energy `LIGHT_ENERGY`, shadows off. Aimed with `look_at` toward `PLAYER_SPAWN` from `LIGHT_YAW_DEGREES` and `LIGHT_ELEVATION_DEGREES` downward. A positive `rotation.x` in Godot 4 pitches up, so the elevation is not written into `rotation.x`.
- `Camera3D` with `current` true. It sits on the +Z side of `PLAYER_SPAWN`, at `CAMERA_PITCH_DEGREES` above the horizontal, `CAMERA_DISTANCE` along that view line: height is distance times sin of the pitch, back offset is distance times cos of the pitch. Then it looks at `PLAYER_SPAWN`. Yaw is fixed. Stage 0 has no player, so the camera does not follow yet.
- Floor: `StaticBody3D`, layer `world`, mask 0. Child `CollisionShape3D` with a `BoxShape3D`, and child `MeshInstance3D` with a `BoxMesh` of that same size, dark `StandardMaterial3D` from `FLOOR_COLOR`. Thickness is `FLOOR_THICKNESS`. The top is y = 0. One box is the pair. The spec lists `PlaneMesh` as an allowed primitive, and this floor uses the box so the visible mesh and the collider share one size.
- Four wall `StaticBody3D` nodes, same box pair, `WALL_COLOR`. Inner face on the floor edge. Height is `WALL_HEIGHT`, rising from y = 0. Thickness is `WALL_THICKNESS`. Length is `2 * ARENA_HALF_EXTENT + WALL_THICKNESS`, so each end passes the corner. A corner gap is a seam a slide can leave through, and headless cannot see it.
- No player, bullets, covers, enemies, HUD, or spawn-marker nodes.

The cursor is set visible in `_ready` because aim and the shop both need a cursor, and a later captured mode would otherwise survive the reload. Stage 0 does not capture the mouse.

## Where input is registered

One function, called from `main._ready` only, after the pause and mouse lines. Not from an autoload, not from `project.godot`.

Names: `move_forward`, `move_back`, `move_left`, `move_right`, `fire`, `reload`, `pause`. Bindings: W A S D as physical keycodes, world axes (forward is -Z, back is +Z, left is -X, right is +X), left mouse button for fire, R for reload, Escape for pause. The strings live in this function. Aim is not an action.

`add_action` errors with `InputMap already has action` when the name exists. Call it only when `has_action` is false. Call `action_add_event` only on that first add. Each binding is a new `InputEvent`. The map stores the event by reference; reusing one `InputEventKey` and changing its keycode overwrites the stored binding (Godot issue 71888). Do not `erase_action` and re-add on every `_ready`. That drops a held key.

Do not register `ui_cancel`, `ui_accept`, `ui_up`, `ui_left`, `ui_right`, or `ui_down`. Those names already exist, so `add_action` on them fails a fresh process, which headless does catch. Pause is `pause`. Do not erase the engine's events on those `ui_*` actions.

Stage 0 registers the actions and does not implement movement, firing, reload, or pause. The guard is in this stage because headless never calls `_ready` twice.

The node that later toggles `get_tree().paused` must be `PROCESS_MODE_ALWAYS`, and it must not be an ancestor of the player, enemies, or bullets. A pausable node does not receive the second Esc. Always on the game root leaves Inherit children running. Stage 0 does not create that node and does not create an Arena child to hold the world.

## What headless does and does not prove

`godot --headless --quit` fails a missing main scene, a missing script path, a parse error in `main.gd` or in the preloaded `config.gd`, a project setting that still names `icon.svg` or `default_env.tres` after those files are absent, an icon setting that names an SVG the cold cache has not imported, and an `add_action` of a built-in name on first boot.

It does not prove a dark picture, a current camera, wall corners, the `has_action` guard, shop-stat reset, or any collision row. Those stay observable by the structure above plus one headed launch. Do not add a test runner. Do not add `--import`.

## Rejected alternatives

- **Autoload `Config`, or `static var` run state, with a `reset()` beside `reload_current_scene()`.** Autoload `_ready` does not run again. A missed `reset()` keeps magazine size, reload time, and cover bonus, with no console error.
- **Omitting the `04-spec-numbers.md` constants until a later stage reads them, or renaming them.** The file says they belong in `config.gd` now. A stand-in reserve or a stand-in reload time changes the hypothesis before anyone plays it.
- **Shop price constants, bullet-skin constants, or a second ricochet name.** Prices have no spec value. `AP_MAX_RICOCHETS` is the only ricochet constant.
- **Shop assigns current reload time and magazine size on the weapon.** The weapon method is the one writer. A shop assignment can apply the scale twice.
- **Cover bonus stored only on covers alive at purchase, or stored on the weapon.** New covers would copy the bare `COVER_HP`.
- **Restoring covers by `reload_current_scene()`.** That wipes the weapon's purchases.
- **Action-name constants in `config.gd`.** A second list beside the only writer.
- **Bit 1 left unused, `world` = 2 through `enemy_bullet` = 64, or `LAYER_` prefixes.** Spec order starts at `world` = 1.
- **`set_collision_layer_value` on a fresh body.** Bit 1 stays on. The body is `world` plus whatever was added.
- **Player and enemy movement masks that include each other.** Cross-faction body blocking pins the reload fight. Enemy-versus-enemy stays off for the same reason.
- **Locking `intersect_ray`, an exclude list, a skin, a clearance, `hit_from_inside`, or a once-per-body registry.** The masks are stated without them. Stage 0 adds no bullet node.
- **`PROCESS_MODE_ALWAYS` on `main`, an Arena parent, and a pause toggle in Stage 0.** The reload clear fits in `_ready`. The Always reader is a later non-ancestor.
- **Keeping `icon.svg` or `default_env.tres`, or deleting them while the project settings still name them.** The first can fail `--quit` on a cold import. The second is a missing resource. Clearing both settings and not shipping the files is the smaller set that passes.
- **`class_name` without a path preload.** The acceptance command can miss a parse error in `config.gd` on a cold cache.
- **`PlaneMesh` floor over a separate box collider.** Two shapes for one floor.
- **A corner gap with no length rule.** The length formula uses constants the walls already need.
- **Erasing template W, A, S, D, and Escape from `ui_*` on every `_ready`.** Separate action names already keep `add_action` off `ui_cancel`.
- **Hand-written entity scenes, a navigation mesh, materials as `.tres`, a run-state autoload, an event bus, a weapon interface, a test runner, empty copies of the nine later scripts, or a weapon-switch action.** Extra files. Imported resources make `--quit` lie.

## Edge cases still covered

These are the fixes that are still required. Nothing else was added to catch them.

- Death or victory reloads the scene. The new weapon and the new wave manager copy the constants again: hit points `PLAYER_MAX_HP`, reserve `START_RESERVE`, magazine size `MAG_SIZE`, reload time `RELOAD_TIME`, levels 0, cover bonus 0. `paused` is false and the cursor is visible because `_ready` set them. No `reset()` runs.
- The same gun purchase and the same cover bonus are still there on the next wave. The wave gap does not reload the scene. Intact covers are restored by assigning `COVER_HP` plus the wave manager's bonus. A cover spawned later uses that same sum. Adding 1 to a max that already includes 1 stacks the purchase.
- Reloading the scene twice does not print `InputMap already has action`. Held keys are not cleared by deleting the action. Each binding is its own `InputEvent` object. `add_action("ui_cancel")` is not called. Template `ui_*` events are left in place.
- A player bullet does not count the player, and an enemy bullet does not count an enemy, when the owner's layer was replaced and the owner bit is absent from that bullet's mask. An owner left on bit 1 is `world`, and mask 13 includes `world`.
- The player and a runner cannot walk through a wall or a cover. They can occupy the same space. Getting stuck on an enemy is a regression against mask 9.
- A body spawned without a bitmask replace is on `world` with mask 1. `set_collision_layer_value` leaves that bit set. Floor and walls in Stage 0 assign the full mask and layer anyway.
- Aim uses the floor plane at player height. It does not use a physics query.
- Esc is the `pause` action. When pause is later turned on, the node that reads `pause` still runs, and the player, enemies, and bullets do not. That node is not `main` and is not created in Stage 0.
- The floor mesh and the floor shape share one box size. Wall length includes `WALL_THICKNESS`, so the corners meet. The light is aimed with `look_at`. `camera.current` is true.
- `godot --headless --quit` fails if `config.gd` or `main.gd` does not parse, if the main scene path is wrong, or if `project.godot` still names an icon or a default environment. It passes those resource checks when both settings are clear and neither file is shipped. It is not proof that the arena is dark or that reload is safe.
- WASD uses physical keycodes. The camera does not yaw. The cursor is set visible on every `_ready`.
- No imported asset is added, so a clean `--quit` is not confused with a half-finished editor import.

## Requirements Coverage

### Major requirements

| Requirement | Where this refinement meets it |
| --- | --- |
| Lock file layout, `config.gd`, layers, and arena construction before gameplay code. | Four-file list, const tables, bit table, mask table, and the `main.gd` node list. |
| Godot 4, typed GDScript, no C#. | The named scripts. No C# project. |
| No external assets. Primitives and in-code materials only. | Box meshes, box shapes, materials and an `Environment` created in `_ready`. No icon file and no environment `.tres`. |
| Logic under `res://scripts/`. Only required scene is `res://scenes/main.tscn` with `main.gd`. | Stage 0 file list. Later scripts are names plus the owner of each run number. |
| Build nodes from code. Do not add entity scenes. | `main.tscn` is root plus script. No marker, no Arena, no entity scenes. |
| Every gameplay number and every collision layer number lives in `config.gd`. | Every constant from `04-spec-numbers.md`, the wave figures, the shop coefficients, the layers, and the masks. Action names stay in the registration function. Shop prices stay out. |
| `InputMap.add_action` in code. Do not hand-edit the input map. | One guarded function in `main._ready`. `project.godot` has no custom actions. Template `ui_*` events stay. |
| Layers `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`, used the same way later. | Bits 1, 2, 4, 8, 16, 32. Stage 0 applies `world` and mask 0. |
| Bullets do not hit their owner faction. Armor-piercing rounds pierce enemies and bounce off walls and cover up to `AP_MAX_RICOCHETS` without damaging cover. Raw rounds vanish on walls and cover. Enemy bullets damage the player and cover. Covers and walls block movement. | Masks 13, 11, and 9. Cover is a static body. The stamp distinguishes the two player shots. The detector is deferred. |
| Shop may change only reload time, cover bonus HP, and magazine size. Scene reload restores the starting numbers. | No autoload and no `static var`. Gun numbers live on the weapon. Cover bonus lives on the wave manager. `_ready` clears `paused` and the cursor. |
| Weapon state machine is not designed here. A place for `weapon.gd` remains. | Deferred file. One child, one writer, one stamp. |
| Stage 0: project, folders, config, input, dark arena, `godot --headless --quit`, no parse or missing-resource errors. | Four files, path preload, cleared icon and default-environment settings, in-code environment and light, `camera.current`. |
| Do not implement Stages 1–6 or the out-of-scope list. Simplest path to the interrupted-reload hypothesis. | No stubs, no harness, no bus, no second weapon, no pause toggle, no bullet node. Combat constants are data in `config.gd`, not systems. |
| Camera about 60 degrees, not yawing with the mouse. WASD world-relative. While reloading, speed is multiplied by `RELOAD_MOVE_SPEED_MULT`. | `CAMERA_PITCH_DEGREES` is 60. Physical WASD. The multiplier is `0.5`. |
| Authoritative starting numbers, including `RELOAD_TIME` 2.5, `MAG_SIZE` 6, `START_RESERVE` 12, `AP_MAX_RICOCHETS` 2, and every other name in `04-spec-numbers.md`. | The authoritative table. No renamed stand-ins. |

### Assumptions

- Defeat and victory are the only full-run restarts, and both are `reload_current_scene()`. The shop and the gap between waves keep the same scene.
- `_ready` runs on the instanced scene even when the tree was paused.
- "Intact covers are restored between waves" assigns hit points on the existing cover nodes from `COVER_HP` plus the wave manager's bonus. It does not reload the scene and does not revive destroyed covers.
- The player creates one weapon child when the player stage exists. Stage 0 does not create either node. The round type inside the starting magazine is not named by `04-spec-numbers.md`, so this lock adds no const for it.
- Runners melee without joining `MASK_ACTOR_MOVE`. How they detect the player, and whether movement is a navigation agent or a slide, is left to Stage 3.
- Armor-piercing and raw rounds are the same layer. The weapon stamps the response. The flight algorithm that honors `AP_MAX_RICOCHETS` is left to the shooting stage.
- Shop prices are unspecified. They are added to `config.gd` in the shop stage.
- Arena sizes, colors, and light angles are the Stage 0 visuals. They are not spec magnitudes.
- Stage 0 registers `pause` and does not toggle `get_tree().paused`. The process-mode exception is created with the pause behavior, on a node that is not an ancestor of the gameplay bodies.
- No clarifications file was provided. `04-spec-numbers.md` is the new authoritative constraint.

### Confirmation

Every major requirement above has an owner in this refinement. The template-key question is closed: do not erase those events. Nothing from the out-of-scope list was added. No extra nodes were added.

## DISPUTED

Nothing remains disputed. The previous default — do not erase template `ui_*` events — is the lock, and both critiques agree with it.
