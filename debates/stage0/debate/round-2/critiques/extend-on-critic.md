# Extensible Architecture — Critique of Edge-Case Critic (Round 2)

Stance: the only legal seam for a later second weapon is `weapon.gd`, the script the spec already names. This critique does not ask for that weapon, a test harness, a weapon interface, an event bus, a registry, a second bullet layer, or an autoload.

## Requirements Check

The Requirements Coverage table meets the Stage 0 majors in `problem.md`: one scene, a code-built arena, `config.gd` as a class of constants, a path preload so a cold class cache still parses it, spec-order bits 1 through 32, masks 9 / 13 / 11, guarded `InputMap.add_action`, no stubs, and no autoload. The round-1 ownership gaps are closed. The player does not store ammo. The weapon owns reserve, magazine, reload time, levels, and the reload-in-progress fact, and it stamps the shot. `bullet.gd` reads the stamp. The wave manager holds the cover bonus. The shop calls those nodes and does not assign their fields.

Those owners must stay. An autoload magazine, a seventh layer, or cover bonus moved onto the weapon would break scene-reload restart or the closed layer list. A second weapon is not required to keep them.

One coverage row is not in the written spec. "Spec starting numbers, including `RELOAD_TIME` 2.5, `MAG_SIZE` 6, `START_RESERVE` 12, `AP_MAX_RICOCHETS` 2" cites "section 5." `problem.md` and `context/01-goal.md`, `context/02-out-of-scope.md`, and `context/03-stage0-and-structure.md` do not contain that section, those identifiers, or those magnitudes. Clarifications are disabled. The numbers the problem does state are the shop coefficients (reload −20% per level, max 2; magazine +2, one level; cover +1), the name `RELOAD_MOVE_SPEED_MULT`, three waves, a camera of about 60°, and ricochet up to 2 times.

### Architectural Strengths

- The proposal names `weapon.gd` as the only later seam and builds that seam. `player.gd` creates one child. That node copies its starting numbers, spends its own reserve, and applies both gun purchases. The shop does not write `reload_time` or magazine size.
- The stamp is the weapon's. `bullet.gd` reads it and does not read reload state. Raw and armor-piercing share `player_bullet` and mask 13. The proposal already says a later player gun, outside this prototype, reuses that bit and that mask. That is the seam. It adds no file and no interface.
- Cover bonus lives on `wave_manager.gd`, starting at 0, set once, and copied onto covers at spawn and restore. The weapon is not given that field. Defeat and victory are `reload_current_scene()` with no `reset()`. `main._ready` clears `paused` and the cursor, which survive that call.

### Weaknesses and Risks

This proposal already keeps the `weapon.gd` seam. There is no leftover break in the parent, the writer, or the stamp.

The single remaining disagreement is the Stage 0 table labeled "Spec section 5, locked as written." The weapon is told to copy `MAG_SIZE` 6, `START_RESERVE` 12, and `RELOAD_TIME` 2.5, to start the magazine armor-piercing because that is "the spec's starting magazine," and to treat `RELOAD_MOVE_SPEED_MULT` 0.5 and `AP_MAX_RICOCHETS` as spec identifiers. The same table adds runner, shooter, damage, fire-interval, and wave-composition consts. None of those identifiers or magnitudes appear in `problem.md` or the context files. This proposal's round 1 did not contain them either.

`problem.md` requires every gameplay number to live in `config.gd` and forbids magic numbers in logic. It does not authorize a closed identifier list that was not in the problem. Binding `weapon.gd` to that list makes the gun stage copy a document the debate was not given, and it rejects other spellings (`MAGAZINE_SIZE`, `RESERVE_AMMO`) as spec violations when the written problem names neither set. The proposal itself says a wrong reserve changes the interrupted-reload hypothesis before anyone plays it. These magnitudes are that risk, presented as spec.

The ownership sentences do not depend on those names. The weapon can still copy whatever consts are in `config.gd` when the gun stage adds the bases the problem left unstated. The coefficients the problem does state stay in that file now, so `weapon.gd` does not inline 0.8 or the level caps.

Template `ui_*` keys, `icon.svg`, and ray versus area are not breaks in this seam and are not reopened here.

### Improvement Suggestions

Keep the one child, the weapon as the only writer of gun fields and of the stamp, mask 13 for both player shot kinds, and the cover bonus on `wave_manager.gd`. Do not add a second weapon, a second script, or a weapon type.

Drop the claim that the combat table is spec section 5. Do not lock `MAG_SIZE`, `START_RESERVE`, `RELOAD_TIME` 2.5, `RELOAD_MOVE_SPEED_MULT` 0.5, or the enemy and wave tables as written spec. Bases the problem does not state are added to this same `config.gd` in the stage that first reads them. Keep the shop coefficients the problem does state, under one spelling, in `config.gd` now.

### Critical Issues

There is no leftover ownership break. The mistake that would still damage the lock is to treat the invented table as the spec `weapon.gd` must copy, or to "fix" the names by adding a weapon type. Neither is required. The seam already is one script, one `player_bullet` bit, and one mask.

### Overall Assessment

The design keeps the `weapon.gd` seam and does not need a second weapon. The single remaining disagreement is the false spec section 5 that the weapon is told to copy.
