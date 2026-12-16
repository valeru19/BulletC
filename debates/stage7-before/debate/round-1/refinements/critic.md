# Edge-Case Critic — Round 1 Refinement

## Revised Testing Strategy

Stage 7 stays a regression gate. This file still does not pick catalog paths, group names, or a pool class. It locks the checks an implementation has to pass, including the payload and tree-order facts round 1 left open. `simple` and `extend` both parent bullets to a pool created before the wave manager, and both leave a reserve event that cannot be told apart from a kill without reading the weapon. Those two facts are now fails. File layout stays with whichever proposal survives the list. If both survive, build the simpler one.

Godot 4.8 facts the checks use:

- `SceneTree.paused` stops the physics server for every node, including `PROCESS_MODE_ALWAYS`. `_physics_process` still runs on a node whose effective mode is `ALWAYS` or `WHEN_PAUSED`. A child left on `INHERIT` takes the parent's effective mode.
- Physics callbacks run in tree order. A node added during the flush is called in that same flush only when its tree position is still ahead of the node currently running. A position already passed waits until the next physics frame.
- `Node.queue_free()` deletes at end of frame. Until then the node stays in its groups and can receive signals. `is_queued_for_deletion()` is the guard.
- `reload_current_scene()` drops `current_scene` immediately and frees that tree at end of frame. Nodes outside it survive. `paused` lives on `SceneTree` and survives the reload.
- A normal `emit` runs its handlers before `emit` returns. `CONNECT_DEFERRED` waits until idle. `SceneTreeTimer` from `create_timer()` runs while paused unless `process_always` is false.

### Oracles

| Oracle | Where it lives today | What still has to be true |
| --- | --- | --- |
| Pause | `hud.gd` is the only `PROCESS_MODE_ALWAYS` node. Esc toggles `get_tree().paused`. | Bus, pool, bullets, weapon, waves, shop, enemies, and covers stay `INHERIT`. Effective mode is what counts: a bullet under an `ALWAYS` parent ages during the pause menu. |
| Restart | `hud.gd` `_on_restart` clears `paused`, then `reload_current_scene()`. `show_end` clears `paused`. `main.gd` `_ready` clears it again. | HP, mag, reserve, upgrades, covers, wave, `shopping`, and in-flight bullets match a fresh run. |
| Config | Every gameplay script `preload`s `res://scripts/config.gd`. | Every new script does the same. `class_name Config` stays, and is not how scripts read it. |
| Shopping | `wave_manager.gd` `shopping`. Weapon and wave spawn return early. Enemies and already-spawned bullets do not read the flag. | The flag stays on the single `waves` node. |
| Pierce | `bullet.gd` `_hit_ids` plus `add_collision_exception_with`. | Both are per flight. `launch` empties them before the body can collide. |
| Raw hit | `bullet.gd` `_damage_once`: damage, then `apply_raw_hit` only if `hp > 0`. | Same order, same call, only for a player raw bullet. The killing hit does not call `apply_raw_hit`. |
| Covers | Group `covers`. `restore` heals members. `queue_free` at 0. | Destroyed covers stay gone. Survivors heal to `COVER_HP + cover_bonus`. `is_column` and hp are set before `add_child`. |
| Death | `add_reserve(AMMO_PER_KILL)`, then `enemy_died()`, then `queue_free()`. Shop and victory open on a later wave tick. | One death, one reserve grant, one decrement. |
| Data row | Runner and shooter ticks still read per-type `Config` constants in `_physics_process`, `_ready`, and the shooter `launch` call. | After spawn, those per-type values are fields on the body, copied from the row, and the tick reads the fields. |

Bus and pool are `Node`s created by `main.gd`, parented to the current scene, process mode inherit, not autoloads, not children of root. The bus has no `_process` and no `_physics_process`, so its sibling index does not move hits. It may be created anywhere under the scene.

The pool's index matters only when bullets are its children. Today's `main._ready` order is covers, player (weapon is its child), waves, HUD, shop. `weapon.gd` and `enemy_shooter.gd` then `add_child` the bullet on `current_scene`, so an already-live bullet sits after `wave_manager` and a hit lands after that tick. Parenting those bodies to a pool created before `wave_manager` runs the hit first, and `_open_shop` or `end_game` then runs on the kill frame. A bullet added by the weapon or a shooter onto that early pool also sits behind the iterator, so its first `move_and_collide` waits a frame.

Passing placements, and only these:

- Bullets stay children of `current_scene`, appended as they are now. The pool tracks the list and does not reparent them.
- Or bullets are children of a pool that is still ahead of the iterator when both the weapon and the shooter spawn. A pool placed after `wave_manager` fixes the weapon and the already-live order. It fails shooter shots while `_spawn` still does `get_parent().add_child`, because that appends the shooter after the pool. The shooter's new bullet, parented back onto the pool, is then behind the iterator.

Reload does not need an early index. Any child of the current scene is freed with it. A `tree_exiting` handler that reparents bullets onto a surviving pool fails.

Bullets stay `CharacterBody3D` with `bullet.gd`. Enemies stay `CharacterBody3D` and still `queue_free` on death. Covers stay `StaticBody3D` and still `queue_free` at 0. Stage 7 pools bullets only. New limits go in `scripts/config.gd`. Existing combat constants stay as they are. Groups stay singular for `player`, `weapon`, `waves`, `shop`, and `hud`.

### Signal contract

Four notifications, synchronous, default connection flag, after the mutation they describe. Stage 7 connects nothing. Names may differ. A payload that drops a required fact fails even if the `emit` is immediate.

1. Kill — after `add_reserve` and after `enemy_died()`, before `queue_free()`. Arguments: the enemy kind, and the position copied at death. On a killing blow, death runs inside `take_damage`, so a listener sees the kill before the hit notification returns. That order is the current call stack. Do not move the shop or `end_game` into the kill to "fix" it.
2. Hit — only after `take_damage` has reduced HP, and after the raw-knockback decision in `_damage_once`. No emit for a pierce repeat, a target already at 0 HP, a player bullet touching cover, or an AP bounce. Arguments: damage, position, victim kind, and a cause. The cause is only the cause (`player_bullet`, `enemy_bullet`, or `runner_melee`). The victim is a separate fact (`runner`, `shooter`, `player`, or `cover`). One field that sometimes names the shooter and sometimes the cover fails. `from_player` and `armor_piercing` may be added. They are not required: knockback has already been applied, and stage 7 has no effect that branches on them.
3. Cover destroyed — when the cover decides `hp <= 0`, with the position copied into the arguments. `queue_free` still runs in that same function before it returns. The emit may precede the free. `restore` emits nothing. Handlers do not `restore`, damage, or respawn. A kind argument may be copied too. Position alone passes, because the node is still valid for the synchronous call.
4. Reserve — every committed reserve write, after the number is stored. `add_reserve` (kill grant), `spend_reserve` (shop), `_try_start_reload` (the silent pending hold), and one net delta for `_interrupt_with_raw` (pending refunded, then 1 spent). Arguments: `delta`, `reserve_after`, and a `reason` that is one of `kill`, `shop`, `reload_hold`, `interrupt`. Without `reason`, an interrupt whose pending is greater than 1 has a positive net and looks like a kill. A subscriber would have to read the weapon to tell them apart, which requirement 3 forbids. Two emits for the interrupt fail. A missing hold fails.

Handlers do not apply damage, add ammo, decrement `_alive`, open the shop, call `end_game`, `restore`, or `acquire`. Gameplay does not call effect code.

HUD wiring is one path. `_popup` stays the direct group call already in `weapon.gd`: `add_reserve` and `spend_reserve` popup the same amount they do now, the pending hold popups nothing, and the interrupt popups `-1` rather than the net. Stage 7 does not connect the HUD to the reserve signal. Connecting it, or connecting it and keeping `_popup`, fails. The interrupt floater would become the net (a gain whenever pending is greater than 1), which changes what the player reads during the reload decision.

### Flight, pool, and frames

`launch` is the only arming path. Before the body can collide or be seen, it matches a new node: `_age` 0, `_ricochets` 0, `_hit_ids` empty, every `get_collision_exceptions()` entry removed, `velocity` cleared, tracer present only for an AP shot and absent for raw and enemy shots, not `is_queued_for_deletion()`. A second reset that `launch` does not repeat fails when a caller can skip it. A tracer left until a deferred free, on a body that is already visible, fails.

`queue_free()` on a pooled bullet fails. Release disables processing and the collision shape, hides the body, and keeps it under the scene that is about to die on reload. The next `launch` arms it. A deferred park must not disable a body that `acquire` already handed out again in that same frame.

Idle instances are used first. If every slot is in flight, the victim is the earliest acquire still in flight (live index 0), then that body becomes the newest. `_age` is not the key. It is private to `bullet.gd`, two bullets fired in one frame share it, and a later decal has none. Pause freezes `_age`, so it does not even disagree with acquire order while the tree is paused. Clearing `_age` inside `launch` stays a flight check. It is not the eviction rule.

`acquire` must not return the body whose `_physics_process` or `_resolve_hit` is on the stack. A handler must not `release` that body either. If the only remaining victim is that body, `acquire` fails the request instead of recycling it. The weapon already treats a failed spawn as "spend nothing." Dropping the hit that is currently resolving fails the stage.

High-water, from current constants, not a new combat number. Upgraded mag is `MAG_SIZE + MAG_BONUS` (8). One interrupting raw can be in the air with that mag. Wave 3 has `WAVE_3_SHOOTERS` (4) shots across `BULLET_LIFETIME` at `SHOOTER_HUNT_INTERVAL`, 4 each, 16. The sum is 25. A fire-rate figure of 12 player bullets assumes an unlimited magazine; the state machine empties the mag first. A cap at or above 25 passes without a trace. A lower cap passes only if a waves 1–3 run with both shop upgrades never recycles a bullet younger than `BULLET_LIFETIME`. Both round-1 caps of 32 pass this check. The check does not need a log channel.

Shop and victory stay off the kill frame. `enemy_died()` only decrements `_alive`. The shop opens in the wave manager's later tick when the queue is empty and `_alive == 0`. Victory does the same when `wave >= WAVE_COUNT`. `start_next_wave` still restores covers before it clears `shopping`.

Pause mid-reload, mid-cooldown, mid-stagger, and mid-flight leaves mag, reserve, `_reload_elapsed`, `_cooldown`, `_pending`, bullet position, `_age`, stagger, `shopping`, and enemy count unchanged. No spawn, no popup motion, no purchase. A pause longer than `BULLET_LIFETIME` does not expire a bullet. After «Заново» from victory, defeat, and a run that was paused: `paused` is false, HP `PLAYER_MAX_HP`, mag `MAG_SIZE`, reserve `START_RESERVE`, upgrade levels 0, wave 1, `shopping` false, the current cover layout at `COVER_HP`, no enemies, no live bullets, no leftover tracers.

### Data row

A catalog that nothing reads fails, even when waves 1–3 look the same. `Node.set` of a key the script does not declare does not change the tick.

After `add_child`, and before the first tick, the runner's speed and melee damage, and the shooter's damage and fire interval, are properties on that body, equal to its row. The tick reads those properties. The shooter `launch` reads the row's damage, not `Config.SHOOTER_DAMAGE`. `_ready` does not overwrite hp, speed, or the melee numbers with the `Config` constant. The same rule applies to every other per-type number the row carries (melee range, melee cooldown, shooter range, hunt interval, retarget interval, colors). Shared rules stay `Config` reads inside the behavior: layers, masks, `RAW_KNOCKBACK`, `RAW_KNOCK_DECAY`, `RAW_STAGGER_TIME`, `AMMO_PER_KILL`, `ENEMY_BULLET_SPEED`, `COVER_BULLET_DAMAGE`.

Cover hp and `is_column` are set from the row before `add_child`. `cover._ready` does not write `Config.COVER_HP` back over the row. Current rows still use that constant, so the arena looks the same. A row the mesh builder ignores fails the check.

One death path. A shell and a type script that both call `_die` grant ammo twice and drop `_alive` by 2. An unknown id spawns nothing and does not increment `_alive`. It is not silently turned into a runner.

Weapon rules stay on the current functions. The gate points at them instead of copying their numbers: READY / RELOADING / COOLDOWN; reload start stores pending and subtracts it with no floater; interrupt requires `reserve > 0` before the refund, refunds pending, spends 1, shows one `-1`; empty reserve cannot interrupt; empty mag in READY does not fire; shop open and `is_running == false` return before the state machine ticks, so a half-finished reload keeps its `_reload_elapsed`.

`CONNECT_DEFERRED` and `create_timer()` stay off the damage, ammo, spawn, and reload path. No new test harness, metrics, or log line. The cold check is a headless load of `scenes/main.tscn` that sees `MAG_SIZE`, `RAW_STAGGER_TIME`, `COVER_HP`, and the new pool limit through `preload`.

### Six checks the implementation must pass

1. Only the HUD is `PROCESS_MODE_ALWAYS`. A pause longer than `BULLET_LIFETIME` does not age a bullet, finish a reload, decay a stagger, spawn, or spend.
2. «Заново» clears `paused` and reloads the scene. HP, ammo, upgrades, covers, wave, `shopping`, and bullets match a fresh run. Bus and pool die with the scene. Nothing reparents them out on the way down.
3. `launch` clears `_hit_ids`, collision exceptions, `_age`, `_ricochets`, and the tracer before the body can collide. Raw knockback runs only when `hp > 0` after damage. The killing hit does not call `apply_raw_hit`. Player bullets do not damage cover.
4. The pool uses idle instances first, then the earliest in-flight acquire. It never hands back the body whose hit is on the stack. Waves 1–3 with both upgrades do not recycle a bullet younger than `BULLET_LIFETIME` unless the cap is at least 25. A shot spawned this frame still moves this frame, and that move is after the wave tick, so the shop does not open on the kill frame.
5. Kill, hit, cover destruction, and every reserve write are synchronous. The reserve payload includes the silent hold and a `reason` for kill, shop, reload hold, and the interrupt net. The HUD is not a subscriber. The interrupt floater stays one `-1`.
6. The runner tick reads row speed and melee damage. The shooter tick and `launch` read row damage and fire interval. One death grants ammo once. `restore` does not bring back a cover that reached 0. Every new script preloads `res://scripts/config.gd`.

## Changes Made

Accepted from both critiques:

- Oldest is the pool's acquire order, live index 0, after idle instances are used. `_age` stays a `launch` reset and is no longer the eviction key. A reusable limit for later decals cannot read a bullet field.
- The reserve bus carries every committed write, including `reserve -= _pending` in `_try_start_reload`. The hold is the write that makes the reload commitment. Treating it as a popup bug was wrong: the HUD number already drops because `_refresh` reads `reserve`, and stage 7 has no subscriber.
- HUD wiring is locked to the direct `_popup` call. The stage-7 subscription option is withdrawn. Doing both, or moving the floater onto the signal, paints the interrupt as the net of the refund and the one-round spend. With an empty magazine that net is positive. The weapon checks already require one `-1`.
- Combat numbers are not restated as a second spec. Checks name the current functions and the `Config` constants. The order constraints (silent hold, interrupt pre-check, pierce clear, kill frame, restore) stay, because those are not copies of a constant.
- `queue_free` is no longer required to precede the cover signal. The position is copied when HP hits 0. The free still happens before that function returns, which keeps "HP 0 leaves the arena."
- `acquire` refuses the body whose physics callback is on the stack, and a handler does not `release` it. The ban in prose does not survive a later subscriber that follows the pool API and ignores the paragraph.
- The data-row requirement is now a read-path check. A catalog that waves 1–3 never consult is a fail, which the old behavior diff could not see.
- The pool-before-waves placement is withdrawn. It contradicts the shop-timing oracle in the same proposal. The bus may still be created early, because it has no physics callback.

Accepted from `extend`, rejected as optional extras:

- `reason` on the reserve signal is required. `delta` plus `reserve_after` cannot separate an interrupt (net often positive) from a kill. That forces a later effect to read the weapon. The four reason literals are the four write sites already in `weapon.gd`.
- Attacker and victim are separate hit facts. `simple`'s single `source` is the shooter for bullets and the cover for a cover chip. That is one field playing both roles, and it will not implement cleanly a second time.
- `armor_piercing`, `from_player`, and a cover `kind` argument are not required. Knockback is already decided before the emit. Position is copied, and the node is alive for the synchronous call. Adding those fields does not fail a proposal. Omitting them does not fail it either. Spelling (`entity_hit` versus `hit_landed`, `position` versus `world_position`) is disputed and is not itself a fail. The decision rule picks the simpler proposal that still carries the required facts.

Rejected:

- "This gate should not lock payloads." Leaving `reason` and the victim off the contract means the next implementer has to reopen the bus. That violates the stage question. File paths and class layout stay outside this file. That part of the simplification stands.
- "Place the pool after `wave_manager`" as a sufficient tree. It fixes weapon shots and already-live bullets. Shooter shots still slip a frame while enemies are appended to `current_scene` after that pool. The oracle is the physics order, not one sibling index.
- Dropping `queue_free` from the cover function, or allowing `restore` to rebuild missing positions. The signal may fire first. The body still has to leave the group at end of frame.
- A third file layout, a shared enemy shell, a bool return on `take_damage`, or an effect stub. Any of those may pass. None of them is required by this gate. A shell that also calls `_die` fails the one-death check whoever introduces it.
- Eviction by `max(_age)`, a stage-7 HUD subscription, and an autoload bus or pool. Same rejects as round 1, now aligned with acquire order and the direct popup.

## Expected Impact

The shop and the victory stay on the wave manager's following tick, and a shot fired this frame still travels this frame, which is the current reload tension. A full pool recycles a body the limit API can name without reading `bullet.gd`, and it cannot recycle the body that is inside `_resolve_hit`, so a later subscriber cannot delete the hit it is decorating. The reserve signal can tell a hold from a purchase from an interrupt without a weapon read, while the floater the player uses to judge the interrupt stays `-1`. A data table that the tick never reads no longer passes the three current waves by accident. Pause, «Заново», pierce, raw knockback, and cover restore stay on the same oracles as the original gate.

## Remaining Gaps

Stage 7 ships no subscriber, so the payload is checked at the `emit` site and on the signal declaration. Nothing in this stage executes a listener. A deferred connection added in a later stage is out of contract, and this stage cannot show that failure in play.

Same-frame order depends on Godot's physics-list walk. The check is one weapon shot and one shooter shot, observed against `wave_manager._physics_process` in the same flush. A review that only reads `_ready` order will miss a pool that reparents after spawn.

The figure 25 is an upper bound (hunt rate counted for the whole bullet life, simultaneous with a full upgraded mag and one raw). The true peak is lower, because shooters hunt only while the player reloads. A cap between the true peak and 25 needs a counted run. A cap of 25 or above does not.

A one-frame tracer ghost is visible only on the frame of the recycle. An assertion at idle, after the deferred free, will not see it.

## Requirements Coverage

| Requirement | How the revised gate locks it |
| --- | --- |
| Runner, shooter, both covers, weapon states, waves, shop, pause, win, lose, and restart stay the same. | Oracles name the current functions and `Config`. Combat constants are not rewritten here and are not copied into a second spec. |
| Types are data. A new enemy or cover is one record plus at most one behavior script. | The tick and the shooter `launch` read the row fields. A dead catalog fails. No copy of `enemy_runner.gd`. This file does not pick the catalog path. |
| Bus for kills, hits, cover destruction, and reserve changes. Effects subscribe later and do not write weapon or wave state. | Four synchronous payloads. `reason` and a separate victim are required so a later effect does not read the weapon or guess which role `source` plays. No stage-7 subscriber. Handlers are forbidden from damage, ammo, `_alive`, shop, `end_game`, `restore`, and `acquire`. |
| Bullet pool now. Limit API later stages reuse. Limits in `config.gd`. Full pool recycles the oldest. | Idle first, then earliest acquire. `launch` resets flight state. `acquire` skips the body on the stack. High-water 25. Enemies and covers still `queue_free`. |
| `reload_current_scene` on «Заново» resets the run. | Bus and pool are children of the current scene. `paused` is cleared before reload and again in `main._ready`. Exit does not reparent bullets out. |
| No autoload that survives reload. | An autoload bus or pool fails. Scene parenting passes without reopening the decision. |
| `preload` of Config. | Every new script preloads `res://scripts/config.gd`. Cold headless load is a required check. |
| Pause via HUD `PROCESS_MODE_ALWAYS` and `get_tree().paused`. | HUD remains the only ALWAYS node. Inherited ALWAYS on a bullet fails. |
| Weapon rules, including interrupt refund-then-spend and the empty-reserve refusal. | Direct `_popup(-1)`, silent hold, pre-refund `reserve > 0` test. The bus carries the net and does not drive the floater. |
| Stage 7 only. Reload tension does not drop. | No juice, new enemies, shotgun, or extra waves. Physics order, pierce reset, and pause-not-aging are the tension checks. |

### Assumptions

- Signal identifiers stay disputed where both payloads carry the required facts. This gate fails a missing fact, not a synonym.
- The numeric pool cap is new data in `config.gd`. 32 passes. The acceptance bound is 25, computed from current constants.
- «Заново» is the end-screen button. The pause overlay does not reload the scene today, and stage 7 does not add that button.
- Enemies do not read `shopping`. Bullets do not read `is_running`. In-flight shots still matter after the shop opens and after the run ends.
- A simpler proposal that adds `reason` and a separate victim, and that keeps bullet physics order, passes. A simpler proposal that omits those facts does not. No third file layout is introduced to carry them.
