# Edge-Case Critic — Round 2 Proposal

This advances the round 1 refinement. Stage 0 is still a Godot 4 project, one scene, a `class_name Config` of constants, input registration in `main._ready`, and a dark arena built from code. No test framework, no CI, no autoload, no second weapon, no menus, no audio, no saves. The eight open items in the round 1 verdict are closed below. Where two fixes both survive an edge case, the simpler one that uses the spec's own names, values, and layer order is the lock. The bullet flight algorithm is not part of this lock.

## Testability Overview

Acceptance stays the spec's own check. `godot --headless --quit` loads `res://scenes/main.tscn`, runs `_ready` once, and quits. It fails a missing main scene, a bad script path, a parse error in `main.gd` or in `config.gd` preloaded by path, a dangling path that `project.godot` still names, and `add_action` of a built-in name on first boot. It does not render, so it cannot see darkness, `camera.current`, corner seams, or a mask. A fresh process builds `InputMap` once, so it cannot see the reload guard.

No harness is added for the gaps that command cannot see. Each fact has one owner whose lifetime matches the fact: spec-named consts for starting numbers, the weapon node and `wave_manager` for shop upgrades, scanner masks for faction hits, and a full bitmask replace for the engine default. A wrong lifetime or a wrong mask shows up as a wrong run or a console error. The correct lifetime needs no `reset()`.

## Testing Strategy

There is one system check and one headed look. There is no unit, integration, contract, or end-to-end suite.

- `godot --headless --quit` is the Stage 0 gate. `main.gd` preloads `res://scripts/config.gd` by path, so a cold tree with no `.godot/global_script_class_cache.cfg` still parses every const. A bare `class_name` does not give that guarantee, and a syntax error in `config.gd` would pass the gate.
- One headed launch checks the dark arena, `camera.current`, and that the floor and four walls are visible. Headless cannot see those.
- Restart, faction masks, and the shop writer are checked later by looking at the owner named here. They are not Stage 0 features, and they do not get a test scene.

## Automation Approach

The only automated command is `godot --headless --quit`. Do not add `--import`, a `-s` script, GUT, or a CI job. `--headless --editor --quit` can quit while an import scan is still running and then report missing resources. `--import` matters only if an imported asset is added, which this lock forbids. No quality gate beyond "the console has no parse or missing-resource errors."

## Observability & Monitoring

There are no metrics, traces, or log pipelines. Defects show up as a console error or as the wrong owner:

- A second `_ready` after `reload_current_scene()` must not print `InputMap already has action`.
- After death, the new weapon node and the new wave manager match the consts. No global is inspected, because none exists.
- A player bullet that reports the player is either `player` inside the player-bullet mask, or a body left on bit 1. With `world` on bit 1, that second case looks like a wall hit. The floor still assigns its layer from the const so the call shape is already a full replace.
- An armor-piercing round and a raw round share one mask. The stamp is the only difference, so a missed mask and a missed shot are not the same bug. How the shot moves is deferred.

## Non-functional Testing

No load, security, or compliance testing. The prototype has no network, no saves, and no accounts. The resilience case that matters is scene reload: `SceneTree.paused` and the mouse mode survive `reload_current_scene()`, and `main._ready` sets both back. Pause does not skip `_ready` on a scene that call just instanced. `_ready` is not `_process`. Clearing the two flags there does not need a node whose process mode is Always.

## Risks & Limitations

- Headless stays green if `camera.current` is false, a wall length is short, or the floor skips the layer assign because bit 1 is already the default. The construction rules exist because the command cannot enforce them.
- With `world` on bit 1, a forgotten replace is a silent self-hit, not a fall through the floor. An unused bit 1 would make that mistake louder, and it was rejected because it renames the spec order. The full replace is the only guard.
- The flight algorithm, melee detection, and the pause reader are deferred. A later stage can still break them by spawning a solid bullet, by adding a faction to the movement mask, or by flagging `main` as Always. Those are named regressions. Stage 0 does not build them.
- Shop prices have no spec values. They are not invented here. A price const is added to this same file when the shop stage chooses the prices.

## Open issues closed

| Verdict item | Lock |
| --- | --- |
| Collision bits | Spec order. `world` 1, `player` 2, `enemy` 4, `cover` 8, `player_bullet` 16, `enemy_bullet` 32. No unused bit. No `LAYER_` rename. |
| Actor masks | Both factions use `world \| cover` (9). They do not scan each other. Bullet masks stay 13 and 11. |
| Pause, process mode, non-scene reload state | Root stays Inherit. No Arena node. No pause toggle in Stage 0. `main._ready` sets `paused` false and the cursor visible. Defeat and victory only call `reload_current_scene()`. |
| File list and headless parse | Keep `icon.svg` while `project.godot` points at it. Do not clear the icon path. Preload `config.gd` by path. |
| Template `ui_*` keys | See the single DISPUTED line. Default: do not erase them. |
| Bullet detector | Masks locked now. Ray versus `Area3D`, skin, clearance, shooter exclude, and the once-per-body list are deferred. No bullet node in Stage 0. |
| Const names, values, and who writes upgrades | Section 5 names and values, unchanged. Weapon methods write gun fields. `wave_manager` holds the cover bonus. The shop does not assign those fields. |
| Arena mesh | `BoxMesh` floor sharing its size with `BoxShape3D`, top at y = 0. Wall length is the floor side plus `WALL_THICKNESS`. |

## Changes from round 1

- The spec table is now in the Stage 0 `config.gd`, with the spec identifiers and the spec numbers. Round 1 waited until a later stage read them, and the other proposals filled that gap with renamed consts and different magnitudes.
- `main._ready` now clears `paused` and the cursor. Round 1 said defeat and victory reload and do nothing else, which leaves tree flags set across the reload.
- Corner length is a construction rule. Round 1 left a corner gap to a headed look. The rule adds no node.
- The detector is fully deferred. Round 1 still allowed an area or a masked ray and talked about a stamp response in flight terms. Masks do not need that choice.
- Flight consts that are not in the spec (`BULLET_SKIN`, `BOUNCE_SKIN`, `BULLET_CLEARANCE`) are not in the file.
- Unchanged, because they already matched the spec and the simpler fix: const class, path preload, `has_action` guard, distinct input events, spec bit order, movement mask 9, static cover, box floor, no Arena, no action-name consts, no test harness, weapon and wave-manager ownership.

## Stage 0 file list

| Path | Role |
| --- | --- |
| `res://project.godot` | Names `res://scenes/main.tscn` as the main scene. No autoload entries. No custom `[input]` actions. The template icon path stays `res://icon.svg`. |
| `res://icon.svg` | Template file. Kept because `project.godot` references it. Not a game asset. Do not delete it and do not clear the setting. |
| `res://default_env.tres` | Only if the template `project.godot` already points at it. Same rule as the icon: a named path must exist. The visible environment is still built in code. Do not author a second look file. |
| `res://scenes/main.tscn` | Root `Node3D` with `main.gd` attached. No child nodes in the file. |
| `res://scripts/main.gd` | Arena, camera, light, input registration. Preloads `config.gd` by path. |
| `res://scripts/config.gd` | `class_name Config`. Constants only. |

No `res://assets/`, no `res://tests/`, no second scene. Deleting `icon.svg` and clearing the icon setting also avoids a missing resource, and it is more edits than the template already satisfies. Leaving the file while clearing the path keeps a file Stage 0 does not load. The pair stays as the template wrote it.

`main.gd` loads config with `preload("res://scripts/config.gd")`. Headless then parses `config.gd` by path. A syntax error fails `godot --headless --quit` even when the global class cache was never written.

## Deferred files

Do not create these in Stage 0. An empty stub is not parsed by headless unless something preloads it, so it neither proves the file parses nor marks the feature as missing. Create each script in the stage that first needs it. The script that instances a node preloads that script by path.

- `player.gd` — current hit points, copied from `PLAYER_MAX_HP`. Creates one child with `weapon.gd`. While that child reports a reload, speed is `PLAYER_SPEED` multiplied by `RELOAD_MOVE_SPEED_MULT`. The player does not store ammo.
- `weapon.gd` — the only later seam. Owns the gun's run state and stamps each shot. This debate does not design its enum.
- `enemy_runner.gd` — movement uses the actor mask. Melee detection is chosen in that stage. No melee layer.
- `enemy_shooter.gd` — stamps enemy shots.
- `bullet.gd` — created in the shooting stage. Reads the stamp and uses the bullet mask. The flight algorithm is not chosen here.
- `cover.gd` — static body. Max hit points assigned from `COVER_HP` plus the wave manager's bonus.
- `wave_manager.gd` — holds the run's cover bonus. Spawns covers and restores intact ones.
- `shop.gd` — calls the weapon and the wave manager. Does not own a second copy of the numbers.
- `hud.gd`

No weapon interface, no second weapon script, no entity `.tscn`, no spawn marker, no pause-only node in Stage 0.

## `config.gd` shape

`config.gd` is a `class_name Config` script of `const` values. It is not an autoload. It has no `var`, no `static var`, and no `reset()`.

Two groups live in this file from Stage 0 on. Group one is spec section 5, identifiers and values unchanged. Group two is the arena, the six layer bits, the three mask expressions, and the shop coefficients the spec states in prose. Action-name strings are not consts. There are no aliases: not `MAGAZINE_SIZE`, `RESERVE_AMMO`, `PLAYER_HP`, `MOVE_SPEED`, `AP_BOUNCE_MAX`, `LAYER_WORLD`, or `SPAWN`.

Spec section 5, locked as written:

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

Wave counts from the same section. The spec states them as figures, not as identifiers. These names are the ones later stages use, in this file:

| Const | Value |
| --- | --- |
| `WAVE_COUNT` | `3` |
| `WAVE_1_RUNNERS` | `6` |
| `WAVE_2_RUNNERS` | `6` |
| `WAVE_2_SHOOTERS` | `2` |
| `WAVE_3_RUNNERS` | `8` |
| `WAVE_3_SHOOTERS` | `4` |

Shop coefficients the spec states in prose (reload time 20% lower per level, max 2; magazine plus 2, one level; cover plus 1). They are consts so the formula cannot become a literal, and so `^` cannot be copied in place of a power. In GDScript the caret is bitwise XOR. The weapon scales with a power.

| Const | Value |
| --- | --- |
| `RELOAD_LEVEL_SCALE` | `0.8` |
| `RELOAD_MAX_LEVEL` | `2` |
| `MAG_BONUS` | `2` |
| `MAG_MAX_LEVEL` | `1` |
| `COVER_BONUS_HP` | `1` |

Shop prices are the only gameplay numbers with no spec value. They are not given a placeholder in Stage 0.

Arena and presentation consts. The spec does not quantify these. One value each, so Stage 0 can be built. A later change replaces the literal in this file only.

| Const | Value | Why |
| --- | --- | --- |
| `ARENA_HALF_EXTENT` | `20.0` | Floor is 40 by 40. |
| `WALL_HEIGHT` | `3.0` | Walls rise from y = 0. |
| `WALL_THICKNESS` | `1.0` | Corner length uses this. |
| `FLOOR_THICKNESS` | `1.0` | Box from y = -1 to y = 0. |
| `PLAYER_SPAWN` | `Vector3(0, 0, 0)` | Camera target. Not named `SPAWN`, which collides with `SPAWN_INTERVAL`. No marker node. |
| `CAMERA_PITCH_DEGREES` | `60.0` | Elevation above the horizontal. Spec. |
| `CAMERA_DISTANCE` | `24.0` | Along the view line. |
| `BACKGROUND_COLOR` | `Color(0.02, 0.02, 0.025)` | Flat dark background. |
| `AMBIENT_COLOR` | `Color(0.25, 0.25, 0.3)` | Weak environment color. |
| `AMBIENT_ENERGY` | `0.35` | Weak environment. |
| `LIGHT_ENERGY` | `0.85` | One directional light. |
| `LIGHT_YAW_DEGREES` | `45.0` | Used with `look_at`, not as `rotation.x`. |
| `LIGHT_ELEVATION_DEGREES` | `40.0` | Down toward the spawn. A positive `rotation.x` in Godot 4 pitches up, so the light is not aimed by assigning this number to `rotation.x`. |
| `FLOOR_COLOR` | `Color(0.08, 0.08, 0.09)` | Dark gray. |
| `WALL_COLOR` | `Color(0.14, 0.14, 0.16)` | Slightly lighter than the floor. |

Layer and mask consts are in the next section. They live in this same file.

Runtime upgrades do not live in `config.gd`. They live on nodes the scene reload destroys.

- The weapon node holds reserve, rounds in the magazine, magazine size, reload time, reload level, magazine level, and whether a reload is in progress. Creation copies the consts. Reserve starts at `START_RESERVE` (12). The magazine starts full at `MAG_SIZE` (6) and armor-piercing, which is the spec's starting magazine. Levels start at 0, so reload time starts at `RELOAD_TIME` (2.5) and magazine size starts at 6. The shop's two gun purchases are methods on this node. The method spends reserve and recomputes its own fields: reload time is `RELOAD_TIME` times `RELOAD_LEVEL_SCALE` to the power of the level, and magazine size is `MAG_SIZE + MAG_BONUS * level`, capped by the max level consts. The shop does not assign `reload_time` or magazine size. A direct write from `shop.gd` is a second writer and can apply the 20% twice or store a time that does not match the level.
- `wave_manager` holds the cover bonus, starting at 0. The shop sets it to `COVER_BONUS_HP` once. It does not add 1 again if the field is already 1. Spawning a cover, and restoring an intact cover, assigns that cover's max from `COVER_HP + bonus`. The assignment is not an increment. Current hit points of an intact cover are set back to that max. The weapon is not given this field.
- Player hit points live on the player node, copied from `PLAYER_MAX_HP`.

Defeat and victory call `reload_current_scene()` and nothing else. The new scene's `_ready` sets `paused` to false and the mouse mode to visible, then builds. New gameplay nodes copy the consts again. The bonus field is 0 because the wave manager is new. There is no `reset()` to forget. An upgrade leaks into the next run only if something stores it outside the scene.

`paused` and the mouse mode are tree state, not scene state. Clearing them in `_ready` is the one writer. A second clear on the restart call site can be skipped by a later call site. `_ready` still runs when the tree was paused at the moment of the reload, because pause skips process, physics, and input on pausable nodes, and it does not skip `_ready` for the scene that was just instanced. That is why the clear does not need an Always ancestor.

## Collision layer bits and mask table

Store bit values under the spec's layer names. Do not rename them to `LAYER_WORLD` and the rest. Assign with `collision_layer` and `collision_mask` so the whole bitmask is replaced. The engine default on a new `CollisionObject3D` is layer 1, mask 1. `set_collision_layer_value` and `set_collision_mask_value` turn one 1-based index on or off and leave every other bit, including bit 1. Passing a bit value such as 16 into `set_collision_layer_value` enables layer 16, not `player_bullet`.

Godot 4 detection is one-directional. A notices B only when B's layer is in A's mask. `move_and_slide` uses the mover's mask. The other object's mask does not have to agree.

`world` is bit 1 on purpose. That is the spec list order, and it is `1 << (layer - 1)` for layers 1 through 6. Leaving bit 1 unused also survives a forgotten assignment, by making the body fall instead of counting as a wall. It does that by inventing a seventh slot the spec does not name. The spec order is the closer lock. The cost is part of the lock: a body that never replaces its layer is already on `world`. The player-bullet mask includes `world`, so that body is reported as a wall hit. Own-faction safety does not save it. Stage 0 floor and walls still assign both integers from these consts, even though the floor's default layer is already 1. A missing layer assign on the floor looks correct and teaches the wrong pattern.

| Name | Bit | Who is on it |
| --- | --- | --- |
| `world` | 1 | floor and the four walls, static bodies |
| `player` | 2 | player body, later |
| `enemy` | 4 | runner and shooter bodies, later |
| `cover` | 8 | cover static bodies, later |
| `player_bullet` | 16 | player bullet detectors, later |
| `enemy_bullet` | 32 | enemy bullet detectors, later |

Mask consts are the OR of those bits. The integer is the value of that expression. It is not a second literal.

| Const | Expression | Value | Used by |
| --- | --- | --- | --- |
| `MASK_ACTOR_MOVE` | `world \| cover` | 9 | player and enemy |
| `MASK_PLAYER_BULLET` | `world \| enemy \| cover` | 13 | player shots |
| `MASK_ENEMY_BULLET` | `world \| player \| cover` | 11 | enemy shots |

| Object | Kind | Layer | Mask | What that mask is for |
| --- | --- | --- | --- | --- |
| Floor, walls | `StaticBody3D` | `world` (1) | 0 | They do not move. Actors stop because the actor mask includes `world`. |
| Player | `CharacterBody3D`, later | `player` (2) | 9 | Walls and cover block walking. Enemies do not. |
| Enemy | `CharacterBody3D`, later | `enemy` (4) | 9 | Same movement rule. |
| Cover | `StaticBody3D`, later | `cover` (8) | 0 | Blocks actors because actors scan `cover`. |
| Player bullet | detector, later | `player_bullet` (16) | 13 | Detects enemies, cover, and walls. Does not include `player`. |
| Enemy bullet | detector, later | `enemy_bullet` (32) | 11 | Detects the player, cover, and walls. Does not include `enemy`. |

Why these masks, and why the flight algorithm is not required to state them:

- Own-faction hits are prevented on the scanner's mask. A player bullet includes the player when `player` is in mask 13, and also when the player is still on `world` because its layer was never replaced. Adding `player_bullet` to the player's mask does not create the first hit and does not prevent the second. The forbidden bits are `player` on mask 13 and `enemy` on mask 11.
- Armor-piercing and raw rounds share `player_bullet` and mask 13. The weapon stamps the round when it spawns the shot. `bullet.gd` reads the stamp and does not read reload state. A second player gun, outside this prototype, reuses the same bit and the same mask. Removing `enemy` from the armor-piercing mask would make a pierce look like a miss. That response rule does not choose ray versus area.
- Spec: covers and walls block movement. Runners melee the player. The spec does not say enemies are walls. `MASK_ACTOR_MOVE` is `world | cover` for both factions. Scanning each other (the other proposal's masks 26 and 22 under a shifted bit layout) pins the player on enemy bodies and turns the reload fight into a crowd-block test. Melee is not given a row, a layer, or a slot in either bullet mask. Stage 3 chooses the melee check. Navigation (agent versus straight-line slide) is left there too. Both need bodies that scan `world` and `cover`. The matrix does not depend on either choice.
- Bullet versus bullet is not in either bullet mask.
- Aim is not a row. It is a mathematical intersect of the camera ray with the floor plane at player height. It must not be a physics query left on the default all-layer mask.
- `AP_MAX_RICOCHETS` is 2. The spec allows that many ricochets off walls and cover. The contact after those two ends the shot and does not damage cover. Enemy hits do not spend a ricochet. How the next segment is started is the deferred flight algorithm, not a Stage 0 const.
- The spec's per-shot list of enemies already damaged is part of that same later algorithm. It is not a node, a layer, or a const in Stage 0.

Stage 0 builds only the floor and walls, and it sets their layer to `world` and their mask to 0 by replacing the bitmask. Nothing assigns a bit outside this table.

## How `main.gd` builds the arena

`main.tscn` is a root `Node3D` plus the script. `_ready` creates the rest with code construction. No `.tres` authored for looks, no imported mesh, no navmesh, no marker, no Arena parent.

Order inside `_ready`: set `get_tree().paused` to false, set the mouse mode to visible, register input, then build. Every size, color, energy, and angle comes from `Config`.

- Root `process_mode` stays Inherit. Stage 0 does not set it and does not toggle `paused` when Escape is pressed. Registering `pause` is Stage 0. Implementing pause is the polish stage.
- `WorldEnvironment`, with an `Environment` built in code: background is `BACKGROUND_COLOR`, ambient is `AMBIENT_COLOR` at `AMBIENT_ENERGY`. No sky resource.
- `DirectionalLight3D`, energy `LIGHT_ENERGY`, shadows off. Aimed with `look_at` toward `PLAYER_SPAWN` from `LIGHT_YAW_DEGREES` and `LIGHT_ELEVATION_DEGREES` downward. Not aimed by writing the elevation into `rotation.x`.
- `Camera3D` with `current` true. It sits on the +Z side of `PLAYER_SPAWN`, at `CAMERA_PITCH_DEGREES` above the horizontal, `CAMERA_DISTANCE` along that view line: height is distance times sin of the pitch, back offset is distance times cos of the pitch. Then it looks at `PLAYER_SPAWN`. Yaw is fixed. It does not follow the mouse. Stage 0 has no player, so the camera does not follow yet. If `current` stays false, a headed launch shows an empty viewport and headless still passes.
- Floor: `StaticBody3D`, layer `world`, mask 0. Child `CollisionShape3D` with a `BoxShape3D`, and child `MeshInstance3D` with a `BoxMesh` of that same size, dark `StandardMaterial3D` from `FLOOR_COLOR`. Thickness is `FLOOR_THICKNESS`. The top is y = 0. A `PlaneMesh` has no thickness, so it needs a second shape that can drift from the visible floor. One box is the smaller pair and both shapes share one size. The spec lists `PlaneMesh` as an allowed primitive, not as the floor.
- Four wall `StaticBody3D` nodes, same box pair, `WALL_COLOR`. Inner face on the floor edge. Height is `WALL_HEIGHT`, rising from y = 0. Thickness is `WALL_THICKNESS`. Length is `2 * ARENA_HALF_EXTENT + WALL_THICKNESS`, so each end passes the corner and meets the perpendicular wall. A corner gap is a seam a slide can leave through, and headless cannot see it. The length formula closes it without another node.
- No player, bullets, covers, enemies, HUD, or spawn-marker nodes.

The cursor is set visible in `_ready` because aim and the shop both need a cursor, and a later captured mode would otherwise survive the reload. Stage 0 does not capture the mouse.

## Where input is registered

One function, called from `main._ready` only, after the pause and mouse lines. Not from an autoload, not from `project.godot`, not from both.

The function registers these names: `move_forward`, `move_back`, `move_left`, `move_right`, `fire`, `reload`, `pause`. Bindings: W A S D as physical keycodes, world axes (forward is -Z, back is +Z, left is -X, right is +X), left mouse button for fire, R for reload, Escape for pause. The strings live in this function. Later readers use the same spellings. `config.gd` does not copy them. Aim is not an action.

Duplicate registration:

- Call `add_action` only when `has_action` is false. The second `_ready` after `reload_current_scene()` then does not push `InputMap already has action`.
- Then call `action_add_event` only on the first add. Each binding is a new `InputEvent`. The map stores the object by reference. Reusing one `InputEventKey` and adding it again overwrites the stored binding.
- Do not `erase_action` and re-add on every `_ready`. That drops a held key.
- Do not register `ui_cancel`, `ui_accept`, or the `ui_up` / `ui_left` / `ui_right` / `ui_down` names. Those names already exist. `add_action("ui_cancel")` errors on a fresh process, which headless does catch. Pause is `pause`.

Stage 0 registers the actions and does not implement movement, firing, reload, or pause. The guard is in this stage because headless never calls `_ready` twice.

The node that later toggles `get_tree().paused` must be `PROCESS_MODE_ALWAYS`, and it must not be an ancestor of the player, enemies, or bullets. A pausable node does not receive the second Esc, so pause sticks. Always on the game root does the opposite: Inherit children keep running. Stage 0 does not create that node, and it does not create an Arena child to hold the world. The pause stage adds the reader. It does not get there by flagging `main`.

## What headless does and does not prove

`godot --headless --quit` fails a missing main scene, a missing script path, a parse error in `main.gd` or in the preloaded `config.gd`, a missing `icon.svg` while `project.godot` still points at it, and an `add_action` of a built-in name on first boot.

It does not prove a dark picture, a current camera, wall corners, the `has_action` guard, shop-stat reset, or any collision row. Those stay observable by the structure above plus one headed launch. Do not add a test runner.

## Rejected alternatives

- **Autoload `Config`, or `static var` run state, with a `reset()` beside `reload_current_scene()`.** Autoload `_ready` does not run again. A missed `reset()` keeps magazine size, reload time, and cover bonus, with no console error.
- **Renamed gameplay consts and non-spec magnitudes.** `MAGAZINE_SIZE`, `RESERVE_AMMO` at 24, `PLAYER_HP`, `MOVE_SPEED`, `RELOAD_TIME` at 1.2 or 1.5, `RELOAD_MOVE_SPEED_MULT` at 0.6, and `AP_BOUNCE_MAX` are not the spec. The spec names are `MAG_SIZE` 6, `START_RESERVE` 12, `PLAYER_MAX_HP` 100, `PLAYER_SPEED` 6.0, `RELOAD_TIME` 2.5, `RELOAD_MOVE_SPEED_MULT` 0.5, and `AP_MAX_RICOCHETS` 2. A wrong reserve changes the reload hypothesis before anyone plays it.
- **Shop assigns current reload time and magazine size on the weapon.** The weapon method is the one writer. A shop assignment can double-apply the scale.
- **Cover bonus stored only on covers alive at purchase, or stored on the weapon.** New covers would copy the bare `COVER_HP`. The weapon is not the cover's owner.
- **Restoring covers by `reload_current_scene()`.** That wipes the weapon's purchases.
- **Action-name consts in `config.gd`.** A second list beside the only writer.
- **Bit 1 left unused, `world` = 2 through `enemy_bullet` = 64, or `LAYER_` prefixes.** Spec order is the layer list, starting at `world` = 1. The unused bit is a second mechanism for a missed replace that the full bitmask assign already forbids.
- **`set_collision_layer_value` on a fresh body.** Bit 1 stays on. The body is `world` plus whatever was added.
- **Player and enemy movement masks that include each other.** The spec's blockers are covers and walls. Cross-faction body blocking is the pinning bug. Enemy-versus-enemy stays off for the same reason. No disputed mask remains.
- **Locking `intersect_ray`, an exclude list, a skin, a clearance, `hit_from_inside`, or a once-per-body registry in this debate.** The masks are stated without them. Stage 0 adds no bullet node. Those consts are not in the spec, so they are not given stand-in names.
- **`PROCESS_MODE_ALWAYS` on `main`, an Arena parent, and a pause toggle in Stage 0.** The reload clear fits in `_ready`. The Always reader is a later non-ancestor. An Arena exists only to make that Always root safe, and Stage 0 does not need it. Toggling pause now implements the polish stage.
- **Deleting `icon.svg`, or clearing the icon path and leaving the file.** Both a deleted pair and the untouched template pair pass headless. The template pair is the smaller change. A dangling path is the failure.
- **`class_name` without a path preload.** The acceptance command can miss a parse error in `config.gd` on a cold cache.
- **`PlaneMesh` floor over a separate box collider.** Two shapes for one floor. The box mesh and the box shape share one size.
- **A corner gap left for a headed look, with no length rule.** The length formula uses consts already required for the walls.
- **Hand-written entity scenes, a navigation mesh, materials as `.tres`, a run-state autoload, an event bus, or a weapon interface.** Extra files, and imported resources make `--quit` lie. The shop writes the weapon node and the wave manager.
- **Test runner, empty copies of the nine later scripts, or a weapon-switch action.** Out of scope.

## Edge cases the structure must not make untestable

- Death or victory reloads the scene. Starting hit points, reserve (12), magazine contents (`MAG_SIZE`, armor-piercing), magazine size, reload time (2.5), upgrade levels, and cover bonus match the consts. `paused` is false and the cursor is visible because `_ready` set them. No `reset()` runs.
- The same gun purchase and the same cover bonus are still there on the next wave. The wave gap does not reload the scene. Intact covers are restored by assigning `COVER_HP` plus the wave manager's bonus. A cover spawned later uses that same sum.
- Applying the bonus by adding 1 to a max that already includes 1 stacks the purchase. Restore and spawn assign the sum.
- Reloading the scene twice does not print `InputMap already has action`. Held keys are not cleared by deleting the action. Each binding is its own `InputEvent` object.
- A player bullet does not count the player, and an enemy bullet does not count an enemy, only when the owner's layer was replaced and the owner bit is absent from that bullet's mask. An owner left on bit 1 is `world`, and mask 13 includes `world`.
- The player and a runner cannot walk through a wall or a cover. They can occupy the same space. Getting stuck on an enemy is a regression against mask 9.
- A body spawned without a bitmask replace is on `world` with mask 1. `set_collision_layer_value` leaves that bit set.
- Aim uses the floor plane at player height. It does not use a physics query left on every layer.
- Esc is the `pause` action. Registering it does not call `add_action` on `ui_cancel`. When pause is later turned on, the node that reads `pause` still runs, and the player, enemies, and bullets do not. That node is not `main`.
- `godot --headless --quit` fails if `config.gd` or `main.gd` does not parse, if the main scene path is wrong, or if `project.godot` points at a missing icon. It is not proof that the arena is dark or that reload is safe.
- WASD uses physical keycodes. The camera does not yaw. The cursor is set visible on every `_ready`.
- No imported asset is added, so a clean `--quit` is not confused with a half-finished editor import.

## DISPUTED

DISPUTED: do not erase template W, A, S, D, and Escape events from `ui_up`, `ui_left`, `ui_down`, `ui_right`, and `ui_cancel`; Stage 0 only registers `move_forward`, `move_back`, `move_left`, `move_right`, `fire`, `reload`, and `pause`, and later pause reads `pause`.

That default is the simpler spec-closest option that still lets Stage 0 be built. The spec says to add actions in code and not to hand-edit the input map. It does not say to rewrite the template actions. `pause` and `ui_cancel` are different actions, so a control that handles `ui_cancel` does not consume `pause`. The shop is specified as mouse buttons. The erase walk is extra code on every `_ready` for a bug the separate action already avoids.

## Requirements Coverage

### Major requirements

| Requirement | Where this proposal meets it |
| --- | --- |
| Lock file layout, `config.gd`, layers, and arena construction before gameplay code. | File list, spec const table, bit table, mask table, and the `main.gd` node list. |
| Godot 4, typed GDScript, no C#. | The named scripts. No C# project. |
| No external assets. Primitives and in-code materials only. | Box meshes, box shapes, materials and an `Environment` created in `_ready`. The template icon is not a game asset. |
| Logic under `res://scripts/`. Only required scene is `res://scenes/main.tscn` with `main.gd`. | Stage 0 file list. Later scripts are names plus the owner of each run number. |
| Build nodes from code. Do not add entity scenes. | `main.tscn` is root plus script. No marker, no Arena, no entity scenes. |
| Every gameplay number and every collision layer number lives in `config.gd`. | Spec section 5 is copied under its own names and values. Layers and masks are consts. Action names stay in the registration function. |
| `InputMap.add_action` in code. Do not hand-edit the input map. | One guarded function in `main._ready`. `project.godot` has no custom actions. Template `ui_*` events stay (DISPUTED default). |
| Layers `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`, used the same way later. | Bits 1, 2, 4, 8, 16, 32. Stage 0 applies `world` and mask 0. No seventh bit. |
| Bullets do not hit their owner faction. Armor-piercing rounds pierce enemies and bounce off walls and cover up to `AP_MAX_RICOCHETS` without damaging cover. Raw rounds vanish on walls and cover. Enemy bullets damage the player and cover. Covers and walls block movement. | Masks 13, 11, and 9. Cover is a static body. The stamp distinguishes the two player shots. The detector that applies those masks is deferred. |
| Shop may change only reload time, cover bonus HP, and magazine size. Scene reload restores the starting numbers. | No autoload and no `static var`. Gun numbers live on the weapon. Cover bonus lives on the wave manager. `_ready` clears `paused` and the cursor, which are the non-scene leftovers. |
| Weapon state machine is not designed here. A place for `weapon.gd` remains. | Deferred file. Data owner and shot stamp only. |
| Stage 0: project, folders, config, input, dark arena, `godot --headless --quit`, no parse or missing-resource errors. | File list, path preload, in-code environment and light, `camera.current`. |
| Do not implement Stages 1–6 or the out-of-scope list. Simplest path to the interrupted-reload hypothesis. | No stubs, no harness, no bus, no second weapon, no pause toggle, no bullet node. |
| Camera about 60 degrees, not yawing with the mouse. WASD world-relative. While reloading, speed is multiplied by `RELOAD_MOVE_SPEED_MULT`. | `CAMERA_PITCH_DEGREES` is 60, aimed at `PLAYER_SPAWN`. Physical WASD. The multiplier const is `0.5`. |
| Spec starting numbers, including `RELOAD_TIME` 2.5, `MAG_SIZE` 6, `START_RESERVE` 12, `AP_MAX_RICOCHETS` 2. | The section 5 table. No renamed stand-ins. |

### Assumptions

- Defeat and victory are the only full-run restarts, and both are `reload_current_scene()`. The shop and the gap between waves keep the same scene.
- `_ready` runs on the instanced scene even when the tree was paused. That is why `paused = false` in `_ready` clears a stuck pause without an Always root.
- "Intact covers are restored between waves" assigns hit points on the existing cover nodes from `COVER_HP` plus the wave manager's bonus. It does not reload the scene and does not revive destroyed covers.
- The player creates one weapon child when the player stage exists. Stage 0 does not create either node. The starting magazine is full and armor-piercing.
- Runners melee without joining `MASK_ACTOR_MOVE`. How they detect the player, and whether movement is a navigation agent or a slide, is left to Stage 3.
- Armor-piercing and raw rounds are the same layer. The weapon stamps the response. The flight algorithm that honors `AP_MAX_RICOCHETS` is left to the shooting stage.
- Shop prices are unspecified. They are added to `config.gd` in the shop stage. They are not given fake values now.
- Arena sizes, colors, and light angles in the assumption table are the Stage 0 visuals. They are not spec magnitudes.
- The default `icon.svg` stays so `project.godot` does not point at a missing file.
- Stage 0 registers `pause` and does not toggle `get_tree().paused`. The process-mode exception is created with the pause behavior, on a node that is not an ancestor of the gameplay bodies.
- No clarifications were provided.

### Confirmation

Every major requirement above has an owner in this proposal. The one point not fully agreed is the template-key erase, marked DISPUTED with the default Stage 0 can be built from: do not erase those events. Nothing from the out-of-scope list was added.
