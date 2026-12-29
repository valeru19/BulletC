## Таблица клавиш вкладки «Игра»: исходные назначения и запись секции input (клавиши) в settings.cfg. Не узел сцены.
## main.gd (главная сцена) зовёт register при старте. Колесо (тип патрона) и пауза не переназначаются.
## Док: docs/IMPLEMENTED.md › Навигация
extends RefCounted

## Подключает user_files.gd.
const UserFiles := preload("res://scripts/runtime/user_files.gd")

## Действия вкладки «Игра» в порядке списка на экране.
const LIST: Array = [
	{ &"id": &"move_forward", &"key": KEY_W, &"mouse": 0, &"remap": true },
	{ &"id": &"move_back", &"key": KEY_S, &"mouse": 0, &"remap": true },
	{ &"id": &"move_left", &"key": KEY_A, &"mouse": 0, &"remap": true },
	{ &"id": &"move_right", &"key": KEY_D, &"mouse": 0, &"remap": true },
	{ &"id": &"fire", &"key": KEY_NONE, &"mouse": MOUSE_BUTTON_LEFT, &"remap": true },
	{ &"id": &"reload", &"key": KEY_R, &"mouse": 0, &"remap": true },
	{ &"id": &"melee", &"key": KEY_V, &"mouse": 0, &"remap": true },
	{ &"id": &"throw", &"key": KEY_G, &"mouse": 0, &"remap": true },
	{ &"id": &"slot_1", &"key": KEY_1, &"mouse": 0, &"remap": true },
	{ &"id": &"slot_2", &"key": KEY_2, &"mouse": 0, &"remap": true },
	{ &"id": &"slot_3", &"key": KEY_3, &"mouse": 0, &"remap": true },
	{ &"id": &"slot_4", &"key": KEY_4, &"mouse": 0, &"remap": true },
	{ &"id": &"switch_weapon", &"key": KEY_F, &"mouse": 0, &"remap": true },
	{ &"id": &"wheel_ammo", &"key": KEY_NONE, &"mouse": 0, &"remap": false, &"wheel": true },
	{ &"id": &"fire_mode", &"key": KEY_B, &"mouse": 0, &"remap": true },
	{ &"id": &"dodge", &"key": KEY_SPACE, &"mouse": 0, &"remap": true },
	{ &"id": &"interact", &"key": KEY_E, &"mouse": 0, &"remap": true },
	{ &"id": &"map", &"key": KEY_M, &"mouse": 0, &"remap": true },
	{ &"id": &"pause", &"key": KEY_ESCAPE, &"mouse": 0, &"remap": false },
	{ &"id": &"hints", &"key": KEY_H, &"mouse": 0, &"remap": true },
	{ &"id": &"flashlight", &"key": KEY_T, &"mouse": 0, &"remap": true },
	{ &"id": &"flashlight_charge", &"key": KEY_C, &"mouse": 0, &"remap": true },
	{ &"id": &"zoom_in", &"key": KEY_EQUAL, &"mouse": 0, &"remap": true },
	{ &"id": &"zoom_out", &"key": KEY_MINUS, &"mouse": 0, &"remap": true },
]

## Дополнительные клавиши зума на цифровой клавиатуре.
const EXTRA: Dictionary = { &"zoom_in": [KEY_KP_ADD], &"zoom_out": [KEY_KP_SUBTRACT] }


## Объявляет действия, ставит исходные назначения, читает секцию input (клавиши).
static func register() -> void:
	for row: Dictionary in LIST:
		_ensure(StringName(row[&"id"]))
	_bind_key(&"select_light", KEY_1)
	_bind_key(&"select_main", KEY_2)
	_bind_key(&"select_heavy", KEY_3)
	_bind_key(&"magnet", KEY_Q)
	_bind_key(&"heal", KEY_H)
	_bind_key(&"vault", KEY_SHIFT)
	reset_listed()
	apply_file()


## Ставит таблицу LIST без записи на диск.
static func reset_listed() -> void:
	for row: Dictionary in LIST:
		_apply_row(row)


## Читает секцию input (клавиши). Нет ключа — исходное назначение. Чужой ключ не трогает.
static func apply_file() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(UserFiles.file("settings.cfg")) != OK:
		return
	if not cfg.has_section("input"):
		return
	for row: Dictionary in LIST:
		var id := StringName(row[&"id"])
		var name := String(id)
		if not cfg.has_section_key("input", name):
			_apply_row(row)
			continue
		if not bool(row[&"remap"]):
			_apply_row(row)
			continue
		var raw := str(cfg.get_value("input", name, ""))
		if raw.strip_edges() == "":
			_set_primary(id, null)
			continue
		var event := decode(raw)
		if event == null:
			_apply_row(row)
			continue
		_set_primary(id, event)


## Пишет секцию input (клавиши), остальные секции файла не трогает.
static func save_file() -> void:
	var cfg := ConfigFile.new()
	cfg.load(UserFiles.file("settings.cfg"))
	for row: Dictionary in LIST:
		var id := StringName(row[&"id"])
		cfg.set_value("input", String(id), encode_action(id))
	cfg.save(UserFiles.file("settings.cfg"))


## Код для settings.cfg: число клавиши, mouse_left, mouse_right, mouse_middle, пусто, mouse_wheel.
static func encode_action(action: StringName) -> String:
	var row := _row(action)
	if not row.is_empty() and bool(row.get(&"wheel", false)):
		return "mouse_wheel"
	var event := primary(action)
	if event == null:
		return ""
	return encode(event)


## Код одного события.
static func encode(event: InputEvent) -> String:
	if event is InputEventKey:
		return str(int((event as InputEventKey).physical_keycode))
	if event is InputEventMouseButton:
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_LEFT:
			return "mouse_left"
		if button == MOUSE_BUTTON_RIGHT:
			return "mouse_right"
		if button == MOUSE_BUTTON_MIDDLE:
			return "mouse_middle"
		if button == MOUSE_BUTTON_WHEEL_UP or button == MOUSE_BUTTON_WHEEL_DOWN:
			return "mouse_wheel"
	return ""


## Событие из строки файла. Неизвестное — пусто.
static func decode(raw: String) -> InputEvent:
	var text := raw.strip_edges()
	if text == "" or text == "mouse_wheel":
		return null
	if text == "mouse_left":
		return _mouse(MOUSE_BUTTON_LEFT)
	if text == "mouse_right":
		return _mouse(MOUSE_BUTTON_RIGHT)
	if text == "mouse_middle":
		return _mouse(MOUSE_BUTTON_MIDDLE)
	if text.is_valid_int():
		var code := int(text)
		if code <= 0:
			return null
		if (
			code == int(MOUSE_BUTTON_LEFT) or code == int(MOUSE_BUTTON_RIGHT)
			or code == int(MOUSE_BUTTON_MIDDLE)
		):
			return _mouse(code as MouseButton)
		return _key(code as Key)
	return null


## Первое видимое событие действия.
static func primary(action: StringName) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	var extras: Array = EXTRA.get(action, [])
	for event: InputEvent in InputMap.action_get_events(action):
		if _is_hidden_extra(event, extras):
			continue
		if _is_wheel_extra_key(action, event):
			continue
		if bool(_row(action).get(&"wheel", false)) and event is InputEventMouseButton:
			var mouse := event as InputEventMouseButton
			if (
				mouse.button_index == MOUSE_BUTTON_WHEEL_UP
				or mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN
			):
				return event
		return event
	return null


## Действие из списка, у которого уже стоит это событие.
static func owner_of(event: InputEvent, skip: StringName = &"") -> StringName:
	if event == null:
		return &""
	for row: Dictionary in LIST:
		var id := StringName(row[&"id"])
		if id == skip:
			continue
		if not InputMap.has_action(id):
			continue
		for bound: InputEvent in InputMap.action_get_events(id):
			if same(bound, event):
				return id
	return &""


## Ставит одно событие. Если steal истинно, снимает его с другого действия списка.
static func assign(action: StringName, event: InputEvent, steal: bool) -> bool:
	var row := _row(action)
	if row.is_empty() or not bool(row[&"remap"]):
		return false
	if event == null:
		_set_primary(action, null)
		save_file()
		return true
	if blocked(event):
		return false
	var other := owner_of(event, action)
	if other != &"" and not steal:
		return false
	_set_primary(action, event)
	if other != &"":
		_strip_match(other, event)
	save_file()
	return true


## События нельзя назначить: клавиша паузы и колесо.
static func blocked(event: InputEvent) -> bool:
	if event is InputEventKey:
		return (event as InputEventKey).physical_keycode == KEY_ESCAPE
	if event is InputEventMouseButton:
		var button := (event as InputEventMouseButton).button_index
		return button == MOUSE_BUTTON_WHEEL_UP or button == MOUSE_BUTTON_WHEEL_DOWN
	return true


## Одно и то же нажатие.
static func same(a: InputEvent, b: InputEvent) -> bool:
	if a == null or b == null:
		return false
	if a is InputEventKey and b is InputEventKey:
		return (a as InputEventKey).physical_keycode == (b as InputEventKey).physical_keycode
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (
			b as InputEventMouseButton
		).button_index
	return false


## Строка таблицы.
static func _row(action: StringName) -> Dictionary:
	for row: Dictionary in LIST:
		if StringName(row[&"id"]) == action:
			return row
	return { }


## Дефолт одной строки.
static func _apply_row(row: Dictionary) -> void:
	var id := StringName(row[&"id"])
	_ensure(id)
	if bool(row.get(&"wheel", false)):
		_bind_wheel()
		return
	if int(row[&"mouse"]) != 0:
		_set_primary(id, _mouse(int(row[&"mouse"]) as MouseButton))
		return
	_set_primary(id, _key(int(row[&"key"]) as Key))


## Снимает событие с действия, доп. клавиши оставляет если свободны.
static func _strip_match(action: StringName, event: InputEvent) -> void:
	var kept: Array[InputEvent] = []
	for bound: InputEvent in InputMap.action_get_events(action):
		if not same(bound, event):
			kept.append(bound)
	InputMap.action_erase_events(action)
	for bound: InputEvent in kept:
		InputMap.action_add_event(action, bound)
	_restore_extras(action)


## Меняет видимое событие, прячет доп. клавиши зума и X колеса.
static func _set_primary(action: StringName, event: InputEvent) -> void:
	_ensure(action)
	InputMap.action_erase_events(action)
	if event != null:
		InputMap.action_add_event(action, event)
	_restore_extras(action)


## Клавиши цифровой клавиатуры у зума и клавиша X у колеса, если клавиша свободна.
static func _restore_extras(action: StringName) -> void:
	if bool(_row(action).get(&"wheel", false)):
		for button: MouseButton in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var wheel := _mouse(button)
			var taken := owner_of(wheel, action)
			if taken == &"":
				InputMap.action_add_event(action, wheel)
		var x := _key(KEY_X)
		if owner_of(x, action) == &"":
			InputMap.action_add_event(action, x)
		return
	var extras: Array = EXTRA.get(action, [])
	for code: Key in extras:
		var extra := _key(code)
		if owner_of(extra, action) != &"":
			continue
		InputMap.action_add_event(action, extra)


## Событие — скрытая дополнительная клавиша, её не показывают как основную.
static func _is_hidden_extra(event: InputEvent, extras: Array) -> bool:
	if not event is InputEventKey:
		return false
	var code := (event as InputEventKey).physical_keycode
	return extras.has(code)


## Клавиша X у действия колеса: скрытая, не основная.
static func _is_wheel_extra_key(action: StringName, event: InputEvent) -> bool:
	if not bool(_row(action).get(&"wheel", false)):
		return false
	return event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_X


## Добавляет действие в InputMap, если его ещё нет.
static func _ensure(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


## Вешает клавишу на действие, если действия ещё нет.
static func _bind_key(action: StringName, key: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	InputMap.action_add_event(action, _key(key))


## Колесо и X меняют вид патрона.
static func _bind_wheel() -> void:
	_ensure(&"wheel_ammo")
	InputMap.action_erase_events(&"wheel_ammo")
	for button: MouseButton in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		InputMap.action_add_event(&"wheel_ammo", _mouse(button))
	if owner_of(_key(KEY_X), &"wheel_ammo") == &"":
		InputMap.action_add_event(&"wheel_ammo", _key(KEY_X))


## Собирает событие клавиши для InputMap.
static func _key(key: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	return event


## Собирает событие кнопки мыши для InputMap.
static func _mouse(button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	return event
