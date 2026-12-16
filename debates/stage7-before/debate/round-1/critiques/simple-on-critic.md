## Requirements Check

Major requirements are a concrete stage 7 lock (data, bus, bullet pool, reload reset, unchanged combat) plus the regression oracles this role was given: pause, scene reload, `preload` of Config, the shopping flag, AP pierce, raw knockback, and cover restore.

This file is a gate, and that matches the assignment not to invent a third layout. File paths and signal spelling can stay in the architecture proposals. The gate still mis-states two locks the problem already wrote down.

Reserve changes. The bus must carry reserve changes. The gate names that event "Reserve popup" and limits it to the three `_popup` sites in `weapon.gd`: `spend_reserve`, `add_reserve`, and the interrupt's single `-1`. `_try_start_reload` also writes reserve (`reserve -= _pending`) and deliberately shows no popup; the HUD number drops because `_refresh` reads `reserve`. A bus that skips that write is not the reserve bus. A later effect would have to read the weapon, which the problem forbids. The extra-popup risk is real only if the HUD subscribes. Stage 7 ships no subscriber, and `_popup` already draws `+2` / `-1`.

Oldest instance. The problem says a full pool recycles the oldest instance, and that the same limit API is what later stages reuse for particles, casings, and decals. The gate defines the victim as the in-flight bullet with the greatest `_age`. `_age` is a private field of `bullet.gd`. A decal has no `_age`. Idle-first, then the earliest acquire (index 0), is the reusable rule and matches "oldest instance."

The rest of the gate holds a major requirement and should stay:

- HUD remains the only `PROCESS_MODE_ALWAYS` node. Bus, pool, bullets, weapon, waves, and shop stay inherit. `get_tree().paused` already stops physics for every node, including ALWAYS; it must not be "fixed" with another ALWAYS node.
- Bus and pool are children of the current scene. Autoloads are not freed on scene change in Godot 4.8, and `paused` lives on `SceneTree`, so `hud.gd` still clears it before `reload_current_scene` and `main._ready` clears it again.
- Every new script `preload`s `res://scripts/config.gd`.
- `shopping` stays on the single `waves` node. Enemies and in-flight bullets do not read it.
- A reused bullet matches a new body before it can collide: empty `_hit_ids`, no collision exceptions, `_age` and `_ricochets` at 0, one tracer only when the new shot is AP. `queue_free` is not how a pooled bullet returns.
- Raw `apply_raw_hit` only after damage and only while `hp > 0`. Player bullets still do not damage cover. `restore` heals survivors only.
- Handlers do not apply damage, add ammo, change `_alive`, open the shop, call `end_game`, or `acquire`. One death path.
- Enemies and covers still `queue_free`. Stage 7 pools bullets only.

The copied combat script (melee 25, range 1.3, fire 1.5 s, and the rest) does not add a requirement. Those values already live in `config.gd` and in the problem statement.

## Unnecessary Complexity

- Eviction keyed on `_age`. The pool then knows a bullet field. The limit API stops being one path for later decals and casings. Pause freezes `_age` along with everything else, so age order and acquire order describe the same bullet. The field read adds nothing.
- Two legal HUD wirings: subscribe to the reserve signal, or keep `popup_reserve`, but not both. Stage 7 needs one wiring. The existing direct call is that wiring. Offering the subscription leaves the stage unlocked and is the path to two `+2` labels.
- A second full specification of weapon states, wave counts, and cover HP inside the gate. The oracle table at the top already names the nodes and fields. The later checklists repeat numbers an implementer can drift away from `config.gd`.
- "Reserve popup" as a second name for a bus event. The popup and the bus are different jobs. The popup is `-1` on interrupt. The reserve write on that path is pending refunded, then 1 spent. Binding them together forces either a wrong popup or a bus that hides a real reserve change.

## Simplification Opportunities

- Write the pool rule as the problem wrote it: free instances first; if every slot is in flight, recycle the instance that was acquired first. `launch` is the only place flight state is cleared, because `launch` is the only path that puts a bullet into the world. A second reset function that callers can forget is how a stale hit-list ships. That part of the gate is the simple one. Keep it. Drop the `_age` comparison.
- Lock the HUD: `_popup` stays the direct group call. The reserve signal fires on every reserve write, including the silent pending hold and one net delta for the interrupt. Stage 7 connects nothing to it. A double popup cannot happen, because there is no subscriber.
- Keep the oracle table, the pause/reload/preload/shopping/pierce/knockback/restore bans, and the handler ban. Point the combat checks at the current functions and at `config.gd` instead of restating each constant.
- High-water stays a one-line acceptance check: under waves 1–3 with both shop upgrades, a normal run does not recycle a bullet that has not yet reached `BULLET_LIFETIME`. With current constants that live count is the upgraded mag (`MAG_SIZE + MAG_BONUS` = 8), one interrupt raw, and four shooters at `SHOOTER_HUNT_INTERVAL` across `BULLET_LIFETIME` (4 each), 25. A cap at or above that passes. The check does not need a monitor, a log line, or a bullet-specific eviction key.

## Essential vs. Accidental Complexity

Essential:

- The oracle table (pause, restart, preload, shopping, pierce, raw hit, covers, death order).
- Scene-owned bus and pool, inherit process mode, no autoload, no reparent out of the dying scene on `tree_exiting`.
- Reset-on-`launch`, idle instances used first, `queue_free` forbidden for pooled bullets.
- Synchronous emits. `CONNECT_DEFERRED` and `create_timer()` (its `process_always` default is true) stay off the damage, ammo, spawn, and reload path. That ban is one sentence and prevents a paused tree from finishing a reload.
- Kill and shop stay on their current frames: `enemy_died` only decrements; the shop opens on the wave manager's next tick; `restore` runs before `shopping` is cleared.
- One death path. A shell and a type script that both call `_die` fail the gate. That check is doing real work.
- Cold headless load of `scenes/main.tscn` still sees `Config` through `preload`.
- No new test harness, metrics, or log channel.

Accidental:

- Oldest defined as `max(_age)`.
- HUD subscription permitted in this stage.
- The numeric combat script copied under Testing Strategy.
- Treating the silent pending write as a popup bug rather than as a reserve change the bus is required to carry.

## YAGNI Violations

- A stage 7 HUD subscription. Effects subscribe in later stages. This stage's acceptance is zero subscribers. The XOR rule is a future choice parked in a stage that does not need it.
- Reading `_age` from a generic pool so the gate can describe "oldest" in bullet vocabulary. Acquire order is already the definition.
- Restated melee, shop, and wave numbers. They describe the game that already ships. They are not a new fixture library, and the gate correctly refuses a framework. The duplication is still a second source of truth.

Not YAGNI, do not cut: the `_age` *clear* on launch, the pierce hit-list clear, the ban on pooling covers and enemies, the ban on a second member of `weapon` / `waves` / `hud` / `shop`, and the ban on `PROCESS_MODE_ALWAYS` for the pool. Those are the ways this refactor changes who gets hit and whether «Заново» is still a full reset.

## Over-Engineering Concerns

The gate turns one ordered list into a scan for the oldest bullet by a private timer. That scan is more code than index 0, it couples the reusable limit API to `bullet.gd`, and it still needs the launch reset the gate already requires. Index 0 plus a cap above the live count keeps time-to-kill where it is.

The dual popup design is the same kind of extra. Two implementations that both "pass" mean the next edit can wire the HUD to the bus and leave `_popup` in place. The problem asks for one design that can be implemented without a second debate. The direct call is the one already in `weapon.gd`.

`launch()` as the only arming path is the opposite of over-engineering. A pooled `CharacterBody3D` keeps `_hit_ids` and collision exceptions that `CharacterBody3D.new()` used to throw away. Putting that clear on `launch` is the smallest fix that preserves AP pierce. Keep it as a hard fail if a proposal uses a separate reset the shooter or the weapon can skip.

## Simpler Alternatives

The gate becomes a short list of fails, each tied to a current field:

- Any new node on `PROCESS_MODE_ALWAYS`.
- Bus, pool, bullets, or a shopping flag outside the current scene.
- A script that reads `Config` without `preload("res://scripts/config.gd")`.
- `acquire` of a body that still has `_hit_ids`, a collision exception, a leftover tracer, or `is_queued_for_deletion()`.
- Eviction of any instance other than the earliest one still in flight, after idle instances are used.
- A reserve emit missing from `_try_start_reload`, or a HUD connection added in stage 7.
- A kill handler that opens the shop, calls `end_game`, or acquires a bullet.
- `restore` rebuilding a cover that already `queue_free`d, or a second `_die` on one death.

Signal names and file paths stay where the architecture proposals put them. This file does not need its own spellings.

## Recommended Simplified Direction

Keep the oracle table and the bans that protect pause, reload, pierce, knockback, shopping, and cover restore. Define a full pool as "no idle body left; recycle the earliest acquire." Clear flight state only inside `launch`. Emit every reserve write, and leave `_popup` as the direct HUD call with no subscriber in stage 7. Point combat checks at `config.gd` and the current functions instead of copying their numbers into a second spec.
