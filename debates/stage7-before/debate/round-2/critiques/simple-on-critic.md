## Agreement

I agree with the regression checks in "Checks the passing choices still meet." Those are the stage 7 gate:

- Only the HUD is `PROCESS_MODE_ALWAYS`. Pause does not age a bullet, finish a reload, decay a stagger, spawn, or spend.
- «Заново» clears `paused` and `reload_current_scene` drops the bus, the pool, and in-flight bullets with the scene.
- Every new script preloads `res://scripts/config.gd`.
- `launch` clears pierce memory, RID exceptions, age, ricochets, and the tracer before the body can collide or be seen. Raw knockback runs only when `hp > 0` after damage. Player bullets do not damage cover.
- Idle bodies first, then the earliest live acquire. The body whose hit is on the stack is not handed back. A shot spawned this frame steps once this frame, after the wave tick, so the shop opens on a later tick. Cap 32 stays above the live count of 25.
- Kill, hit, cover destruction, and every reserve write are synchronous. The hit carries a victim and a separate cause. Reserve `reason` includes the silent hold. The HUD is not a subscriber. The interrupt floater stays `-1`.
- The runner tick reads row speed and melee. The shooter tick reads row damage and fire interval. One death grants ammo once. `restore` does not revive a cover that already left group `covers`.

`scripts/catalog.gd` with an empty `EVENTS` array passes that gate. So does keeping `enemy_runner.gd` and `enemy_shooter.gd`, declaring the row fields, and setting `is_column` before `add_child`. So does a pool after the wave node, with enemies inserted in front of it. I agree this file should not invent a third catalog, a third bus, or a third pool.

## Remaining gaps

The rulings table still scores round-1 files. The pass column cannot be implemented from the round-2 proposals, and it contradicts the checklist above.

1. **The bus pass is the previous extend contract.** The table passes `hit_landed(target_kind, damage, world_position, source)` on group `events`, with `player_ap`, `player_raw`, `enemy_bullet`, and `melee`, and `cover_destroyed(kind, world_position)`. It fails `entity_hit(source, position, damage)` with an attacker-only `source`. Round 2 already split the hit. Both architecture files emit `entity_hit` with a victim argument and a separate attacker (`cause` in extend, `source` in mine), group `bus`, `cover_destroyed(position)` only, and causes `&"player_bullet"`, `&"enemy_bullet"`, `&"runner_melee"`. The hold reason in both files is `&"reload_hold"`. The attacker-only payload this table fails is not in either round-2 file. `player_ap` / `player_raw` add a piercing fact after knockback has already run. Check 5 is met by `entity_hit(victim, cause, position, damage)`. That is the contract to pass.

2. **The pool fail is the previous extend parent.** The table fails `scripts/object_pool.gd` created before covers, found through group `bullet_pool`, constant `BULLET_POOL_MAX`. Round-2 extend uses `scripts/pool.gd`, `BULLET_POOL_LIMIT`, a stored reference, and the pool after the wave node, with each enemy inserted at the pool's index. That is the wiring section 3 says passes. Both round-2 acquires return null when the oldest live body is inside its own callback (a pool marker in my file, `pool_in_callback()` in extend). The table says both acquires fail that refusal. Check 4 says the passing pool does not hand that body back. Check 4 is the one that matches the texts. The early parent is not in this round, so it cannot stay as extend's fail.

3. **The lookup fail is the previous shell.** The table fails extend for deleting `enemy_runner.gd` and `enemy_shooter.gd` and spawning `enemy.gd` plus `behaviors/`. Round-2 extend keeps those two scripts, copies named fields onto declared properties, and selects the mesh with `is_column`. The undeclared-field failure is not in that file. The passing lookup is the one both round-2 files wrote.

4. **The flight check is attached to the previous launches.** Section 3 says my `launch` `queue_free`s a tracer that stays visible until end of frame, and that extend hides one tracer without freeing it. Round-2 mine calls `free()` on the tracer before `visible = true`. Round-2 extend sets `visible = true` and `queue_free`s the tracer in the same reset list. The flight sentence already in this file is the right rule: the tracer is gone before the body can be seen, and the bullets are parented after the wave node. Applied to this round, the `queue_free`-while-attached launch is extend's, and it is a one-line fix, not a new pool.

5. **A second catalog path is still marked passing.** Section 1 also passes `scripts/content/catalog.gd` with no event array. Neither round-2 architecture file uses that path. Both use `scripts/catalog.gd` and an empty `EVENTS` array. Leaving the content path open keeps a layout dispute the two designs have already dropped.

`cover_destroyed(position)` is enough. This file already says the position-only signal would pass. Column versus box stays `is_column` on the body. A `kind` of `column` or `box` on the destruction signal is a second encoding, and neither round-2 file emits it.

## What the pass column should name

No merged tree. Name the choices already written this round:

- Data: `scripts/catalog.gd`, including the empty `EVENTS` array.
- Bus: scene-owned `EventBus`, group `bus`, `entity_hit(victim, cause, position, damage)`, `cover_destroyed(position)`, `reserve_changed` with `&"reload_hold"`.
- Pool: `scripts/pool.gd` after the wave node, enemies at the pool's index, stored reference, idle then live index 0, null when that body is in its callback.
- Lookup: `enemy_runner.gd`, `enemy_shooter.gd`, `cover.gd`, `is_column`, one `_die` per body.

The open sentences are the ones extend still has to pin: the enemy-bullet hit on the player, `set_script` before the row writes, erase-then-append on a full-pool recycle, and the tracer removed before the body is shown. Those are gaps in one proposal. They are not a second architecture, and they are not a reason to keep the round-1 names in the pass column.
