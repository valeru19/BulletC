## Режимы и сложность. Имена Бесконечный, Тактический, Ежедневный трогает раздел B.
## Док: docs/IMPLEMENTED.md › Навигация; docs/DESIGN_BIBLE.md › 1. Шкала, этажи, сложность
extends RefCounted

const Text := preload("res://scripts/data/text_ru.gd")

const MODES: Array = [
	{"id": &"run", "name": "Операция", "blurb": "Три объекта. На каждом свой командир объекта."},
	{"id": &"endless", "name": "Бесконечный", "blurb": "Объекты не кончаются. Командир на каждом третьем."},
	{"id": &"tactical", "name": "Тактический", "blurb": "В покое время почти стоит. Три объекта.", "starts": [&"revolver", &"smg", &"rifle"]},
	{"id": &"daily", "name": "Ежедневный", "blurb": "Один код операции на день. Результат пишется отдельно."},
]

const DIFFICULTIES: Array = [
	{"id": &"normal", "name": "Стандартная"},
	{"id": &"hard", "name": "Повышенная"},
]

const ENEMY_NAMES: Dictionary = {
	&"runner": "Боевик",
	&"shooter": "Стрелок",
	&"heavy": "Тяжёлый штурмовик",
	&"shield": "Боец со щитом",
	&"grenadier": "Гранатомётчик",
	&"sapper": "Подрывник",
	&"elite": "Ветеран",
	&"swarm": "Служебные собаки",
	&"charger": "Штурмовик-таранщик",
	&"sniper": "Снайпер",
	&"medic": "Санинструктор",
	&"saboteur": "Сапёр-диверсант",
	&"summoner": "Радист",
	&"boss_0": "Начальник охраны",
	&"boss_1": "Командир наёмников",
	&"boss_2": "Командир спецгруппы",
	&"mini_0": "Бронированный штурмовик",
	&"mini_1": "Снайпер-разведчик",
	&"mini_2": "Сапёр-подрывник",
}


## Стартовые наборы: ствол и предмет.
static func starts(id: StringName) -> Array:
	for row: Dictionary in MODES:
		if row["id"] == id and row.has("starts"):
			return row["starts"]
	return []


## Имя режима для экрана.
static func mode_name(id: StringName) -> String:
	for row: Dictionary in MODES:
		if row["id"] == id:
			return String(row["name"])
	return "Операция"


## Короткое описание режима.
static func mode_blurb(id: StringName) -> String:
	for row: Dictionary in MODES:
		if row["id"] == id:
			return String(row["blurb"])
	return ""


## Имя сложности.
static func difficulty_name(id: StringName) -> String:
	for row: Dictionary in DIFFICULTIES:
		if row["id"] == id:
			return String(row["name"])
	return "Стандартная"


## Имя противника в Досье.
static func enemy_name(id: StringName) -> String:
	return Text.enemy_name(id)
