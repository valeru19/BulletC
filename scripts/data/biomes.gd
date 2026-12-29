## Три объекта карты: склад, цех, двор — цвет пола/стен, свет, какие архетипы ближе.
## Туман выключен. Ночной двор темнее, пока не щёлкнут рубильник.
## Док: docs/DESIGN_BIBLE.md › 1. Шкала, объекты, сложность
extends RefCounted

## Карточки трёх объектов: склад, цех, двор.
const ROWS: Array = [
	## Склад: охрана и собаки, плиты и газ, холодный свет.
	{
		"mood": (
			"Объект 1. Склад. Задача: зачистить помещения, уничтожить командира "
			+ "объекта. Противник: охрана, служебные собаки."
		),
		"wall": Color(0.18, 0.22, 0.28),
		"ambient": Color(0.45, 0.55, 0.7),
		"light": Color(0.75, 0.88, 1.0),
		"energy": 1.15,
		"sky": Color(0.025, 0.03, 0.045),
		"templates": [0, 1, 2, 7, 10],
		"hazards": [&"plate", &"gas"],
		"enemies": [&"runner", &"shooter", &"swarm", &"charger"],
	},
	## Цех: контракторы, огонь и газ, тёплый свет.
	{
		"mood": (
			"Объект 2. Цех. Задача: зачистить помещения, уничтожить командира "
			+ "объекта. Противник: контракторы."
		),
		"wall": Color(0.28, 0.18, 0.12),
		"ambient": Color(0.62, 0.42, 0.28),
		"light": Color(1.0, 0.78, 0.45),
		"energy": 1.05,
		"sky": Color(0.04, 0.025, 0.015),
		"templates": [3, 4, 5, 8, 11],
		"hazards": [&"fire", &"gas"],
		"enemies": [
			&"runner",
			&"shooter",
			&"swarm",
			&"charger",
			&"heavy",
			&"shield",
			&"grenadier",
			&"medic",
			&"saboteur",
		],
	},
	## Двор: спецгруппа и снайперы, обломки, плиты и газ, тёмный свет.
	{
		"mood": (
			"Объект 3. Двор. Задача: зачистить помещения, уничтожить командира "
			+ "объекта. Противник: спецгруппа, снайперы."
		),
		"wall": Color(0.1, 0.12, 0.16),
		"ambient": Color(0.22, 0.28, 0.4),
		"light": Color(0.55, 0.65, 0.95),
		"energy": 0.85,
		"sky": Color(0.015, 0.018, 0.03),
		"templates": [5, 6, 7, 8, 9],
		"hazards": [&"debris", &"plate", &"gas"],
		"enemies": [
			&"runner",
			&"shooter",
			&"swarm",
			&"charger",
			&"heavy",
			&"shield",
			&"grenadier",
			&"medic",
			&"saboteur",
			&"sapper",
			&"sniper",
			&"summoner",
		],
	},
]


## Карточка объекта: имя, настроение, шаблоны и ловушки.
static func row(index: int) -> Dictionary:
	return ROWS[clampi(index, 0, ROWS.size() - 1)]


## Цвет и свет объекта.
static func mood(index: int) -> String:
	return preload("res://scripts/data/text_ru.gd").briefing(index)


## Какие шаблоны помещений объект предпочитает.
static func templates(index: int) -> Array:
	return row(index)["templates"]


## Какие ловушки ставить на этом объекте.
static func hazards(index: int) -> Array:
	return row(index)["hazards"]


## Какие рядовые виды встречаются на объекте.
static func enemies(index: int) -> Array[StringName]:
	var copy: Array[StringName] = []
	for id: StringName in row(index)["enemies"]:
		copy.append(id)
	return copy
