## Здесь лежат все числа игры.
## Скрипты подключают файл через preload. На холодном запуске class_name Config ещё не в кэше.
## Док: docs/BALANCE.md › Баланс по коду; docs/DESIGN_BIBLE.md › 1. Шкала, объекты, сложность
class_name Config
extends Object

## Игрок
const PLAYER_MAX_HP: int = 100
## Пул бронежилета героя. Входящий урон сначала снимает пул, остаток — здоровье.
const PLAYER_ARMOR_MAX: int = 100
## Усиленный бронежилет. Только пункт снабжения.
const PLAYER_ARMOR_HEAVY: int = 150
const ARMOR_SHARD: int = 5
const ARMOR_VEST: int = 25
const ARMOR_BODY: int = 50
const PLAYER_SPEED: float = 6.0
const RELOAD_HOLD_THRESHOLD: float = 0.22
const RELOAD_FAST_FRACTION: float = 1.0 / 3.0
const RELOAD_FAST_MOVE_MULT: float = 0.8
const RELOAD_LONG_MOVE_MULT: float = 0.55
const RELOAD_FAST_DANGER: float = 0.3


## Сколько патронов кладёт короткое R: треть обоймы, не меньше одного.
static func fast_rounds(cap: int) -> int:
	return maxi(1, (cap + 2) / 3)


## Делит удар по герою: сначала пул бронежилета, остаток в здоровье.
## x — урон здоровью, y — броня после удара.
static func split_player_hit(amount: int, armor_now: int) -> Vector2i:
	var hit := maxi(0, amount)
	var pool := maxi(0, armor_now)
	var take := mini(pool, hit)
	return Vector2i(hit - take, pool - take)


const RELOAD_LONG_DANGER: float = 1.0
const REJECT_FLASH_TIME: float = 0.15
## Этап 33: id "rifle" — штурмовая винтовка. Одиночный режим — поле single у профиля.
const RIFLE_FAST_TIME: float = 1.0
const RIFLE_SINGLE_INTERVAL: float = 0.30
const RIFLE_BURST_COUNT: int = 4
const RIFLE_BURST_INTERVAL: float = 0.08
const RIFLE_BURST_TAIL: float = 0.35
const SMG_YAW: float = 0.05

## Оружие
const MAG_SIZE: int = 30
const START_RESERVE: int = 120
const RELOAD_TIME: float = 2.2
const FIRE_INTERVAL: float = 0.12
## Урон обычного патрона штурмовой. Бронебойный (9) лежит в профиле и включится на этапе 34.
const AP_DAMAGE: int = 11
const RAW_DAMAGE: int = 6
const SCRAP_START: int = 0
const START_GRENADES: int = 2
const START_REVOLVER_SCORE_MULT: float = 1.25
## Шрапнель гранатомёта. Числа уточняются в разделе E.
const SHRAPNEL_DAMAGE_MULT: float = 0.85
const SHRAPNEL_RADIUS_MULT: float = 1.25
const SHRAPNEL_COVER_MULT: float = 0.5
## Калибруется. Обычный труп в операции.
const SCRAP_PER_KILL: int = 2
## Калибруется. Элита и офицер в операции.
const SCRAP_ELITE_MIN: int = 8
const SCRAP_ELITE_MAX: int = 12
## Калибруется. Командир группы.
const SCRAP_MINI_MIN: int = 15
const SCRAP_MINI_MAX: int = 25
## Калибруется. Командир объекта.
const SCRAP_BOSS_MIN: int = 25
const SCRAP_BOSS_MAX: int = 40
## Калибруется. Дроп патронов и Средств по объектам склад / цех / двор.
const FLOOR_LOOT: Array[float] = [1.0, 1.5, 2.2]
const AMMO_PER_SCRAP: int = 8
const SPECIAL_PER_SCRAP: int = 4
const AP_MAX_RICOCHETS: int = 2
const BULLET_SPEED: float = 30.0

## Враги
const RUNNER_HP: int = 30
const RUNNER_SPEED: float = 3.5
const RUNNER_MELEE_DAMAGE: int = 12
const RUNNER_MELEE_COOLDOWN: float = 1.0
const SHOOTER_HP: int = 30
const SHOOTER_SPEED: float = 2.0
const SHOOTER_RANGE: float = 12.0
const SHOOTER_FIRE_INTERVAL: float = 0.75
const SHOOTER_DAMAGE: int = 6
const ENEMY_BULLET_SPEED: float = 14.0
const AMMO_PER_KILL: int = 2
## Сколько обычных патронов (или гильз) падает с трупа. Диапазон включительный.
## J-fix1: база каталога +15% к вилкам H, скрытый множитель дропа снят.
const AMMO_DROP: Dictionary = {
	&"swarm": Vector2i(5, 8),
	&"runner": Vector2i(9, 14),
	&"shooter": Vector2i(16, 25),
	&"charger": Vector2i(10, 17),
	&"grenadier": Vector2i(13, 20),
	&"medic": Vector2i(7, 12),
	&"saboteur": Vector2i(8, 13),
	&"sapper": Vector2i(12, 18),
	&"sniper": Vector2i(6, 9),
	&"summoner": Vector2i(9, 15),
	&"heavy": Vector2i(26, 37),
	&"shield": Vector2i(14, 21),
	&"elite": Vector2i(28, 41),
	&"mini_0": Vector2i(35, 51),
	&"mini_1": Vector2i(37, 53),
	&"mini_2": Vector2i(39, 55),
	&"boss_0": Vector2i(46, 64),
	&"boss_1": Vector2i(55, 74),
	&"boss_2": Vector2i(64, 87),
	&"courier": Vector2i(21, 32),
}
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
const COVER_HP: int = 360
const COVER_BULLET_DAMAGE: int = 1
const COVER_COLUMN_RADIUS: float = 0.7
const COVER_COLUMN_HEIGHT: float = 2.4
const COVER_BOX_SIZE: Vector3 = Vector3(1.6, 1.4, 1.6)
const LOW_COVER_HEIGHT: float = 0.9
const LOW_COVER_REACH: float = 1.2
const LOW_COVER_PROTECT: float = 1.5
const CARRIAGE_HEIGHT: float = 0.9
const BARREL_HEIGHT: float = 0.9
const COVER_COLOR: Color = Color(0.45, 0.52, 0.62)
const COVER_COLOR_BROKEN: Color = Color(0.22, 0.16, 0.14)
const COVER_MIN_SCALE: float = 1.0
## Расстановка G-fix2. Бочки в счёт не входят.
const COVER_LARGE_N: Vector2i = Vector2i(5, 7)
const COVER_SMALL_N: Vector2i = Vector2i(2, 4)
const COVER_HALL_N: Vector2i = Vector2i(0, 0)
## Зазор между укрытиями и стеной: вплотную или не меньше этого.
const COVER_GAP_M: float = 2.6
## Укрытий, бочек и опасностей нет ближе этого к дверям и устьям коридоров.
const COVER_DOOR_CLEAR_M: float = 3.0
## Диаметр свободного круга в центре арены командира.
const ARENA_CENTER_M: float = 16.0
const COVER_PROP_HP: int = 600
const COVER_CRACK_RATIO: float = 0.66
const COVER_WRECK_RATIO: float = 0.33
const COVER_DEBRIS_H: float = 0.08
const STUB_REWARD_CHANCE: float = 0.5
const PLATE_WIDTH: float = 2.0
const PLATE_HEIGHT: float = 1.3
const PLATE_THICK: float = 0.2
const PLATE_ROOF_SIZE: Vector3 = Vector3(2.0, 0.2, 2.0)
const PLATE_ROOF_Y: float = 2.1
const ASSEMBLED_SHARE_MIN: float = 0.20
const ASSEMBLED_SHARE_MAX: float = 0.30
const FADE_COVER_SHARE: float = 0.70
const FADE_WALL_SHARE: float = 0.85
const FADE_ALPHA: float = 0.1
const FADE_TIME: float = 0.20
const FADE_MAX: int = 8
const FADE_HZ: float = 10.0
const FADE_RAYS: int = 8
const COVER_HIDE_DISTANCE: float = 2.6
const COVER_LINE_TOLERANCE: float = 1.5
const SHOOTER_TARGET_INTERVAL: float = 0.5
const COVER_COLUMN_POSITIONS: Array[Vector3] = [
	Vector3(7, 0, 7),
	Vector3(7, 0, -7),
	Vector3(-7, 0, 7),
	Vector3(-7, 0, -7),
]
const COVER_BOX_POSITIONS: Array[Vector3] = [
	Vector3(12, 0, 0),
	Vector3(-12, 0, 0),
	Vector3(0, 0, 12),
	Vector3(0, 0, -12),
]

# Волны
const SPAWN_INTERVAL: float = 0.5
## Стартовые, калибруются. Дверь ближе этого не берёт группу (решение заказчика).
const SPAWN_DOOR_MIN_M: float = 8.0
## Стартовые, калибруются. Нет доступных дверей — ждать, затем самая дальняя.
const SPAWN_DOOR_WAIT: float = 5.0
## Стартовые, калибруются. Мигание лампы у двери сзади / вне экрана.
const SPAWN_WARN_TIME: float = 1.5
## Стартовые, калибруются. Игрок в проёме — дверь этой группе не дают.
const SPAWN_MOUTH_PLAYER: float = 1.0
## Стартовые, калибруются. Тело у проёма — следующий ждёт.
const SPAWN_MOUTH_BODY: float = 1.2

## Слои
# Слои столкновений. Бит 1 — мир, поэтому тело без своего слоя всё равно встречает пол.
const LAYER_WORLD: int = 1
const LAYER_PLAYER: int = 2
const LAYER_ENEMY: int = 4
const LAYER_COVER: int = 8
const LAYER_PLAYER_BULLET: int = 16
const LAYER_ENEMY_BULLET: int = 32
const LAYER_WINDOW: int = 64

# Мир и ящики. Ходы игрока и командира, лучи взгляда, пробы застревания. Окно ход не режет взгляд.
const MASK_SOLID: int = LAYER_WORLD | LAYER_COVER
# Тела: мир, укрытия и окна. Пуля и взгляд окно не маскируют.
const MASK_BODY: int = LAYER_WORLD | LAYER_COVER | LAYER_WINDOW
# Рядовые: мир, ящики, окна и другие враги. Игрок в маску не входит.
const MASK_MOVE: int = LAYER_WORLD | LAYER_COVER | LAYER_WINDOW | LAYER_ENEMY
const MASK_PLAYER_BULLET: int = LAYER_WORLD | LAYER_ENEMY | LAYER_COVER
const MASK_ENEMY_BULLET: int = LAYER_WORLD | LAYER_PLAYER | LAYER_COVER

## Форма комнаты
# Геометрия арены.
## Запас для осады, меню и систем без маски. Помещение считает границы по маске клеток.
const ARENA_HALF_EXTENT: float = 20.0
const LANE_CELLS: int = 3
## Проход на сетке 2 м. Коридор 4 м (2 клетки, стены по сетке). HALL_CLEAR_M — порог узкого для карты пути, не ширина коридора.
const LANE_CELLS_CORRIDOR: int = 2
const CORRIDOR_CLEAR_M: float = 4.0
const HALL_CLEAR_M: float = 2.4
## Комнаты G-fix2. Большая 22–28 м, малая и небоевая 14–18 м, арена командира 28–34 м.
const LAYOUT_VER: int = 3
const ROOM_LARGE_M: Array[float] = [22.0, 24.0, 26.0, 28.0]
const ROOM_SMALL_M: Array[float] = [14.0, 16.0, 18.0]
const ROOM_SERVICE_M: Array[float] = [14.0, 16.0, 18.0]
const ROOM_ARENA_M: Array[float] = [28.0, 30.0, 32.0, 34.0]
const ROOM_LARGE_MIN: int = 1
const ROOM_LARGE_MAX: int = 2
const CORRIDOR_LEN_M: Vector2 = Vector2(4.0, 10.0)
const CORRIDOR_LONG_M: Vector2 = Vector2(4.0, 10.0)
const CORRIDOR_WIDE_CELLS: int = 2
const CORRIDOR_TECH_CELLS: int = 2
const CORRIDOR_WIDE_INSET_M: float = 0.0
const CORRIDOR_TECH_OUTSET_M: float = 0.0
const CORRIDOR_WIDE_SLACK_M: float = 0.05
## Одновременно в коридоре не больше стольких тел; остальные ждут у входа.
const CORRIDOR_CAP: int = 3
## Впереди по оси ближе этого — не обгонять.
const CORRIDOR_AHEAD_M: float = 1.4
const BOSS_KIT_N: int = 2
const FLANK_SHARE: float = 0.33
const NAV_FAR: float = 10.0
## Контактные (боевик, собаки, таран): транзит дальше 7 м / чужая комната / нет взгляда.
## Бой — та же комната, взгляд и ≤ 6 м. Дальние на пост не смотрят эти пороги.
const TRANSIT_DIST: float = 7.0
const ENGAGE_DIST: float = 6.0
## Смена поста дальнего не чаще, кроме урона, потери взгляда и слома укрытия.
const SHOOTER_HOLD: float = 0.8
## Зазор точки пути от выпуклого угла: плюс радиус тела.
const NAV_CORNER_MARGIN: float = 0.4
## Слот и пост не ближе радиус тела + этот зазор к стене или укрытию.
const NAV_SLOT_WALL_PAD: float = 0.3
## Пост и ожидание: не ближе радиус тела + этот зазор; две стены сразу — угол.
const POST_WALL_PAD: float = 0.6
## После выхода игрока отряд ждёт столько, затем идёт в соседнюю (CONSOLIDATE).
const ROOM_ADVANCE_DELAY: float = 2.5
## Максимум тел в одном отряде натиска через коридор.
const PUSH_SQUAD_N: int = 5
const ROOM_ST_HOSTILE := &"HOSTILE"
const ROOM_ST_CONTESTED := &"CONTESTED"
const ROOM_ST_PLAYER := &"PLAYER"
const ROOM_ST_CONSOLIDATE := &"CONSOLIDATE"
## Уже «узко»: расталкивание только вдоль прохода, не в борт.
const HALL_SIDE_M: float = 3.0
const WALL_HEIGHT: float = 3.0
const PARTITION_HEIGHT: float = 1.15
const PARTITION_THICK: float = 0.28
const WALL_THICKNESS: float = 1.0
const FLOOR_THICKNESS: float = 1.0
const PLAYER_SPAWN: Vector3 = Vector3(0, 0, 0)
const CAMERA_PITCH_DEGREES: float = 60.0
const CAMERA_DISTANCE: float = 24.0
const CAMERA_ZOOM_STEPS: Array[float] = [16.0, 18.0, 20.0, 22.0, 24.0]
const CAMERA_ZOOM_START: int = 3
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
## Доля ширины экрана: камера уходит к прицелу, курсор у края.
const CAMERA_LEAD_SHARE: float = 1.0 / 6.0
## Прыжок через низкое укрытие: длительность, высота дуги модели, запас за укрытием.
const VAULT_TIME: float = 0.5
const VAULT_ARC: float = 0.55
const VAULT_LAND_PAD: float = 0.25
## Обзор неоткрытой комнаты: лучей через проём, не чаще смены клетки.
const FOG_RAYS: int = 3
const FOG_EYE_Y: float = 1.2
const FOG_FLOOR_Y: float = 0.04
const FOG_PLANE_Y: float = 0.03
## Силуэт за стеной: приглушение цвета, без лучей на тело.
const SILHOUETTE_ALPHA: float = 0.42
const SILHOUETTE_BIAS: float = 0.002


## Шаг зума внутри массива, без выхода за края.
static func zoom_index(index: int) -> int:
	return clampi(index, 0, CAMERA_ZOOM_STEPS.size() - 1)


## Дистанция камеры на шаге зума.
static func zoom_distance(index: int) -> float:
	return CAMERA_ZOOM_STEPS[zoom_index(index)]


## Смещение камеры при данной дистанции.
static func camera_offset_at(distance: float) -> Vector3:
	var pitch: float = deg_to_rad(CAMERA_PITCH_DEGREES)
	return Vector3(0.0, distance * sin(pitch), distance * cos(pitch))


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
const TACTICS_TICK: float = 0.4
const MAX_MELEE_ATTACKERS: int = 3
const MELEE_TOKENS: Array = [3, 5, 8]
const SHOT_TOKENS: Array = [3, 5, 7]
const MELEE_RELOAD_EXTRA: int = 2
const MAX_SHOOTERS_ACTIVE: int = 3
const RING_RADIUS: float = 4.0
# Упреждение, слоты окружения, тела. Калибруются при ручном тесте.
const PREDICT_WINDOW: float = 0.25
const LEAD_ERROR: float = 0.45
const LEAD_RUNNER: float = 0.6
const LEAD_SWARM: float = 0.4
const LEAD_CHARGER: float = 0.93
const LEAD_BOSS_CHARGE: float = 1.55
const LEAD_SHOOTER: float = 0.8
const LEAD_GRENADE: float = 1.7
const SLOT_COUNT: int = 10
const SLOT_MIN_ANGLE: float = 0.436332313
const SLOT_TANGENT: float = 1.15
const SLOT_CLOSE_RADIUS: float = 1.15
# 4,0 / 2,25 / 5,5, не 3,0 / 2,0 / 4,0: слоты шире тела+расталкивания, иначе пары режутся на
# CIRCLE_OVERLAP.
const SLOT_RADIUS: Dictionary = { &"runner": 4.0, &"swarm": 2.25, &"charger": 5.5 }
const SLOT_BEARINGS: Array[float] = [
	0.0,
	0.384,
	-0.384,
	1.309,
	-1.309,
	1.833,
	-1.833,
	3.1416,
	2.618,
	-2.618,
]
const BODY_RADIUS: Dictionary = {
	&"swarm": 0.25,
	&"runner": 0.35,
	&"shooter": 0.35,
	&"sniper": 0.35,
	&"grenadier": 0.35,
	&"charger": 0.45,
	&"medic": 0.32,
}
const SEPARATION_WEIGHT: float = 3.6
const APART_CELL: float = 2.0
const RUNNER_INTERCEPT_SHARE: float = 0.6
const RUNNER_DIRECT_RANGE: float = 3.0
const RUNNER_SHIFT_ANGLE: float = 1.04719755
const RUNNER_PEEL_TIME: float = 0.85
const SWARM_BITE_CHANCE: float = 0.9
const SWARM_SLOT_MIN: float = 1.5
const SWARM_SLOT_MAX: float = 3.0
const SWARM_BOUNCE_MIN: float = 1.5
const SWARM_BOUNCE_MAX: float = 2.5
const CHARGER_DASH_TIME: float = 0.38
const CHARGER_MIN_RANGE: float = 5.0
const CHARGER_MAX_RANGE: float = 7.0
const SWARM_STAND: float = 0.28
const CHARGER_FLANK_MIN: float = 0.785398
const CHARGER_FLANK_MAX: float = 1.570796
const CHARGER_REST_MIN: float = 1.0
const CHARGER_REST_MAX: float = 1.5
const APART_STRIDE: int = 3
const FIRE_MIN_ANGLE: float = 0.6981317
const SHOOTER_LEAD_SHARE: float = 0.5
const SHOOTER_ROUTE_CHANCE: float = 0.3
const SHOOTER_ROUTE_TIME: float = 0.8
const SHOOTER_POST_MIN: float = 8.0
const SHOOTER_POST_MAX: float = 12.0
const ELITE_POST_MIN: float = 8.0
const ELITE_POST_MAX: float = 14.0
const SNIPER_TRACK: float = 0.7
const SNIPER_LOCK: float = 0.3
const SNIPER_REPOST: float = 6.0
const SNIPER_POST_MIN: float = 12.0
const SNIPER_POST_MAX: float = 22.0
const SNIPER_BULLET_SPEED: float = 36.0
const GRENADE_PRED_SHARE: float = 0.6
const GRENADE_FLOOR_WARN: float = 0.6
const GRENADE_POST_MIN: float = 10.0
const GRENADE_POST_MAX: float = 16.0
const HEAVY_POST_MIN: float = 10.0
const HEAVY_POST_MAX: float = 16.0
const HEAVY_WIND: float = 0.7
const HEAVY_BURST: int = 12
const HEAVY_DAMAGE: int = 4
const HEAVY_GAP: float = 0.25
const HEAVY_RELOAD: float = 2.5
const HEAVY_CLOSE: float = 3.0
const HEAVY_TURN: float = 1.15
const HEAVY_SPREAD: float = 0.14
const SHIELD_WIND: float = 0.5
const SHIELD_BURST: int = 3
const SHIELD_DAMAGE: int = 6
const SHIELD_GAP: float = 0.3
const SHIELD_HANG: float = 1.0
const SHIELD_RELOAD: float = 2.5
const ELITE_BURST: int = 3
const ELITE_DAMAGE: int = 8
const ELITE_GAP: float = 0.2
const ELITE_WAIT: float = 2.0
const ELITE_REPOST_MIN: float = 3.0
const ELITE_REPOST_MAX: float = 5.0
const ELITE_SPREAD: float = 0.028
const ELITE_CLOSE: float = 3.0
const ELITE_BASH_CHANCE: float = 0.25
const OFFICER_AURA: float = 7.0
const OFFICER_SPEED_BONUS: float = 0.2
const OFFICER_WAIT_CUT: float = 0.15
const OFFICER_BURST: int = 2
const OFFICER_DAMAGE: int = 5
const OFFICER_WAIT: float = 3.0
const OFFICER_CLOSE: float = 3.0
const SABOTEUR_BLAST_RADIUS: float = 1.4
const CIRCLE_CHECK_TIME: float = 40.0
const CIRCLE_RADIUS: float = 6.0
const CIRCLE_ANGLE_STD: float = 60.0
const CIRCLE_REAR_SHARE: float = 0.4
const CIRCLE_REAR_NEAR: float = 2.0
const CIRCLE_OVERLAP_PAIRS: int = 0
const CIRCLE_DAMAGE_MIN: int = 15
## Только (б) доля сзади и (в) ближний хвост. (а)(г)(д) — приёмка.
const CIRCLE_CALIBRATE: bool = true
const CIRCLE_OVERLAP_AFTER: float = 10.0
const PERF_LIVE: int = 40
## Замер кадра на потолке двора. Приёмка: худший шаг физики ≤ PERF_FRAME_MS, среднее CPU ≤
## PERF_CPU_MS.
const PERF_BODIES: int = 50
const PERF_FRAME_MS: float = 16.67
const PERF_CPU_MS: float = 13.0
## Навигация 20 Гц (каждый 3-й physics-кадр при 60). Паузы атаки — каждый кадр. Физика 60 Гц.
const AI_STRIDE: int = 3
## Дальше этой дистанции: без враг–враг, без лучей взгляда, без расталкивания.
const LOD_FAR: float = 25.0
## Кэш Steer.sees, секунды.
const SEE_CACHE: float = 0.15
## Без жетона дальше этого — покой как на посту.
const TOKEN_REST: float = 8.0
const ENEMY_MAX_SLIDES: int = 2
const STRESS_PACK: Array[int] = [20, 30, 40, 50]
const PATHS_PER_TICK: int = 4

## Навигация
## Поле расстояний по клеткам 2 м. Пересчёт 0,3 с. Просвет меряется отдельно, шаг 0,4 м.
const NAV_FLOW_TICK: float = 0.3
const NAV_CLEARANCE_STEP: float = 0.4
const NAV_NARROW_M: float = 2.4
const NAV_YIELD: float = 0.7
## G-fix1: уступание в узком проходе выключено — не заканчивалось и обнуляло скорость.
const NAV_YIELD_ENABLE: bool = false
const NAV_NO_PROGRESS: float = 1.0
const NAV_WIDE_SQUEEZE: float = 0.6
const NAV_FLANK_STRETCH: float = 1.8
const NAV_FLANK_PENALTY: float = 4.0
## G-fix1: третья карта фланга выключена. Слоты фланга не тянут в сторону от поля.
const NAV_FLANK_ENABLE: bool = false
## Менять цель слота только если новая ближе хотя бы на столько метров.
const NAV_GOAL_GAIN: float = 2.2
const NAV_INF: float = 100000.0
## Выстрел слышен во всём помещении. 80 м покрывает текущую арену; взрыв и бег не трогаем.
const NAV_HEAR_SHOT: float = 80.0
const TACTICS_STUCK: float = 1.5
const TACTIC_WINDOW: float = 6.0
const HIDE_DISTANCE: float = 1.8
const STILL_SPEED: float = 0.4
const TACTIC_ROLES: Dictionary = {
	&"runner": &"pressure",
	&"charger": &"pressure",
	&"swarm": &"pressure",
	&"shooter": &"fire",
	&"sniper": &"fire",
	&"medic": &"support",
	&"summoner": &"support",
	&"officer": &"support",
	&"heavy": &"fire",
	&"shield": &"tank",
	&"elite": &"fire",
	&"grenadier": &"grenade",
	&"sapper": &"breaker",
	&"saboteur": &"breaker",
}
const TACTIC_REACT: Dictionary = {
	&"hide": {
		&"when": "прячется",
		&"answer": "гранатомётчики и подрывники бьют укрытие, боевики заходят с фланга",
		&"flank": true,
		&"cover": true,
	},
	&"circle": {
		&"when": "кружит",
		&"answer": "стрелки перерезают путь упреждением и меняют точки",
		&"lead": 0.35,
		&"repost": true,
	},
	&"still": {
		&"when": "стоит",
		&"answer": "давление сжимает кольцо, снайпер бьёт первым",
		&"sniper": true,
		&"pressure": true,
		&"ring": 0.75,
	},
	&"press": { },
	&"reload": {
		&"when": "долгая перезарядка",
		&"answer": "ближних больше, пока перезарядка идёт",
		&"melee_extra": MELEE_RELOAD_EXTRA,
	},
}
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
const SHOP_PANEL_WIDTH: float = 540.0
const SHOP_PANEL_HEIGHT: float = 640.0
const SHOP_PANEL_PADDING: float = 16.0
const SHOP_ROW_GAP: float = 8.0
const SHOP_BUTTON_HEIGHT: float = 40.0
const SHOP_PANEL_COLOR: Color = Color(0.08, 0.09, 0.12, 0.94)
const HUD_END_FONT_SIZE: int = 48

## HUD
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
const UI_SAFE_MARGIN: float = 0.025
const UI_SAFE_MIN: float = 20.0
const UI_SCALE_MIN: float = 0.8
const UI_SCALE_MAX: float = 1.5
const UI_BASE_HEIGHT: float = 1080.0
const UI_TEXT_PX: int = 18
const UI_AMMO_PX: int = 32
const UI_FADE_RADIUS: float = 140.0
const UI_BANNER_IN: float = 0.25
const UI_BANNER_HOLD: float = 2.5
const UI_PANEL_ALPHA: float = 0.62
const UI_PANEL_FADE: float = 0.35
const LABEL_MIN_PX: int = 16
const LABEL_FONT_PX: int = 22
const LABEL_SHOW_DIST: float = 7.0
const LABEL_FADE_DIST: float = 5.0
const LABEL_MAX_VISIBLE: int = 6
const LABEL_OUTLINE: int = 4
const LABEL_TITLE_CHARS: int = 24
const LABEL_ACTION_CHARS: int = 36

# Новые числа. Старые урон, скорости, время перезарядки и цены обоймы не менять.
const FX_POOL_LIMIT: int = 48
const DECAL_POOL_LIMIT: int = 24
const CASING_POOL_LIMIT: int = 16
const DEBRIS_POOL_LIMIT: int = 20
const FX_LIFETIME: float = 0.45
const CASING_LIFETIME: float = 2.5
const DEBRIS_LIFETIME: float = 4.0
const DECAL_LIFETIME: float = 8.0
## Этап 26, 1.3: лужи и расчленение — декор без таймера, живут до конца помещения, пул с
## лимитом вытесняет самый старый след, когда лимит исчерпан (см. combat/pool.gd).
const BLOOD_POOL_LIMIT: int = 40
const GORE_POOL_LIMIT: int = 24
const BLOOD_COLOR: Color = Color(0.4, 0.02, 0.03)
const GORE_FLOOR_Y: float = 0.08
const MUZZLE_LIGHT_ENERGY: float = 2.4
const MUZZLE_LIGHT_TIME: float = 0.05
const SHAKE_SHOT: float = 0.04
const SHAKE_BREAK: float = 0.12
const SHAKE_BLAST: float = 0.28
const SHAKE_DECAY: float = 1.4
const HIT_STOP_SCALE: float = 0.2
const HIT_STOP_TIME: float = 0.045
const HIT_STOP_CAP: float = 0.07
const HIT_FLASH_TIME: float = 0.06
const RECOIL_DECAY: float = 0.7
const RECOIL_CAP: float = 0.4
const BOSS_SLOW_SCALE: float = 0.82
const BOSS_SLOW_TIME: float = 0.04
const SPARK_CAP_MID: int = 12
const SPARK_CAP_HIGH: int = 24
const PITCH_WOBBLE: float = 0.04
## Звук выстрела. Стартовые, калибруются. Пик буфера не выше SOUND_PEAK.
const SOUND_RATE: int = 22050
const SOUND_PEAK: float = 0.9
const SOUND_ATTACK_S: float = 0.018
const SOUND_ECHO_S: float = 0.14
const SOUND_DIST_REF: float = 1.4
const SOUND_WALL_GAIN: float = 0.38
const SOUND_WALL_LP: float = 0.12
const SOUND_SUPPRESS_DB: float = -7.0
const SOUND_RIFLE_RESET_S: float = 0.28
const SOUND_NEAR_M: float = 1.2
const SOUND_RIFLE_BURST_TRIM: float = 0.72
const SOUND_RIFLE_BURST_GAIN: float = 0.86
const SOUND_RIFLE_AUTO_TRIM: float = 0.70
const SOUND_RIFLE_AUTO_GAIN0: float = 0.82
const SOUND_RIFLE_AUTO_GAIN1: float = 0.18
const SOUND_RIFLE_AUTO_THUMP: float = 0.12
const SOUND_WHISTLE_S: float = 0.18
const SOUND_WHISTLE_HZ0: float = 1400.0
const SOUND_WHISTLE_HZ1: float = 700.0
const SOUND_WHISTLE_G: float = 0.16
const SOUND_PELLET_DELAY_S: float = 0.028
const SOUND_SHARD_G: float = 0.14
## Ствол: инициал, толчок, резонанс, эхо. seconds — длина базы.
const SOUND_GUN: Dictionary = {
	&"revolver": {
		"init_s": 0.048, "init_hp": 700.0, "thump_hz": 68.0, "thump_s": 0.11, "thump_g": 0.88,
		"res_hz": 1350.0, "res_s": 0.13, "res_g": 0.32, "echo_g": 0.18, "peak": 0.84, "seconds": 0.30,
	},
	&"smg": {
		"init_s": 0.022, "init_hp": 1800.0, "thump_hz": 110.0, "thump_s": 0.05, "thump_g": 0.28,
		"res_hz": 2800.0, "res_s": 0.08, "res_g": 0.42, "echo_g": 0.10, "peak": 0.62, "seconds": 0.14,
	},
	&"rifle": {
		"init_s": 0.036, "init_hp": 900.0, "thump_hz": 82.0, "thump_s": 0.08, "thump_g": 0.62,
		"res_hz": 1900.0, "res_s": 0.12, "res_g": 0.48, "echo_g": 0.16, "peak": 0.78, "seconds": 0.24,
	},
	&"shotgun": {
		"init_s": 0.050, "init_hp": 500.0, "thump_hz": 62.0, "thump_s": 0.12, "thump_g": 0.92,
		"res_hz": 1200.0, "res_s": 0.16, "res_g": 0.30, "echo_g": 0.24, "peak": 0.88, "seconds": 0.34,
	},
	&"dmr": {
		"init_s": 0.028, "init_hp": 1600.0, "thump_hz": 90.0, "thump_s": 0.07, "thump_g": 0.55,
		"res_hz": 2600.0, "res_s": 0.11, "res_g": 0.50, "echo_g": 0.14, "peak": 0.80, "seconds": 0.22,
	},
	&"sniper_rifle": {
		"init_s": 0.042, "init_hp": 750.0, "thump_hz": 64.0, "thump_s": 0.12, "thump_g": 0.90,
		"res_hz": 1750.0, "res_s": 0.15, "res_g": 0.40, "echo_g": 0.36, "peak": 0.90, "seconds": 0.40,
	},
	&"machine_gun": {
		"init_s": 0.040, "init_hp": 800.0, "thump_hz": 74.0, "thump_s": 0.10, "thump_g": 0.70,
		"res_hz": 1500.0, "res_s": 0.14, "res_g": 0.34, "echo_g": 0.12, "peak": 0.76, "seconds": 0.26,
	},
	&"launcher": {
		"init_s": 0.055, "init_hp": 400.0, "thump_hz": 60.0, "thump_s": 0.12, "thump_g": 0.95,
		"res_hz": 1100.0, "res_s": 0.18, "res_g": 0.28, "echo_g": 0.22, "peak": 0.88, "seconds": 0.42,
	},
}
## Патрон меняет инициал, резонанс и хвост.
const SOUND_AMMO: Dictionary = {
	&"fmj": { "init_mul": 1.0, "res_mul": 1.0, "res_hz": 1.0, "tail_s": 0.0, "tail_g": 0.0, "thump_mul": 1.0, "dur_mul": 1.0 },
	&"ap": { "init_mul": 0.72, "res_mul": 1.40, "res_hz": 1.28, "tail_s": 0.0, "tail_g": 0.0, "thump_mul": 0.92, "dur_mul": 0.86 },
	&"fire": { "init_mul": 0.90, "res_mul": 0.95, "res_hz": 1.05, "tail_s": 0.22, "tail_g": 0.28, "thump_mul": 1.0, "dur_mul": 1.0 },
	&"he": { "init_mul": 1.15, "res_mul": 0.70, "res_hz": 0.75, "tail_s": 0.18, "tail_g": 0.22, "thump_mul": 1.35, "dur_mul": 1.08 },
	&"shrap": { "init_mul": 0.85, "res_mul": 1.20, "res_hz": 1.45, "tail_s": 0.16, "tail_g": 0.20, "thump_mul": 0.88, "dur_mul": 1.0 },
}
## Боевые звуки кроме выстрела игрока. Стартовые, калибруются. Пик тот же SOUND_PEAK.
const SOUND_FX_ENEMY_GAIN: float = 0.72
const SOUND_FX_RELOAD_GAIN: float = 0.55
const SOUND_FX_HIT_GAIN: float = 0.62
const SOUND_FX_BLAST_GAIN: float = 0.88
const SOUND_FX_DRY_GAIN: float = 0.42
const SOUND_FX_BEAM_S: float = 0.09
const JERK_LIGHT: float = 1.6
const JERK_HEAVY: float = 0.4
const VIGNETTE_ALPHA: float = 0.45
const SUPPRESS_RADIUS: float = 1.4
const SUPPRESS_SHAKE: float = 0.08
const SPREAD_STEP: float = 0.012
const SPREAD_MAX: float = 0.08
const SPREAD_MOVE: float = 0.03
const SPREAD_RECOVER: float = 0.06
const GLOW_INTENSITY: float = 0.45
const FOG_DENSITY: float = 0.018

const METAL_HP: int = 180
const WOOD_HP: int = 90
const BARREL_HP: int = 1
## Взрыв
const BLAST_RADIUS: float = 3.2
const BLAST_DAMAGE: int = 40
## Вражеский взрыв по игроку. Бочка и свой взрыв — BARREL_PLAYER_DAMAGE / self_damage.
const BLAST_PLAYER_DAMAGE: int = 18
const BARREL_PLAYER_DAMAGE: int = 40
const BLAST_COVER_DAMAGE: int = 90
const PLAYER_GRENADE_COVER: int = 90
## Сколько целей считают луч защиты за один взрыв. Лишние в радиусе не режутся.
const BLAST_RAY_CAP: int = 24
## Слоёв укрытия на линии: каждый режет урон цели вдвое.
const BLAST_COVER_LAYERS: int = 3
const COVER_SMASH: int = 180
const BARREL_CHAIN_RADIUS: float = 3.4

const HEAVY_HP: int = 96
const HEAVY_SPEED: float = 1.8
const HEAVY_ARMOR: float = 0.45
const HEAVY_PLATE_FRONT: int = 18
const HEAVY_PLATE_SIDE: int = 10
const SHIELD_HP: int = 50
const SHIELD_POOL: int = 48
const SHIELD_SPEED: float = 2.2
const SHIELD_BLOCK_DOT: float = 0.35
const GRENADE_TIME: float = 1.1
const GRENADE_WARN: float = 0.45
const GRENADE_INTERVAL: float = 3.2
const SAPPER_HP: int = 45
const SAPPER_SPEED: float = 4.2
const SAPPER_BLAST_RANGE: float = 1.6
const TELEGRAPH_TIME: float = 0.40
const TELEGRAPH_MIN: float = 0.4
const TELEGRAPH_FLOOR: Color = Color(1.0, 0.12, 0.08)
const TELEGRAPH_LINE: Color = Color(1.0, 0.45, 0.08)
const TELEGRAPH_FLASH: Color = Color(1.0, 1.0, 1.0)
const ENEMY_BULLET_CAP: int = 40
const EDGE_ARROW_COUNT: int = 5
const EDGE_ARROW_MARGIN: float = 28.0
const TELEGRAPHS: Dictionary = {
	&"runner_dash": { "warn": 0.45, "visual": &"flash", "token": &"melee", "hz": 180.0 },
	&"shooter_burst": { "warn": 0.45, "visual": &"line", "token": &"shot", "hz": 440.0 },
	&"heavy_burst": { "warn": 0.7, "visual": &"flash", "token": &"shot", "hz": 95.0 },
	&"shield_burst": { "warn": 0.5, "visual": &"flash", "token": &"shot", "hz": 240.0 },
	&"shield_bash": { "warn": 0.45, "visual": &"floor", "token": &"melee", "hz": 260.0 },
	&"elite_burst": { "warn": 0.45, "visual": &"flash", "token": &"shot", "hz": 310.0 },
	&"elite_bash": { "warn": 0.45, "visual": &"floor", "token": &"melee", "hz": 310.0 },
	&"officer_burst": { "warn": 0.45, "visual": &"flash", "token": &"", "hz": 280.0 },
	&"grenade_lob": { "warn": 0.45, "visual": &"floor", "token": &"shot", "hz": 120.0 },
	&"grenade_pred": { "warn": 0.6, "visual": &"floor", "token": &"shot", "hz": 120.0 },
	&"sapper_blast": { "warn": 0.45, "visual": &"floor", "token": &"", "hz": 150.0 },
	&"swarm_bite": {
		"warn": 0.0,
		"visual": &"none",
		"token": &"melee",
		"hz": 700.0,
		"exempt": true,
	},
	&"charger_dash": { "warn": 0.55, "visual": &"flash", "token": &"melee", "hz": 230.0 },
	&"sniper_laser": { "warn": 1.0, "visual": &"line", "token": &"shot", "hz": 760.0 },
	&"summon_portal": { "warn": 1.5, "visual": &"floor", "token": &"", "hz": 360.0 },
	&"saboteur_fuse": { "warn": 3.0, "visual": &"floor", "token": &"", "hz": 170.0 },
	&"boss_melee": { "warn": 0.45, "visual": &"floor", "token": &"", "hz": 85.0 },
	&"boss_charge": { "warn": 0.85, "visual": &"flash", "token": &"", "hz": 90.0 },
	&"boss_burst": { "warn": 0.6, "visual": &"floor", "token": &"", "hz": 95.0 },
	&"boss_slam": { "warn": 0.85, "visual": &"floor", "token": &"", "hz": 80.0 },
	&"boss_shot": { "warn": 0.50, "visual": &"line", "token": &"", "hz": 200.0 },
	&"boss_lob": { "warn": 0.45, "visual": &"floor", "token": &"", "hz": 190.0 },
	&"boss_portal": { "warn": 1.0, "visual": &"floor", "token": &"", "hz": 330.0 },
	&"boss_laser": { "warn": 1.0, "visual": &"line", "token": &"", "hz": 800.0 },
	&"boss_blink": { "warn": 0.70, "visual": &"flash", "token": &"", "hz": 540.0 },
	&"boss_break": { "warn": 1.0, "visual": &"line", "token": &"", "hz": 640.0 },
}
const ATTACKS_FOR: Dictionary = {
	&"runner": [&"runner_dash"],
	&"shooter": [&"shooter_burst"],
	&"heavy": [&"heavy_burst"],
	&"shield": [&"shield_burst", &"shield_bash"],
	&"elite": [&"elite_burst", &"elite_bash"],
	&"officer": [&"officer_burst"],
	&"grenadier": [&"grenade_lob", &"grenade_pred"],
	&"sapper": [&"sapper_blast"],
	&"swarm": [&"swarm_bite"],
	&"charger": [&"charger_dash"],
	&"sniper": [&"sniper_laser"],
	&"medic": [],
	&"summoner": [&"summon_portal"],
	&"saboteur": [&"saboteur_fuse"],
	&"stock": [&"boss_melee", &"boss_charge", &"boss_slam", &"boss_burst"],
	&"weld": [&"boss_shot", &"boss_lob", &"boss_portal"],
	&"watch": [&"boss_laser", &"boss_blink", &"boss_break"],
}
const SPAWN_HZ: Dictionary = {
	&"runner": 180.0,
	&"shooter": 440.0,
	&"heavy": 95.0,
	&"shield": 260.0,
	&"elite": 310.0,
	&"officer": 310.0,
	&"grenadier": 120.0,
	&"sapper": 150.0,
	&"medic": 520.0,
	&"saboteur": 170.0,
	&"swarm": 700.0,
	&"charger": 230.0,
	&"sniper": 760.0,
	&"summoner": 360.0,
	&"stock": 85.0,
	&"weld": 190.0,
	&"watch": 800.0,
}


## Четыре размера окна, на которых проверяют, что текст не обрезается.
static func ui_test_sizes() -> Array[Vector2i]:
	var sizes: Array[Vector2i] = [
		Vector2i(1024, 600),
		Vector2i(1280, 720),
		Vector2i(1366, 768),
		Vector2i(1600, 900),
		Vector2i(1920, 1080),
		Vector2i(2560, 1440),
		Vector2i(3440, 1440),
		Vector2i(2560, 1080),
	]
	return sizes


## Сколько тел сразу в помещении объекта. Осаду не трогает. Обе сложности — один массив.
static func room_live_cap(floor_index: int, difficulty: StringName = &"normal") -> int:
	var _d := difficulty
	var index := clampi(floor_index, 0, ROOM_LIVE_CAP.size() - 1)
	return int(ROOM_LIVE_CAP[index])


## Длительность замаха удара по ключу.
static func attack_warn(key: StringName) -> float:
	var row: Dictionary = TELEGRAPHS[key]
	return float(row["warn"])


## Состав свиты полной фазы. Пусто для первой фазы и для неизвестного стиля.
static func escort_pack(style: StringName, rank: int) -> PackedStringArray:
	if rank <= 1:
		return PackedStringArray()
	if style == &"stock":
		return STOCK_PHASE2 if rank < 3 else STOCK_PHASE3
	if style == &"weld":
		return WELD_PHASE2 if rank < 3 else WELD_PHASE3
	if style == &"watch":
		return WATCH_PHASE2 if rank < 3 else WATCH_PHASE3
	return PackedStringArray()


## Этот удар не требует замаха.
static func attack_exempt(key: StringName) -> bool:
	var row: Dictionary = TELEGRAPHS[key]
	return row.get("exempt", false) == true


## Диапазон патронов, которые падают с этого вида.
static func ammo_span(kind: StringName) -> Vector2i:
	var raw: Variant = AMMO_DROP.get(kind, Vector2i(9, 14))
	return raw as Vector2i


## Калибруются. Потолок запаса одного ствола. Ящик зачистки потолок не режет.
const STOCK_FMJ_CAP: int = 400
const STOCK_AP_CAP: int = 120
const STOCK_FIRE_CAP: int = 120
const STOCK_HE_CAP: int = 40


## Потолок спецпатронов этого вида у ствола.
static func special_cap(id: StringName, pool: StringName) -> int:
	if pool == &"shrap" or (id == &"launcher" and pool == &"fire"):
		return STOCK_HE_CAP
	if pool == &"fire":
		return STOCK_FIRE_CAP
	return STOCK_AP_CAP


## Множитель добычи объекта: склад 1,0, цех 1,5, двор 2,2. Сложность не трогает.
static func floor_loot_mult(floor_index: int) -> float:
	var index := clampi(floor_index, 0, FLOOR_LOOT.size() - 1)
	return float(FLOOR_LOOT[index])


## Целое после масштаба объекта. Не меньше единицы, если исходное число было больше нуля.
static func scale_loot(amount: int, floor_index: int) -> int:
	if amount <= 0:
		return 0
	return maxi(1, int(round(float(amount) * floor_loot_mult(floor_index))))


## Сколько патронов выпало с этого трупа. floor_index масштабирует объект.
static func roll_ammo(kind: StringName, floor_index: int = 0) -> int:
	var span := ammo_span(kind)
	return scale_loot(randi_range(span.x, span.y), floor_index)


## Среднее выпадение для бумажных расчётов, склад без масштаба.
static func ammo_mean(kind: StringName) -> int:
	var span := ammo_span(kind)
	return int(round(float(span.x + span.y) * 0.5))


## Вилка Средств с этого вида. Обычный труп — одно число.
static func scrap_span(kind: StringName) -> Vector2i:
	var key := str(kind)
	if key.begins_with("boss_"):
		return Vector2i(SCRAP_BOSS_MIN, SCRAP_BOSS_MAX)
	if key.begins_with("mini_"):
		return Vector2i(SCRAP_MINI_MIN, SCRAP_MINI_MAX)
	if kind == &"elite" or kind == &"officer":
		return Vector2i(SCRAP_ELITE_MIN, SCRAP_ELITE_MAX)
	return Vector2i(SCRAP_PER_KILL, SCRAP_PER_KILL)


## Сколько Средств даёт подбор патронов с этого трупа.
static func roll_scrap(kind: StringName, floor_index: int = 0) -> int:
	var span := scrap_span(kind)
	var raw := span.x if span.x == span.y else randi_range(span.x, span.y)
	return scale_loot(raw, floor_index)


## Радиус тела для коллизий и спавна.
static func body_radius(kind: StringName) -> float:
	return float(BODY_RADIUS.get(kind, ENEMY_RADIUS))


## Широкий: тяжёлый, щит, таран, командиры. Узкий проход им по карте закрыт.
static func nav_wide(kind: StringName) -> bool:
	var s := str(kind)
	if s.begins_with("boss_") or s.begins_with("mini_"):
		return true
	return kind == &"heavy" or kind == &"shield" or kind == &"charger"


## Таран и командиры протискиваются в узком (скорость × NAV_WIDE_SQUEEZE). Тяжёлый и щит — нет.
static func nav_squeeze(kind: StringName) -> bool:
	if kind == &"charger":
		return true
	var s := str(kind)
	return s.begins_with("boss_") or s.begins_with("mini_")


## Время упреждения вида. Ноль — текущая точка.
static func lead_time(kind: StringName) -> float:
	match kind:
		&"runner":
			return LEAD_RUNNER
		&"swarm":
			return LEAD_SWARM
		&"charger":
			return LEAD_CHARGER
		&"shooter":
			return LEAD_SHOOTER
		&"grenadier":
			return LEAD_GRENADE
		_:
			return 0.0


## Радиус слота окружения для вида.
static func slot_radius(kind: StringName) -> float:
	return float(SLOT_RADIUS.get(kind, RING_RADIUS))


const AP_PIERCE_LIMIT: int = 8
const SHOOTER_RETREAT_TIME: float = 0.45

# Дробовик: тестовое значение, калибруется после живой проверки.
# Трубка 10, выстрел ×2 (0,375 с). Долгая гильза 0,45 с, короткая 0,35 с.
const SHOTGUN_TUBE: int = 10
const SHOTGUN_RESERVE: int = 36
const SHOTGUN_SHELL_TIME: float = 0.45
const SHOTGUN_FAST_SHELL_TIME: float = 0.35
const SHOTGUN_FAST_SHELL_SCALE: float = 0.35 / 0.45
const SHOTGUN_FIRE_INTERVAL: float = 0.375
const SHOTGUN_START_TUBE: int = 10
const SHOTGUN_PELLETS: int = 8
const SHOTGUN_AP_PELLETS: int = 6
const SHOTGUN_SPREAD: float = 0.13
const SHOTGUN_AP_DAMAGE: int = 8
const SHOTGUN_RAW_DAMAGE: int = 9
const SHOTGUN_FIRE_DAMAGE: int = 5
const SHOOTER_MAG: int = 20
const SHOOTER_RELOAD: float = 2.2
const SHOOTER_RELOAD_VULN: float = 1.25
const DROP_BOX_KILL: float = 0.08
const DROP_BOX_RELOAD: float = 0.20
const DROP_BOX_HIT: float = 0.10
const DROP_BOX_BLAST: float = 0.20
const AMMO_BOX_CAP: int = 8
const PICKUP_RANGE: float = 1.4
const RIFLE_COLOR: Color = Color(0.78, 0.86, 0.95)
const SHOTGUN_COLOR: Color = Color(0.95, 0.82, 0.28)
const SHELL_COLOR: Color = Color(0.92, 0.55, 0.16)

const RUN_SEED: int = 0
const DROP_AMMO_CHANCE: float = 0.12
const DROP_HEAL_CHANCE: float = 0.08
const DROP_AMMO_AMOUNT: int = 2
const DROP_HEAL_AMOUNT: int = 25
## Стартовые, калибруются. Запас аптечек с ящика / тупика / пункта снабжения.
const KIT_CAP: int = 5
## Стартовые, калибруются. Лечение одной аптечкой по H.
const KIT_HEAL: int = 50
## Стартовые, калибруются. Применение аптечки, расход в конце.
const KIT_USE_TIME: float = 0.5
const SWITCH_AMMO: int = 6
const COURIER_AMMO: int = 8

const SHOP_LAST_FLOOR: int = 3
## Калибруется. Пункт снабжения: 8 обычных патронов за 1 Средство.
const MERCHANT_AMMO_COST: int = 1
const MERCHANT_PACK_AMMO: int = 8
## Калибруется. Спецпатроны: 4 штуки за 1 Средство.
const MERCHANT_SPECIAL_COST: int = 1
const MERCHANT_PACK_SPECIAL: int = 4
## Калибруется. Аптечка, жилет, усиленный жилет, первитин.
const MERCHANT_HEAL_COST: int = 5
const MERCHANT_SHELL_COST: int = 4
const MERCHANT_SHOTGUN_COST: int = 8
const MERCHANT_ARMOR_COST: int = 6
const MERCHANT_ARMOR_HEAVY_COST: int = 20
const MERCHANT_STIM_COST: int = 8
## Обвесы ствола: три слота, числа стартовые, калибруются.
const ATTACH_SLOTS: int = 3
const ATTACH_OPTIC_PRICE: int = 10
const ATTACH_OPTIC_SPREAD: float = 0.15
const ATTACH_OPTIC_FALLOFF: float = 0.10
const ATTACH_LASER_PRICE: int = 9
const ATTACH_LASER_SPREAD: float = 0.20
const ATTACH_COLLIMATOR_PRICE: int = 8
const ATTACH_COLLIMATOR_SPREAD: float = 0.12
const ATTACH_COLLIMATOR_TURN: float = 0.10
const ATTACH_SUPPRESSOR_PRICE: int = 11
const ATTACH_SUPPRESSOR_HEAR: float = 0.40
const ATTACH_SUPPRESSOR_DAMAGE: float = 0.10
const ATTACH_EXT_MAG_PRICE: int = 10
const ATTACH_EXT_MAG_CAP: float = 0.40
const ATTACH_EXT_MAG_WALK: float = 0.05
const ATTACH_EXT_MAG_SPREAD: float = 0.10
const ATTACH_FAST_RELOAD_PRICE: int = 9
const ATTACH_FAST_RELOAD_TIME: float = 0.20
const ATTACH_FAST_RELOAD_SPREAD: float = 0.10
const ATTACH_LIGHT_PRICE: int = 8
const ATTACH_LIGHT_WALK: float = 0.10
const ATTACH_LIGHT_RECOIL: float = 0.10
const ATTACH_LIGHT_DAMAGE: float = 0.05
## Пары обвесов. Меткий — первый выстрел после перезарядки.
const ATTACH_PAIR_MARKSMAN_SPREAD: float = 0.30
## Лёгкая точка: ход вместо +10% от облегчённой, разброс на ходу сверх коллиматора.
const ATTACH_PAIR_LIGHT_WALK: float = 0.15
const ATTACH_PAIR_LIGHT_MOVE: float = 0.20
const MERCHANT_PACK_SHELLS: int = 6
const MERCHANT_PACK_HEAL: int = 30
const REWARD_AMMO: int = 6
const REWARD_SHELLS: int = 4
const REWARD_HEAL: int = 25
## Ящик зачистки: бронебойные и зажигательные к стволу в руках. Калибруется.
const REWARD_AP: int = 50
const REWARD_FIRE: int = 40
## Тупик: коробка спецпатронов.
const REWARD_SPECIAL: int = 150
## Если аптечек уже 5, ящик кладёт столько обычных патронов.
const REWARD_KIT_AMMO: int = 8
const ELITE_REWARD_MULT: int = 2
## После боя на пол кладёт ещё не надетый ствол.
const GUN_OFFER_CHANCE: float = 0.85
## Первитин: +20% на объект, потом 2 мин −20% от базы.
const STIM_BUFF: float = 0.20
const STIM_CRASH: float = 0.20
const STIM_CRASH_TIME: float = 120.0
const REST_HEAL_FRACTION: float = 0.4
const MAGNET_SPEED: float = 14.0
const DODGE_COOLDOWN: float = 4.0
const DODGE_SPEED: float = 18.0
const DODGE_IFRAME: float = 0.28
## Пожелание заказчика: на перезарядке рывок короче и медленнее на 20%.
const DODGE_RELOAD_SCALE: float = 0.8
const GADGET_HEAL: int = 40
const CACHE_AMMO_CHANCE: float = 0.6
const CACHE_SPECIAL_STACK: int = 8
const OFFER_PANEL_WIDTH: float = 280.0
## Тел на боевое помещение по объектам 1/2/3, сумма пачек. Одна пачка — около THREAT_BASE.
## Следующая пачка выходит через WAVE_PERIOD с, даже если прошлая жива.
const ROOM_BODIES: Array[int] = [25, 50, 90]
## Живых сразу: склад 30, цех 40, двор 50. Обе сложности. Сумма ROOM_BODIES не меняется.
## «Осада» — свой SIEGE_ALIVE_CAP 90.
const ROOM_LIVE_CAP: Array[int] = [30, 40, 50]
const ROOM_LIVE_CAP_YARD_MIN: int = 50
const THREAT_BASE: int = 6
const THREAT_ELITE: int = 4
const THREAT_BOSS: int = 8
const THREAT_EXTRA_WAVE: float = 0.35
const WAVE_GAP: float = 0.55
const WAVE_PERIOD: float = 8.0
## Кривая напряжения помещения. Стартовые, калибруются.
## Доля пиковых кривых среди обычных боевых комнат. Элита и командиры — линейные.
const CURVE_PEAK_SHARE: float = 0.40
const CURVE_PEAK_EARLY: float = 0.22
const CURVE_PEAK_LATE: float = 0.58
## Линейная кривая: пауза между пачками к концу комнаты, секунды.
const CURVE_LINEAR_GAP_END: float = 5.0
## Пики: короткий рывок между пачками внутри натиска, секунды.
const CURVE_PEAK_BURST_GAP: float = 3.4
## Пики: пауза после 2–3 пачек, в начале и в конце объекта, секунды.
const CURVE_PEAK_PAUSE_EARLY: float = 9.0
const CURVE_PEAK_PAUSE_LATE: float = 5.2
const CURVE_PEAK_BURST_MIN: int = 2
const CURVE_PEAK_BURST_MAX: int = 3
## К концу объекта паузы между пачками короче. 1,0 — без сжатия.
const CURVE_LATE_GAP_SCALE: float = 0.82
## Доля патронов с трупа. 1,0 — без скрытого множителя, база в AMMO_DROP.
const RESOURCE_DROP_MULT: float = 1.0
## Бумажный расход патронов на одно тело следующей комнаты. Стартовые, калибруются.
## J-fix1: 8,5 держит долю нехватки около 30% после каталога +15% и множителя 1,0.
const RESOURCE_SHOTS_PER_BODY: float = 8.5
const RESOURCE_SPEND_MIN: int = 7
const RESOURCE_SPEND_MAX: int = 11
## На долгой перезарядке кольцо без жетона ближе к игроку.
const RELOAD_ORBIT_SCALE: float = 0.72
## Только рой перестаёт замечать игрока дальше этого расстояния. Остальные смотрят лучом.
const SWARM_NOTICE: float = 12.0
const ENEMY_THREAT: Dictionary = {
	&"runner": 1,
	&"shooter": 2,
	&"heavy": 3,
	&"shield": 3,
	&"grenadier": 3,
	&"sapper": 3,
	&"elite": 5,
	&"officer": 4,
	&"swarm": 1,
	&"charger": 2,
	&"sniper": 3,
	&"medic": 3,
	&"saboteur": 3,
	&"summoner": 4,
}
const ENEMY_CAP: Dictionary = {
	&"runner": 6,
	&"shooter": 4,
	&"heavy": 2,
	&"shield": 2,
	&"grenadier": 2,
	&"sapper": 2,
	&"elite": 2,
	&"officer": 1,
	&"swarm": 6,
	&"charger": 3,
	&"sniper": 2,
	&"medic": 1,
	&"saboteur": 2,
	&"summoner": 1,
}
const CONTACT_KINDS: Array[String] = ["runner", "charger", "swarm", "shield"]
const WAVE_TYPES_EARLY: int = 3
const WAVE_TYPES_LATE: int = 4
const SNIPER_HP: int = 45
const SNIPER_SPEED: float = 2.2
const SNIPER_RANGE: float = 28.0
const SNIPER_MAG: int = 5
const SNIPER_RELOAD: float = 3.0
const SNIPER_DAMAGE: int = 28
const SNIPER_LASER: float = 1.0
const CHARGER_HP: int = 30
const CHARGER_SPEED: float = 3.2
const CHARGER_DASH: float = 14.0
const CHARGER_WIND: float = 0.55
const CHARGER_HIT: int = 12
const SWARM_HP: int = 10
const SWARM_SPEED: float = 4.4
const SWARM_DAMAGE: int = 8
const MEDIC_HP: int = 45
const MEDIC_SPEED: float = 2.6
const MEDIC_HEAL: int = 2
const MEDIC_CHANNEL: float = 2.0
const MEDIC_PISTOL: int = 5
const MEDIC_PISTOL_RANGE: float = 12.0
const MEDIC_INTERVAL: float = 2.4
const SUMMON_HP: int = 45
const SUMMON_SPEED: float = 2.0
const SUMMON_INTERVAL: float = 15.0
const SUMMON_COUNT: int = 3
const SUMMON_PORTAL: float = 1.5
const SABOTEUR_HP: int = 45
const SABOTEUR_SPEED: float = 3.4
const SABOTEUR_FUSE: float = 3.0
const AFFIX_FAST: float = 1.28
const AFFIX_REGEN: float = 2.0
const AFFIX_BLINK: float = 0.7
const BOSS_HP: int = 1400
const BOSS_HP_2: int = 1800
const BOSS_HP_3: int = 1920
const MINI_HP: int = 450
const BOSS_SPEED: float = 2.4
const BOSS_MELEE: int = 25
const BOSS_CHARGE: int = 25
const BOSS_CHARGE_TIME: float = 0.7
const BOSS_STUN: float = 1.2
const PLAYER_MELEE: int = 30
const PLAYER_MELEE_REACH: float = 2.0
const PLAYER_MELEE_WAIT: float = 0.5
const BOSS_GRENADES: int = 4
const PLAYER_GRENADE_DAMAGE: int = 90
const BOSS_SHOT: int = 8
const BOSS_SLAM: int = 24
const BOSS_SLAM_RADIUS: float = 3.6
## Удар шире корпуса, но из круга и из луча можно выйти за время замаха.
const BOSS_MELEE_REACH: float = 3.2
const BOSS_MELEE_DOT: float = 0.2
const BOSS_CHARGE_REACH: float = 2.6
const BOSS_SLAM_HIT: float = 5.0
const BOSS_RUBBLE_REACH: float = 4.5
const BOSS_BEAM_WIDTH: float = 1.8
const BOSS_BEAM_LENGTH: float = 16.0
const BOSS_WIND_MELEE: float = 0.45
const BOSS_WIND_BIG: float = 0.85
const BOSS_BURST_COUNT: int = 5
const BOSS_BURST_DAMAGE: int = 6
const BOSS_BURST_GAP: float = 0.25
const BOSS_BURST_WAIT: float = 4.0
const BOSS_BURST_MIN: float = 5.0
const BOSS_BURST_MAX: float = 12.0
## Свита полных командиров. Рядовые без усиления. Mini свиты не зовут.
const STOCK_PHASE2: PackedStringArray = [
	"charger",
	"charger",
	"swarm",
	"swarm",
	"swarm",
	"shooter",
	"shooter",
	"runner",
]
const STOCK_PHASE3: PackedStringArray = [
	"charger",
	"charger",
	"charger",
	"swarm",
	"swarm",
	"swarm",
	"swarm",
	"shooter",
	"shooter",
	"runner",
]
const WELD_PHASE2: PackedStringArray = ["shield", "shooter", "shooter", "grenadier", "runner"]
const WELD_PHASE3: PackedStringArray = [
	"shield",
	"shooter",
	"shooter",
	"grenadier",
	"heavy",
	"swarm",
	"swarm",
]
const WATCH_PHASE2: PackedStringArray = ["shield", "shooter", "medic", "elite"]
const WATCH_PHASE3: PackedStringArray = [
	"shield",
	"sniper",
	"elite",
	"summoner",
	"saboteur",
	"runner",
	"runner",
]
const STOCK_CALL_GAP: float = 12.0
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

# Карта объекта и генератор арен. Размеры помещений в клетках, шаг клетки 2 м.
const GRID_STEP: float = 2.0
const MIN_LANE_WIDTH: float = 3.0
const DOOR_CLEARANCE: float = 3.0
const COVER_DENSITY_MIN: float = 0.035
const COVER_DENSITY_MAX: float = 0.22
const ARENA_SCORE_MIN: float = 2.0
const ARENA_REGEN_TRIES: int = 8
const MAP_FLOOR_COUNT: int = 3
const MAP_ROOMS_MIN: int = 8
const MAP_ROOMS_MAX: int = 10
const ARENA_SIZE_SMALL: int = 6
const ARENA_SIZE_MEDIUM: int = 8
const BIOME_NAMES: PackedStringArray = ["Склад", "Цех", "Двор"]
const BIOME_COLORS: Array[Color] = [
	Color(0.11, 0.12, 0.14),
	Color(0.13, 0.11, 0.09),
	Color(0.08, 0.1, 0.13),
]
const HAZARD_RADIUS: float = 0.85
## Стартовые, калибруются. Цикл плиты 4,0 с: покой / искры / удар.
const HAZARD_PLATE_OFF: float = 1.7
const HAZARD_PLATE_WARN: float = 0.3
const HAZARD_PLATE_ON: float = 2.0
const HAZARD_PLATE_DAMAGE: int = 8
const HAZARD_FIRE_TICK: float = 0.5
const HAZARD_FIRE_DAMAGE: int = 5
const HAZARD_GAS_FUSE: float = 0.0
const HAZARD_GAS_RANGE: float = 1.7
const HAZARD_GAS_DAMAGE: int = 60
const HAZARD_GAS_RADIUS: float = 4.0
const HAZARD_DEBRIS_WARN: float = 2.5
const HAZARD_DEBRIS_GAP: float = 6.0
const HAZARD_DEBRIS_DAMAGE: int = 20
## Стартовые, калибруются. Сенсор лужи по высоте, чтобы зажигательная на 0,8 м зажигала.
const HAZARD_PUDDLE_SENSOR_H: float = 1.2
## Стартовые, калибруются. Доп. стоимость клетки активной плиты / горящей лужи (как 5 клеток).
const HAZARD_NAV_COST: float = 5.0
## Стартовые, калибруются. Доля обычных боевых помещений с комнатой «Опасная зона».
const HAZARD_ZONE_SHARE: float = 0.5
## Стартовые, калибруются. Особых опасностей в одной «Опасной зоне».
const HAZARD_ZONE_MIN: int = 1
const HAZARD_ZONE_MAX: int = 2
## Стартовые, калибруются. Точек обвала в одном очаге.
const HAZARD_DEBRIS_POINTS_MIN: int = 2
const HAZARD_DEBRIS_POINTS_MAX: int = 3
const TURRET_WARN: float = 0.2
const TURRET_PLAYER_WARN: float = 0.2
const TURRET_GAP: float = 0.5
const TURRET_DAMAGE: int = 6
const TURRET_PLAYER_DAMAGE: int = 6
const TURRET_HP: int = 4
## Стартовые, калибруются. Перехват турели рубильником, затем вечное выключение.
const TURRET_CAPTURE: float = 15.0
const TURRET_SWITCH_MIN_M: float = 4.0
const TURRET_SWITCH_MAX_M: float = 10.0
const ROPE_SPAWN_SHARE: float = 0.25
const ROPE_TIME_MIN: float = 1.5
const ROPE_TIME_MAX: float = 2.0
const DOOR_GAP: float = 2.4
const DOOR_REACH: float = 3.2
const DOOR_AUTO: float = 2.0
const DOOR_PLAYER_COLOR: Color = Color(0.82, 0.68, 0.32)
const DOOR_ENEMY_COLOR: Color = Color(0.55, 0.18, 0.16)
## Ночь
const NIGHT_LIGHT_DIM: float = 0.42
const NIGHT_DARK_ENERGY: float = 0.0
const FLASHLIGHT_BATTERY: float = 240.0
const FLASHLIGHT_CHARGE: float = 8.0
const FLASHLIGHT_CLOSE: float = 1.6
const FLASHLIGHT_RANGE: float = 20.0
const FLASHLIGHT_RANGE_LOW: float = 10.0
const FLASHLIGHT_HALF: float = 0.40
const FLASHLIGHT_LOW: float = 0.2
const FLASHLIGHT_ENERGY: float = 73.0
const FLASHLIGHT_ATTEN: float = 2.0
const FLASHLIGHT_HOT_HALF: float = 0.20
const FLASHLIGHT_HOT_RANGE: float = 5.5
const FLASHLIGHT_HOT_ENERGY: float = 154.0
const FLASHLIGHT_LENS_OMNI: float = 1.6
## В темноте тела без вспышки не светятся. ПНВ — две зелёные точки.
const NIGHT_SILHOUETTE_EMIT: float = 0.0
const NVG_DOT_RADIUS: float = 0.032
const NVG_DOT_COLOR: Color = Color(0.18, 1.0, 0.32)
const MUZZLE_FLASH: float = 0.25
## Засвет и обнаружение от вспышки дула, не радиус слуха.
const MUZZLE_FLASH_RANGE: float = 5.0
## Рубильник в ночи: свет помещения, турель гаснет всегда.
const SWITCH_LIGHT_CHANCE: float = 0.2
const HEAR_SHOT: float = NAV_HEAR_SHOT
const HEAR_BLAST: float = 20.0
const HEAR_RUN: float = 6.0
## Дневной слух тактики (не ночной HEAR_SHOT 80 м): открытый воздух, затухание стена/дверь.
const HEAR_SHOT_AIR: float = 18.0
const HEAR_WALL_MUL: float = 0.55
const HEAR_DOOR_MUL: float = 0.8
const HEAR_MAX_HITS: int = 2
const MEM_CONF_DECAY: float = 0.09
const MEM_CONF_MIN: float = 0.30
const MEM_HEAR_CONF: float = 0.9
const MEM_SPREAD_CAP: float = 6.0
const MEM_SHARE_RANGE: float = 8.0
const MEM_SHARE_DELAY: float = 0.6
const MEM_SHARE_SPREAD: float = 1.5
const MEM_SHARE_CONF: float = 0.2
const MEM_PURSUE_CAP: int = 4
const MEM_POST_GAP: float = 3.0
const HEAR_REACT: Dictionary = {
	&"runner": 0.3,
	&"swarm": 0.3,
	&"sapper": 0.3,
	&"charger": 0.45,
	&"saboteur": 0.45,
	&"shooter": 0.7,
	&"grenadier": 0.7,
	&"medic": 0.7,
	&"elite": 0.7,
	&"sniper": 1.0,
	&"heavy": 1.2,
	&"shield": 1.0,
	&"officer": 0.8,
	&"summoner": 0.8,
}
const CHARGE_MOVE: float = 0.7
const BLIND_PLAIN: float = 1.5
const BLIND_NVG: float = 2.5
const BLIND_SPREAD: float = 0.18
const BLIND_SPREAD_NVG: float = 0.32
const LIT_ROOMS_MIN: int = 1
const LIT_ROOMS_MAX: int = 2
const PATROL_RANGE: float = 10.0
const PATROL_HALF: float = 0.32
const PATROL_SPEED: float = 1.2
const PATROL_POINTS_MIN: int = 2
const PATROL_POINTS_MAX: int = 3
const SEARCH_TIME: float = 6.0
## Сценарии
# Осада: таймеры волн, комплекс из трёх помещений, вилка Средств — заглушка G/H.
const SIEGE_FIRST_DELAY: float = 20.0
const SIEGE_WAVE_MIN: float = 40.0
const SIEGE_WAVE_MAX: float = 60.0
const SIEGE_WAVES: int = 12
const SIEGE_WAVES_HARD: int = 16
const SIEGE_FOLLOW_MIN: float = 3.0
const SIEGE_FOLLOW_MAX: float = 5.0
const SIEGE_ALIVE_CAP: int = 90
const SIEGE_FINAL_TIMEOUT: float = 180.0
const SIEGE_LOOT_MIN: float = 3.0
const SIEGE_LOOT_MAX: float = 5.0
const SIEGE_REPAIR_COST: int = 4
const SIEGE_FORT_COST: int = 8
const SIEGE_FORT_HP: int = 2
const SIEGE_SCRAP_MIN: int = 2
const SIEGE_SCRAP_MAX: int = 4
const SIEGE_ELITE_SCRAP_MIN: int = 8
const SIEGE_ELITE_SCRAP_MAX: int = 12
const SIEGE_HALF_X: float = 24.0
const SIEGE_HALF_Z: float = 8.0
const SIEGE_PASS: float = 4.0
const SIEGE_GRID_SPAN: int = 13
const HARD_HP: float = 1.2
const HARD_DAMAGE: float = 1.25
const FLOOR_HP: Array[float] = [1.0, 1.1, 1.25]
const FLOOR_DAMAGE: Array[float] = [1.0, 1.15, 1.3]
const ELITE_HP: int = 80
const ELITE_FLOOR1_HP: int = 48
const ELITE_ARMOR: float = 0.2
const ARMOR_CAP: float = 0.8
const AP_ARMOR_IGNORE: float = 0.7
const BURN_ARMOR_IGNORE: float = 0.5
const AP_DAMAGE_FACTOR: float = 0.9
const PLATE_FMJ: float = 0.35
const PLATE_AP: float = 0.85
const PLATE_FIRE: float = 0.4
const PLATE_BLAST: float = 1.0
const OPEN_ZONE: float = 1.5
const BURN_DPS: int = 12
const BURN_TIME: float = 3.0
const BURN_HEAL_LOCK: float = 4.0
const DAMAGE_MULT_CAP: float = 1.6
const RELOAD_MULT_FLOOR: float = 0.6
const PIERCE_CAP: int = 2
const PLATE_CAP: int = 3
const KILL_HEAL_CAP: int = 12
const BLAST_CAP: float = 1.5
const RELIC_POINT: float = 0.12
const BOSS_HIT_CAP: float = 0.04
const BOSS_HIT_CAP_WEAK: float = 0.08
const BOSS_PLATE: int = 300
const HARD_PRICE: float = 1.4
const THREAT_DEPTH_CAP: int = 9
const SCORE_KILL: int = 10
const SCORE_ROOM: int = 50
const SCORE_OBJECT: int = 300
const SCORE_WAVE: int = 50
const SCORE_WIN: int = 1000
const TIME_BONUS_MAX: int = 500
const TIME_BONUS_FULL: int = 1200
const TIME_BONUS_SPAN: int = 3600
const SEED_MAX: int = 2147483646
const SEED_DIGITS: int = 10


## Бонус за время: 500 до 20 мин, линейно до 0 к 60 мин. Уточняется разделом H.
static func time_bonus(elapsed: int) -> int:
	if elapsed <= TIME_BONUS_FULL:
		return TIME_BONUS_MAX
	if elapsed >= TIME_BONUS_SPAN:
		return 0
	var span: float = float(TIME_BONUS_SPAN - TIME_BONUS_FULL)
	return int(round(float(TIME_BONUS_MAX) * float(TIME_BONUS_SPAN - elapsed) / span))


## Пережитые волны осады: при победе все; иначе пришедшие минус текущая, если в ней погибли.
static func siege_scored_waves(
	arrived: int,
	died_in_current: bool,
	victory: bool,
	wave_cap: int,
) -> int:
	if victory:
		return maxi(0, wave_cap)
	var n := arrived
	if died_in_current:
		n -= 1
	return maxi(0, n)


## Пустой код допустим. Иначе только цифры 1…SEED_MAX, не длиннее SEED_DIGITS.
static func seed_text_ok(text: String) -> bool:
	var raw := text.strip_edges()
	if raw == "":
		return true
	if raw.length() > SEED_DIGITS:
		return false
	if not raw.is_valid_int():
		return false
	var value := int(raw)
	return value >= 1 and value <= SEED_MAX
