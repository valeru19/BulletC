# Spec numbers (user spec section 5) — authoritative names and values

These were part of the original assignment. Use these names and values. Do not rename them. They all belong in `config.gd` because the spec says every gameplay number lives in that one file. Stage 0 creates that file, so the constants exist even if Stage 0's arena code does not read the combat ones yet.

Player:
- PLAYER_MAX_HP = 100
- PLAYER_SPEED = 6.0
- RELOAD_MOVE_SPEED_MULT = 0.5

Weapon:
- MAG_SIZE = 6
- START_RESERVE = 12
- RELOAD_TIME = 2.5
- FIRE_INTERVAL = 0.25
- AP_DAMAGE = 2
- RAW_DAMAGE = 1
- AP_MAX_RICOCHETS = 2
- BULLET_SPEED = 30.0

Enemies:
- RUNNER_HP = 2
- RUNNER_SPEED = 3.5
- RUNNER_MELEE_DAMAGE = 10
- RUNNER_MELEE_COOLDOWN = 1.0
- SHOOTER_HP = 2
- SHOOTER_SPEED = 2.0
- SHOOTER_RANGE = 12.0
- SHOOTER_FIRE_INTERVAL = 1.5
- SHOOTER_DAMAGE = 8
- ENEMY_BULLET_SPEED = 14.0
- AMMO_PER_KILL = 2

Cover:
- COVER_HP = 3

Waves:
- 3 waves. Wave 1: 6 runners. Wave 2: 6 runners + 2 shooters. Wave 3: 8 runners + 4 shooters.
- SPAWN_INTERVAL = 0.8

Shop prices and upgrade magnitudes are NOT in this list. Do not invent shop price constants in Stage 0. The Stage 5 debate will add them to the same file.

Arena size, wall size, camera height, and colors are not in the spec. Stage 0 may add the few geometry constants it actually reads. Pick one simple set and use it. Do not add bullet-skin, bounce-skin, or renamed ricochet constants. AP_MAX_RICOCHETS is the only ricochet constant.
