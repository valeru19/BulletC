## Переназначение клавиш: таблица, захват, конфликт, сброс, запись.
## Проверка, в игру не входит. Читает binds.gd, text_ru.gd, nav.gd.
## Док: docs/IMPLEMENTED.md › Навигация; docs/CODE_GUIDE.md
extends SceneTree

## Подключает binds.gd.
const Binds := preload("res://scripts/runtime/binds.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")
## Подключает user_files.gd.
const UserFiles := preload("res://scripts/runtime/user_files.gd")
## Подключает nav.gd.
const Nav := preload("res://scripts/ui/nav.gd")

## Собранная сцена.
var _scene: Node
## Шаг прогона.
var _phase := 0
## Число ошибок.
var _bad := 0
## Пауза.
var _wait := 0


## Ждёт оболочку и один раз гоняет переназначение клавиш.
func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 200:
		push_error("input_check не закончился")
		quit(1)
		return true
	if _scene == null:
		var packed: PackedScene = load("res://scenes/main.tscn")
		_scene = packed.instantiate()
		root.add_child(_scene)
		current_scene = _scene
		return false
	var shell := get_first_node_in_group(&"shell")
	var flow := get_first_node_in_group(&"flow")
	if shell == null or flow == null:
		return false
	if _phase == 0:
		flow.set(&"pending_seed", 4)
		flow.call(&"boot")
		_phase = 1
		return false
	if _phase == 1:
		_phase = 2
		return false
	if _phase == 2:
		_run(shell, flow)
		print("INPUT bad=%d" % _bad)
		if _bad > 0:
			push_error("переназначение клавиш разошлось с таблицей")
			quit(1)
			return true
		print("INPUT_EXIT 0")
		quit(0)
		return true
	return false


## Открывает вкладку клавиш и зовёт случаи захвата, конфликта, сброса.
func _run(shell: Node, flow: Node) -> void:
	flow.set(&"state", Nav.MENU)
	shell.set(&"settings_tab", 3)
	shell.call(&"open_page", &"settings")
	_ui_rows(shell)
	_defaults()
	_capture(shell)
	_esc_cancel(shell)
	_conflict_yes(shell)
	_conflict_no(shell)
	_reset(shell)
	_save_load()
	_missing_unknown()
	_fixed_rows(shell)
	_charge_and_hints()


## На вкладке есть ряд на каждое действие списка и подпись силы тряски.
func _ui_rows(shell: Node) -> void:
	var seen: Dictionary = { }
	for node: Node in _walk(shell):
		if node.has_meta(&"bind_id"):
			seen[StringName(node.get_meta(&"bind_id"))] = true
	if seen.size() != Binds.LIST.size():
		_fail("в UI %d действий, нужно %d" % [seen.size(), Binds.LIST.size()])
	for row: Dictionary in Binds.LIST:
		var id := StringName(row[&"id"])
		if not seen.has(id):
			_fail("нет строки %s" % Text.bind_title(id))
		if not _has_label(shell, Text.bind_title(id)):
			_fail("нет названия %s" % Text.bind_title(id))
	if not _has_label(shell, "Сила тряски"):
		_fail("нет силы тряски")


## Стартовые клавиши совпадают с таблицей, огонь на левой кнопке, перемах на клавише Shift вне таблицы.
func _defaults() -> void:
	var want: Dictionary = {
		&"move_forward": KEY_W,
		&"move_back": KEY_S,
		&"move_left": KEY_A,
		&"move_right": KEY_D,
		&"reload": KEY_R,
		&"melee": KEY_V,
		&"throw": KEY_G,
		&"slot_1": KEY_1,
		&"slot_2": KEY_2,
		&"slot_3": KEY_3,
		&"slot_4": KEY_4,
		&"switch_weapon": KEY_F,
		&"fire_mode": KEY_B,
		&"dodge": KEY_SPACE,
		&"interact": KEY_E,
		&"map": KEY_M,
		&"pause": KEY_ESCAPE,
		&"hints": KEY_H,
		&"flashlight": KEY_T,
		&"flashlight_charge": KEY_C,
		&"zoom_in": KEY_EQUAL,
		&"zoom_out": KEY_MINUS,
	}
	for action: StringName in want:
		if not _has_key(action, int(want[action])):
			_fail("дефолт %s" % action)
	if not _has_mouse(&"fire", MOUSE_BUTTON_LEFT):
		_fail("дефолт огня не ЛКМ")
	if not _has_wheel():
		_fail("нет колеса патрона")
	if _has_key(&"flashlight_charge", int(KEY_CAPSLOCK)):
		_fail("зарядка на Caps Lock")
	if not InputMap.has_action(&"vault"):
		_fail("нет vault")
	if not _has_key(&"vault", int(KEY_SHIFT)):
		_fail("vault не Shift")
	for row: Dictionary in Binds.LIST:
		if StringName(row[&"id"]) == &"vault":
			_fail("vault в таблице I")


## Захват новой клавиши пишет её в действие.
func _capture(shell: Node) -> void:
	var panel := _panel(shell)
	if panel == null:
		_fail("нет экрана настроек")
		return
	panel.call(&"begin_bind", &"reload")
	if Text.bind_key_label(&"reload") != "R":
		_fail("захват сразу сменил клавишу")
	var key := _key(KEY_P)
	panel.call(&"feed_bind", key)
	if not _has_key(&"reload", int(KEY_P)):
		_fail("захват не назначил P")
	Binds.reset_listed()
	Binds.save_file()
	shell.call(&"open_page", &"settings")


## клавиша выхода во время захвата не назначает паузу на удар.
func _esc_cancel(shell: Node) -> void:
	var panel := _panel(shell)
	if panel == null:
		return
	panel.call(&"begin_bind", &"melee")
	panel.call(&"feed_bind", _key(KEY_ESCAPE))
	if not _has_key(&"melee", int(KEY_V)):
		_fail("Esc назначил паузу на удар")
	shell.call(&"open_page", &"settings")


## Согласие на конфликт снимает клавишу со старого действия.
func _conflict_yes(shell: Node) -> void:
	var panel := _panel(shell)
	if panel == null:
		return
	panel.call(&"begin_bind", &"melee")
	panel.call(&"feed_bind", _key(KEY_R))
	if _find_meta(shell, &"bind_conflict") == null:
		_fail("нет окна конфликта")
	var line := ""
	var node := _find_meta(shell, &"bind_conflict_text")
	if node is Label:
		line = (node as Label).text
	if not line.contains("Перезарядка") or not line.contains("Заменить?"):
		_fail("текст конфликта")
	if line.split(" ", false).size() > 12:
		_fail("конфликт длиннее 12 слов")
	panel.call(&"confirm_steal")
	shell.call(&"open_page", &"settings")
	if not _has_key(&"melee", int(KEY_R)):
		_fail("Да не отдало R удару")
	if Text.bind_key_label(&"reload") != "Не назначено":
		_fail("Да не сняло перезарядку")
	Binds.reset_listed()
	Binds.save_file()
	shell.call(&"open_page", &"settings")


## Отказ оставляет обе клавиши как были.
func _conflict_no(shell: Node) -> void:
	var panel := _panel(shell)
	if panel == null:
		return
	panel.call(&"begin_bind", &"dodge")
	panel.call(&"feed_bind", _key(KEY_R))
	panel.call(&"deny_steal")
	shell.call(&"open_page", &"settings")
	if not _has_key(&"reload", int(KEY_R)):
		_fail("Нет сняло перезарядку")
	if not _has_key(&"dodge", int(KEY_SPACE)):
		_fail("Нет сменило уклонение")


## Сброс раздела возвращает клавиши и силу тряски.
func _reset(shell: Node) -> void:
	Binds.assign(&"reload", _key(KEY_P), true)
	var data: Dictionary = shell.get(&"settings")
	data["shake"] = 0.2
	shell.set(&"settings_tab", 3)
	shell.call(&"reset_settings_tab")
	if absf(float(data.get("shake", 0.0)) - 1.0) > 0.001:
		_fail("сброс не вернул тряску")
	if not _has_key(&"reload", int(KEY_R)):
		_fail("сброс не вернул клавиши")
	if not _has_key(&"flashlight_charge", int(KEY_C)):
		_fail("сброс зарядки не C")


## Запись и чтение settings.cfg возвращают назначенные клавиши.
func _save_load() -> void:
	Binds.assign(&"reload", _key(KEY_P), true)
	Binds.assign(&"fire", _mouse(MOUSE_BUTTON_RIGHT), true)
	Binds.save_file()
	var cfg := ConfigFile.new()
	if cfg.load(UserFiles.file("settings.cfg")) != OK:
		_fail("нет settings.cfg")
		return
	if not cfg.has_section("input"):
		_fail("нет секции [input]")
		return
	if str(cfg.get_value("input", "reload", "")) != str(int(KEY_P)):
		_fail("reload не записан")
	if str(cfg.get_value("input", "fire", "")) != "mouse_right":
		_fail("fire не mouse_right")
	Binds.reset_listed()
	if _has_key(&"reload", int(KEY_P)):
		_fail("сброс в памяти не снял P")
	Binds.apply_file()
	if not _has_key(&"reload", int(KEY_P)):
		_fail("загрузка не вернула P")
	if not _has_mouse(&"fire", MOUSE_BUTTON_RIGHT):
		_fail("загрузка не вернула ПКМ")
	Binds.reset_listed()
	Binds.save_file()


## Нет файла или чужое действие не ломает таблицу.
func _missing_unknown() -> void:
	Binds.reset_listed()
	var cfg := ConfigFile.new()
	cfg.load(UserFiles.file("settings.cfg"))
	cfg.set_value("input", "fire", "mouse_middle")
	cfg.set_value("input", "not_a_bind", "99")
	if cfg.has_section_key("input", "reload"):
		cfg.erase_section_key("input", "reload")
	cfg.save(UserFiles.file("settings.cfg"))
	Binds.apply_file()
	if not _has_mouse(&"fire", MOUSE_BUTTON_MIDDLE):
		_fail("частичная загрузка огня")
	if not _has_key(&"reload", int(KEY_R)):
		_fail("нет ключа не дал дефолт")
	if InputMap.has_action(&"not_a_bind"):
		_fail("чужой ключ создал действие")
	Binds.reset_listed()
	Binds.save_file()


## Колесо патрона и клавиша выхода на вкладке нельзя переназначить.
func _fixed_rows(shell: Node) -> void:
	var panel := _panel(shell)
	if panel == null:
		return
	var wheel: Button = null
	var pause: Button = null
	for node: Node in _walk(shell):
		if node is Button and node.has_meta(&"bind_id"):
			var id := StringName(node.get_meta(&"bind_id"))
			if id == &"wheel_ammo":
				wheel = node as Button
			if id == &"pause":
				pause = node as Button
	if wheel == null or not wheel.disabled:
		_fail("колесо переназначается")
	if pause == null or not pause.disabled:
		_fail("Esc переназначается")
	panel.call(&"begin_bind", &"wheel_ammo")
	panel.call(&"feed_bind", _key(KEY_Q))
	if _has_key(&"wheel_ammo", int(KEY_Q)):
		_fail("тип патрона принял Q")
	if not _has_wheel():
		_fail("колесо снято")
	panel.call(&"begin_bind", &"pause")
	panel.call(&"feed_bind", _key(KEY_P))
	if _has_key(&"pause", int(KEY_P)):
		_fail("пауза приняла P")
	if not _has_key(&"pause", int(KEY_ESCAPE)):
		_fail("пауза не Esc")


## Подписи зарядки C и подсказок H на месте.
func _charge_and_hints() -> void:
	if Text.key_name(&"flashlight_charge") != "C":
		_fail("подпись зарядки не C")
	if Text.key_name(&"hints") != "H":
		_fail("подпись подсказок не H")
	if _has_key(&"flashlight_charge", int(KEY_CAPSLOCK)):
		_fail("Caps Lock остался на зарядке")


## Экран настроек с захватом клавиши.
func _panel(shell: Node) -> Node:
	for node: Node in _walk(shell):
		if node.has_method(&"begin_bind") and node.has_method(&"feed_bind"):
			return node
	return null


## В поддереве есть подпись с этим текстом.
func _has_label(root: Node, text: String) -> bool:
	for node: Node in _walk(root):
		if node is Label and (node as Label).text == text:
			return true
		if node is Button and (node as Button).text == text:
			return true
	return false


## Первый узел с метой key.
func _find_meta(root: Node, key: StringName) -> Node:
	for node: Node in _walk(root):
		if node.has_meta(key):
			return node
	return null


## У действия основная клавиша с этим кодом.
func _has_key(action: StringName, code: int) -> bool:
	var event := Binds.primary(action)
	if event is InputEventKey:
		return int((event as InputEventKey).physical_keycode) == code
	return false


## У действия основная кнопка мыши.
func _has_mouse(action: StringName, button: MouseButton) -> bool:
	var event := Binds.primary(action)
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).button_index == button
	return false


## Колесо крутит действие wheel_ammo.
func _has_wheel() -> bool:
	if not InputMap.has_action(&"wheel_ammo"):
		return false
	var up := false
	var down := false
	for event: InputEvent in InputMap.action_get_events(&"wheel_ammo"):
		if event is InputEventMouseButton:
			var mouse := event as InputEventMouseButton
			if mouse.button_index == MOUSE_BUTTON_WHEEL_UP:
				up = true
			if mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				down = true
	return up and down


## Событие клавиши с физическим кодом.
func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	return event


## Событие кнопки мыши.
func _mouse(button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	return event


## Узел и все потомки.
func _walk(node: Node) -> Array[Node]:
	var out: Array[Node] = [node]
	for child in node.get_children():
		out.append_array(_walk(child))
	return out


## Пишет ошибку проверки и увеличивает счётчик сбоев.
func _fail(msg: String) -> void:
	_bad += 1
	push_error(msg)
