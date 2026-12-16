# Edge-Case Critic on Extensible Architecture — Round 2

## Requirements Check

The major requirements these checks stand for are: register actions with `InputMap.add_action` so a second `_ready` neither errors nor stacks a binding; a scene reload returns a simulating run; every body replaces the engine default layer and mask; `godot --headless --quit` loads no missing icon or other resource; bullets do not hit their owner faction.

The proposal's coverage table meets those requirements. The five behaviors below are closed. No major requirement is missing. This critique does not ask for an autoload, a second scene, a test harness, a seventh layer, or an unused bit 1.

## Strengths

- The per-action guard skips `add_action` and `action_add_event` when `has_action` is already true, and each binding uses a new event object. `add_action` errors when the name exists. `action_add_event` returns only on an exact match, then rewrites device 0 to the keyboard or mouse id, so repeating the add with a fresh device-0 event would stack. The guard skips that add on later `_ready` calls. Overlapping template keys are removed on the first-registration path by erasing the event object already stored on `ui_up`, `ui_left`, `ui_down`, `ui_right`, and `ui_cancel`. `InputMap` keeps those erasures across `reload_current_scene()`, so skipping the erase on later loads does not put W, A, S, D, or Escape back. `project.godot` is not edited, and pause is a new action rather than `ui_cancel`.
- `main._ready` sets `paused` false and the cursor visible before it builds. `paused` survives the reload. `_ready` still runs while the tree is paused, so a reload that began paused comes back simulating, with a visible cursor. The root stays Inherit. Stage 0 creates no Always node. The later pause reader is Always and is not an ancestor of the player, enemies, bullets, or the arena, so Inherit actors freeze.
- Every body, including the Stage 0 floor and walls, assigns `collision_layer` and `collision_mask` as the full integer. The floor writes layer 1 and mask 0 even though a fresh body is already layer 1 and mask 1. A skipped mask would leave mask 1; the lock forbids that skip. `set_collision_layer_value` is refused because it leaves bit 1 on and because passing 16 enables layer 16, not `player_bullet`.
- The icon setting is empty and `icon.svg` is deleted, including the case of leaving the file on disk after clearing the setting. Godot loads `application/config/icon` only when the path is non-empty, so headless quit has nothing to miss. `default_environment` is empty. `config.gd` is preloaded by path. `main.tscn` is editor-saved, or a path-only script reference with no hand-written uid.
- `MASK_PLAYER_BULLET` is 13 (world, enemy, cover). `MASK_ENEMY_BULLET` is 11 (world, player, cover). The shooter faction is kept out by the mask, without an exclude list. The response table sends owner hits to "not in the mask." A ray's default mask is every layer, and an area's default mask is bit 1. The lock says the chosen detector assigns the table mask, so neither default is left in place.

## Weaknesses

The five edge cases do not remain.

- **InputMap duplicates.** Closed. A later `_ready` adds neither the action nor a second event. Tying the template-key erase to the first registration is enough, because the map keeps the erasures and this proposal does not reload project settings over the code-only actions.
- **Pause stuck after reload.** Closed. The new scene's `_ready` clears `paused` and the mouse mode. Inherit on the root, with no Always ancestor in Stage 0, means a later pause freezes actors instead of leaving them simulating.
- **Layer-1 default bodies.** Closed for every body under the lock. The floor demonstrates the full replace, mask included. A forgotten later assign is still a silent wall, and own-faction exclusion does not save it, because the body is world and the player-bullet mask includes world. The proposal already states that. The table itself is one full-integer assign.
- **Missing icon on headless load.** Closed. Empty icon path, deleted svg, empty default environment, path preload, no hand-written uid.
- **Bullets hitting their own faction.** Closed. Masks 13 and 11 omit the owner in both directions. Bullets are detectors, so pierce stays a stamp instead of a solid-body stop. The detector algorithm stays deferred with the mask already fixed.

## Suggested Improvements

None for those five. Do not add a reload harness or a second scene to prove them. `godot --headless --quit` stays the acceptance command, and this proposal already says it does not render and does not prove a second `_ready`.

## Critical Gaps

No gap remains in the five. One disagreement remains, and it does not change those behaviors.

The Stage 0 `config.gd` column. This proposal locks unread combat magnitudes now (`PLAYER_HP`, `MOVE_SPEED`, `RELOAD_MOVE_SPEED_MULT` 0.6, magazine, reserve, `RELOAD_TIME` 1.5, cover HP, damages) and names `AP_BOUNCE_MAX`. Simple stores only the numbers Stage 0 reads plus the spec coefficients, and adds each other const in the stage that first reads it, without naming the bounce cap. The shared coefficients already agree in value (0.8, max 2, magazine +2, one magazine level) and disagree in identifier (`RELOAD_TIME_MULT_PER_LEVEL` / `RELOAD_LEVEL_MAX` / `MAGAZINE_LEVEL_MAX` here, versus `RELOAD_TIME_PER_LEVEL_SCALE` / `RELOAD_TIME_MAX_LEVEL` / `MAGAZINE_MAX_LEVEL` there). Headless quit executes neither combat column. Arena tuning literals differ and both call them provisional; they are not this disagreement.

Default, by the decision criterion: simple's smaller column and simple's coefficient names. The spec does not state those magnitudes and does not name `AP_BOUNCE_MAX`. Keeping the "up to 2" rule as the spec sentence, with one const added to this same file when the weapon debate needs a name, still keeps the number out of `bullet.gd`. The extra column is not what makes the five checks pass.
