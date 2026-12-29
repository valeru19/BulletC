## Три сценария (Операция, Ночная операция, Осада) и две сложности (Стандартная, Повышенная).
## Только таблица.
## Док: docs/IMPLEMENTED.md › Навигация; docs/GLOSSARY.md
extends RefCounted

## Имена противника для досье.
const Text := preload("res://scripts/data/text_ru.gd")

## Три сценария. Комбинировать нельзя.
const MODES: Array = [
	## Операция: три объекта, командир на каждом, победа после третьего.
	{
		"id": &"operation",
		"name": "Операция",
		"blurb": "Три объекта. Командир на каждом. Операция выполнена после третьего.",
		"text": "Три объекта. Командир на каждом. Операция выполнена после третьего.",
	},
	## Ночная операция: свет выключен, фонарь выдаёт игрока, батарея вручную.
	{
		"id": &"night",
		"name": "Ночная операция",
		"blurb": "Освещение отключено. Фонарь демаскирует. Батарея заряжается вручную.",
		"text": (
			"Ночная операция. Освещение отключено. "
			+ "Противник использует приборы ночного видения. "
			+ "Фонарь демаскирует. Батарея заряжается вручную."
		),
	},
	## Осада: волны штурма, укрытия тратятся, укрепление за Средства вне боя.
	{
		"id": &"siege",
		"name": "Осада",
		"blurb": "Противник штурмует позицию. Продержаться до эвакуации.",
		"text": (
			"Осада. Противник штурмует позицию. Продержаться до эвакуации. "
			+ "Укрытия расходуются. Укрепление за Средства, вне боя."
		),
	},
]

## Две сложности. Меняют здоровье, урон и цены.
const DIFFICULTIES: Array = [
	## Стандартная сложность: базовые числа.
	{ "id": &"normal", "name": "Стандартная" },
	## Повышенная сложность: больше здоровья, урона и цен.
	{ "id": &"hard", "name": "Повышенная" },
]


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


## Имя противника в Досье. Единственный источник видимого имени — text_ru.
static func enemy_name(id: StringName) -> String:
	return Text.enemy_name(id)
