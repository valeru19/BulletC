## Здесь лежат все числа игры.
## Скрипты подключают файл через preload. На холодном запуске class_name Config ещё не в кэше.
class_name Config
extends Object

# Игрок
const PLAYER_MAX_HP: int = 100
const PLAYER_SPEED: float = 6.0
const RELOAD_MOVE_SPEED_MULT: float = 0.5
const RELOAD_HOLD_THRESHOLD: float = 0.22
const RELOAD_FAST_FRACTION: float = 0.5
const RELOAD_FAST_MOVE_MULT: float = 0.8
const RELOAD_LONG_MOVE_MULT: float = 0.35
const RELOAD_FAST_DANGER: float = 0.3
const RELOAD_LONG_DANGER: float = 1.0
const REJECT_FLASH_TIME: float = 0.15
const RIFLE_FAST_TIME: float = 1.0
const SMG_YAW: float = 0.05

# Оружие
const MAG_SIZE: int = 6
const START_RESERVE: int = 12
const RELOAD_TIME: float = 2.5
const FIRE_INTERVAL: float = 0.25
const AP_DAMAGE: int = 2
const RAW_DAMAGE: int = 1
const AP_MAX_RICOCHETS: int = 2
const BULLET_SPEED: float = 30.0

# Враги
const RUNNER_HP: int = 2
const RUNNER_SPEED: float = 3.5
const RUNNER_MELEE_DAMAGE: int = 12
const RUNNER_MELEE_COOLDOWN: float = 1.0
const SHOOTER_HP: int = 2
const SHOOTER_SPEED: float = 2.0
const SHOOTER_RANGE: float = 12.0
const SHOOTER_FIRE_INTERVAL: float = 1.5
const SHOOTER_DAMAGE: int = 8
const ENEMY_BULLET_SPEED: float = 14.0
const AMMO_PER_KILL: int = 2
const RELOAD_HUNT_SPEED: float = 5.5
const SHOOTER_HUNT_INTERVAL: float = 0.75
const RAW_KNOCKBACK: float = 9.0
const RAW_KNOCK_DECAY: float = 18.0
const RAW_STAGGER_TIME: float = 0.65
const PLAYER_RELOAD_COLOR: Color = Color(1.0, 0.55, 0.12)
const HUNT_COLOR: Color = Color(1.0, 0.72, 0.55)
const HUNT_EMISSION: float = 3.4
const STAGGER_COLOR: Color = Color(0.45, 0.45, 0.52)
const STAGGER_EMISSION: float = 0.35

# Укрытия
const COVER_HP: int = 3
const COVER_BULLET_DAMAGE: int = 1
const COVER_COLUMN_RADIUS: float = 0.7
const COVER_COLUMN_HEIGHT: float = 2.4
const COVER_BOX_SIZE: Vector3 = Vector3(1.6, 1.4, 1.6)
const COVER_COLOR: Color = Color(0.45, 0.52, 0.62)
const COVER_COLOR_BROKEN: Color = Color(0.22, 0.16, 0.14)
const COVER_MIN_SCALE: float = 0.72
const COVER_HIDE_DISTANCE: float = 2.6
const COVER_LINE_TOLERANCE: float = 1.5
const SHOOTER_TARGET_INTERVAL: float = 0.5
const COVER_COLUMN_POSITIONS: Array[Vector3] = [
	Vector3(7, 0, 7), Vector3(7, 0, -7), Vector3(-7, 0, 7), Vector3(-7, 0, -7)
]
const COVER_BOX_POSITIONS: Array[Vector3] = [
	Vector3(12, 0, 0), Vector3(-12, 0, 0), Vector3(0, 0, 12), Vector3(0, 0, -12)
]

# Волны
const WAVE_COUNT: int = 6
const WAVE_1_RUNNERS: int = 6
const WAVE_2_RUNNERS: int = 6
const WAVE_2_SHOOTERS: int = 2
const WAVE_3_RUNNERS: int = 8
const WAVE_3_SHOOTERS: int = 4
const SPAWN_INTERVAL: float = 0.5

# Слои столкновений. Бит 1 — мир, поэтому тело без своего слоя всё равно встречает пол.
const LAYER_WORLD: int = 1
const LAYER_PLAYER: int = 2
const LAYER_ENEMY: int = 4
const LAYER_COVER: int = 8
const LAYER_PLAYER_BULLET: int = 16
const LAYER_ENEMY_BULLET: int = 32

const MASK_MOVE: int = LAYER_WORLD | LAYER_COVER
const MASK_PLAYER_BULLET: int = LAYER_WORLD | LAYER_ENEMY | LAYER_COVER
const MASK_ENEMY_BULLET: int = LAYER_WORLD | LAYER_PLAYER | LAYER_COVER

# Геометрия арены.
const ARENA_HALF_EXTENT: float = 20.0
const WALL_HEIGHT: float = 3.0
const WALL_THICKNESS: float = 1.0
const FLOOR_THICKNESS: float = 1.0
const PLAYER_SPAWN: Vector3 = Vector3(0, 0, 0)
const CAMERA_PITCH_DEGREES: float = 60.0
const CAMERA_DISTANCE: float = 24.0
const BACKGROUND_COLOR: Color = Color(0.02, 0.02, 0.025)
const AMBIENT_COLOR: Color = Color(0.25, 0.25, 0.3)
const AMBIENT_ENERGY: float = 0.35
const LIGHT_ENERGY: float = 0.85
const LIGHT_YAW_DEGREES: float = 45.0
const LIGHT_ELEVATION_DEGREES: float = 40.0
const FLOOR_COLOR: Color = Color(0.08, 0.08, 0.09)
const WALL_COLOR: Color = Color(0.14, 0.14, 0.16)

# Тело игрока и следование камеры.
const PLAYER_RADIUS: float = 0.4
const PLAYER_HEIGHT: float = 1.6
const PLAYER_FLOOR_CLEARANCE: float = 0.02
const PLAYER_COLOR: Color = Color(0.15, 0.95, 1.0)
const PLAYER_EMISSION_ENERGY: float = 2.0
const PLAYER_NOSE_SIZE: Vector3 = Vector3(0.16, 0.16, 0.45)
const PLAYER_NOSE_OFFSET: float = 0.55
const CAMERA_FOLLOW_SPEED: float = 8.0
const AIM_PLANE_Y: float = 0.0
const AIM_MIN_DISTANCE: float = 0.15
const AIM_RAY_EPSILON: float = 0.0001

# Тело пули.
const MUZZLE_DISTANCE: float = 0.9
const BULLET_RADIUS: float = 0.12
const BULLET_HEIGHT: float = 0.8
const BULLET_LIFETIME: float = 3.0
const BULLET_COLOR: Color = Color(1.0, 0.82, 0.25)
const RAW_BULLET_COLOR: Color = Color(0.78, 0.78, 0.8)
const BULLET_EMISSION_ENERGY: float = 3.0
const TRACER_LENGTH: float = 0.7
const TRACER_THICKNESS: float = 0.05
const RICOCHET_NUDGE: float = 0.08
const BULLET_HIT_STEPS: int = 4
const BULLET_POOL_LIMIT: int = 32
const POOL_PARK_POSITION: Vector3 = Vector3(0.0, -100.0, 0.0)

# Враги и волны.
const ENEMY_RADIUS: float = 0.35
const ENEMY_HEIGHT: float = 1.4
const ENEMY_EYE_HEIGHT: float = 0.7
const ENEMY_PROBE_DISTANCE: float = 2.2
const ENEMY_FLANK_STEP: float = 2.0
const ENEMY_NOSE_SIZE: Vector3 = Vector3(0.14, 0.14, 0.4)
const ENEMY_NOSE_OFFSET: float = 0.45
const ENEMY_EMISSION_ENERGY: float = 1.6
const RUNNER_COLOR: Color = Color(1.0, 0.16, 0.18)
const SHOOTER_COLOR: Color = Color(1.0, 0.45, 0.08)
const RUNNER_MELEE_RANGE: float = 1.3
const ENEMY_BULLET_COLOR: Color = Color(1.0, 0.4, 0.12)
const SPAWN_EDGE_INSET: float = 1.5
const SPAWN_MIN_PLAYER_DISTANCE: float = 8.0
const SPAWN_ATTEMPTS: int = 4
const ARENA_SIDE_COUNT: int = 4
const COVER_BONUS_HP: int = 1
const RELOAD_LEVEL_SCALE: float = 0.8
const RELOAD_MAX_LEVEL: int = 2
const MAG_BONUS: int = 2
const MAG_MAX_LEVEL: int = 1
const SHOP_RELOAD_COST: int = 4
const SHOP_COVER_COST: int = 6
const SHOP_MAG_COST: int = 8
const SHOP_PANEL_WIDTH: float = 460.0
const SHOP_PANEL_HEIGHT: float = 320.0
const SHOP_PANEL_PADDING: float = 16.0
const SHOP_ROW_GAP: float = 8.0
const SHOP_BUTTON_HEIGHT: float = 40.0
const SHOP_TITLE_FONT_SIZE: int = 28
const SHOP_PANEL_COLOR: Color = Color(0.08, 0.09, 0.12, 0.94)
const HUD_END_FONT_SIZE: int = 48
const SHOP_CANVAS_LAYER: int = 10

# Интерфейс.
const HUD_CANVAS_LAYER: int = 20
const HUD_PANEL_WIDTH: float = 320.0
const HUD_BOTTOM_MARGIN: float = 28.0
const HUD_BOTTOM_OFFSET: float = 210.0
const HUD_BAR_HEIGHT: float = 16.0
const HUD_AMMO_FONT_SIZE: int = 42
const HUD_INFO_FONT_SIZE: int = 20
const HUD_TEXT_COLOR: Color = Color(0.95, 0.95, 0.95)
const HUD_BAR_BG_COLOR: Color = Color(0.12, 0.12, 0.14)
const HUD_GAIN_COLOR: Color = Color(0.45, 0.95, 0.55)
const HUD_LOSS_COLOR: Color = Color(1.0, 0.45, 0.35)
const AP_CELL_COLOR: Color = Color(0.95, 0.78, 0.28)
const RAW_CELL_COLOR: Color = Color(0.55, 0.55, 0.58)
const HUD_POPUP_FONT_SIZE: int = 28
const HUD_POPUP_LIFETIME: float = 1.0
const HUD_POPUP_RISE: float = 48.0
const HUD_POPUP_STACK: float = 32.0
const HUD_DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.55)
const HUD_PAUSE_FONT_SIZE: int = 48
const HUD_END_PANEL_WIDTH: float = 420.0
const HUD_END_PANEL_HEIGHT: float = 220.0

# Новые числа. Старые урон, скорости, время перезарядки и цены магазина не менять.
const FX_POOL_LIMIT: int = 48
const DECAL_POOL_LIMIT: int = 24
const CASING_POOL_LIMIT: int = 16
const DEBRIS_POOL_LIMIT: int = 20
const FX_LIFETIME: float = 0.45
const CASING_LIFETIME: float = 2.5
const DEBRIS_LIFETIME: float = 4.0
const DECAL_LIFETIME: float = 8.0
const MUZZLE_LIGHT_ENERGY: float = 2.4
const MUZZLE_LIGHT_TIME: float = 0.05
const SHAKE_SHOT: float = 0.04
const SHAKE_BREAK: float = 0.12
const SHAKE_BLAST: float = 0.28
const SHAKE_DECAY: float = 1.4
const HIT_STOP_SCALE: float = 0.2
const HIT_STOP_TIME: float = 0.045
const VIGNETTE_ALPHA: float = 0.45
const SUPPRESS_RADIUS: float = 1.4
const SUPPRESS_SHAKE: float = 0.08
const SPREAD_STEP: float = 0.012
const SPREAD_MAX: float = 0.08
const SPREAD_MOVE: float = 0.03
const SPREAD_RECOVER: float = 0.06
const GLOW_INTENSITY: float = 0.45
const FOG_DENSITY: float = 0.018

const METAL_HP: int = 5
const WOOD_HP: int = 2
const BARREL_HP: int = 1
const BLAST_RADIUS: float = 3.2
const BLAST_DAMAGE: int = 8
const BLAST_PLAYER_DAMAGE: int = 18
const BARREL_CHAIN_RADIUS: float = 3.4

const HEAVY_HP: int = 10
const HEAVY_SPEED: float = 1.8
const HEAVY_RAW_DAMAGE: int = 1
const SHIELD_HP: int = 6
const SHIELD_SPEED: float = 2.2
const SHIELD_BLOCK_DOT: float = 0.35
const SHIELD_BLOCK_HITS: int = 4
const SHIELD_OPEN_TIME: float = 1.4
const GRENADE_TIME: float = 1.1
const GRENADE_WARN: float = 0.45
const GRENADE_INTERVAL: float = 3.2
const SAPPER_HP: int = 3
const SAPPER_SPEED: float = 4.2
const SAPPER_BLAST_RANGE: float = 1.6
const TELEGRAPH_TIME: float = 0.35
const AP_PIERCE_LIMIT: int = 8
const SHOOTER_LEAD_TIME: float = 0.35
const SHOOTER_RETREAT_TIME: float = 1.4

const SHOTGUN_TUBE: int = 4
const SHOTGUN_RESERVE: int = 8
const SHOTGUN_SHELL_TIME: float = 0.7
const SHOTGUN_FAST_SHELL_SCALE: float = 0.5
const SHOTGUN_FIRE_INTERVAL: float = 0.55
const SHOTGUN_START_TUBE: int = 2
const SHOTGUN_PELLETS: int = 5
const SHOTGUN_SPREAD: float = 0.12
const SHOTGUN_AP_DAMAGE: int = 2
const SHOTGUN_RAW_DAMAGE: int = 1
const PICKUP_RANGE: float = 1.4
const RIFLE_COLOR: Color = Color(0.78, 0.86, 0.95)
const SHOTGUN_COLOR: Color = Color(0.95, 0.82, 0.28)
const SHELL_COLOR: Color = Color(0.92, 0.55, 0.16)

const RUN_SEED: int = 0
const EVENT_WARN_TIME: float = 1.2
const EVENT_RISK_HURT: int = 18
const BLACKOUT_TIME: float = 8.0
const BLACKOUT_AMBIENT: float = 0.02
const DROP_AMMO_CHANCE: float = 0.12
const DROP_HEAL_CHANCE: float = 0.08
const DROP_AMMO_AMOUNT: int = 2
const DROP_HEAL_AMOUNT: int = 25
const SUPPLY_AMMO: int = 6
const SUPPLY_LIFE: float = 12.0
const SWITCH_AMMO: int = 6
const COURIER_AMMO: int = 8

const SHOP_OFFER_COUNT: int = 3
const SHOP_SPREAD_COST: int = 5
const SHOP_PIERCE_COST: int = 6
const SHOP_RICOCHET_COST: int = 6
const SHOP_BARREL_COST: int = 4
const SHOP_RELOAD_MOVE_COST: int = 5
const SHOP_LAST_FLOOR: int = 2
const MERCHANT_AMMO_COST: int = 4
const MERCHANT_HEAL_COST: int = 5
const MERCHANT_SHELL_COST: int = 4
const MERCHANT_SHOTGUN_COST: int = 8
const MERCHANT_PACK_AMMO: int = 8
const MERCHANT_PACK_SHELLS: int = 6
const MERCHANT_PACK_HEAL: int = 30
const REWARD_AMMO: int = 6
const REWARD_SHELLS: int = 4
const REWARD_HEAL: int = 25
const ELITE_REWARD_MULT: int = 2
const REST_HEAL_FRACTION: float = 0.4
const MAGNET_SPEED: float = 14.0
const DODGE_COOLDOWN: float = 4.0
const DODGE_SPEED: float = 18.0
const DODGE_IFRAME: float = 0.28
const GADGET_HEAL: int = 40
const GADGET_MINE_LIFE: float = 14.0
const GADGET_TURRET_LIFE: float = 8.0
const ALTAR_HP_COST: int = 20
const OFFER_PANEL_WIDTH: float = 280.0
const THREAT_BASE: int = 6
const THREAT_PER_FLOOR: int = 3
const THREAT_ELITE: int = 4
const THREAT_BOSS: int = 8
const THREAT_EXTRA_WAVE: float = 0.35
const WAVE_GAP: float = 0.55
const ENEMY_THREAT: Dictionary = {
	&"runner": 1,
	&"shooter": 2,
	&"heavy": 3,
	&"shield": 3,
	&"grenadier": 3,
	&"sapper": 3,
	&"elite": 5,
	&"swarm": 1,
	&"charger": 2,
	&"sniper": 3,
	&"medic": 3,
	&"saboteur": 3,
	&"summoner": 4,
}
const ENEMY_CAP: Dictionary = {
	&"runner": 6, &"shooter": 4, &"heavy": 2, &"shield": 2, &"grenadier": 2,
	&"sapper": 2, &"elite": 2, &"swarm": 6, &"charger": 3, &"sniper": 2,
	&"medic": 1, &"saboteur": 2, &"summoner": 1,
}
const WAVE_TYPES_EARLY: int = 3
const WAVE_TYPES_LATE: int = 4
const SNIPER_HP: int = 3
const SNIPER_SPEED: float = 2.2
const SNIPER_RANGE: float = 14.0
const SNIPER_DAMAGE: int = 10
const SNIPER_LASER: float = 1.0
const CHARGER_HP: int = 4
const CHARGER_SPEED: float = 3.2
const CHARGER_DASH: float = 14.0
const CHARGER_WIND: float = 0.55
const CHARGER_HIT: int = 12
const SWARM_HP: int = 1
const SWARM_SPEED: float = 4.4
const SWARM_DAMAGE: int = 8
const MEDIC_HP: int = 4
const MEDIC_SPEED: float = 2.6
const MEDIC_HEAL: int = 2
const MEDIC_INTERVAL: float = 2.4
const MEDIC_CHAIN: float = 3.2
const SUMMON_HP: int = 5
const SUMMON_SPEED: float = 2.0
const SUMMON_INTERVAL: float = 4.0
const SUMMON_PORTAL: float = 1.0
const SABOTEUR_HP: int = 3
const SABOTEUR_SPEED: float = 3.4
const SABOTEUR_FUSE: float = 1.2
const AFFIX_FAST: float = 1.28
const AFFIX_REGEN: float = 2.0
const AFFIX_BLINK: float = 0.7
const BOSS_HP: int = 36
const MINI_HP: int = 16
const BOSS_SPEED: float = 2.4
const BOSS_MELEE: int = 12
const BOSS_SHOT: int = 8
const BOSS_SLAM: int = 14
const BOSS_SLAM_RADIUS: float = 3.6
const BOSS_WIND_MELEE: float = 0.45
const BOSS_WIND_BIG: float = 0.85
const SPREAD_LEVEL_SCALE: float = 0.7
const SPREAD_MAX_LEVEL: int = 2
const PIERCE_MAX_LEVEL: int = 2
const RICOCHET_MAX_LEVEL: int = 1
const RELOAD_MOVE_MAX_LEVEL: int = 2
const RELOAD_MOVE_STEP: float = 0.15
const BARREL_PLATE_HP: int = 1

# Меню этапа 14. Боевые числа выше не менялись.
const UI_LAYER: int = 30
const UI_NEON: Color = Color(0.25, 0.95, 1.0)
const UI_AMBER: Color = Color(1.0, 0.62, 0.18)
const UI_PANEL: Color = Color(0.04, 0.06, 0.09, 0.94)
const UI_BUTTON: Color = Color(0.08, 0.12, 0.16, 1.0)
const MENU_ORBIT_SPEED: float = 0.18
const FX_QUALITY_DEFAULT: int = 1
const SHAKE_SCALE_DEFAULT: float = 1.0

# Карта этажа и генератор арен. Размеры комнат в клетках, шаг клетки 2 м.
const GRID_STEP: float = 2.0
const MIN_LANE_WIDTH: float = 3.0
const DOOR_CLEARANCE: float = 2.0
const COVER_DENSITY_MIN: float = 0.035
const COVER_DENSITY_MAX: float = 0.22
const ARENA_SCORE_MIN: float = 2.0
const ARENA_REGEN_TRIES: int = 8
const MAP_FLOOR_COUNT: int = 3
const MAP_ROOMS_MIN: int = 8
const MAP_ROOMS_MAX: int = 10
const ARENA_SIZE_SMALL: int = 6
const ARENA_SIZE_MEDIUM: int = 8
const BIOME_NAMES: PackedStringArray = ["Склад", "Цех", "Ночной двор"]
const BIOME_COLORS: Array[Color] = [
	Color(0.11, 0.12, 0.14),
	Color(0.13, 0.11, 0.09),
	Color(0.08, 0.1, 0.13),
]
const HAZARD_RADIUS: float = 0.85
const HAZARD_PLATE_WARN: float = 0.35
const HAZARD_PLATE_ON: float = 0.45
const HAZARD_PLATE_OFF: float = 0.85
const HAZARD_PLATE_DAMAGE: int = 6
const HAZARD_FIRE_TICK: float = 0.45
const HAZARD_FIRE_DAMAGE: int = 4
const HAZARD_GAS_FUSE: float = 0.75
const HAZARD_GAS_RANGE: float = 1.7
const HAZARD_DEBRIS_WARN: float = 0.85
const HAZARD_DEBRIS_GAP: float = 3.2
const HAZARD_DEBRIS_DAMAGE: int = 10
const HAZARD_BELT_PUSH: float = 4.5
const HAZARD_BELT_TICK: float = 0.8
const HAZARD_BELT_DAMAGE: int = 2
const TURRET_WARN: float = 0.35
const TURRET_PLAYER_WARN: float = 0.75
const TURRET_GAP: float = 1.15
const TURRET_DAMAGE: int = 2
const TURRET_PLAYER_DAMAGE: int = 8
const TURRET_HP: int = 4
const NIGHT_LIGHT_DIM: float = 0.42
const TACTICAL_IDLE_TIME_SCALE: float = 0.05
const HARD_HP: float = 1.45
const HARD_DAMAGE: float = 1.35
const HARD_PRICE: float = 1.4
const THREAT_DEPTH_CAP: int = 9
const MUTATOR_RESERVE: int = 4
const DARK_LIGHT: float = 0.28
const SCORE_KILL: int = 10
const SCORE_FLOOR: int = 100
const SCORE_WIN: int = 500
