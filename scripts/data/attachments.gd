## Каталог обвесов ствола: имя на экране, короткая метка панели, цена.
## Числа эффектов лежат в config.gd. Слоты общие, к классу ствола не привязаны.
## Док: docs/WEAPONS.md › Обвесы
extends RefCounted

## Цены обвесов.
const Config := preload("res://scripts/data/config.gd")

## Порядок обвесов в пункте снабжения и ящике.
const IDS: Array[StringName] = [
	## Оптика: меньше разброс, дальше держится урон.
	&"optic",
	## Лазер: меньше разброс.
	&"laser",
	## Коллиматор: меньше разброс, быстрее доворот.
	&"collimator",
	## Глушитель: тише выстрел, чуть меньше урон.
	&"suppressor",
	## Расширенная обойма: больше патронов, медленнее ход.
	&"ext_mag",
	## Быстрая перезарядка: короче смена обоймы, больше разброс.
	&"fast_reload",
	## Облегчённая: быстрее ход, меньше отдача и урон.
	&"lightweight",
]


## Полное имя обвеса для пункта снабжения и ящика.
static func title(id: StringName) -> String:
	match id:
		&"optic":
			## Полное имя оптики.
			return "Оптика"
		&"laser":
			## Полное имя лазера.
			return "Лазер"
		&"collimator":
			## Полное имя коллиматора.
			return "Коллиматор"
		&"suppressor":
			## Полное имя глушителя.
			return "Глушитель"
		&"ext_mag":
			## Полное имя расширенной обоймы.
			return "Расширенная обойма"
		&"fast_reload":
			## Полное имя быстрой перезарядки.
			return "Быстрая перезарядка"
		&"lightweight":
			## Полное имя облегчённой накладки.
			return "Облегчённая"
		_:
			## Запасное имя неизвестного обвеса.
			return String(id)


## Короткая метка на панели ствола.
static func hud_tag(id: StringName) -> String:
	match id:
		&"optic":
			## Метка оптики на панели ствола.
			return "Оптика"
		&"laser":
			## Метка лазера на панели ствола.
			return "Лазер"
		&"collimator":
			## Метка коллиматора на панели ствола.
			return "Коллиматор"
		&"suppressor":
			## Метка глушителя на панели ствола.
			return "Глушитель"
		&"ext_mag":
			## Метка расширенной обоймы на панели ствола.
			return "Расш. обойма"
		&"fast_reload":
			## Метка быстрой перезарядки на панели ствола.
			return "Быстр. пер."
		&"lightweight":
			## Метка облегчённой накладки на панели ствола.
			return "Облегч."
		_:
			## Запасная метка неизвестного обвеса.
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


## Этот ключ есть в каталоге.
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
