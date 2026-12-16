# Out of scope (spec section 8) — do not add these

No story or dialogue. No second weapon (it comes later, outside this prototype). No round timer. No open world. No multiplayer. No complex AI. No saves. No main menu. No sound or music. No external assets. No settings screen. No localization.

Do not refactor or "improve" beyond the current stage. Do not add frameworks, event buses, resource databases, or weapon interfaces "so the second weapon will be easy" if they are not required to test the reload dilemma.

A second weapon is explicitly later. Arguing for a seam is allowed only for the extensibility position, and only if the seam is one script boundary (`weapon.gd`) that the spec already names. Do not design the second weapon.
