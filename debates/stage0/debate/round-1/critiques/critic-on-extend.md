# Edge-Case Critic on Extensible Architecture — Round 1

## Requirements Check

Major requirements are the same set as for the other proposal: Stage 0 file layout, one minimal `main.tscn`, code-built dark arena, `config.gd` holding every gameplay number and the six layer bits, runtime changes only for reload time, magazine size, and cover bonus HP, a scene reload restoring HP, ammo, magazine, reload time, and cover HP, bullets missing their own faction, AP pierce plus bounce off walls and cover with no cover damage, raw shots disappearing on walls and cover, `InputMap.add_action` without a hand-edited input map, and a headless launch with no parse or missing-resource errors.

The const class, the refusal of an autoload, the mask table (13 and 11), the full-integer layer assignment, and the `has_action` guard are aimed at those requirements and should stay. The coverage table calls the starting numbers solved by "the stage that first reads one adds a const." That leaves the numbers out of the file this debate is supposed to lock, which is how they leak into later scripts. Cover bonus HP is stored on the cover bodies themselves, so the run-level mutation the spec names does not survive the between-wave restore. Those two are inadequate coverage, not polish. The suggestions below keep `weapon.gd` as the only gun seam. They do not add a weapon base class, a registry, a second layer, or an autoload.

## Strengths

- No autoload and no `var` on `Config`. The write-up cites the actual lifetime: `reload_current_scene()` replaces `current_scene` only, autoload `_ready` does not run again, and a reset placed in that `_ready` would never see defeat or victory. Magazine, reserve, reload time, and player HP on the nodes the reload frees is the right restart for those fields.
- The input guard matches the engine. `add_action` errors with "InputMap already has action …" and returns into the rest of `_ready` when the name exists. `action_add_event` dedupes only an exact event; device id 0 is normalized after that test, so a non-matching event still appends. Skipping both calls when `has_action` is true avoids the error and the extra binding. Refusing `project.godot` `[input]` entries for gameplay actions avoids a second collision with `add_action`.
- Collision is specified as one-directional, which is Godot 4's rule for areas and for `CharacterBody3D` motion: the scanner's mask must include the other object's layer. Floor and cover masks of 0 still stop movers who scan `world` and `cover`. The warning about `set_collision_layer_value` is exact: turning layer 2 on leaves layer 1 on, and a player who is also `world` is hit by every bullet that scans walls.
- The response table separates AP, raw, and enemy bullets. Enemy bullets are specified to despawn on walls, damage cover, and stay out of the enemy layer. One `player_bullet` layer for both shot types matches the closed layer list.
- The floor shape rule (collider at y ≤ 0, later bodies and shots above y = 0) is the right constraint for sharing `world` between the floor and the walls. Stage 0 builds primitives and an `Environment` in code and does not preload deferred scripts.
- Keeping a template `icon.svg` when `project.godot` already points at it is the only proposal that mentions the icon at all.

## Weaknesses

### Cover bonus HP dies between waves, which is not a scene reload

The spec's cover upgrade is a run number: +1 HP, and intact covers are restored between waves. This proposal stores `max_hp` and current HP on each `cover.gd` only. The shop "adds +1 to living covers."

- If the shop opens after every cover has been destroyed, there is no node to write. The purchase does nothing, and the next wave's covers copy the base const.
- If the wave manager frees covers and spawns the next wave's set, the new bodies never saw the shop call. They spawn at base HP.
- If restore runs as "set current HP from `Config.COVER_HP`," it overwrites the +1 on the survivors every wave.

Magazine size survives between waves because it lives on `weapon.gd`, which stays in the tree. Cover bonus does not have that owner. `wave_manager.gd` is already required and already lives for the run. The bonus has to live there (or on another node the reload frees) and both restore and spawn have to read `COVER_HP + bonus`. A per-cover `max_hp` is the damaged piece, not the upgrade. Scene reload then drops the bonus because it drops the wave manager. No autoload is required.

The same gap is why a second weapon is a bad analogy here: the proposal says a second gun must not share one global magazine. Cover bonus is the opposite kind of value. It is one run-wide modifier applied to many bodies. Putting it only on the bodies that happen to be alive is how the modifier disappears without a reload.

### The consts that later scripts will inline are exactly the ones the spec mutates

Stage 0 arena sizes are real consts. Reload scale 0.8, magazine +2, cover +1, and bounce cap 2 are acknowledged and then the bases are "names only," added in whatever change first reads them. The file that first needs them is a logic script: `weapon.gd`, `player.gd`, `cover.gd`. The path of least resistance is a literal in that script, which is the failure mode "no magic numbers in logic" exists to stop.

These names are already fixed by the spec or by the restart list, and they are absent here:

- `RELOAD_TIME`, `MAGAZINE_SIZE`, `RESERVE_AMMO` — shop and restart.
- `COVER_HP` — the base under the +1.
- `PLAYER_HP` — restart restores it.
- `RELOAD_MOVE_SPEED_MULT` — the context names this multiplier. While reloading, speed is scaled by it. Deferring the name means `player.gd` can multiply by `0.6` and still "follow" the proposal.

Stage 0's own `main.gd` is also allowed to leak. Background and albedo are "near-black" and "dark," with no color consts. `LIGHT_ENERGY` is 0.35 and `AMBIENT_ENERGY` is 0.08. An unnamed dark albedo under those energies can fail "a dark arena is visible" in the windowed launch. Headless mode has no pixels, so it cannot catch a black frame. The light's aim ("down across the floor") is another Euler literal in `main.gd`.

`BULLET_CLEARANCE` is missing too. The y ≤ 0 rule is prose. The height that keeps a shot above the floor will be a literal in `bullet.gd`. If that literal is 0, every raw shot dies on `world` at spawn and every AP shot bounces off the floor.

### Camera pitch is written as "below the horizon"

`CAMERA_PITCH_DEGREES` is 60, described as "below the horizon, looking at the spawn," and the camera is "placed `CAMERA_DISTANCE` from `SPAWN`" so the view is 60° below the horizon. The spec's camera is about 60° above the spawn, looking down.

Godot's `Camera3D` looks along local −Z. A positive `rotation.x` pitches up; top-down cameras use a negative X rotation (straight down is −90°). Two transcriptions of this paragraph hide the arena, which is the Stage 0 acceptance the player can see:

- Treat "below the horizon" as the direction from the spawn to the camera. The camera is placed under the floor. `FLOOR_THICKNESS` is 0.5 downward from y = 0, so a point 16 units below the origin is outside the arena, and a small negative offset is inside the floor box.
- Assign `rotation_degrees.x = CAMERA_PITCH_DEGREES` (positive 60) and move the camera along +Z. The lens points at the sky. The clear color is the near-black background. The floor never enters the frame.

Headless quit still succeeds. The windowed check fails. The position has to be an elevation above the horizontal (height `distance * sin(pitch)`, back offset `distance * cos(pitch)`) and then `look_at(SPAWN)`. The const stays 60. The sign lives in the placement, not in a positive X rotation.

The floor mesh has a related Stage 0 miss. A `BoxMesh` is centered on its `MeshInstance3D`. The proposal offsets the collision box so its top is y = 0 and does not say the mesh is shifted by half `FLOOR_THICKNESS`. A centered visual box of height 0.5 occupies y = −0.25 to +0.25 and sticks out of the collider. Walls "just outside the four floor edges" with length equal to the floor, and not length plus `WALL_THICKNESS`, leave an open square of `WALL_THICKNESS` at each corner. A later body slides out through that square. A shot leaves through it without a world hit, so raw shots do not disappear and AP shots do not bounce. The spec's walls have to block movement and stop bullets on the whole perimeter, corners included.

### Pause and mouse mode survive the reload this design trusts

Defeat and victory call `reload_current_scene()` and nothing else. `SceneTree.paused` is not part of `current_scene`. Reloading while paused leaves the new tree paused. `_ready` still runs, so the new arena is built and looks like a successful restart, then `_physics_process` and normal input do not run.

Pause is "not implemented in Stage 0," but the action is registered on `main.gd`, which inherits the default process mode. The later handler, if it stays on that node, receives the first Esc, sets `paused`, and then is silent. The second Esc cannot unpause. There is no `PROCESS_MODE_ALWAYS` node, so the unpause that would have to precede reload is unreachable. Escape is also still `ui_cancel` in the engine template, and W/A/S/D are still `ui_up` / `ui_left` / `ui_down` / `ui_right`. One shop focus plus one Esc press handles `ui_cancel` in the GUI and `pause` in gameplay. The proposal's "built-in `ui_*` actions are left alone" preserves that double binding.

`Input.mouse_mode` is process-global as well. This proposal never says the aim ray keeps a visible cursor. If combat captures the mouse, reload keeps the capture. The next run's aim ray sits at screen center, so the shot the reload dilemma is about cannot be aimed. The cursor mode has to be set to visible as part of the same restart that clears `paused`.

### Faction mask and AP versus cover, with the ray default left open

The mask numbers themselves exclude the owner faction, and that is necessary. It is not sufficient:

- `world` is still bit 1, the engine default. The proposal states the failure and keeps the assignment. A player or enemy whose layer was not overwritten is a wall. AP bounces off the owner. Raw shots despawn on the owner. The script never sees a `player` or `enemy` layer, so a faction check written against the table does not even run.
- The bullet query is "area or ray, decided in `bullet.gd`." `PhysicsRayQueryParameters3D.collision_mask` defaults to every layer (`4294967295`). An area's default mask is 1. Forgetting the mask on a ray hits the player even after the player's layer was set to bit 2. Forgetting it on an area hits only layer 1, which is `world`, and therefore still hits a player who was left on the default layer. The architecture has to say the query assigns the table mask and excludes the shooter's RID. Exclude-owner alone does not save other enemies from an enemy bullet when they are all still on bit 1.
- `body_entered` has no collision normal. Choosing `Area3D` in that open decision makes "bounce off cover" unimplemented. A zero normal from `hit_from_inside`, when the ray starts in the floor or in the shooter, collapses the direction.
- The table's AP/cover cell is only "Bounce, no damage." It has no row for the impact after the second bounce. A fall-through into the enemy-bullet cover path damages cover on the killing hit, which the spec forbids. There is no nearest-hit rule, so one segment that crosses an enemy and then a cover can pierce the cover or skip the enemy. There is no once-per-body rule, so overlap damage applies every physics frame inside one enemy. There is no skin const, so the next query starts on the surface, re-hits the same cover, and spends both bounces in one panel. AP then disappears on first contact, which is the raw-shot behavior. The strong round the player waited for does not exist.

Stage 0 acceptance builds five static bodies on layer 1 and quits. None of these shots exist yet, so the command cannot fail them.

### The icon fix can still fail the exact headless command

Keeping `icon.svg` avoids a dangling path only after the editor has imported it. `application/config/icon` loads at startup. A clone with no `.godot/imported` cache prints that `icon.svg` failed to load. `godot --headless --quit` quits on the first iteration and does not wait the way `--import` does. The spec's command is the short one. The missing-resource check is then a race with the import cache of a file the arena does not use.

Clear the icon setting (and leave `default_environment` empty; a new Godot 4 project does not ship `default_env.tres`, but a leftover path in that key is loaded at scene start anyway). A 4.4 hand-written `main.tscn` with a stale script uid fails the same console check even when `main.gd`'s path is correct. The editor should save that one scene so the uid matches.

The full `has_action` skip is right, and the first process never has the gameplay actions, so headless quit also cannot see a broken guard. That is the same blind spot as the collision table.

## Suggested Improvements

- Store `cover_hp_bonus` on `wave_manager.gd`, starting at 0. The shop adds `COVER_HP_BONUS` once. Restore and every new spawn set HP from `COVER_HP + cover_hp_bonus`. Per-cover current HP starts from that value and is the only per-piece state. Reload frees the wave manager, so the bonus does not outlive the run.
- Lock the const names now, with provisional values in `config.gd`: `PLAYER_HP`, `MAGAZINE_SIZE`, `RESERVE_AMMO`, `RELOAD_TIME`, `RELOAD_MOVE_SPEED_MULT`, `COVER_HP`, floor and wall and background colors, light yaw and pitch, `BULLET_CLEARANCE`, and a bounce skin. Later stages replace literals in that file only. This is the rule the proposal already states; the names have to exist before `weapon.gd` is written, or the rule arrives too late.
- Place the camera above the spawn at 60° elevation and aim it at `SPAWN` with `look_at`. Do not assign the positive const to `rotation.x`. Shift the floor `BoxMesh` by half the thickness so the visual top is y = 0. Extend each wall's length by `WALL_THICKNESS` so the four corners are solid.
- Leave physics layer 1 unused and unscanned. Put `world` on a different bit. Recompute masks as ORs of the named bits, not as a second pair of literals 13 and 11. Assign both layer and mask as full integers on every body, including the Stage 0 floor and walls.
- Lock the shot query as a sweep that returns the nearest hit and a normal, with the table mask and the shooter excluded. Two deflections, then the next wall or cover impact despawns and does not damage cover. One damage application per body per shot. Area signals do not replace the normal.
- Register input once, as already specified, and in that same path remove W/A/S/D from the template `ui_*` move actions and Escape from `ui_cancel`. Handle `pause` on a `PROCESS_MODE_ALWAYS` node. Restart sets `paused = false` and `Input.mouse_mode` to visible, then reloads.
- Clear `application/config/icon` so headless startup does not load `icon.svg`. Keep creating the `Environment` in code.

## Critical Gaps

- **Cover bonus lifetime.** Under-validated requirement: the shop's +1 is a run mutation, intact covers come back between waves at the upgraded HP, new covers in that run use it too, and defeat or victory restores the base. The current owner table fails the between-wave half without any autoload.
- **Magic numbers.** Under-validated requirement: reload time, magazine size, reserve, cover HP, player HP, and `RELOAD_MOVE_SPEED_MULT` live in `config.gd`, and Stage 0's colors do too. "Add the const later" is the leak.
- **Visible arena.** Under-validated requirement: the window shows a dark arena from about 60° above the spawn. "Below the horizon," a positive X rotation, an unshifted floor box, and a very low unnamed albedo all pass `godot --headless --quit` and fail the window.
- **Corner gaps.** Under-validated requirement: walls block movement and stop shots. Open corners let bodies and bullets leave without a `world` hit.
- **Restart flags.** Under-validated requirement: a full restart restores a running arena, not a paused tree and not a captured cursor. `_ready` during pause looks like success.
- **Faction hits and AP versus cover.** Under-validated requirements: bullets miss their own faction (including a body left on layer 1, and a ray left on the all-layers default); AP pierces enemies, bounces off walls and cover at most twice, and never damages cover; raw shots die on walls and cover, not on the floor at the muzzle. Stage 0's five static bodies never take those paths.
- **Icon versus the named acceptance command.** Keeping `icon.svg` still depends on an import cache that `--headless --quit` will not wait for.
