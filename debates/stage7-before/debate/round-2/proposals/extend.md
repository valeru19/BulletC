## Overview

Stage 7 keeps one scene, `scenes/main.tscn`, and `scripts/main.gd` still builds the arena in code. Combat numbers stay in `scripts/config.gd`. The only new constant is `Config.BULLET_POOL_LIMIT: int = 32`. Three new scripts are added: `scripts/catalog.gd`, `scripts/event_bus.gd`, and `scripts/pool.gd`. Each preloads `res://scripts/config.gd`. None has `class_name`, an autoload, a `static var`, or `PROCESS_MODE_ALWAYS`. `enemy_runner.gd` and `enemy_shooter.gd` stay. They are the behavior scripts the catalog points at. `hud.gd` still clears `paused` and calls `reload_current_scene` on «Заново».

The bus announces committed facts. It does not apply damage, grant ammo, or advance waves. The pool limits in-flight bullets and is the same script a later particle, casing, or decal pool instances again, with its own stored reference and its own `Config` limit. Enemy and cover variety live in one const catalog. A later enemy that moves like a runner is one new row pointing at `enemy_runner.gd`. A later enemy whose tick is new is that row plus one new script. Nothing copies `enemy_runner.gd`, and nothing introduces a shared shell.

### Choices that close the round-1 verdict

**Catalog path.** `scripts/catalog.gd`. Const dictionaries and arrays: `ENEMIES`, `COVERS`, `WAVES`, and `EVENTS`. `EVENTS` is an empty `Array[Dictionary]`. Stage 7 does not read it, iterate it, or name its keys. The stage that adds events appends one dictionary in this array. No `scripts/content/` directory.

**Hit signal fields.** One hit signal, `entity_hit(victim: StringName, cause: StringName, position: Vector3, damage: int)`. `victim` and `cause` are different arguments. `victim` is `&"runner"`, `&"shooter"`, `&"player"`, or `&"cover"`. `cause` is `&"player_bullet"`, `&"enemy_bullet"`, or `&"runner_melee"`. Cover destruction is `cover_destroyed(position: Vector3)`. Reserve is `reserve_changed(delta: int, reserve_after: int, reason: StringName)` with `reason` one of `&"kill"`, `&"shop"`, `&"reload_hold"`, `&"interrupt"`. The bus node is group `bus`.

**Pool place in the tree.** One child named `BulletPool`, script `scripts/pool.gd`, created in `_ready` immediately after the wave node and before the HUD and the shop. Bullets are children of that pool. Each spawned enemy is inserted at the pool's index, so the enemy sits directly before the pool. Weapon shots and shooter shots are parented onto the pool, which is still ahead of the physics iterator, so the new bullet steps once this frame, and that step is after `wave_manager._physics_process`. The shop and the victory stay on the next wave tick. `acquire` returns null when the oldest in-flight body is the body whose `_physics_process` is on the stack. It does not take the next index. `release` on that same body, called through the pool API while the callback is open, changes nothing.

**Lookup of runner, shooter, and cover.** `wave_manager._spawn` reads `ENEMIES[id]`. The runner row's script is `enemy_runner.gd`. The shooter row's script is `enemy_shooter.gd`. Named fields are copied onto declared properties before `add_child`. The tick reads those properties. An unknown id spawns nothing and does not increment `_alive`. Cover rows both use `cover.gd`. Shape is the row's `is_column`, written with `hp` and `_max_hp` before `add_child`. `cover._ready` branches on `is_column`. There is no `enemy.gd` and no `scripts/behaviors/` pair.

## Components

- `scripts/catalog.gd` — extends `Object`. Const only. Preloaded by `main.gd` and `wave_manager.gd`. Preloads `config.gd`, `enemy_runner.gd`, `enemy_shooter.gd`, and `cover.gd`. Values in rows are `Config` constants.
- `scripts/event_bus.gd` — `Node` named `EventBus`, group `bus`, process mode inherit, no `_process` and no `_physics_process`. Four signals. Zero connections in `scenes/main.tscn`.
- `scripts/pool.gd` — `Node` with `setup(limit, factory)`, `acquire() -> Node`, and `release(node)`. Two arrays: `_idle` and `_live`. `_live` is acquire order, oldest at index 0. No group. No process function.
- `scripts/enemy_runner.gd` — keeps the body, stagger, melee, `_die`, and the only `move_and_slide` for a runner. Declares `kind`, `hp`, `speed`, `hunt_speed`, `color`, `melee_damage`, `melee_range`, `melee_cooldown`. The tick reads those. `_ready` does not write `Config.RUNNER_HP` or `Config.RUNNER_COLOR` over them. `_build_body(color)` stays.
- `scripts/enemy_shooter.gd` — same ownership for a shooter. Declares `kind`, `hp`, `speed`, `color`, `fire_range`, `fire_interval`, `hunt_interval`, `damage`, `retarget_interval`, and the pool reference. `_ready` sets `_fire_wait = fire_interval` and does not write `Config.SHOOTER_HP` or `Config.SHOOTER_COLOR`. `_shoot` passes `damage` into `launch` and still passes `Config.ENEMY_BULLET_SPEED`. The script no longer constructs a `CharacterBody3D`.
- `scripts/cover.gd` — same `StaticBody3D`, group `covers`. When `_max_hp` is already greater than 0, `_ready` keeps `hp` and `_max_hp` and still branches on `is_column`. When `_max_hp` is still 0, it fills both from `Config.COVER_HP` so a half-built body cannot freeze `_refresh`. Catalog spawn always sets both first.
- `scripts/bullet.gd` — same launch, pierce, bounce, and raw-knock rules. Each `queue_free` becomes a retire into the pool. `launch` is the only flight reset.
- `scripts/weapon.gd` — state machine untouched. `_spawn_bullet` acquires from the reference `main.gd` stored on the weapon. A null pool or a null acquire returns false before `mag -= 1` and before any reserve write.
- `scripts/wave_manager.gd` — shopping, shop open and close, cover restore, and victory on `wave >= Config.WAVE_COUNT` stay. The queue is `WAVES[wave - 1]` expanded in order. Past the last row, the last row is reused, which is what `index >= 3` does today.
- `scripts/config.gd` — `BULLET_POOL_LIMIT` only. No other number changes.
- `scripts/main.gd` — builds the bus, covers from `COVERS`, the player, the waves, the pool, then passes the pool into the weapon and the wave manager, then the HUD and the shop. `_ready` still sets `paused` to false.

Untouched: `player.gd`, `shop.gd`, `hud.gd`. The weapon reference is one call on the existing weapon node. `player.gd` is not edited.

Files not added: `scripts/enemy.gd`, `scripts/behaviors/runner.gd`, `scripts/behaviors/shooter.gd`, `scripts/object_pool.gd`, `scripts/content/catalog.gd`.

### Catalog rows

`ENEMIES`, keyed by `StringName`. The spawner copies the fields below by name. The tick does not read `Config.RUNNER_*` or `Config.SHOOTER_*` for them, and it does not branch on `kind`.

- `&"runner"` → `enemy_runner.gd`. `kind` is the id. `hp`, `speed`, `hunt_speed`, `color`, `melee_damage`, `melee_range`, `melee_cooldown` are `Config.RUNNER_HP`, `RUNNER_SPEED`, `RELOAD_HUNT_SPEED`, `RUNNER_COLOR`, `RUNNER_MELEE_DAMAGE`, `RUNNER_MELEE_RANGE`, `RUNNER_MELEE_COOLDOWN`.
- `&"shooter"` → `enemy_shooter.gd`. `kind` is the id. `hp`, `speed`, `color`, `fire_range`, `fire_interval`, `hunt_interval`, `damage`, `retarget_interval` are `Config.SHOOTER_HP`, `SHOOTER_SPEED`, `SHOOTER_COLOR`, `SHOOTER_RANGE`, `SHOOTER_FIRE_INTERVAL`, `SHOOTER_HUNT_INTERVAL`, `SHOOTER_DAMAGE`, `SHOOTER_TARGET_INTERVAL`. No `hunt_speed`. Shooter hunt only shortens the fire interval. Move speed stays `speed` or zero.

`COVERS`, an ordered array of two records, both `cover.gd`:

- `&"column"`, `is_column = true`, positions `Config.COVER_COLUMN_POSITIONS`, `hp` `Config.COVER_HP`.
- `&"box"`, `is_column = false`, positions `Config.COVER_BOX_POSITIONS`, `hp` `Config.COVER_HP`.

`WAVES`, an ordered array of three waves. Each wave is an ordered array of `{id, count}`: runners, then shooters. Counts are `WAVE_1_RUNNERS`, then `WAVE_2_RUNNERS` and `WAVE_2_SHOOTERS`, then `WAVE_3_RUNNERS` and `WAVE_3_SHOOTERS`. Spawn interval stays `SPAWN_INTERVAL` on the wave manager.

`EVENTS` is `Array[Dictionary] = []`.

Shared rules stay `Config` reads inside the behavior files: layers, masks, radii, heights, muzzle, `RAW_KNOCKBACK`, `RAW_KNOCK_DECAY`, `RAW_STAGGER_TIME`, `AMMO_PER_KILL`, `ENEMY_BULLET_SPEED`, `COVER_BULLET_DAMAGE`, hide-line tolerances. A later enemy that only changes per-type numbers adds `Config` constants and one `ENEMIES` row pointed at the existing script. A later tick adds one new script on that row. A later column or box layout is one `COVERS` row. A cover body that is neither shape is a different script on that row.

### Signals

Emitted with `emit()` and the default connection flags, after the write they describe. `CONNECT_DEFERRED` is out of contract. Stage 7 connects nothing. A headless spy may connect with flags 0 from outside the shipped scene. It is not a node `main.gd` creates.

Lookup is `get_first_node_in_group(&"bus")`. A missing bus skips the announcement. Damage, ammo, and the alive count have already been applied.

- `enemy_killed(kind: StringName, position: Vector3)` — the body's `kind` and a copy of `global_position`.
- `entity_hit(victim: StringName, cause: StringName, position: Vector3, damage: int)`.
- `cover_destroyed(position: Vector3)` — a copy of the cover `global_position`.
- `reserve_changed(delta: int, reserve_after: int, reason: StringName)`.

Emit `entity_hit` only when `hp` actually fell. The caller reads `hp` before and after `take_damage`. `take_damage` stays void on the enemy, the player, and the cover. A pierce id already in `_hit_ids` returns before damage and emits nothing. A target already at 0 HP does not change `hp`, emits nothing, and still takes the same retire-or-pierce branch `queue_free` takes today: a raw bullet retires, an AP bullet pierces. A player bullet on cover, an AP bounce, and a raw bullet dying on cover are not `entity_hit`.

Call sites:

- Enemy hit, from the bullet, after `take_damage` and after the raw-knockback decision. `victim` is the body's `kind` (`&"runner"` or `&"shooter"`). `cause` is `&"player_bullet"` or `&"enemy_bullet"` from `from_player`. `position` is the collision point. `damage` is the shot's damage.
- Player melee, from `enemy_runner.gd`, after `player.take_damage`, only when player `hp` fell. `victim` is `&"player"`. `cause` is `&"runner_melee"`. `position` is the player's `global_position`. `damage` is the row's `melee_damage`.
- Cover chip, from the bullet's cover branch, after `take_damage(Config.COVER_BULLET_DAMAGE)`, only when cover `hp` fell. `victim` is `&"cover"`. `cause` is `&"enemy_bullet"`. `position` is the collision point. `cover.take_damage` does not emit `entity_hit`.

`cover_destroyed` is emitted from `cover.gd` only when that hit reaches 0, with the position copied, then the existing `queue_free`. On that shot the order is `cover_destroyed`, then `entity_hit`. Chips from 3 to 2 and from 2 to 1 do not emit `cover_destroyed`. `restore` emits nothing and still sets HP to `Config.COVER_HP + cover_bonus` on members of group `covers`. A cover at 0 has left the group and does not return until the next scene.

Killing blow, inside `take_damage` → `_die`, then back in the bullet:

1. `add_reserve(Config.AMMO_PER_KILL)` — popup `+2`, then `reserve_changed` with delta `+2` and reason `&"kill"`.
2. `waves.enemy_died()`.
3. `enemy_killed` with `kind` and the copied position.
4. `queue_free` on the enemy.
5. `hp` is 0, so `apply_raw_hit` is not called.
6. `entity_hit` from the bullet, still inside `_damage_once`.

`_die` lives only in `enemy_runner.gd` and only in `enemy_shooter.gd`, and each is called only from that file's `take_damage`. One death is one `AMMO_PER_KILL` and one `enemy_died`. Listeners see the kill before the hit because that is the current call stack. The shop is not opened from `_die`.

A non-killing raw hit still calls `apply_raw_hit` after `take_damage` and before `entity_hit`. An AP hit does not knock. Knockback stays `Config.RAW_KNOCKBACK`, decay `RAW_KNOCK_DECAY`, stagger `RAW_STAGGER_TIME` (0.65 s).

Reserve sites, after the number is stored:

- `add_reserve` emits `&"kill"` with the positive delta. The death call stays `add_reserve(Config.AMMO_PER_KILL)`. The popup stays inside `add_reserve`.
- `spend_reserve` emits `&"shop"` with the negative delta after a successful spend and the popup. A refused spend emits nothing.
- `_try_start_reload` emits `&"reload_hold"` with delta `-_pending` after `reserve -= _pending`. There is still no HUD popup for that move.
- `_interrupt_with_raw` still requires `reserve > 0` before the spawn, still refunds pending, then spends 1, and still refuses the whole interrupt when spawn fails or reserve is 0. It emits one `&"interrupt"` whose delta is the net (`pending - 1`). `_popup(-1)` stays the direct HUD call. The bus does not drive the popup.

`_finish_reload` does not change reserve and emits nothing. Weapon states stay `READY`, `RELOADING`, and `COOLDOWN`.

### Pool

`main.gd` creates `BulletPool` after `_build_waves()` and before the HUD and the shop. `setup(Config.BULLET_POOL_LIMIT, factory)`. The factory builds a `CharacterBody3D`, attaches `bullet.gd`, parents it to the pool, and parks it: `set_physics_process(false)`, `visible = false`, layer 0, mask 0. The mesh is built once in `_ready`. The weapon and the shooter acquire from the stored reference. Neither constructs a bullet. A missing reference makes the weapon return false with no spend, and makes the shooter return without `launch`. The fire wait on the shooter was already set.

`main.gd` keeps the node and passes it to the weapon and the wave manager. `_spawn` copies it onto the shooter, into a declared property, before `add_child`. A later pool is another `pool.gd` child, another factory, another `Config` constant, and another stored reference. It cannot answer a bullet `acquire`, because bullet callers do not search a group.

Tree order after `_ready`, and after each spawn:

- arena, then `EventBus`
- covers
- player, weapon as its child
- wave manager
- each enemy, inserted with `move_child` to `BulletPool.get_index()`, so the enemy is the sibling immediately before the pool
- `BulletPool`, bullets as its children
- HUD, shop

The bus has no physics callback, so its index does not move hits. The pool has none either. Bullets process with the pool, after the wave manager and after the enemies. A shot launched from the weapon or from a shooter is parented under the pool, which the iterator has not reached, so `launch` sets the muzzle and that bullet gets one `_physics_process` this frame. It is not stepped twice. The wave tick has already run, so `enemy_died` on this hit only decrements `_alive`. The shop and the victory open on a later wave tick, when the queue is empty and `_alive == 0`. `start_next_wave` still restores covers before it clears `shopping`.

`acquire`, then the caller `launch` before either function returns to the engine:

1. If `_idle` is not empty, take one. Do not construct.
2. Else if `_live.size()` is under the limit, call the factory once.
3. Else the candidate is `_live` index 0. If that node reports `pool_in_callback()`, return null. Do not take index 1. Do not park index 0.
4. Otherwise append the node so it is the newest, `set_physics_process(true)`, and return it.

`bullet.gd` sets `_in_callback` true for the whole `_physics_process`, including the lifetime retire and `_resolve_hit`, and clears it before the function returns. `pool_in_callback()` returns that flag. A later pooled node that emits during its own callback implements the same method. `acquire` and `release` are the methods a subscriber can call. Both consult the flag.

`release`:

- If the node reports `pool_in_callback()`, return. Lists stay as they are. A listener that calls `release` on the bullet inside the hit cannot drop that hit.
- If the node is not in `_live`, return. A second `release` is safe.
- Otherwise remove it from `_live` immediately, append it to `_idle`, and `call_deferred` the park. The park returns immediately when the node is back in `_live`. Otherwise it sets physics processing off, hides the body, clears layer and mask, and moves it to `Vector3(0, -100, 0)`.

The bullet's own retire does not call `release` while `_in_callback` is true. It sets a pending flag. After the flag is cleared, at the end of `_physics_process`, it calls `release` once. The step loop has already stopped. The deferred park still waits for idle, so layer and mask drop in the same window as today's `queue_free`, after this body's `move_and_collide` calls are finished. An AP hit that keeps flying does not retire, and a listener `release` during that hit does not retire it either.

`launch` runs before the body can collide or be seen, and it is the only reset:

- `_age = 0`, `_ricochets = 0`, `_hit_ids.clear()`, `velocity = Vector3.ZERO`.
- Collision exceptions cleared by RID. `launch` reads `PhysicsServer3D.body_get_collision_exceptions` on the bullet RID and removes each RID with `PhysicsServer3D.body_remove_collision_exception`. That clears an exception whose node was already `queue_free`d.
- `visible = true`. Any tracer child is removed from the tree and `queue_free`d before the body is shown. A tracer is then built only for an AP shot. A raw shot and an enemy shot have no tracer child on the visible frame.
- Then direction, position, damage, speed, side, layer, and mask, as today.

Idle reuse is the path waves 1–3 run. High water is `MAG_SIZE + MAG_BONUS` (8), plus one interrupt raw, plus `WAVE_3_SHOOTERS` (4) times `BULLET_LIFETIME / SHOOTER_HUNT_INTERVAL` (4), which is 16. The sum is 25. The limit is 32, so a normal run does not take live index 0. The full-pool branch is still index 0, then `launch`, so the new shot's hit list and exception list are empty. The in-callback refusal is the same branch: when index 0 is the body inside `_physics_process`, `acquire` fails and the weapon spends nothing.

Active bullets use process mode inherit, so `get_tree().paused` freezes them. The pool does not spawn on its own. The weapon already returns when the shop is open or the run has ended. The spawner already returns when `shopping` is true. Enemies still do not read `shopping`. Only the HUD stays `PROCESS_MODE_ALWAYS`.

### Reload

`hud.gd` `_on_restart` stays `reload_current_scene()`. The bus, the pool, its bullets, the weapon, the wave node, and the covers are children of `current_scene`, so they die with it. Nothing reparents them out on the way down. `main._ready` sets `paused` to false and builds a new run from `Config`: HP `PLAYER_MAX_HP`, mag `MAG_SIZE`, reserve `START_RESERVE`, upgrade levels 0, cover bonus 0, wave 1, `shopping` false, the eight covers at `COVER_HP`, no enemies, no live bullets. Catalog rows are const. No autoload is added.

## Flow

One physics frame, after the tree above is built:

1. Covers and the player process. The weapon may acquire and `launch`. The new bullet is a child of the pool, which has not processed yet.
2. The wave manager processes. A spawn looks up the catalog, copies fields, inserts the enemy immediately before the pool, and increments `_alive` only then. An unknown id returns before that increment. If the queue is empty and `_alive` is already 0, the shop or the victory may open here. A kill later in this same frame cannot enter this check.
3. Enemies process. Stagger still integrates on the body and does not advance melee, fire, or aim timers. Hunt speed and hunt fire interval are the row fields, selected when group `weapon` reports `is_reloading`. The shooter acquires from its stored pool and `launch`es. That bullet is under the pool and steps later in this frame.
4. Bullets process. `launch` has already cleared pierce memory. Hits emit only after HP falls, in the order in the signal section. The in-callback flag is set for this whole step, so a listener cannot recycle or release this body. At the end of the step the flag drops and a pending retire enters `_idle`.
5. The HUD and the shop process. They are not subscribers of the bus.

«Заново» drops this tree at end of frame and the next `_ready` builds a new bus, a new empty pool, and wave 1.

A later content stage edits `catalog.gd` (one row), `config.gd` (new numbers, and one new limit when a new pool type arrives), `main.gd` (one more pool child and one more stored reference when that pool exists), and one new script when the tick or the cover body is new. `pool.gd`'s `setup` / `acquire` / `release`, and the four signal names and argument lists, stay closed. `event_bus.gd` gains a signal only when a new fact exists. `EVENTS` is the array that later stage appends to. Its keys are not defined here.

## Trade-offs

Three new files carry the extension surface. Keeping `enemy_runner.gd` and `enemy_shooter.gd` as the row scripts means a same-tick enemy is one dictionary, and a new tick is one new file with its own `_die`. A shared shell would add `enemy.gd` plus two behavior files and a second place that could call `_die`. The one-row rule does not need that shell, so the shell is not in this design. Each behavior file owns its death sequence once.

`entity_hit` carries four facts so a later effect can tell a runner hit from a cover chip without reading the collider, and can tell a player bullet from melee without reading the weapon. `cause` is only the cause. `victim` is only the victim. AP versus raw is not a fifth argument: knockback has already run, and stage 7 has no effect that branches on it. `cover_destroyed` carries the copied position. The node is still in the tree for the synchronous call. A kind argument is not on that signal.

The pool sits after the wave node, with enemies inserted in front of it, so both the weapon and the shooter satisfy the same physics-order rule. A pool placed before the wave manager would run the hit first and open the shop on the kill frame. A pool after the wave manager with enemies appended at the end of the scene would leave the shooter's bullet behind the iterator for a frame. The insertion is the part that covers both spawners.

`acquire` fails closed when the oldest live body is inside its callback, instead of walking to index 1. Oldest-first stays a single index. The failure matches the weapon's existing "spend nothing" path. At a cap of 32 that path is outside waves 1–3; the check is still in `acquire`, so a later subscriber cannot depend on a comment.

`EVENTS` occupies the data slot the stage question names and defines no schema. Designing event fields would leave stage 7.

The direct HUD popup and the direct `enemy_died` stay beside the signals. Moving the interrupt floater onto the bus would show the net, which is positive whenever pending is greater than 1, and would change what the player reads during the reload decision.

## Requirements Coverage

Major requirements:

1. **Enemy types, cover types, wave compositions, and future event types live as data. Runner, shooter, and both cover shapes move onto that data with the same combat numbers.** Fulfilled by `scripts/catalog.gd`: `ENEMIES`, `COVERS`, `WAVES`, and empty `EVENTS`. Rows hold the existing `Config` constants. The runner tick reads row speed, hunt speed, and melee damage, range, and cooldown. The shooter tick and `launch` read row speed, range, intervals, and damage. `_fire_wait` starts at the row's `fire_interval` (1.5 s). Cover shape is `is_column` set before `_ready`. Eight covers stay four cylinders and four boxes at the current positions and HP 3.
2. **A new enemy or cover is one data record, plus one behavior script only when the behavior is new, and is never a copy of `enemy_runner.gd`.** Fulfilled by the row script pointer and the declared fields the current ticks read. A runner-like enemy reuses `enemy_runner.gd` and reports its own `kind`. A new tick is a new file on the row. `kind` does not select a branch inside the tick. No shell and no second `_die` are added.
3. **A signal bus for kills, hits, cover destruction, and reserve changes. Effects subscribe later. Gameplay does not call effect code, and effects do not call weapon or wave logic.** Fulfilled by the four signals, group `bus`, zero shipped connections, and direct `add_reserve`, `spend_reserve`, `enemy_died`, and `take_damage` before any emit. `victim` and `cause` are separate hit facts. `reason` separates `&"kill"`, `&"shop"`, `&"reload_hold"`, and `&"interrupt"`. Handlers are not a stage-7 node. A handler that calls `acquire` or `release` cannot take or drop the bullet whose callback is open, and is still forbidden from damage, ammo, `_alive`, shop, `end_game`, and `restore`.
4. **Bullet pooling now, with a limit API later stages reuse for particles, casings, and decals. The limit lives in `config.gd`. A full pool recycles the oldest in-use instance.** Fulfilled by `pool.gd`, `setup` / `acquire` / `release`, `Config.BULLET_POOL_LIMIT` of 32, idle bodies first, then `_live` index 0. The in-callback body is not a legal victim; if it is index 0, `acquire` returns null. Another pool later is another node of this script, another factory, another constant, and another stored reference.
5. **`reload_current_scene` on «Заново» resets HP, ammo, upgrades, covers, and waves.** Fulfilled by scene ownership of the bus, the pool, the bullets, hit-lists, reserve, and `shopping`. `hud.gd` is unchanged. `main._ready` clears `paused` and builds wave 1 from `Config`.
6. **Weapon rules stay `READY` / `RELOADING` / `COOLDOWN`, AP versus raw, interrupt refunds pending then spends 1, and an empty reserve cannot interrupt.** Fulfilled by leaving those branches in place. A failed acquire spends nothing. The interrupt floater stays `_popup(-1)`. The signal carries the net with reason `&"interrupt"`. The reload hold emits `&"reload_hold"` and shows no floater.
7. **Listed behavior stays: runner melee and hunt, shooter range and fire, cover HP and restore, player bullets not damaging cover, AP bounce, raw death on cover, HUD popups, pause, shop, victory, and defeat.** Fulfilled by row values equal to today's constants, stagger remaining on the body, `restore` remaining on group `covers`, pierce and exception clears inside `launch`, and the popup remaining off the bus. The pool is after the wave node, so the reload decision's shop timing stays on the next wave tick, and a shot fired this frame still moves this frame.
8. **Stage 7 only. Godot 4.8, GDScript, explicit static types, one scene, no autoload, preload `Config`.** Fulfilled by the file list. No juice, materials, shotgun, extra enemies, extra waves, effect node, fifth signal, or event schema. Every new script preloads `res://scripts/config.gd`.

All major requirements above are inside the stage 7 constraints.

Assumptions that are now decisions:

- The catalog path is `scripts/catalog.gd`, including the empty `EVENTS` array. Event field names belong to the later stage that appends a record.
- The hit contract is `entity_hit(victim, cause, position, damage)` with the literals listed above. `cover_destroyed` is position only. The hold reason is `&"reload_hold"`. The bus group is `bus`.
- The pool node is the sibling after the wave manager. Spawned enemies are moved to the pool's index. Bullets are children of the pool. Callers hold a reference, not a group.
- Runner, shooter, and cover are looked up from catalog rows onto `enemy_runner.gd`, `enemy_shooter.gd`, and `cover.gd` with `is_column`. The shared shell is not part of stage 7.
- `take_damage` stays void. Emitters compare `hp` before and after the call.
- Kill-then-hit on a lethal shot stays. A buffer that flips the order is not added.
- `BULLET_POOL_LIMIT` of 32 is the capacity constant. Oldest-first eviction is acquire order. The in-callback refusal is part of that eviction, not a second cap.
