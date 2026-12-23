## Оболочка меню. Рисует экран и помнит Esc. Бой и flow не меняет.
## Экраны лежат в scripts/ui/screens. Тексты — text_ru.gd.
## Док: docs/IMPLEMENTED.md › Навигация; docs/CODE_GUIDE.md
extends CanvasLayer

## Тонкий маршрутизатор меню. Экраны лежат в scripts/ui/screens.
## Esc: из паузы продолжить, с подтверждения назад, в меню на главный список.

const Config := preload("res://scripts/data/config.gd")
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
const Nav := preload("res://scripts/ui/nav.gd")
const Relics := preload("res://scripts/data/relics.gd")
const Modes := preload("res://scripts/data/modes.gd")
const Text := preload("res://scripts/data/text_ru.gd")
const UserFiles := preload("res://scripts/runtime/user_files.gd")
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
const Binds := preload("res://scripts/boot/binds.gd")
const MenuScreen := preload("res://scripts/ui/screens/menu.gd")
const NewRunScreen := preload("res://scripts/ui/screens/new_run.gd")
const MapScreen := preload("res://scripts/ui/screens/map.gd")
const PauseScreen := preload("res://scripts/ui/screens/pause.gd")
const SettingsScreen := preload("res://scripts/ui/screens/settings.gd")
const CodexScreen := preload("res://scripts/ui/screens/codex.gd")
const RecordsScreen := preload("res://scripts/ui/screens/records.gd")
const EndScreen := preload("res://scripts/ui/screens/run_end.gd")

var page: StringName = &"menu"
var step: int = 0
var settings_tab: int = 0
var codex_tab: int = 0
var codex_page: int = 0
var settings: Dictionary = { }
var mode: StringName = &"operation"
var start_gun: StringName = &"revolver"
var difficulty: StringName = &"normal"
var seed_text: String = ""
var kit_index: int = 0

static var pending_kit: int = -1

var _root: Control
var _backdrop: Control
var _dim: ColorRect
var _crumb_box: Control
var _crumb: Label
var _stage: Control
var _hint_box: Control
var _hints: Label
var _fps: Control
var _fps_num: Label
var _fps_acc: float = 0.25
var _view := Vector2(1280, 720)
var _lock_view := false
var _queued := false
var _force: StringName = &""
var _fade: Tween
var last_copied: String = ""
var _copy_left: float = 0.0


## --- Жизненный цикл ---
## Оболочка меню: слой поверх боя, живёт на паузе, группа shell.
func _ready() -> void:
	add_to_group(&"shell")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = Config.UI_LAYER
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	add_child(_root)
	_backdrop = Backdrop.new()
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_backdrop)
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, UiTheme.DIM_A)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dim)
	_crumb_box = Control.new()
	_crumb_box.clip_contents = true
	_crumb_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.tag(_crumb_box)
	_root.add_child(_crumb_box)
	_crumb = UiTheme.label("", 16, UiTheme.MUTED)
	_crumb.autowrap_mode = TextServer.AUTOWRAP_OFF
	_crumb.clip_text = true
	_crumb.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crumb.remove_meta(&"nav_item")
	_crumb_box.add_child(_crumb)
	_stage = Control.new()
	_stage.clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stage)
	_hint_box = Control.new()
	_hint_box.clip_contents = true
	_hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.tag(_hint_box)
	_root.add_child(_hint_box)
	_hints = UiTheme.label("", 16, UiTheme.DIM)
	_hints.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hints.clip_text = true
	_hints.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hints.remove_meta(&"nav_item")
	_hint_box.add_child(_hints)
	_fps = _make_fps()
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		settings = flow.call(&"load_settings")
	if settings.is_empty():
		settings = {
			"fullscreen": true,
			"vsync": true,
			"fx": 1,
			"shake": 1.0,
			"fps": false,
			"master": 0.8,
			"sfx": 0.7,
			"ui": 0.6,
			"ui_scale": 1.0,
			"panel_alpha": 0.7,
			"hints": "auto",
		}
	settings["gore"] = int(settings.get("gore", 1))
	_read_extra()
	_push_settings()
	var view := get_viewport().get_visible_rect().size
	if view.x > 1.0:
		_view = view
	refresh()


## Подгоняет раскладку, если окно изменилось.
func _process(delta: float) -> void:
	_tick_copy(delta)
	_tick_fps(delta)
	if _lock_view:
		return
	var view := get_viewport().get_visible_rect().size
	if view.x > 1.0 and view != _view:
		_view = view
		_place()
		_rebuild()


## Esc разбирает apply_esc.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause") or event.is_echo():
		return
	apply_esc()
	get_viewport().set_input_as_handled()


## --- Раскладка ---
## Размер окна.
func view_size() -> Vector2:
	return _view


## Масштаб интерфейса из настроек.
func user_scale() -> float:
	return float(settings.get("ui_scale", 1.0))


## Пересчитывает поля и шрифт под окно.
func layout_view(view: Vector2) -> void:
	_lock_view = true
	_view = view
	_place()


## --- Страницы ---
## Открывает страницу и ставит фокус.
func open_page(next: StringName) -> void:
	page = next
	_force = next
	_rebuild()


## Перерисовывает текущую страницу. Не вызывать из сигнала кнопки напрямую.
func refresh() -> void:
	if _queued:
		return
	_queued = true
	call_deferred(&"_apply_refresh")


## Переход на страницу.
func go(next: StringName) -> void:
	_click()
	page = next
	_force = &""
	refresh()


## Два шага новой операции.
func open_new_run() -> void:
	_click()
	var flow := get_tree().get_first_node_in_group(&"flow")
	page = &"new_run"
	step = 0
	_force = &""
	if flow != null and int(flow.get(&"state")) == Nav.END:
		_copy_rules(flow)
		flow.call(&"change", flow.State.MAIN_MENU)
		return
	refresh()


## --- Команды операции ---
## Стартует операцию по выбранным правилам.
func launch() -> void:
	_click()
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	if kit_index >= 0 and kit_index < Relics.KITS.size():
		start_gun = StringName(Relics.KITS[kit_index].get("weapon", &""))
	flow.call(
		&"arm_rules",
		{
			"mode": String(Modes.migrate(mode)),
			"difficulty": String(difficulty),
			"start_gun": String(start_gun),
		},
	)
	pending_kit = kit_index
	var text := seed_text.strip_edges()
	if not Config.seed_text_ok(text):
		return
	var seed_n := 0
	if text != "" and text.is_valid_int():
		seed_n = int(text)
	flow.call(&"request_room", seed_n)


## Продолжает сохранённую операцию.
func continue_run() -> void:
	_click()
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		flow.call(&"continue_run")


## Выход из игры.
func quit_game() -> void:
	_click()
	get_tree().quit()


## Снимает паузу.
func resume_game() -> void:
	_click()
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		flow.call(&"resume")


## Сохраняет и выходит в меню.
func save_leave() -> void:
	_click()
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		flow.call(&"save_and_leave")


## Прерывает операцию и открывает итог.
func surrender() -> void:
	_click()
	UserFiles.erase("run.cfg")
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	flow.set(&"victory", false)
	flow.set(&"reason", _abort_reason(flow))
	flow.call(&"change", flow.State.RUN_END)


## Текст причины при прерывании из паузы.
func _abort_reason(flow: Node) -> String:
	var mode := Modes.migrate(StringName(String(flow.get(&"mode"))))
	var object_n := int(flow.get(&"floor_index")) + 1
	var room_n := 1
	if flow.get(&"node_id") != null:
		room_n = maxi(int(flow.get(&"node_id")), 0) + 1
	var wave_n := 0
	var siege := get_tree().get_first_node_in_group(&"siege")
	if siege != null:
		wave_n = int(siege.get(&"wave"))
	return Text.abort_reason(mode, object_n, room_n, wave_n)


## В главное меню.
func to_menu() -> void:
	_click()
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		flow.call(&"request_menu")


## Копирует код операции. На экран пишет «Скопировано» на 1,5 с.
func copy_seed() -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	var text := str(int(flow.get(&"seed_value")))
	last_copied = text
	_copy_left = 1.5
	if DisplayServer.get_name() != "headless":
		DisplayServer.clipboard_set(text)
	_set_copy_flash("Скопировано")


## Пока видно «Скопировано».
func copy_flash_on() -> bool:
	return _copy_left > 0.0


## Снимает подпись по запасу времени. Живёт на паузе дерева.
func _tick_copy(delta: float) -> void:
	if _copy_left <= 0.0:
		return
	_copy_left = maxf(0.0, _copy_left - delta)
	if _copy_left <= 0.0:
		_clear_copy_flash()


## Ставит подпись копирования без смены размера панели.
func _set_copy_flash(text: String) -> void:
	var label := _find_copy_flash(_stage)
	if label == null:
		return
	label.text = text
	if text == "":
		_copy_left = 0.0


## Стирает подпись копирования.
func _clear_copy_flash() -> void:
	_copy_left = 0.0
	var label := _find_copy_flash(_stage)
	if label != null:
		label.text = ""


## Ищет подпись копирования.
func _find_copy_flash(node: Node) -> Label:
	if node == null:
		return null
	for child in node.get_children():
		if child is Label and child.has_meta(&"copy_flash"):
			return child as Label
		var nested := _find_copy_flash(child)
		if nested != null:
			return nested
	return null


## --- Esc, пауза, настройки ---
## Из настроек: в паузу продолжает бой, из меню — на список.
func back_from_settings() -> void:
	_click()
	push_settings()
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null and int(flow.get(&"state")) == Nav.PAUSED:
		page = &"pause"
	else:
		page = &"menu"
	_force = &""
	refresh()


## Сброс вкладки настроек.
func reset_settings_tab() -> void:
	if settings_tab == 0:
		settings["fullscreen"] = true
		settings["vsync"] = true
		settings["fps"] = false
		settings["fx"] = Config.FX_QUALITY_DEFAULT
		settings["gore"] = 1
	elif settings_tab == 1:
		settings["master"] = 0.8
		settings["sfx"] = 0.7
		settings["ui"] = 0.6
	elif settings_tab == 2:
		settings["ui_scale"] = 1.0
		settings["panel_alpha"] = 0.7
		settings["hints"] = "auto"
	else:
		settings["shake"] = Config.SHAKE_SCALE_DEFAULT
		Binds.reset_listed()
		Binds.save_file()
	push_settings()
	refresh()


## Пишет видео и звук через flow, масштаб и жестокость — рядом.
func push_settings() -> void:
	_push_settings()


## Режим подсказок, который HUD просит запомнить.
func note_hints(mode_name: String) -> void:
	settings["hints"] = mode_name
	_write_extra()


## Esc: из паузы — бой, из сдачи — список паузы, из меню — главный список.
func apply_esc() -> StringName:
	_force = &""
	var flow := get_tree().get_first_node_in_group(&"flow")
	var state := Nav.MENU
	if flow != null:
		state = int(flow.get(&"state"))
	if page == &"new_run" and step > 0:
		step -= 1
		refresh()
		return &"new_run"
	var target := Nav.esc_target(page, state)
	if target == &"resume":
		if flow != null:
			flow.call(&"resume")
		return target
	if target == &"pause" and (state == Nav.ROOM or state == Nav.CLEARED or state == Nav.MAP):
		page = &"pause"
		if flow != null:
			flow.call(&"change", flow.State.PAUSED)
		return target
	if target == &"pause":
		page = &"pause"
		refresh()
		return target
	if target == &"menu":
		page = &"menu"
		step = 0
		refresh()
		return target
	return target


## Применяет выбранный старт после загрузки сцены.
func _pick_kit(index: int) -> void:
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"apply_kit", index)
	refresh()


## Отложенная перерисовка: кнопка уже не внутри своего сигнала.
func _apply_refresh() -> void:
	_queued = false
	if not is_inside_tree():
		return
	if _force != &"":
		_rebuild()
		return
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	var state := int(flow.get(&"state"))
	if state == Nav.ROOM or state == Nav.CLEARED:
		page = &"menu"
		_hide()
		return
	if state == Nav.END:
		page = &"end"
	elif state == Nav.PAUSED:
		if page != &"settings" and page != &"confirm":
			page = &"pause"
	elif state == Nav.MAP:
		var board := get_tree().get_first_node_in_group(&"loadout")
		var chosen := board != null and bool(board.get(&"kit_chosen"))
		if pending_kit >= 0:
			var index := pending_kit
			pending_kit = -1
			_pick_kit(index)
			return
		page = &"map"
	elif state == Nav.MENU:
		var allowed: Array[StringName] = [&"menu", &"new_run", &"settings", &"codex", &"records"]
		if not allowed.has(page):
			page = &"menu"
	_rebuild()


## Собирает текущий экран заново.
func _rebuild() -> void:
	if _stage == null:
		return
	UiTheme.bind(_view.y, user_scale())
	_show()
	_place()
	_crumb.text = Nav.crumbs(page, step)
	_hints.text = Nav.hints(page)
	for child in _stage.get_children():
		_stage.remove_child(child)
		child.free()
	var script := _script_for(page)
	var screen := Control.new()
	screen.set_script(script)
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.add_child(screen)
	screen.call(&"open", self)
	UiTheme.chain(_stage)
	_play_fade()
	call_deferred(&"_focus")


## Скрипт страницы по имени.
func _script_for(id: StringName) -> GDScript:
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
func _focus() -> void:
	if not is_inside_tree():
		return
	var want := Nav.focus_id(page)
	var found := _find_focus(_stage, want)
	if found == null:
		found = _first_button(_stage)
	if found != null:
		found.grab_focus()


## Ищет кнопку с этим именем.
func _find_focus(node: Node, want: StringName) -> Control:
	for child in node.get_children():
		if (
			child is Control and child.has_meta(&"nav_focus")
			and StringName(child.get_meta(&"nav_focus")) == want
		):
			return child as Control
		var nested := _find_focus(child, want)
		if nested != null:
			return nested
	return null


## Первая кнопка на странице.
func _first_button(node: Node) -> Control:
	for child in node.get_children():
		if child is Button and (child as Button).visible and not (child as Button).disabled:
			return child as Control
		var nested := _first_button(child)
		if nested != null:
			return nested
	return null


## Раскладывает крошку, экран и подсказки.
func _place() -> void:
	if _root == null:
		return
	_root.position = Vector2.ZERO
	_root.size = _view
	var pad := UiTheme.margin(_view)
	var cap := float(UiTheme.font_px(_view.y, user_scale(), "caption")) + 6.0
	_backdrop.position = Vector2.ZERO
	_backdrop.size = _view
	_dim.position = Vector2.ZERO
	_dim.size = _view
	var wide := maxf(40.0, _view.x - pad * 2.0)
	_crumb_box.position = Vector2(pad, pad)
	_crumb_box.size = Vector2(wide, cap)
	_hint_box.position = Vector2(pad, _view.y - pad - cap)
	_hint_box.size = Vector2(wide, cap)
	var caption := UiTheme.font_px(_view.y, user_scale(), "caption")
	_crumb.add_theme_font_size_override(&"font_size", caption)
	_hints.add_theme_font_size_override(&"font_size", caption)
	var top := pad + cap + 6.0
	var height := maxf(40.0, _view.y - pad - cap - 6.0 - top)
	_stage.position = Vector2(pad, top)
	_stage.size = Vector2(maxf(40.0, _view.x - pad * 2.0), height)
	_place_fps()


## --- FPS и подпись копирования ---
## Счётчик FPS в правом верхнем углу. Не входит в раскладку страниц.
func _make_fps() -> Control:
	var box := PanelContainer.new()
	box.visible = false
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.z_index = 20
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.13, 0.14, 0.72)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	style.set_corner_radius_all(2)
	box.add_theme_stylebox_override(&"panel", style)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 6)
	box.add_child(row)
	_fps_num = Label.new()
	_fps_num.text = "FPS: 0"
	_fps_num.autowrap_mode = TextServer.AUTOWRAP_OFF
	_fps_num.clip_text = false
	_fps_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_num.add_theme_font_size_override(&"font_size", 16)
	_fps_num.add_theme_color_override(&"font_color", UiTheme.SAND)
	row.add_child(_fps_num)
	return box


## Обновляет число не чаще четырёх раз в секунду.
func _tick_fps(delta: float) -> void:
	var on := bool(settings.get("fps", false))
	if _fps == null:
		return
	if not on:
		if _fps.get_parent() != null:
			_fps.get_parent().remove_child(_fps)
		_fps.visible = false
		return
	if _fps.get_parent() == null:
		_root.add_child(_fps)
	_fps.visible = true
	_fps_acc += delta
	if _fps_acc < 0.25:
		return
	_fps_acc = 0.0
	if _fps_num != null:
		_fps_num.text = "FPS: %d" % int(Engine.get_frames_per_second())
	_place_fps()


## Ставит счётчик в правый верхний угол.
func _place_fps() -> void:
	if _fps == null or not _fps.visible:
		return
	var sz := _fps.get_combined_minimum_size()
	sz.x = maxf(sz.x, 88.0)
	_fps.size = sz
	_fps.position = Vector2(_view.x - sz.x - 24.0, 24.0)


## Показывает оболочку.
func _show() -> void:
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = true
	_backdrop.visible = true
	_stage.visible = true
	_crumb_box.visible = true
	_hint_box.visible = true


## Прячет оболочку в бою.
func _hide() -> void:
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.visible = false
	_backdrop.visible = false
	_stage.visible = false
	_crumb_box.visible = false
	_hint_box.visible = false
	if is_inside_tree():
		get_viewport().gui_release_focus()


## Короткое затемнение при смене страницы.
func _play_fade() -> void:
	_stage.modulate.a = 0.0
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_stage, "modulate:a", 1.0, 0.15)


## Щелчок кнопки.
func _click() -> void:
	if not is_inside_tree():
		return
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null and sound.has_method(&"ui"):
		sound.call(&"ui")


## Пишет файл настроек.
func _push_settings() -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null and flow.has_method(&"store_settings"):
		flow.call(&"store_settings", settings)
	_write_extra()
	if SceneContext.current != null and SceneContext.current.host != null:
		SceneContext.current.host.apply_video(settings)
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null and hud.has_method(&"apply_ui"):
		hud.call(&"apply_ui", settings)
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null and sound.has_method(&"apply"):
		sound.call(&"apply", settings)


## Читает масштаб, прозрачность панели и жестокость.
func _read_extra() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(UserFiles.file("settings.cfg")) != OK:
		return
	settings["ui_scale"] = float(cfg.get_value("ui", "scale", settings.get("ui_scale", 1.0)))
	settings["panel_alpha"] = float(
		cfg.get_value("ui", "panel_alpha", settings.get("panel_alpha", 0.7))
	)
	settings["hints"] = String(cfg.get_value("ui", "hints", settings.get("hints", "auto")))
	settings["gore"] = int(cfg.get_value("video", "gore", settings.get("gore", 1)))


## Пишет масштаб, сторону панели и жестокость рядом с видео.
func _write_extra() -> void:
	var cfg := ConfigFile.new()
	cfg.load(UserFiles.file("settings.cfg"))
	cfg.set_value("ui", "scale", float(settings.get("ui_scale", 1.0)))
	cfg.set_value("ui", "panel_alpha", float(settings.get("panel_alpha", 0.7)))
	cfg.set_value("ui", "hints", String(settings.get("hints", "auto")))
	cfg.set_value("video", "gore", int(settings.get("gore", 1)))
	cfg.save(UserFiles.file("settings.cfg"))


## Копирует выбранные правила в пакет flow.
func _copy_rules(flow: Node) -> void:
	mode = Modes.migrate(StringName(String(flow.get(&"mode"))))
	difficulty = StringName(String(flow.get(&"difficulty")))
	start_gun = StringName(String(flow.get(&"start_gun")))


## Затемнение за карточкой меню.
class Backdrop extends Control:
	## Рисует затемнение за карточкой.
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UiTheme.BG)
