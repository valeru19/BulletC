# Stage 7 — data, event bus, and pools without a behavior change

## Question (answer this)

Lock the Stage 7 architecture so it can be implemented without a second debate. Decide all of the following concretely (file paths, node types, signal names, what is pooled now):

1. Data instead of copied scripts. Enemy types, cover types, wave compositions, and future event types live as data. Current runner, shooter, and the two cover shapes move onto that data. Their combat behavior must stay the same.
2. Adding a new enemy type or a new cover type later must require one data record and, only if the behavior is new, one behavior script. It must not require copying `enemy_runner.gd`.
3. An event bus of signals for kills, hits, cover destruction, and reserve changes. Effects in later stages subscribe. Gameplay must not reach into effect code, and effects must not reach into weapon or wave logic.
4. Object pools for bullets now, with a limit API that later stages can reuse for particles, casings, and decals. Limits live in `config.gd`. When a pool is full, the oldest instance is recycled first.
5. Scene reload (`reload_current_scene` on «Заново») still resets the whole run: HP, ammo, upgrades, covers, waves.

## Assigned positions (do not collapse to the same answer)

- Agent `simple` (Simplicity Advocate): the smallest change that meets the acceptance test. Prefer dictionaries in one or two GDScript files, a bus node created by `main.gd`, and a bullet pool only. Reject Resource databases, autoloads, and empty stubs for stage 8 effects.
- Agent `extend` (Extensible Architecture): a structure that stages 8–13 can extend (new enemies, materials, shotgun, random events) without rewriting the bus or the pool. Stay inside stage 7. Do not implement juice, new enemies, barrels, or the shotgun. Show the seam.
- Agent `critic` (Edge-Case Critic): do not propose a third architecture unless both others hide bugs or violate the constraints. Attack regression risks: pause (`get_tree().paused` with HUD `PROCESS_MODE_ALWAYS`), scene reload, `class_name` cold-cache (scripts must `preload` Config), shopping flag, AP pierce hit-list, raw knockback, cover restore between waves.

## Decision criterion

The design must make the reload decision at least as tense as it is now, and must not change that decision's rules. Prefer the simpler option when both pass the acceptance test. If the agents still disagree, pick the option closer to the written stage 7 text and to the already accepted decisions in `context/02-locked-decisions.md`. Mark leftover disagreement as disputed.

## Hard constraints

- Godot 4.8. GDScript, explicit static types. No C#. No external assets. No sound.
- One scene: `scenes/main.tscn`. The arena and entities are still built in code.
- Every gameplay number stays in `scripts/config.gd`. Do not change existing combat numbers (damage, speeds, reload time, shop prices, hunt speed, stagger, melee 25). New limits (pool sizes) may be added there.
- Do not change weapon state-machine rules: READY / RELOADING / COOLDOWN, AP vs raw, interrupt refunds pending then spends 1, empty reserve cannot interrupt.
- Accepted decision: no autoload whose state survives `reload_current_scene` unless the debate explicitly re-opens that decision and shows a reset on reload. The previous verdict rejected autoload `config.gd`.
- Stage 7 only. Do not add juice, materials, new enemy types, spread, shotgun, six waves, or shop variety.
- Acceptance: behavior unchanged (weapon states, waves, shop, pause, win, lose, restart). A new enemy or cover type is a data row plus at most one behavior script.

## What "behavior unchanged" means

Runner: straight line, slide on cover, melee 25 at range 1.3 every 1.0 s, hunt speed 5.5 while the player reloads, raw hit knocks back and staggers 0.65 s, death adds 2 reserve and notifies waves, then `queue_free`.
Shooter: walks until range 12, fires every 1.5 s (0.75 while player reloads), retargets every 0.5 s onto a cover the player is hiding behind or onto the player, enemy bullet damage 8, cover damage 1.
Cover: columns and boxes at the current positions, HP 3, color and mesh scale with HP, `queue_free` at 0, `restore` between waves. Player bullets do not damage cover. AP bounces. Raw dies on cover.
HUD popups, pause, shop, and victory stay as they are.
