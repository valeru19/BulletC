## Core Idea

Move runner, shooter, column, and box onto rows in one dictionary file. Point those rows at the behavior scripts that already exist. Add a `Node` signal bus and one bullet pool, both created by `main.gd` and destroyed with the scene. Leave combat calls where they are. The bus only announces what those calls already did. Nothing in stage 7 subscribes.

That is enough for the acceptance test: same weapon, waves, shop, pause, win, lose, and restart; a later type is a row, plus a new script only when the behavior is actually new.

## Minimal Architecture

Three new scripts. No new scene. No autoload. No `class_name` on the new scripts. Every new script preloads `res://scripts/config.gd`, same as the current ones, because a cold `class_name` cache misses `Config` on the first headless run.

### `scripts/catalog.gd`

Extends `Object`. Const data only. Preloaded by `main.gd` and `wave_manager.gd`. It references `Config` constants. It does not copy combat numbers into new literals.

`ENEMIES` is a dictionary keyed by `StringName`:

- `&"runner"` → `enemy_runner.gd`, plus `hp`, `speed`, `hunt_speed`, `color`, `melee_damage`, `melee_range`, `melee_cooldown`. Values are `Config.RUNNER_HP`, `Config.RUNNER_SPEED`, `Config.RELOAD_HUNT_SPEED`, `Config.RUNNER_COLOR`, `Config.RUNNER_MELEE_DAMAGE`, `Config.RUNNER_MELEE_RANGE`, `Config.RUNNER_MELEE_COOLDOWN`.
- `&"shooter"` → `enemy_shooter.gd`, plus `hp`, `speed`, `hunt_speed`, `color`, `range`, `fire_interval`, `hunt_interval`, `damage`, `retarget_interval`. Values are `Config.SHOOTER_HP`, `Config.SHOOTER_SPEED`, `Config.RELOAD_HUNT_SPEED`, `Config.SHOOTER_COLOR`, `Config.SHOOTER_RANGE`, `Config.SHOOTER_FIRE_INTERVAL`, `Config.SHOOTER_HUNT_INTERVAL`, `Config.SHOOTER_DAMAGE`, `Config.SHOOTER_TARGET_INTERVAL`.

`COVERS` is an ordered array of two dictionaries, both using `cover.gd`:

- `&"column"`, `column = true`, positions = `Config.COVER_COLUMN_POSITIONS`, `hp` = `Config.COVER_HP`.
- `&"box"`, `column = false`, positions = `Config.COVER_BOX_POSITIONS`, `hp` = `Config.COVER_HP`.

`WAVES` is an ordered array of three waves. Each wave is an ordered array of `{id, count}` pairs, runners then shooters, counts from `Config.WAVE_1_RUNNERS`, `WAVE_2_RUNNERS`, `WAVE_2_SHOOTERS`, `WAVE_3_RUNNERS`, `WAVE_3_SHOOTERS`. An array, not a dictionary, so spawn order cannot shuffle. Today `_compose` appends every runner, then every shooter. This keeps that order.

`EVENT_IDS` is an array of the four signal names below. It is the slot a later event id occupies. It has no scenes, no scripts, and no subscribers. Stage 7 does not iterate it.

Shared rules stay as `Config` reads inside the behavior scripts: layers, masks, radii, `RAW_KNOCKBACK`, `RAW_KNOCK_DECAY`, `RAW_STAGGER_TIME`, `AMMO_PER_KILL`, `ENEMY_BULLET_SPEED`, `COVER_BULLET_DAMAGE`, hide-line tolerances. Those are not type rows.

### `scripts/event_bus.gd`

A `Node`. `main.gd` creates it in `_ready` before covers, the player, and waves, names it `EventBus`, adds it as a child, and puts it in group `bus`. Default `process_mode` (`INHERIT`). No `_process`. No stored run state.

Signals, typed, past tense, emitted with `emit()` and no `CONNECT_DEFERRED`:

- `enemy_killed(kind: StringName, position: Vector3)`
- `entity_hit(source: StringName, position: Vector3, damage: int)`
- `cover_destroyed(position: Vector3)`
- `reserve_changed(delta: int, reserve_after: int)`

`source` is one of `&"player_bullet"`, `&"enemy_bullet"`, `&"runner_melee"`, `&"cover"`.

Godot runs a normal `emit()` immediately, in connection order. Stage 7 connects nothing, so an emit cannot delay damage, change reserve, or spawn. Later effects subscribe with `Signal.connect` and do not receive `CONNECT_DEFERRED` if they need the same frame. They read the arguments. They do not call weapon, wave, or shop methods.

Emit sites, always after the existing mutation and before `queue_free`:

- Both enemies' `_die`: keep `weapon.add_reserve(Config.AMMO_PER_KILL)` and `waves.enemy_died()`, then `enemy_killed`, then `queue_free`.
- `bullet.gd` `_damage_once`: after `take_damage` and, for a raw hit that still has `hp > 0`, after `apply_raw_hit`. One `entity_hit`. A repeated AP target already in `_hit_ids` emits nothing.
- Runner melee: after `player.take_damage`, `entity_hit` with `&"runner_melee"`.
- `cover.take_damage`: after HP drops, `entity_hit` with `&"cover"`. If `hp` hits 0, also `cover_destroyed`, then the existing `queue_free`. `restore` emits nothing.
- `weapon.gd`: `reserve_changed` at the end of `add_reserve`, `spend_reserve`, and `_try_start_reload` (the pending deduction has no popup today; still no popup). Interrupt refunds pending, then spends 1, then emits once with the net delta and the reserve after both writes. `_popup` stays a direct HUD group call.

Lookup is `get_first_node_in_group(&"bus")`, the same pattern as `weapon`, `waves`, and `hud`. A missing bus skips the emit. It does not change the gameplay call.

### `scripts/pool.gd`

A `Node`. One instance. `main.gd` creates it after the bus, names it `BulletPool`, group `bullet_pool`, child of the scene root. `setup(limit, factory)` stores `Config.BULLET_POOL_LIMIT` and a callable that builds a `CharacterBody3D`, attaches `bullet.gd`, and returns it. The pool adds that body as its child. Weapon and shooter call `acquire()` then the existing `launch(...)`. They no longer construct a bullet themselves.

New constant in `config.gd` only: `BULLET_POOL_LIMIT: int = 32`. No other number changes.

The limit API is `setup`, `acquire`, and `release`. A later decal or casing pool is another `pool.gd` node with another factory and another `Config` limit. Stage 7 constructs one pool.

`acquire` order:

1. If an idle bullet exists, take it.
2. Else if live count is under the limit, call the factory once.
3. Else the pool is full: take live index 0 (least recently acquired) and hand it back. `launch` resets it. It is then appended, so it becomes the newest.

`release` replaces every `queue_free` in `bullet.gd` (lifetime, raw hit, player hit, cover hit, failed bounce, any other despawn). The body stays in the tree. `release` sets an `in_use` flag false and `call_deferred` a park: if `in_use` is already true again, do nothing; otherwise `set_physics_process(false)`, `visible = false`, `collision_layer = 0`, `collision_mask = 0`, and move it to `Vector3(0, -100, 0)`. Deferred park matches today's deferred `queue_free`: physics properties change at idle, not inside `move_and_collide`. `acquire` sets `in_use` true and `set_physics_process(true)` before `launch`, so a deferred park cannot hide a bullet that was just fired.

`launch` always clears flight state before applying the new shot: `_age = 0`, `_ricochets = 0`, `_hit_ids.clear()`, and `remove_collision_exception_with` for every body from `get_collision_exceptions()`. That keeps AP pierce per shot. If a tracer mesh exists, `queue_free` it, then build one only for an AP shot, as today. The old tracer can linger one frame; it has no collision.

Bullets stay `PROCESS_MODE_INHERIT`. Pause already stops their `_physics_process`. The pool has no process function, so a paused tree cannot spawn from the pool. Weapon already returns when the shop is open or the run has ended, and the wave spawner already returns when `shopping` is true. The pool does not grow a second gate.

### Spawn and reload wiring

`wave_manager._compose` expands `catalog.WAVES[wave - 1]`. Past the last row, it uses the last row, which is what `index >= 3` does today. `_spawn` looks up `ENEMIES`. Unknown id: spawn nothing and do not increment `_alive`. The queued ids are only `runner` and `shooter`, so current waves still spawn the same bodies. For each key except `script`, set that property on the `CharacterBody3D` before `add_child`, then let `_ready` read those fields. Delete the `_ready` lines that overwrite them with `Config.RUNNER_*` or `Config.SHOOTER_*`. Knockback and stagger stay `Config` reads inside `apply_raw_hit`.

`main._build_covers` walks `COVERS` and the position arrays. Same `StaticBody3D`, `is_column` and `hp` set before `add_child`. `cover._ready` uses that hp instead of writing `Config.COVER_HP` over it. `wave_manager._restore_covers` is unchanged: `Config.COVER_HP + cover_bonus` through `restore` on group `covers`. Destroyed covers are still freed, leave the group, and are not restored. Covers are not pooled.

`hud.gd` `_on_restart` stays `get_tree().reload_current_scene()`. That call replaces `current_scene` with a new instance of `scenes/main.tscn`. The bus, the pool, the weapon, the wave node, and the covers are children of that scene, so they die with it. `main._ready` already sets `paused = false` and builds a new run. HP, mag, reserve, reload level, mag level, cover bonus, wave index, and the shopping flag are fields on those new nodes, initialized from `Config` exactly as now. Catalog rows are const. Input actions already survive on `InputMap`; `_bind_key` already keeps the existing ones. No autoload is added, so nothing carries run state across «Заново».

### Non-Functional Considerations (Simplified)

#### Scalability

One cap of 32 covers the current peak: magazine 6, plus 4 shooters at the hunt interval of 0.75 s over a 3 s bullet life (about 4 bullets each, 16), about 22 in flight. 32 stays above that, so current waves do not recycle a bullet that is still traveling. The recycle rule is still there when a later stage exceeds the const.

#### Security

Not part of this stage.

#### Maintainability

A new enemy or cover with an existing behavior is one catalog row. A new behavior is one new script named by that row. `enemy_runner.gd` is not copied. There is no entity base class and no second lookup path.

#### Operational Concerns

Restart, pause, and the shop keep their current nodes and flags. The bus and the pool use `PROCESS_MODE_INHERIT`, so they do not tick under `get_tree().paused` while the HUD stays `PROCESS_MODE_ALWAYS`.

## Simplifications

- Dictionaries and arrays in `catalog.gd` instead of `Resource` files, a database, or an autoload catalog.
- The two enemy scripts and the one cover script stay. Data selects them. They are not merged into a mode-flag monster.
- Gameplay keeps calling weapon, waves, and HUD directly. The bus does not become the damage path, the ammo path, or the wave-count path. That avoids reordering shop, popups, and `enemy_died`.
- No effect node, juice script, or empty subscriber is created. `EVENT_IDS` is only the list of signals that exist now.
- One generic pool script, one bullet pool. Enemies and covers still use `queue_free` and `restore`.
- Group lookup, not a new reference-passing layer. `main.gd` already builds every node in code.

## Phased Path

1. Stage 7, this proposal: catalog rows for the two enemies, two covers, and three waves; bus emits four signals to nobody; bullet pool with `release` in place of `queue_free`; `launch` resets pierce state.
2. A later stage adds a row, and a script only when the row's behavior is not runner, shooter, or column/box. It connects a real effect to an existing signal. A second pool node reuses `pool.gd` when particles, casings, or decals exist. No new bus and no new pool type.

## Risks of Simplicity

- Death and knockback stay duplicated in the two enemy scripts. A third behavior script repeats the three-line `_die` sequence. A base class is not worth it for two scripts.
- `body.set(key, value)` ignores a misspelled row key. The rows are short and the names match the script variables. That is the check.
- Cap 32 means the recycle-oldest branch does not run in the current three waves. It still has to be correct: `launch` clears `_hit_ids` and collision exceptions, or a reused AP bullet would skip a target it hit in a previous life.
- Parking is deferred. The `in_use` flag is what stops that deferred call from disabling a bullet acquired again in the same frame.
- A recycled AP tracer can remain visible for one frame after `queue_free`. It is not a collider. Combat does not change.
- With no subscriber, stage 7 does not exercise `connect`. The contract is the four signal names and the rule that emit happens after the gameplay write.

## What We're NOT Building (YAGNI)

- `Resource` / `.tres` catalogs, an editor database, or a registry class.
- Any autoload, including a bus or pool that would survive `reload_current_scene`.
- Effect scenes, juice, materials, barrels, shotgun, spread, new enemy types, six waves, shop items.
- Subscriber stubs, "event handler" scripts, or a dictionary of callables.
- Pools for enemies, covers, particles, casings, or decals.
- A shared enemy base class, a component system, or a factory framework beyond `acquire`'s callable.
- Moving HUD popups, `spend_reserve` success, or `enemy_died` onto the bus.
- `class_name` on `catalog.gd`, `event_bus.gd`, or `pool.gd`.
- `CONNECT_DEFERRED` on gameplay signals. That flag runs the listener at idle and would split the hit from the frame that caused it.
- `PROCESS_MODE_ALWAYS` on the bus, the pool, or bullets.

## Summary

The smallest design that passes the test is one const catalog, a child `Node` with four signals and zero listeners, and one bullet pool whose limit sits in `config.gd`. Runner, shooter, column, and box become rows that point at the scripts they already use. Hits, reserve, wave counts, pause, shop, and «Заново» stay on their current functions. `reload_current_scene` still throws the whole scene away, and the new nodes start from `Config` again. Later content extends the catalog and connects to the bus. It does not need a second architecture.

## Requirements Coverage

### Major requirements

1. **Types live as data, and current runner, shooter, column, and box move onto it without a combat change.** Fulfilled by `catalog.gd` rows and by behavior scripts reading those fields while knockback, melee timing, hunt speeds, cover HP, and wave counts stay the `Config` values they use now.
2. **A new enemy or cover is one data record, plus one behavior script only when the behavior is new. Do not copy `enemy_runner.gd`.** Fulfilled by `ENEMIES` / `COVERS` holding the script reference. Same behavior reuses `enemy_runner.gd`, `enemy_shooter.gd`, or `cover.gd`.
3. **A signal bus for kills, hits, cover destruction, and reserve changes. Gameplay does not call effect code. Effects do not call weapon or wave logic.** Fulfilled by `event_bus.gd` signals `enemy_killed`, `entity_hit`, `cover_destroyed`, `reserve_changed`. Emit is after the existing call. No effect script exists to call. No listener calls weapon or waves.
4. **Bullet pools now, a reusable limit API, limits in `config.gd`, oldest recycled first when full.** Fulfilled by `pool.gd` `setup` / `acquire` / `release` and `Config.BULLET_POOL_LIMIT`. Idle bullets are reused first. When live count is at the limit, index 0 is recycled.
5. **«Заново» still uses `reload_current_scene` and resets HP, ammo, upgrades, covers, and waves.** Fulfilled by leaving `hud.gd` as it is and keeping bus, pool, and run state on scene nodes. No autoload.
6. **Every existing combat number stays in `config.gd`. Weapon states READY / RELOADING / COOLDOWN, AP vs raw, interrupt refund-then-spend, and empty-reserve interrupt stay.** Fulfilled by catalog rows pointing at those constants and by not editing the state machine except to take a pooled body and emit `reserve_changed` after the same reserve writes.
7. **Godot 4.8, GDScript, explicit static types, one scene, arena built in code, stage 7 only, preload `Config`.** Fulfilled by the file list above. No C#, no new assets, no sound, no `scenes` besides `main.tscn`.
8. **Pause, shop flag, AP hit-list, raw knockback, and cover restore must not regress, and reload tension must not drop.** Fulfilled by inherited process mode, the existing `shopping` and `_shop_open` gates, clearing `_hit_ids` and collision exceptions inside `launch`, leaving `apply_raw_hit` on `Config.RAW_*`, and leaving `_restore_covers` on group `covers`. Damage still happens in the same function, same frame, before the emit.

All major requirements above are met inside the stage 7 constraints.

### Assumptions

- "Future event types live as data" means `EVENT_IDS` in `catalog.gd`, not handler rows. Designing the later events would leave the stage.
- Player bullets and enemy bullets share one pool of 32. The current peak is about 22, so a live bullet is not recycled during the three waves.
- "Oldest" means least recently acquired among live bullets, not the lowest node id.
- Direct HUD popups and `enemy_died` stay, because they are current gameplay, not stage 8 effects.
- A new cover that is still a column or a box reuses `cover.gd`. Any other behavior is a new script on the row.
- Group `bus` and group `bullet_pool` are acceptable lookups because weapon, waves, and HUD already work that way.
