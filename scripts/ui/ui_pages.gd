## Экранные переходы оболочки: открыть, перерисовать, скрипт страницы, фокус.
## Команды операции остаются в shell.gd. Вызывает владелец. Ссылка на оболочку — s.
## nav.gd — таблица Esc/крошек, не владелец перерисовки сцены.
## Док: docs/IMPLEMENTED.md › Навигация
extends RefCounted

const Nav := preload("res://scripts/ui/nav.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const MenuScreen := preload("res://scripts/ui/screens/menu.gd")
const NewRunScreen := preload("res://scripts/ui/screens/new_run.gd")
const MapScreen := preload("res://scripts/ui/screens/map.gd")
const PauseScreen := preload("res://scripts/ui/screens/pause.gd")
const SettingsScreen := preload("res://scripts/ui/screens/settings.gd")
const CodexScreen := preload("res://scripts/ui/screens/codex.gd")
const RecordsScreen := preload("res://scripts/ui/screens/records.gd")
const EndScreen := preload("res://scripts/ui/screens/run_end.gd")


## Открывает страницу и ставит фокус.
func open_page(s: Node, next: StringName) -> void:
	s.page = next
	s._force = next
	rebuild(s)


## Перерисовывает текущую страницу. Не вызывать из сигнала кнопки напрямую.
func refresh(s: Node) -> void:
	if s._queued:
		return
	s._queued = true
	s.call_deferred(&"_apply_refresh")


## Переход на страницу.
func go(s: Node, next: StringName) -> void:
	s._click()
	s.page = next
	s._force = &""
	refresh(s)


## Два шага новой операции.
func open_new_run(s: Node) -> void:
	s._click()
	var flow: Node = s.get_tree().get_first_node_in_group(&"flow")
	s.page = &"new_run"
	s.step = 0
	s._force = &""
	if flow != null and int(flow.get(&"state")) == Nav.END:
		s._copy_rules(flow)
		flow.call(&"change", flow.State.MAIN_MENU)
		return
	refresh(s)


## Отложенная перерисовка: кнопка уже не внутри своего сигнала.
func apply_refresh(s: Node) -> void:
	s._queued = false
	if not s.is_inside_tree():
		return
	if s._force != &"":
		rebuild(s)
		return
	var flow: Node = s.get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	var state: int = int(flow.get(&"state"))
	if state == Nav.ROOM or state == Nav.CLEARED:
		s.page = &"menu"
		hide_shell(s)
		return
	if state == Nav.END:
		s.page = &"end"
	elif state == Nav.PAUSED:
		if s.page != &"settings" and s.page != &"confirm":
			s.page = &"pause"
	elif state == Nav.MAP:
		var board: Node = s.get_tree().get_first_node_in_group(&"loadout")
		var chosen: bool = board != null and bool(board.get(&"kit_chosen"))
		if s.pending_kit >= 0:
			var index: int = s.pending_kit
			s.pending_kit = -1
			s._pick_kit(index)
			return
		s.page = &"map"
	elif state == Nav.MENU:
		var allowed: Array[StringName] = [&"menu", &"new_run", &"settings", &"codex", &"records"]
		if not allowed.has(s.page):
			s.page = &"menu"
	rebuild(s)


## Собирает текущий экран заново.
func rebuild(s: Node) -> void:
	if s._stage == null:
		return
	UiTheme.bind(s._view.y, s.user_scale())
	show_shell(s)
	s._place()
	s._crumb.text = Nav.crumbs(s.page, s.step)
	s._hints.text = Nav.hints(s.page)
	for child: Node in s._stage.get_children():
		s._stage.remove_child(child)
		child.free()
	var script: GDScript = script_for(s.page)
	var screen := Control.new()
	screen.set_script(script)
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	s._stage.add_child(screen)
	screen.call(&"open", s)
	UiTheme.chain(s._stage)
	play_fade(s)
	s.call_deferred(&"_focus")


## Скрипт страницы по имени.
func script_for(id: StringName) -> GDScript:
	if id == &"new_run":
		return NewRunScreen
	if id == &"settings":
		return SettingsScreen
	if id == &"codex":
		return CodexScreen
	if id == &"records":
		return RecordsScreen
	if id == &"map" or id == &"kit":
		return MapScreen
	if id == &"pause" or id == &"confirm":
		return PauseScreen
	if id == &"end":
		return EndScreen
	return MenuScreen


## Ставит фокус на нужную кнопку.
func focus_now(s: Node) -> void:
	if not s.is_inside_tree():
		return
	var want: StringName = Nav.focus_id(s.page)
	var found: Control = find_focus(s._stage, want)
	if found == null:
		found = first_button(s._stage)
	if found != null:
		found.grab_focus()


## Ищет кнопку с этим именем.
func find_focus(node: Node, want: StringName) -> Control:
	for child: Node in node.get_children():
		if (
			child is Control and child.has_meta(&"nav_focus")
			and StringName(child.get_meta(&"nav_focus")) == want
		):
			return child as Control
		var nested: Control = find_focus(child, want)
		if nested != null:
			return nested
	return null


## Первая кнопка на странице.
func first_button(node: Node) -> Control:
	for child: Node in node.get_children():
		if child is Button and (child as Button).visible and not (child as Button).disabled:
			return child as Control
		var nested: Control = first_button(child)
		if nested != null:
			return nested
	return null


## Показывает оболочку.
func show_shell(s: Node) -> void:
	s._root.mouse_filter = Control.MOUSE_FILTER_STOP
	s._dim.visible = true
	s._backdrop.visible = true
	s._stage.visible = true
	s._crumb_box.visible = true
	s._hint_box.visible = true


## Прячет оболочку в бою.
func hide_shell(s: Node) -> void:
	s._root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s._dim.visible = false
	s._backdrop.visible = false
	s._stage.visible = false
	s._crumb_box.visible = false
	s._hint_box.visible = false
	if s.is_inside_tree():
		s.get_viewport().gui_release_focus()


## Короткое затемнение при смене страницы.
func play_fade(s: Node) -> void:
	s._stage.modulate.a = 0.0
	if s._fade != null:
		s._fade.kill()
	s._fade = s.create_tween()
	s._fade.tween_property(s._stage, "modulate:a", 1.0, 0.15)
