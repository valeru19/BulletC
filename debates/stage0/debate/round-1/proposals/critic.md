# Edge-Case Critic — Round 1 Proposal

This is the critic's baseline, not a third product vision and not a feature expansion. Stage 0 stays a Godot project, one scene, `config.gd`, input registration, and a dark arena built from code. The baseline exists so five failures stay visible and avoidable: duplicate `InputMap` actions after `reload_current_scene()`, autoload (or static) run state surviving that reload, bullets hitting their own faction, armor-piercing pierce versus cover blocking movement, and a headless load that reports parse or missing-resource errors for the files Stage 0 actually ships.

No test framework, no CI, no extra scenes, no event bus, no second weapon, no menus, no audio, no saves.

## Testability Overview

Stage 0 acceptance is the spec's own check: the project launches, a dark arena is visible, the console has no parse or missing-resource errors, and `godot --headless --quit` exits cleanly. That command loads the main scene, runs `_ready` once, and quits after the first iteration. It does not render, so it cannot see darkness, `camera.current`, or a missing floor. It also cannot see the reload bug, because a fresh process builds `InputMap` once.

The architecture therefore does not "test" those bugs with a harness. It places each mutable fact where a wrong lifetime or a wrong mask shows up as a wrong run, a console error, or a body falling through the floor, and where the correct lifetime needs no extra reset call that can be forgotten.

## Failure modes the architecture must survive

Evidence is from Godot 4's current behavior, not from a preferred style.

1. **Duplicate actions.** `InputMap.add_action` pushes `InputMap already has action "..."` and returns without changing the map (`input_map.cpp`, `ERR_FAIL_COND_MSG` when the name exists). `reload_current_scene()` runs the current scene's `_ready` again. An autoload `_ready` does not run again. Registering from `main._ready` without a guard makes the first death-restart a console error, which fails the spec's "no errors" bar. `godot --headless --quit` starts one process, so it passes even when the guard is missing.

2. **`action_add_event` is not the same hazard, except when the event object is reused.** The engine returns early when an equal event is already on that action. It stores the `InputEvent` by reference. Mutating one `InputEventKey` and adding it again overwrites the stored binding (Godot issue 71888). Each binding needs its own event object.

3. **Autoload and `static var` survive the restart the spec requires.** `reload_current_scene()` replaces `current_scene` only. Autoloads stay, their `_ready` does not run again, and any node they cached is freed. `const` cannot be assigned. `static var` on a `class_name` also survives new instances and scene reload. Shop mutations (reload time, magazine size, cover bonus HP) stored in either place leak into the next run after death. The next run is then a different game, and "lose because a reload was interrupted" is no longer the thing being tested. A `reset()` that must be called beside the reload fails silently when forgotten.

4. **Default physics layer is layer 1, mask 1.** Every new `CollisionObject3D` starts there. `set_collision_layer_value` / `set_collision_mask_value` take a 1-based layer index and turn one bit on or off; they do not clear the default. `set_collision_layer` / `set_collision_mask` replace the whole bitmask. Passing a bit value such as 32 into `set_collision_layer_value` enables layer 32, not the player-bullet layer. Godot 4 detection is one-directional: A notices B only when B's layer is in A's mask (`move_and_slide` uses the mover's mask; an `Area3D` uses the area's mask against the body's layer). The other object's mask does not have to agree.

5. **A solid bullet cannot both pierce and ricochet on one mask.** `Area3D` overlap does not stop `CharacterBody3D`. A `RigidBody3D` or `CharacterBody3D` bullet whose mask includes `enemy` stops on the first enemy, so armor-piercing pass-through is no longer a script choice. Cover must be a static body or it will not block walking. If cover is missing from the bullet's detection mask, ricochet cannot be observed. If the player shares the bullet layer, or the bullet mask includes the owner faction, own-faction hits happen with no error.

6. **Headless `--quit` is a load check, not an import check.** `--quit` exits after the first iteration. `--headless --editor --quit` can quit while the import scan is still running and then report missing resources (Godot issue 77508). `--import` (4.3+) waits, then quits. This prototype has no external assets. The acceptance command stays `godot --headless --quit`. Adding a texture, a `.tres`, a navmesh, or a font makes that command a false pass or a false failure. A `class_name` that nothing `preload`s by path can also fail on a clean tree whose `.godot/global_script_class_cache.cfg` was never written, or it can hide a parse error until some later script mentions the class.

7. **Built-in actions already exist.** `ui_cancel` is Escape. `ui_accept` includes Space. `add_action("ui_cancel")` errors on a fresh process, which headless *will* catch. Pause must be a new action that also uses Escape, not a second registration of `ui_cancel`.

8. **Pause eats the unpause input.** While the tree is paused, a node on the default process mode does not receive `_input` or `_process`. The node that will later toggle `get_tree().paused` must already be `PROCESS_MODE_ALWAYS`, or the first Esc sticks forever. Stage 0 does not pause the game. It only leaves `main` able to see Esc later.

9. **A physics aim ray with the default query mask hits the shooter.** `PhysicsRayQueryParameters3D` defaults to all 32 layers. The spec's aim is a ray through the cursor onto the floor plane at player height. A default physics query makes "the camera ray hit the player capsule" a later bug that the layer table cannot see, because the query ignores the table.

## Critic's baseline

### Stage 0 file list

| Path | Role |
| --- | --- |
| `res://project.godot` | Names `res://scenes/main.tscn` as the main scene. No autoload entries. No custom `[input]` actions. |
| `res://icon.svg` | Only the engine default, and only if `project.godot` references it. A dangling icon path is a missing-resource error. Not a game asset. |
| `res://scenes/main.tscn` | Root `Node3D` with `main.gd` attached. No child nodes in the file. |
| `res://scripts/main.gd` | Arena, camera, light, input registration. |
| `res://scripts/config.gd` | Constants only: numbers Stage 0 reads, the layer and mask lock, action names. |

Do not create folders beyond `res://scripts/` and `res://scenes/`. Do not add `res://assets/`, `res://tests/`, or a second scene.

`main.gd` loads config with `preload("res://scripts/config.gd")` and reads arena, camera, and light constants from it. Headless then parses `config.gd` by path. A syntax error fails `godot --headless --quit` even when the global class cache is missing.

### Deferred files

Do not create these in Stage 0. An empty stub is not loaded by headless unless something preloads it, so it neither proves the file parses nor marks the feature as missing. Create each script in the stage that first needs it:

- `player.gd`
- `weapon.gd`
- `enemy_runner.gd`
- `enemy_shooter.gd`
- `bullet.gd`
- `cover.gd`
- `wave_manager.gd`
- `shop.gd`
- `hud.gd`

`weapon.gd` is the only later seam. This debate does not design its state machine. No weapon interface, no second weapon script, no entity `.tscn`.

### `config.gd` shape

`config.gd` is a `class_name Config` script of `const` values. It is not an autoload. It has no `var`, no `static var`, and no `reset()`.

Stage 0 constants that `main.gd` must actually read: arena width and depth, wall thickness and height, floor thickness, spawn position, camera distance and height, camera pitch from horizontal (60 degrees, looking down at the spawn), directional-light energy and pitch, ambient and background color, the layer bits, the masks below, and the action-name strings. Later stages add gameplay consts to this same file when they first use them (hit points, speeds, magazine, reserve ammo, reload time, reload move multiplier, cover HP, armor-piercing bounce cap). They do not get a second config file.

Runtime upgrades do not live in `config.gd`. They live on the nodes the scene reload destroys:

- Reload time and magazine size live on the weapon node, copied from the consts when that node is created. The shop writes those fields. Waves do not reload the scene, so the weapon node keeps the upgrade for the rest of the run.
- Cover HP lives on each cover node, copied from the cover const (plus the bonus already written onto that cover when it was purchased). Restoring intact covers between waves writes that node's own max back. It does not read a surviving global.
- Player HP and ammo live on the player node the same way.

Defeat and victory call `reload_current_scene()` and nothing else. The new nodes copy the consts again. There is no reset call to forget. An upgrade cannot leak into the next run unless someone stores it outside the scene.

### Collision layer bits and mask table

Store **bit values**, not 1-based indexes, as the constants later code assigns. Assign with `set_collision_layer(bit)` and `set_collision_mask(mask)` so the engine default (layer 1, mask 1) is replaced. Do not use `set_collision_layer_value` on a fresh body: it leaves bit 1 set, and a bit value passed as the layer index selects the wrong layer.

Layer index 1 (bit value 1) is unused on purpose. A body that forgets its layer stays on the default and does not meet `world`, so the actor falls through the floor. That is visible. If `world` or `player` were bit 1, the same mistake would be silent friendly fire or silent "everything is a wall."

| Name | Inspector layer | Bit constant | Who is on it |
| --- | --- | --- | --- |
| unused default | 1 | do not name a gameplay const | engine default only |
| `world` | 2 | `2` | floor and the four walls, static bodies |
| `player` | 3 | `4` | player body, later |
| `enemy` | 4 | `8` | runner and shooter bodies, later |
| `cover` | 5 | `16` | cover static bodies, later |
| `player_bullet` | 6 | `32` | player bullet areas, later |
| `enemy_bullet` | 7 | `64` | enemy bullet areas, later |

One shared movement mask, so player and enemy cannot drift apart: `MASK_ACTOR_MOVE = world | cover` (`2 | 16 = 18`).

| Object | Kind | Layer bit | Mask | What that mask is for |
| --- | --- | --- | --- | --- |
| Floor, walls | `StaticBody3D` | `world` (2) | `0` | They do not move. Actors stop because the actor mask includes `world`. |
| Player | `CharacterBody3D` | `player` (4) | `MASK_ACTOR_MOVE` (18) | Walls and cover block walking. Enemies do not. Player bullets are not in this mask. |
| Enemy | `CharacterBody3D` | `enemy` (8) | `MASK_ACTOR_MOVE` (18) | Same movement rule. Enemy bullets are not in this mask. |
| Cover | `StaticBody3D` | `cover` (16) | `0` | Blocks actors because actors scan `cover`. Bullet areas scan `cover` themselves. |
| Player bullet | `Area3D` | `player_bullet` (32) | `enemy \| cover \| world` (8 \| 16 \| 2 = 26) | Detects enemies, cover, and walls. Does not include `player`. |
| Enemy bullet | `Area3D` | `enemy_bullet` (64) | `player \| cover \| world` (4 \| 16 \| 2 = 22) | Detects the player, cover, and walls. Does not include `enemy`. |
| Runner melee | `Area3D` on the runner, later | `0` | `player` (4) | Overlap only. No new named layer. |

Why these masks, in one-directional Godot 4 terms:

- Own-faction hits are prevented on the **scanner's** mask. A player bullet detects the player only if `player` is in the bullet area's mask. Adding `player_bullet` to the player's mask does not create that hit, but it also does not prevent it. The forbidden bits are the ones in the bullet masks above.
- Armor-piercing and raw rounds share `player_bullet` and mask 26. Both can observe enemy, cover, and wall. `bullet.gd` (later) chooses the response: armor-piercing damages the enemy and keeps moving, ricochets off walls and cover up to the bounce const, and does not damage cover; a raw round frees itself on enemy, wall, or cover. Removing `enemy` from the armor-piercing mask would make pierce look like "no hit," which cannot be distinguished from a missed shot.
- Bullets are areas, so overlap does not stop `move_and_slide` and does not stop the bullet. Cover and walls stay static bodies, so actors still cannot walk through them. A solid bullet body on mask 26 would stop on the first enemy and make pierce a physics accident.
- Enemies are absent from `MASK_ACTOR_MOVE`. The spec says covers and walls block movement, and runners melee the player. It does not say enemies are walls. Body-blocking would change the reload-interrupt fight into a pinning problem and would hide melee bugs inside `move_and_slide`. Melee is the small area with mask `player` only.
- Bullet versus bullet is not in either bullet mask. The spec does not ask them to collide.
- Aim is not a row in this table. It is a mathematical intersect with the floor plane at player height. It must not be a `PhysicsRayQueryParameters3D` left on the default all-layer mask.

Stage 0 builds only the floor and walls, and it sets their layer to `world` and their mask to `0` with a full bitmask replace. The other constants exist now so later stages cannot invent a second numbering.

### How `main.gd` builds the arena

`main.tscn` is a root `Node3D` plus the script. `_ready` creates the rest with `Node3D.new()`-style construction. No `.tres`, no imported mesh, no navmesh.

- Root `process_mode` is `PROCESS_MODE_ALWAYS` before any pause exists, so a later Esc toggle on this same node can still run while the tree is paused. Stage 0 does not call `set paused`.
- `WorldEnvironment`, with an `Environment` built in code: background is a flat dark color, ambient is a dark color. Not a resource file.
- `DirectionalLight3D`, energy and pitch from config. Enough to see the arena. No shadow atlas tuning.
- `Camera3D` with `current = true`, placed from config at about 60 degrees above the horizontal, looking at the spawn. If `current` stays false, a headed launch shows an empty viewport and headless still passes.
- `Marker3D` named `Spawn` at the spawn const. The camera looks at it. Later the player is created there. Not a separate scene.
- Floor: `StaticBody3D` with a `MeshInstance3D` (`BoxMesh`) and a matching `CollisionShape3D` (`BoxShape3D`), dark `StandardMaterial3D` created in code. A `PlaneMesh` has no thickness; a character falls through or a ray hits nothing useful. The box thickness comes from config.
- Four wall `StaticBody3D` nodes, same box pair, lengths from config, extended so the corners overlap. A gap at the corner is an exit from the arena that Stage 0's headless check will not show; overlapping corners make the leak visible in a headed walk later.
- Collision on floor and walls: layer `world`, mask `0`, assigned by replacing the bitmask.
- No player, bullets, covers, enemies, HUD, or shop nodes in Stage 0.

Mouse mode stays at the engine default (visible cursor). Do not set captured mode. Aim and the between-wave shop both need a cursor. Captured mode makes the spec's floor-plane aim untestable.

### Where input is registered

One function, called from `main._ready` only. Not from an autoload, not from `project.godot`, not from both.

Action names are consts in `config.gd`: `move_forward`, `move_back`, `move_left`, `move_right`, `fire`, `reload`, `pause`. Bindings: W A S D as **physical** keycodes (so a non-QWERTY layout does not silently turn world-relative movement), left mouse button for fire, R for reload, Escape for pause.

Duplicate registration is avoided like this:

- Call `add_action` only when `has_action` is false. The second `_ready` after `reload_current_scene()` then does not error.
- Then call `action_add_event`. An equal event already stored is ignored by the engine. A new `InputEvent` is created per binding; one object is not mutated and added twice.
- Do not `erase_action` and re-add on every `_ready`. That drops a held key and adds a second path that can still throw.
- Do not register `ui_cancel`, `ui_accept`, or `ui_up` / `ui_left` / `ui_right` / `ui_down`. Those names already exist. Pause is `pause`, even though Escape also triggers `ui_cancel`. Later UI code must check `pause`, not assume it owns Escape alone.

Stage 0 registers the actions and does not implement movement, firing, reload, or pause. The guard is still in this stage because headless will never call `_ready` twice, and the death-reload path arrives only in a later stage. If the guard is postponed, the first restart is the first time anyone sees the error.

### What headless does and does not prove

`godot --headless --quit` is the acceptance command. It is enough to fail a missing main scene, a missing script path, a parse error in `main.gd` or in the preloaded `config.gd`, a missing `icon.svg` that `project.godot` still points at, and an `add_action` of a built-in name on first boot.

It does not prove a dark picture, a current camera, corner-tight walls, the `has_action` guard, shop-stat reset, or any collision row. Those stay observable by the structure above plus one headed launch of the arena. Do not add `--import`, a `-s` test script, or a CI job. `--import` becomes relevant only if someone adds an imported asset, which this baseline forbids. No unit, integration, contract, load, security, or chaos suite. The hypothesis is a solo playtest of an interrupted reload, three to four weeks out. A harness is not on that path.

## Rejected alternatives

- **Autoload `Config` with `var` upgrades and a `reset()` next to `reload_current_scene()`.** The spec's restart is the scene reload. Autoload `_ready` does not run again. A missed `reset()` keeps magazine size, reload time, and cover bonus, with no console error. Cached node pointers on that autoload dangle after the reload.
- **`static var` run state on `class_name Config`.** Same leak across instances and across scene reload. `const` cannot hold the shop writes, so the static would be a second, easy-to-forget copy of the consts.
- **Autoload that only registers input, with no `has_action` guard.** First boot works because autoload `_ready` runs once. Any later call from `main._ready`, or a second autoload, throws. The safe path is one function on the scene script with the guard, so the reload path and the first boot are the same path.
- **Custom actions written into `project.godot` and also added in code.** Forbidden by the spec. `has_action` would skip `add_action` and then `action_add_event` could still attach a second, non-identical event.
- **Layer 1 used for `world` or `player`.** Forgotten bodies collide with that faction and the failure looks like game logic.
- **Setting layer bits with `set_collision_layer_value` on the default body.** Bit 1 stays on. Passing the bit constant as the layer index lights the wrong layer once the index passes 2.
- **Solid bullet bodies, or a separate armor-piercing layer that omits `enemy`.** Pierce either stops on the enemy or becomes an invisible miss. Cover then needs yet another exception list so walls still bounce the round. One area layer plus a later response in `bullet.gd` keeps both outcomes observable.
- **Cover as only an `Area3D`.** Bullets can notice it; `move_and_slide` will not stop on it. Walking through cover makes "cover blocks the fight" untestable.
- **Enemies included in the actor movement mask "so melee works."** Melee is an overlap. Solid enemies pin the player and mix two questions.
- **Aim as a default physics ray.** Mask `0xFFFFFFFF` hits the player, enemies, cover, and bullets. The spec already says floor plane at player height.
- **Hand-written entity scenes, a navigation mesh, materials as `.tres`.** Extra files to break, and imported resources make `--quit` lie (issue 77508). The spec allows one minimal `main.tscn`.
- **A run-state autoload, event bus, or resource database "so the shop has somewhere to write."** The shop writes the weapon node and the live cover nodes. Those nodes survive the wave gap and die on scene reload. A global copy is the restart bug.
- **Test runner, GUT, CI, or extra scenes "so Stage 0 is verifiable."** Out of scope. They do not make faction masks or autoload lifetime correct. Headless already fails parse and missing-resource errors if `main.gd` preloads `config.gd` and the main scene path is set.
- **Empty copies of the nine later scripts.** Headless will not parse them unless preloaded. Their presence looks like progress and hides "not written yet."

## Edge cases Stage 0 must not make untestable later

The structure above leaves these as direct observations. A later stage must not have to invent a layer, a second config, or a hidden global to reach them.

- Death or victory reloads the scene. Starting HP, ammo, magazine size, reload time, and cover HP match the consts with no `reset()` call. A shop upgrade bought before the death is gone.
- The same upgrade is still there on the next wave, because the wave gap does not reload the scene and does not free the weapon or the intact covers.
- Reloading the scene twice does not print `InputMap already has action`. Held keys are not cleared by deleting the action.
- A player bullet overlapping the player does not count as a hit. An enemy bullet overlapping an enemy does not count as a hit. Point-blank spawn inside the owner still does not, because the owner is not in that bullet's mask.
- An armor-piercing round reports the enemy it passes through, then a wall or cover hit, and the cover's HP does not change. A raw round reports one of those and disappears. Both use mask 26. The difference is the response, so a missed mask and a missed shot are not the same bug.
- The player and a runner cannot walk through a wall or a cover. They can occupy the same space until the melee area (mask `player` only) reports the player. Getting stuck on an enemy is a regression against `MASK_ACTOR_MOVE`, not "melee is working."
- A body spawned without a bitmask replace falls through the floor (still on layer 1) instead of counting as world or as the player.
- Aim uses the floor plane at player height. It does not strike the player capsule, a wall's vertical face, or a bullet just because a query mask was left at all layers.
- Esc is the `pause` action. Registering it does not collide with `ui_cancel`. When pause is later turned on, the same `main` node still receives the second Esc.
- `godot --headless --quit` fails if `config.gd` or `main.gd` does not parse, if the main scene path is wrong, or if `project.godot` points at a missing icon. It is not treated as proof that the arena is dark or that reload is safe.
- WASD uses physical keycodes, so a non-QWERTY layout does not look like a movement bug. The camera does not yaw with the mouse, so world-relative movement stays comparable across runs.
- No imported asset is added, so a clean `--quit` is not confused with a half-finished editor import.

## Trade-offs

Leaving layer 1 unused spends one of 32 layers to make the default mask loud. Six named layers remain, which is the whole spec list. Sharing one actor movement mask means player and enemy cannot block each other without a deliberate edit to that const. That is the point: the spec's blockers are walls and cover.

Putting shop numbers on nodes instead of an autoload means the shop script, when it exists, must be handed the weapon and the covers (they are children of the same scene). It must not keep the only copy of the upgraded numbers. That is a smaller constraint than a global that outlives death.

`PROCESS_MODE_ALWAYS` on `main` means that node will not freeze with the tree. Stage 0 has no gameplay process loop, so this does not keep simulating a paused fight. It only keeps the future pause toggle reachable.

Registering every action in Stage 0, before anything reads them, costs a few consts and one guarded function. Postponing the guard costs a console error on the first restart, which this stage's acceptance command cannot see.

## Testing strategy

Skipped as a framework. The only levels this problem allows are: headless load of the Stage 0 project, and a headed look at the arena (floor, four walls, light, camera at about 60 degrees, no console errors). Collision, reload, and input-idempotence are locked here so later solo play can falsify them. They are not automated in Stage 0.

## Automation approach

No CI, no quality gate beyond `godot --headless --quit` after Stage 0, as the spec already states. Do not wrap it in `--editor --quit` or `--import` while the project stays free of imported resources.

## Observability and monitoring

No metrics or tracing. Defects show up as engine errors (`InputMap already has action`, parse errors, missing resources), as a body that falls, or as a run that still has the previous magazine after death. Those signals depend on state living on scene nodes and on masks being full bitmask replaces. Logging wrappers would hide the same bugs behind a bus this spec forbids.

## Non-functional testing

No load, security, or compliance suite. The resilience that matters is the scene reload: process-lifetime state must not exist. Headless mode has no display; visual acceptance stays a headed launch. That split is a limit of the spec's command, not a gap to fill with a screenshot bot.

## Risks and limitations

- Headless will stay green if `camera.current` is false, the floor has no collision shape, or `has_action` is omitted. The baseline states those as construction rules because the acceptance command cannot enforce them.
- One-directional masks punish a "make both sides match" cleanup that adds `player` to the player-bullet mask. The table is the contract. Symmetric-looking masks are how own-faction hits return.
- If a later stage puts bullets on a physics body "for realism," pierce and cover-block stop being independent. The area rule has to hold in `bullet.gd`.
- `ui_cancel` still fires on Escape. A later Control that consumes `ui_cancel` can swallow pause unless the toggle reads the `pause` action from a node that is always processing.
- Between-wave cover restore is not a scene reload. If that path is implemented as `reload_current_scene()`, shop upgrades die every wave and the run-restart test becomes meaningless. Restore writes the cover node's own max HP.

## Requirements Coverage

### Major requirements

| Requirement | Where this baseline meets it |
| --- | --- |
| Lock file layout, `config.gd`, layers, and arena construction before gameplay code, concretely enough to implement Stage 0. | File list, const shape, bit table, mask table, and the `main.gd` node list. |
| Godot 4, typed GDScript, no C#. | Assumed for every script named. No C# project files. |
| No external assets. Primitives and in-code materials only. | Box meshes, box shapes, `StandardMaterial3D` and `Environment` created in `_ready`. No `.tres`. |
| Logic under `res://scripts/`. Only required scene is `res://scenes/main.tscn` with `main.gd`. | Stage 0 file list. Later scripts are names only. |
| Build nodes from code. Do not add entity scenes. | `main.tscn` is root plus script. Arena nodes are created in `_ready`. |
| Every gameplay number and every collision layer number lives in `config.gd`. | Const script. Masks are consts. No magic layer indexes in `main.gd`. |
| `InputMap.add_action` in code. Do not hand-edit the input map. | One guarded function in `main._ready`. `project.godot` has no custom actions. |
| Layers `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`, used the same way later. | Bit table locked now. Stage 0 applies `world` only. |
| Bullets do not hit their owner faction. Armor-piercing rounds pierce enemies, bounce off walls and cover, and do not damage cover. Raw rounds vanish on walls and cover. Enemy bullets damage the player and cover. Runners melee. Covers and walls block movement. | Area masks 26 and 22, shared movement mask 18, cover as a static body, melee area with mask `player` and no new layer. Response code stays in later `bullet.gd`. |
| Shop may change only reload time, cover bonus HP, and magazine size. Scene reload must restore the starting numbers. Autoload state survives `reload_current_scene()`. | No autoload, no `static var`. Upgrades live on nodes the reload frees. |
| Weapon state machine is not designed here. A place for `weapon.gd` remains. | Deferred file name only. |
| Stage 0 scope: project, folders, config, input, dark arena, headed launch, `godot --headless --quit`, no parse or missing-resource errors. | File list, preload of `config.gd`, in-code environment and light, `camera.current`. |
| Do not implement Stages 1–6 or the out-of-scope list. Simplest path to the interrupted-reload hypothesis. | No stubs, no harness, no bus, no second weapon, no menu. |
| Camera about 60 degrees, not yawing with the mouse. WASD world-relative. | Camera const is degrees from horizontal. Physical WASD. Mouse mode left visible. No aim action. |

### Assumptions

- Defeat and victory are the only full-run restarts, and both are `reload_current_scene()`. The shop and the gap between waves keep the same scene, so node fields are the right lifetime for the three legal upgrades.
- "Intact covers are restored between waves" writes HP on the existing cover nodes. It is not a scene reload and not a new global.
- Runners melee through an overlap area, not by standing in the player's movement mask. Navigation (agent versus straight-line slide) is left to the Stage 3 debate; the mask table does not depend on it.
- Armor-piercing and raw rounds are the same layer. The bounce cap and the damage split belong in `config.gd` consts and later `bullet.gd`, not in a second layer.
- The default `icon.svg` may remain so `project.godot` does not point at a missing file. It is not gameplay content.
- Stage 0 registers `pause` and does not toggle `get_tree().paused`. `PROCESS_MODE_ALWAYS` on `main` is the structural fix, not the pause feature.
- No clarifications were provided.

All major requirements above are addressed inside the Stage 0 constraint set. Nothing in the out-of-scope list was added to make the failure modes observable.
