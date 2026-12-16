# Critique of Extensible Architecture — Simple Prototype, round 1

Stance: the smallest lock that lets one person test "is it fun to lose a round because a reload was interrupted" in 3–4 weeks. A second weapon is outside this prototype. The deferred file `weapon.gd` is the whole seam the spec already names.

## Requirements Check

Major requirements and where this proposal stands:

| Major requirement | Verdict |
| --- | --- |
| Stage 0 file layout: `project.godot`, `scenes/main.tscn`, `scripts/main.gd`, `scripts/config.gd`; later scripts are names only; nodes built in code | Met. Four source files, no stubs, no entity scenes, no autoload entry. |
| `config.gd` is the only home for gameplay numbers and layer bits; shop mutations of reload time, magazine size, and cover HP do not survive a scene reload | Met in the way that matters: `class_name` of `const`, copies on the nodes `reload_current_scene()` frees, no `reset()`. |
| Six layers, bullets miss their owner faction, armor-piercing pierces enemies and bounces off walls and cover without damaging cover, raw shots vanish on walls and cover, enemy shots damage the player and cover | Met by the bit table, the mask table, the response table, and "replace the whole bitmask". |
| Arena from code: floor, four walls, directional light, weak environment, camera about 60° over the spawn | Met. |
| `InputMap.add_action` in code, and a second `_ready` must not error | Met for `add_action`. The extra skip of `action_add_event` is justified by a failure the engine does not have (below). |
| A place for `weapon.gd`; the enum state machine is not designed in this debate | The filename is reserved. The field list, the enum-as-stored-field, the three-call API, and the replacement-weapon story design that machine's surface anyway. |
| Stage 0 acceptance, including `godot --headless --quit` with no parse or missing-resource errors | Weak on `config.gd`. Nothing preloads that path. A global class is resolved through `.godot/global_script_class_cache.cfg`. A clean tree can quit without parsing `config.gd`, so a syntax error there is invisible to the acceptance command. |
| No second weapon, no menus, no audio, no saves, no weapon framework | No extra file and no base class. The proposal still designs how a second weapon would replace the first. That is the out-of-scope feature, written as an ownership protocol. |

Kept, because dropping them would leave a major requirement open: the const class, node-owned run values, the six bits, bullet masks that omit the owner faction, one `player_bullet` layer for both shot types, code-built arena, input registration in `main.gd`, and the deferred name `weapon.gd`.

## Unnecessary Complexity

1. **A replacement protocol for a weapon this prototype does not have.** The opening, the owner table, the collision section, the rationale, and the scalability note all describe a second node, its own constants, a stamp the next weapon must reuse, and a guarantee that `player.gd`, the shop call sites, and the mask table survive that replacement. Out of scope forbids designing the second weapon. The decision rule rejects patterns that are not needed to test the interrupted reload. One gun, one `weapon.gd`, is the test.

2. **The weapon's public surface, specified before the file exists.** "The player asks that one child to fire, start a reload, or interrupt a reload", "shop.gd calls methods on that node", and the stored set "magazine level, reload level, and the reload enum" is the state machine's data and API. The problem allows a place for `weapon.gd` and forbids designing the machine.

3. **Shop coefficients and wave count locked into the Stage 0 const list.** Reload ×0.8, max 2, magazine +2, cover +1, bounce cap 2, and 3 waves have no reader until later stages. The same proposal already says unnumbered bases are added in the change that first reads them. The numbered rules can follow that same rule. Unread constants are a second config the Stage 0 scene does not use.

4. **Spawn order of later stages written into `main.gd`'s construction path.** "Covers, then the player, then the wave manager, HUD, and shop" is an implementation sequence for Stages 1–6. Stage 0 builds the arena. Later nodes are further children, created in code, in the stage that needs them.

5. **A double-fire guard the engine already implements.** The proposal skips `action_add_event` whenever `has_action` is true, on the claim that a second call stacks an event and one click fires twice. In current Godot 4, `InputMap::action_add_event` returns immediately when `_find_event` finds an equal event (`input_map.cpp`, "Already added."). The real input hazard is different and unstated here: the map stores the `InputEvent` by reference, so mutating one object and adding it again overwrites the stored binding (Godot issue 71888). Each binding needs its own event object on the first registration. A second equal `action_add_event` after reload is a no-op.

6. **Two movement rules in one mask table.** The player mask is 13 (world, enemy, cover), so runners stop the player. The enemy mask is 11 (world, player, cover) and deliberately omits other enemies. Melee is then "body contact". The spec's movement blockers are walls and covers. Runners melee the player, and the problem says to leave the AI choice to the Stage 3 debate unless the matrix depends on it. Body-blocking is that choice, made early, and applied to only one side.

## Simplification Opportunities

- Keep the deferred filename `weapon.gd` and this one layout sentence: when the shooting stage starts, `player.gd` creates one child in code and that child is the weapon script. Stop there. Magazine, reserve, reload time, and the upgrade copies live on that node because the scene reload frees it. The shop, when it exists, writes those copies. There is no method list, no level-counter schema, and no second node.
- Stage 0 `config.gd` holds the numbers `main.gd` reads (arena, camera, light, colors) and the layer and mask integers, which must be locked now. Shop coefficients enter the same file in the change that first reads them.
- Register input with one guard: `add_action` only when `has_action` is false. Create a fresh `InputEvent` per binding. Calling `action_add_event` again with an equal event is safe.
- One actor movement mask for player and enemy: world and cover only. Bullet masks stay as written (player bullet sees world, enemy, cover; enemy bullet sees world, player, cover). Melee detection is written inside `enemy_runner.gd` at Stage 3 and adds no layer.
- `main.gd` preloads `res://scripts/config.gd` by path. That is one call on a file that already exists. It makes the headless quit parse `config.gd` without an autoload and without a second config.

## Essential vs. Accidental Complexity

Essential, and already chosen correctly:

- Four Stage 0 files, no stubs, no `[autoload]`, no gameplay keys in `project.godot`.
- `class_name Config` of constants. Autoload state and `static var` survive `reload_current_scene()`; an autoload `_ready` does not run again. A reset function beside the reload is a second mechanism the spec does not call.
- Run copies of HP, magazine, reload time, reserve, and cover HP live on the nodes the reload frees. Between waves the scene stays loaded, so shop purchases persist until defeat or victory.
- Full-integer `set_collision_layer` / `set_collision_mask`. A fresh body is layer 1, mask 1. `set_collision_layer_value` does not clear that default.
- Spec-order bits: world 1, player 2, enemy 4, cover 8, player_bullet 16, enemy_bullet 32.
- One player-bullet layer. Armor-piercing versus raw is data on the shot. That split is the hypothesis (finish the reload for the strong round, or interrupt it for the weak one), so the flag stays for this gun.
- Bullets are detectors. A blocking body whose mask includes `enemy` stops on the first enemy, and pierce stops being a script choice.
- Floor and walls share `world`. The floor collider stays at or below y = 0 so actors and bullets meet walls. That shape rule avoids a seventh layer the spec does not name.
- Arena nodes created in `_ready`. Keep the template `icon.svg` only when `project.godot` already points at it.
- Input lives in `main._ready`, with the `has_action` guard, because `InputMap` survives the scene reload and `add_action` errors when the name exists. Pause is a new action that also uses Escape. `ui_cancel` already exists; registering that name fails on a fresh process, which headless will catch.

Accidental:

- Every paragraph that exists so a later weapon can replace this one.
- The enum field, the upgrade-level fields, and the fire / reload / interrupt call list.
- Shop rule constants with no Stage 0 reader.
- The later-stage construction order inside `main.gd`.
- Skipping `action_add_event` to prevent a double fire the engine already refuses.
- Enemy-in-the-player-mask as a stand-in for melee, split from the enemy's own mask.

## YAGNI Violations

- "A second weapon replaces that script and adds constants in the same file." The prototype's gun is the interrupted-reload test. A replacement script is a later project.
- "A second weapon is a second node with its own fields, initialized from its own consts. It does not share the first weapon's magazine variable, because that variable was never global." Node-owned state is required so death clears the run. Explaining it as a multi-weapon isolation plan is the future feature.
- "Friendly fire is prevented by the mask, not by a special case that a second weapon could forget." The mask is required so this gun's bullets miss the player. The forgotten-special-case is a requirement of a weapon that is not in the 3–4 week scope.
- "A later second player weapon stamps the same AP or raw flag and uses `player_bullet`. No new layer and no mask edit." The flag and the single layer are required for this gun's two outcomes. The sentence about the next weapon is not.
- "The second gun is another node with the same mask value 13." Scalability for a gun the out-of-scope list excludes.
- Locking reload scale, magazine bonus, cover bonus, bounce cap, and wave count in the Stage 0 file. They are spec facts for later stages. They are not Stage 0 acceptance and they are not a reason to grow `config.gd` before a reader exists.

## Over-Engineering Concerns

The file count is already minimal. The over-engineering is a contract written around a file that Stage 0 does not create.

Designing shop call sites, upgrade counters, and an enum slot now freezes `weapon.gd`'s shape before the reload dilemma is playable. If the first playable gun wants the magazine variables on that same node with three plain fields (rounds in the gun, reserve, reload seconds left), the level counters and the method list are rework. The hypothesis does not need that rework, and it does not need a seam demo.

The asymmetric body mask has the same shape. It answers "how do runners melee?" with physics contact, then special-cases enemy-versus-enemy so runners do not pin each other. That is two answers to a question this debate was told to leave alone. A solo week spent tuning who blocks whom is a week not spent on the reload interrupt.

The `action_add_event` skip is a small branch, and it is still a branch maintained for a myth. The branch to keep is `has_action` around `add_action`, plus a new event object per binding so issue 71888 cannot alias the keys.

## Simpler Alternatives

Same Stage 0 files this proposal already lists. Same const class. Same "copies live on the nodes the reload destroys."

Cut the second-weapon text out of the lock. The architecture sentence for the gun is: `weapon.gd` is created with the shooting stage, as a child of the player, and it holds this run's magazine, reserve, and reload time. Armor-piercing versus raw is a flag that script stamps on the one bullet it spawns. Scene reload frees the child. There is no second script and no interface.

Stage 0 constants are the arena, the camera, the light, the colors, and the collision integers. Name the masks in `config.gd` so the integer 13 is only the player-bullet mask. Actor movement is a different integer: world | cover = 9, shared by player and enemy.

Input: seven actions in `main._ready` (`move_forward`, `move_back`, `move_left`, `move_right`, `fire`, `reload`, `pause`), physical WASD, left mouse, R, Escape. `add_action` is guarded. Events are distinct objects. `action_add_event` may run again; equal events are ignored.

`main.gd` preloads `config.gd`. It builds the floor, four walls, light, environment, and camera. It does not build a spawn marker, a player, or a weapon.

## Recommended Simplified Direction

Ship the four-file Stage 0 this proposal already has, with the const class and the scene-owned run state. That part is the simplest design that still restarts a run.

Then delete the extensibility contract down to the deferred filename. Do not add an autoload, a weapon base class, a registry, an event bus, or empty stubs to "keep the seam." The seam is the file the spec already listed.

Lock this mask table and stop. Bits in spec order: world 1, player 2, enemy 4, cover 8, player_bullet 16, enemy_bullet 32. Assign the whole integer.

| Object | Layer bit | Mask |
| --- | --- | --- |
| Floor and walls | 1 | 0 |
| Player | 2 | 9 (world, cover) |
| Enemy | 4 | 9 (world, cover) |
| Cover | 8 | 0 |
| Player-bullet detector | 16 | 13 (world, enemy, cover) |
| Enemy-bullet detector | 32 | 11 (world, player, cover) |

Response on a hit stays the table already written: armor-piercing damages an enemy and keeps going, bounces off walls and cover up to the cap, and does not damage cover; a raw shot despawns on enemy, wall, or cover; an enemy shot damages the player and cover and despawns. The detector is not a blocking body. Area versus ray is chosen inside `bullet.gd`. The floor collider stays at or below y = 0.

That is enough to implement Stage 0 without a second debate, and enough for one person to build the single gun the hypothesis needs. A second weapon, written later, can open `weapon.gd` then. This lock does not reserve a slot for it.
