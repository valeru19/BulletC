## Core Idea

Three new scripts under `scripts/`. No new scene, no autoload, no `class_name` on those scripts, no `Resource`, no effect node, no enemy shell. `scripts/catalog.gd` holds the rows. `enemy_runner.gd`, `enemy_shooter.gd`, and `cover.gd` stay the behavior scripts and read those rows. `scripts/event_bus.gd` announces writes that already happened. `scripts/pool.gd` is one bullet pool, created after the wave manager.

Combat numbers stay the constants they already are. The only new constant is `Config.BULLET_POOL_LIMIT: int = 32`. Every new script preloads `res://scripts/config.gd`.

## Minimal Architecture

Wiring edits: `config.gd`, `main.gd`, `wave_manager.gd`, `enemy_runner.gd`, `enemy_shooter.gd`, `cover.gd`, `bullet.gd`, `weapon.gd`.

Untouched: `player.gd`, `shop.gd`, `hud.gd`. Restart stays `get_tree().reload_current_scene()` in `hud.gd`.

### `scripts/catalog.gd`

Extends `Object`. Const only. Values are `Config` constants, not copied literals. Preloaded by `main.gd` and `wave_manager.gd`. The path is `scripts/catalog.gd`. There is no `scripts/content/` directory.

`ENEMIES`, keyed by `StringName`. The spawner copies these fields onto the body. The tick reads the fields.

- `&"runner"` → `enemy_runner.gd`. Fields: `kind`, `hp`, `speed`, `hunt_speed`, `color`, `melee_damage`, `melee_range`, `melee_cooldown`. Values: the id, `Config.RUNNER_HP`, `Config.RUNNER_SPEED`, `Config.RELOAD_HUNT_SPEED`, `Config.RUNNER_COLOR`, `Config.RUNNER_MELEE_DAMAGE`, `Config.RUNNER_MELEE_RANGE`, `Config.RUNNER_MELEE_COOLDOWN`.
- `&"shooter"` → `enemy_shooter.gd`. Fields: `kind`, `hp`, `speed`, `color`, `fire_range`, `fire_interval`, `hunt_interval`, `damage`, `retarget_interval`. Values: the id, `Config.SHOOTER_HP`, `Config.SHOOTER_SPEED`, `Config.SHOOTER_COLOR`, `Config.SHOOTER_RANGE`, `Config.SHOOTER_FIRE_INTERVAL`, `Config.SHOOTER_HUNT_INTERVAL`, `Config.SHOOTER_DAMAGE`, `Config.SHOOTER_TARGET_INTERVAL`. No `hunt_speed`. Shooter hunt only shortens the fire interval. Move speed stays `speed` or zero.

`kind` is the row id, copied onto the body, and emitted on death and on a hit. A later row that reuses `enemy_runner.gd` keeps that script and reports its own id. The tick does not branch on `kind`.

`COVERS` is an ordered array of two records, both `cover.gd`:

- `&"column"`, `is_column = true`, positions = `Config.COVER_COLUMN_POSITIONS`, `hp` = `Config.COVER_HP`.
- `&"box"`, `is_column = false`, positions = `Config.COVER_BOX_POSITIONS`, `hp` = `Config.COVER_HP`.

The shape flag is `is_column`, the property `cover.gd` already branches on.

`WAVES` is an ordered array of three waves. Each wave is an ordered array of `{id, count}`: runners, then shooters, counts from `Config.WAVE_1_RUNNERS`, `WAVE_2_RUNNERS`, `WAVE_2_SHOOTERS`, `WAVE_3_RUNNERS`, `WAVE_3_SHOOTERS`. An array, so order cannot shuffle. That is 6 runners; then 6 runners and 2 shooters; then 8 runners and 4 shooters. The queue stores those ids as `StringName`.

`EVENTS` is an empty `Array[Dictionary]`. Stage 7 does not read it, does not iterate it, and does not add a fifth signal. A later event type appends one dictionary here and publishes through the four signals below. This stage does not define that dictionary's other keys and does not add a handler script.

Shared rules stay `Config` reads inside the behavior scripts: layers, masks, radii, heights, `RAW_KNOCKBACK`, `RAW_KNOCK_DECAY`, `RAW_STAGGER_TIME`, `AMMO_PER_KILL`, `ENEMY_BULLET_SPEED`, `COVER_BULLET_DAMAGE`, hide-line tolerances, hunt and stagger paint. Those are not type rows.

### What the ticks read

`set_script` runs first, then the named field writes, then the body enters the tree. Writes before `set_script` would miss the script properties. `_ready` therefore sees the row.

Declared on `enemy_runner.gd`: `kind`, `hp`, `speed`, `hunt_speed`, `color`, `melee_damage`, `melee_range`, `melee_cooldown`. `_ready` does not write `Config.RUNNER_HP`, `Config.RUNNER_SPEED`, or the melee constants over them. `_build_body(color)` still runs; it is the collision shape, and it uses the row color. The tick uses `hunt_speed` while `is_reloading` is true and `speed` otherwise, melees for `melee_damage` inside `melee_range`, and waits `melee_cooldown`. With the runner row those are 5.5, 3.5, 25, 1.3, and 1.0. `apply_raw_hit` still uses `Config.RAW_KNOCKBACK`, `Config.RAW_KNOCK_DECAY`, and `Config.RAW_STAGGER_TIME`.

Declared on `enemy_shooter.gd`: `kind`, `hp`, `speed`, `color`, `fire_range`, `fire_interval`, `hunt_interval`, `damage`, `retarget_interval`. `_ready` does not overwrite `hp` or `color`. `_ready` still sets `_fire_wait = fire_interval`, so the first shot is not on the spawn frame. The row's `fire_interval` is 1.5. In range, velocity is zero and the interval is `hunt_interval` (0.75) while the player reloads, otherwise `fire_interval`. Out of range, velocity uses `speed` (`SHOOTER_SPEED`). It never uses hunt speed. `_shoot` passes the row's `damage` into `launch` and still passes `Config.ENEMY_BULLET_SPEED`. Retarget stays `retarget_interval` (0.5). `_build_body` stays.

`wave_manager._compose` expands `WAVES[wave - 1]`. Past the last row, it uses the last row, which is what `index >= 3` does today. `_spawn` looks up `ENEMIES`. An unknown id spawns nothing and does not increment `_alive`. It is not turned into a runner. The queued ids are only `runner` and `shooter`.

### One death path

`take_damage` on each enemy script calls that script's `_die` once, when `hp` hits 0. `_die` stays in `enemy_runner.gd` and in `enemy_shooter.gd`. There is no `enemy.gd`, no `behaviors/` script, and no second call. One death grants ammo once and decrements `_alive` once.

Order inside `_die`, which is the order the calls already have:

1. `add_reserve(Config.AMMO_PER_KILL)` — popup `+2`, then `reserve_changed` with delta `+2`, reason `&"kill"`.
2. `waves.enemy_died()`.
3. `enemy_killed` with the body's `kind` and position.
4. `queue_free`.

### Covers

`main._build_covers` walks `COVERS` and each position array. For each spot it attaches `cover.gd`, sets `is_column`, `hp`, and `_max_hp` from that row, then `add_child`. `cover._ready` branches on `is_column` for the cylinder or the box. If `_max_hp` is already greater than 0, `_ready` keeps `hp` and `_max_hp`. If it is still 0, `_ready` sets both from `Config.COVER_HP` so `_refresh` cannot freeze on a half-built body. Catalog spawn always sets both, so the eight covers take the row value, which is `Config.COVER_HP`. `restore` is unchanged: `Config.COVER_HP + cover_bonus` through group `covers`. A cover at 0 HP is `queue_free`d, leaves the group, and is not restored. Covers are not pooled. `restore` emits nothing.

### `scripts/event_bus.gd`

`main.gd` creates it in `_ready` before covers, names it `EventBus`, adds it as a child, and puts it in group `bus`. `PROCESS_MODE_INHERIT`. No `_process`. No autoload. No stored run state. Its sibling index does not matter: it has no physics callback.

Signals, typed, emitted with `emit()` and the default connect flags. No `CONNECT_DEFERRED`:

- `enemy_killed(kind: StringName, position: Vector3)`
- `entity_hit(victim: StringName, source: StringName, position: Vector3, damage: int)`
- `cover_destroyed(position: Vector3)`
- `reserve_changed(delta: int, reserve_after: int, reason: StringName)`

`victim` and `source` are different facts.

`victim` is the id of who was hurt: the body's `kind` for an enemy (`&"runner"` or `&"shooter"`, or a later row id), `&"player"` for the player, `&"cover"` for a cover. Player and cover do not grow a `kind` field. The emit site already knows those two.

`source` is always the attacker: `&"player_bullet"`, `&"enemy_bullet"`, or `&"runner_melee"`.

`reason` is one of `&"kill"`, `&"shop"`, `&"reload_hold"`, `&"interrupt"`. A subscriber tells those writes apart without calling the weapon. The hold literal is `&"reload_hold"`.

Stage 7 connects nothing inside `scenes/main.tscn`. A headless check may connect from outside the scene with the default connect flags. It is not a node `main.gd` creates.

Lookup stays `get_first_node_in_group(&"bus")`, same as `weapon` and `waves`. One bus, so the group cannot grab the wrong node. A missing bus skips the emit. The gameplay call already happened.

Emit is always after the mutation, and only when the mutation changed the number.

Hit emits, each with victim and source:

- Player bullet on an enemy, inside `_damage_once`, after `take_damage` and after the raw-knockback decision. Victim is the body's `kind`. Source is `&"player_bullet"`. Position is the bullet position. Damage is the shot's damage. A repeated id in `_hit_ids` returns before damage and before the emit. If `hp` did not change, there is no emit. A killing blow has already run `_die`, so the listener sees `enemy_killed` before `entity_hit` returns. `hp` is 0, so `apply_raw_hit` is not called. A non-killing raw hit still calls `apply_raw_hit` after `take_damage` and before `entity_hit`. An AP hit does not knock.
- Enemy bullet on the player, same function. Victim is `&"player"`. Source is `&"enemy_bullet"`. Position is the player's position.
- Runner melee: after `player.take_damage`, and only if the player's `hp` changed. Victim `&"player"`, source `&"runner_melee"`, the player's position, `melee_damage`.
- Enemy bullet on a cover: the cover branch in `_resolve_hit`, which does not go through `_damage_once`. After `take_damage(Config.COVER_BULLET_DAMAGE)`, if cover `hp` changed, the bullet emits `entity_hit` with victim `&"cover"`, source `&"enemy_bullet"`, the cover's position, and that damage. `cover.take_damage` does not emit `entity_hit` and does not learn an attacker argument. If that call decides `hp <= 0`, it emits `cover_destroyed` with the position copied into the argument, then the existing `queue_free`, and the bullet emits `entity_hit` after that returns. A non-lethal cover hit emits only `entity_hit`.

No `entity_hit` for a pierce repeat, a target whose `hp` did not change, a player bullet touching cover, or an AP bounce. The check is the `hp` value before and after the call that already exists. `take_damage` does not gain a bool return.

Reserve emits, after the number is stored:

- `add_reserve`: reason `&"kill"`. The only caller is `_die`.
- `spend_reserve`: on success, reason `&"shop"`, delta `-amount`, after the popup. A failed spend emits nothing. Shop buys are the only caller.
- `_try_start_reload`: after `reserve -= _pending`, reason `&"reload_hold"`, delta `-_pending`. No popup, as today.
- `_interrupt_with_raw`: spawn first. A failed spawn returns before any reserve write and emits nothing. On success, refund `_pending`, then spend 1, then one `reserve_changed`. Delta is that net (`pending - 1`), which is positive when the magazine was empty enough for `pending > 1`. Reason `&"interrupt"`. `_popup(-1)` stays the direct HUD call and is not the signal delta. Reserve 0 still returns before the spawn and before the emit, and the state stays `RELOADING`.

`_finish_reload` does not change reserve and emits nothing. `_popup` is not moved onto the bus. `enemy_died` is not moved onto the bus. The HUD does not subscribe. Handlers do not apply damage, add ammo, decrement `_alive`, open the shop, call `end_game`, `restore`, or `acquire`.

### `scripts/pool.gd`

One `Node`. `main.gd` creates it immediately after `_build_waves()` and before the HUD and the shop. Name `BulletPool`. No group. No `_process` and no `_physics_process`. `PROCESS_MODE_INHERIT`. `setup(limit, factory)` stores `Config.BULLET_POOL_LIMIT` and a callable that builds a `CharacterBody3D`, attaches `bullet.gd`, parents it to the pool, and returns it.

The pool is not looked up with `get_first_node_in_group`. `main.gd` already has the node. After the pool exists it passes that reference into the weapon (one call on the existing `Weapon` node; `player.gd` is not edited) and into the wave manager. `_spawn` copies it onto the shooter before `add_child`.

A null pool makes `weapon._spawn_bullet` return false before `mag -= 1` and before any reserve write. The state machine stays put. The built scene has the pool, so one AP shot still moves the mag from 6 to 5. A shooter with a null acquire returns without calling `launch`. The fire wait was already set, which is the early return the shooter already has when the scene is missing.

### Tree order

`_ready` order: bus, covers, player (weapon under the player), wave manager, bullet pool, HUD, shop.

Spawned enemies are not appended with `get_parent().add_child`. `_spawn` inserts the body at the pool's index, so the enemy occupies that index and the pool becomes the next sibling. Enemies therefore tick after the wave node and before every bullet. The weapon is earlier still, under the player.

Bullets are children of the pool. A shot launched from the weapon or from a shooter is parented into a part of the tree the flush has not reached yet. `launch` sets the muzzle, then that bullet gets one `_physics_process`. It is not stepped twice. A reused shot is not delayed to the next frame. The wave tick has already finished, so `enemy_died` only decrements `_alive`, and the shop or the victory still opens on a later wave tick.

That pairing is the whole placement rule: the pool follows the wave manager, and both spawners run before the pool's children. A pool after the wave manager with shooters appended at the end of the scene would put the shooter's new bullet behind the iterator. This spawn does not do that.

### Acquire, release, and the body on the stack

The pool owns two arrays and one marker. `_live` is acquire order. `_idle` is bodies `release` has removed from `_live`. Live count is `_live.size()`. `_resolving` is the bullet whose `_physics_process` is on the stack, or null.

The bullet's parent is the pool. `_physics_process` marks itself `_resolving` on entry. Every return from that function clears the marker first. A flight that ends calls `release` only after the clear. Emits run inside `_resolve_hit`, while the marker is still that body.

`acquire`, then the caller `launch` before either function returns to gameplay:

1. If `_idle` is not empty, take one. Do not construct. A resolving body is still in `_live`, so it is not this body.
2. Else if `_live.size()` is under the limit, call the factory once.
3. Else if `_live[0]` is not `_resolving`, take `_live` index 0, the least recently acquired live body. Do not park it first. Do not take index 1.
4. Else the only recycle victim is the body whose hit is on the stack. Return null. The weapon spends nothing. The shooter does not call `launch`.

Then append the body, so it is the newest, turn `set_physics_process(true)`, and return it. `launch` resets the shot.

`release` replaces every `queue_free` on the bullet (lifetime, raw hit, player hit, cover hit, failed bounce, degenerate bounce). If the body is `_resolving`, `release` returns immediately: it stays in `_live`, and it is not parked. A subscriber that calls `release` during `entity_hit` hits this case, because the emit is still inside `_physics_process`. The bullet's own `release` runs after the marker is cleared, so that call removes the body from `_live` and appends it to `_idle`. It then `call_deferred` a park. The park returns immediately if the body is in `_live` again. Otherwise it sets `set_physics_process(false)`, `visible = false`, `collision_layer = 0`, `collision_mask = 0`, disables the collision shape, and moves it to `Vector3(0, -100, 0)`. Deferred park matches today's deferred `queue_free`: the body stays in the physics space until the flush. A same-frame reuse is already back in `_live`, so the park cannot hide it.

`launch` always runs before the bullet's next physics step and always clears the previous life, before the body can collide or be seen:

- `_age = 0`, `_ricochets = 0`, `_hit_ids.clear()`, `velocity = Vector3.ZERO`.
- Collision exceptions cleared by RID. `get_collision_exceptions` returns `Array[RID]`. `remove_collision_exception_with` takes a `CollisionObject3D`, so that pair is not the clear. `launch` reads `PhysicsServer3D.body_get_collision_exceptions` on the bullet's RID and removes each RID with `PhysicsServer3D.body_remove_collision_exception`. That still clears an exception whose node was already `queue_free`d.
- Any existing tracer is freed immediately with `free()`, before `visible = true`. A new tracer is built only for an AP shot. Raw and enemy shots have none. The body is not shown with the previous tracer still attached.
- `visible = true`, the collision shape enabled, layer and mask set as they are today. Park is the only place that sets `visible = false`.
- The body is not `is_queued_for_deletion()`, because a pooled bullet never calls `queue_free`.
- Then the existing direction, position, damage, speed, color, and AP tracer.

Idle reuse is the path the three waves actually run. High water is the upgraded magazine `MAG_SIZE + MAG_BONUS` (8), plus the one interrupt raw shot, plus `WAVE_3_SHOOTERS` (4) times `BULLET_LIFETIME / SHOOTER_HUNT_INTERVAL` (4), which is 16. That is 25 bodies in flight. A run fires more than 32 times; those extra shots are idle bodies. 32 stays above 25, so current waves do not take live index 0. The recycle branch is still the one above. Forcing 32 live bullets and firing once stops the oldest and starts the new one at the muzzle on the launch frame, unless that oldest body is `_resolving`, in which case the shot is refused and the in-flight hit continues.

Bullets stay `PROCESS_MODE_INHERIT`. Pause already stops their `_physics_process`. The pool has no process function, so a paused tree cannot spawn from it. The weapon already returns when the shop is open or the run has ended. The spawner already returns when `shopping` is true. Enemies still do not check the shop, so runners still melee and shooters still fire while `shopping` is true. The pool does not grow a second gate.

### Reload

`hud.gd` `_on_restart` stays `get_tree().reload_current_scene()`. That replaces `current_scene`. The bus, the pool, its bullets, the weapon, the wave node, and the covers are children of that scene, so they die with it. Nothing on `tree_exiting` reparents them out. `main._ready` sets `paused = false` and builds a new run from `Config`: HP, mag `MAG_SIZE`, reserve `START_RESERVE`, reload level 0, mag level 0, cover bonus 0, wave 1, `shopping` false. Catalog rows are const. No autoload is added.

### What stays direct

- `take_damage` and `apply_raw_hit`.
- `add_reserve`, `spend_reserve`, and `enemy_died`.
- HUD popups, including interrupt `-1` while the signal carries the net.
- Weapon states `READY` / `RELOADING` / `COOLDOWN`, AP versus raw, interrupt refund-then-spend, empty reserve cannot interrupt.
- Pause on the HUD (`PROCESS_MODE_ALWAYS`) and `get_tree().paused`. The bus, the pool, and bullets inherit. The HUD stays the only `ALWAYS` node.
- The `shopping` flag. Unpause during an open shop leaves it true: enemies move, the weapon and the spawner do not.
- Cover `restore` between waves, and a freed cover absent from group `covers`.

### Non-Functional Considerations (Simplified)

#### Scalability

A later enemy or cover is one record in this file. A new behavior is one new script named by that record. A later particle, casing, or decal pool is another `pool.gd` node, another factory, another `Config` limit, and another stored reference.

#### Security

The stage has no network, no credentials, and no untrusted input. Scene reload drops the bus and the pool with the scene.

#### Maintainability

The tick reads the row, so a second runner does not copy `enemy_runner.gd`. The four signals carry victim, attacker, and reserve reason, so a later subscriber does not read the weapon to learn which write just happened.

#### Operational Concerns

One scene, `scenes/main.tscn`. The arena is still built in code. «Заново» is the existing button. The pause overlay does not reload the scene.

## Simplifications

- One catalog file, `scripts/catalog.gd`, with `ENEMIES`, `COVERS`, `WAVES`, and an empty `EVENTS` array. No content directory.
- The two enemy scripts and `cover.gd` stay. The spawner assigns the declared fields by name after `set_script`. Cover shape stays `is_column`.
- Four signals. `entity_hit` gains `victim` beside `source`. `cover_destroyed` stays position-only. The hold reason is `&"reload_hold"`. Group `bus`. No fifth signal and no subscriber in the scene.
- One pool script, `scripts/pool.gd`, constant `BULLET_POOL_LIMIT`, one stored reference, created after the wave manager. Enemies are inserted at the pool's index. Idle list, then live index 0. `acquire` returns null when that oldest body is `_resolving`.
- `_live` is the only in-use mark. `release` of the resolving body is ignored. The bullet's own `release` runs after it clears the marker.
- Direct gameplay calls stay. The bus only announces.

## Phased Path

1. Stage 7, in this order. Add `BULLET_POOL_LIMIT` and `catalog.gd`. Point the runner and shooter ticks at the new fields, set after `set_script` and before `add_child`. Keep `_fire_wait = fire_interval`. Keep `_build_body`. Keep raw knockback and `AMMO_PER_KILL` on `Config`. Build covers from `COVERS` with explicit `is_column`, `hp`, and `_max_hp`. Add the bus and emit after the existing writes, with `victim`, `source`, `reason`, and the killing-blow order above. Add the pool after the wave node, pass the reference, insert enemies in front of it, and replace bullet `queue_free` with `release`. `launch` resets pierce state, velocity, visibility, the tracer, and RID exceptions. Leave `hud.gd` on `reload_current_scene`.
2. A later stage appends a catalog row, and a script only when the behavior is not runner, shooter, or column/box. It connects a real effect to an existing signal. A second pool node waits until particles, casings, or decals exist.

## Risks of Simplicity

Each enemy script keeps its own `_die`. The two copies are the same four steps. A shared shell that also called `_die` would grant ammo twice. The empty `EVENTS` array is unread in this stage. It is the slot a later row occupies, in the file that already exists. `acquire` returning null drops that one shot so the hit already on the stack can finish. At cap 32 and high water 25, with no stage-7 subscriber, the three waves do not take that branch.

## What We're NOT Building (YAGNI)

- An autoload bus, pool, or config.
- `enemy.gd`, a behavior folder, or any new enemy script.
- `scripts/content/catalog.gd`, a `Resource` database, `class_name` on the three new scripts.
- A fifth signal, an effect stub, a subscriber in `main.tscn`, `CONNECT_DEFERRED`, or a HUD connection to `reserve_changed`.
- A `bullet_pool` group, a second pool, pooling of enemies, covers, particles, casings, or decals.
- A bool return on `take_damage`, a `kind` field on the player or the cover, and a designed schema inside `EVENTS`.
- Juice, new enemies, barrels, shotgun, spread, six waves, or shop variety.

## Summary

The row is the value the tick uses, in `scripts/catalog.gd`, read by the scripts that already exist. The hit signal carries the victim id and the attacker as two arguments, so a later effect does not guess which role one field plays. The pool follows the wave manager, enemies sit in front of it, and `acquire` will not hand back the bullet whose hit is on the stack. «Заново» still throws the scene away. No autoload. No new enemy shell.

## Requirements Coverage

### Major requirements

1. **Types live as data, and current runner, shooter, column, and box move onto it without a combat change.** Fulfilled by `scripts/catalog.gd` and by the ticks reading the fields set from those rows. Current rows hold the existing `Config` constants. The shooter row has no `hunt_speed`. Cover shape is `is_column`, set before `add_child`. `EVENTS` is the empty slot for a later event row.
2. **A new enemy or cover is one data record, plus one behavior script only when the behavior is new. Do not copy `enemy_runner.gd`.** Fulfilled because the tick reads the row. Same behavior reuses `enemy_runner.gd`, `enemy_shooter.gd`, or `cover.gd`. `kind` comes from the row id. There is no `enemy.gd` shell.
3. **A signal bus for kills, hits, cover destruction, and reserve changes. Gameplay does not call effect code. Effects do not call weapon or wave logic.** Fulfilled by the four signals on a scene-owned bus in group `bus`. `entity_hit` carries `victim` and `source`. `reserve_changed` carries `reason`, including `&"reload_hold"`. Emit is after the gameplay write. No effect script exists in this stage. The HUD stays on `_popup`.
4. **Bullet pools now, a reusable limit API, limits in `config.gd`, oldest recycled first when full.** Fulfilled by `scripts/pool.gd`, `setup` / `acquire` / `release`, `_idle` then `_live`, and live index 0 when `_live.size()` is at `Config.BULLET_POOL_LIMIT`. If that body is `_resolving`, `acquire` returns null. Another pool later is another node, another factory, another constant, and another stored reference.
5. **«Заново» still uses `reload_current_scene` and resets HP, ammo, upgrades, covers, and waves.** Fulfilled by leaving `hud.gd` as it is and keeping bus, pool, and run state on scene nodes. No autoload. Exit does not reparent the pool out of the scene.
6. **Every existing combat number stays in `config.gd`. Weapon states, AP versus raw, and interrupt refund-then-spend stay.** Fulfilled by row values that point at those constants, and by not editing the state machine except to take a pooled body and emit `reserve_changed` after the same reserve writes. A missing pool does not spend ammo. The interrupt floater stays `-1`.
7. **Godot 4.8, GDScript, explicit static types, one scene, arena built in code, stage 7 only, preload `Config`.** Fulfilled by the file list. Exception clear uses the RID API because the node API does not accept the array the getter returns. No C#, no new assets, no sound, no scene besides `main.tscn`.
8. **Pause, shop flag, AP hit-list, raw knockback, cover restore, and reload tension must not regress.** Fulfilled by inherited process mode, the existing `shopping` gates, clearing `_hit_ids`, velocity, and RID exceptions inside `launch`, freeing the old tracer before the body is shown, leaving `apply_raw_hit` on `Config.RAW_*`, leaving shooter move speed off hunt speed, and leaving `_restore_covers` on group `covers`. The pool is after the wave node and enemies are inserted in front of it, so a shot spawned this frame still moves this frame, and that move is after the wave tick.

All major requirements above are met inside the stage 7 constraints.

### Assumptions

- "Future event types live as data" means an empty `EVENTS` array in `scripts/catalog.gd`. Designing the later events would leave the stage.
- The victim id is a `StringName`: the enemy row id, `&"player"`, or `&"cover"`. It is not a node path. `entity_hit` is the hit signal name. Group `bus` is the bus lookup. `&"reload_hold"` is the hold reason.
- Player bullets and enemy bullets share one pool of 32. In-flight high water is 25. Shots beyond 32 in a run are idle reuse.
- "Oldest" means least recently acquired among `_live`, not the lowest node id and not a parked body. The body whose `_physics_process` is on the stack is not a legal victim.
- `add_reserve` is only the kill grant, and `spend_reserve` is only the shop, so the reason can be fixed at those functions.
- Direct HUD popups and `enemy_died` stay, because they are current gameplay, not stage 8 effects.
- A new cover that is still a column or a box reuses `cover.gd`. Any other behavior is a new script on the row.
- Two `_die` functions, one per existing enemy script, are one death per body. A shared shell is not required for a later row to reuse a script.
- Group `bus` is enough for one bus. The bullet pool is a reference because the limit API is meant to be constructed more than once.
