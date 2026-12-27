## Каталог обвесов ствола: id, имя на экране, короткая метка HUD, цена.
## Числа эффектов лежат в config.gd. Слоты универсальные, классовой привязки нет.
## Не мета-прогресс: обвес живёт на стволе этой операции.
## Док: docs/WEAPONS.md › Обвесы
extends RefCounted

const Config := preload("res://scripts/data/config.gd")

const IDS: Array[StringName] = [
	&"optic",
	&"laser",
	&"collimator",
	&"suppressor",
	&"ext_mag",
	&"fast_reload",
	&"lightweight",
]


## Полное имя обвеса для пункта снабжения и ящика.
static func title(id: StringName) -> String:
	match id:
		&"optic":
			return "Оптика"
		&"laser":
			return "Лазер"
		&"collimator":
			return "Коллиматор"
		&"suppressor":
			return "Глушитель"
		&"ext_mag":
			return "Расширенная обойма"
		&"fast_reload":
			return "Быстрая перезарядка"
		&"lightweight":
			return "Облегчённая"
		_:
			return String(id)


## Короткая метка на панели ствола.
static func hud_tag(id: StringName) -> String:
	match id:
		&"optic":
			return "Оптика"
		&"laser":
			return "Лазер"
		&"collimator":
			return "Коллиматор"
		&"suppressor":
			return "Глушитель"
		&"ext_mag":
			return "Расш. обойма"
		&"fast_reload":
			return "Быстр. пер."
		&"lightweight":
			return "Облегч."
		_:
			return String(id)


## Цена в пункте снабжения до множителя сложности.
static func price(id: StringName) -> int:
	match id:
		&"optic":
			return Config.ATTACH_OPTIC_PRICE
		&"laser":
			return Config.ATTACH_LASER_PRICE
		&"collimator":
			return Config.ATTACH_COLLIMATOR_PRICE
		&"suppressor":
			return Config.ATTACH_SUPPRESSOR_PRICE
		&"ext_mag":
			return Config.ATTACH_EXT_MAG_PRICE
		&"fast_reload":
			return Config.ATTACH_FAST_RELOAD_PRICE
		&"lightweight":
			return Config.ATTACH_LIGHT_PRICE
		_:
			return 0


## Этот id есть в каталоге.
static func known(id: StringName) -> bool:
	return IDS.has(id)


## Строка обвесов ствола для пункта снабжения и ящика.
static func list_text(ids: Array) -> String:
	if ids.is_empty():
		return "Обвесов нет"
	var parts: PackedStringArray = PackedStringArray()
	for item: Variant in ids:
		parts.append(title(StringName(String(item))))
	return "Обвесы: %s" % ", ".join(parts)
