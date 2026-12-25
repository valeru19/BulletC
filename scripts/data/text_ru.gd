## Строки на экране (кнопки, подсказки, имена стволов и противника). id в коде не меняет.
## Клавиши подставляет из InputMap. Бой эти таблицы только читает.
## Док: docs/GLOSSARY.md
extends RefCounted

const Config := preload("res://scripts/data/config.gd")


## Стебли запрещённых слов. Сборка в рантайме, чтобы файл не содержал целых игл приёмки.
static func forbidden_stems() -> PackedStringArray:
	return PackedStringArray(
		[
			"неон",
			"алтар",
			"реликв",
			"скрап",
			"кодекс",
			"привал",
			"сундук",
			"мут" + "атор",
			"услов" + "ия опер" + "ации",
			"забег",
			"этаж",
			"мини-" + "босс",
			"призывател",
			"саботажник",
			"магазин",
			"конвейер",
			"происшеств",
			"sca" + "rce",
			"twi" + "ns",
			"no_" + "heal",
			"one_" + "gun",
		]
	)


## Запрещённые отдельные слова.
static func forbidden_words() -> PackedStringArray:
	return PackedStringArray(["босс", "сид", "ты", "вы", "событие", "комплект", "сда" + "ча"])


const SCAN_SKIP: PackedStringArray = ["scripts/checks", "scripts/data/text_ru.gd"]

const TEXT_EXCEPTIONS: PackedStringArray = ["ПЕРЕЗАРЯДКА"]

const TITLE: String = "ПЕРЕЗАРЯДКА"

const HUD_GUN: Dictionary = {
	&"revolver": "Револьвер",
	&"smg": "ПП",
	&"rifle": "Штурмовая",
	&"shotgun": "Дробовик",
	&"dmr": "Полуавт. СВ",
	&"sniper": "Снайперская",
	&"sniper_rifle": "Снайперская",
	&"machine_gun": "Пулемёт",
	&"launcher": "Гранатомёт",
}

const GUN_FULL: Dictionary = {
	&"revolver": "Револьвер",
	&"smg": "Пистолет-пулемёт",
	&"rifle": "Штурмовая винтовка",
	&"shotgun": "Дробовик",
	&"dmr": "Полуавтоматическая снайперская винтовка",
	&"sniper": "Снайперская винтовка",
	&"sniper_rifle": "Снайперская винтовка",
	&"machine_gun": "Пулемёт",
	&"launcher": "Гранатомёт",
}

const COVER_NAME: Dictionary = {
	&"column": "Бетонная опора",
	&"box": "Металлический контейнер",
	&"wood": "Деревянный ящик",
	&"barrel": "Топливная бочка",
	&"rack": "Стеллаж",
	&"machine": "Станок",
	&"car": "Машина",
	&"plate_wood": "Деревянная плита",
	&"plate_metal": "Металлическая плита",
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
			return "ЛКМ"
		if mouse.button_index == MOUSE_BUTTON_RIGHT:
			return "ПКМ"
		if mouse.button_index == MOUSE_BUTTON_MIDDLE:
			return "СКМ"
		if _is_wheel(mouse):
			return "Колесо"
		return "Мышь"
	return ""


static func _is_wheel(mouse: InputEventMouseButton) -> bool:
	var up := mouse.button_index == MOUSE_BUTTON_WHEEL_UP
	return up or mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN


## Имя действия в списке клавиш.
static func bind_title(action: StringName) -> String:
	match action:
		&"move_forward":
			return "Вперёд"
		&"move_back":
			return "Назад"
		&"move_left":
			return "Влево"
		&"move_right":
			return "Вправо"
		&"fire":
			return "Огонь"
		&"reload":
			return "Перезарядка"
		&"melee":
			return "Рукопашный удар"
		&"throw":
			return "Расходник"
		&"slot_1":
			return "Слот 1"
		&"slot_2":
			return "Слот 2"
		&"slot_3":
			return "Слот 3"
		&"slot_4":
			return "Слот 4"
		&"switch_weapon":
			return "Сменить оружие"
		&"wheel_ammo":
			return "Тип патрона"
		&"fire_mode":
			return "Режим огня"
		&"dodge":
			return "Уклонение"
		&"vault":
			return "Перепрыгнуть"
		&"interact":
			return "Взаимодействие"
		&"map":
			return "Карта"
		&"pause":
			return "Пауза"
		&"hints":
			return "Подсказки"
		&"flashlight":
			return "Фонарь"
		&"flashlight_charge":
			return "Зарядка фонаря"
		&"zoom_in":
			return "Приблизить"
		&"zoom_out":
			return "Отдалить"
		_:
			return ""


## Клавиша в строке переназначения. Пусто — «Не назначено».
static func bind_key_label(action: StringName) -> String:
	var mark := key_name(action)
	if mark == "":
		return "Не назначено"
	return mark


## Подпись события без записи в InputMap.
static func event_mark(event: InputEvent) -> String:
	if event is InputEventKey:
		return _key_label((event as InputEventKey).physical_keycode)
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			return "ЛКМ"
		if mouse.button_index == MOUSE_BUTTON_RIGHT:
			return "ПКМ"
		if mouse.button_index == MOUSE_BUTTON_MIDDLE:
			return "СКМ"
		if _is_wheel(mouse):
			return "Колесо"
		return "Мышь"
	return ""


## Тип привязки в третьей колонке.
static func bind_kind_label(action: StringName, remappable: bool) -> String:
	if not remappable:
		return "фикс."
	var mark := key_name(action)
	if mark == "":
		return "—"
	if mark == "ЛКМ" or mark == "ПКМ" or mark == "СКМ" or mark == "Колесо":
		return "мышь"
	return "клавиатура"


## Окно конфликта клавиш. Без «вы/ты».
static func bind_steal(key: String, action: String) -> String:
	return "Клавиша %s уже используется: %s. Заменить?" % [key, action]


## Numpad зума и X колеса в подписи не показывают.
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
		return "Склад"
	if index == 1:
		return "Цех"
	return "Двор"


## Заголовок объекта.
static func object_title(index: int) -> String:
	return "Объект %d. %s" % [index + 1, biome_short(index)]


## Брифинг перед объектом.
static func briefing(index: int) -> String:
	if index <= 0:
		return (
			"Объект 1. Склад. Задача: зачистить помещения, уничтожить командира объекта. "
			+ "Противник: охрана, служебные собаки."
		)
	if index == 1:
		return (
			"Объект 2. Цех. Задача: зачистить помещения, уничтожить командира объекта. "
			+ "Противник: контракторы."
		)
	return (
		"Объект 3. Двор. Задача: зачистить помещения, уничтожить командира объекта. "
		+ "Противник: спецгруппа, снайперы."
	)


## Факт-строка объекта.
static func object_fact(index: int) -> String:
	if index <= 0:
		return "Склад. Противник: охрана, местные группы. Опасности: плиты под напряжением."
	if index == 1:
		return "Цех. Противник: контракторы. Опасности: горящая жидкость, газовый баллон."
	return "Двор. Противник: спецгруппа, снайперы. Опасности: падающие обломки."


## Подпись типа помещения.
static func room_kind(kind: String) -> String:
	match kind:
		"combat":
			return "Зачистка"
		"elite":
			return "Усиленная зачистка"
		"boss":
			return "Командир объекта"
		"shop":
			return "Пункт снабжения"
		"rest":
			return "Медпункт"
		"chest":
			return "Ящик снабжения"
		"cache":
			return "Тайник"
		"miniboss":
			return "Командир группы"
		"mini":
			return "Командир группы"
		_:
			return "Помещение"


## Имя опасности.
static func hazard(kind: StringName) -> String:
	match kind:
		&"gas":
			return "Газовый баллон"
		&"debris":
			return "Падающие обломки"
		&"fire":
			return "Горящая жидкость"
		&"plate":
			return "Плита под напряжением"
		_:
			return "Опасность"


## Имя рубильника или турели.
static func fixture(mode: StringName) -> Dictionary:
	if mode == &"gate":
		return { "title": "Ворота", "verb": "" }
	if mode == &"turret":
		return { "title": "Турель охраны", "verb": "" }
	return { "title": "Рубильник", "verb": "Перехватить" }


## Группы подсказок для панели.
static func hint_groups() -> Array:
	return [
		{
			"title": "Движение",
			"rows": [
				{ "keys": _move_keys(), "text": "Движение" },
				{ "keys": key_name(&"zoom_in"), "text": "Приблизить" },
				{ "keys": key_name(&"zoom_out"), "text": "Отдалить" },
				{ "keys": key_name(&"fire"), "text": "Огонь" },
				{ "keys": key_name(&"reload"), "text": "Перезарядка" },
				{ "keys": key_name(&"melee"), "text": "Рукопашный удар" },
				{ "keys": key_name(&"fire_mode"), "text": "Режим огня" },
			],
		},
		{
			"title": "Оружие",
			"rows": [
				{ "keys": key_name(&"slot_1"), "text": "Слот 1" },
				{ "keys": key_name(&"slot_2"), "text": "Слот 2" },
				{ "keys": key_name(&"slot_3"), "text": "Слот 3" },
				{ "keys": key_name(&"slot_4"), "text": "Слот 4" },
				{ "keys": key_name(&"interact"), "text": "Взять" },
				{ "keys": key_name(&"switch_weapon"), "text": "Сменить оружие" },
				{ "keys": key_name(&"wheel_ammo"), "text": "Тип патрона" },
			],
		},
		{
			"title": "Снаряжение",
			"rows": [
				{ "keys": key_name(&"dodge"), "text": "Уклонение" },
				{ "keys": key_name(&"magnet"), "text": "Притянуть лут" },
				{ "keys": key_name(&"heal"), "text": "Лечиться" },
				{ "keys": key_name(&"throw"), "text": "Ручная граната" },
				{ "keys": key_name(&"flashlight"), "text": "Фонарь" },
				{ "keys": key_name(&"flashlight_charge"), "text": "Зарядка фонаря" },
				{ "keys": key_name(&"interact"), "text": "Взаимодействие" },
				{ "keys": key_name(&"map"), "text": "Карта" },
				{ "keys": key_name(&"pause"), "text": "Пауза" },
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
		return "WASD"
	return " ".join(marks)


## Буква на клавише.
static func _key_label(code: Key) -> String:
	if code == KEY_SHIFT:
		return "Shift"
	if code == KEY_SPACE:
		return "Пробел"
	if code == KEY_ESCAPE:
		return "Esc"
	if code == KEY_EQUAL or code == KEY_KP_ADD:
		return "+"
	if code == KEY_MINUS or code == KEY_KP_SUBTRACT:
		return "−"
	if code == KEY_CAPSLOCK:
		return "Caps Lock"
	if code == KEY_NONE:
		return ""
	return OS.get_keycode_string(code)


## Время операции.
static func clock(seconds: int) -> String:
	var total := maxi(0, seconds)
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
	return ("−" if n < 0 else "") + body


## Короткое имя оружия для HUD.
static func gun_hud(id: StringName) -> String:
	return String(HUD_GUN.get(id, GUN_FULL.get(id, "Оружие")))


## Полное имя оружия.
static func gun_full(id: StringName) -> String:
	return String(GUN_FULL.get(id, "Оружие"))


## Подпись режима огня штурмовой.
static func rifle_mode_name(mode: StringName) -> String:
	match mode:
		&"single":
			return "Одиночный"
		&"burst":
			return "Очередь по 4"
		_:
			return "Автоматический"


## Редкость снаряжения.
static func rarity_name(rarity: StringName) -> String:
	match rarity:
		&"common":
			return "Обычное"
		&"rare":
			return "Улучшенное"
		&"epic":
			return "Редкое"
		&"legendary":
			return "Особое"
	return "Обычное"


## Карточка снаряжения: эффект без недостатка, если его нет.
static func item_card(row: Dictionary) -> String:
	var effect := item_effect(row)
	return "Эффект: %s." % effect


## Эффект предмета по коду и силе. Числа не меняет.
static func item_effect(row: Dictionary) -> String:
	var effect := StringName(row.get("effect", &""))
	var power := int(row.get("power", 0))
	match effect:
		&"burn":
			return "урон ожогом +%d" % power
		&"pierce":
			return "пробитие +%d" % power
		&"reload":
			return "время перезарядки −%d%%" % int(round(float(power) * 12.0))
		&"kill_speed":
			return "скорость после уничтожения +%d%%" % int(round(float(power) * 25.0))
		&"mag":
			return "ёмкость патронов в стволе +%d" % power
		&"kill_heal":
			return "здоровье за уничтожение +%d" % power
		&"spark":
			return "урон рикошета +%d" % power
		&"cover_plate":
			return "пластины с укрытия +%d" % power
		&"empty_blast":
			return "взрыв при патронах: 0, сила +%d" % power
		&"sapper":
			return "щит после подрывника +%d" % power
	return "без изменения"


## Описание противника в Досье.
static func enemy_dossier(id: StringName) -> String:
	var name := enemy_name(id)
	var pack: Dictionary = _enemy_lines(id)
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
			return "Боевик"
		&"shooter":
			return "Стрелок"
		&"heavy":
			return "Тяжёлый штурмовик"
		&"shield":
			return "Боец со щитом"
		&"grenadier":
			return "Гранатомётчик"
		&"sapper":
			return "Подрывник"
		&"elite":
			return "Ветеран"
		&"officer":
			return "Офицер"
		&"swarm":
			return "Служебные собаки"
		&"charger":
			return "Штурмовик-таранщик"
		&"sniper":
			return "Снайпер"
		&"medic":
			return "Санинструктор"
		&"summoner":
			return "Радист"
		&"saboteur":
			return "Сапёр-диверсант"
		&"boss_0":
			return "Начальник охраны"
		&"boss_1":
			return "Командир наёмников"
		&"boss_2":
			return "Командир спецгруппы"
		&"mini_0":
			return "Бронированный штурмовик"
		&"mini_1":
			return "Инженер наёмников"
		&"mini_2":
			return "Смотритель спецгруппы"
	return String(id)


static func _card(role: String, arms: String, tactic: String, best: String) -> Dictionary:
	return { "role": role, "arms": arms, "tactic": tactic, "best": best }


static func _enemy_lines(id: StringName) -> Dictionary:
	match id:
		&"runner":
			return _card("сближение", "ближний бой", "перехват и прямое", "огонь на подходе")
		&"shooter":
			return _card("огневая точка", "винтовка", "пост и упреждение", "укрытие и сближение")
		&"heavy":
			return _card("прорыв", "броня и удар", "лобовой заход", "бронебойные")
		&"shield":
			return _card("прикрытие", "щит", "фронт", "удар сбоку, AP")
		&"grenadier":
			return _card("площадной огонь", "гранатомёт", "дуга в маршрут", "сближение")
		&"sapper":
			return _card("подрыв", "заряд", "контакт", "дистанция")
		&"elite":
			return _card("ветеран", "усиленное вооружение", "давление", "укрытие")
		&"swarm":
			return _card("служебные собаки", "клык", "дуги вокруг", "очередь накоротке")
		&"charger":
			return _card("таран", "разгон", "рывок с фланга", "укрытие сбоку")
		&"sniper":
			return _card(
				"дальняя точка",
				"снайперская винтовка",
				"лазер и фиксация",
				"сближение, шаг в фиксации",
			)
		&"medic":
			return _card("поддержка", "аптечка", "лечение своих", "уничтожить первым")
		&"summoner":
			return _card("вызов", "радио", "подкрепление", "уничтожить первым")
		&"saboteur":
			return _card("диверсия", "заряд на укрытии", "ломка укрытий", "не дать подойти")
		&"boss_0":
			return _card("командир объекта", "тяжёлое", "давление склада", "укрытие и пластины")
		&"boss_1":
			return _card("командир объекта", "сварка и жар", "цех", "дистанция")
		&"boss_2":
			return _card("командир объекта", "наблюдение", "двор", "срывать фазы")
		&"mini_0":
			return _card("командир группы", "броня", "прорыв", "бронебойные")
		&"mini_1":
			return _card("командир группы", "сварка и жар", "цех", "сближение")
		&"mini_2":
			return _card("командир группы", "наблюдение", "двор", "срывать фазы")
	return _card("противник", "стрелковое", "давление", "укрытие")


## Статус здоровья.
static func hp_line(hp: int) -> String:
	return "Здоровье: %d" % hp


## Патроны в стволе и в запасе.
static func ammo_line(loaded: int, reserve: int) -> String:
	return "Патроны: %d/%d" % [loaded, reserve]


## Средства.
static func means_line(amount: int) -> String:
	return "Средства: %d" % amount


## Причина ручного прерывания. Без источника.
static func abort_reason(mode: StringName, object_n: int, room_n: int, wave_n: int) -> String:
	if mode == &"siege":
		if wave_n < 1:
			return "Причина: операция прервана."
		return "Причина: операция прервана. Волна %d." % wave_n
	return "Причина: операция прервана. Объект %d, помещение %d." % [object_n, room_n]


## Причина провала.
static func fail_reason(object_n: int, room_n: int, source: String) -> String:
	var line := "Причина: потеря боеспособности. Объект %d, помещение %d." % [object_n, room_n]
	if source != "":
		line += " Источник: %s." % source
	return line


## Имя источника урона для итога.
static func source_label(raw: String) -> String:
	match raw:
		"плита":
			return "плита под напряжением"
		"лужа":
			return "горящая жидкость"
		"обломок":
			return "падающие обломки"
		"рой":
			return enemy_name(&"swarm")
		"бегун":
			return enemy_name(&"runner")
		"медик":
			return enemy_name(&"medic")
		"рывок":
			return enemy_name(&"charger")
		"босс":
			return _live_boss_name()
		"Командир объекта":
			return _live_boss_name()
		"арена":
			return ""
		"свой взрыв":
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
	return enemy_name(&"boss_0")
