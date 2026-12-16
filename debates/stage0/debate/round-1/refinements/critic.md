# Edge-Case Critic — Round 1 Refinement

Stage 0 is still a Godot project, one scene, a const `config.gd`, input registration, and a dark arena built from code. No test framework, no CI, no extra scenes, no event bus, no second weapon, no menus, no audio, no saves. The lock exists so five failures stay visible without extra nodes: duplicate `InputMap` actions after `reload_current_scene()`, run state surviving that reload, bullets hitting their owner faction, a blocking bullet body making pierce unobservable, and a headless load that misses parse or missing-resource errors in the files Stage 0 actually ships.

## Revised Testing Strategy

Acceptance stays the spec's own check. `godot --headless --quit` loads the main scene, runs `_ready` once, and quits. It fails a missing main scene, a bad script path, a parse error in `main.gd` or in `config.gd` preloaded by path, a dangling icon path, and `add_action` of a built-in name on first boot. It does not render, so it cannot see darkness, `camera.current`, or a missing floor. A fresh process builds `InputMap` once, so it cannot see the reload guard.

The architecture does not add a harness for the gaps that command cannot see. Each mutable fact has one owner whose lifetime matches the fact: consts for starting numbers, scene nodes for shop upgrades, scanner masks for faction hits, a full bitmask replace for the engine default. A wrong lifetime or a wrong mask shows up as a wrong run, a console error, or a body that collides as world. The correct lifetime needs no extra `reset()` call.

## Critique decisions

### Accepted from Simple Prototype

1. **Spec-order layer bits.** Accepted. `world` is bit 1, then player 2, enemy 4, cover 8, player bullet 16, enemy bullet 32. The unused layer 1 and the inspector-versus-bit table are dropped. The decision criterion picks the simpler numbering that matches the spec's list order. The loud-fall sentinel was a second mechanism for a mistake the full bitmask replace already forbids. The cost of this acceptance is stated as its own failure mode below: with `world` on bit 1, skipping the replace makes the body into world, and player bullets will report it.
2. **Melee `Area3D` row.** Accepted. This debate does not design runner melee. The movement mask stays `world | cover`. No new object kind is locked.
3. **`Marker3D` named Spawn.** Accepted. The camera looks at the spawn `Vector3` in `config.gd`. The later player is created at that same constant.
4. **`PROCESS_MODE_ALWAYS` on the scene root.** Accepted. Stage 0 does not pause. Always on an ancestor keeps every Inherit child running while the tree is paused, so the first real pause would not pause the player, enemies, or bullets. The root stays on the engine default (Inherit).
5. **Action-name constants in `config.gd`.** Accepted. The spec puts gameplay numbers and collision numbers in that file. The seven names have one writer, the registration function. A second string list can drift from `add_action`. A later misspelled query errors when the action is read, so the drift is visible without a const table.
6. **`Area3D` as the only legal bullet class.** Accepted, with one condition. The lock is "detector, not a blocking body" plus the mask row. `bullet.gd` may use an area or a ray. A ray that uses the bullet's mask also pierces. A ray left on the default all-layer query mask does not: that query hits the shooter, and the layer table cannot see it. A `CharacterBody3D` or `RigidBody3D` whose mask includes the target still stops on the first body, so pierce stops being a choice.
7. **Corner-overlap as a construction rule.** Accepted. Four walls sit on the floor edges. Lengths come from `config.gd`. A corner gap is a number a headed look can correct. Headless cannot see it, and the architecture lock does not add a second geometry rule for it.

### Accepted from Extensible Architecture

1. **Gun numbers have one owner.** Accepted. The weapon node owns reserve, rounds in the magazine, magazine size, reload time, both upgrade levels, and whether a reload is in progress. The player owns hit points only. Splitting reserve onto the player made the interrupt transaction cross `player.gd`, and the shop had no named writer for the ammo it spends. Restart still frees the player either way; the defect was ownership, and it would show up before any second weapon exists.
2. **Cover bonus has the run's lifetime.** Accepted. A bonus stored only as `max_hp` on covers that already exist at purchase time does not reach covers a later wave spawns. `wave_manager.gd` holds the run's cover bonus, starting at 0. The shop adds +1 there, once. Spawn and intact-cover restore assign each cover's max from the cover const plus that field. The weapon is not told about cover. An autoload or a `static var` is still forbidden: either survives `reload_current_scene()`, and the next run is a different game.
3. **The weapon stamps the shot.** Accepted. Armor-piercing versus raw is the weapon's reload outcome. `weapon.gd` stamps that outcome when it spawns the shot. `bullet.gd` reads the stamp, uses the shared player-bullet mask, and does not read reload state. `enemy_shooter.gd` stamps enemy shots. A second player gun, outside this prototype, reuses the player-bullet bit and the same mask. A new layer so the bullet script can tell guns apart is the failure this stamp prevents.
4. **The six named layers are a closed set.** Accepted as a ban, rejected as a reason to keep a hole (see rejections). No gameplay const names a seventh bit. No script assigns a layer outside the table.
5. **One writer per upgrade.** Accepted. The shop asks the weapon node to buy the reload change and the magazine change. The weapon spends its own reserve and applies the spec coefficients from `Config` when those consts exist (−20% reload time, max 2; magazine +2, max 1). The shop asks `wave_manager` for the cover bonus. The shop does not keep a second copy of those numbers and does not write ammo on the player.
6. **No weapon-switch action, no stub, no interface, no bus.** Accepted. Already out of scope. Stated so the seam stays the one script the spec names.

### Rejected

1. **Keep layer 1 unused (Extensible Architecture).** Rejected. The critiques disagree, and the simpler spec-closest numbering wins. Spec order uses bit 1 for `world`, so there is no unnamed hole for a later gun to claim. The sentinel's job (a forgotten body must not count as world) moves onto the replace rule, which is mandatory for every body. Keeping both a hole and a replace rule was two mechanisms for one mistake.
2. **Keep `PROCESS_MODE_ALWAYS` on `main` (Extensible Architecture).** Rejected. It does not help the weapon seam, and it breaks the pause the spec does ask for later. Inherit children of an Always root keep simulating. The pause edge case stays in the failure list as a constraint on the later toggle node, not as a flag set in Stage 0.
3. **Keep the melee area row (Extensible Architecture).** Rejected as a locked object. Accepted as a negative constraint only: do not fold melee into the bullet masks, do not give melee a named layer, and do not add `enemy` or `player` to the actor movement mask to make melee "work." Stage 3 chooses the detector. The matrix does not depend on that choice.

## Changes Made

- Renumbered layers to spec order and deleted the unused-default column.
- Deleted the spawn marker, the root process-mode change, the melee row, the action-name consts, the corner-overlap rule, and the `Area3D`-only bullet lock.
- Moved gun run state onto the weapon node and the cover bonus onto `wave_manager`.
- Made shot policy a stamp on the projectile so `bullet.gd` does not grow per-weapon branches or a new layer.
- Kept the const class, the path preload, the `has_action` guard, distinct `InputEvent` objects, the `pause` action, owner-omitting bullet masks, static cover, the box floor, floor-plane aim, and the refusal of a test harness.
- Rewrote the failure list so it records those dropped nodes as things Stage 0 must not add back, and records the new owners as the way restart and pierce stay observable.

## Stage 0 file list

| Path | Role |
| --- | --- |
| `res://project.godot` | Names `res://scenes/main.tscn` as the main scene. No autoload entries. No custom `[input]` actions. |
| `res://icon.svg` | Engine default only, and only if `project.godot` references it. A dangling icon path is a missing-resource error. Not a game asset. |
| `res://scenes/main.tscn` | Root `Node3D` with `main.gd` attached. No child nodes in the file. |
| `res://scripts/main.gd` | Arena, camera, light, input registration. Preloads `config.gd` by path. |
| `res://scripts/config.gd` | `class_name Config`. Constants only. |

No other folders. No `res://assets/`, no `res://tests/`, no second scene.

`main.gd` loads config with `preload("res://scripts/config.gd")`. Headless then parses `config.gd` by path. A syntax error fails `godot --headless --quit` even when `.godot/global_script_class_cache.cfg` was never written. A bare `class_name` with no path preload can hide that error on a clean tree.

## Deferred files

Do not create these in Stage 0. An empty stub is not parsed by headless unless something preloads it, so it neither proves the file parses nor marks the feature as missing. Create each script in the stage that first needs it:

- `player.gd` — hit points only. Creates one child with `weapon.gd`. Movement reads that child's reload-in-progress flag and multiplies by the reload speed const once that const exists.
- `weapon.gd` — the only later seam. Owns the gun's run state and stamps each shot. This debate does not design its enum.
- `enemy_runner.gd` — movement uses the actor mask. Melee detection is chosen in that stage.
- `enemy_shooter.gd` — stamps enemy shots.
- `bullet.gd` — reads the stamp, uses the bullet mask, does not read reload state.
- `cover.gd` — static body. Max hit points assigned from the const plus the wave manager's bonus.
- `wave_manager.gd` — holds the run's cover bonus. Spawns covers and restores intact ones.
- `shop.gd` — calls the weapon and the wave manager. Does not own a second copy of the numbers.
- `hud.gd`

No weapon interface, no second weapon script, no entity `.tscn`.

## `config.gd` shape

`config.gd` is a `class_name Config` script of `const` values. It is not an autoload. It has no `var`, no `static var`, and no `reset()`.

Stage 0 constants that `main.gd` reads: arena width and depth, wall thickness, wall height, wall length, floor thickness, spawn position, camera distance and height, camera pitch from horizontal (60 degrees, looking down at the spawn), directional-light energy and pitch, ambient color, background color, the six layer bits, and the three masks below. Later stages add gameplay consts to this same file when they first use them (hit points, speeds, magazine, reserve, reload time, reload move multiplier, cover hit points, armor-piercing bounce cap, shop coefficients). They do not get a second config file. Action-name strings are not consts here.

Runtime upgrades do not live in `config.gd`. They live on nodes the scene reload destroys:

- The weapon node holds reserve, rounds in the magazine, magazine size, reload time, reload-upgrade level, magazine-upgrade level, and the reload-in-progress flag. Creation copies the consts (levels start at 0). The shop's two gun purchases are methods on this node: it spends reserve and writes its own fields from the `Config` coefficients. Waves do not reload the scene, so the node keeps the purchase for the rest of the run. The player does not store ammo.
- `wave_manager` holds the cover bonus, starting at 0. The shop adds +1 once. Spawning a cover, and restoring an intact cover, assigns that cover's max from the cover const plus this field. The assignment is not an increment, so a second restore does not stack another +1. Current hit points of an intact cover are set back to that max. The weapon is not given this field.
- Player hit points live on the player node, copied from the const at creation.

Defeat and victory call `reload_current_scene()` and nothing else. The new nodes copy the consts again. The bonus field is 0 again because the wave manager is new. There is no reset call to forget. An upgrade leaks into the next run only if something stores it outside the scene.

## Collision layer bits and mask table

Store bit values. Assign with `set_collision_layer` and `set_collision_mask` so the whole bitmask is replaced. The engine default on a new `CollisionObject3D` is layer 1, mask 1. `set_collision_layer_value` and `set_collision_mask_value` turn one 1-based index on or off and leave every other bit, including bit 1. Passing a bit value such as 16 into `set_collision_layer_value` enables layer 16, not the player-bullet layer.

Godot 4 detection is one-directional. A notices B only when B's layer is in A's mask. `move_and_slide` uses the mover's mask. An `Area3D` uses the area's mask against the body's layer. The other object's mask does not have to agree.

`world` is bit 1 on purpose, matching the spec list and `1 << (layer - 1)` for layers 1–6. The consequence is part of the lock: a body that never replaces its layer is already on `world`. The player-bullet mask includes `world`, so that body is reported as a wall hit. Own-faction safety (the player bit absent from the player-bullet mask) does not save it. Stage 0 floor and walls must still assign both integers from these consts, even though the floor's default layer is already 1. A missing layer assign on the floor looks correct and teaches the wrong pattern. A missing layer assign on the later player is a self-hit.

| Name | Bit constant | Who is on it |
| --- | --- | --- |
| `world` | 1 | floor and the four walls, static bodies |
| `player` | 2 | player body, later |
| `enemy` | 4 | runner and shooter bodies, later |
| `cover` | 8 | cover static bodies, later |
| `player_bullet` | 16 | player bullet detectors, later |
| `enemy_bullet` | 32 | enemy bullet detectors, later |

`MASK_ACTOR_MOVE = world | cover` (`1 | 8 = 9`).

`MASK_PLAYER_BULLET = world | enemy | cover` (`1 | 4 | 8 = 13`).

`MASK_ENEMY_BULLET = world | player | cover` (`1 | 2 | 8 = 11`).

| Object | Kind | Layer bit | Mask | What that mask is for |
| --- | --- | --- | --- | --- |
| Floor, walls | `StaticBody3D` | `world` (1) | 0 | They do not move. Actors stop because the actor mask includes `world`. |
| Player | `CharacterBody3D`, later | `player` (2) | 9 | Walls and cover block walking. Enemies do not. Player bullets are not in this mask. |
| Enemy | `CharacterBody3D`, later | `enemy` (4) | 9 | Same movement rule. Enemy bullets are not in this mask. |
| Cover | `StaticBody3D`, later | `cover` (8) | 0 | Blocks actors because actors scan `cover`. Bullet detectors scan `cover` themselves. |
| Player bullet | detector, later | `player_bullet` (16) | 13 | Detects enemies, cover, and walls. Does not include `player`. |
| Enemy bullet | detector, later | `enemy_bullet` (32) | 11 | Detects the player, cover, and walls. Does not include `enemy`. |

Why these masks:

- Own-faction hits are prevented on the scanner's mask. A player bullet detects the player when `player` is in the bullet mask, and also when the player is still on `world` because its layer was never replaced. Adding `player_bullet` to the player's mask does not create the first hit and does not prevent the second. The forbidden bits in the bullet masks are `player` on mask 13 and `enemy` on mask 11. The forbidden leftover bit is `world` left on an actor.
- Armor-piercing and raw rounds share `player_bullet` and mask 13. Both can observe enemy, cover, and wall. The stamp chooses the response: armor-piercing damages the enemy and keeps moving, ricochets off walls and cover up to the bounce const, and does not damage cover; a raw round frees itself on enemy, wall, or cover. Removing `enemy` from the armor-piercing mask would make pierce look like a miss.
- The bullet is a detector. Overlap or a masked ray does not stop `move_and_slide` and does not stop the shot. Cover and walls stay static bodies, so actors still cannot walk through them. A solid bullet body on mask 13 stops on the first enemy and makes pierce a physics accident.
- Enemies are absent from `MASK_ACTOR_MOVE`. The spec says covers and walls block movement, and runners melee the player. It does not say enemies are walls. Body-blocking would turn the reload-interrupt fight into a pinning problem. Melee is not given a row, a layer, or a slot in either bullet mask.
- Bullet versus bullet is not in either bullet mask. The spec does not ask them to collide.
- Aim is not a row in this table. It is a mathematical intersect with the floor plane at player height. It must not be a `PhysicsRayQueryParameters3D` left on the default all-layer mask. A bullet ray, if `bullet.gd` chooses one, uses mask 13 or mask 11, not that default.

Stage 0 builds only the floor and walls, and it sets their layer to `world` and their mask to 0 with a full bitmask replace. The other constants exist now so later stages cannot invent a second numbering. Nothing assigns a bit outside this table.

## How `main.gd` builds the arena

`main.tscn` is a root `Node3D` plus the script. `_ready` creates the rest with code construction. No `.tres`, no imported mesh, no navmesh, no marker.

- Root `process_mode` stays Inherit. Stage 0 does not set it and does not set `paused`.
- `WorldEnvironment`, with an `Environment` built in code: background is a flat dark color, ambient is a dark color.
- `DirectionalLight3D`, energy and pitch from config. Enough to see the arena.
- `Camera3D` with `current = true`, placed from config at about 60 degrees above the horizontal, looking at the spawn `Vector3`. If `current` stays false, a headed launch shows an empty viewport and headless still passes.
- Floor: `StaticBody3D` with a `MeshInstance3D` (`BoxMesh`) and a matching `CollisionShape3D` (`BoxShape3D`), dark `StandardMaterial3D` created in code. Thickness comes from config. A `PlaneMesh` has no thickness.
- Four wall `StaticBody3D` nodes, same box pair, placed at the floor edges, lengths from config.
- Collision on floor and walls: layer `world`, mask 0, both assigned from the consts by replacing the bitmask.
- No player, bullets, covers, enemies, HUD, shop, or spawn-marker nodes.

Mouse mode stays at the engine default (visible cursor). Aim and the between-wave shop both need a cursor. Captured mode makes the floor-plane aim untestable.

## Where input is registered

One function, called from `main._ready` only. Not from an autoload, not from `project.godot`, not from both.

The function registers these names: `move_forward`, `move_back`, `move_left`, `move_right`, `fire`, `reload`, `pause`. Bindings: W A S D as physical keycodes (a non-QWERTY layout then does not look like a movement bug), left mouse button for fire, R for reload, Escape for pause. The strings live in this function. Later readers use the same spellings. `config.gd` does not copy them.

Duplicate registration:

- Call `add_action` only when `has_action` is false. The second `_ready` after `reload_current_scene()` then does not push `InputMap already has action`.
- Then call `action_add_event`. The engine ignores an equal event already stored on that action. Each binding gets a new `InputEvent`. The map stores the object by reference; mutating one `InputEventKey` and adding it again overwrites the stored binding (Godot issue 71888).
- Do not `erase_action` and re-add on every `_ready`. That drops a held key.
- Do not register `ui_cancel`, `ui_accept`, or the `ui_up` / `ui_left` / `ui_right` / `ui_down` names. Those names already exist. `add_action("ui_cancel")` errors on a fresh process, which headless does catch. Pause is `pause`, even though Escape also triggers `ui_cancel`.

Stage 0 registers the actions and does not implement movement, firing, reload, or pause. The guard is in this stage because headless never calls `_ready` twice, and the death-reload path arrives only later. Postponing the guard makes the first restart the first time the error appears.

The node that later toggles `get_tree().paused` must be `PROCESS_MODE_ALWAYS`, and it must not be an ancestor of the player, enemies, or bullets. A pausable node does not receive the second Esc, so pause sticks. Always on the game root does the opposite: Inherit children keep running. Stage 0 does not create that toggle node. The constraint is here so the pause stage does not "fix" Esc by flagging `main`.

## What headless does and does not prove

`godot --headless --quit` is the acceptance command. It is enough to fail a missing main scene, a missing script path, a parse error in `main.gd` or in the preloaded `config.gd`, a missing `icon.svg` that `project.godot` still points at, and an `add_action` of a built-in name on first boot.

It does not prove a dark picture, a current camera, wall placement, the `has_action` guard, shop-stat reset, or any collision row. Those stay observable by the structure above plus one headed launch of the arena. Do not add `--import`, a `-s` test script, or a CI job. `--headless --editor --quit` can quit while an import scan is still running and then report missing resources (Godot issue 77508). `--import` becomes relevant only if someone adds an imported asset, which this lock forbids. No unit, integration, contract, load, security, or chaos suite. The hypothesis is a solo playtest of an interrupted reload. A harness is not on that path.

## Rejected alternatives

- **Autoload `Config` with `var` upgrades and a `reset()` beside `reload_current_scene()`.** Autoload `_ready` does not run again. A missed `reset()` keeps magazine size, reload time, and cover bonus, with no console error. Cached node pointers on that autoload dangle after the reload.
- **`static var` run state on `class_name Config`.** Same leak across instances and across scene reload. `const` cannot hold the shop writes.
- **Reserve, magazine, or reload time on the player, with hit points.** Restart would still clear them, but the interrupt decision would not live in `weapon.gd`, and the shop would write a node this lock never named. Hit points stay on the player. Ammo does not.
- **Cover bonus stored only on covers alive at purchase time, or stored on the weapon.** New covers spawned next wave would copy the bare const. Putting the bonus on the weapon couples the gun to cover. The wave manager already lives for the run and already dies on scene reload.
- **Restoring covers by calling `reload_current_scene()`.** That wipes the weapon's purchases. The run-restart test becomes meaningless. Restore assigns the cover's max from the const plus the wave manager's field.
- **Autoload that only registers input.** First boot works. Any later call from `main._ready` throws unless it also carries the guard. One guarded function on the scene script makes first boot and reload the same path.
- **Custom actions in `project.godot` and also in code.** Forbidden by the spec. `has_action` would skip `add_action`, and `action_add_event` could still attach a second, non-identical event.
- **Action-name consts in `config.gd`.** A second list beside the only writer. The registration function is the list.
- **Layer 1 left unused, or a seventh layer for a second gun or for armor-piercing.** Spec order is the layer list. Both shot types share mask 13. The unused bit was a trap a later weapon could occupy.
- **`set_collision_layer_value` on a fresh body.** Bit 1 stays on. With `world` on bit 1, the body is world plus whatever bit was added, and player bullets report it.
- **Solid bullet bodies.** They stop on the first enemy. Pierce is no longer a stamp.
- **A bullet ray on the default all-layer query mask.** Same class of bug as aim. The ray uses mask 13 or 11.
- **Cover as only an area.** Bullets can notice it. `move_and_slide` will not stop on it.
- **Enemies in the actor movement mask.** Melee is not body-blocking. Solid enemies pin the player.
- **A melee area, a melee layer, or melee folded into a bullet mask, locked in this debate.** Stage 3 chooses the check. It does not get a new named layer.
- **Aim as a default physics ray.** The spec says the floor plane at player height.
- **`Marker3D` for the spawn, corner-overlap as a rule, `PROCESS_MODE_ALWAYS` on the root.** The constant, the wall-length const, and a later non-ancestor pause node cover those cases. The root flag makes pause fail to pause.
- **Hand-written entity scenes, a navigation mesh, materials as `.tres`.** Extra files to break, and imported resources make `--quit` lie. The spec allows one minimal `main.tscn`. Navigation stays in the Stage 3 debate. The mask table does not depend on it.
- **A run-state autoload, event bus, resource database, or weapon interface.** The shop writes the weapon node and the wave manager. Those die on scene reload.
- **Test runner, GUT, CI, empty copies of the nine later scripts, or a weapon-switch action.** Out of scope. Headless already fails parse and missing-resource errors if `main.gd` preloads `config.gd` and the main scene path is set.

## Edge cases the structure must not make untestable

The structure leaves these as direct observations. A later stage must not invent a layer, a second config, or a hidden global to reach them.

- Death or victory reloads the scene. Starting hit points, reserve, magazine contents, magazine size, reload time, upgrade levels, and cover bonus match the consts. No `reset()` runs. A purchase made before the death is gone. The check is the new weapon node and the new wave manager, not a surviving global.
- The same gun purchase and the same cover bonus are still there on the next wave. The wave gap does not reload the scene. Intact covers are restored by assigning const plus the wave manager's bonus. A cover spawned for a later wave uses that same sum. Implementing the gap as `reload_current_scene()` wipes the run, and the restart test no longer means death.
- Applying the bonus by adding +1 to a max that already includes +1 stacks the purchase. Restore and spawn assign the sum. They do not increment.
- Reloading the scene twice does not print `InputMap already has action`. Held keys are not cleared by deleting the action. Each binding is its own `InputEvent` object.
- A player bullet overlapping the player does not count as a hit. An enemy bullet overlapping an enemy does not count as a hit. Point-blank spawn inside the owner still does not, because the owner bit is absent from that bullet's mask. This holds only if the owner's layer was replaced. An owner left on bit 1 is `world`, and mask 13 includes `world`, so the player's own bullet reports a wall hit. That report is a missed `set_collision_layer`, not a ricochet.
- An armor-piercing round reports the enemy it passes through, then a wall or cover hit, and the cover's hit points do not change. A raw round reports one of those and disappears. Both use mask 13. The stamp is the only difference, so a missed mask and a missed shot are not the same bug. `bullet.gd` does not discover the stamp by reading the weapon's reload flag or by checking a second layer.
- The player and a runner cannot walk through a wall or a cover. They can occupy the same space. Getting stuck on an enemy is a regression against mask 9. Melee, when it exists, must not be implemented by adding a faction to that mask or by adding a seventh layer.
- A body spawned without a bitmask replace is on `world` with mask 1. It stands on the floor and is a target for any detector that scans `world`. `set_collision_layer_value` leaves that world bit set. Stage 0's floor must assign layer and mask from consts so the call shape is already the full replace. The floor's default layer matching `world` is not a reason to skip the layer assign.
- Aim uses the floor plane at player height. It does not strike the player capsule, a wall's vertical face, or a bullet because a query mask was left at all layers.
- Esc is the `pause` action. Registering it does not collide with `ui_cancel`. When pause is later turned on, the node that reads `pause` still runs, and the player, enemies, and bullets do not. That node is not `main` flagged Always in Stage 0.
- `godot --headless --quit` fails if `config.gd` or `main.gd` does not parse, if the main scene path is wrong, or if `project.godot` points at a missing icon. It is not proof that the arena is dark, that the camera is current, or that reload is safe.
- WASD uses physical keycodes. The camera does not yaw with the mouse, so world-relative movement stays comparable across runs. The cursor stays visible.
- No imported asset is added, so a clean `--quit` is not confused with a half-finished editor import.

## Expected Impact

Restart, faction hits, and pierce are checkable by looking at one owner each. After death, the weapon node and the wave manager are new, so magazine, reload time, reserve, and cover bonus match the consts without a second reset path. Between waves those same objects are still there, so a purchase that vanished early is a scene reload used in the wrong place. A player bullet that hits the player is either the player bit in mask 13 or a body left on bit 1. An armor-piercing round that stops on the first enemy is a blocking body. An armor-piercing round that never reports the enemy is a mask that dropped `enemy`. Those are different failures, and the stamp keeps them from being hidden behind a new layer.

Dropping the marker, the melee row, the root process mode, and the sentinel layer removes objects and conventions Stage 0's headed launch and headless quit cannot observe. The pause flag on the root would have made the later pause test lie: the fight would keep running and look like "pause is broken" for a reason planted in Stage 0.

## Remaining Gaps

- Headless stays green if `camera.current` is false, the floor has no collision shape, `has_action` is omitted, or the floor skips `set_collision_layer` because bit 1 is already the default. The construction rules exist because the acceptance command cannot enforce them. One headed launch is still required for the dark arena.
- With `world` on bit 1, a forgotten replace is a silent self-hit, not a fall through the floor. The sentinel that made that mistake loud was rejected. The replace rule is the only guard, and Stage 0's floor will not demonstrate a missed layer assign.
- Pause process mode, melee detection, and area-versus-ray are deferred. A later stage can still break them by flagging `main` as Always, by putting enemies in mask 9, or by spawning a solid bullet. The lock names those as regressions. It does not build the feature.
- `ui_cancel` still fires on Escape. A later control that consumes `ui_cancel` can swallow pause unless the toggle reads the `pause` action.
- Between-wave cover restore is easy to implement as a scene reload. That passes a visual "covers are back" check and fails the run, because the weapon's purchases die too.

## Requirements Coverage

### Major requirements

| Requirement | Where this refinement meets it |
| --- | --- |
| Lock file layout, `config.gd`, layers, and arena construction before gameplay code, concretely enough to implement Stage 0. | File list, const shape, bit table, mask table, and the `main.gd` node list. |
| Godot 4, typed GDScript, no C#. | Every named script. No C# project files. |
| No external assets. Primitives and in-code materials only. | Box meshes, box shapes, `StandardMaterial3D` and `Environment` created in `_ready`. No `.tres`. |
| Logic under `res://scripts/`. Only required scene is `res://scenes/main.tscn` with `main.gd`. | Stage 0 file list. Later scripts are names plus the owner of each run number. |
| Build nodes from code. Do not add entity scenes. | `main.tscn` is root plus script. Arena nodes are created in `_ready`. No marker, no entity scenes. |
| Every gameplay number and every collision layer number lives in `config.gd`. | Const script. Masks are consts. Action names stay in the one registration function, because they are not gameplay numbers. |
| `InputMap.add_action` in code. Do not hand-edit the input map. | One guarded function in `main._ready`. `project.godot` has no custom actions. |
| Layers `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`, used the same way later. | Bits 1, 2, 4, 8, 16, 32 locked now. Stage 0 applies `world` and mask 0. No seventh bit. |
| Bullets do not hit their owner faction. Armor-piercing rounds pierce enemies, bounce off walls and cover, and do not damage cover. Raw rounds vanish on walls and cover. Enemy bullets damage the player and cover. Runners melee. Covers and walls block movement. | Masks 13 and 11, shared movement mask 9, cover as a static body, bullet as a non-blocking detector, shot stamp for the two responses. Melee detection is deferred and must not change this table. |
| Shop may change only reload time, cover bonus HP, and magazine size. Scene reload must restore the starting numbers. Autoload state survives `reload_current_scene()`. | No autoload, no `static var`. Gun numbers live on the weapon. Cover bonus lives on the wave manager. Both die with the scene. |
| Weapon state machine is not designed here. A place for `weapon.gd` remains. | Deferred file. Data owner and shot stamp only. No enum, no interface. |
| Stage 0 scope: project, folders, config, input, dark arena, headed launch, `godot --headless --quit`, no parse or missing-resource errors. | File list, preload of `config.gd`, in-code environment and light, `camera.current`. |
| Do not implement Stages 1–6 or the out-of-scope list. Simplest path to the interrupted-reload hypothesis. | No stubs, no harness, no bus, no second weapon, no menu, no extra Stage 0 nodes. |
| Camera about 60 degrees, not yawing with the mouse. WASD world-relative. | Camera const is degrees from horizontal, aimed at the spawn constant. Physical WASD. Mouse mode left visible. |

### Assumptions

- Defeat and victory are the only full-run restarts, and both are `reload_current_scene()`. The shop and the gap between waves keep the same scene.
- "Intact covers are restored between waves" assigns hit points on the existing cover nodes from the const plus the wave manager's bonus. It does not reload the scene and does not revive destroyed covers.
- The player creates one weapon child when the player stage exists. Stage 0 does not create either node.
- Runners melee without joining `MASK_ACTOR_MOVE`. How they detect the player is left to Stage 3. Navigation (agent versus straight-line slide) is left there too.
- Armor-piercing and raw rounds are the same layer. The weapon stamps which response to use. The bounce cap and the damage numbers belong in `config.gd` consts when a stage first reads them.
- The default `icon.svg` may remain so `project.godot` does not point at a missing file. It is not gameplay content.
- Stage 0 registers `pause` and does not toggle `get_tree().paused`. The process-mode exception is created with the pause behavior, on a node that is not an ancestor of the gameplay bodies.
- Shop coefficients are the spec's (−20% reload time, max 2; cover +1 once; magazine +2, max 1). They become consts when `shop.gd` is written.
- No clarifications were provided.

Nothing in the out-of-scope list was added. No critique point was left silent: the seven simplifications from Simple Prototype were accepted, the ownership and stamp points from Extensible Architecture were accepted, and keeping the unused layer, the root Always flag, and the melee row were rejected.
