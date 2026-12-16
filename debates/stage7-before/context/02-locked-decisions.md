# Already accepted (do not reopen unless the stage 7 question forces it)

From `DECISIONS.md`, 2026-12-15:

- `config.gd` is `class_name Config`, constants only. Runtime upgrades live on the weapon node and the wave manager. `reload_current_scene()` recreates the nodes and resets them.
- Scripts read Config through `preload("res://scripts/config.gd")` because a cold class cache does not see `class_name` on the first headless run.
- Layers: WORLD=1, PLAYER=2, ENEMY=4, COVER=8, PLAYER_BULLET=16, ENEMY_BULLET=32.
- Masks: move = world|cover. Player bullet = world|enemy|cover. Enemy bullet = world|player|cover. Static world and cover use mask 0.
- Arena is built in `main.gd`. Only `scenes/main.tscn`.
- Input is registered in code. Pause action exists. HUD listens for Esc with `PROCESS_MODE_ALWAYS` and toggles `get_tree().paused`.
- No autoload.

Current scripts: `main.gd`, `config.gd`, `player.gd`, `weapon.gd`, `bullet.gd`, `enemy_runner.gd`, `enemy_shooter.gd`, `cover.gd`, `wave_manager.gd`, `shop.gd`, `hud.gd`.

Groups in use: `player`, `weapon`, `waves`, `covers`, `shop`, `hud`.

Weapon finds the HUD by group to show +2/−1. Enemies find weapon and waves by group on death. Bullets call `take_damage` and, for raw hits, `apply_raw_hit`.
