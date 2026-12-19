## Клавиши операции. Повторный запуск не добавляет действие, которое уже есть.
## Док: docs/IMPLEMENTED.md › Навигация
## Связан с: player.gd и shell.gd (клавиши меню).
extends RefCounted

## Объявляет действия операции один раз. Повторный вызов не добавляет клавишу второй раз.
static func register() -> void:
	_bind_key(&"move_forward", KEY_W)
	_bind_key(&"move_back", KEY_S)
	_bind_key(&"move_left", KEY_A)
	_bind_key(&"move_right", KEY_D)
	_bind_key(&"reload", KEY_R)
	_bind_key(&"switch_weapon", KEY_F)
	_bind_key(&"fire_mode", KEY_B)
	_bind_key(&"slot_1", KEY_1)
	_bind_key(&"slot_2", KEY_2)
	_bind_key(&"slot_3", KEY_3)
	_bind_key(&"slot_4", KEY_4)
	_bind_key(&"select_light", KEY_1)
	_bind_key(&"select_main", KEY_2)
	_bind_key(&"select_heavy", KEY_3)
	_bind_key(&"pause", KEY_ESCAPE)
	_bind_key(&"interact", KEY_E)
	_bind_key(&"map", KEY_M)
	_bind_key(&"magnet", KEY_Q)
	_bind_key(&"melee", KEY_V)
	_bind_key(&"throw", KEY_G)
	_bind_key(&"dodge", KEY_SPACE)
	_bind_key(&"hints", KEY_H)
	_bind_key(&"flashlight", KEY_T)
	_bind_key(&"flashlight_charge", KEY_CAPSLOCK)
	_bind_mouse(&"fire", MOUSE_BUTTON_LEFT)
	_bind_wheel()
	_bind_keys(&"zoom_in", [KEY_EQUAL, KEY_KP_ADD])
	_bind_keys(&"zoom_out", [KEY_MINUS, KEY_KP_SUBTRACT])

## Вешает клавишу на действие, если действия ещё нет.
static func _bind_key(action: StringName, key: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)

## Вешает кнопку мыши на действие, если действия ещё нет.
static func _bind_mouse(action: StringName, button: MouseButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	InputMap.action_add_event(action, event)

## Колесо и X меняют вид патрона. X добавляется к колесу, если его ещё нет.
static func _bind_wheel() -> void:
	if not InputMap.has_action(&"wheel_ammo"):
		InputMap.add_action(&"wheel_ammo")
		for button: MouseButton in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var event := InputEventMouseButton.new()
			event.button_index = button
			event.pressed = true
			InputMap.action_add_event(&"wheel_ammo", event)
	for event: InputEvent in InputMap.action_get_events(&"wheel_ammo"):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_X:
			return
	var key := InputEventKey.new()
	key.physical_keycode = KEY_X
	InputMap.action_add_event(&"wheel_ammo", key)


## Вешает клавиши на действие, не дублируя уже стоящие.
static func _bind_keys(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for code: Key in keys:
		var found := false
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey and (event as InputEventKey).physical_keycode == code:
				found = true
				break
		if found:
			continue
		var key := InputEventKey.new()
		key.physical_keycode = code
		InputMap.action_add_event(action, key)
