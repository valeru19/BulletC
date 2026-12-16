# Critique of Edge-Case Critic — Simple Prototype, round 1

Stance: Stage 0 is verifiable with the spec's own check (headed launch of a dark arena, plus `godot --headless --quit`) and with state that dies on scene reload. A sentinel layer, a melee area, a spawn marker, and a process-mode change on the root do not make that check see more, and they add structure the interrupted-reload test does not need.

## Requirements Check

Major requirements and where this baseline stands:

| Major requirement | Verdict |
| --- | --- |
| Stage 0 files only: project, one `main.tscn`, `main.gd`, `config.gd`; later scripts are names; no entity scenes | Met. No test runner, no `assets/`, no second scene, no stubs. |
| Const `config.gd`, no autoload, no `static var`; shop writes die when the scene reloads; between waves the same nodes keep the purchase | Met. This is the restart rule the spec needs. |
| Six named layers, owner-faction misses, armor-piercing pierce and bounce, raw despawn, enemy bullets damage player and cover, walls and cover block movement | Met in substance, then padded. The bit values are shifted off the spec's list order to make a forgotten assignment "loud." A melee `Area3D` row is added for a behavior this debate was told not to design. |
| Arena from code, camera about 60°, weak light, dark environment | Met, plus a `Marker3D` the camera does not need. |
| `InputMap.add_action` in code; second `_ready` must not throw; do not reuse `ui_cancel` | Met. The `has_action` guard, a fresh event object per binding, and a distinct `pause` action are the right minimal fix. |
| Place for `weapon.gd` without designing the state machine | Met. Filename only. No weapon interface. Keep it that way. |
| Headless quit fails on parse errors and missing resources in the files Stage 0 ships | Met, and this is the useful part: `main.gd` preloads `config.gd` by path, so a syntax error in that file fails the acceptance command even when the global class cache is missing. |
| Do not implement Stages 1–6 or the out-of-scope list; simplest path to the hypothesis | Missed on four points that are later-stage behavior frozen now: unused layer 1, the runner melee area, `PROCESS_MODE_ALWAYS` on the scene root, and corner-overlap geometry. |

Kept, because they fulfill major requirements: the const class, node-owned upgrades, path preload of `config.gd`, the `has_action` guard, distinct `InputEvent` objects, the `pause` action beside the built-in `ui_cancel`, bullet masks that omit the owner faction, cover as a static body, floor as a box with thickness, in-code materials, no imported assets, no harness, and floor-plane aim (the spec's ray onto the plane at player height, which a default physics query would ignore).

## Unnecessary Complexity

1. **Layer 1 left unused, and every spec layer shifted.** World becomes bit 2, player bit 4, enemy bit 8, cover bit 16, player bullet bit 32, enemy bullet bit 64. The stated reason is that a body left on the engine default (layer 1, mask 1) then falls through the floor, so the mistake is visible. The baseline already requires the real fix: assign with `set_collision_layer` / `set_collision_mask` so the default is replaced, and never call `set_collision_layer_value` on a fresh body. The empty layer is a second mechanism for the same mistake. It spends the default bit forever, and it forces a two-column table ("inspector layer" versus "bit constant") whose only job is to explain the hole. Spec order is world, player, enemy, cover, player_bullet, enemy_bullet. Bit 1, 2, 4, 8, 16, 32 matches that list and matches Godot's `1 << (n - 1)` for layers 1–6. A solo implementation should be able to read the spec list and the const list as the same sequence.

2. **A melee `Area3D` in the architecture lock.** Layer bit 0, mask `player`, "overlap only." The spec says runners melee the player, and it says covers and walls block movement. It does not ask for a detector node in this debate. The problem says to leave navigation and the AI choice to Stage 3 unless the collision matrix depends on them. The matrix does not depend on melee. The area exists because enemies were removed from the movement mask and melee was then re-specified so it stays "observable." That is a new object kind, a new mask row, and a Stage 3 algorithm, written so the movement decision has a replacement.

3. **`Marker3D` named `Spawn`.** The camera can look at a `Vector3` constant. The later player can be created at that same constant. A marker is a landmark node Stage 0 adds so a future spawn has a scene object to find. Headless does not read it. A headed camera aimed at the constant is the same picture.

4. **`PROCESS_MODE_ALWAYS` on the scene root, before pause exists.** Stage 0 does not call `get_tree().paused`. The spec's pause is minimal and belongs to a later stage. Godot's default for a new node is `PROCESS_MODE_INHERIT`. `PROCESS_MODE_ALWAYS` on a parent applies to every child that is still on Inherit ([Pausing games](https://docs.godotengine.org/en/stable/tutorials/scripting/pausing_games.html): Always processes the node and its Inherit children whether or not the tree is paused). The player, the enemies, and the bullets will be children of this root. Setting the root now means the first real pause does not pause them until every gameplay node opts back into `PROCESS_MODE_PAUSABLE`. The official pause pattern sets the exception on the menu node, not on the game root. The baseline's claim that "Stage 0 has no gameplay process loop, so this does not keep simulating a paused fight" is true only until Stage 1 parents a player here. The setting is a footgun created to solve a pause toggle that is not in this stage.

5. **Action-name string constants in `config.gd`.** The spec puts gameplay numbers and collision layer numbers in that file. The seven action names have one reader, the registration function in `main.gd`. A second list of strings is a second place to edit and can drift from the `add_action` calls. They are not numbers the shop or the weapons will read.

6. **Bullet node class locked to `Area3D`.** The requirement-bearing lock is: the bullet is a detector, its mask is the row above, and a solid body must not be used, because a body that scans enemies stops on the first one and pierce is no longer a choice. A ray with that same mask also pierces. Choosing `Area3D` now designs `bullet.gd`. The shooting stage can pick the query.

7. **Walls "extended so the corners overlap."** Four boxes placed just outside the floor edges are the Stage 0 build. Corner overlap is a geometry tweak for a leak a headed walk can see and headless cannot. It does not belong in the architecture lock.

## Simplification Opportunities

- Number the layers in spec order, bits 1, 2, 4, 8, 16, 32. Keep the full-integer assignment. Drop the unused-default layer and the inspector-versus-bit translation table.
- Actor movement mask for both player and enemy: world | cover. Under the simple numbering that is bit 9. No melee row. `enemy_runner.gd` learns how melee is detected when that stage is written. No new named layer is required then, either.
- Camera target is the spawn `Vector3` in `config.gd`. Delete the `Marker3D`.
- Leave the root on the engine default (Inherit, which resolves through the window's Pausable). Register the `pause` action now, because Stage 0 owns input registration and `add_action("ui_cancel")` would fail the fresh-process check. Set a process mode in the change that first assigns `get_tree().paused`, on the node that toggles it, once that node is not an ancestor of the gameplay bodies.
- Action names live only in the registration function. Layer bits and mask integers stay in `config.gd`.
- Lock "not a blocking body" and the mask. Leave area versus ray to `bullet.gd`.
- Keep the path preload of `config.gd`. That one call is what makes the acceptance command parse the const file. An autoload would also load it and would reintroduce the restart leak this baseline correctly forbids.

## Essential vs. Accidental Complexity

Essential:

- No autoload, no `static var`, no `reset()`. Shop numbers live on the weapon node and the cover nodes. Defeat and victory only call `reload_current_scene()`. Between waves, those nodes stay, so the purchase stays. Restoring intact covers writes the cover's own max HP. Implementing that restore as another scene reload would wipe the run, and the baseline is right to forbid it.
- `preload("res://scripts/config.gd")` from `main.gd`. Global `class_name` lookup depends on a cache the editor writes. The acceptance command must parse the file by path.
- `add_action` only when `has_action` is false. A new `InputEvent` per binding, because the map keeps the object by reference (Godot issue 71888) and `action_add_event` ignores an event it already has (`input_map.cpp`). Do not `erase_action` on every `_ready`; that drops a held key for no gain.
- Pause action is `pause`, bound to Escape, and is not a second registration of `ui_cancel`. Built-in `ui_*` names already exist, and `add_action` on them fails the first boot, which headless does catch.
- Bullet masks omit the owner faction. Cover and walls are static bodies so `move_and_slide` stops. Bullets are not those bodies. One player-bullet mask sees enemies, cover, and walls, so armor-piercing and raw are two responses, and a missed mask is distinguishable from a missed shot.
- Aim is the spec's intersect with the floor plane at player height. A `PhysicsRayQueryParameters3D` left on the default all-layer mask hits the shooter, and the layer table cannot express that bug. The plane intersect is the smaller rule.
- Mouse mode stays visible. Captured mode fights both the aim ray and the between-wave shop cursor.
- No GUT, no CI, no `--import`, no `.tres`, no navmesh. `godot --headless --quit` is the command the spec names. It loads the main scene, runs `_ready` once, and quits. It cannot see darkness, `camera.current`, or the reload guard. Saying so is honest. Adding a harness does not fix masks or lifetimes.
- `camera.current = true`, box floor with thickness, in-code `Environment` and `StandardMaterial3D`, template `icon.svg` kept only if `project.godot` references it.

Accidental:

- The unused layer 1 and the shifted bit values.
- The runner melee area and its mask row.
- The spawn `Marker3D`.
- `PROCESS_MODE_ALWAYS` on the root.
- Action-name constants in `config.gd`.
- Forcing `Area3D` rather than "detector, not a blocking body."
- Corner-overlap as a locked construction rule.
- The edge-case list where it freezes those extras as "Stage 0 must not make this untestable." The restart, the owner-faction masks, the headless limits, and the `ui_cancel` collision are observations. The melee area, the sentinel layer, and the root process mode are design.

## YAGNI Violations

- **Unused layer 1.** Built so a future forgotten assignment fails loudly. The creation rule "replace the bitmask" already makes the assignment explicit. A permanent hole in the layer list is a convention every later script must remember, for a bug that a six-line const block prevents. The hypothesis test never reads layer 1.
- **Melee area.** Built so a later overlap stays observable without putting enemies in the movement mask. Stage 3 can add a distance check or a small area inside `enemy_runner.gd` when runners exist. Reserving the node in the Stage 0 lock does not make the reload dilemma testable sooner.
- **`PROCESS_MODE_ALWAYS` now.** Built so a future Esc still arrives. The action registration already reserves the input. The process-mode flag is the pause feature. Stage 0 has nothing to unpause.
- **`Marker3D`.** Built so the player stage has a node to stand on. A constant is the spawn.
- **Action-name consts.** Built so the strings live next to the numbers. One function is the only call site this prototype will have.
- **Corner overlap.** Built so a later walk cannot slip out a seam headless cannot see. Place the four walls at the floor edges. If a gap shows up in the headed look, move the boxes. That is a number in `config.gd`, not a second construction rule.

## Over-Engineering Concerns

This baseline says it is not a third architecture. The file list matches that claim. The layer renumber, the melee detector, the marker, and the root process mode do not. They are a parallel design whose purpose is to make certain future mistakes obvious. The decision criterion rejects extra patterns that are not needed to test the interrupted reload in 3–4 weeks. None of these four changes the Stage 0 picture or the headless result. The critic already states that headless stays green if `camera.current` is false, the floor has no shape, or `has_action` is missing. A sentinel layer does not close that gap. A marker does not close it. `PROCESS_MODE_ALWAYS` does not close it.

The process-mode change is the one that makes a later requirement harder. Minimal pause means gameplay stops and one node can still see Esc. Always-mode on the ancestor of the player means gameplay `_process` and `_input` keep running, and every child must be opted out. That is more structure than "set paused," which is all the spec asks for, and it is structure added in the stage that does not pause.

The shifted bits have a practical cost in a solo project: the engine default, the inspector's layer 1, and the English word "world" no longer name the same thing. Every mask integer in later stages is computed from a hole. The "loud fall" only happens if someone also ignores the assignment rule the baseline already mandates. Two rules for one mistake is the over-engineering.

## Simpler Alternatives

Use this baseline's file list, its const class, its preload, its input guard, its rejection of autoload and of `static var`, and its rejection of a test harness. Replace the layer map and delete the extra nodes.

Bits, spec order:

| Name | Bit |
| --- | --- |
| `world` | 1 |
| `player` | 2 |
| `enemy` | 4 |
| `cover` | 8 |
| `player_bullet` | 16 |
| `enemy_bullet` | 32 |

| Object | Kind | Layer bit | Mask |
| --- | --- | --- | --- |
| Floor, walls | `StaticBody3D` | 1 | 0 |
| Player | `CharacterBody3D`, later | 2 | 9 (world, cover) |
| Enemy | `CharacterBody3D`, later | 4 | 9 (world, cover) |
| Cover | `StaticBody3D`, later | 8 | 0 |
| Player bullet | detector, later | 16 | 13 (world, enemy, cover) |
| Enemy bullet | detector, later | 32 | 11 (world, player, cover) |

No melee row. No unused layer. Stage 0 sets the floor and the walls to layer 1, mask 0, by replacing the bitmask.

`main._ready` builds the environment, the light, the camera (`current` true, about 60° looking at the spawn constant), the floor box, and four wall boxes. It preloads `config.gd` and registers the seven actions. It does not add a marker, does not change `process_mode`, and does not pause.

## Recommended Simplified Direction

Treat the failure-mode list as a filter, not as a license to add nodes. Keep a failure mode in the Stage 0 lock only when the smallest structure already has a place for it:

- Duplicate `add_action` after reload: the `has_action` guard in `main._ready`, plus one new event object per binding.
- Run state surviving reload: constants in a `class_name`, copies on scene nodes, no autoload and no `static var`.
- Bullets hitting their owner: the owner bit is absent from that bullet's mask.
- Pierce versus cover blocking movement: detectors scan cover and enemies; cover remains a static body on its own layer; the bullet is not a blocking body.
- Headless parse and missing resources: preload `config.gd`, one main scene, no imported assets, keep `icon.svg` only if the project file points at it.

Leave layer 1 as `world`. Leave melee, pause behavior, and the bullet query class to the stages that implement them. The headed arena and `godot --headless --quit` stay the only Stage 0 checks. That is the smallest lock that is still concrete enough to implement, and it is the one that spends the 3–4 weeks on the reload dilemma.
