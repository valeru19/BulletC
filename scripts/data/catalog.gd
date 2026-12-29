## Карточки противника и укрытий: какой скрипт тела, здоровье, скорость, цвет. Логики кадра нет.
## Фабрика копирует поля на тело до входа в дерево. Снаружи enemies() и covers().
## Док: docs/DESIGN_BIBLE.md › 6. Враги; docs/BALANCE.md › Чем какая цель берётся
extends Object

## Числа карточек.
const Config := preload("res://scripts/data/config.gd")
## Общее тело ролей без своего скрипта.
const _PROFILE := preload("res://scripts/actors/enemies/roles/enemy_profile.gd")
## Тело особых ролей: собаки, таран, снайпер, медик, радист, диверсант.
const _SPECIAL := preload("res://scripts/actors/enemies/roles/enemy_special.gd")
## Тело укрытия.
const _COVER := preload("res://scripts/world/cover/cover.gd")
## Тело командира объекта и командира группы.
const _BOSS := preload("res://scripts/actors/boss.gd")

## Карточки противника. Ключ — вид, значение — скрипт тела и числа.
static var _enemies: Dictionary = {
	## Боевик: сближается и бьёт вблизи.
	&"runner": {
		"script": preload("res://scripts/actors/enemies/roles/enemy_runner.gd"),
		"hp": Config.RUNNER_HP,
		"speed": Config.RUNNER_SPEED,
		"hunt_speed": Config.RELOAD_HUNT_SPEED,
		"color": Config.RUNNER_COLOR,
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.RUNNER_MELEE_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
	},
	## Стрелок: держит пост и стреляет с дистанции.
	&"shooter": {
		"script": preload("res://scripts/actors/enemies/roles/enemy_shooter.gd"),
		"hp": Config.SHOOTER_HP,
		"speed": Config.SHOOTER_SPEED,
		"color": Config.SHOOTER_COLOR,
		"fire_range": Config.SHOOTER_RANGE,
		"fire_interval": Config.SHOOTER_FIRE_INTERVAL,
		"hunt_interval": Config.SHOOTER_HUNT_INTERVAL,
		"shot_damage": Config.SHOOTER_DAMAGE,
		"retarget_interval": Config.SHOOTER_TARGET_INTERVAL,
	},
	## Тяжёлый штурмовик: броня, очередь, лобовой заход.
	&"heavy": {
		"script": _PROFILE,
		"behavior": &"heavy",
		"hp": Config.HEAVY_HP,
		"speed": Config.HEAVY_SPEED,
		"color": Color(0.55, 0.15, 0.18),
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.RUNNER_MELEE_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
		"uses_pool": true,
	},
	## Боец со щитом: закрывает фронт, стреляет из-за щита.
	&"shield": {
		"script": _PROFILE,
		"behavior": &"shield",
		"hp": Config.SHIELD_HP,
		"speed": Config.SHIELD_SPEED,
		"color": Color(0.25, 0.45, 0.85),
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.RUNNER_MELEE_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
		"uses_pool": true,
	},
	## Гранатомётчик: кидает гранату по дуге в маршрут игрока.
	&"grenadier": {
		"script": _PROFILE,
		"behavior": &"grenadier",
		"hp": Config.SHOOTER_HP,
		"speed": Config.SHOOTER_SPEED,
		"color": Color(0.85, 0.75, 0.2),
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.RUNNER_MELEE_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
	},
	## Подрывник: подходит и взрывает заряд на себе.
	&"sapper": {
		"script": _PROFILE,
		"behavior": &"sapper",
		"hp": Config.SAPPER_HP,
		"speed": Config.SAPPER_SPEED,
		"color": Color(0.95, 0.35, 0.1),
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.SAPPER_BLAST_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
	},
	## Ветеран: усиленный стрелок с прибором ночного видения.
	&"elite": {
		"script": _PROFILE,
		"behavior": &"elite",
		"hp": Config.ELITE_HP,
		"speed": Config.HEAVY_SPEED,
		"color": Color(0.72, 0.2, 0.55),
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.RUNNER_MELEE_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
		"nvg": true,
		"ir_light": true,
		"uses_pool": true,
	},
	## Офицер: усиливает своих рядом, сам стреляет очередями.
	&"officer": {
		"script": _PROFILE,
		"behavior": &"officer",
		"hp": Config.ELITE_HP,
		"speed": Config.HEAVY_SPEED,
		"color": Color(0.85, 0.75, 0.35),
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.RUNNER_MELEE_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
		"nvg": true,
		"ir_light": true,
		"uses_pool": true,
	},
	## Служебные собаки: быстрый ближний укус, видят в темноте.
	&"swarm": {
		"script": _SPECIAL,
		"behavior": &"swarm",
		"hp": Config.SWARM_HP,
		"speed": Config.SWARM_SPEED,
		"color": Color(0.55, 0.95, 0.25),
		"melee_damage": Config.SWARM_DAMAGE,
		"melee_range": 0.9,
		"melee_cooldown": 0.7,
		"nvg": true,
		"ir_light": true,
	},
	## Штурмовик-таранщик: разгоняется и бьёт рывком с фланга.
	&"charger": {
		"script": _SPECIAL,
		"behavior": &"charger",
		"hp": Config.CHARGER_HP,
		"speed": Config.CHARGER_SPEED,
		"color": Color(0.9, 0.2, 0.18),
		"melee_damage": Config.CHARGER_HIT,
		"melee_range": 1.2,
		"melee_cooldown": 1.0,
	},
	## Снайпер: лазер, фиксация, дальний точный выстрел.
	&"sniper": {
		"script": _SPECIAL,
		"behavior": &"sniper",
		"hp": Config.SNIPER_HP,
		"speed": Config.SNIPER_SPEED,
		"color": Color(0.35, 0.55, 0.95),
		"uses_pool": true,
		"melee_damage": 0,
		"melee_range": 1.0,
		"melee_cooldown": 1.0,
		"nvg": true,
		"ir_light": true,
	},
	## Санинструктор: лечит своих, сам почти не атакует.
	&"medic": {
		"script": _SPECIAL,
		"behavior": &"medic",
		"hp": Config.MEDIC_HP,
		"speed": Config.MEDIC_SPEED,
		"color": Color(0.25, 0.85, 0.55),
		"melee_damage": 0,
		"melee_range": 1.0,
		"melee_cooldown": 1.0,
	},
	## Радист: вызывает подкрепление через метку на полу.
	&"summoner": {
		"script": _SPECIAL,
		"behavior": &"summoner",
		"hp": Config.SUMMON_HP,
		"speed": Config.SUMMON_SPEED,
		"color": Color(0.62, 0.28, 0.9),
		"melee_damage": 0,
		"melee_range": 1.0,
		"melee_cooldown": 1.0,
	},
	## Сапёр-диверсант: ставит заряд на укрытие и ломает его.
	&"saboteur": {
		"script": _SPECIAL,
		"behavior": &"saboteur",
		"hp": Config.SABOTEUR_HP,
		"speed": Config.SABOTEUR_SPEED,
		"color": Color(0.95, 0.45, 0.12),
		"melee_damage": 0,
		"melee_range": 1.0,
		"melee_cooldown": 1.0,
	},
	## Начальник охраны: командир склада, три фазы, свита таранов и собак.
	&"boss_0": {
		"script": _BOSS,
		"behavior": &"stock",
		"title": "Начальник охраны",
		"phases": 3,
		"hp": Config.BOSS_HP,
		"speed": Config.BOSS_SPEED,
		"color": Color(0.75, 0.22, 0.16),
		"uses_pool": true,
		"nvg": true,
		"ir_light": true,
	},
	## Командир наёмников: командир цеха, сварка, жар и свита щитов.
	&"boss_1": {
		"script": _BOSS,
		"behavior": &"weld",
		"title": "Командир наёмников",
		"phases": 3,
		"hp": Config.BOSS_HP_2,
		"speed": Config.BOSS_SPEED,
		"color": Color(0.95, 0.7, 0.2),
		"uses_pool": true,
		"nvg": true,
		"ir_light": true,
	},
	## Командир спецгруппы: командир двора, луч, рывок и свита снайперов.
	&"boss_2": {
		"script": _BOSS,
		"behavior": &"watch",
		"title": "Командир спецгруппы",
		"phases": 3,
		"hp": Config.BOSS_HP_3,
		"speed": Config.BOSS_SPEED,
		"color": Color(0.35, 0.7, 0.95),
		"uses_pool": true,
		"nvg": true,
		"ir_light": true,
	},
	## Бронированный штурмовик: командир группы склада, две фазы.
	&"mini_0": {
		"script": _BOSS,
		"behavior": &"stock",
		"title": "Бронированный штурмовик",
		"phases": 2,
		"hp": Config.MINI_HP,
		"speed": Config.BOSS_SPEED,
		"color": Color(0.8, 0.35, 0.22),
		"uses_pool": false,
		"nvg": true,
		"ir_light": true,
	},
	## Инженер наёмников: командир группы цеха, две фазы.
	&"mini_1": {
		"script": _BOSS,
		"behavior": &"weld",
		"title": "Инженер наёмников",
		"phases": 2,
		"hp": Config.MINI_HP,
		"speed": Config.BOSS_SPEED,
		"color": Color(0.9, 0.6, 0.2),
		"uses_pool": true,
		"nvg": true,
		"ir_light": true,
	},
	## Смотритель спецгруппы: командир группы двора, две фазы.
	&"mini_2": {
		"script": _BOSS,
		"behavior": &"watch",
		"title": "Смотритель спецгруппы",
		"phases": 2,
		"hp": Config.MINI_HP,
		"speed": Config.BOSS_SPEED,
		"color": Color(0.45, 0.65, 0.95),
		"uses_pool": true,
		"nvg": true,
		"ir_light": true,
	},
}


## Флаги без отдельного тела. Прибор ночного видения собак лежит в карточке swarm (служебные собаки).
const NIGHT_FLAGS: Dictionary = { }


## Карточки тел. Godot 4.8 не берёт внешний постоянный словарь, поэтому таблица за функцией.
static func enemies() -> Dictionary:
	return _enemies


## Диапазон обычных патронов с трупа этого вида. Числа в Config.AMMO_DROP.
static func ammo_span(kind: StringName) -> Vector2i:
	return Config.ammo_span(kind)


## ПНВ у вида или у флага без тела.
static func nvg(kind: StringName) -> bool:
	var row: Dictionary = _enemies.get(kind, NIGHT_FLAGS.get(kind, { }))
	return bool(row.get("nvg", false))


## ИК-подсветка у вида или у флага без тела.
static func ir_light(kind: StringName) -> bool:
	var row: Dictionary = _enemies.get(kind, NIGHT_FLAGS.get(kind, { }))
	return bool(row.get("ir_light", false))


## Карточки укрытий. Ключ — вид, значение — прочность, материал, точки.
static var _covers: Dictionary = {
	## Бетонная опора: высокая прочность, пуля не проходит.
	&"column": {
		"script": _COVER,
		"is_column": true,
		"hp": Config.COVER_HP,
		"material_id": &"concrete",
		"ap_pierces": false,
		"explosive": false,
		"positions": Config.COVER_COLUMN_POSITIONS,
	},
	## Металлический контейнер: средняя прочность, пуля не проходит.
	&"box": {
		"script": _COVER,
		"is_column": false,
		"hp": Config.METAL_HP,
		"material_id": &"metal",
		"ap_pierces": false,
		"explosive": false,
		"positions": Config.COVER_BOX_POSITIONS,
	},
	## Деревянный ящик: низкая прочность, бронебойный патрон проходит.
	&"wood": {
		"script": _COVER,
		"is_column": false,
		"hp": Config.WOOD_HP,
		"material_id": &"wood",
		"ap_pierces": true,
		"explosive": false,
		"height": Config.LOW_COVER_HEIGHT,
		"positions": [Vector3(4, 0, -4), Vector3(-4, 0, 4)],
	},
	## Топливная бочка: одно попадание, затем взрыв.
	&"barrel": {
		"script": _COVER,
		"is_column": true,
		"hp": Config.BARREL_HP,
		"material_id": &"barrel",
		"ap_pierces": false,
		"explosive": true,
		"height": Config.BARREL_HEIGHT,
		"positions": [Vector3(0, 0, 9), Vector3(9, 0, -2)],
	},
	## Стеллаж: крупный объект, бронебойный патрон не проходит.
	&"rack": {
		"script": _COVER,
		"is_column": false,
		"hp": Config.COVER_PROP_HP,
		"material_id": &"metal",
		"ap_pierces": false,
		"explosive": false,
		"height": 2.2,
		"prop": true,
		"positions": [],
	},
	## Станок: крупный объект цеха, бронебойный патрон не проходит.
	&"machine": {
		"script": _COVER,
		"is_column": false,
		"hp": Config.COVER_PROP_HP,
		"material_id": &"metal",
		"ap_pierces": false,
		"explosive": false,
		"height": 2.2,
		"prop": true,
		"positions": [],
	},
	## Машина: крупный объект двора, бронебойный патрон не проходит.
	&"car": {
		"script": _COVER,
		"is_column": false,
		"hp": Config.COVER_PROP_HP,
		"material_id": &"metal",
		"ap_pierces": false,
		"explosive": false,
		"height": 2.0,
		"prop": true,
		"positions": [],
	},
}


## Карточки укрытий. Снаружи не читать _covers: тот же лимит постоянного словаря.
static func covers() -> Dictionary:
	return _covers


## Прочность укрытия по материалу. Числа только в Config.
static func cover_hp(material: StringName) -> int:
	match material:
		&"wood":
			return Config.WOOD_HP
		&"metal":
			return Config.METAL_HP
		&"barrel":
			return Config.BARREL_HP
		&"rack", &"machine", &"car":
			return Config.COVER_PROP_HP
		_:
			return Config.COVER_HP
