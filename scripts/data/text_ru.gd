## Все строки интерфейса и подписей. Сокращение режет только целые слова.
## Док: docs/IMPLEMENTED.md › Навигация
extends RefCounted

const Config := preload("res://scripts/data/config.gd")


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
	return "%d %s" % [n, word]


## Подпись клавиши действия.
static func key_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return ""
	var event: InputEvent = events[0]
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
		if mouse.button_index == MOUSE_BUTTON_WHEEL_UP or mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			return "Колесо"
		return "Мышь"
	return ""


## Строка подсказки: клавиша и действие.
static func action_line(action: StringName, verb: String) -> String:
	var key := key_name(action)
	var line := verb if key.is_empty() else "[%s] %s" % [key, verb]
	return fit(line, Config.LABEL_ACTION_CHARS)


## Короткое имя этажа.
static func biome_short(index: int) -> String:
	if index <= 0:
		return "Неон"
	if index == 1:
		return "Цех"
	return "Двор"


## Подпись типа комнаты.
static func room_kind(kind: String) -> String:
	match kind:
		"combat":
			return "Бой"
		"elite":
			return "Элита"
		"boss":
			return "Босс"
		"shop":
			return "Лавка"
		"rest":
			return "Привал"
		"event":
			return "Событие"
		"chest":
			return "Сундук"
		"altar":
			return "Алтарь"
		"miniboss":
			return "Мини-босс"
		"mini":
			return "Мини-босс"
		_:
			return "Комната"


## Текст случайного события.
static func event_line(event_id: StringName, warning: bool) -> String:
	var name := "Событие в комнате"
	if event_id == &"blackout":
		name = "Погаснет свет, стреляй по вспышкам"
	elif event_id == &"breach":
		name = "Сбоку выбегут ещё"
	elif event_id == &"supply":
		name = "В зале появится ящик патронов"
	elif event_id == &"ambush":
		name = "Засада сбоку"
	elif event_id == &"flank":
		name = "Сбоку ударят двое"
	elif event_id == &"cache":
		name = "В центре ящик, к нему бежит враг"
	if warning:
		return "Скоро: %s" % name
	return name


## Имя ловушки.
static func hazard(kind: StringName) -> String:
	if kind == &"gas":
		return "Сейчас взорвётся"
	if kind == &"debris":
		return "Уйди с тени"
	if kind == &"belt":
		return "Лента столкнёт"
	if kind == &"fire":
		return "Огонь жжёт"
	return "Плита вспыхнет"


## Имя рубильника или турели.
static func fixture(mode: StringName) -> Dictionary:
	if mode == &"gate":
		return {"title": "Проход справа", "verb": ""}
	if mode == &"turret":
		return {"title": "Турель стреляет", "verb": ""}
	return {"title": "Рубильник", "verb": "Выключить"}


## Группы подсказок для панели.
static func hint_groups() -> Array:
	return [
		{"title": "Движение и бой", "rows": [
			{"keys": _move_keys(), "text": "Ход"},
			{"keys": key_name(&"fire"), "text": "Огонь"},
			{"keys": key_name(&"reload"), "text": "Треть, удержание — весь"},
			{"keys": key_name(&"melee"), "text": "Удар стволом"},
			{"keys": key_name(&"fire_mode"), "text": "Режим огня"},
		]},
		{"title": "Оружие", "rows": [
			{"keys": _slot_keys(), "text": "Слоты"},
			{"keys": key_name(&"switch_weapon"), "text": "Сменить"},
			{"keys": "X · клик · колесо", "text": "Вид патрона"},
		]},
		{"title": "Снаряжение", "rows": [
			{"keys": key_name(&"dodge"), "text": "Кувырок"},
			{"keys": key_name(&"throw"), "text": "Граната"},
			{"keys": key_name(&"interact"), "text": "Взять"},
		]},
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


## Клавиши слотов одной строкой.
static func _slot_keys() -> String:
	return "%s %s %s" % [key_name(&"select_light"), key_name(&"select_main"), key_name(&"select_heavy")]


## Буква на клавише.
static func _key_label(code: Key) -> String:
	if code == KEY_SPACE:
		return "Пробел"
	if code == KEY_ESCAPE:
		return "Esc"
	if code == KEY_NONE:
		return ""
	return OS.get_keycode_string(code)
