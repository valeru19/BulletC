## Меню в четырёх окнах: безопасная зона, фокус, обрезка, пустые панели, клавиша выхода из nav.gd.
## Проверка, в игру не входит. Читает nav.gd и config.gd.
## Док: docs/IMPLEMENTED.md › Навигация; docs/CODE_GUIDE.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает nav.gd.
const Nav := preload("res://scripts/ui/nav.gd")

## Собранная сцена.
var _scene: Node
## Шаг прогона.
var _phase := 0
## Номер шага.
var _size_i := 0
## Номер шага.
var _page_i := 0
## Число ошибок.
var _bad := 0
## Пауза.
var _wait := 0
## Служебное поле стенда проверки.
var _sizes: Array[Vector2] = [
	Vector2(1024, 600),
	Vector2(1280, 720),
	Vector2(1920, 1080),
	Vector2(1920, 1200),
	Vector2(2560, 1080),
]


## Открывает страницы меню в тестовых окнах и жмёт клавиша выхода.
func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 500:
		push_error("навигация не закончилась")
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
		return _open(shell)
	if _phase == 3:
		_measure(shell, _sizes[_size_i], String(Nav.PAGES[_page_i]))
		_page_i += 1
		_phase = 2
		return false
	if _phase == 4:
		return _esc(shell, flow)
	print("NAV bad=%d" % _bad)
	if _bad > 0:
		push_error("навигация меню не сошлась")
		quit(1)
		return true
	print("NAV_EXIT 0")
	quit(0)
	return true


## Ставит следующее окно и страницу.
func _open(shell: Node) -> bool:
	if _size_i >= _sizes.size():
		_phase = 4
		return false
	if _page_i >= Nav.PAGES.size():
		_size_i += 1
		_page_i = 0
		return false
	shell.call(&"layout_view", _sizes[_size_i])
	shell.call(&"open_page", Nav.PAGES[_page_i])
	_phase = 3
	return false


## Сверяет безопасную рамку и пустые панели страницы.
func _measure(shell: Node, view: Vector2, page: String) -> void:
	var pad := maxf(Config.UI_SAFE_MIN, view.y * Config.UI_SAFE_MARGIN)
	var safe := Rect2(pad, pad, view.x - pad * 2.0, view.y - pad * 2.0)
	var origin := _root_of(shell).get_global_rect().position
	var focus := shell.get_viewport().gui_get_focus_owner()
	if focus == null:
		_bad += 1
		push_error("%s %s нет фокуса" % [_size_text(view), page])
	_walk(shell, origin, safe, view, page)


## Обходит видимые элементы: обрезка, фокус, выход за рамку.
func _walk(node: Node, origin: Vector2, safe: Rect2, view: Vector2, page: String) -> void:
	for child in node.get_children():
		if child is Control and (child as Control).visible:
			var control := child as Control
			if control.has_meta(&"nav_panel"):
				var content := control.get_combined_minimum_size().y
				if content > 8.0 and control.size.y > content * 1.15 + 8.0:
					_bad += 1
					push_error("%s %s панель выше содержимого" % [_size_text(view), page])
			var scrolled := _under_scroll(control)
			if control.has_meta(&"nav_item") and not scrolled:
				var rect := control.get_global_rect()
				rect.position -= origin
				if rect.size.x > 1.0 and rect.size.y > 1.0 and not safe.encloses(rect.grow(-1.0)):
					_bad += 1
					push_error("%s %s за краем «%s»" % [_size_text(view), page, _name_of(control)])
			if control is Label and control.visible:
				var label := control as Label
				if (
					label.autowrap_mode == TextServer.AUTOWRAP_OFF
					and label.get_minimum_size().x > label.size.x + 2.0
				):
					_bad += 1
					push_error("%s %s обрезано по ширине" % [_size_text(view), page])
				if label.get_minimum_size().y > label.size.y + 2.0:
					_bad += 1
					push_error("%s %s обрезано по высоте" % [_size_text(view), page])
			_walk(control, origin, safe, view, page)


## клавиша выхода с досье возвращает меню через nav.gd.
func _esc(shell: Node, flow: Node) -> bool:
	flow.set(&"state", Nav.MENU)
	shell.set(&"page", &"codex")
	var target := String(shell.call(&"apply_esc"))
	if target != "menu":
		_bad += 1
		push_error("Esc кодекса не вернул меню")
	shell.set(&"page", &"new_run")
	if String(shell.call(&"apply_esc")) != "menu":
		_bad += 1
		push_error("Esc нового забега не вернул меню")
	shell.set(&"page", &"settings")
	if String(shell.call(&"apply_esc")) != "menu":
		_bad += 1
		push_error("Esc настроек меню не вернул меню")
	flow.set(&"state", Nav.MAP)
	shell.set(&"page", &"map")
	if String(shell.call(&"apply_esc")) != "pause":
		_bad += 1
		push_error("Esc карты не открыл паузу")
	flow.set(&"state", Nav.PAUSED)
	shell.set(&"page", &"confirm")
	if String(shell.call(&"apply_esc")) != "pause":
		_bad += 1
		push_error("Esc сдачи не вернул паузу")
	shell.set(&"page", &"settings")
	if String(shell.call(&"apply_esc")) != "pause":
		_bad += 1
		push_error("Esc настроек паузы не вернул паузу")
	paused = false
	_phase = 5
	return false


## Узел лежит внутри прокрутки nav_scroll.
func _under_scroll(node: Node) -> bool:
	var parent := node.get_parent()
	while parent != null:
		if parent.has_meta(&"nav_scroll"):
			return true
		parent = parent.get_parent()
	return false


## Корневой Control оболочки.
func _root_of(shell: Node) -> Control:
	for child in shell.get_children():
		if child is Control:
			return child as Control
	return shell as Control


## Короткий текст подписи или кнопки.
func _name_of(control: Control) -> String:
	if control is Label:
		return (control as Label).text.substr(0, 24)
	if control is Button:
		return (control as Button).text.substr(0, 24)
	return control.name


## Строка ширины и высоты окна.
func _size_text(view: Vector2) -> String:
	return "%dx%d" % [int(view.x), int(view.y)]
