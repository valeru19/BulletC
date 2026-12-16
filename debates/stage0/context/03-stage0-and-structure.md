# Structure, input, and Stage 0 acceptance (spec sections 1, 3, 4, 7)

## How to build

- Create as many scenes and objects as possible from code, not by hand-writing `.tscn`. Hand-written `.tscn` files break easily.
- One minimal main scene is allowed: `main.tscn` with a root node and `main.gd` attached.
- After Stage 0, if Godot is on the PATH, run `godot --headless --quit` (or the binary path) and confirm there are no parse errors and no missing resources.
- All code and code comments in English. The human-facing report is Russian. This debate may be English.
- All gameplay numbers live in one file, `config.gd`.

## Named collision layers

`world` (floor and walls), `player`, `enemy`, `cover`, `player_bullet`, `enemy_bullet`. Put the numeric layer values in `config.gd`. Define them at the start and use them the same way in every later stage.

## Input (registered from code)

- WASD — world-relative movement (the camera does not rotate).
- Mouse — aim: a ray from the camera through the cursor hits the floor plane at player height; the character turns toward that point.
- LMB — fire.
- R — start reload.
- Esc — pause (`get_tree().paused`), minimal.
- While reloading, move speed is multiplied by `RELOAD_MOVE_SPEED_MULT`.
- Between waves the cursor is free for the shop.
- Declare every action with `InputMap.add_action` so `project.godot` is not hand-edited for input.

## Stage 0 only

Godot project, folders, `config.gd`, input map registration, main scene whose script builds the arena from code: floor, 4 walls, light, camera at ~60° above the player. Acceptance: the project launches, a dark arena with lighting is visible, the console has no errors.

Later stages (do not design their algorithms here): player and shooting, reload state machine, enemies and waves, destructible cover, shop between waves, juice and win/lose screens. The architecture only has to leave a obvious file for each of those scripts.
