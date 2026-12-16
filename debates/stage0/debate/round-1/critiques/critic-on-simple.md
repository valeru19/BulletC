# Edge-Case Critic on Simple Prototype — Round 1

## Requirements Check

Major requirements from the problem and the Stage 0 context: one `main.tscn` plus code-built arena; `config.gd` as the only home of gameplay and layer numbers; scene reload restores HP, ammo, magazine size, reload time, and cover HP; six layers with bullets missing their own faction; armor-piercing shots pierce enemies and bounce off walls and cover without damaging cover; raw shots disappear on walls and cover; actions registered with `InputMap.add_action`; Stage 0 launches a dark arena and `godot --headless --quit` prints no parse or missing-resource errors.

The proposal's coverage table hits those headings. The const class, the `has_action` guard around both `add_action` and `action_add_event`, the mask integers 13 and 11, and node-owned shop state are the right lifetimes for this spec. The holes below are behaviors that still fail with that shape in place. Nothing here argues for an autoload, a second scene, a second bullet layer, or a weapon interface. Those would break the restart rule or the out-of-scope list.

## Strengths

- `Config` is `const` only, and `extends Object`, so it cannot be dropped onto the autoload list by accident. Shop copies live on `weapon.gd`, `wave_manager.gd`, `player.gd`, and `cover.gd`, which `reload_current_scene()` frees. That matches Godot's rule that autoloads are children of the root viewport and their `_ready` does not run again.
- `cover_hp_bonus` sits on the wave manager for the whole run, and restored or newly spawned covers read `COVER_HP + cover_hp_bonus`. A between-wave shop purchase survives until defeat or victory, including a purchase made while no cover is currently alive.
- The input guard skips the whole registration when `InputMap.has_action` is already true. That is the guard this engine needs. `add_action` hits `ERR_FAIL_COND_MSG` ("InputMap already has action …") and returns; GDScript then continues, so a second `_ready` would print an error and still build the arena. Current `action_add_event` also returns early only on an exact event match, and it rewrites device id 0 to the keyboard or mouse id after that check. A non-identical event (keycode versus physical key, or device 0 versus the already-normalized id) still stacks. Skipping both calls avoids the console error and the stack. The proposal also refuses `load_from_project_settings()`, which would wipe actions that exist only in code.
- Restart is specified to clear `SceneTree.paused` before `reload_current_scene()`. Pause is process-global. Godot does not clear it on reload (the engine discussion on this was closed without a behavior change). `_ready` still runs while the tree is paused, so a reload that forgets the flag builds a visible arena that never simulates.
- Camera placement is an elevation above the horizontal, with height `distance * sin(pitch)`, back offset `distance * cos(pitch)`, then a look at `PLAYER_SPAWN`. In Godot 4 a positive `rotation.x` pitches the camera up; this position-plus-look-at path does not depend on that sign. Stage 0 can actually show the arena.
- Floor and wall colors, energies, and the reload multiplier are named consts. Masks are described as the OR of the bit consts. Walls are lengthened by `WALL_THICKNESS` so the corners meet. Friendly fire is off in both directions, which is what Godot 4 actually uses: a body or area detects another object only when that object's layer is in its own mask. Floor and cover masks of 0 are valid under that rule.
- Arena meshes, shapes, and the `Environment` are constructed in code. A missing later script cannot fail the load, because `main.gd` does not preload one.

## Weaknesses

### `godot --headless --quit` never performs the reload the guard is for

The acceptance command starts one process, loads `main.tscn` once, and quits. `InputMap` is empty of gameplay actions on that first `_ready`, so a missing `has_action` check still exits clean. The duplicate-action error appears on the second `_ready` inside the same process, which is defeat and victory, not Stage 0's command. A green headless run does not show that the guard was implemented. The same command never spawns a bullet, never assigns a player layer, and never reads a shop const.

### Template `ui_*` actions already own WASD and Esc

A new Godot 4 `project.godot` binds W/A/S/D to `ui_up` / `ui_left` / `ui_down` / `ui_right` and Escape to `ui_cancel`, beside the arrow keys. This proposal leaves that map untouched and adds `move_*` and `pause` on the same keys. Gameplay can ignore the `ui_*` names and still lose the input:

- One Esc event matches `pause` and `ui_cancel`. Viewport GUI handles `ui_cancel` before `_unhandled_input`. Between waves the shop has focus, so Esc activates the control's cancel path and may never toggle pause.
- W/A/S/D move focus through shop controls while the player reads `move_forward` and the rest. The spec's free cursor between waves then fights world-relative movement on the same press.
- `main.gd` uses the default `PROCESS_MODE_INHERIT`. After the first Esc, `paused` is true and that node no longer receives input. The second Esc cannot unpause. Death and victory logic in `_physics_process` also stops, so the "clear `paused`, then reload" call site never runs. The run is stuck paused with a visible arena.

Clearing the overlapping template events has to happen in the same guarded registration. The spec forbids hand-editing `[input]`; it does not forbid removing those key events at runtime. Leaving them is an input bug, not respect for the template.

### World on bit 1 makes a missed layer a faction hit

A fresh `CollisionObject3D` is layer 1 and mask 1. This proposal puts `world` on that bit and documents the consequence: a forgotten body is world. Player bullets scan world (mask 13). The player, or any enemy, left on the default layer is therefore a wall:

- A raw player shot despawns on its owner at the muzzle.
- An armor-piercing shot bounces off its owner and never counts as a faction hit in the script, because the collider's layer is `world`, not `player`.
- Enemy shots do the same to any enemy still on bit 1.

`set_collision_layer_value(2, true)` does not clear bit 1. The proposal forbids that call, but Stage 0 only builds floor and walls, which are supposed to be bit 1. The headless scene cannot tell a correct world body from a later body that copied the floor and only changed the mask. The failure shows up as "AP ricochets strangely," which is the shot the reload hypothesis is about.

A ray query is worse if `bullet.gd` uses one. `PhysicsRayQueryParameters3D.collision_mask` defaults to `4294967295` (every layer), the opposite of a new body's mask of 1. The proposal allows "an `Area3D`, or a `Node3D` moved in code that queries the same mask" and does not say the query must assign the table mask because the ray default is not the body default. A forgotten ray mask hits the player even when the player's layer was set correctly.

### Armor-piercing pierce and cover are not one hit along the segment

The response rules are right: enemy hit damages and the AP shot stays alive; cover and world bounce, up to two times, and never damage cover, including the impact that ends the shot; raw shots despawn on cover and world with no cover damage. Several Godot behaviors still break that table:

- `Area3D.body_entered` passes the body and no normal. A bounce needs a normal. The Area path in the "or" cannot ricochet off cover. Overlap maintained across frames also re-applies "damage, stay alive" every physics tick while the shot is inside one enemy, unless the design says once per body.
- A discrete overlap can tunnel a fast shot through a thin cover. `WALL_THICKNESS` is 1, but cover thickness is not locked. The spec's "disappear on cover" and "bounce off cover" both require a swept query, not a position check after the move.
- `RayCast3D` with `hit_from_inside` returns a zero normal when the ray starts inside a shape. `bounce` of a zero normal kills the direction. The floor collider's top is y = 0, and `PLAYER_SPAWN` is the origin on that plane. A shot origin at y = 0, or an area whose shape crosses y = 0, is already overlapping `world`. Raw shots then vanish at the muzzle. AP shots either bounce off the floor or stick. There is no `BULLET_CLEARANCE` const, so the muzzle height becomes a literal in `bullet.gd`. The proposal's own rule says that literal is not allowed, and the floor being `world` makes the literal load-bearing.
- The table does not say "nearest hit along this segment wins." One tick that overlaps an enemy and a cover behind them can apply pierce and then keep going through the cover, or bounce on the cover and skip the enemy in front. AP must damage the enemy, keep flying, and still bounce when the same segment reaches cover. Processing the overlap list in tree order does the wrong one of those.
- After a bounce, the next query that starts on the contact point hits the same cover again. Both ricochets burn inside one panel and the shot dies. That is the same observable as a raw shot vanishing on cover, so the AP round the player waited through the reload for does not ricochet. The skin offset that prevents it is another number, and it is not in `config.gd`.
- "Ends after the second bounce" can mean two direction changes, or death on the second impact with only one deflection. `AP_MAX_RICOCHETS` is 2 either way. A playtest of the strong shot cannot tell which was intended. The "no cover damage on the killing impact" sentence is the right damage rule; the count of deflections is still ambiguous.

### Headless missing resources the file list does not name

Godot 4 still writes `application/config/icon="res://icon.svg"` into a new `project.godot`. Startup loads that icon even when every mesh is a built-in primitive. This file list is `project.godot`, `main.tscn`, `main.gd`, `config.gd`, and nothing else: no `icon.svg`, and no instruction to clear the icon setting. A template project with the icon line left in place and the svg removed prints a missing-resource error on `godot --headless --quit` before `_ready`. Keeping the svg instead reintroduces an imported asset. Without a `.godot/imported` cache, the same command reports a failed load of `icon.svg`. `--quit` does not wait for import; `--import` is a different command than the one the spec names.

On 4.4 and later, a hand-written `main.tscn` whose `ext_resource` uid does not match `main.gd.uid` fails the same way even when the path string is right. The one allowed scene file is the resource the acceptance command loads. "No external assets" is true of the arena and false of an uncleared project icon.

`rendering/environment/defaults/default_environment` is empty on a new Godot 4 project, so `default_env.tres` is not required. Any leftover path in that key is loaded at scene start whether or not `main.gd` builds its own `WorldEnvironment`.

### Numbers that can still leave `config.gd`

The provisional consts are a real lock, and the shop coefficients match the spec. What is still free to become a literal in `main.gd` or `bullet.gd`:

- The directional light's rotation. "Crosses the arena" has no const. A hardcoded Euler lands in `main.gd`.
- The mask column lists the integers 13 and 11 beside the bit names. If those integers are stored as their own consts, editing a bit and leaving 13 in place silently aims player bullets at the wrong layers. Mask consts have to be the OR expression only. The integer column is documentation.
- Muzzle height and the post-bounce skin, as above.
- The reload formula is written with `^`. In GDScript `^` is bitwise XOR, and `**` is power. Copying that formula into `weapon.gd` makes `RELOAD_TIME` a type error or a nonsense duration. The interrupted-reload hypothesis is a timing test. A broken duration makes the test invalid while still living "in config" on paper.

## Suggested Improvements

- In the same `has_action` registration, drop the template key events that overlap the seven gameplay actions: W/A/S/D off `ui_up`, `ui_left`, `ui_down`, `ui_right`, and Escape off `ui_cancel`. Leave the arrow keys and Enter on the `ui_*` actions. Do this in code so `project.godot` stays hand-unedited.
- Put the pause toggle on a node whose `process_mode` is `PROCESS_MODE_ALWAYS`. Keep the existing rule that defeat and victory set `paused = false` and then reload. `Input.mouse_mode` is also process-global and survives reload. This proposal already keeps the cursor visible for the aim ray; say that reload sets visible mode anyway, so a later capture cannot pin the next run to screen-center aim.
- Leave layer 1 unused and unscanned. Shift `world` to another bit and recompute every mask with the OR of the named bits. A body left at the engine default then collides with nothing, which fails the first walk onto the floor in an obvious way. It stops failing as a silent self-hit. Assign `collision_layer` and `collision_mask` as the full integers. Do not call `set_collision_layer_value` to "add" a layer.
- Lock the bullet as a swept query that returns the nearest hit and a normal, using the table mask, never the ray default of all layers. Also exclude the shooter's RID. Area overlap can be the damage volume only if a separate query supplies the normal and the once-per-body rule. State the ricochet count as two deflections, then the next wall or cover impact despawns and still does not damage cover. Add `BULLET_CLEARANCE` and a bounce skin as consts. Shot origins stay above the floor top, and the skin is what stops a bounce from re-hitting the same panel.
- Point `application/config/icon` at empty and leave `default_environment` empty. Then the headless command has no svg and no `.tres` to lose. Let the editor save `main.tscn` so the script uid matches, or omit the uid and keep a single path `ext_resource`.
- Write the reload scale as a power of `RELOAD_TIME_PER_LEVEL_SCALE`, and keep the light's yaw and pitch as consts next to `SUN_ENERGY`.

## Critical Gaps

- **Reload versus the acceptance command.** `godot --headless --quit` cannot fail a duplicate `add_action`, a paused tree, or a shop bonus that survived on a static variable. The restart requirement stays unvalidated by the check the proposal treats as operational proof. The design has to make the bad states unreachable, because that command will stay green anyway.
- **Stuck pause.** Without `PROCESS_MODE_ALWAYS` and without stripping Escape off `ui_cancel`, Esc pauses the run and cannot unpause it. The specified restart flag clear never executes. Under-validated requirement: Esc toggles `get_tree().paused`, and a later reload restores a simulating run.
- **Faction hits through layer 1 and through the ray default mask.** Under-validated requirement: player bullets never hit the player, enemy bullets never hit enemies, including after an AP bounce. Stage 0's world bodies hide this because they are supposed to be layer 1.
- **AP versus cover.** No normal, no nearest-hit order, no skin const, and a muzzle on y = 0. Under-validated requirements: AP pierces enemies, bounces off walls and cover at most twice, and does not damage cover; raw shots disappear on walls and cover instead of on the floor at spawn.
- **Icon path versus "no missing resources."** The four-file list does not clear `application/config/icon`. Under-validated requirement: `godot --headless --quit` prints no missing-resource error on a project created from the engine template.
- **Mask literals and the `^` formula.** Under-validated requirement: every gameplay number, including layer masks and the reload-time scale, is the const in `config.gd` and means what the spec says (0.8 per level, not XOR).
