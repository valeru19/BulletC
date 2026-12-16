### Updated Architecture Overview

Stage 7 still has one scene, `scenes/main.tscn`, and `scripts/main.gd` still builds the arena in code. Combat numbers stay in `scripts/config.gd`. `main.gd` creates two ordinary children of the current scene before covers and the player: an event bus and one bullet pool. Neither is an autoload, neither holds a `static var`, and neither uses `PROCESS_MODE_ALWAYS`. `scripts/hud.gd` still clears `paused` and calls `reload_current_scene` on «Заново». The new `main` builds a fresh bus, an empty pool, full HP, starting ammo, no upgrades, eight covers, and wave 1.

The bus announces committed facts. It does not apply damage, grant ammo, or advance waves. The pool is a limit machine with one registration in this stage, bullets, behind an API a later particle, casing, or decal pool reuses by adding another child with the same script. Enemy and cover variety live in one preloaded catalog of dictionaries. Runner and shooter keep today's ticks on a shared body plus one behavior object each. No juice, materials, shotgun, barrels, extra enemies, or extra waves are added.

This revision keeps that split and closes the holes the critiques found in it. Stagger, death, and the reload-hunt lookup have one owner. Cover shape comes from the row. A recycled bullet stays a live physics body for the new shot, and pierce memory is cleared on every launch. The pool registry, the empty event array, the null cover builder, the extra hit booleans, and the unused wrappers are gone. The extension points that remain are rows in the catalog, the closed pool script, and the four signal signatures.

### Revised Components and Changes

- `scripts/content/catalog.gd` — constants only, preloaded, no `class_name`, no autoload, no `static var`. Holds enemy rows, cover rows, and the three wave rows. Every combat number in a row is a `Config` constant. The file preloads `config.gd`, `behaviors/runner.gd`, `behaviors/shooter.gd`, and `cover.gd` by path. It does not declare an event array.
- `scripts/enemy.gd` — the shared `CharacterBody3D`. Owns HP, layer `ENEMY`, mask `world|cover`, the body mesh, hunt and stagger colors, `_knock`, `_stagger`, `take_damage`, `apply_raw_hit`, and the only `_die`. `_physics_process` is the only `move_and_slide`. It gates on `hp > 0` and the scene's `is_running`. It does not read `shopping`.
- `scripts/behaviors/runner.gd` and `scripts/behaviors/shooter.gd` — `RefCounted`, one instance per enemy, no `class_name`. Each file preloads `res://scripts/config.gd` itself. A tick receives the shell, the delta, the player node, and the hunting flag. It writes `velocity` and facing on the shell. It has no `_die`, no `_stagger`, and no `move_and_slide`.
- `scripts/event_bus.gd` — `Node` named `EventBus`, group `events`, process mode inherit, no `_process`. Four signals, zero connections in the shipped scene.
- `scripts/object_pool.gd` — `Node` with `setup(limit, factory)`, `acquire() -> Node`, and `release(node)`. Active nodes are an ordered list, oldest at index 0. In-use nodes are the only entries. `release` removes that node immediately and is safe to call twice. There is no public `active_count()`.
- `scripts/cover.gd` — same `StaticBody3D`, group `covers`, layer `COVER`, mask 0. `_ready` branches on the row's `shape`. Cylinder and box stay the two meshes, at the current positions, with the row's radius, height, or box size.
- `scripts/bullet.gd` — same launch, pierce, bounce, and raw-knock rules. Each former `queue_free` is a pool `release`. Flight memory is cleared at the start of `launch`.
- `scripts/weapon.gd` — state machine untouched. `_spawn_bullet` takes a body from group `bullet_pool`. Reserve mutations emit `reserve_changed` after the number is stored. The HUD popup path stays the direct group call. The script no longer preloads `bullet.gd`.
- `scripts/wave_manager.gd` — shopping flag, shop open and close, cover restore, and victory on `wave >= Config.WAVE_COUNT` stay. The spawn queue is the catalog wave expanded in order. The body is always `enemy.gd`. An unknown id or a row with no behavior is not spawned and is not counted alive.
- `scripts/config.gd` — one new constant, `BULLET_POOL_MAX: int = 32`. No other number changes.
- `scripts/main.gd` — after input and the arena: `EventBus`, `BulletPool`, covers from the catalog, then player, waves, HUD, and shop. `_ready` still sets `paused` to false. The pool factory preloads `bullet.gd`.

`scripts/enemy_runner.gd` and `scripts/enemy_shooter.gd` are removed once the ticks live in the behavior files. `scripts/pools.gd` is not added.

Groups: the existing `player`, `weapon`, `waves`, `covers`, `shop`, and `hud`, plus `events` and `bullet_pool`.

#### Catalog rows

Enemy `&"runner"` points at `runner.gd` and stores `Config.RUNNER_HP`, `RUNNER_SPEED`, `RELOAD_HUNT_SPEED`, `RUNNER_COLOR`, `RUNNER_MELEE_DAMAGE`, `RUNNER_MELEE_RANGE`, and `RUNNER_MELEE_COOLDOWN`.

Enemy `&"shooter"` points at `shooter.gd` and stores `Config.SHOOTER_HP`, `SHOOTER_SPEED`, `SHOOTER_COLOR`, `SHOOTER_RANGE`, `SHOOTER_FIRE_INTERVAL`, `SHOOTER_HUNT_INTERVAL`, `SHOOTER_TARGET_INTERVAL`, `SHOOTER_DAMAGE`, and `ENEMY_BULLET_SPEED`.

The behavior reads those per-type numbers from the row on the shell. Shared geometry (`AIM_RAY_EPSILON`, muzzle, bullet height, cover-hide distances, enemy height) stays a `Config` read inside the behavior file, which is why that file preloads `config.gd`. A later enemy that moves like a runner and only changes numbers is one new row plus new `Config` constants. A later enemy with a new tick is that row plus one new behavior script. Nothing copies `enemy_runner.gd`.

Cover `&"column"` points at `cover.gd`, shape `&"cylinder"`, `COVER_COLUMN_POSITIONS`, `COVER_COLUMN_RADIUS`, `COVER_COLUMN_HEIGHT`, and `COVER_HP`. Cover `&"box"` points at `cover.gd`, shape `&"box"`, `COVER_BOX_POSITIONS`, `COVER_BOX_SIZE`, and `COVER_HP`. A later cylinder or box layout is one row. A cover whose body is neither shape is a different script on that row, the same rule as enemies.

Waves are an ordered list of id-and-count pairs, expanded in list order. Wave 1 is `&"runner"` × `WAVE_1_RUNNERS`. Wave 2 is `&"runner"` × `WAVE_2_RUNNERS`, then `&"shooter"` × `WAVE_2_SHOOTERS`. Wave 3 is `&"runner"` × `WAVE_3_RUNNERS`, then `&"shooter"` × `WAVE_3_SHOOTERS`. Spawn interval stays `SPAWN_INTERVAL` on the wave manager. A later wave is another entry in this list.

`main.gd` writes `kind`, `shape`, dimensions, `hp`, and `_max_hp` on each cover before `add_child`. `_ready` builds a cylinder only for `&"cylinder"` and a box only for `&"box"`, then calls `_refresh`. It does not read `is_column`, and it does not assign `Config.COVER_HP` over the row. Column vertical placement stays `COVER_COLUMN_HEIGHT * 0.5`. Box placement stays `COVER_BOX_SIZE.y * 0.5`. `restore` still sets HP to `Config.COVER_HP + cover_bonus` and emits nothing. A destroyed cover has left group `covers` and does not return until the next scene.

The wave manager writes the enemy row on the shell and instances `behavior.new()` before `add_child`. The shell's `_ready` builds the mesh from the row color and the row HP. Shooter fire wait starts at the row's fire interval. Aim wait and melee wait start at 0, so the first frame in range still retargets or swings, matching today.

#### One owner for a frame

On each physics frame the shell does the following, and only this:

1. Return when `hp <= 0` or the match is not running. Shop-open enemies still reach step 2.
2. Resolve group `player`. Return when it is missing.
3. When `_stagger > 0`, decay it, set velocity to `_knock`, decay `_knock` by `RAW_KNOCK_DECAY`, `move_and_slide`, pin height, paint stagger, and return. The behavior tick does not run, so melee, fire, and aim timers do not advance during stagger.
4. Compute hunting once, from group `weapon` and `is_reloading`, and pass that flag into the tick. The behavior uses the flag for hunt speed or hunt fire interval. It does not do a second lookup.
5. `move_and_slide`, pin height, and paint hunt or the base color.

`apply_raw_hit` writes `_knock` and `_stagger` on the shell only (knockback 9, decay 18, stagger 0.65 s). The next frame's step 3 consumes them. Runner HP 2 and raw damage 1 is the non-lethal knock the player can see. AP damage 2 kills a runner and does not enter `apply_raw_hit`. A killing raw hit does not either: the bullet checks `hp > 0` after `take_damage`. One death calls `add_reserve(Config.AMMO_PER_KILL)` once and `enemy_died` once, then emits `enemy_killed`, then `queue_free`.

While the player reloads, runner speed is the row's hunt speed (5.5) and shooter fire interval is the row's hunt interval (0.75 s). Shooter move speed stays the row's speed (2). With the shop open, enemies still tick, and the weapon and the spawner still return. `shopping` becomes false only in `start_next_wave`, after `restore`.

#### Signals

Custom signals on the bus, emitted synchronously with the default connection flags. `CONNECT_DEFERRED` is out of contract: a deferred listener runs at idle, after the delete flush, including while the tree is paused. Stage 7 connects nothing. A headless spy may connect with flags 0 from outside the shipped scene. It is not a node in `main.tscn`.

- `enemy_killed(kind: StringName, world_position: Vector3)`
- `hit_landed(target_kind: StringName, damage: int, world_position: Vector3, source: StringName)`
- `cover_destroyed(kind: StringName, world_position: Vector3)`
- `reserve_changed(delta: int, reserve_after: int, reason: StringName)`

`source` is one of `&"player_ap"`, `&"player_raw"`, `&"enemy_bullet"`, `&"melee"`. `reason` is one of `&"kill"`, `&"shop"`, `&"reload_hold"`, `&"interrupt"`. `target_kind` is the catalog id, or `&"player"`. There is no fifth signal. Shotgun fire and ricochet sparks are not declared.

Call sites emit on the bus node. There is no `publish_*` wrapper. A missing bus skips the announcement. Damage, ammo, and the wave count have already been applied by direct calls.

Emit a hit only when HP actually fell:

- On layer `ENEMY`, `take_damage` returns `bool`. The bullet emits only when that bool is true. The return value is not a release gate.
- `player.take_damage` and `cover.take_damage` stay void. The bullet reads `hp` before and after `call`. It emits only when the value fell. A null return is not "no hit" and does not keep a raw bullet in flight.
- Pierce duplicates still die inside `_hit_ids` and emit nothing. A second bullet on an enemy already at 0 HP emits nothing and still takes the same `release` branch that `queue_free` takes today. An AP bullet in that case still pierces, as it does today.
- Melee emits one `hit_landed` from `runner.gd` after `player.take_damage`, with damage `RUNNER_MELEE_DAMAGE` and source `&"melee"`, only when player HP fell. Position is the player's `global_position`.
- Every cover HP drop emits one `hit_landed` from the bullet, source `&"enemy_bullet"`, target kind `&"column"` or `&"box"`, position from the collision. `cover_destroyed` is emitted from `cover.gd` only when HP reaches 0, before that cover's `queue_free`. On that shot the order is `cover_destroyed`, then `hit_landed`. Chips from 3 to 2 and from 2 to 1 do not emit `cover_destroyed`.
- Player bullets still do not damage cover. An AP bounce and a raw bullet dying on cover are not `hit_landed`.

On a killing enemy blow, `_die` runs inside `take_damage`, so listeners see `enemy_killed` before `hit_landed`. Death order is `add_reserve`, `enemy_died`, `enemy_killed`, `queue_free`. Ammo and the alive count do not depend on a subscriber. `queue_free` only marks the node, so the later `hit_landed` in the same physics frame still has the object.

Raw knockback still runs only when the enemy hit applied, the bullet is the player's, it is not AP, the target has `apply_raw_hit`, and `hp > 0`. The hit signal is after that call. Bullet hit positions use the collision point. Kill positions use the enemy `global_position`.

Reserve sites, after the assignment:

- `add_reserve` emits `&"kill"` with the positive delta. The death call stays `add_reserve(Config.AMMO_PER_KILL)`. The popup stays inside `add_reserve`.
- `spend_reserve` emits `&"shop"` with the negative delta after a successful spend. A refused spend emits nothing. Shop prices stay as they are.
- `_try_start_reload` emits `&"reload_hold"` for the pending ammo moved out of reserve. There is still no HUD popup for that move.
- `_interrupt_with_raw` still requires `reserve > 0`, still spawns first, still refunds pending, then spends 1, and still refuses the whole interrupt when spawn fails or reserve is 0. It emits one `&"interrupt"` whose delta is the net of the refund and the spend. The HUD popup stays `_popup(-1)`. Pending can be greater than 1, so the net and the popup differ. The bus does not drive the popup.

Weapon states stay `READY`, `RELOADING`, and `COOLDOWN`. A failed spawn spends nothing.

#### Pool

`main.gd` creates one child named `BulletPool`, group `bullet_pool`, script `object_pool.gd`, limit `Config.BULLET_POOL_MAX`. The factory makes a `CharacterBody3D`, attaches `bullet.gd`, parents it to the pool, and leaves it parked: process mode disabled, hidden, layer 0, mask 0. The mesh is built once in `_ready`. The weapon and the shooter behavior both acquire from this group. Neither constructs a `CharacterBody3D` for a shot. A missing group makes `_spawn_bullet` return false, spends no round, and does not fall back to a loose body. The build order above is what makes the group exist before the player and the waves.

`acquire` returns a node already set to `PROCESS_MODE_INHERIT` and `visible` true, by calling `pool_activate` on it. The caller then `launch`es before it returns to the engine. `launch` is the only flight-state reset: `_age` returns to 0, `_ricochets` returns to 0, `_hit_ids` clears, and collision exceptions clear. Exceptions clear by `remove_collision_exception_with` on each stored body that is still valid, then by `PhysicsServer3D.body_remove_collision_exception` for any RID still returned by `get_collision_exceptions`. That covers a target already `queue_free`d. `launch` then writes direction, damage, side, layer, and mask, as today.

The tracer is one child. `launch` shows it only when the shot is AP and hides it for a raw or enemy shot. It does not add a second tracer, and release does not free it.

`release` updates the lists immediately, then calls `pool_deactivate` on the node. The bullet schedules the park with `call_deferred` and a use token captured at that moment. The deferred park sets process mode disabled, hides the node, and clears layer and mask, only if `pool_activate` has not since incremented the token. A body acquired again before that idle call stays in use and keeps the layer `launch` wrote. Layer and mask therefore change in the same idle window as today's `queue_free`, after `move_and_collide` has finished the frame's `BULLET_HIT_STEPS`. An AP hit that returns true does not release, so the rest of those steps keep the mask.

`pool_activate` and `pool_deactivate` are the pooled-node contract. `object_pool.gd` does not mention bullet layers. A later decal implements the same two methods on a new child with the same pool script and a new `Config` limit. `acquire` and `release` stay as they are. This stage ships no particle, casing, or decal node.

`BULLET_POOL_MAX` is 32. That sits above this stage's live set: a ready magazine and hunt fire do not run in the same state, hunt runs only while the weapon is `RELOADING`, and wave 3 with the shop magazine still fits once idle bodies are reused. Oldest-first eviction is implemented anyway. At 32 live bullets, the next `acquire` releases index 0 and relaunches that same node at the new muzzle. The deferred park no-ops because activate bumped the token. The other 31 keep flying. Eviction and ordinary reuse both go through `launch`, so the new shot's `_hit_ids` and exception list are empty and it can hit an enemy the previous life pierced.

Active bullets use process mode inherit, so `get_tree().paused` freezes them. The pool and the bus have no process of their own. Spawn calls come from the weapon and the shooter, which already stop when the tree is paused, when the match is not running, and, for the weapon and the spawner, when `shopping` is true. Only the HUD stays `PROCESS_MODE_ALWAYS`.

### Addressed Issues

Accepted from the simplicity critique:

- The pool registry, group `pools`, and the `&"bullet"` id lookup are removed. One `BulletPool` child is the stage 7 pool. A later limit is another child with `object_pool.gd` and another `Config` constant. That reuses the limit API and leaves `acquire` and `release` closed, which is the extension this stage owes later pools.
- `shape_script` is removed. Both shipped cover rows point at `cover.gd` and carry a real `shape` plus the dimensions `_ready` builds. A new cover behavior is a different script on a row, when that behavior exists.
- `WORLD_EVENTS = []` is removed. The event home is one sentence of contract: the stage that adds events adds one constant array in `catalog.gd` beside the enemy, cover, and wave tables. Stage 7 does not allocate it, iterate it, or name its fields.
- `from_player` and `armor_piercing` are removed from `hit_landed`. `source` is the single discriminant: `&"player_ap"`, `&"player_raw"`, `&"enemy_bullet"`, `&"melee"`. `reason` stays on `reserve_changed` so a later listener can tell kill, shop, the silent reload hold, and the interrupt net apart without reading the weapon.
- `publish_*` wrappers are removed. Call sites emit the four signals directly.
- The public `active_count()` is removed. The cap uses the active-list length inside the pool.
- Flight state resets in one place, the start of `launch`. A separate `pool_reset` is not part of release. Release only returns the body to the free list and schedules the park.

Accepted from the edge-case critique, on top of those cuts:

- The shell is the only integrator of `_knock` and `_stagger`, and the only caller of `move_and_slide` and `_die`. The behavior runs only when `_stagger` is 0. One kill is `AMMO_PER_KILL` and one `enemy_died`. Hunt speed and hunt fire interval use the flag the shell computed from group `weapon`.
- `behaviors/runner.gd` and `behaviors/shooter.gd` each preload `config.gd`. The catalog preload does not stand in for that. No `class_name` on the bus, the pool, the catalog, the shell, or the behaviors.
- `cover._ready` uses the row shape and the row HP. Eight covers stay four cylinders and four boxes. `restore` stays `COVER_HP + cover_bonus` and stays silent.
- `acquire` restores `PROCESS_MODE_INHERIT` and visibility before `launch`. `release` does not clear layer, mask, or process mode inside `move_and_collide`. The use token keeps a same-frame relaunch.
- The enemy bool gates only the enemy hit signal. Player and cover keep void `take_damage`. Melee emits. Every cover chip emits a hit. `cover_destroyed` fires only at 0. A raw bullet that strikes a corpse still releases. An AP bullet that strikes a corpse still pierces.
- `release` removes the node from the active order before the deferred park. Index 0 is the oldest in-use body. Idle copies do not count toward the cap, and the factory does not run while a free body exists.
- Exception clearing on `launch` uses the stored nodes and, for a body already queued free, the remaining RIDs. `_hit_ids.clear()` stays beside that.
- The shipped scene grows no spy node. The weapon and the shooter spend a shot only through group `bullet_pool`.

The 12-plus-16 bullet figure is withdrawn as a simultaneous load. Ready fire and hunt fire are different weapon states. 32 remains the cap because it is above this stage once reuse works, and because a full pool must still recycle the oldest. The full-pool path is specified even though a normal playthrough does not enter it: 32 live shots, one more acquire, the oldest stops, the new shot starts at the muzzle.

### Remaining Open Questions

Rejected: pointing catalog rows at `enemy_runner.gd` and `enemy_shooter.gd` and keeping those files as the behavior scripts. Both arrangements can pass a single playthrough. This design keeps the shell because a new enemy with runner movement and different numbers has to be one row, and a new tick has to add one script without pasting `_die`, `add_reserve`, `enemy_died`, `apply_raw_hit`, paint, and the match gate out of `enemy_runner.gd`. That paste is the copy the stage forbids. The edge-case critique keeps the split once stagger has one owner and the behavior files preload `Config`; those are the fixes above, and they are the condition for keeping it. This disagreement stays. The rest of the simplicity cut is incorporated.

Rejected: treating `take_damage`'s return value as the release condition for every target. The bool stays on the shell as the enemy emit gate. Using it on the player or the cover would drop their signals, and using a false return to skip `release` would leave a raw bullet in flight after a corpse hit.

No implementation choice is left open for stage 7. Event-row field names belong to the later stage that adds the array. A fifth signal belongs to the stage that has a new fact. Neither is designed here.

### Final Architectural Summary

Scene-owned bus and one scene-owned bullet pool, plus a dictionary catalog, plus a shell that owns motion and death. `reload_current_scene` frees all of it. No autoload and no `static var`.

Files this stage adds or keeps as the extension surface: `scripts/content/catalog.gd`, `scripts/enemy.gd`, `scripts/behaviors/runner.gd`, `scripts/behaviors/shooter.gd`, `scripts/event_bus.gd`, `scripts/object_pool.gd`. Files a later content stage may edit: the catalog (one row), `config.gd` (new numbers and, when a new pool type arrives, one new limit), `main.gd` (one more pool child), and one new behavior or cover script when the behavior is new. Files that stay closed: `object_pool.gd`, the four signal names and argument lists, and the weapon state machine. `event_bus.gd` gains a signal only when a new fact exists. `enemy_runner.gd` and `enemy_shooter.gd` are deleted so they cannot be copied.

The reload decision stays on the existing rules. Damage, the +2 reserve, and `enemy_died` are direct calls made before any signal. The bus cannot drop them, defer them, or run while the tree is paused. The pool cannot spawn on its own. Enemies still hunt at 5.5 and shoot at 0.75 s during reload, and they still move during the shop.

#### Requirements coverage

Major requirements:

- Enemy types, cover types, wave compositions, and the future event home are data. Runner, shooter, and both cover shapes move onto that data with the same combat numbers. Fulfilled by `catalog.gd`, row-driven `enemy.gd` and `cover.gd`, and the two behavior ticks. The event home is the next constant array in that same file, added by the event stage.
- A new enemy or cover is one data row, plus one script only when the behavior is new, and is never a copy of `enemy_runner.gd`. Fulfilled by row fields the current ticks read, and by deleting the old enemy scripts.
- A signal bus for kills, hits, cover destruction, and reserve changes. Effects subscribe later. Gameplay does not call effect code, and effects do not call weapon or wave logic. Fulfilled by the four signals, zero shipped connections, and direct `add_reserve`, `enemy_died`, and `take_damage` in front of any emit.
- Bullet pooling now, with a limit API later stages reuse for particles, casings, and decals. The limit lives in `config.gd`. A full pool recycles the oldest in-use instance. Fulfilled by `object_pool.gd`, group `bullet_pool`, `BULLET_POOL_MAX`, and the activate/deactivate contract.
- `reload_current_scene` on «Заново» resets HP, ammo, upgrades, covers, and waves. Fulfilled by scene ownership of the bus, the pool, hit-lists, reserve, and `shopping`.
- Weapon rules stay `READY` / `RELOADING` / `COOLDOWN`, AP versus raw, interrupt refunds pending then spends 1, and an empty reserve cannot interrupt. Fulfilled by leaving those branches in place.
- Listed behavior stays: runner melee and hunt, shooter range and fire, cover HP and restore, player bullets not damaging cover, AP bounce, raw death on cover, HUD popups, pause, shop, victory, and defeat. Fulfilled by the single stagger owner, the shape-based cover build, launch-time pierce reset, and the popup staying off the bus.
- Stage 7 only. Fulfilled by three real wave rows, one pool child, no effect node, no fifth signal, and no event array.
- The reload moment stays at least as tense. Hunt numbers are read from the row through the shell's weapon lookup. The pool does not move or spawn while paused.

Minor requirements:

- Where a cut still passes the acceptance test, it is taken: one pool node, no empty event array, no null shape builder, one hit discriminant, no forwarder methods. The shell remains the disputed extra structure, for the "one row, and a script only when the tick is new" rule.
- Signal arguments and row ids are typed `StringName`, `int`, `Vector3`, and `bool` as listed above.

Assumptions that are now decisions:

- New per-type numbers land in `config.gd` and are referenced by the row. Behavior scripts do not hardcode `RUNNER_SPEED` or `SHOOTER_FIRE_INTERVAL` by name.
- `take_damage` returns `bool` only on the enemy shell. Callers that ignore the return keep today's HP changes.
- Kill-then-hit on a lethal shot stays. A buffer that flips the order is not added.
- The HUD popup stays a direct weapon call.
- `BULLET_POOL_MAX` of 32 is a capacity constant. Oldest-first eviction is still the full-pool rule.

All major requirements above are inside the stage 7 constraints. No major requirement is deferred to an autoload.
