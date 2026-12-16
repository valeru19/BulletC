# Stage 0 architecture lock for a Godot 4 prototype

## Question (answer this)

Lock the project architecture BEFORE any game code is written. Decide all of the following, concretely enough that Stage 0 can be implemented without a second debate:

1. Scene and script layout for the whole prototype (which files exist at Stage 0, which appear only in later stages, how nodes get their scripts).
2. `config.gd`: Autoload singleton versus a `class_name` of constants. How starting numbers stay in that one file when later stages must change some of them at runtime (reload time, magazine size, cover HP) and a scene reload must fully restart the run.
3. Collision layers: exact bit values for `world`, `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`, and the mask matrix (who collides with / detects whom). Bullets must not hit their owner faction. Armor-piercing player bullets pierce enemies and bounce off walls and cover; raw bullets disappear on walls and cover.
4. World construction: build the arena from code, from `.tscn` files, or a hybrid. The spec allows only one minimal `main.tscn`.

## Assigned positions (do not all collapse to the same answer)

- Agent `simple` (Simplicity Advocate): argue the smallest structure that still meets the written spec. Prefer fewer files, no frameworks, no empty stubs, no abstractions for a second weapon.
- Agent `extend` (Extensible Architecture): argue a structure that will not need a rewrite when a second weapon is added after this prototype. Stay inside the spec. Do not add the second weapon, menus, audio, or save games. Show the seam, not the future feature.
- Agent `critic` (Edge-Case Critic): do not propose a third architecture unless both others violate the spec or hide bugs. Attack both proposals for edge cases, spec violations, and broken restart/collision/input behavior. Use the testing role to judge whether Stage 0 acceptance is actually verifiable (`godot --headless --quit`, no parse errors, no missing resources).

## Decision criterion

Choose the simplest design that lets one person test the hypothesis "is it fun to lose a round because a reload was interrupted" in 3–4 weeks of solo development. If extensibility adds files, autoloads, or patterns that are not needed to test that hypothesis, reject them. If the agents still disagree, the simpler option that is closer to the written spec wins.

## Hard constraints (not negotiable)

- Engine: Godot 4.x. Language: GDScript with explicit static types. No C#.
- No external assets. Only Godot primitives (`CapsuleMesh`, `BoxMesh`, `CylinderMesh`, `SphereMesh`, `PlaneMesh`) and materials.
- Paths the spec names:
  - `res://scripts/` for logic. Expected later scripts: `player.gd`, `weapon.gd`, `enemy_runner.gd`, `enemy_shooter.gd`, `bullet.gd`, `cover.gd`, `wave_manager.gd`, `shop.gd`, `hud.gd`, `config.gd`.
  - `res://scenes/main.tscn` is the only required scene: a root node plus an attached `main.gd`.
- Build as many nodes as possible from code (`Node3D.new()`, `MeshInstance3D.new()`, …). Hand-written `.tscn` files break easily. Do not add entity scenes "for cleanliness" if code can create the nodes.
- Every gameplay number lives in `config.gd` (autoload OR a class of constants). No magic numbers in logic. Collision layer numbers live in `config.gd` too.
- Register actions in code with `InputMap.add_action`. Do not hand-edit the input map inside `project.godot`.
- Physics layers to define now and use consistently later: `world` (floor and walls), `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`.
- Weapon logic later uses one enum state machine, not scattered booleans. Do not design that state machine in this debate; only leave a place for `weapon.gd`.
- Stage 0 scope only, once the architecture is locked: Godot project, folders, `config.gd`, input registration, `main.tscn` + `main.gd` that builds a dark arena (floor, 4 walls, one directional light, weak environment, camera about 60° above the player spawn). Acceptance: project launches, dark arena is visible, console has no parse or missing-resource errors. Headless check: `godot --headless --quit`.
- Do not implement Stages 1–6 in the architecture. Do not add anything from the out-of-scope list.

## Facts that make the config and collision choices non-obvious

- Shop (Stage 5, not now) spends reserve ammo to change reload time (−20% per level, max 2), cover bonus HP (+1, and intact covers are restored between waves), and magazine size (+2, one level). Those are the only runtime mutations of "config numbers".
- Defeat and victory restart by reloading the scene. A full run restart must restore starting HP, ammo, magazine size, reload time, and cover HP. Autoload state survives `reload_current_scene()` unless something resets it.
- `InputMap.add_action` throws if the action already exists. Scene reload runs `_ready` again. An autoload `_ready` runs once per process.
- Player bullets must not hit the player. Enemy bullets must not hit enemies. AP player bullets pass through enemies, ricochet off walls and cover (up to 2 times), and do not damage cover. Raw player bullets vanish on walls and cover. Enemy shooter bullets damage the player and cover.
- Runners melee the player. Covers and walls block movement. The spec allows either `NavigationAgent3D` or straight-line movement plus sliding. Do not pick the AI algorithm here unless the collision-layer matrix depends on it. Prefer leaving navigation to the Stage 3 debate.
- Camera: angled top-down, about 60°, follows the player with a little smoothing starting in Stage 1. Stage 0 only needs the camera placed at that angle over the spawn. The camera does not yaw with the mouse. WASD is world-relative.

## What the synthesis must output

A single recommended architecture with:

- File list for Stage 0 (exact paths).
- File list deferred to later stages (names only, no code).
- `config.gd` shape: autoload or class, `const` vs `var`, where runtime upgrades live, how restart resets them.
- Collision layer constants and the mask table.
- How `main.gd` builds the arena (node types, not full code).
- Where input actions are registered and how repeat registration is avoided.
- Explicitly rejected alternatives and why.
- Anything still disputed, marked as disputed, with the simpler spec-closest option named as the default.

Do not write game code. Do not add features from the out-of-scope context file.
