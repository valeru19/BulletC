## Agreement

I agree with this proposal. It is the same stage 7 shape as mine: three new scripts, no shell, no autoload, no second scene.

Closed with this file:

- `scripts/catalog.gd` holds `ENEMIES`, `COVERS`, `WAVES`, and an empty `EVENTS` array. Stage 7 does not iterate `EVENTS`. There is no `scripts/content/` directory.
- Rows point at `enemy_runner.gd`, `enemy_shooter.gd`, and `cover.gd`. The tick reads declared row fields. `kind` does not select a branch. Cover shape stays `is_column`, set with `hp` and `_max_hp` before `add_child`. One `_die` per body. An unknown id does not increment `_alive`.
- The bus is a scene child in group `bus`, process mode inherit, four synchronous signals, zero connections in `scenes/main.tscn`. `entity_hit` carries a victim and a separate attacker. `cover_destroyed` is the copied position. `reason` includes `&"reload_hold"`. Emit runs after the write, and only when `hp` or reserve actually changed. `take_damage` stays void. Kill order stays `add_reserve`, `enemy_died`, `enemy_killed`, `queue_free`, then the hit. `_popup(-1)` stays the direct HUD call. The interrupt signal carries the net.
- `scripts/pool.gd` is created after the wave node. Bullets are its children. Each enemy is inserted at the pool's index. Callers hold the reference `main.gd` stored. Idle bodies, then `_live` index 0, cap `Config.BULLET_POOL_LIMIT` of 32. The body whose `_physics_process` is on the stack is not recycled, and `release` of that body changes nothing. A failed acquire spends nothing. «Заново» is still `reload_current_scene`, and the bus and the pool die with the scene.

`cause` and my `source` are the same argument. The literals are `&"player_bullet"`, `&"enemy_bullet"`, and `&"runner_melee"`. Bullet-hit positions as the collision point are fine. Lock the attacker argument as `cause`. I will use that spelling.

## Remaining gaps

1. **Enemy bullet on the player has no emit site.** `_resolve_hit` damages the player in the `not from_player` and `LAYER_PLAYER` branch, through `_damage_once`, then retires. The call-site list emits `entity_hit` for a runner or shooter, for runner melee, and for a cover chip. It never emits victim `&"player"` with cause `&"enemy_bullet"`. The overview allows that victim. The bullet path does not. Add it beside the other bullet hit: after `take_damage`, only when player `hp` fell, position the collision point, damage the shot's damage. A pierce repeat and a player already at 0 emit nothing.

2. **Row fields are written before `add_child`, and the text never says they are written after `set_script`.** Current `_spawn` already calls `set_script` on a bare `CharacterBody3D` before `add_child`. A `set` of `hp`, `speed`, or `fire_interval` before `set_script` does not land: those properties are not on the bare body, and `_ready` still assigns `Config.RUNNER_HP` or `Config.SHOOTER_HP` today unless that assignment is removed. The copy order is `set_script`, then the named fields, then `add_child`. Shooter `_ready` still sets `_fire_wait = fire_interval` and does not write `Config.SHOOTER_HP` or `Config.SHOOTER_COLOR`.

3. **A full-pool `acquire` appends index 0 without removing it.** Steps 1–2 take an idle body or construct one. Step 3 names `_live` index 0 and, when that body is not in its callback, step 4 appends it. The node is already at index 0, so the append stores it twice. The next full acquire treats the shot just launched as the oldest. Erase index 0, then append that same node, then `launch`. On the in-callback case, return null and do not erase.

4. **`launch` shows the body and `queue_free`s the tracer in one step.** The reset list sets `visible = true` and then removes the tracer with `queue_free`. A child left attached until `queue_free` draws through the end of the frame, so a reused raw shot or enemy shot shows the previous AP tracer on the visible frame. Take the tracer out of the tree before `visible = true`. `free()` does that before the body can be seen. A raw shot and an enemy shot then have no tracer child on that frame. An AP shot builds its tracer after that.

None of these four need another file, another signal, or a shared enemy shell. With them filled in, this proposal is concrete enough to implement.
