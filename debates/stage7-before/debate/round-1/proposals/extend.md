### Architecture Overview

Stage 7 keeps one scene, `scenes/main.tscn`, and keeps building the arena in `scripts/main.gd`. Combat numbers stay in `scripts/config.gd`. What changes is the boundary between a run's facts and the nodes that act on them. `main.gd` creates two scene-owned nodes before the player, covers, and waves: an event bus and a pool registry. Both are ordinary children of the current scene. They are not autoloads, and they hold no `static var` run state.

Godot 4.8 does not free autoload nodes on a scene change (`SceneTree.change_scene_to_file`), and `SceneTree.reload_current_scene` only replaces `current_scene` with a new instance of its packed scene. An autoload therefore survives «Заново» and keeps its variables, because its `_ready` does not run again. A bus or pool on `/root` would keep bullets, hit-lists, and signal targets across restart. Putting both nodes under `main` makes the existing restart path the reset: `scripts/hud.gd` still sets `paused` to false and calls `reload_current_scene`, and the new `main` builds a fresh bus, an empty pool, full HP, starting ammo, no upgrades, restored covers, and wave 1.

The bus announces committed facts. It does not apply damage, grant ammo, or advance waves. The pool stores bullets only in this stage, behind a limit API later stages can register particles, casings, and decals into. Enemy and cover variety live in one catalog of dictionaries. Runner and shooter keep their current behavior by moving onto a shared body plus one behavior script each. No juice, materials, shotgun, barrels, extra enemies, or extra waves are added.

### Key Components and Responsibilities

- `scripts/content/catalog.gd` — constants only, preloaded, no `class_name`, no autoload, no `static var`. Holds enemy rows, cover rows, the three wave rows, and `WORLD_EVENTS` (an empty array). Every combat number in a row is a `Config` constant, not a copied literal. Consumers preload this file the same way they preload `config.gd`, because a cold `class_name` cache is still not relied on.
- `scripts/enemy.gd` — the shared `CharacterBody3D` shell. Owns HP, collision layer `ENEMY`, mask `world|cover`, the body mesh, hunt and stagger colors, `take_damage`, `apply_raw_hit` (knockback 9, decay 18, stagger 0.65 s), and death. Death still calls the weapon's `add_reserve(Config.AMMO_PER_KILL)` and the wave manager's `enemy_died`, then announces the kill, then `queue_free`.
- `scripts/behaviors/runner.gd` — `RefCounted`. The current runner tick, unchanged: straight line, slide by `move_and_slide` against cover, melee 25 at range 1.3 every 1.0 s, hunt speed 5.5 while the player reloads. It does not check the shopping flag; runners already keep moving during the shop.
- `scripts/behaviors/shooter.gd` — `RefCounted`. The current shooter tick, unchanged: walk until range 12, fire every 1.5 s (0.75 s while the player reloads), retarget every 0.5 s onto the cover the player is hiding behind or onto the player, enemy bullet damage 8. Cover damage 1 stays in the bullet's cover branch.
- `scripts/event_bus.gd` — a `Node` named `EventBus`, group `events`, process mode inherit, no `_process`. Declares the four custom signals below and emits them from matching `publish_*` methods. Stage 7 connects nothing to it. Gameplay never references an effect script.
- `scripts/object_pool.gd` — a `Node` with `configure(factory, limit)`, `acquire() -> Node`, `release(node)`, and `active_count()`. Active nodes are an ordered list, oldest at index 0. When `active_count` is at the limit, `acquire` releases index 0 and returns that same node. Released nodes stay parented to the pool.
- `scripts/pools.gd` — a `Node` named `Pools`, group `pools`, created by `main.gd`. Stage 7 registers one id, `&"bullet"`, with `Config.BULLET_POOL_MAX` and a factory that makes a `CharacterBody3D`, attaches the preloaded `bullet.gd`, and parents it to that pool. Later stages add another `register` line here. They do not edit `acquire` or `release`.
- `scripts/cover.gd` — same `StaticBody3D`, group `covers`, layer `COVER`, mask 0. Shape and kind come from the catalog row set before `add_child`. Cylinder and box stay the two built-in meshes, at the current positions, with HP 3, the same color and scale curve, and the same `restore`. An optional `shape_script` on the row is null for both current shapes. `restore` does not emit destruction.
- `scripts/bullet.gd` — same launch, pierce, bounce, and raw-knock rules. `queue_free` becomes a return to the pool. `pool_reset` clears age, ricochets, the AP hit-id list, and `add_collision_exception_with` exceptions, and frees the tracer child. The body mesh is built once.
- `scripts/weapon.gd` — state machine untouched. `_spawn_bullet` asks `pools.pool(&"bullet")` instead of constructing a body. Reserve mutations emit `reserve_changed` after the number is stored. The HUD popup path stays the direct group call.
- `scripts/wave_manager.gd` — shopping flag, shop open and close, cover restore, and victory on `wave >= Config.WAVE_COUNT` stay. The spawn queue is expanded from the catalog. The spawned body is always `enemy.gd`; the row picks the behavior script.
- `scripts/config.gd` — one new constant, `BULLET_POOL_MAX`. No particle, casing, or decal limits yet. No existing combat number changes.
- `scripts/main.gd` — build order after input and the arena: event bus, pools, covers from the catalog, then the player, waves, HUD, and shop as today. `_ready` still clears `paused`.

`scripts/enemy_runner.gd` and `scripts/enemy_shooter.gd` are removed once their ticks live in the two behavior scripts. Leaving them in place would invite the next enemy to be another copy.

Groups in stage 7: the existing `player`, `weapon`, `waves`, `covers`, `shop`, and `hud`, plus `events` and `pools`.

### Data Flow and Interactions

Catalog rows, stage 7:

- Enemy `&"runner"` points at `runner.gd` and at `Config.RUNNER_HP`, `RUNNER_SPEED`, `RUNNER_COLOR`, `RUNNER_MELEE_DAMAGE`, `RUNNER_MELEE_RANGE`, `RUNNER_MELEE_COOLDOWN`, and `RELOAD_HUNT_SPEED`.
- Enemy `&"shooter"` points at `shooter.gd` and at `Config.SHOOTER_HP`, `SHOOTER_SPEED`, `SHOOTER_COLOR`, `SHOOTER_RANGE`, `SHOOTER_FIRE_INTERVAL`, `SHOOTER_HUNT_INTERVAL`, `SHOOTER_DAMAGE`, and `ENEMY_BULLET_SPEED`.
- Cover `&"column"` uses shape `&"cylinder"`, `COVER_COLUMN_POSITIONS`, `COVER_COLUMN_RADIUS`, and `COVER_COLUMN_HEIGHT`. Cover `&"box"` uses shape `&"box"`, `COVER_BOX_POSITIONS`, and `COVER_BOX_SIZE`. Both use `COVER_HP` and a null `shape_script`.
- Waves 1 to 3, in order, expand to the current counts: 6 runners; 6 runners then 2 shooters; 8 runners then 4 shooters. Counts remain `WAVE_1_RUNNERS`, `WAVE_2_RUNNERS`, `WAVE_2_SHOOTERS`, `WAVE_3_RUNNERS`, and `WAVE_3_SHOOTERS`. Spawn interval stays `SPAWN_INTERVAL`.
- `WORLD_EVENTS` is `[]`. Nothing in stage 7 iterates it. The stage that adds random events owns the row keys. This debate does not invent them.

`main.gd` writes `kind`, `shape`, and `shape_script` on each cover before `add_child`, which is the same timing as today's `is_column` assignment, so `_ready` still builds the mesh. The wave manager writes the enemy row on the shell before `add_child`. The shell instances the behavior with `script.new()` and delegates the tick. A row whose behavior is missing is not spawned as a runner.

Custom signals live on the bus node. Godot 4 declares them with `signal` on the script, emits them synchronously with `emit`, and connects them with `connect`. Argument names are part of that declaration. The four signals, and only these four:

- `enemy_killed(kind: StringName, world_position: Vector3)`
- `hit_landed(target_kind: StringName, damage: int, world_position: Vector3, from_player: bool, armor_piercing: bool, source: StringName)`
- `cover_destroyed(kind: StringName, world_position: Vector3)`
- `reserve_changed(delta: int, reserve_after: int, reason: StringName)`

`source` is `&"player_bullet"`, `&"enemy_bullet"`, or `&"melee"`. `target_kind` is the catalog id, or `&"player"`. `reason` is `&"kill"`, `&"shop"`, `&"reload_hold"`, or `&"interrupt"`.

Publish order is fixed so a listener cannot see a lie:

- A hit is announced only after `take_damage` has actually reduced HP. `take_damage` returns `bool` for that, and callers that ignore the return keep today's numbers. Pierce duplicates still die inside the bullet's hit-id list and emit nothing. A second bullet striking an enemy already at 0 HP emits nothing.
- On a killing blow the shell's `_die` runs inside `take_damage`, so listeners see `enemy_killed` before `hit_landed`. That order is accepted. Emitting the hit first would also announce hits that `take_damage` then rejects.
- Death commits gameplay before the announcement: `add_reserve`, then `enemy_died`, then `enemy_killed`, then `queue_free`. Ammo and the wave count do not depend on a subscriber.
- A destroying enemy shot emits `cover_destroyed` from `cover.gd` before `queue_free`, then the bullet emits `hit_landed`. `restore` between waves does not emit `cover_destroyed`.
- Player bullets still do not damage cover. An AP bounce and a raw bullet dying on cover are not `hit_landed`. They remove no cover HP today, and calling them hits would tell a later decal that the cover took damage.
- Raw knockback still runs only when the hit applied, the bullet is the player's, it is not AP, the target has `apply_raw_hit`, and HP is still above 0. The signal is after that call.

Reserve sites, after the assignment:

- `add_reserve` emits `&"kill"` with the positive delta. The current call from death stays `add_reserve(Config.AMMO_PER_KILL)`. An optional reason argument defaults to `&"kill"`.
- `spend_reserve` emits `&"shop"` with the negative delta. Shop prices and the success check stay as they are.
- `_try_start_reload` emits `&"reload_hold"` for the pending ammo moved out of reserve. There is still no HUD popup for that move.
- `_interrupt_with_raw` still refunds pending, then spends 1, and still refuses the interrupt when reserve is 0. It emits one `&"interrupt"` whose delta is the net of those two assignments. The HUD popup stays `_popup(-1)`, not the net. Pending can be greater than 1, so the net and the popup differ on purpose. The bus must not drive the popup.

Weapon states stay `READY`, `RELOADING`, and `COOLDOWN`. A failed spawn still spends nothing: `_spawn_bullet` returns false if the pool is missing or the aim vector is degenerate, and only then does the caller skip the mag decrement or the interrupt spend.

The pool's `acquire` returns a hidden, disabled node. `launch` fills direction, damage, side, layer, and mask before the next physics frame. `release` calls `pool_reset`, sets `process_mode` to disabled, clears layer and mask, and hides the node. Active bullets use process mode inherit, so `get_tree().paused` freezes them. The pool and the bus have no process of their own, and neither uses `PROCESS_MODE_ALWAYS`. Only the HUD keeps that mode, for Esc. Spawn calls come from the weapon and the shooter, which already stop when the tree is paused, when the match is not running, and, for the weapon, when `shopping` is true.

`BULLET_POOL_MAX` is 32. A player bullet lives 3.0 s and the weapon fires every 0.25 s, so at most 12 player bullets are in flight. Wave 3 has 4 shooters; while the player reloads they fire every 0.75 s, which is 16 enemy bullets over a 3.0 s life. 12 plus 16 is 28. The extra 4 slots cover a spawn on the same frame another bullet expires. Oldest-first eviction is implemented, and current rules should not reach it. Eviction still goes through `pool_reset`, so a recycled bullet does not keep the previous target's instance id or collision exception.

Later effects, when they exist, find group `events` in their own `_ready` and connect with the default flags. `CONNECT_DEFERRED` is out of contract: a deferred callback can run after the node is queued free, and it can run on a later idle frame after pause. Listeners do not call `add_reserve`, `spend_reserve`, `enemy_died`, `take_damage`, or `pool.acquire`. Stage 7 ships no listener and no effect script.

### Architectural Patterns and Rationale

This is a scene-owned observer plus a data table plus a strategy script, in one Godot tree. It is not a network of services, and it does not split the run across autoload singletons.

The observer fits because Godot signals are already a synchronous callback list on a specific object. A `signal` declared on `event_bus.gd` gives later juice a stable name and a typed argument list without the weapon storing effect node paths. Four named signals are the contract. A single untyped `event_raised(id, dictionary)` bus would force every later subscriber to parse a bag, and it would hide a missed kill inside a typo. Adding a fifth fact later is a new `signal` line on this same node, which extends the bus. Replacing it, or routing gameplay through it, would be a rewrite. That fifth signal is not declared now, so stage 7 does not carry an unused stub for shotgun fire or ricochet sparks.

The catalog is dictionaries inside a preloaded script because the stage text allows dictionaries or resources, and the hard constraint bars external assets. A `.tres` database would also be another `class_name` on the cold-cache path. A dictionary row can hold a preloaded behavior script literal. A new enemy whose movement is already runner or shooter is one new row, with any new numbers added as `Config` constants because that file remains the only number table. A new kind of movement is that row plus one new behavior script. Nothing copies `enemy_runner.gd`. The same rule covers covers: a new cylinder or box layout is one row; a shape that is neither is one row whose `shape_script` is a preloaded builder. `WORLD_EVENTS` is the empty slot a later event row occupies. Stage 7 does not schedule it.

The pool is a reusable ring, not a bullet manager. Bullets are the only registration because this stage's acceptance is bullets, with the limit pattern left in `config.gd` and in `register`. Particles, casings, and decals get a new `Config` constant and a new `register` call in the stage that introduces them. `object_pool.gd` stays.

No autoload, and no `static var` for pool contents, hit-lists, shopping, reserve, or bus connections. Godot 4.8's own guidance is that `static var` shares state across instances and is the usual substitute for an autoload. That state would also survive `reload_current_scene`. Run state stays on nodes that the scene reload frees.

### Non-Functional Considerations

#### Scalability and Performance

The load this design has to survive is the current match, not a server fleet. The hot path is still the bullet's `move_and_collide` loop, four substeps per physics frame, now on a reused body instead of a new mesh per shot. The first 32 bullets pay for their mesh once. After that, `acquire` is an array pop. Thirty-two is enough that oldest-first eviction stays off the normal path, so the pool does not delete a live round and change time-to-kill.

Signals are direct calls on the same frame. With zero listeners they cost one null group lookup at the publish site. Lookups use the existing group pattern, not a per-shot tree walk. The catalog is read when a wave composes and when a cover is built, not per physics frame.

The pause boundary is the scaling constraint that matters. A pool that ticked while `paused` is true would keep moving bullets and could keep spawning. Inherit mode plus "spawn only from pausable weapon and shooter code" keeps the paused tree frozen. The HUD, which is `PROCESS_MODE_ALWAYS`, does not call the pool.

#### Security

There is no account, network session, or save file to protect. The integrity boundary is the run. Autoload or `static var` state would let HP, ammo, upgrades, or a live hit-list outlive «Заново», which would soften the reload decision this stage is required to keep tense. Scene ownership is what prevents that leak. Effect code is not given a way to call weapon or wave methods through the bus; the bus only emits. Pause cannot be bypassed by the bus or the pool, because neither is `PROCESS_MODE_ALWAYS` and neither spawns on its own.

#### Maintainability and Evolvability

A later enemy or cover does not fork the death, ammo, or wave-count path; those stay on the shell and on `cover.gd`. A later effect does not get a parameter added to `weapon.gd`; it connects to a signal whose arguments already include kind, source, and reason. A later decal cap does not fork the bullet free-list; it registers another pool. The files that stay closed for those extensions are `object_pool.gd`, the signal names and argument lists, and the weapon state machine.

The files a later content stage may edit are `catalog.gd` (one row), `config.gd` (new numbers and a new pool limit), `pools.gd` (one `register` line), and, only for a new behavior or a new cover shape, one new script. `event_bus.gd` grows a signal only when a new fact is required. Stage 7 does not pre-build those facts.

`scripts/enemy_runner.gd` and `scripts/enemy_shooter.gd` go away so the next type cannot be produced by copying them. Shared paint, death, and knockback live once on `enemy.gd`.

#### Operational Concerns

Restart stays observable as a full scene replacement. After «Заново», the new bus has no connections, the pool's active list is empty, weapon reserve is `START_RESERVE`, wave is 1, `shopping` is false, and covers are rebuilt at HP 3. No reset method is required, and none is added, because there is no surviving object to reset. If a future change introduces an autoload, this decision has to be reopened with an explicit reset on reload; this design does not do that.

Headless and first-run safety stay on the preload path. `main.gd`, the wave manager, the shell, the bullet, the weapon, and the catalog preload `config.gd`. The catalog preloads the two behavior scripts with string literals. The pool factory preloads `bullet.gd`. Nothing discovers those scripts with a bare `class_name` lookup.

Failure is local. A missing bus skips the announcement and still applies the damage, the ammo, and the wave count. A missing bullet pool makes `_spawn_bullet` return false and the state machine spends no round. An unknown enemy id is not silently turned into a runner.

#### Regulatory/Compliance (if applicable)

Not applicable.

### Key Challenges and Trade-offs

The bus must not become the gameplay path. Routing "kill grants 2 ammo" through a subscriber would let an effect reach into the weapon, and a missing subscriber would drop the reward that makes reload tense. Gameplay therefore stays as direct calls. The cost is two ways to observe a kill: the wave manager is called, and the bus is told. Stage 7 accepts that duplication so the wave count cannot depend on juice.

On a killing blow, `enemy_killed` is emitted before `hit_landed`. Reversing that without also announcing rejected hits needs a buffer inside the bullet. The buffer is more machinery than this stage should add. Later juice has to tolerate kill-then-hit for the killing shot.

Interrupt reserve changes do not match the HUD popup. The popup is −1. The reserve delta is pending refunded minus 1. Binding the popup to `reserve_changed` would show the wrong number and would also pop up the silent reload hold. The HUD call stays in the weapon. The signal is there so a later subscriber can filter on `reason`.

The pool can, at 32 live bullets, delete the oldest shot early. That is the required full-pool rule, and it would change a hit if a later stage raised the fire rate without raising the constant. Thirty-two is set from today's intervals so this stage does not trip it. Recycling still clears the hit-id list and collision exceptions; forgetting either would make an AP bullet skip a target it hit in a previous life, or pass through it.

Runner and shooter behavior scripts are a real split, not a rename. The shared shell has to gate on `_match_running` and must not grow a new `shopping` check, or enemies would freeze in the shop when they do not freeze today. Behavior code keeps using the shell's tree to find the `player` and `weapon` groups, as the current scripts do.

`WORLD_EVENTS` and `shape_script` are seams, not content. Both are empty for every row this stage ships. They earn their place because the alternative is editing a `match` in `cover.gd` or inventing a second catalog when events arrive. They do not spawn, tick, or load a resource.

Dictionaries are weaker than a typed Resource if a row omits a key. The shell and the wave composer treat a missing behavior or an unknown id as a failed spawn, not as a runner fallback. That keeps a bad row from quietly changing wave 2.

### Optional: Technology Choices

- Godot 4.8, GDScript, explicit static types. No C#.
- Custom signals on a `Node` script, per the engine's signal contract: `signal`, synchronous `emit`, `connect` ([Using signals](https://docs.godotengine.org/en/stable/getting_started/step_by_step/signals.html), [Signal](https://docs.godotengine.org/en/stable/classes/class_signal.html)).
- `reload_current_scene` replaces `current_scene` only ([SceneTree](https://docs.godotengine.org/en/stable/classes/class_scenetree.html)). Autoloads are children of root and are not freed on scene change ([Autoloads versus regular nodes, Godot 4.8](https://docs.godotengine.org/en/4.8/tutorials/best_practices/autoloads_versus_regular_nodes.html)).
- One new config constant: `BULLET_POOL_MAX: int = 32`.
- No new autoload entry, no `project.godot` autoload, no `.tres`, no `class_name` on the bus, pool, or catalog.

### Requirements Coverage

Major requirements:

- Enemy types, cover types, wave compositions, and future event types are data, and the current runner, shooter, and two cover shapes move onto that data without a combat change. Fulfilled by `scripts/content/catalog.gd` plus `enemy.gd`, `behaviors/runner.gd`, `behaviors/shooter.gd`, and catalog-driven `cover.gd`. Numbers remain the existing `Config` constants.
- A new enemy or cover is one data row, plus one behavior or shape script only when the behavior is new, and is never a copy of `enemy_runner.gd`. Fulfilled by the row's preloaded script reference and by deleting the old enemy scripts after the move.
- A signal bus for kills, hits, cover destruction, and reserve changes. Effects subscribe later. Gameplay does not call effect code, and effects do not call weapon or wave logic. Fulfilled by the four signals on the scene-owned `EventBus`, with gameplay committed before `publish_*`, and with zero subscribers in this stage.
- Bullet pooling now, with a limit API later stages reuse for particles, casings, and decals. Limits live in `config.gd`. A full pool recycles the oldest instance. Fulfilled by `object_pool.gd`, the `&"bullet"` registration in `pools.gd`, and `BULLET_POOL_MAX`.
- `reload_current_scene` on «Заново» resets HP, ammo, upgrades, covers, and waves. Fulfilled by keeping all of that state, plus the bus and the pool, on the current scene, with no autoload and no `static var`.
- Weapon rules stay `READY` / `RELOADING` / `COOLDOWN`, AP versus raw, interrupt refunds pending then spends 1, and an empty reserve cannot interrupt. Fulfilled by leaving those branches in place and only changing how a bullet node is obtained and how a reserve fact is announced.
- Behavior listed in the stage text stays: runner melee and hunt, shooter range and fire, cover HP and restore, player bullets not damaging cover, AP bounce, raw death on cover, HUD popups, pause, shop, victory, and defeat. Fulfilled by moving those branches rather than rewriting them, and by keeping the HUD popup call off the bus.
- Stage 7 only. No juice, materials, new enemies, spread, shotgun, six waves, or shop variety. Fulfilled by an empty `WORLD_EVENTS`, a single pool id, and no effect node.
- The reload decision stays at least as tense. The bus cannot drop or defer damage, and the pool cannot spawn or move while the tree is paused. Damage, ammo, and wave counts stay synchronous calls on the owner.

Minor requirements:

- Prefer the simpler design when both pass. This proposal spends extra files on the behavior split, the pool registry, and the empty event slot so stages 8–13 do not rewrite the bus or the pool. It does not spend them on Resources, autoloads, or effect stubs.
- Explicit static types. Signal arguments, pool returns, and catalog ids are typed `StringName`, `int`, `Vector3`, and `bool` as listed above.

Assumptions:

- A future enemy's new numbers still land in `config.gd`. The "one data row" rule forbids copying an enemy script; it does not allow combat literals to bypass `config.gd`.
- `WORLD_EVENTS` row keys belong to the later stage that adds events. Stage 7 only reserves the empty array.
- `take_damage` may return `bool` so the bus can skip a hit that changed no HP. Callers that ignore the return behave as they do now.
- `BULLET_POOL_MAX` of 32 is a capacity choice derived from current fire intervals and lifetimes, not a combat stat. Eviction is still oldest-first if a later stage exceeds it.
- Kill-then-hit order on a lethal shot is acceptable because the alternative announces hits that were not applied.
- The HUD popup stays a direct weapon call. `reserve_changed` is not wired to it in this stage, because interrupt net-delta and popup −1 are different numbers.

All major requirements above are addressed inside the stage 7 constraints. No major requirement is left unimplemented or deferred to an autoload.
