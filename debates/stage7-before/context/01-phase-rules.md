# Phase 2 rules that bind this debate

Stage 7 is the only stage allowed to refactor existing code. Later stages add content on top of this foundation.

Required outcome of the refactor:

- Types of enemies, covers, waves, and events are data (dictionaries or resources), not copied scripts.
- A shared signal bus for kills, hits, destruction, and ammo changes. Effects subscribe. They do not edit weapon or wave logic.
- Pools for bullets, and a limit pattern (max decals, max debris later) in `config.gd`. Oldest removed first.
- Migrating runner, shooter, and covers must not change their behavior.

Core test for every later mechanic, already binding the bus design: does the reload moment stay at least as tense? A bus or pool that drops hit registration, delays damage, or lets a paused tree keep spawning is a failed design.

Out of this stage: juice, new materials, barrels, four new enemies, spread, shotgun, six waves, random events, a wider shop. Do not design their content. Leave a place a later data row can occupy.

Plausibility rule for later content is not this debate's job. Do not invent wood-versus-concrete physics here.
