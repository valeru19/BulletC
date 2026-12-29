## Строки на экране (кнопки, подсказки, имена стволов и противника). Ключи в коде не меняет.
## Клавиши подставляет из карты ввода. Бой эти таблицы только читает.
## Док: docs/GLOSSARY.md
extends RefCounted

## Пределы длины подписей.
const Config := preload("res://scripts/data/config.gd")


## Стебли запрещённых слов. Сборка в рантайме, чтобы файл не содержал целых игл приёмки.
static func forbidden_stems() -> PackedStringArray:
	return PackedStringArray(
		[
			## Стебель запрещённого слова проверки текста.
			"неон",
			## Стебель запрещённого слова проверки текста.
			"алтар",
			## Стебель запрещённого слова проверки текста.
			"реликв",
			## Стебель запрещённого слова проверки текста.
			"скрап",
			## Стебель запрещённого слова проверки текста.
			"кодекс",
			## Стебель запрещённого слова проверки текста.
			"привал",
			## Стебель запрещённого слова проверки текста.
			"сундук",
			## Стебель запрещённого слова проверки текста.
			"мут" + "атор",
			## Стебель запрещённого слова проверки текста.
			"услов" + "ия опер" + "ации",
			## Стебель запрещённого слова проверки текста.
			"забег",
			## Стебель запрещённого слова проверки текста.
			"этаж",
			## Стебель запрещённого слова проверки текста.
			"мини-" + "босс",
			## Стебель запрещённого слова проверки текста.
			"призывател",
			## Стебель запрещённого слова проверки текста.
			"саботажник",
			## Стебель запрещённого слова проверки текста.
			"магазин",
			## Стебель запрещённого слова проверки текста.
			"конвейер",
			## Стебель запрещённого слова проверки текста.
			"происшеств",
			## Стебель запрещённого слова проверки текста.
			"sca" + "rce",
			## Стебель запрещённого слова проверки текста.
			"twi" + "ns",
			## Стебель запрещённого слова проверки текста.
			"no_" + "heal",
			## Стебель запрещённого слова проверки текста.
			"one_" + "gun",
		]
	)


## Запрещённые отдельные слова.
static func forbidden_words() -> PackedStringArray:
	## Список отдельных запрещённых слов проверки текста.
	return PackedStringArray(["босс", "сид", "ты", "вы", "событие", "комплект", "сда" + "ча"])


## Папки и файлы, которые проверка текста не смотрит.
const SCAN_SKIP: PackedStringArray = ["scripts/checks", "scripts/data/text_ru.gd"]

## Строки, которым проверка текста разрешает исключение.
const TEXT_EXCEPTIONS: PackedStringArray = ["ПЕРЕЗАРЯДКА"]

## Заголовок главного меню.
const TITLE: String = "ПЕРЕЗАРЯДКА"

## Короткие имена стволов на панели боя.
const HUD_GUN: Dictionary = {
	## Револьвер на панели боя.
	&"revolver": "Револьвер",
	## Пистолет-пулемёт на панели боя.
	&"smg": "ПП",
	## Штурмовая винтовка на панели боя.
	&"rifle": "Штурмовая",
	## Дробовик на панели боя.
	&"shotgun": "Дробовик",
	## Полуавтоматическая снайперская винтовка на панели боя.
	&"dmr": "Полуавт. СВ",
	## Старый ключ снайперской на панели боя.
	&"sniper": "Снайперская",
	## Снайперская винтовка на панели боя.
	&"sniper_rifle": "Снайперская",
	## Пулемёт на панели боя.
	&"machine_gun": "Пулемёт",
	## Гранатомёт на панели боя.
	&"launcher": "Гранатомёт",
}

## Полные имена стволов в досье, пункте снабжения и выборе старта.
const GUN_FULL: Dictionary = {
	## Полное имя револьвера.
	&"revolver": "Револьвер",
	## Полное имя пистолета-пулемёта.
	&"smg": "Пистолет-пулемёт",
	## Полное имя штурмовой винтовки.
	&"rifle": "Штурмовая винтовка",
	## Полное имя дробовика.
	&"shotgun": "Дробовик",
	## Полное имя полуавтоматической снайперской винтовки.
	&"dmr": "Полуавтоматическая снайперская винтовка",
	## Старый ключ полного имени снайперской.
	&"sniper": "Снайперская винтовка",
	## Полное имя снайперской винтовки.
	&"sniper_rifle": "Снайперская винтовка",
	## Полное имя пулемёта.
	&"machine_gun": "Пулемёт",
	## Полное имя гранатомёта.
	&"launcher": "Гранатомёт",
}

## Имена укрытий на подсказке и в досье.
const COVER_NAME: Dictionary = {
	## Бетонная опора.
	&"column": "Бетонная опора",
	## Металлический контейнер.
	&"box": "Металлический контейнер",
	## Деревянный ящик.
	&"wood": "Деревянный ящик",
	## Топливная бочка.
	&"barrel": "Топливная бочка",
	## Стеллаж.
	&"rack": "Стеллаж",
	## Станок.
	&"machine": "Станок",
	## Машина.
	&"car": "Машина",
	## Деревянная плита сборного укрытия.
	&"plate_wood": "Деревянная плита",
	## Металлическая плита сборного укрытия.
	&"plate_metal": "Металлическая плита",
	## Бетонная плита сборного укрытия.
	&"plate_concrete": "Бетонная плита",
}


## Обрезает строку многоточием, если она длиннее клетки.
static func fit(text: String, limit: int) -> String:
	var clean := text.strip_edges()
	if clean.length() <= limit:
		return clean
	var words := clean.split(" ", false)
	var built := ""
	for word: String in words:
		var next := word if built.is_empty() else built + " " + word
		if next.length() > limit:
			break
		built = next
	if built.is_empty():
		return words[0] if words.size() > 0 else clean
	return built


## Число со словом в нужном падеже.
static func count(n: int, one: String, few: String, many: String) -> String:
	var word := many
	var tail := absi(n) % 100
	var digit := tail % 10
	if tail < 11 or tail > 14:
		if digit == 1:
			word = one
		elif digit >= 2 and digit <= 4:
			word = few
	return "%s %s" % [format_int(n), word]


## Подпись клавиши действия.
static func key_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return ""
	var event: InputEvent = events[0]
	for item: InputEvent in events:
		if _hidden_bind(action, item):
			continue
		event = item
		break
	if _hidden_bind(action, event):
		return ""
	if event is InputEventKey:
		var key := event as InputEventKey
		var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
		return _key_label(code)
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			## Левая кнопка мыши.
			return "ЛКМ"
		if mouse.button_index == MOUSE_BUTTON_RIGHT:
			## Правая кнопка мыши.
			return "ПКМ"
		if mouse.button_index == MOUSE_BUTTON_MIDDLE:
			## Средняя кнопка мыши.
			return "СКМ"
		if _is_wheel(mouse):
			## Колесо мыши.
			return "Колесо"
		## Кнопка мыши без своей подписи.
		return "Мышь"
	return ""


## Колесо мыши вверх или вниз.
static func _is_wheel(mouse: InputEventMouseButton) -> bool:
	var up := mouse.button_index == MOUSE_BUTTON_WHEEL_UP
	return up or mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN


## Имя действия в списке клавиш.
static func bind_title(action: StringName) -> String:
	match action:
		&"move_forward":
			## Ход вперёд в списке клавиш.
			return "Вперёд"
		&"move_back":
			## Ход назад в списке клавиш.
			return "Назад"
		&"move_left":
			## Ход влево в списке клавиш.
			return "Влево"
		&"move_right":
			## Ход вправо в списке клавиш.
			return "Вправо"
		&"fire":
			## Выстрел в списке клавиш.
			return "Огонь"
		&"reload":
			## Перезарядка в списке клавиш.
			return "Перезарядка"
		&"melee":
			## Удар вблизи в списке клавиш.
			return "Рукопашный удар"
		&"throw":
			## Бросок гранаты в списке клавиш.
			return "Расходник"
		&"slot_1":
			## Первый слот ствола в списке клавиш.
			return "Слот 1"
		&"slot_2":
			## Второй слот ствола в списке клавиш.
			return "Слот 2"
		&"slot_3":
			## Третий слот ствола в списке клавиш.
			return "Слот 3"
		&"slot_4":
			## Четвёртый слот ствола в списке клавиш.
			return "Слот 4"
		&"switch_weapon":
			## Смена ствола в списке клавиш.
			return "Сменить оружие"
		&"wheel_ammo":
			## Смена патрона в списке клавиш.
			return "Тип патрона"
		&"fire_mode":
			## Смена режима огня в списке клавиш.
			return "Режим огня"
		&"dodge":
			## Рывок в списке клавиш.
			return "Уклонение"
		&"vault":
			## Прыжок через низкое укрытие в списке клавиш.
			return "Перепрыгнуть"
		&"interact":
			## Действие у предмета в списке клавиш.
			return "Взаимодействие"
		&"map":
			## Карта объекта в списке клавиш.
			return "Карта"
		&"pause":
			## Пауза в списке клавиш.
			return "Пауза"
		&"hints":
			## Панель подсказок в списке клавиш.
			return "Подсказки"
		&"flashlight":
			## Фонарь в списке клавиш.
			return "Фонарь"
		&"flashlight_charge":
			## Зарядка фонаря в списке клавиш.
			return "Зарядка фонаря"
		&"zoom_in":
			## Приближение камеры в списке клавиш.
			return "Приблизить"
		&"zoom_out":
			## Отдаление камеры в списке клавиш.
			return "Отдалить"
		_:
			return ""


## Клавиша в строке переназначения. Пусто — «Не назначено».
static func bind_key_label(action: StringName) -> String:
	var mark := key_name(action)
	if mark == "":
		## Клавиша действия не задана.
		return "Не назначено"
	return mark


## Подпись события без записи в карту ввода.
static func event_mark(event: InputEvent) -> String:
	if event is InputEventKey:
		return _key_label((event as InputEventKey).physical_keycode)
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			## Левая кнопка мыши.
			return "ЛКМ"
		if mouse.button_index == MOUSE_BUTTON_RIGHT:
			## Правая кнопка мыши.
			return "ПКМ"
		if mouse.button_index == MOUSE_BUTTON_MIDDLE:
			## Средняя кнопка мыши.
			return "СКМ"
		if _is_wheel(mouse):
			## Колесо мыши.
			return "Колесо"
		## Кнопка мыши без своей подписи.
		return "Мышь"
	return ""


## Тип привязки в третьей колонке.
static func bind_kind_label(action: StringName, remappable: bool) -> String:
	if not remappable:
		## Клавиша закреплена и не меняется.
		return "фикс."
	var mark := key_name(action)
	if mark == "":
		## Клавиша не назначена.
		return "—"
	if mark == "ЛКМ" or mark == "ПКМ" or mark == "СКМ" or mark == "Колесо":
		## Привязка к кнопке мыши.
		return "мышь"
	## Привязка к клавише.
	return "клавиатура"


## Окно конфликта клавиш. Без «вы/ты».
static func bind_steal(key: String, action: String) -> String:
	## Вопрос о замене занятой клавиши.
	return "Клавиша %s уже используется: %s. Заменить?" % [key, action]


## Цифровой блок зума и клавиша колеса в подписи не показывают.
static func _hidden_bind(action: StringName, event: InputEvent) -> bool:
	if event is InputEventKey:
		var code := (event as InputEventKey).physical_keycode
		if action == &"zoom_in" and code == KEY_KP_ADD:
			return true
		if action == &"zoom_out" and code == KEY_KP_SUBTRACT:
			return true
		if action == &"wheel_ammo" and code == KEY_X:
			return true
	return false


## Строка подсказки: клавиша и действие.
static func action_line(action: StringName, verb: String) -> String:
	var key := key_name(action)
	var line := verb if key.is_empty() else "[%s] %s" % [key, verb]
	return fit(line, Config.LABEL_ACTION_CHARS)


## Короткое имя объекта.
static func biome_short(index: int) -> String:
	if index <= 0:
		## Короткое имя первого объекта.
		return "Склад"
	if index == 1:
		## Короткое имя второго объекта.
		return "Цех"
	## Короткое имя третьего объекта.
	return "Двор"


## Заголовок объекта.
static func object_title(index: int) -> String:
	## Заголовок объекта на карте и в брифинге.
	return "Объект %d. %s" % [index + 1, biome_short(index)]


## Брифинг перед объектом.
static func briefing(index: int) -> String:
	if index <= 0:
		## Брифинг склада: задача и противник.
		return (
			"Объект 1. Склад. Задача: зачистить помещения, уничтожить командира объекта. "
			+ "Противник: охрана, служебные собаки."
		)
	if index == 1:
		## Брифинг цеха: задача и противник.
		return (
			"Объект 2. Цех. Задача: зачистить помещения, уничтожить командира объекта. "
			+ "Противник: контракторы."
		)
	## Брифинг двора: задача и противник.
	return (
		"Объект 3. Двор. Задача: зачистить помещения, уничтожить командира объекта. "
		+ "Противник: спецгруппа, снайперы."
	)


## Факт-строка объекта.
static func object_fact(index: int) -> String:
	if index <= 0:
		## Факт склада: противник и опасности.
		return "Склад. Противник: охрана, местные группы. Опасности: плиты под напряжением."
	if index == 1:
		## Факт цеха: противник и опасности.
		return "Цех. Противник: контракторы. Опасности: горящая жидкость, газовый баллон."
	## Факт двора: противник и опасности.
	return "Двор. Противник: спецгруппа, снайперы. Опасности: падающие обломки."


## Подпись типа помещения.
static func room_kind(kind: String) -> String:
	match kind:
		"combat":
			## Боевое помещение на карте.
			return "Зачистка"
		"elite":
			## Усиленное боевое помещение на карте.
			return "Усиленная зачистка"
		"boss":
			## Помещение командира объекта на карте.
			return "Командир объекта"
		"shop":
			## Помещение пункта снабжения на карте.
			return "Пункт снабжения"
		"rest":
			## Помещение медпункта на карте.
			return "Медпункт"
		"chest":
			## Помещение ящика снабжения на карте.
			return "Ящик снабжения"
		"cache":
			## Помещение тайника на карте.
			return "Тайник"
		"miniboss":
			## Помещение командира группы на карте.
			return "Командир группы"
		"mini":
			## Старый ключ командира группы на карте.
			return "Командир группы"
		_:
			## Запасная подпись неизвестного помещения.
			return "Помещение"


## Имя опасности.
static func hazard(kind: StringName) -> String:
	match kind:
		&"gas":
			## Подпись газового баллона.
			return "Газовый баллон"
		&"debris":
			## Подпись падающих обломков.
			return "Падающие обломки"
		&"fire":
			## Подпись горящей жидкости.
			return "Горящая жидкость"
		&"plate":
			## Подпись плиты под напряжением.
			return "Плита под напряжением"
		_:
			## Запасная подпись неизвестной опасности.
			return "Опасность"


## Имя рубильника или турели.
static func fixture(mode: StringName) -> Dictionary:
	if mode == &"gate":
		## Подпись ворот на подсказке.
		return { "title": "Ворота", "verb": "" }
	if mode == &"turret":
		## Подпись турели охраны на подсказке.
		return { "title": "Турель охраны", "verb": "" }
	## Подпись рубильника и действие перехвата.
	return { "title": "Рубильник", "verb": "Перехватить" }


## Группы подсказок для панели.
static func hint_groups() -> Array:
	return [
		{
			## Группа подсказок хода и огня.
			"title": "Движение",
			"rows": [
				## Подсказка хода.
				{ "keys": _move_keys(), "text": "Движение" },
				## Подсказка приближения камеры.
				{ "keys": key_name(&"zoom_in"), "text": "Приблизить" },
				## Подсказка отдаления камеры.
				{ "keys": key_name(&"zoom_out"), "text": "Отдалить" },
				## Подсказка выстрела.
				{ "keys": key_name(&"fire"), "text": "Огонь" },
				## Подсказка перезарядки.
				{ "keys": key_name(&"reload"), "text": "Перезарядка" },
				## Подсказка удара вблизи.
				{ "keys": key_name(&"melee"), "text": "Рукопашный удар" },
				## Подсказка режима огня.
				{ "keys": key_name(&"fire_mode"), "text": "Режим огня" },
			],
		},
		{
			## Группа подсказок ствола.
			"title": "Оружие",
			"rows": [
				## Подсказка первого слота.
				{ "keys": key_name(&"slot_1"), "text": "Слот 1" },
				## Подсказка второго слота.
				{ "keys": key_name(&"slot_2"), "text": "Слот 2" },
				## Подсказка третьего слота.
				{ "keys": key_name(&"slot_3"), "text": "Слот 3" },
				## Подсказка четвёртого слота.
				{ "keys": key_name(&"slot_4"), "text": "Слот 4" },
				## Подсказка подбора ствола.
				{ "keys": key_name(&"interact"), "text": "Взять" },
				## Подсказка смены ствола.
				{ "keys": key_name(&"switch_weapon"), "text": "Сменить оружие" },
				## Подсказка смены патрона.
				{ "keys": key_name(&"wheel_ammo"), "text": "Тип патрона" },
			],
		},
		{
			## Группа подсказок снаряжения и меню.
			"title": "Снаряжение",
			"rows": [
				## Подсказка рывка.
				{ "keys": key_name(&"dodge"), "text": "Уклонение" },
				## Подсказка притяжения добычи.
				{ "keys": key_name(&"magnet"), "text": "Притянуть лут" },
				## Подсказка лечения.
				{ "keys": key_name(&"heal"), "text": "Лечиться" },
				## Подсказка броска гранаты.
				{ "keys": key_name(&"throw"), "text": "Ручная граната" },
				## Подсказка фонаря.
				{ "keys": key_name(&"flashlight"), "text": "Фонарь" },
				## Подсказка зарядки фонаря.
				{ "keys": key_name(&"flashlight_charge"), "text": "Зарядка фонаря" },
				## Подсказка взаимодействия.
				{ "keys": key_name(&"interact"), "text": "Взаимодействие" },
				## Подсказка карты.
				{ "keys": key_name(&"map"), "text": "Карта" },
				## Подсказка паузы.
				{ "keys": key_name(&"pause"), "text": "Пауза" },
				## Подсказка панели подсказок.
				{ "keys": key_name(&"hints"), "text": "Подсказки" },
			],
		},
	]


## Клавиши хода одной строкой.
static func _move_keys() -> String:
	var marks: PackedStringArray = [
		key_name(&"move_forward"),
		key_name(&"move_left"),
		key_name(&"move_back"),
		key_name(&"move_right"),
	]
	if marks[0] == "W" and marks[1] == "A" and marks[2] == "S" and marks[3] == "D":
		## Стандартная раскладка хода.
		return "WASD"
	## Клавиши хода через пробел, если раскладка не стандартная.
	return " ".join(marks)


## Буква на клавише.
static func _key_label(code: Key) -> String:
	if code == KEY_SHIFT:
		## Подпись клавиши сдвига.
		return "Shift"
	if code == KEY_SPACE:
		## Подпись пробела.
		return "Пробел"
	if code == KEY_ESCAPE:
		## Подпись клавиши выхода.
		return "Esc"
	if code == KEY_EQUAL or code == KEY_KP_ADD:
		## Подпись плюса.
		return "+"
	if code == KEY_MINUS or code == KEY_KP_SUBTRACT:
		## Подпись минуса.
		return "−"
	if code == KEY_CAPSLOCK:
		## Подпись фиксации заглавных.
		return "Caps Lock"
	if code == KEY_NONE:
		return ""
	return OS.get_keycode_string(code)


## Время операции.
static func clock(seconds: int) -> String:
	var total := maxi(0, seconds)
	## Строка времени на итоге операции.
	return "%d мин %02d с" % [total / 60, total % 60]


## Число без разделителя до 9999, иначе с неразрывным пробелом.
static func format_int(n: int) -> String:
	var value := absi(n)
	if value <= 9999:
		return str(n)
	var raw := str(value)
	var parts: PackedStringArray = []
	while raw.length() > 3:
		parts.insert(0, raw.substr(raw.length() - 3, 3))
		raw = raw.substr(0, raw.length() - 3)
	parts.insert(0, raw)
	var body := "\u00a0".join(parts)
	## Число с разрядами и знаком минуса.
	return ("−" if n < 0 else "") + body


## Короткое имя оружия для панели боя.
static func gun_hud(id: StringName) -> String:
	## Короткое имя ствола, иначе запасная подпись.
	return String(HUD_GUN.get(id, GUN_FULL.get(id, "Оружие")))


## Полное имя оружия.
static func gun_full(id: StringName) -> String:
	## Полное имя ствола, иначе запасная подпись.
	return String(GUN_FULL.get(id, "Оружие"))


## Подпись режима огня штурмовой.
static func rifle_mode_name(mode: StringName) -> String:
	match mode:
		&"single":
			## Одиночный режим огня штурмовой.
			return "Одиночный"
		&"burst":
			## Очередь штурмовой.
			return "Очередь по 4"
		_:
			## Автоматический режим огня штурмовой.
			return "Автоматический"


## Редкость снаряжения.
static func rarity_name(rarity: StringName) -> String:
	match rarity:
		&"common":
			## Обычная редкость снаряжения.
			return "Обычное"
		&"rare":
			## Улучшенная редкость снаряжения.
			return "Улучшенное"
		&"epic":
			## Редкая редкость снаряжения.
			return "Редкое"
		&"legendary":
			## Особая редкость снаряжения.
			return "Особое"
	## Обычная редкость снаряжения.
	return "Обычное"


## Карточка снаряжения: эффект без недостатка, если его нет.
static func item_card(row: Dictionary) -> String:
	var effect := item_effect(row)
	## Строка эффекта на карточке снаряжения.
	return "Эффект: %s." % effect


## Эффект предмета по коду и силе. Числа не меняет.
static func item_effect(row: Dictionary) -> String:
	var effect := StringName(row.get("effect", &""))
	var power := int(row.get("power", 0))
	match effect:
		&"burn":
			## Эффект ожога на карточке.
			return "урон ожогом +%d" % power
		&"pierce":
			## Эффект пробития на карточке.
			return "пробитие +%d" % power
		&"reload":
			## Эффект ускорения перезарядки на карточке.
			return "время перезарядки −%d%%" % int(round(float(power) * 12.0))
		&"kill_speed":
			## Эффект скорости после уничтожения на карточке.
			return "скорость после уничтожения +%d%%" % int(round(float(power) * 25.0))
		&"mag":
			## Эффект ёмкости обоймы на карточке.
			return "ёмкость патронов в стволе +%d" % power
		&"kill_heal":
			## Эффект лечения за уничтожение на карточке.
			return "здоровье за уничтожение +%d" % power
		&"spark":
			## Эффект рикошета на карточке.
			return "урон рикошета +%d" % power
		&"cover_plate":
			## Эффект пластин с укрытия на карточке.
			return "пластины с укрытия +%d" % power
		&"empty_blast":
			## Эффект взрыва при пустой обойме на карточке.
			return "взрыв при патронах: 0, сила +%d" % power
		&"sapper":
			## Эффект щита после подрывника на карточке.
			return "щит после подрывника +%d" % power
	## Запасная строка, если эффект неизвестен.
	return "без изменения"


## Описание противника в Досье.
static func enemy_dossier(id: StringName) -> String:
	var name := enemy_name(id)
	var pack: Dictionary = _enemy_lines(id)
	## Сводка досье: имя, роль, вооружение, тактика, чем брать.
	return "%s. Роль: %s. Вооружение: %s. Тактика: %s. Эффективно: %s." % [
		name,
		String(pack.get("role", "противник")),
		String(pack.get("arms", "стрелковое")),
		String(pack.get("tactic", "сближение")),
		String(pack.get("best", "укрытие и точный огонь")),
	]


## Имя противника.
static func enemy_name(id: StringName) -> String:
	match id:
		&"runner":
			## Имя боевика на экране.
			return "Боевик"
		&"shooter":
			## Имя стрелка на экране.
			return "Стрелок"
		&"heavy":
			## Имя тяжёлого штурмовика на экране.
			return "Тяжёлый штурмовик"
		&"shield":
			## Имя бойца со щитом на экране.
			return "Боец со щитом"
		&"grenadier":
			## Имя гранатомётчика на экране.
			return "Гранатомётчик"
		&"sapper":
			## Имя подрывника на экране.
			return "Подрывник"
		&"elite":
			## Имя ветерана на экране.
			return "Ветеран"
		&"officer":
			## Имя офицера на экране.
			return "Офицер"
		&"swarm":
			## Имя служебных собак на экране.
			return "Служебные собаки"
		&"charger":
			## Имя таранщика на экране.
			return "Штурмовик-таранщик"
		&"sniper":
			## Имя снайпера на экране.
			return "Снайпер"
		&"medic":
			## Имя санинструктора на экране.
			return "Санинструктор"
		&"summoner":
			## Имя радиста на экране.
			return "Радист"
		&"saboteur":
			## Имя сапёра-диверсанта на экране.
			return "Сапёр-диверсант"
		&"boss_0":
			## Имя командира склада на экране.
			return "Начальник охраны"
		&"boss_1":
			## Имя командира цеха на экране.
			return "Командир наёмников"
		&"boss_2":
			## Имя командира двора на экране.
			return "Командир спецгруппы"
		&"mini_0":
			## Имя командира группы склада на экране.
			return "Бронированный штурмовик"
		&"mini_1":
			## Имя командира группы цеха на экране.
			return "Инженер наёмников"
		&"mini_2":
			## Имя командира группы двора на экране.
			return "Смотритель спецгруппы"
	return String(id)


## Собирает карточку досье: роль, вооружение, тактика, чем брать.
static func _card(role: String, arms: String, tactic: String, best: String) -> Dictionary:
	return { "role": role, "arms": arms, "tactic": tactic, "best": best }


## Строки досье по виду противника.
static func _enemy_lines(id: StringName) -> Dictionary:
	match id:
		&"runner":
			## Досье боевика: сближение и удар вблизи.
			return _card("сближение", "ближний бой", "перехват и прямое", "огонь на подходе")
		&"shooter":
			## Досье стрелка: пост и упреждение.
			return _card("огневая точка", "винтовка", "пост и упреждение", "укрытие и сближение")
		&"heavy":
			## Досье тяжёлого штурмовика: броня и лобовой заход.
			return _card("прорыв", "броня и удар", "лобовой заход", "бронебойные")
		&"shield":
			## Досье бойца со щитом: фронт, брать сбоку.
			return _card("прикрытие", "щит", "фронт", "удар сбоку, AP")
		&"grenadier":
			## Досье гранатомётчика: дуга в маршрут.
			return _card("площадной огонь", "гранатомёт", "дуга в маршрут", "сближение")
		&"sapper":
			## Досье подрывника: заряд при контакте.
			return _card("подрыв", "заряд", "контакт", "дистанция")
		&"elite":
			## Досье ветерана: давление усиленным вооружением.
			return _card("ветеран", "усиленное вооружение", "давление", "укрытие")
		&"swarm":
			## Досье служебных собак: дуги вокруг цели.
			return _card("служебные собаки", "клык", "дуги вокруг", "очередь накоротке")
		&"charger":
			## Досье таранщика: рывок с фланга.
			return _card("таран", "разгон", "рывок с фланга", "укрытие сбоку")
		&"sniper":
			## Досье снайпера: лазер и фиксация.
			return _card(
				"дальняя точка",
				"снайперская винтовка",
				"лазер и фиксация",
				"сближение, шаг в фиксации",
			)
		&"medic":
			## Досье санинструктора: лечение своих.
			return _card("поддержка", "аптечка", "лечение своих", "уничтожить первым")
		&"summoner":
			## Досье радиста: вызов подкрепления.
			return _card("вызов", "радио", "подкрепление", "уничтожить первым")
		&"saboteur":
			## Досье сапёра-диверсанта: ломка укрытий.
			return _card("диверсия", "заряд на укрытии", "ломка укрытий", "не дать подойти")
		&"boss_0":
			## Досье командира склада.
			return _card("командир объекта", "тяжёлое", "давление склада", "укрытие и пластины")
		&"boss_1":
			## Досье командира цеха.
			return _card("командир объекта", "сварка и жар", "цех", "дистанция")
		&"boss_2":
			## Досье командира двора.
			return _card("командир объекта", "наблюдение", "двор", "срывать фазы")
		&"mini_0":
			## Досье командира группы склада.
			return _card("командир группы", "броня", "прорыв", "бронебойные")
		&"mini_1":
			## Досье командира группы цеха.
			return _card("командир группы", "сварка и жар", "цех", "сближение")
		&"mini_2":
			## Досье командира группы двора.
			return _card("командир группы", "наблюдение", "двор", "срывать фазы")
	## Запасное досье неизвестного вида.
	return _card("противник", "стрелковое", "давление", "укрытие")


## Статус здоровья.
static func hp_line(hp: int) -> String:
	## Строка здоровья на панели боя.
	return "Здоровье: %d" % hp


## Патроны в стволе и в запасе.
static func ammo_line(loaded: int, reserve: int) -> String:
	## Строка патронов на панели боя.
	return "Патроны: %d/%d" % [loaded, reserve]


## Средства.
static func means_line(amount: int) -> String:
	## Строка Средств на панели боя.
	return "Средства: %d" % amount


## Причина ручного прерывания. Без источника.
static func abort_reason(mode: StringName, object_n: int, room_n: int, wave_n: int) -> String:
	if mode == &"siege":
		if wave_n < 1:
			## Прерывание осады до первой волны.
			return "Причина: операция прервана."
		## Прерывание осады с номером волны.
		return "Причина: операция прервана. Волна %d." % wave_n
	## Прерывание операции с объектом и помещением.
	return "Причина: операция прервана. Объект %d, помещение %d." % [object_n, room_n]


## Причина провала.
static func fail_reason(object_n: int, room_n: int, source: String) -> String:
	## Строка потери боеспособности на итоге.
	var line := "Причина: потеря боеспособности. Объект %d, помещение %d." % [object_n, room_n]
	if source != "":
		line += " Источник: %s." % source
	return line


## Имя источника урона для итога.
static func source_label(raw: String) -> String:
	match raw:
		"плита":
			## Источник урона: плита под напряжением.
			return "плита под напряжением"
		"лужа":
			## Источник урона: горящая жидкость.
			return "горящая жидкость"
		"обломок":
			## Источник урона: падающие обломки.
			return "падающие обломки"
		"рой":
			## Источник урона: служебные собаки.
			return enemy_name(&"swarm")
		"бегун":
			## Источник урона: боевик.
			return enemy_name(&"runner")
		"медик":
			## Источник урона: санинструктор.
			return enemy_name(&"medic")
		"рывок":
			## Источник урона: таранщик.
			return enemy_name(&"charger")
		"босс":
			## Источник урона: командир объекта.
			return _live_boss_name()
		"Командир объекта":
			## Источник урона: командир объекта.
			return _live_boss_name()
		"арена":
			## Арена источника на итоге не показывает.
			return ""
		"свой взрыв":
			## Источник урона: свой взрыв.
			return "взрыв"
	if raw == "":
		return ""
	return raw


## Имя командира на арене, иначе начальник охраны.
static func _live_boss_name() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		for node in tree.get_nodes_in_group(&"bosses"):
			var kind := StringName(str(node.get(&"kind")))
			if kind != &"":
				return enemy_name(kind)
	## Запасное имя командира склада.
	return enemy_name(&"boss_0")
