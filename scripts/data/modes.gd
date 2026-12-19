## Три сценария операции и две сложности. Старые имена режимов не живут.
## Док: docs/IMPLEMENTED.md › Навигация; docs/GLOSSARY.md
extends RefCounted

const Text := preload("res://scripts/data/text_ru.gd")

const MODES: Array = [
	{
		"id": &"operation",
		"name": "Операция",
		"blurb": "Три объекта. Командир на каждом. Операция выполнена после третьего.",
		"text": "Три объекта. Командир на каждом. Операция выполнена после третьего.",
	},
	{
		"id": &"night",
		"name": "Ночная операция",
		"blurb": "Освещение отключено. Фонарь демаскирует. Батарея заряжается вручную.",
		"text": "Ночная операция. Освещение отключено. Противник использует приборы ночного видения. Фонарь демаскирует. Батарея заряжается вручную.",
	},
	{
		"id": &"siege",
		"name": "Осада",
		"blurb": "Противник штурмует позицию. Продержаться до эвакуации.",
		"text": "Осада. Противник штурмует позицию. Продержаться до эвакуации. Укрытия расходуются. Укрепление за Средства, вне боя.",
	},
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
	&"officer": "Офицер",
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


## Старое имя режима читается как Операция.
static func migrate(id: StringName) -> StringName:
	if id == &"night" or id == &"siege" or id == &"operation":
		return id
	return &"operation"


## Имя сценария для экрана.
static func mode_name(id: StringName) -> String:
	var key := migrate(id)
	for row: Dictionary in MODES:
		if row["id"] == key:
			return String(row["name"])
	return "Операция"


## Факт-строка карточки.
static func mode_blurb(id: StringName) -> String:
	var key := migrate(id)
	for row: Dictionary in MODES:
		if row["id"] == key:
			return String(row["blurb"])
	return ""


## Описание выбранного сценария.
static func mode_text(id: StringName) -> String:
	var key := migrate(id)
	for row: Dictionary in MODES:
		if row["id"] == key:
			return String(row.get("text", row.get("blurb", "")))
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
