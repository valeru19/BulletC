# Edge-Case Critic — Round 1 Proposal

## Overview

Stage 7 is a regression gate, not a third architecture. `simple` and `extend` may differ on dictionaries versus resources and on how wide the seam for stages 8–13 is. Either passes when, and only when, it survives the checks below. If both pass, the decision rule in the problem picks the simpler one. If one breaks pause, reload, the cold `class_name` cache, the shopping flag, AP pierce, raw knockback, or cover restore, it is out.

This proposal locks the invariants the current scripts already implement. It does not add a bus design, a pool design, or effect stubs of its own.

Godot 4.8 facts these checks rest on:

- `SceneTree.paused` stops 2D/3D physics for every node, including `PROCESS_MODE_ALWAYS`. `_process`, `_physics_process`, and input stop unless the node is `ALWAYS` or `WHEN_PAUSED`. Signals still call their handlers on a node that is not processing. ([Pausing games](https://docs.godotengine.org/en/stable/tutorials/scripting/pausing_games.html))
- `Node.queue_free()` deletes at end of frame, after deferred calls. Until then the node is valid, stays in its groups, and can still receive signals. `is_queued_for_deletion()` is the guard. ([Node](https://docs.godotengine.org/en/stable/classes/class_node.html))
- `reload_current_scene()` follows `change_scene_to_node()`: the current scene is removed immediately (`current_scene` is null, `get_tree()` on the outgoing tree is null), and at end of frame the old scene is freed and the new one is added. Nodes that are not under the current scene survive. `paused` lives on `SceneTree` and survives the reload. ([SceneTree](https://docs.godotengine.org/en/stable/classes/class_scenetree.html))
- A signal emission runs its handlers before `emit` returns, in connection order. `CONNECT_DEFERRED` waits until idle. `SceneTreeTimer` from `create_timer()` processes while paused unless `process_always` is set false.

## Components

The oracles are the current nodes, groups, and fields. No new log channel and no test harness.

| Oracle | Where it lives today | What a passing stage 7 still shows |
| --- | --- | --- |
| Pause | `hud.gd` is the only `PROCESS_MODE_ALWAYS` node. Esc toggles `get_tree().paused`. | Bus, pool, bullets, weapon, waves, shop, enemies, and covers stay `PROCESS_MODE_INHERIT`. |
| Restart | `hud.gd` `_on_restart`: `paused = false`, then `reload_current_scene()`. `main.gd` `_ready` sets `paused = false` again. | HP, mag, reserve, upgrades, covers, wave, shopping, and in-flight bullets match a fresh run. |
| Config | Every gameplay script `preload("res://scripts/config.gd")`. `class_name Config` is not how they read it. | Every new script does the same. |
| Shopping | `wave_manager.gd` `shopping`. Weapon and wave spawn return early. Enemies and already-spawned bullets do not read the flag. | The flag stays on the single `waves` node. |
| Pierce | `bullet.gd` `_hit_ids` plus `add_collision_exception_with`. | Both are per flight. A reused body starts a flight empty. |
| Raw hit | `bullet.gd` `_damage_once`: damage, then `apply_raw_hit` only if `hp > 0`. | Same order, same call, only for a player raw bullet. |
| Covers | Group `covers`. `restore` heals members. `queue_free` at 0 leaves the group at end of frame. | Destroyed covers stay gone. Survivors heal to `COVER_HP + cover_bonus`. |
| Death | `add_reserve(2)`, then `enemy_died()`, then `queue_free()`. Shop and victory open on a later wave-manager tick, not inside death. | One death, one `+2`, one decrement. |

Concrete placement forced by the reload rule, without choosing the rest of either architecture:

- Bus and bullet pool are `Node`s created by `main.gd`, parented to the current scene, created before the player, waves, HUD, and shop. Process mode stays inherit. They are not autoloads and not children of root.
- Bullets stay `CharacterBody3D` with `bullet.gd`. Enemies stay `CharacterBody3D` and still `queue_free` on death. Covers stay `StaticBody3D` and still `queue_free` at 0. Stage 7 pools bullets only.
- New limit constants go in `scripts/config.gd`. Existing combat constants stay as they are.
- Groups stay singular for `player`, `weapon`, `waves`, `shop`, and `hud`. `get_first_node_in_group` is tree order. A second node in any of those groups makes the HUD, shop, and death path talk to the wrong one.

Signal contract, whatever the spelling `simple` or `extend` chooses. Four gameplay notifications, emitted synchronously with the default connection flag, after the mutation they describe:

1. Kill — after `add_reserve(Config.AMMO_PER_KILL)` and after `enemy_died()`, before `queue_free()`.
2. Hit — after `take_damage` and after the raw-knockback decision in `_damage_once`.
3. Cover destroyed — after the cover has decided `hp <= 0` and has called `queue_free()` on itself.
4. Reserve popup — at the three call sites that already call `_popup`: `spend_reserve`, `add_reserve`, and the interrupt's single `-1`.

Handlers do not apply damage, add ammo, decrement `_alive`, open the shop, call `end_game`, or acquire a bullet. Effects in later stages subscribe. Stage 7 ships no effect subscriber. The HUD may subscribe to the reserve signal instead of the direct `popup_reserve` call, or keep the direct call. It must not do both, or every kill draws two popups.

## Flow

### Flight reset before a pooled bullet can collide

`bullet.gd` `launch()` is not a recycle reset. It writes direction, origin, `from_player`, `is_ap`, damage, speed, layer, mask, and color. It leaves `_age`, `_ricochets`, `_hit_ids`, collision exceptions, tracer children, and `velocity` on the body. Those fields are harmless only because every shot currently does `CharacterBody3D.new()`.

A pooled launch must make the body match a new node before it can collide:

- `_age = 0`, `_ricochets = 0`, `_hit_ids` empty.
- Every entry from `get_collision_exceptions()` removed.
- Tracer mesh present for an AP shot and absent for raw and enemy shots, with no second tracer added on the next AP launch.
- `velocity` cleared.
- Layer, mask, speed, color, damage, and `from_player` set by the same `launch()` arguments used today. Enemy shots still pass `false`, `SHOOTER_DAMAGE`, `false`, `ENEMY_BULLET_SPEED`.
- The body is not `is_queued_for_deletion()`.

`queue_free()` on a pooled bullet fails the check. The node would stay in the tree until end of frame, still receive signals, then die, and the pool would hand out a freed instance. Release disables processing and the collision shape, hides the body, and keeps it parented to the pool. The next `launch()` is what arms it.

"Pool full" means every instance is already in flight. Free instances are used first. The recycled instance is the in-flight bullet with the greatest `_age`. Recycling it mid-`_resolve_hit` of that same body is a fail, so no kill, hit, cover, or reserve handler acquires a bullet.

Cap check, derived from current constants, not a new combat number. Upgraded mag is `MAG_SIZE + MAG_BONUS` = 8, plus the interrupting raw shot, plus 4 shooters each holding a shot every `SHOOTER_HUNT_INTERVAL` across `BULLET_LIFETIME` (4 each). A cap that recycles a bullet whose age is still below `BULLET_LIFETIME` and that has not resolved a killing impact changes which hits land. Waves 1–3 with both shop upgrades bought must show zero such recycles. A proposal that picks a lower cap has to show the live count never reaches it.

### Death, shop, and victory stay on their current frames

Tree order today: player (and weapon) are added before waves, bullets are added to the current scene later, so a hit this physics frame is visible to the wave manager on the next physics frame. `enemy_died()` only decrements `_alive`. The shop opens in `_physics_process` when the queue is empty and `_alive == 0`. Victory does the same when `wave >= WAVE_COUNT`.

A kill handler that opens the shop or calls `end_game` moves that decision onto the bullet's frame and can run while the hitting bullet is still inside `_resolve_hit`. That fails even if the ammo total is right.

`start_next_wave` keeps this order: refuse when `shopping` is false, `restore` covers, then `shopping = false`, then `wave += 1`, then rebuild the queue, then close the shop. Restore while the flag is still true, so the weapon state machine and the spawner are still frozen.

### Pause and «Заново»

Pause mid-reload, mid-cooldown, mid-stagger, and mid-flight. While paused, mag, reserve, `_reload_elapsed`, `_cooldown`, `_pending`, bullet position, `_age`, stagger time, `shopping`, and enemy count stay put. No spawn, no popup motion, no purchase. Esc still toggles, because the HUD is `ALWAYS`. After unpause, the same reload ratio and the same bullet continue. A  pause long enough to cover `BULLET_LIFETIME` must not expire a bullet that was in the air.

`show_end` and `_on_restart` keep clearing `paused` before `reload_current_scene()`. `main._ready` clears it again. After «Заново» from victory, defeat, and a run that had been paused earlier: `paused` is false, HP 100, mag 6, reserve 12, reload level 0, mag level 0, cover level 0, wave 1, `shopping` false, eight covers at HP 3 on the current positions, no enemies, no live bullets, no leftover tracers.

An autoload bus or pool fails this check. The scene reload does not free it, and `paused` is not stored on the scene. Re-opening the autoload decision requires a reset that actually runs for pool instances, connections, and cached flags. Parenting both nodes to the current scene already gets that from the engine, so the autoload version loses the simplicity rule when both are otherwise equal.

During the reload gap `current_scene` is null. A `tree_exiting` handler that reparents bullets onto a surviving pool pulls the old run into the new one. Exit must not reparent pool members out of the dying scene.

### Cold class cache

`config.gd` keeps `class_name Config`. The accepted decision stands: the first headless run does not see that global. Every new data script, bus script, pool script, and behavior script reads Config through `preload("res://scripts/config.gd")`. The check is a cold headless load of `scenes/main.tscn` that still sees `MAG_SIZE`, `RAW_STAGGER_TIME`, `COVER_HP`, and the new pool limits.

## Trade-offs

The simpler proposal wins when both survive this list. Unused later signals with zero emissions and zero gameplay handlers do not fail `extend`. Missing resource files do not fail `simple`. An empty effect scene that mutates reserve, shopping, or bullet lifetime fails whoever added it.

What this gate will not trade away:

- Synchronous gameplay mutations. A deferred kill makes `+2` and the wave count land on a later idle tick than the HUD read and the next weapon tick see today.
- Bullet-only pooling. Pooling covers makes `restore` heal a recycled body and puts a destroyed cover back on the arena. Pooling enemies makes `queue_free` on death and the `+2` path disagree.
- Direct `shopping` reads each tick. A cached copy on the weapon or the bus desyncs when `start_next_wave` clears the flag, and a cache on an autoload survives «Заново».

## Testability Overview

Verification is a behavior diff against the current run, read from the existing groups and properties. The HUD ammo text, the single floating `+2` / `-1`, the pause overlay, the shop panel, cover color and scale, and `is_running` are the visible oracles. The architecture is testable when those stay on the nodes they are on now, and when bus handlers are not on the path that applies damage or spends ammo.

`launch()` and the death function are the two instrumentation points. If a pool reset is a second function that callers can forget, the stale hit-list bug ships. The reset belongs on the only path that puts a bullet into the world.

## Testing Strategy

Each check is one scenario the implementation has to pass. Levels are just where the assertion sits. No new framework.

### Weapon state machine

- READY / RELOADING / COOLDOWN, with the same transitions.
- Starting a reload stores `pending = min(mag_size - mag, reserve)` and subtracts it from reserve with no floating popup. The HUD number still drops, because `_refresh` reads `reserve`.
- Interrupt requires `reserve > 0` before the pending refund. A reload that emptied reserve cannot interrupt. A successful interrupt refunds `pending` silently, spends 1, shows one `-1`, and enters COOLDOWN.
- Empty mag in READY does not fire. AP shot spends 1 mag and enters COOLDOWN for `FIRE_INTERVAL`.
- Shop open and `is_running == false` both return before the state machine ticks, so a half-finished reload stays at that `_reload_elapsed` across the shop and continues on the next wave.

### AP pierce and raw knockback

- Two full-HP runners in one AP flight: each takes `AP_DAMAGE` (2) once and dies. The same runner is not damaged twice in that flight (`_hit_ids` and the collision exception).
- The next AP shot, from a recycled body, damages a runner the previous flight already hit. Exceptions and `_hit_ids` do not survive `launch()`.
- Raw damage is 1. First raw hit on a runner or shooter staggers for `RAW_STAGGER_TIME` (0.65 s), knockback `RAW_KNOCKBACK` (9) decaying by `RAW_KNOCK_DECAY` (18), color `STAGGER_COLOR`. During stagger the enemy does not melee and does not shoot. Second raw hit kills. The killing hit does not call `apply_raw_hit`, because `hp` is already 0.
- AP never calls `apply_raw_hit`. Enemy bullets never call it.
- One physics frame can resolve up to `BULLET_HIT_STEPS` (4) enemy hits and the bullet stays in flight. A handler that releases on the first hit fails pierce.
- Player AP bounces off cover and world up to `AP_MAX_RICOCHETS` (2), then ends. A bounce still returns out of the hit loop for the rest of that frame (`_resolve_hit` false). Player bullets do not call `take_damage` on cover. Raw dies on cover with no cover damage. Enemy bullets deal `COVER_BULLET_DAMAGE` (1) and then end.

### Enemies, waves, and the shopping flag

- Wave queues stay 6 runners; then 6 runners and 2 shooters; then 8 runners and 4 shooters. Spawn interval, edge inset, and minimum player distance stay the Config values. Shape and script are set before `add_child`, so `_ready` sees the type.
- Runner: straight line, slides on cover (mask world|cover), melee 25 at range 1.3 every 1.0 s, hunt speed 5.5 while `is_reloading()`, death `+2` then `enemy_died()` then `queue_free()`.
- Shooter: walks until range 12, fires every 1.5 s and every 0.75 s while the player reloads, retargets every 0.5 s onto a cover the player is hiding behind or onto the player, bullet damage 8.
- Last enemy's death does not open the shop inside the kill signal. The shop opens on the wave manager's following tick. In-flight enemy bullets keep moving during the shop and can still hit the player. The weapon does not fire or advance reload during `shopping`.
- One death path. A shared base and a type script that both call `_die` produce `+4` and drop `_alive` by 2, and the shop opens while something is still alive.

### Cover restore

- Eight covers, columns at `COVER_COLUMN_POSITIONS`, boxes at `COVER_BOX_POSITIONS`, HP 3, color and mesh scale with HP.
- A cover broken before the shop is absent from group `covers` once the frame ends and does not come back on `restore` or on the next wave.
- Survivors, and only survivors, `restore` to `COVER_HP + cover_bonus`. Buying the cover upgrade (bonus 1) heals survivors immediately and leaves rubble gone.
- `is_column` is set before the cover enters the tree. Setting it after `_ready` builds the wrong mesh.

### Pause, end of run, reload

- HUD stays the only `PROCESS_MODE_ALWAYS` node. Shop stays inherit, so a paused shop cannot spend reserve.
- Bullets, pool, bus, weapon, and waves are inherit. An `ALWAYS` pool ages bullets out during the pause menu because `_physics_process` still runs while the physics server is off.
- `end_game` is not called from the kill signal. The first result sticks (`end_game` returns when `_running` is already false). Bullets already in the air are not released by victory or defeat; `bullet.gd` does not consult `is_running` today.
- «Заново» clears `paused` and reloads. The fresh scene's HP, ammo, upgrades, covers, wave, and bullet count match the list in Flow.

### Data row and a new type

- A new enemy or cover type is one data record plus at most one behavior script. Adding it does not copy `enemy_runner.gd`.
- Stage 7 adds no such type. The runner, shooter, column, and box records reproduce the behaviors above with the current numbers.

## Automation Approach

The quality gate is this list, run once on a cold headless load of `scenes/main.tscn` and once as a scripted play of pause, shop, pierce, raw stagger, cover break, and «Заново». That is the acceptance run the problem already requires. It does not need a new runner, CI job, or fixture library.

A proposal that cannot be checked by reading group properties and the fields named above is not ready to implement. Connection order counts: kill subscribers that do exist must see ammo added before `_alive` drops, because that is the order `_die()` uses today.

## Observability & Monitoring

Stage 7 does not add metrics, traces, or log lines. The HUD already reads `mag`, `reserve`, `is_reloading`, and `reload_ratio` every frame, including while paused, and it already skips popup motion while paused. The shop already reads `reserve`, `reload_level`, `cover_level`, and `mag_level`.

A defect is visible when those reads disagree with the oracles: two popups for one kill, a reserve number that ignores the silent pending refund, a cover scale that returns after `queue_free`, a bullet that fails to damage an enemy the previous flight already recorded.

## Non-functional Testing

Load, security, and compliance suites are outside this stage. The non-functional checks that the problem does state:

- Pause: physics stays off, and only the HUD keeps processing. A ten-second pause does not expire bullets, finish a reload, or decay a stagger.
- Pool pressure: at the live-bullet high-water of waves 1–3, either nothing is recycled early, or the proposal shows the cap is above that high-water.
- Signal timing: handlers that touch gameplay state are immediate. `CONNECT_DEFERRED` and `create_timer()` (whose `process_always` defaults to true) are not on the damage, ammo, spawn, or reload path.
- Reload: no node outside the current scene retains a bullet, a subscriber, or a shopping flag.

## Risks & Limitations

These fail quietly. The totals can look right while the reload decision has changed.

- Stale `_hit_ids` or collision exceptions on a reused `CharacterBody3D`. The next shot phases through an enemy or deals no damage. Instance ids and physics RIDs are free to be reused after `queue_free`, so a long-lived bullet is the dangerous case, not the short-lived one the code has now.
- `_age` or `_ricochets` left intact. The reused bullet expires on the first tick or refuses to bounce.
- A second tracer child every time a recycled body is launched as AP. Raw shots that used to be AP keep the tracer.
- `queue_free()` plus release. The instance receives signals for the rest of the frame and is dead when the pool next hands it out.
- Kill or reserve emitted with `CONNECT_DEFERRED`, or emitted a second time from `tree_exiting`. Ammo and `_alive` move twice, or they move after the HUD has already drawn the frame.
- A reserve signal on the silent pending transfer at reload start or on the interrupt refund. The player sees an extra popup and the interrupt looks cheaper than `-1`.
- Shop or `end_game` moved into the kill handler. The shop opens a frame early, and a handler can recycle the bullet that is still resolving the hit.
- `shopping` copied onto the weapon, the bus, or an autoload. The spawner and the weapon disagree, or the flag survives «Заново».
- In-flight bullets released when the shop opens or when the run ends. A shot that can still kill the player during the shop, or still tick the HP bar after victory, disappears.
- Cover `restore` that respawns missing positions from the data table, or a cover pool that puts a broken cover back in group `covers`.
- Any new node set to `PROCESS_MODE_ALWAYS` so it can "hear" the bus during pause. Its `_physics_process` runs, its timers run, and the physics server still does not move bodies.
- A second member of `weapon`, `waves`, `hud`, or `shop`. `get_first_node_in_group` keeps the first and the real node goes quiet.
- A script that names `Config` without `preload`. The first headless run is the one that breaks.

## Requirements Coverage

### Major requirements

| Requirement | How this proposal locks it |
| --- | --- |
| Behavior of runner, shooter, both cover shapes, weapon states, waves, shop, pause, win, lose, and restart stays the same. | The Testing Strategy checks are the acceptance diff. Combat constants stay in `config.gd` and keep their values. |
| Types live as data. A new enemy or cover is one record plus at most one new behavior script. No copy of `enemy_runner.gd`. | Required outcome. This proposal does not pick the file layout. It fails a layout that still forks the runner script, that double-fires `_die`, or that sets `is_column` / the behavior script after `_ready`. |
| Signal bus for kills, hits, cover destruction, and reserve changes. Effects subscribe later. Gameplay does not call effect code. Effects do not write weapon or wave state. | Four synchronous notifications after the existing mutations. No stage-7 effect subscriber. Handlers are forbidden from damage, ammo, `_alive`, shop, `end_game`, and pool acquire. |
| Bullet pool now. Limit API later stages can reuse. Limits in `config.gd`. Full pool recycles the oldest in-flight bullet. | Reset-on-launch contract, oldest-in-flight rule, high-water check. Enemies and covers still `queue_free`. No particles, casings, or decals. |
| `reload_current_scene` on «Заново» resets HP, ammo, upgrades, covers, and waves. | Bus and pool are children of the current scene. `paused` is cleared before reload and again in `main._ready`. Exit does not reparent bullets out of the scene. |
| No autoload that survives reload unless the decision is explicitly re-opened and a reset is shown. | An autoload bus or pool fails. The current-scene parent passes without reopening the decision. |
| `preload` of Config, because a cold class cache misses `class_name`. | Every new script preloads `res://scripts/config.gd`. Cold headless load is a required check. |
| Pause via HUD `PROCESS_MODE_ALWAYS` and `get_tree().paused`. | HUD remains the only ALWAYS node. Physics stays off. Signals must not mutate gameplay from the pause menu. |
| Weapon rules: READY / RELOADING / COOLDOWN, AP vs raw, interrupt refunds pending then spends 1, empty reserve cannot interrupt. | Dedicated weapon checks, including the silent pending transfer and the pre-refund reserve test. |
| Stage 7 only. | No juice, materials, new enemy types, spread, shotgun, six waves, or shop variety. Extra signals are harmless only while nothing emits them and nothing handles them. |
| Reload tension does not drop. A bus or pool that drops hits, delays damage, or spawns while paused fails. | Pierce reset, synchronous damage, shop-frozen weapon that still leaves in-flight bullets alive, pause that does not age bullets. |

### Assumptions

- Round 1 has no other proposal to score yet. This file is the gate both later proposals have to pass, not a vote for `simple` or `extend`.
- Signal names may differ. The four events, their order relative to the existing calls, and the handler ban are the lock.
- The HUD may keep calling `popup_reserve` directly or move that one call onto the reserve signal. Both pass. Doing both fails.
- The numeric pool cap is new data in `config.gd` and is not a combat-number change. The high-water figure (8 upgraded mag + 1 raw + 16 hunter shots) is an acceptance bound computed from current constants. A lower cap passes only with evidence that a normal run never recycles a live shot.
- «Заново» is the end-screen button in `hud.gd`. The pause overlay does not reload the scene today, and stage 7 does not add that button.
- Enemies do not read `shopping` today, and bullets do not read `is_running`. Preserving both is required, because those are how a shot already in the air can still matter after the shop opens or the run ends.

All major requirements above are covered as acceptance checks. None of them require a third architecture. A proposal that fails one check is not implementable as stage 7, and the other surviving proposal is the one to build. If both survive, build the simpler one.
