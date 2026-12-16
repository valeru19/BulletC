# Extensible Architecture — Critique of Simple Prototype (Round 2)

Stance: the only legal seam for a later second weapon is `weapon.gd`, the script the spec already names. This critique does not ask for that weapon, a base class, an interface, an event bus, a registry, a second bullet layer, an autoload, or any Stage 0 file beyond the four this proposal already lists.

## Requirements Check

The Requirements Coverage table meets the Stage 0 majors in `problem.md`: one `main.tscn`, a code-built arena, `config.gd` as a class of constants, spec-order bits 1 through 32, masks 9 / 13 / 11, guarded `InputMap.add_action` without a hand-edited input map, no stubs, a path preload of `config.gd`, and a dark arena. Those stay. None of them is met by adding a second weapon.

The round-1 breaks in this seam are closed in the proposal itself:

- `player.gd` creates one child and attaches `weapon.gd`. `wave_manager.gd` does not parent the gun and does not store gun numbers.
- That child owns levels, reload time, magazine size, rounds in the magazine, and reserve. It applies the shop formulas with a power, spends reserve, and is the only writer of those fields. The shop calls it.
- The player only asks whether a reload is in progress and multiplies speed by `RELOAD_MOVE_SPEED_MULT`. It does not store ammo or the reload enum. The enum is not designed here, which is what `problem.md` requires.
- The weapon stamps the shot. `bullet.gd` reads the stamp and does not read the reload enum. Raw and armor-piercing share one `player_bullet` bit and mask 13.
- Cover bonus stays on `wave_manager.gd`. Scene reload frees the weapon node. There is no `reset()` and no autoload magazine.

`context/02-out-of-scope.md` allows a seam only as this named script boundary and forbids designing the second weapon. This proposal already has the boundary. No major requirement is missing.

### Architectural Strengths

- One child, one writer, one stamp, one player-bullet mask. The shop's two references are that child and the wave manager. The second reference is only the cover purchase. Restart works because the gun node dies with the scene.
- Cover rules are not on the gun, so a later edit inside `weapon.gd` does not inherit cover HP.
- Fire is the interrupt. There is no weapon-switch action and no second layer for armor-piercing. Bullets stay detectors, so pierce remains the stamp rather than a mask rewrite.

### Weaknesses and Risks

This proposal already keeps the `weapon.gd` seam. There is no leftover break in who parents the gun, who writes the upgrades, or who stamps the shot.

The single remaining disagreement is one sentence in the deferred-file section: `weapon.gd` "is not a seam for a second weapon." The same section is that seam. `player.gd` parents one `weapon.gd`. That node owns the magazine, the reserve, the reload time, the levels, and the stamp. The shop calls it. `bullet.gd` does not choose the gun. Mask 13 stays the faction mask. Context `02-out-of-scope.md` says the second weapon is later and that this script boundary is the only seam allowed. Denying the name does not remove the boundary, and it does not leave a major requirement unmet.

Bits, masks, pause, the icon, and the deferred detector are not reopened. They are not breaks in this seam.

### Improvement Suggestions

Leave the ownership sentences as written. Drop only the denial that this boundary is a seam. Do not add a type, a layer, a global magazine, a second script, or a Stage 0 stub of `weapon.gd`.

### Critical Issues

None on the weapon seam. The parent, the field list, and the shop call already match the place `problem.md` leaves for `weapon.gd`. Treating the denial as a reason to add a weapon framework would violate the out-of-scope list and the decision criterion: no pattern the interrupted-reload test does not already need.

### Overall Assessment

The design is sound. It keeps the `weapon.gd` seam and does not need a second weapon. The single remaining disagreement is the sentence that says this boundary is not a seam.
