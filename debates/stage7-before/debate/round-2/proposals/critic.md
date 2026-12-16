# Edge-Case Critic — Round 2 Proposal

## Overview

Stage 7 stays a regression gate. Both refinements already agree on no autoload, bullets-only pooling, a limit of 32, idle reuse before live index 0, four synchronous signals emitted after the gameplay write, a direct HUD `_popup`, and ticks that read row fields. Those stay closed.

This file rules on the four issues the round-1 verdict left open. Each ruling names a concrete choice already written in `simple` or `extend`. No new catalog path, signal list, pool class, or enemy script is added.

Godot 4.8 facts the rulings use:

- Physics callbacks run in tree order. A body activated during the flush runs in that flush only when its tree position is still ahead of the node currently running. A position the walk has already passed waits until the next physics frame.
- `SceneTree.paused` stops the physics server for every node. `_physics_process` still runs when the effective mode is `ALWAYS` or `WHEN_PAUSED`. A child left on `INHERIT` takes the parent's effective mode.
- `Node.queue_free()` deletes at end of frame. Until then the node stays in its groups. `reload_current_scene()` frees `current_scene` and leaves `paused` on the `SceneTree`.
- A normal `emit` runs its handlers before `emit` returns.

## 1. Data file layout

**Passes:** `scripts/catalog.gd`, with `ENEMIES`, `COVERS`, `WAVES`, and an empty `EVENTS` array.

`wave_manager` reads `ENEMIES` and copies the named fields onto the body before `add_child`. The runner tick then reads speed, hunt speed, melee damage, melee range, and melee cooldown from the body. The shooter tick reads speed, range, fire interval, hunt interval, damage, and retarget interval, and `_ready` assigns `_fire_wait` from the row's fire interval, so the first shot stays off the spawn frame. `main` walks `COVERS` and sets `is_column`, `hp`, and `_max_hp` before `add_child`. `WAVES` expands in list order to the current counts: 6 runners; then 6 runners and 2 shooters; then 8 runners and 4 shooters. Past the last row, the last row is reused, which is what `index >= 3` does today.

`EVENTS` is an empty array. Nothing in stage 7 iterates it, and it adds no signal. An empty array with no spawn, no tick, and no emit cannot move a bullet, open the shop, or change a cover. The dead-catalog fail is a combat row the tick never reads. `ENEMIES`, `COVERS`, and `WAVES` are read.

**Also passes:** `scripts/content/catalog.gd`, with enemy, cover, and wave rows and no event array.

That file's enemy, cover, and wave tables are the ones its refinement says spawn reads. Shipping no event array adds no wave and removes none. Stage 7 has no event to spawn, so the missing array does not change pause, reload, pierce, knockback, or cover restore.

**Fails:** neither layout, on regression. A third path is not added. The tie toward fewer files is the judge's rule, and it waits until the payload and the physics order below both clear. The place a catalog fails the read-path check is the lookup in section 4, where the body the tick runs on does not declare the row fields.

## 2. Bus contract

**Passes:** extend's scene-owned `EventBus` in group `events`, process mode inherit, no process function, with these synchronous signals:

- `enemy_killed(kind: StringName, world_position: Vector3)`
- `hit_landed(target_kind: StringName, damage: int, world_position: Vector3, source: StringName)`
- `cover_destroyed(kind: StringName, world_position: Vector3)`
- `reserve_changed(delta: int, reserve_after: int, reason: StringName)`

`target_kind` is the victim: the catalog id (`runner`, `shooter`, `column`, `box`) or `player`. `source` is the cause: `player_ap`, `player_raw`, `enemy_bullet`, or `melee`. Those are different arguments. A later subscriber tells a runner hit, a shooter hit, a player hit, and a cover chip apart without reading the weapon and without treating one field as the shooter on one call and the cover on the next. `player_ap` and `player_raw` keep the cause as a cause. Knockback is already decided before the emit, and an extra piercing fact on the cause is allowed.

Emit a hit only after HP has fallen. A pierce repeat, a target already at 0, a player bullet touching cover, and an AP bounce emit nothing. On a killing blow, `_die` still runs inside `take_damage`, so `enemy_killed` is delivered before `hit_landed` returns. Death order stays `add_reserve`, `enemy_died`, `enemy_killed`, `queue_free`. The shop and `end_game` stay on the later wave tick.

`cover_destroyed` fires when the cover decides `hp <= 0`, with the position copied into the arguments. The extra kind is allowed. `queue_free` still runs in that function. `restore` emits nothing.

`reason` is `kill`, `shop`, `reload_hold`, or `interrupt`. The reload hold is the silent `reserve -= _pending` write and has no floater. The interrupt is one net delta after the refund and the one-round spend. `_popup(-1)` stays the direct HUD call. Reserve 0 still returns before the spawn and before the emit.

The bus has no `_physics_process`, so group `events` and an early sibling index do not move a hit. Stage 7 connects nothing. Handlers stay forbidden from damage, ammo, `_alive`, the shop, `end_game`, `restore`, and `acquire`.

**Fails:** simple's `entity_hit(source: StringName, position: Vector3, damage: int)` with `source` only the attacker (`player_bullet`, `enemy_bullet`, `runner_melee`).

A player bullet that damages a runner and a player bullet that damages a shooter carry the same source and no victim. An enemy bullet that chips a cover and an enemy bullet that hits the player both carry `enemy_bullet`. Position is a coordinate, not a kind. A later effect has to inspect a node, or the weapon, to learn who was hit. That payload fails the gate.

`cover_destroyed(position)` on its own would pass, because the position is copied and the node is alive for the synchronous call. `reason` `&"hold"` would pass the reserve check, because that literal is still distinct from `kill`, `shop`, and `interrupt`. Group `bus` would pass, because that node has no physics callback. None of those three facts supplies the missing victim. This file does not graft a victim argument onto `entity_hit`. The contract that already carries the victim is extend's `hit_landed`.

## 3. Pool wiring and recycle edge

**Passes:** simple's `scripts/pool.gd`, `Config.BULLET_POOL_LIMIT` of 32, a reference `main.gd` stores, the pool created immediately after the wave node, bullets parented to that pool, and each spawned enemy inserted at the pool's index so the enemy sits before the pool.

The live tree is covers, player (weapon under it), waves, enemies, pool (bullets under it), HUD, shop. The weapon runs before the pool, so a shot it arms is still ahead of the iterator. That bullet gets one `_physics_process` in the same flush, and that step is after `wave_manager._physics_process`. A shooter is inserted before the pool, so the bullet it arms is ahead of the shooter and still behind the wave node. The first `move_and_collide` happens on the launch frame. `enemy_died` only decrements `_alive`. The shop and the victory open on the next wave tick, when the queue is empty and `_alive == 0`.

`acquire` uses an idle body first, then grows while `_live.size()` is under 32, then takes `_live` index 0. High water from the current constants is the upgraded magazine `MAG_SIZE + MAG_BONUS` (8), plus one interrupting raw, plus `WAVE_3_SHOOTERS` (4) shots across `BULLET_LIFETIME` at `SHOOTER_HUNT_INTERVAL` (16). The sum is 25. A cap of 32 stays above that, so waves 1–3 with both upgrades do not take live index 0. The stored reference keeps a later pool from answering a bullet request. Bus and pool are children of the current scene, so «Заново» frees them. Exit does not reparent them onto a node that survives the reload.

**Fails:** extend's `scripts/object_pool.gd` created before covers and the player, found through group `bullet_pool`, limit `BULLET_POOL_MAX` of 32.

Bullets are children of that early pool, so an already-live bullet runs before `wave_manager`. A killing hit decrements `_alive`, and the wave tick in the same flush sees `_alive == 0` and opens the shop or calls `end_game` on the kill frame. The weapon and the shooters sit behind that pool. A bullet they arm occupies a tree position the flush has already passed, so the first `move_and_collide` waits one physics frame. The shot the reload decision is played against is late. Group `bullet_pool` and the constant name are not the failure. The sibling index is. Cap 32 and idle-then-index-0 do not move that index.

Two recycle checks stay open on the wiring that passes the shop frame. They are checks on that wiring. They are not a new pool script, and they do not make the early parent pass.

- simple's `launch` `queue_free`s an existing tracer and then shows the body. The tracer remains visible until end of frame. That fails the flight check: the tracer is gone before the body can be seen. extend's `launch` passes this check. It keeps one tracer child, shows it only for an AP shot, and hides it for a raw or enemy shot, without freeing it. A build that hides the tracer and still parents bullets before the wave node fails the shop frame. A build that parents bullets after the wave node and `queue_free`s a visible tracer fails the flight check.
- Neither `acquire` refuses the body whose `_physics_process` or `_resolve_hit` is on the stack. Waves 1–3 at cap 32 do not call that branch: stage 7 has no subscriber, and the high water stays under 32. Refusing that body inside the early pool still opens the shop on the kill frame. The `acquire` that keeps the shop on the next tick is simple's. It fails this check on the call that returns the body currently resolving the hit. That call fails the request instead. The weapon already treats a failed spawn as a shot that spends nothing.

## 4. Lookup

**Passes:** simple keeps `enemy_runner.gd` and `enemy_shooter.gd`, declares the row fields on those scripts, assigns them by name before `add_child`, and selects the cover mesh with `is_column`.

The runner script declares `kind`, `hp`, `speed`, `hunt_speed`, `color`, `melee_damage`, `melee_range`, and `melee_cooldown`. The shooter script declares `kind`, `hp`, `speed`, `color`, `fire_range`, `fire_interval`, `hunt_interval`, `damage`, and `retarget_interval`. `_ready` does not write `Config.RUNNER_HP`, `Config.RUNNER_COLOR`, `Config.SHOOTER_HP`, or `Config.SHOOTER_COLOR` back over the row. Shooter `_ready` still sets `_fire_wait = fire_interval`. Shared rules stay `Config` reads inside the script: layers, masks, `RAW_KNOCKBACK`, `RAW_KNOCK_DECAY`, `RAW_STAGGER_TIME`, `AMMO_PER_KILL`, `ENEMY_BULLET_SPEED`, `COVER_BULLET_DAMAGE`.

`cover.gd` already branches on `is_column`. Spawn sets `is_column`, `hp`, and `_max_hp` before `add_child`. When `_max_hp` is already greater than 0, `_ready` keeps the row. The eight covers stay four cylinders at `COVER_COLUMN_POSITIONS` and four boxes at `COVER_BOX_POSITIONS`, each at `COVER_HP`. `restore` heals group `covers` to `COVER_HP + cover_bonus` and emits nothing. A cover that reached 0 has `queue_free`d and is absent from the group on the next wave.

Each of those two scripts has one `_die`: `add_reserve(Config.AMMO_PER_KILL)`, then `enemy_died()`, then `queue_free()`. There is no second script on the same body that can call `_die` again. Stagger still returns before melee, aim, and fire timers advance, which is the return those scripts already take. An unknown id spawns nothing and does not increment `_alive`. The three waves only queue `runner` and `shooter`.

**Fails:** extend deletes `enemy_runner.gd` and `enemy_shooter.gd`, spawns an `enemy.gd` shell plus `behaviors/runner.gd` or `behaviors/shooter.gd`, and selects the cover mesh with `cylinder` / `box`.

The shell, as written, owns HP, the mesh, hunt and stagger colors, `_knock`, `_stagger`, `take_damage`, `apply_raw_hit`, and the only `_die`. It does not declare speed, hunt speed, melee damage, melee range, melee cooldown, fire range, fire interval, hunt interval, shooter damage, or retarget interval. The wave manager writes the row onto that shell. `Node.set` of a key the script does not declare does not change the tick. The tick then either keeps reading `Config`, and the catalog is dead while waves 1–3 look the same, or it reads a missing property and speed, melee, and fire rate change. Both outcomes fail the read-path check.

The one-death sentence in that refinement holds on its own: the behavior files have no `_die`, and the shell calls `add_reserve` and `enemy_died` once. A behavior that also calls `_die` grants ammo twice and drops `_alive` by 2, whoever introduces it. That sentence is not the failure. The undeclared combat fields are the failure.

`cylinder` / `box` passes the mesh check when `cover._ready` branches on `shape`, keeps the row HP, and still builds four cylinders and four boxes at the current positions. The current `_ready` branches on `is_column`. A row that never sets `is_column` builds eight boxes, and column radius and height become `COVER_BOX_SIZE`. The refinement does retarget `_ready` onto `shape`. That retarget is not a third cover script, and it does not declare the enemy fields the tick has to read.

This file does not add a shell whose new variables carry those fields. The lookup that passes the read path, the one-death path, and the current mesh branch is the two scripts simple keeps, with `is_column`.

## Rulings

| Open issue | Passes regression | Fails regression |
| --- | --- | --- |
| Data file | Both `scripts/catalog.gd` (empty `EVENTS` included) and `scripts/content/catalog.gd` (no event array). Combat tables are read. The empty slot and the omitted slot leave waves 1–3, pause, and «Заново» unchanged. | Neither path. No third catalog file. |
| Bus | extend's `hit_landed(target_kind, damage, world_position, source)` plus `reserve_changed(..., reason)` with `reload_hold`, on a scene-owned bus in group `events`. Victim and cause are separate arguments. | simple's `entity_hit(source, position, damage)` with attacker-only `source`. `hold` versus `reload_hold`, and group `bus` versus `events`, are not this failure. |
| Pool | simple's `scripts/pool.gd` after the wave node, bullets parented there, enemies inserted before the pool, stored reference, `BULLET_POOL_LIMIT` 32, idle then live index 0. The shop stays on the next wave tick, and a shot fired this frame still moves this frame. | extend's pool before covers and the player. The kill frame opens the shop, and the first bullet step waits a frame. simple's tracer `queue_free` fails the flight check on its own. Both `acquire` functions fail the in-stack refusal. Neither hole is a new pool class, and neither hole makes the early parent pass. |
| Lookup | simple's `enemy_runner.gd` and `enemy_shooter.gd` with the row fields declared and assigned by name, and `is_column` set before `add_child`. One `_die` per body. | extend's `enemy.gd` shell plus behavior scripts. The combat numbers the tick must read are not declared on the shell, so `set` does not change the tick. |

## Checks the passing choices still meet

1. Only the HUD is `PROCESS_MODE_ALWAYS`. A pause longer than `BULLET_LIFETIME` does not age a bullet, finish a reload, decay a stagger, spawn, or spend.
2. «Заново» clears `paused` and calls `reload_current_scene()`. HP, mag, reserve, upgrades, covers, wave, `shopping`, and in-flight bullets match a fresh run. The bus and the pool die with the scene.
3. `launch` clears `_hit_ids`, collision exceptions, `_age`, `_ricochets`, and the tracer before the body can collide or be seen. Raw knockback runs only when `hp > 0` after damage. The killing hit does not call `apply_raw_hit`. Player bullets do not damage cover.
4. The pool uses idle instances first, then the earliest in-flight acquire. It does not hand back the body whose hit is on the stack. A shot spawned this frame still moves this frame, after the wave tick, so the shop does not open on the kill frame. A cap of 32 needs no recycle during waves 1–3 with both upgrades.
5. Kill, hit, cover destruction, and every reserve write are synchronous. The hit carries a victim kind and a separate cause. The reserve payload includes the silent hold and a reason for kill, shop, the hold, and the interrupt net. The HUD is not a subscriber. The interrupt floater stays one `-1`.
6. The runner tick reads row speed and melee damage. The shooter tick and `launch` read row damage and fire interval. One death grants ammo once. `restore` does not bring back a cover that reached 0. Every new script preloads `res://scripts/config.gd`.

## Expected result

The catalog path is clear of a regression fail on both written files. The hit payload that survives is extend's, because it already separates victim from cause. The pool parent that survives is simple's after-wave pool, because the early pool moves the shop onto the kill frame and delays the first step. The lookup that survives is simple's two scripts and `is_column`, because the shell's written fields are not the fields the tick reads. Each of those is a choice already present in one refinement. No merged file tree is specified here.
