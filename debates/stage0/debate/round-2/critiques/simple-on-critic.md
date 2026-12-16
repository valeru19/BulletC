# Critique of Edge-Case Critic — Simple Prototype, round 2

Stance: the smallest lock that still meets the written spec. Layers, masks, the const class, the owners, the arena, and the input guard already match that lock. What is left is a balance sheet presented as spec section 5, plus template files the acceptance check does not need.

## Requirements Check

| Major requirement | Verdict |
| --- | --- |
| Stage 0 files only. One `main.tscn`. Later scripts are names. Nodes built in code. | Met in structure. The file list also keeps `icon.svg`, and `default_env.tres` whenever the template still points at it. Both pass headless. The fewer-files tie-break, and the hard constraint of no external assets, do not. |
| Gameplay numbers and layer bits live in `config.gd`. Shop changes die on scene reload. | Met for ownership. Missed for contents: a large combat table is locked now under names and values the written spec does not contain. |
| Bits for the six named layers. Faction misses, armor-piercing pierce and bounce, raw vanish, enemy shots damage the player and cover. Walls and cover block movement. | Met. Bits 1, 2, 4, 8, 16, 32. Masks 9, 13, and 11. Stamp chooses the response. Detector deferred. Bullets are not blocking bodies. |
| Arena from code, camera about 60°, weak light, dark environment. | Met. Box floor, corners closed, environment built in code. |
| `InputMap.add_action` in code. A second `_ready` must not fail. Do not hand-edit the input map. | Met. The disputed default — do not erase template `ui_*` events — follows that sentence. The spec does not require a runtime rewrite of the template actions. Separate names already keep `add_action` off `ui_cancel`. That default is not a defect. Do not add an erase walk. |
| A place for `weapon.gd`. Do not design the enum. | Met. |
| `godot --headless --quit` fails on parse errors and missing resources. | Met, by keeping every path the template names, and also met by clearing those paths. Clearing them is the shorter file list. |
| Do not implement Stages 1–6 or the out-of-scope list. | Missed. The section 5 table locks enemy hit points, speeds, melee damage, shooter range, fire intervals, bullet speeds, ammo per kill, spawn interval, and per-wave runner and shooter counts. Those stages are out of this lock. |
| Use the written spec's names and stated numbers. | Missed. The context names `RELOAD_MOVE_SPEED_MULT` and gives it no value. This proposal locks `0.5`, `RELOAD_TIME` 2.5, `START_RESERVE` 12, `MAG_SIZE`, `PLAYER_MAX_HP`, `AP_MAX_RICOCHETS`, and the enemy and wave identifiers, and calls them the spec. They are not in `problem.md` or the context files. |

Kept, because they meet major requirements: the const class, path preload, node-owned upgrades, spec-order bits, masks, full bitmask replace, deferred detector, box floor, no Arena, no pause toggle, `_ready` clears `paused` and the cursor, no harness, no action-name consts, the shop calls the weapon and the wave manager and does not write their fields. Shop prices stay out, which is correct: the spec states no prices.

## Unnecessary Complexity

1. **The section 5 table.** About thirty consts, most with no Stage 0 reader, filed as the spec's own identifiers and values. `problem.md`, `context/01-goal.md`, `context/02-out-of-scope.md`, and `context/03-stage0-and-structure.md` do not contain `MAG_SIZE`, `START_RESERVE`, `PLAYER_MAX_HP`, `PLAYER_SPEED`, `FIRE_INTERVAL`, `BULLET_SPEED`, `RUNNER_*`, `SHOOTER_*`, `AMMO_PER_KILL`, `SPAWN_INTERVAL`, `WAVE_1_RUNNERS`, or the values 0.5, 2.5, and 12. The only const spelling those files contain is `RELOAD_MOVE_SPEED_MULT`. Stated numbers are the shop prose (−20%, max 2, +2, one level, +1), three waves, ricochet up to 2, and a camera of about 60°. Forbidding other spellings (`MAGAZINE_SIZE`, `LAYER_WORLD`, and the rest) treats this table as a constraint. It is not. `PLAYER_SPAWN` is renamed only to avoid `SPAWN_INTERVAL`, and that second name exists only because the table invented it.

2. **`icon.svg`, and `default_env.tres` when the template still points at it.** The arena environment is built in code. The icon is not a primitive the spec asks for. A cleared icon setting and an empty `default_environment` leave four source files and nothing for a cold cache to miss. Keeping the pair is a larger file list for the same headless result. The hard constraint is no external assets, not "keep whatever the template shipped."

## Simplification Opportunities

- Stage 0 `config.gd` holds arena and light consts, the six bits, the three masks, and the coefficients the problem actually states: scale 0.8, reload max 2, magazine bonus 2, magazine max level 1, cover bonus 1, wave count 3, camera pitch 60. Reserve the spelling `RELOAD_MOVE_SPEED_MULT`. Do not lock 0.5.
- Add player HP, move speed, magazine size, reserve, reload seconds, cover HP, damages, and enemy and wave counts in the stage that first reads each one. Same file. No second config. No literal in a logic script. This is the rule this proposal already uses for shop prices.
- Ricochet stays the sentence "up to 2 times." Stage 0 does not need the identifier `AP_MAX_RICOCHETS`.
- Delete `icon.svg` and clear the icon setting. Clear `default_environment` and do not ship `default_env.tres`.
- Leave the disputed input default as written. Do not erase template W, A, S, D, and Escape from `ui_*`.

## Essential vs. Accidental Complexity

Essential: the kept list above, and the don't-erase default. A wrong lifetime or a wrong mask is still visible as a wrong run or a console error. No harness is required for that, and none was added.

Accidental: the balance sheet, the claim that those identifiers are the spec, and the template files kept after the code path no longer needs them.

## YAGNI Violations

- Enemy stats, bullet speeds, fire intervals, ammo per kill, spawn interval, and the per-wave runner and shooter counts. Stage 0 spawns no wave. The problem says not to implement Stages 1–6.
- `RELOAD_MOVE_SPEED_MULT` at 0.5, `RELOAD_TIME` at 2.5, and `START_RESERVE` at 12. Unspecified magnitudes, locked early. A wrong reserve changes the reload hypothesis, and 12 is not a spec value. The same refusal this proposal applies to shop prices applies here.
- `icon.svg` and `default_env.tres` once nothing references them.

## Over-Engineering Concerns

No test harness, and that is correct. Headless cannot see darkness, `camera.current`, or the reload guard. Saying so is enough. The over-engineering is freezing a tuning pass inside the architecture lock, then scoring other proposals as spec violations for not using those names.

## Simpler Alternatives

One const list: spec coefficients, Stage 0 visuals, layer bits, mask expressions. Four files. The template icon and the default environment go away by clearing the settings that name them, not by adding a look file. Input registration stays the disputed default already written here: register the seven gameplay actions, and do not rewrite `ui_*`.

## Recommended Simplified Direction

Layers, masks, the const class, the owners, the arena construction, and the input guard already match the simplest spec-closest design. Two leftovers, and they are the whole disagreement: drop the section 5 balance sheet, and drop `icon.svg` and `default_env.tres` by clearing the settings that name them. The don't-erase line stays.
