# Critique of Extensible Architecture — Simple Prototype, round 2

Stance: the smallest lock that still meets the written spec. This proposal already has that shape: four files, a const class, node-owned shop numbers, spec-order layers, and a code-built arena. One leftover remains.

## Requirements Check

| Major requirement | Verdict |
| --- | --- |
| Stage 0 files only. One `main.tscn`. Later scripts are names. Nodes built in code. | Met. Four files. Icon removed. No stubs, no entity scenes, no autoload. `config.gd` is preloaded by path. |
| Gameplay numbers and layer bits live in `config.gd`. Shop changes to reload time, magazine size, and cover HP die on scene reload. | Met. `class_name` of `const`. The weapon node and the wave manager hold the run copies. No `reset()`. |
| Bits for the six named layers. Bullets miss their owner faction. Armor-piercing pierces enemies and bounces off walls and cover without damaging cover. Raw shots vanish on walls and cover. Enemy shots damage the player and cover. | Met. Bits 1, 2, 4, 8, 16, 32. Masks 9, 13, and 11. One player-bullet layer. Stamp chooses the response. Detector type deferred. Bullets are not blocking bodies. |
| Arena from code: floor, four walls, one directional light, weak environment, camera about 60° above the spawn. | Met. One box floor, corners closed with the wall thickness already required, light aimed with `look_at`. |
| `InputMap.add_action` in code. A second `_ready` must not fail. Do not hand-edit the input map. | Met. Guard in `main._ready`. `project.godot` has no gameplay actions. |
| A place for `weapon.gd`. Do not design the enum. | Met. One child, one script. The ownership sentence answers where the three shop numbers live. That question is in the problem. The enum is not designed. |
| Stage 0 acceptance, including `godot --headless --quit` with no parse or missing-resource errors. | Met. Path preload, empty icon setting, empty default environment. |
| Scene reload restores the starting run, including flags that survive the reload. | Met. Owners die with the scene. `main._ready` clears `paused` and the mouse mode. |
| Do not implement Stages 1–6 or the out-of-scope list. | Met on files and patterns. The unread combat column below does not fulfill a further requirement. |

Kept, because dropping them would leave a major requirement open: the const class, node-owned upgrades, spec-order bits, movement mask `world | cover`, bullet masks that omit the owner faction, full bitmask replace, deferred detector, box floor, input guard, path preload, no Arena, root left on Inherit, no Stage 0 pause toggle.

## Unnecessary Complexity

One item.

The Stage 0 const table locks combat magnitudes the written spec does not state and that `main.gd` does not read: `PLAYER_HP` 100, `MOVE_SPEED` 6, `RELOAD_MOVE_SPEED_MULT` 0.6, `MAGAZINE_SIZE` 6, `RESERVE_AMMO` 24, `RELOAD_TIME` 1.5, `COVER_HP` 3, `AP_DAMAGE` 2, `RAW_DAMAGE` 1, and the identifier `AP_BOUNCE_MAX`.

`problem.md` and the three context files state the shop deltas (−20% per level, max 2, magazine +2, one level, cover +1), three waves, a camera of about 60°, ricochet up to 2 times, and the name `RELOAD_MOVE_SPEED_MULT`. They do not state those magnitudes. Calling the column provisional and then locking it still forces the first gameplay script to inherit invented numbers. This proposal already has the smaller rule: a const is added when a script reads it. Stage 0 acceptance does not read this column.

## Simplification Opportunities

Leave in `config.gd` now only what Stage 0 reads and what the written spec already states:

- Arena, camera, light, and colors, because `main.gd` reads them.
- The six layer bits and the three mask expressions.
- Wave count 3, reload scale 0.8, reload max level 2, magazine bonus 2, magazine max level 1, cover bonus 1, camera pitch 60.
- The spelling `RELOAD_MOVE_SPEED_MULT`, with no value until the player stage reads it.

The ricochet cap stays the spec sentence: up to 2 times, and that contact does not damage cover. If `bullet.gd` would otherwise inline the 2, that stage adds one const to this same file. This lock does not need to invent the name.

## Essential vs. Accidental Complexity

Essential, and already the simplest spec-closest design: four files, const class, upgrades on the weapon node and the wave manager, shop calls those nodes and does not write their fields, spec-order bits, masks 9 / 13 / 11, full integer assign, bullets as detectors, detector type deferred, box floor, corners closed with the existing thickness, input guard, path preload, `_ready` clears `paused` and the cursor, no autoload, no `reset()`, no Arena, no pause toggle, no second-weapon type.

Accidental: the unread combat column and `AP_BOUNCE_MAX`.

## YAGNI Violations

Those unread magnitudes. They are a balance pass for stages this debate is not implementing. Reserve and reload time change how the interrupted-reload hypothesis feels, and neither number is in the written spec, so locking one now is not closer to the spec.

## Over-Engineering Concerns

None in the structure. No new file, autoload, bus, or weapon interface. The overshoot is a table, not a pattern.

## Simpler Alternatives

The same file, shorter. Spec-stated coefficients and Stage 0 visuals stay. Unnamed tuning is one const added in the stage that first reads it, in this file, not a literal in a logic script, and not a second config file.

## Recommended Simplified Direction

This proposal matches the simplest spec-closest design. The single remaining disagreement is the Stage 0 lock of combat magnitudes the written spec does not state. Drop that column. Keep the coefficients, the layer table, and the arena numbers.
