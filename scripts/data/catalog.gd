## Строки врагов, укрытий, волн и событий. Скрипт поведения лежит в строке.
## Менеджер волн копирует поля на тело до add_child, чтобы _ready их уже видел.
## Док: docs/DESIGN_BIBLE.md › 6. Враги; docs/BALANCE.md › Чем какая цель берётся
extends Object

const Config := preload("res://scripts/data/config.gd")

static var ENEMIES: Dictionary = {
	&"runner": {
		"script": preload("res://scripts/actors/enemy_runner.gd"),
		"hp": Config.RUNNER_HP,
		"speed": Config.RUNNER_SPEED,
		"hunt_speed": Config.RELOAD_HUNT_SPEED,
		"color": Config.RUNNER_COLOR,
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.RUNNER_MELEE_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
	},
	&"shooter": {
		"script": preload("res://scripts/actors/enemy_shooter.gd"),
		"hp": Config.SHOOTER_HP,
		"speed": Config.SHOOTER_SPEED,
		"color": Config.SHOOTER_COLOR,
		"fire_range": Config.SHOOTER_RANGE,
		"fire_interval": Config.SHOOTER_FIRE_INTERVAL,
		"hunt_interval": Config.SHOOTER_HUNT_INTERVAL,
		"shot_damage": Config.SHOOTER_DAMAGE,
		"retarget_interval": Config.SHOOTER_TARGET_INTERVAL,
	},
	&"heavy": {
		"script": preload("res://scripts/actors/enemy_profile.gd"),
		"behavior": &"heavy",
		"hp": Config.HEAVY_HP,
		"speed": Config.HEAVY_SPEED,
		"color": Color(0.55, 0.15, 0.18),
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.RUNNER_MELEE_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
	},
	&"shield": {
		"script": preload("res://scripts/actors/enemy_profile.gd"),
		"behavior": &"shield",
		"hp": Config.SHIELD_HP,
		"speed": Config.SHIELD_SPEED,
		"color": Color(0.25, 0.45, 0.85),
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.RUNNER_MELEE_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
	},
	&"grenadier": {
		"script": preload("res://scripts/actors/enemy_profile.gd"),
		"behavior": &"grenadier",
		"hp": Config.SHOOTER_HP,
		"speed": Config.SHOOTER_SPEED,
		"color": Color(0.85, 0.75, 0.2),
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.RUNNER_MELEE_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
	},
	&"sapper": {
		"script": preload("res://scripts/actors/enemy_profile.gd"),
		"behavior": &"sapper",
		"hp": Config.SAPPER_HP,
		"speed": Config.SAPPER_SPEED,
		"color": Color(0.95, 0.35, 0.1),
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.SAPPER_BLAST_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
	},
	&"elite": {
		"script": preload("res://scripts/actors/enemy_profile.gd"),
		"behavior": &"elite",
		"hp": Config.ELITE_HP,
		"speed": Config.HEAVY_SPEED,
		"color": Color(0.72, 0.2, 0.55),
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.RUNNER_MELEE_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
		"nvg": true,
		"ir_light": true,
	},
	&"officer": {
		"script": preload("res://scripts/actors/enemy_profile.gd"),
		"behavior": &"elite",
		"hp": Config.ELITE_HP,
		"speed": Config.HEAVY_SPEED,
		"color": Color(0.85, 0.75, 0.35),
		"melee_damage": Config.RUNNER_MELEE_DAMAGE,
		"melee_range": Config.RUNNER_MELEE_RANGE,
		"melee_cooldown": Config.RUNNER_MELEE_COOLDOWN,
		"nvg": true,
		"ir_light": true,
	},
	&"swarm": {
		"script": preload("res://scripts/actors/enemy_special.gd"),
		"behavior": &"swarm",
		"hp": Config.SWARM_HP,
		"speed": Config.SWARM_SPEED,
		"color": Color(0.55, 0.95, 0.25),
		"melee_damage": Config.SWARM_DAMAGE,
		"melee_range": 0.9,
		"melee_cooldown": 0.7,
	},
	&"charger": {
		"script": preload("res://scripts/actors/enemy_special.gd"),
		"behavior": &"charger",
		"hp": Config.CHARGER_HP,
		"speed": Config.CHARGER_SPEED,
		"color": Color(0.9, 0.2, 0.18),
		"melee_damage": Config.CHARGER_HIT,
		"melee_range": 1.2,
		"melee_cooldown": 1.0,
	},
	&"sniper": {
		"script": preload("res://scripts/actors/enemy_special.gd"),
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
	&"medic": {
		"script": preload("res://scripts/actors/enemy_special.gd"),
		"behavior": &"medic",
		"hp": Config.MEDIC_HP,
		"speed": Config.MEDIC_SPEED,
		"color": Color(0.25, 0.85, 0.55),
		"melee_damage": 0,
		"melee_range": 1.0,
		"melee_cooldown": 1.0,
	},
	&"summoner": {
		"script": preload("res://scripts/actors/enemy_special.gd"),
		"behavior": &"summoner",
		"hp": Config.SUMMON_HP,
		"speed": Config.SUMMON_SPEED,
		"color": Color(0.62, 0.28, 0.9),
		"melee_damage": 0,
		"melee_range": 1.0,
		"melee_cooldown": 1.0,
	},
	&"saboteur": {
		"script": preload("res://scripts/actors/enemy_special.gd"),
		"behavior": &"saboteur",
		"hp": Config.SABOTEUR_HP,
		"speed": Config.SABOTEUR_SPEED,
		"color": Color(0.95, 0.45, 0.12),
		"melee_damage": 0,
		"melee_range": 1.0,
		"melee_cooldown": 1.0,
	},
	&"boss_0": _boss(&"stock", "Начальник охраны", Config.BOSS_HP, 3, Color(0.75, 0.22, 0.16), false),
	&"boss_1": _boss(&"weld", "Командир наёмников", Config.BOSS_HP_2, 3, Color(0.95, 0.7, 0.2), true),
	&"boss_2": _boss(&"watch", "Командир спецгруппы", Config.BOSS_HP_3, 3, Color(0.35, 0.7, 0.95), true),
	&"mini_0": _boss(&"stock", "Бронированный штурмовик", Config.MINI_HP, 2, Color(0.8, 0.35, 0.22), false),
	&"mini_1": _boss(&"weld", "Снайпер-разведчик", Config.MINI_HP, 2, Color(0.9, 0.6, 0.2), true),
	&"mini_2": _boss(&"watch", "Сапёр-подрывник", Config.MINI_HP, 2, Color(0.45, 0.65, 0.95), true),
}


## Карточка босса или мини-босса по ключу.
static func _boss(style: StringName, title: String, hp: int, phases: int, tint: Color, uses_pool: bool) -> Dictionary:
	return {
		"script": preload("res://scripts/actors/boss.gd"),
		"behavior": style,
		"title": title,
		"phases": phases,
		"hp": hp,
		"speed": Config.BOSS_SPEED,
		"color": tint,
		"uses_pool": uses_pool,
		"nvg": true,
		"ir_light": true,
	}


## Флаги без тел: дрон ждёт раздел F. Офицер — тело в ENEMIES.
const NIGHT_FLAGS: Dictionary = {
	&"drone": {"nvg": true, "ir_light": true},
}


## ПНВ у вида или у флага без тела.
static func nvg(kind: StringName) -> bool:
	var row: Dictionary = ENEMIES.get(kind, NIGHT_FLAGS.get(kind, {}))
	return bool(row.get("nvg", false))


## ИК-подсветка у вида или у флага без тела.
static func ir_light(kind: StringName) -> bool:
	var row: Dictionary = ENEMIES.get(kind, NIGHT_FLAGS.get(kind, {}))
	return bool(row.get("ir_light", false))

const COVERS: Dictionary = {
	&"column": {
		"script": preload("res://scripts/world/cover.gd"),
		"is_column": true,
		"hp": Config.COVER_HP,
		"material_id": &"concrete",
		"ap_pierces": false,
		"explosive": false,
		"positions": Config.COVER_COLUMN_POSITIONS,
	},
	&"box": {
		"script": preload("res://scripts/world/cover.gd"),
		"is_column": false,
		"hp": Config.METAL_HP,
		"material_id": &"metal",
		"ap_pierces": false,
		"explosive": false,
		"positions": Config.COVER_BOX_POSITIONS,
	},
	&"wood": {
		"script": preload("res://scripts/world/cover.gd"),
		"is_column": false,
		"hp": Config.WOOD_HP,
		"material_id": &"wood",
		"ap_pierces": true,
		"explosive": false,
		"positions": [Vector3(4, 0, -4), Vector3(-4, 0, 4)],
	},
	&"barrel": {
		"script": preload("res://scripts/world/cover.gd"),
		"is_column": true,
		"hp": Config.BARREL_HP,
		"material_id": &"barrel",
		"ap_pierces": false,
		"explosive": true,
		"positions": [Vector3(0, 0, 9), Vector3(9, 0, -2)],
	},
}


## Прочность укрытия по материалу. Числа только в Config.
static func cover_hp(material: StringName) -> int:
	match material:
		&"wood":
			return Config.WOOD_HP
		&"metal":
			return Config.METAL_HP
		&"barrel":
			return Config.BARREL_HP
		_:
			return Config.COVER_HP
