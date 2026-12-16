### Requirements Check

I agree with this proposal. It is the stage 7 structure later content can extend without a second bus or a second pool script.

`scripts/catalog.gd` holds `ENEMIES`, `COVERS`, `WAVES`, and an empty `EVENTS` array. There is no `scripts/content/` directory. `enemy_runner.gd` and `enemy_shooter.gd` stay, declare the row fields, and the tick reads those fields. `kind` does not select a branch. Cover shape stays `is_column`, written with `hp` and `_max_hp` before `add_child`. One `_die` per script, in the order `add_reserve`, `enemy_died`, `enemy_killed`, `queue_free`. An unknown id spawns nothing and does not increment `_alive`.

The bus is a scene child in group `bus`, process mode inherit, no process function. `entity_hit(victim, source, position, damage)` keeps the victim and the attacker as different arguments. `source` is `&"player_bullet"`, `&"enemy_bullet"`, or `&"runner_melee"`. `victim` is the row id, `&"player"`, or `&"cover"`. `cover_destroyed` stays position-only. `reserve_changed` carries `&"kill"`, `&"shop"`, `&"reload_hold"`, and `&"interrupt"`. The interrupt floater stays `_popup(-1)`. Emit is after the write, and only when the number changed. Stage 7 connects nothing. `hud.gd` stays on `reload_current_scene`. No autoload.

`scripts/pool.gd` is created after the wave manager. Enemies are inserted at the pool's index. Bullets are children of the pool, so a shot armed this frame steps once, after the wave tick. The shop and the victory stay on the next wave tick. Idle bodies are taken first, then live index 0, and `acquire` returns null when that body is `_resolving`. The previous tracer is `free()`d before `visible = true`. Cap 32 sits above the high water of 25. A later particle, casing, or decal pool is another node of this script, another factory, another `Config` limit, and another stored reference.

Those choices meet the data rule, the one-record rule, the bus split, the pool limit, the reload rule, and the unchanged combat rules. `source` beside `victim` is the hit contract. It does not need a rename to `cause`, a split into `&"player_ap"` and `&"player_raw"`, or a cover shape on `cover_destroyed`.

Three concrete gaps remain inside this same file tree. None of them is a different catalog path, signal list, pool class, or enemy script.

### Architectural Strengths

- The row is what the tick reads. A later enemy that moves like a runner is one dictionary pointed at `enemy_runner.gd`, and it reports its own `kind`. A new tick is one new script on that row. The shared shell is absent, so a second `_die` cannot grant ammo twice. The four-step death order is written once, and a later script follows that order.
- `EVENTS` is the empty array in the file that already exists. Stage 7 does not iterate it and does not add a fifth signal. The stage that adds an event appends one dictionary and publishes through the four signals.
- Victim, attacker, and reserve reason travel on the signal. A later subscriber does not call the weapon to learn which write happened, and does not treat one field as the shooter on one call and the cover on the next. `&"cover"` is enough for that split. Column versus box stays `is_column` on `cover.gd`.
- The pool's place in the tree is the physics rule for both spawners. The weapon is earlier than the pool. The shooter is inserted in front of the pool. Both parent the new bullet into a part of the walk that has not run yet, and that part is still after `wave_manager._physics_process`.
- `acquire` fails closed on the body whose hit is on the stack, and `release` of that body changes nothing until the marker is cleared. The weapon's existing failed-spawn path spends nothing. At cap 32 the three waves do not take the branch. The check is still in `acquire`.
- Bus, pool, bullets, and run state are children of `current_scene`. «Заново» drops them. `main._ready` builds the next run from `Config`. Catalog rows are const. Only the HUD is `PROCESS_MODE_ALWAYS`.

### Weaknesses and Risks

- The enemy record lists `kind`, `hp`, `speed`, and the combat fields. It does not list a script value. The prose says `set_script` runs first and that a later behavior is "one new script named by that record." `wave_manager` is not given a key to pass to `set_script`. An implementer who matches on `&"runner"` and `&"shooter"`, or who `load()`s a path string at spawn, either edits the spawner for every new enemy or skips the preload rule. `catalog.gd` is not said to `preload` `enemy_runner.gd`, `enemy_shooter.gd`, and `cover.gd`. Those preloads are const, and the enemy scripts do not preload the catalog, so the preload can live in `catalog.gd` without a cycle.
- The shooter field list is `kind`, `hp`, `speed`, `color`, `fire_range`, `fire_interval`, `hunt_interval`, `damage`, `retarget_interval`. `_spawn` copies the pool onto the shooter before `add_child`. That name is not declared. In Godot 4 a set of a property the script does not declare does not stick. The shooter then takes the null-acquire path and returns before `launch`, so wave-3 hunters stop firing while runners still melee. The weapon side is "one call on the existing Weapon node" with no method name and no declared property. The same copy has to land on a slot `weapon.gd` actually has.
- `position` is a different fact on each emit. A player bullet reports the bullet position. An enemy bullet and a melee hit report the player position. A cover chip reports the cover position. A later spark or decal, which is why the pool script is reusable, cannot treat that argument as the impact point. The collision point is already in the bullet's hit. Melee has no collision point; the player position is the right copy there.
- Handlers "do not ... acquire." `release` during `entity_hit` is already refused by `_resolving`, and `acquire` already returns null when the oldest body is that same body. A ban on every `acquire` means a later hit subscriber cannot take an instance from a particle pool. The bus and the pool then cannot meet. The bullet also "marks itself `_resolving`" with no method on `pool.gd`. A particle script cannot reuse the limit API until that bracket is a call on the pool.

### Improvement Suggestions

- Put a preloaded script on every enemy row and both cover rows, under one key. `catalog.gd` preloads `res://scripts/enemy_runner.gd`, `res://scripts/enemy_shooter.gd`, and `res://scripts/cover.gd` and stores those values. `_spawn` and `_build_covers` read the key and call `set_script` with it, then write the named fields, then `add_child`. They do not branch on `kind` to pick a file, and they do not `load()` a path. A later script is a new `preload` in this file and one new row.
- Declare the pool property on `enemy_shooter.gd` in the same list as `damage` and `fire_interval`, and assign it after `set_script`. Name the weapon call, as a method or a declared property on `weapon.gd`. `player.gd` stays unedited.
- For bullet hits, including the cover chip, `position` is the collision point from the hit that just landed. For runner melee, `position` is the player's position. One sentence in the emit list is enough.
- Narrow the handler ban to damage, ammo, `_alive`, the shop, `end_game`, `restore`, and `acquire` or `release` of the body whose callback is open. Add two methods on `pool.gd` that set and clear `_resolving`. The bullet calls them. A later pooled script calls the same methods. `acquire` and `release` stay the methods every pool exposes.

### Critical Issues

No critical miss on the four points the round-1 verdict left open. Catalog path, hit payload, pool parent, and lookup are specified and they match the extension seams: one const file with an empty event array, victim separate from attacker, pool after the wave node, existing scripts with declared row fields.

The design is not implementable from this text alone until the script value is a preload on the row and the shooter pool property is declared. Without the first, requirement 2 depends on a branch the proposal forbids. Without the second, the null-acquire path silently deletes shooter fire. The position meaning and the total `acquire` ban do not change waves 1–3. They freeze the bus and the pool into a shape a later effect has to rewrite.

### Overall Assessment

Agreed, with four remaining gaps, two of which block a faithful implementation. Add the preloaded `script` key on the catalog row, and declare the pool slot ` _spawn` copies onto the shooter and the weapon. Then lock `position` as the collision point on bullet hits and the player position on melee, and let a handler `acquire` from a pool as long as the body in callback stays put. Signal names, group `bus`, `scripts/pool.gd`, `is_column`, and the two enemy scripts can stay as written.
