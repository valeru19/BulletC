## Режимы, сложность и мутаторы. Постоянных бонусов к урону героя нет.
## Док: docs/IMPLEMENTED.md › Навигация; docs/DESIGN_BIBLE.md › 1. Шкала, этажи, сложность
extends RefCounted

const MODES: Array = [
	{"id": &"run", "name": "Забег", "blurb": "Три этажа, на каждом свой босс."},
	{"id": &"endless", "name": "Бесконечный", "blurb": "Этажи не кончаются. Босс на каждом третьем."},
	{"id": &"tactical", "name": "Тактический", "blurb": "В покое время почти стоит. Три этажа.", "starts": [&"revolver", &"smg", &"rifle"]},
	{"id": &"daily", "name": "Ежедневный", "blurb": "Один сид на день. Рекорд пишется отдельно."},
]

const DIFFICULTIES: Array = [
	{"id": &"normal", "name": "Обычный"},
	{"id": &"hard", "name": "Тяжёлый"},
]

const MUTATORS: Array = [
	{"id": &"scarce", "name": "Мало патронов", "bonus": 150, "line": "С пола ничего не падает, запас урезан."},
	{"id": &"dark", "name": "Темнота", "bonus": 80, "line": "Свет слабее. Тумана нет."},
	{"id": &"twins", "name": "Двойные враги", "bonus": 200, "line": "Обычная волна выходит дважды. Босс один."},
	{"id": &"no_heal", "name": "Без лечения", "bonus": 180, "line": "Аптечки, привал и предметы не лечат."},
	{"id": &"one_gun", "name": "Одно оружие", "bonus": 120, "line": "Второй слот не открывается."},
	{"id": &"tactical", "name": "Тактика", "bonus": 100, "line": "В покое время почти стоит."},
]

const LOCKS: Array = [
	{"id": &"magnesium", "need": &"boss_0", "line": "Убить босса склада"},
]

const ENEMY_NAMES: Dictionary = {
	&"runner": "Бегун",
	&"shooter": "Стрелок",
	&"heavy": "Тяжёлый",
	&"shield": "Щит",
	&"grenadier": "Гранатомётчик",
	&"sapper": "Подрывник",
	&"elite": "Элита",
	&"swarm": "Рой",
	&"charger": "Рывок",
	&"sniper": "Снайпер",
	&"medic": "Медик",
	&"saboteur": "Саботажник",
	&"summoner": "Призыватель",
	&"boss_0": "Громила склада",
	&"boss_1": "Сварщик",
	&"boss_2": "Смотритель",
	&"mini_0": "Мини-босс склада",
	&"mini_1": "Мини-босс цеха",
	&"mini_2": "Мини-босс двора",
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
	return "Забег"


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
	return "Обычный"


## Сколько очков даёт этот мутатор.
static func mutator_bonus(id: StringName) -> int:
	for row: Dictionary in MUTATORS:
		if row["id"] == id:
			return int(row["bonus"])
	return 0


## Имя врага в кодексе.
static func enemy_name(id: StringName) -> String:
	return String(ENEMY_NAMES.get(id, id))
