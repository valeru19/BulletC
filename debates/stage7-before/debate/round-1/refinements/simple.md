## Simplified Design

Three new scripts. No new scene. No autoload. No `class_name` on the new scripts. No `Resource`. No effect node. Every new script preloads `res://scripts/config.gd`. Combat numbers stay the constants they already are. The only new constant is `Config.BULLET_POOL_LIMIT: int = 32`.

The catalog row is what the tick reads. The bus announces writes that already happened. The pool limits in-flight bullets. Hits, reserve, popups, wave counts, knockback, pause, the shop flag, and «Заново» stay on the functions that own them now.

### Files

New:

- `scripts/catalog.gd` — const dictionaries and arrays. Preloaded by `main.gd` and `wave_manager.gd`.
- `scripts/event_bus.gd` — one `Node` of signals. No process function. No stored run state.
- `scripts/pool.gd` — one bullet pool. `setup`, `acquire`, `release`.

Wiring, not new systems: `config.gd` (the one limit), `main.gd`, `wave_manager.gd`, `enemy_runner.gd`, `enemy_shooter.gd`, `cover.gd`, `bullet.gd`, `weapon.gd`.

Untouched: `player.gd`, `shop.gd`, `hud.gd`. Restart stays `get_tree().reload_current_scene()` in `hud.gd`.

### `scripts/catalog.gd`

Extends `Object`. Const only. Values are `Config` constants, not copied literals.

`ENEMIES`, keyed by `StringName`. The spawner copies these fields onto the body before `add_child`. The tick reads the fields. It does not read `Config.RUNNER_*` or `Config.SHOOTER_*` for them.

- `&"runner"` → `enemy_runner.gd`. Fields: `kind`, `hp`, `speed`, `hunt_speed`, `color`, `melee_damage`, `melee_range`, `melee_cooldown`. Values: the id, `Config.RUNNER_HP`, `Config.RUNNER_SPEED`, `Config.RELOAD_HUNT_SPEED`, `Config.RUNNER_COLOR`, `Config.RUNNER_MELEE_DAMAGE`, `Config.RUNNER_MELEE_RANGE`, `Config.RUNNER_MELEE_COOLDOWN`.
- `&"shooter"` → `enemy_shooter.gd`. Fields: `kind`, `hp`, `speed`, `color`, `fire_range`, `fire_interval`, `hunt_interval`, `damage`, `retarget_interval`. Values: the id, `Config.SHOOTER_HP`, `Config.SHOOTER_SPEED`, `Config.SHOOTER_COLOR`, `Config.SHOOTER_RANGE`, `Config.SHOOTER_FIRE_INTERVAL`, `Config.SHOOTER_HUNT_INTERVAL`, `Config.SHOOTER_DAMAGE`, `Config.SHOOTER_TARGET_INTERVAL`. No `hunt_speed`. Shooter hunt only shortens the fire interval. Move speed stays `speed` or zero.

`kind` is the row id, copied onto the body, and emitted on death. A later row that reuses `enemy_runner.gd` keeps that script and reports its own id. The tick does not branch on `kind`.

`COVERS` is an ordered array of two records, both `cover.gd`:

- `&"column"`, `is_column = true`, positions = `Config.COVER_COLUMN_POSITIONS`, `hp` = `Config.COVER_HP`.
- `&"box"`, `is_column = false`, positions = `Config.COVER_BOX_POSITIONS`, `hp` = `Config.COVER_HP`.

The key is `is_column`, the property `cover.gd` already branches on. There is no generic key loop.

`WAVES` is an ordered array of three waves. Each wave is an ordered array of `{id, count}`: runners, then shooters, counts from `Config.WAVE_1_RUNNERS`, `WAVE_2_RUNNERS`, `WAVE_2_SHOOTERS`, `WAVE_3_RUNNERS`, `WAVE_3_SHOOTERS`. An array, so order cannot shuffle. That is 6 runners; then 6 runners and 2 shooters; then 8 runners and 4 shooters.

`EVENTS` is an empty `Array[Dictionary]`. Stage 7 does not read it, does not iterate it, and does not add a fifth signal. A later event type appends one dictionary here and publishes through the four signals below. This stage does not define that dictionary's other keys and does not add a handler script.

Shared rules stay `Config` reads inside the behavior scripts: layers, masks, radii, heights, `RAW_KNOCKBACK`, `RAW_KNOCK_DECAY`, `RAW_STAGGER_TIME`, `AMMO_PER_KILL`, `ENEMY_BULLET_SPEED`, `COVER_BULLET_DAMAGE`, hide-line tolerances, hunt and stagger paint. Those are not type rows.

### What the ticks actually read

Declared on `enemy_runner.gd`: `kind`, `hp`, `speed`, `hunt_speed`, `color`, `melee_damage`, `melee_range`, `melee_cooldown`. The spawner sets them before `add_child`. `_ready` does not write `Config.RUNNER_HP` or `Config.RUNNER_COLOR` over them. `_build_body(color)` still runs; it is the collision shape. The tick uses `hunt_speed` while `is_reloading` is true and `speed` otherwise, melees for `melee_damage` inside `melee_range`, and waits `melee_cooldown`. With the runner row those are 5.5, 3.5, 25, 1.3, and 1.0. `apply_raw_hit` still uses `Config.RAW_KNOCKBACK`, `Config.RAW_KNOCK_DECAY`, and `Config.RAW_STAGGER_TIME`.

Declared on `enemy_shooter.gd`: `kind`, `hp`, `speed`, `color`, `fire_range`, `fire_interval`, `hunt_interval`, `damage`, `retarget_interval`. Same rule: set before `add_child`, and `_ready` does not overwrite `hp` or `color`. `_ready` still sets `_fire_wait = fire_interval`. That assignment stays, retargeted off `Config.SHOOTER_FIRE_INTERVAL`, so the first shot is not on the spawn frame. The row's `fire_interval` is 1.5, which is what `_ready` uses today. In range, velocity is zero and the interval is `hunt_interval` (0.75) while the player reloads, otherwise `fire_interval`. Out of range, velocity uses `speed` (`SHOOTER_SPEED`). It never uses hunt speed. `_shoot` passes the row's `damage` into `launch` and still passes `Config.ENEMY_BULLET_SPEED`. Retarget stays `retarget_interval` (0.5). `_build_body` stays.

`wave_manager._compose` expands `WAVES[wave - 1]`. Past the last row, it uses the last row, which is what `index >= 3` does today. The queue stores those ids. `_spawn` looks up `ENEMIES` and assigns the fields above by name, then `set_script`, then inserts the body, then increments `_alive`. An unknown id spawns nothing and does not increment `_alive`. The queued ids are only `runner` and `shooter`.

### Covers

`main._build_covers` walks `COVERS` and each position array. For each spot it sets `is_column`, `hp`, and `_max_hp` from that row, then `add_child`. `cover._ready` branches on `is_column` for the cylinder or the box, as now. If `_max_hp` is already greater than 0, `_ready` keeps `hp` and `_max_hp`. If it is still 0, `_ready` sets both from `Config.COVER_HP` so `_refresh` cannot freeze on a half-built body. Catalog spawn always sets both, so the eight covers take the row value, which is `Config.COVER_HP`. `restore` is unchanged: `Config.COVER_HP + cover_bonus` through group `covers`. A cover at 0 HP is `queue_free`d, leaves the group, and is not restored. Covers are not pooled. `restore` emits nothing.

### `scripts/event_bus.gd`

`main.gd` creates it in `_ready` before covers, names it `EventBus`, adds it as a child, and puts it in group `bus`. `PROCESS_MODE_INHERIT`. No `_process`. No autoload.

Signals, typed, emitted with `emit()` and no `CONNECT_DEFERRED`:

- `enemy_killed(kind: StringName, position: Vector3)`
- `entity_hit(source: StringName, position: Vector3, damage: int)`
- `cover_destroyed(position: Vector3)`
- `reserve_changed(delta: int, reserve_after: int, reason: StringName)`

`source` is always the attacker: `&"player_bullet"`, `&"enemy_bullet"`, or `&"runner_melee"`. Cover hits use `&"enemy_bullet"`, not the victim.

`reason` is one of `&"kill"`, `&"shop"`, `&"hold"`, `&"interrupt"`. A subscriber tells those writes apart without calling the weapon.

Stage 7 connects nothing inside `scenes/main.tscn`. A headless check may connect from outside the scene with the default connect flags. It is not a node `main.gd` creates, and it does not use `CONNECT_DEFERRED`.

Lookup stays `get_first_node_in_group(&"bus")`, same as `weapon` and `waves`. One bus, so the group cannot grab the wrong node. A missing bus skips the emit. The gameplay call already happened.

Emit is always after the mutation.

Killing blow, locked to the order the calls already have. `take_damage` calls `_die` before `_damage_once` emits:

1. `add_reserve(Config.AMMO_PER_KILL)` — popup `+2`, then `reserve_changed` with delta `+2`, reason `&"kill"`.
2. `waves.enemy_died()`.
3. `enemy_killed` with the body's `kind` and position.
4. `queue_free`.
5. Back in the bullet: `hp` is 0, so `apply_raw_hit` is not called.
6. `entity_hit` from the bullet that is still inside `_damage_once`.

A non-killing raw hit still calls `apply_raw_hit` after `take_damage` and before `entity_hit`. An AP hit does not knock. A repeated id in `_hit_ids` returns before damage and before the emit.

Other emit sites:

- Runner melee: after `player.take_damage`, `entity_hit` with `&"runner_melee"`, the player's position, and `melee_damage`.
- Enemy bullet on a cover: the cover branch in `_resolve_hit`, which does not go through `_damage_once`. After `take_damage(Config.COVER_BULLET_DAMAGE)`, the bullet emits `entity_hit` with `&"enemy_bullet"`, the cover's position, and that damage. `cover.take_damage` does not emit `entity_hit`. It does not learn an attacker argument. If `hp` hits 0 it emits `cover_destroyed`, then the existing `queue_free`, and the bullet emits `entity_hit` after that returns. A non-lethal cover hit emits only `entity_hit`.
- `add_reserve`: reason `&"kill"`. The only caller is `_die`.
- `spend_reserve`: on success, reason `&"shop"`, delta `-amount`, after the popup. A failed spend emits nothing. Shop buys are the only caller.
- `_try_start_reload`: after `reserve -= _pending`, reason `&"hold"`, delta `-_pending`. No popup, as today.
- `_interrupt_with_raw`: refund `_pending`, then spend 1, then one `reserve_changed`. Delta is that net (`pending - 1`), which is positive when the magazine was empty enough for `pending > 1`. Reason `&"interrupt"`. `_popup(-1)` stays the direct HUD call and is not the signal delta. Reserve 0 still returns before the spawn and before the emit, and the state stays `RELOADING`.

`_finish_reload` does not change reserve and emits nothing. `_popup` is not moved onto the bus. `enemy_died` is not moved onto the bus.

### `scripts/pool.gd`

One `Node`. `main.gd` creates it immediately after `_build_waves()` and before the HUD and the shop. Name `BulletPool`. No group. No `_process` and no `_physics_process`. `PROCESS_MODE_INHERIT`. `setup(limit, factory)` stores `Config.BULLET_POOL_LIMIT` and a callable that builds a `CharacterBody3D`, attaches `bullet.gd`, parents it to the pool, and returns it.

The pool is not looked up with `get_first_node_in_group`. A later casing pool must not be able to answer a bullet request. `main.gd` already has the node. After the pool exists it passes that reference into the weapon (`player` is built earlier, so this is one call on the existing `Weapon` node) and into the wave manager. `_spawn` copies it onto the shooter before `add_child`. `player.gd` is not edited.

A null pool makes `weapon._spawn_bullet` return false before `mag -= 1` and before any reserve write. The state machine stays put. The built scene has the pool, so one AP shot still moves the mag from 6 to 5. A shooter with a null pool returns without calling `launch`, the same early return it already has when the scene is missing. The fire wait was already set.

Bullets are children of the pool, so they process after the wave node. The last kill still decrements `_alive` after the wave tick, and the shop or the victory still opens on the next physics frame.

Spawned enemies are inserted at the pool's index, immediately before the pool. They tick after the wave node and before bullets. The weapon is earlier still, under the player. A shot launched from the weapon or a shooter therefore lands in a part of the tree that has not processed yet this frame. `launch` sets the muzzle, then that bullet gets one `_physics_process`. It is not stepped twice, and a reused shot is not delayed to the next frame.

The pool owns two arrays. `_live` is acquire order. `_idle` is bodies `release` has removed from `_live`. Live count is `_live.size()`. There is no second `in_use` flag that can disagree with the array.

`acquire`, then the caller `launch` before either function returns:

1. If `_idle` is not empty, take one. Do not construct. Do not grow the live count except by moving that body back.
2. Else if `_live.size()` is under the limit, call the factory once.
3. Else the pool is full: take `_live` index 0, the least recently acquired live body. Do not park it.

Then append it, so it is the newest, turn `set_physics_process(true)`, and return it. `launch` resets the shot.

`release` replaces every `queue_free` on the bullet (lifetime, raw hit, player hit, cover hit, failed bounce, degenerate bounce). It removes the body from `_live` immediately and appends it to `_idle`. It then `call_deferred` a park. The park returns immediately if the body is in `_live` again. Otherwise it sets `set_physics_process(false)`, `visible = false`, `collision_layer = 0`, `collision_mask = 0`, and moves it to `Vector3(0, -100, 0)`. Deferred park matches today's deferred `queue_free`: the body stays in the physics space until the flush. A same-frame reuse is already back in `_live`, so the park cannot hide it.

`launch` always runs before the bullet's next physics step and always clears the previous life:

- `_age = 0`, `_ricochets = 0`, `_hit_ids.clear()`.
- Collision exceptions cleared by RID. `get_collision_exceptions` returns `Array[RID]`. `remove_collision_exception_with` takes a `CollisionObject3D`, so that pair is not the clear. `launch` reads `PhysicsServer3D.body_get_collision_exceptions` on the bullet's RID and removes each RID with `PhysicsServer3D.body_remove_collision_exception`. That still clears an exception whose node was already `queue_free`d. `_hit_ids.clear()` does not do this by itself.
- `visible = true`. Park is the only place that sets `visible = false`. Layer and mask stay on `launch`, as they are today.
- Then the existing direction, position, damage, speed, color, and AP tracer.

The tracer is not pooled. If one exists, `queue_free` it, then build one only for an AP shot. It can linger one frame. It has no collision.

Idle reuse is the path the three waves actually run. High water is the upgraded magazine `MAG_SIZE + MAG_BONUS` (8), plus the one interrupt raw shot, plus `WAVE_3_SHOOTERS` (4) times `BULLET_LIFETIME / SHOOTER_HUNT_INTERVAL` (4), which is 16. That is 25 bodies in flight. A run fires more than 32 times; those extra shots are idle bodies, not a reason to raise the cap. 32 stays above 25, so current waves do not take live index 0. The recycle branch is still required to be the one above, because a later edit that lowers the cap must stop the oldest in-flight shot and start the new one at the muzzle on the launch frame, with an empty hit list and an empty exception list, and the new shot must be visible.

Bullets stay `PROCESS_MODE_INHERIT`. Pause already stops their `_physics_process`. The pool has no process function, so a paused tree cannot spawn from it. The weapon already returns when the shop is open or the run has ended. The spawner already returns when `shopping` is true. Enemies still do not check the shop, so runners still melee and shooters still fire while `shopping` is true. The pool does not grow a second gate.

### Reload

`hud.gd` `_on_restart` stays `get_tree().reload_current_scene()`. That replaces `current_scene`. The bus, the pool, its bullets, the weapon, the wave node, and the covers are children of that scene, so they die with it. `main._ready` sets `paused = false` and builds a new run from `Config`: HP, mag `MAG_SIZE`, reserve `START_RESERVE`, reload level 0, mag level 0, cover bonus 0, wave 1, `shopping` false. Catalog rows are const. No autoload is added.

### What stays direct

- `take_damage` and `apply_raw_hit`.
- `add_reserve`, `spend_reserve`, and `enemy_died`.
- HUD popups, including interrupt `-1` while the signal carries the net.
- Weapon states `READY` / `RELOADING` / `COOLDOWN`, AP versus raw, interrupt refund-then-spend, empty reserve cannot interrupt.
- Pause on the HUD (`PROCESS_MODE_ALWAYS`) and `get_tree().paused`. The bus, the pool, and bullets inherit.
- The `shopping` flag. Unpause during an open shop leaves it true: enemies move, the weapon and the spawner do not.
- Cover `restore` between waves, and a freed cover absent from group `covers`.

## Reductions Made

- Dropped `EVENT_IDS`. It repeated the four signal names and gave a later event nothing to fill. `EVENTS` is an empty array. No fifth signal, no handler, no subscriber in the scene.
- Dropped `hunt_speed` on the shooter row. Reading it would speed shooters up during reload and change the tension test.
- Dropped the generic `set()` loop. `Object.set` on a missing property stores nothing, and the old keys did not match the scripts. The spawner assigns the declared fields by name. Covers get three explicit writes: `is_column`, `hp`, `_max_hp`.
- Dropped `&"cover"` as an `entity_hit` source. One meaning: attacker. The cover branch emits `&"enemy_bullet"`. `cover.take_damage` only emits `cover_destroyed`. No new argument on `take_damage`.
- Dropped group `bullet_pool`. One stored reference, passed by `main.gd`. A second pool cannot answer a bullet acquire.
- Dropped the separate `in_use` flag. `_live` is the only in-use mark. `release` removes the body before the deferred park. The park hides a body that is still out of `_live`.
- Dropped "create the pool before covers, the player, and waves." That processed bullets before the wave tick and opened the shop on the kill frame. The pool now follows the wave node.
- Dropped "delete the `_ready` lines that overwrite the row" as a blanket. Shooter `_fire_wait = fire_interval` stays. Deleting it would fire on the spawn frame. Only the `Config` overwrites of `hp` and `color` go away, and only because the fields exist.
- Dropped clearing exceptions through `remove_collision_exception_with`. The getter's RID array does not type-check against that method. The clear is `PhysicsServer3D` by RID, inside `launch`.
- No enemy base class, no effect stub, no `Resource`, no autoload, no second pool, no `class_name` on the three new scripts.

## Critique Responses

Accepted from Extensible Architecture:

- The tick reads the row. Requirement 2 was unmet while the tick still read `Config.RUNNER_*` and `Config.SHOOTER_*`.
- Shooter row has no `hunt_speed`.
- `EVENTS` replaces `EVENT_IDS`. Empty. Later content appends a record and uses the four signals.
- `reserve_changed` carries `reason`. Hold, interrupt net, shop spend, and kill grant are distinct. Popup `-1` on interrupt stays direct.
- Killing-blow order is locked: reserve, `enemy_died`, `enemy_killed`, `queue_free`, then `entity_hit`.
- `entity_hit` source is the attacker on every emit, including cover.
- `release` leaves the live array immediately. Oldest is live index 0. Idle reuse does not construct.
- The pool is created after the wave manager, and bullets are its children, so the shop does not open on the kill frame.
- High water is 8 + 1 + 16 = 25. The limit stays 32.

Accepted from Edge-Case Critic:

- Field names match the scripts. Runner speed, hunt speed, melee damage, range, and cooldown are real fields. Shooter speed, fire range, both intervals, damage, retarget, and the initial `_fire_wait` are real fields. `_build_body` stays.
- Cover spawn sets `is_column`, `hp`, and `_max_hp` before the mesh branch. `restore` stays on `Config.COVER_HP + cover_bonus`.
- `launch` or the acquire that calls it sets `visible = true` before the next physics step. Layer and mask stay on `launch`.
- Exceptions clear by RID, including after the old target is gone.
- A null pool does not spend a round.
- The behavior locks at the end of this file are the acceptance checks. They are current rules, not a new mode.

Rejected:

- Pool before the player so a relaunch "cannot get a second physics step." Today's bullet is added at the end of the scene and does step on the spawn frame. Putting the pool first also runs bullet physics before the wave tick. Both are behavior changes. Enemies sit just before the pool, and the pool sits just after the wave node, so a launched bullet is still ahead of the tree walk: one step, muzzle already set, shop still next frame.
- A reason parameter on `add_reserve` and `spend_reserve`. Each write site has one reason today. Hardcoding `&"kill"`, `&"shop"`, `&"hold"`, and `&"interrupt"` at those four sites is enough. A later non-kill grant can add a parameter then.
- A designed schema inside `EVENTS`. The phase rules forbid designing the later events. The empty array is the slot.
- A bus reference on every node. There is one bus. The existing group lookup is the same pattern as `weapon` and `waves`. The pool is the case that needed a direct reference, because a second pool is the stated next use.
- An `in_use` flag beside the live array. That pair is what the critique showed can disagree. One array is the smaller fix.
- A shipped test spy, a subscriber stub, or `CONNECT_DEFERRED`.
- A shared enemy base class. Two `_die` sequences are three lines each. A third behavior script repeats them. A base class is not required for the acceptance test.
- Moving popups, `enemy_died`, or damage onto the bus.
- Pooling enemies, covers, particles, casings, or decals in this stage.

### Remaining Justifications

- Four signals, not three and not five. The question names kills, hits, cover destruction, and reserve changes.
- `reason` on the reserve signal. Without it, a subscriber cannot tell a silent hold, a positive interrupt net, and a shop spend apart, and the rule bars that subscriber from calling the weapon.
- `_live` and `_idle`. Without the removal on `release`, "oldest" recycles a bullet that is still in flight once 32 bodies have been constructed. A run constructs those 32 during the three waves if idle reuse does not exist. The cap of 32 is only safe after idle reuse works.
- The RID clear and `visible = true`. Without them, the first reused shot is invisible and a reused AP shot still skips targets. Both show up in wave 1, on the idle path, not only when the cap is forced.
- Direct gameplay calls. Moving them onto the bus would reorder the shop, the popup, and `enemy_died`. The bus only announces.

## Stepwise Plan

1. Add `BULLET_POOL_LIMIT` and `catalog.gd` with the two enemy rows, two cover rows, three waves, and an empty `EVENTS`.
2. Point the runner and shooter ticks at the new fields. Set those fields before `add_child`. Keep `_fire_wait = fire_interval`. Keep `_build_body`. Keep raw knockback and `AMMO_PER_KILL` on `Config`.
3. Build covers from `COVERS` with explicit `is_column`, `hp`, and `_max_hp`. Leave `restore` alone.
4. Add the bus. Emit after the existing writes, with `reason` and the killing-blow order above. Connect nothing in the scene.
5. Add the pool after the wave node. Pass the reference. Idle list, live list, `release` instead of bullet `queue_free`, `launch` resets pierce state, visibility, and RID exceptions.
6. Leave `hud.gd` on `reload_current_scene`. Do not add an autoload.

A later stage adds a catalog row, and a script only when the behavior is not runner, shooter, or column/box. It connects a real effect to an existing signal. A second `pool.gd` node, with its own reference and its own `Config` limit, waits until particles, casings, or decals exist.

## Expected Outcome

An implementer can follow this file without choosing between the wiring section and the requirements section. The row is the value the tick uses, so a new enemy or cover with an existing behavior is one record and does not copy `enemy_runner.gd`. The bus cannot delay a hit, because nothing in the scene subscribes and `emit` is synchronous. The pool cannot open the shop on the kill frame, because bullets still process after the wave node. A reused bullet is visible and can hit a target it pierced in a previous life. «Заново» still throws the scene away.

The extra lines versus the first proposal are the ones that make those sentences true. They are not a second architecture.

## Behavior that must stay

- After spawn, a runner uses the row speed, melees for 25 at range 1.3 every 1.0 s, and uses hunt speed 5.5 only while `is_reloading` is true. A shooter does not fire before 1.5 s, fires every 0.75 s during that reload, and its move speed stays `SHOOTER_SPEED` or zero.
- Four cylinders at `COVER_COLUMN_POSITIONS`, four boxes at `COVER_BOX_POSITIONS`, each at HP 3. A hit recolors and scales. Cover bonus restores survivors to `COVER_HP + COVER_BONUS_HP`. A cover at 0 HP is absent from group `covers` on the next wave. «Заново» builds all eight again, with wave 1, `START_RESERVE`, `MAG_SIZE`, reload level 0, `shopping` false, and `paused` false.
- More than 32 shots across a run leave only the in-flight set active. A reused bullet is visible, on the layer `launch` set, with an empty `_hit_ids` and an empty exception list. Forcing 32 live bullets and firing once stops the oldest and starts the new one at the muzzle. On the launch frame the position is the muzzle.
- Pause for several frames: bullet and enemy positions stay put, and `acquire` is not called. The HUD can unpause. Unpause during an open shop leaves `shopping` true.
- One kill adds 2 reserve, decrements the alive count by 1, and emits `enemy_killed` before `entity_hit` in the same synchronous chain. Reload start adds no popup. Interrupt shows `-1` even when `_pending` was greater than 1, and the signal delta is the net, with reason `&"interrupt"`. Reserve 0 stays in `RELOADING` and spawns nothing. A raw hit on a living enemy knocks back and staggers 0.65 s. A killing raw hit does not call `apply_raw_hit`. An AP hit does not knock. A second pierce of the same target in one shot deals no second damage and emits nothing.

## Requirements Coverage

### Major requirements

1. **Types live as data, and current runner, shooter, column, and box move onto it without a combat change.** Fulfilled by `catalog.gd` and by the ticks reading the fields set from those rows. Current rows hold the existing `Config` constants, including shooter move speed with no hunt speed. Cover shape is `is_column` set before `_ready`.
2. **A new enemy or cover is one data record, plus one behavior script only when the behavior is new. Do not copy `enemy_runner.gd`.** Fulfilled because the tick no longer ignores the row. Same behavior reuses `enemy_runner.gd`, `enemy_shooter.gd`, or `cover.gd`. `kind` comes from the row id.
3. **A signal bus for kills, hits, cover destruction, and reserve changes. Gameplay does not call effect code. Effects do not call weapon or wave logic.** Fulfilled by the four signals. `reason` lets a later effect tell reserve writes apart without calling the weapon. `source` is always the attacker. Emit is after the gameplay write. No effect script exists in this stage.
4. **Bullet pools now, a reusable limit API, limits in `config.gd`, oldest recycled first when full.** Fulfilled by `setup` / `acquire` / `release`, `_idle` then `_live`, and live index 0 when `_live.size()` is at `Config.BULLET_POOL_LIMIT`. Another pool later is another node, another factory, another constant, and another stored reference.
5. **«Заново» still uses `reload_current_scene` and resets HP, ammo, upgrades, covers, and waves.** Fulfilled by leaving `hud.gd` as it is and keeping bus, pool, and run state on scene nodes. No autoload.
6. **Every existing combat number stays in `config.gd`. Weapon states, AP versus raw, and interrupt refund-then-spend stay.** Fulfilled by row values that point at those constants, and by not editing the state machine except to take a pooled body and emit `reserve_changed` after the same reserve writes. A missing pool does not spend ammo.
7. **Godot 4.8, GDScript, explicit static types, one scene, arena built in code, stage 7 only, preload `Config`.** Fulfilled by the file list. Exception clear uses the RID API because the node API does not accept the array the getter returns. No C#, no new assets, no sound, no scene besides `main.tscn`.
8. **Pause, shop flag, AP hit-list, raw knockback, and cover restore must not regress, and reload tension must not drop.** Fulfilled by inherited process mode, the existing `shopping` gates, clearing `_hit_ids` and RID exceptions inside `launch`, leaving `apply_raw_hit` on `Config.RAW_*`, leaving shooter move speed off hunt speed, and leaving `_restore_covers` on group `covers`. The pool is after the wave node, so damage and the shop wait keep today's frame. Bullets still step once on the launch frame.

All major requirements above are met inside the stage 7 constraints.

### Assumptions

- "Future event types live as data" means an empty `EVENTS` array, not handler rows and not a copy of the signal names. Designing the later events would leave the stage.
- Player bullets and enemy bullets share one pool of 32. In-flight high water is 25. Shots beyond 32 in a run are idle reuse.
- "Oldest" means least recently acquired among `_live`, not the lowest node id and not a parked body.
- `add_reserve` is only the kill grant, and `spend_reserve` is only the shop, so the reason can be fixed at those functions.
- Direct HUD popups and `enemy_died` stay, because they are current gameplay, not stage 8 effects.
- A new cover that is still a column or a box reuses `cover.gd`. Any other behavior is a new script on the row.
- Group `bus` is enough for one bus. The bullet pool is a reference because the limit API is meant to be constructed more than once.
