# Edge-Case Critic on Simple Prototype — Round 2

## Requirements Check

The major requirements these checks stand for are: register actions with `InputMap.add_action` so a second `_ready` neither errors nor stacks a binding; a scene reload returns a simulating run; every body replaces the engine default layer and mask; `godot --headless --quit` loads no missing icon or other resource; bullets do not hit their owner faction.

The proposal's coverage table meets those requirements. The five behaviors below are closed. No major requirement is missing. This critique does not ask for an autoload, a second scene, a test harness, a seventh layer, or an unused bit 1.

## Strengths

- Gameplay registration skips `add_action` and `action_add_event` together when `has_action` is already true, and it does that on every `_ready`. `add_action` errors when the name exists and GDScript continues. `action_add_event` returns only on an exact event match, and it rewrites device 0 to the keyboard or mouse id after that check, so a second device-0 event would stack. Skipping both calls closes that stack. Template W, A, S, D, and Escape are erased by walking the events already stored on `ui_up`, `ui_left`, `ui_down`, `ui_right`, and `ui_cancel`, which avoids the same device-id mismatch. `project.godot` is left unedited. `load_from_project_settings()` is refused, so a reload cannot put the template keys back and wipe the code-only actions.
- Every `main._ready` sets `SceneTree.paused` false and the mouse mode visible, before the arena is built. `paused` survives `reload_current_scene()` (the engine left that behavior in place). `_ready` is the ready notification, not `_process`, so it still runs when the reloaded tree is paused and the new scene comes back simulating. Death and victory reload from code that is still running. The root stays Inherit, which pauses with the tree. The later pause reader is an Always child and is not an ancestor of the actors, so Inherit actors freeze while that child can still see the next press.
- Floor and walls assign `collision_layer` and `collision_mask` as the full integers, mask 0 included. A fresh `CollisionObject3D` is layer 1 and mask 1. The floor assigns both even though its default layer is already bit 1, so the acceptance scene cannot keep mask 1 by skipping the mask write. `set_collision_layer_value` and `set_collision_mask_value` are forbidden: they leave every other bit set, and they take a layer index, so a bit value such as 16 would enable layer 16.
- `application/config/icon` is cleared, and `icon.svg` plus `icon.svg.import` are deleted. Godot loads the project icon only when that path is non-empty, so a deleted svg is not a missing resource. `default_environment` is empty. `main.gd` preloads `config.gd` by path, so a cold global-class cache still parses it. `main.tscn` is editor-saved, or a path-only script reference with no hand-written uid.
- `MASK_PLAYER_BULLET` is world, enemy, and cover, value 13. `MASK_ENEMY_BULLET` is world, player, and cover, value 11. The owner faction is in neither mask, and neither faction scans its own bullet layer. The deferred detector has to pass those masks. A ray left on the default all-layer mask is stated as a query that is not using the table, which is the path that would hit the owner after the owner's layer was set correctly.

## Weaknesses

The five edge cases do not remain.

- **InputMap duplicates.** Closed. The second `_ready` sees the gameplay names and adds neither the action nor another event. Headless `--quit` runs `_ready` once; the guard is still specified for the reload that command never performs.
- **Pause stuck after reload.** Closed. The flag is cleared in the `_ready` that runs on the new scene, including a reload that started while the tree was paused. Actors stay pausable because the root is Inherit and Stage 0 does not put Always on an ancestor.
- **Layer-1 default bodies.** Closed for every body that follows the lock, including the Stage 0 floor and walls. A later body that skips the full assign is still a silent wall, and a player bullet would report it as world. The lock already names that miss and makes the floor use the same full assign later bodies copy. That is not an open hole in the table.
- **Missing icon on headless load.** Closed. An empty icon setting does not open `icon.svg`. The path preload and the uid rule close the other missing-resource failures of the same command.
- **Bullets hitting their own faction.** Closed. Masks 13 and 11 omit the owner, in both directions. Pierce and ricochet stay on the stamp. The detector type stays deferred, and the mask it must pass does not.

## Suggested Improvements

None for those five. Do not add a reload harness, a second scene, or an unused collision bit to re-prove them. The Stage 0 command stays `godot --headless --quit`. This proposal already says that command does not prove reload, pause, or faction masks.

## Critical Gaps

No gap remains in the five. One disagreement remains, and it does not change those behaviors.

The Stage 0 `config.gd` column. This proposal stores the arena numbers Stage 0 reads, the six layer bits, the three mask expressions, and the spec coefficients, and it adds every other const in the stage that first reads it. It does not name a bounce cap. Extend stores unread combat magnitudes and `AP_BOUNCE_MAX` now, and it spells the shared coefficients differently (`RELOAD_TIME_MULT_PER_LEVEL`, `RELOAD_LEVEL_MAX`, `MAGAZINE_LEVEL_MAX`). The values of those shared coefficients already match: 0.8, max 2, magazine +2, one magazine level. Headless quit reads neither extra column. Arena tuning literals (thickness, distance, colors) are provisional in both and are not this disagreement.

Default, by the decision criterion: this proposal's smaller column and its coefficient names. The spec does not state the unread magnitudes and does not name `AP_BOUNCE_MAX`. The "up to 2" rule stays the spec sentence until the weapon debate adds one const to this same file, which still forbids a literal in `bullet.gd`.
