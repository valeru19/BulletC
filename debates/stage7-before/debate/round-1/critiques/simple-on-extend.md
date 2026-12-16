## Requirements Check

Major requirements are the stage 7 locks: data for enemies, covers, waves, and future event types; a new type is one row plus at most one new script and never a copy of `enemy_runner.gd`; a bus for kills, hits, cover destruction, and reserve changes with no effect code in this stage; a bullet pool whose limit lives in `config.gd` and whose full state recycles the oldest instance, reusable later for particles, casings, and decals; `reload_current_scene` still resets the run; weapon rules and combat behavior stay as they are.

`extend` covers every major requirement. The catalog, the four signals, scene-owned nodes, `preload` of `config.gd`, and oldest-at-index-0 eviction are what do that work. Godot 4.8 does not free autoloads on a scene change, and a `static var` lives on the loaded script rather than on the scene, so parenting the bus and the pool to the current scene is the requirement, not extra structure.

These parts do not carry a major requirement:

- `scripts/pools.gd`, the `&"bullet"` id, and `pool(&"bullet")` on every shot. `object_pool.gd` already is the limit API (`configure`, `acquire`, `release`, oldest at index 0).
- `scripts/enemy.gd` plus `RefCounted` `behaviors/runner.gd` and `behaviors/shooter.gd`, and deleting `enemy_runner.gd` and `enemy_shooter.gd`. A catalog row that points at the script already on the body meets "one row, and a new script only when the behavior is new."
- `WORLD_EVENTS = []`, which no stage 7 code reads.
- `shape_script` left null on both cover rows.
- `from_player` and `armor_piercing` beside `source` on `hit_landed`.
- `publish_*` wrappers and `active_count()` with no caller in this stage.

No simplification below drops a major requirement. Direct `add_reserve`, `enemy_died`, and `take_damage` stay. The bus still only announces.

## Unnecessary Complexity

- Two pool nodes for one bullet list. `main.gd` builds `Pools`, `Pools` builds an `object_pool`, and the weapon looks up group `pools` and then the id `&"bullet"`. Stage 7 has one pooled type. A second lookup on the shot path buys a registry for particles, casings, and decals, which this stage is forbidden to add.
- A shared `CharacterBody3D` shell plus two strategy objects, replacing scripts that already tick. `enemy_runner.gd` and `enemy_shooter.gd` each already grant ammo and call `enemy_died` inside their own `_die`. Moving that into `enemy.gd` while the tick lives on a `RefCounted` creates a second place that can call `_die`. One extra call is `+4` reserve and a wave count that drops by two. The acceptance test is one death, `+2`, one decrement.
- `shape_script` on every cover row, always null, and a branch in `cover.gd` that stage 7 never takes. Column and box are already `is_column` before `add_child`.
- `WORLD_EVENTS` as an empty array. The problem says to leave a place a later event row can occupy, and it also says not to design random events. The place is `scripts/content/catalog.gd`. An unread `[]` is a stub.
- `hit_landed(target_kind, damage, world_position, from_player, armor_piercing, source)`. `source` is already `&"player_bullet"`, `&"enemy_bullet"`, or `&"melee"`. `from_player` repeats that. AP versus raw is a fact of the player shot, so it belongs in that one discriminant (`&"player_ap"` / `&"player_raw"`), not in two more booleans.
- `publish_*` methods that only forward to `emit`, and `active_count()` with nothing in stage 7 reading it.

## Simplification Opportunities

- One pool node, group `bullet_pool`, script `object_pool.gd`, created by `main.gd`. `setup(limit, factory)`, `acquire`, `release`. Limit is `Config.BULLET_POOL_MAX`. A later decal pool is another node with the same script and another `Config` constant. `acquire` and `release` stay untouched. That is the reusable limit API.
- Catalog rows point at `enemy_runner.gd`, `enemy_shooter.gd`, and `cover.gd`. Properties from the row are set before `add_child`. The two enemy files stay the behavior scripts. A new movement is a new script on a new row. Nothing copies `enemy_runner.gd`, and nothing has to delete it to make that true.
- Cover rows carry `shape` (`&"cylinder"` or `&"box"`) and the position arrays already in `Config`. A cover whose behavior is not column-or-box is a different script on that row, the same rule as enemies. No null builder field.
- State the event-row home in one sentence: a later event stage adds one constant array in `catalog.gd`. Do not allocate the array now.
- `hit_landed(target_kind, damage, world_position, source)` with one `source` value. Keep `reason` on `reserve_changed`. Kill, shop, the silent reload hold, and the interrupt net are four different writes in `weapon.gd` today. Effects are not allowed to read the weapon to tell them apart.
- Clear `_age`, `_ricochets`, `_hit_ids`, and collision exceptions at the start of `launch`, which already runs on every shot. `release` only parks the body (no physics, hidden, layer and mask 0). A separate `pool_reset` is a second call the next edit can skip, and a skipped clear changes which AP hits land.

## Essential vs. Accidental Complexity

Essential, keep:

- Dictionary catalog of `Config` constants, preloaded, no `class_name`, no autoload.
- Bus and pool as children of the current scene, process mode inherit, no `_process`. `reload_current_scene` frees them. `main._ready` still clears `paused`.
- Four synchronous signals, zero connections in stage 7. Gameplay still calls `add_reserve`, `enemy_died`, and `take_damage` itself.
- Emit a hit only after HP actually changes. Pierce duplicates and a second hit at 0 HP stay silent. Raw knockback still runs only when that hit applied, the bullet is the player's, it is not AP, and `hp > 0`.
- Full pool recycles index 0. `BULLET_POOL_MAX` of 32 sits above the live count of this stage (upgraded mag 8, one interrupt raw, four hunters at 0.75 s over a 3 s life). Eviction stays implemented and off the normal path.
- `reason` on reserve changes, including the pending hold in `_try_start_reload`, which changes reserve and shows no popup. `_popup` stays a direct HUD call.
- Kill announced from inside the existing death path before `queue_free`. A buffer to flip kill-then-hit order is more machinery than this stage needs.

Accidental, introduced by this proposal:

- The pool registry and the string id.
- The shell / strategy split and the deletion of the two working enemy scripts.
- The null `shape_script` and the empty `WORLD_EVENTS` array.
- Overlapping hit discriminators, `publish_*`, and `active_count`.

## YAGNI Violations

- `pools.gd` exists so stages 8–13 can add a `register` line. Those stages are out of scope. Another instance of `object_pool.gd` is the extension that does not rewrite `acquire`.
- `WORLD_EVENTS` and a null `shape_script` are content slots for rows this stage must not ship. The catalog file is the slot.
- `active_count()` has no stage 7 reader.
- The refusal to declare a fifth signal for shotgun fire or ricochet sparks is the right cut. Leave that refusal in place.

## Over-Engineering Concerns

The registry is a service map in front of a single list. Every shot pays an id lookup so a later particle pool can be a dictionary entry. A second child node does the same job with the group lookup this project already uses for `weapon` and `waves`.

The behavior split is a strategy pattern for two ticks. It also moves death, paint, and knockback onto a new type that both ticks must remember not to call. `enemy_runner.gd` already does not read `shopping`; a new shell that adds that check would freeze runners in the shop. Keeping the current scripts keeps that accident off the table.

`take_damage` returning `bool` is a small, justified change so the bus does not announce a hit that changed no HP. Callers that ignore the return keep today's numbers. That one stays.

## Simpler Alternatives

Same bus, same catalog file, same oldest-first pool, fewer nodes:

- `scripts/content/catalog.gd` — enemy rows, cover rows, three wave rows. Scripts on the rows are the current `enemy_runner.gd`, `enemy_shooter.gd`, and `cover.gd`.
- `scripts/event_bus.gd` — the four signals, `emit` at the existing mutation sites, group `events`.
- `scripts/object_pool.gd` — one `BulletPool` child. Later limits are new constants and new nodes, not a registry.
- `config.gd` — `BULLET_POOL_MAX` only.
- Flight state resets inside `launch`. Park happens in `release`.

`enemy.gd`, `behaviors/`, and `pools.gd` do not need to exist for the acceptance test.

## Recommended Simplified Direction

Ship the catalog, one scene-owned bus, and one scene-owned bullet pool. Point rows at the scripts that already implement runner, shooter, and cover. Emit four typed signals after the current mutations, with one `source` discriminant and a `reason` on reserve writes, and connect nothing. Recycle the oldest pooled body by list order, and reset pierce state inside `launch`. Leave event rows, extra pool ids, and new behavior scripts for the stage that has a row to put there.
