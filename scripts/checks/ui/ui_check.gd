## Меню, клавиша выхода, настройки, счётчик кадров, карточки старта, ящик, прерывание осады. Пиксели не сравнивает.
## Проверка, в игру не входит. Зовётся без окна. Читает scenes/main.tscn, scripts/ui/nav.gd, scripts/ui/ui_theme.gd, scripts/data/text_ru.gd, scripts/ui/hud/hud_view.gd, scripts/ui/side_panel.gd, scripts/data/config.gd, scripts/data/relics.gd, scripts/runtime/user_files.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает nav.gd.
const Nav := preload("res://scripts/ui/nav.gd")
## Подключает ui_theme.gd.
const UiTheme := preload("res://scripts/ui/ui_theme.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")
## Подключает hud_view.gd.
const HudView := preload("res://scripts/ui/hud/hud_view.gd")
## Подключает side_panel.gd.
const Offers := preload("res://scripts/ui/side_panel.gd")
## Подключает config.gd (числа игры).
const Cfg := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает user_files.gd.
const UserFiles := preload("res://scripts/runtime/user_files.gd")

## Собранная сцена.
var _scene: Node
## Шаг прогона.
var _phase := 0
## Число ошибок.
var _bad := 0
## Пауза.
var _wait := 0


## Грузит сцену, поднимает меню, на фазе 2 гоняет экраны, на фазе 3 проверяет карточки старта.
func _process(_delta: float) -> bool:
	_wait += 1
	if _wait == 1:
		_bad += _old_offer_calls()
	if _wait > 400:
		push_error("ui_check не закончился")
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
		_open_kits(shell)
		_phase = 3
		return false
	if _phase == 3:
		_kits_layout(shell)
		print("UI bad=%d" % _bad)
	if _bad > 0:
		push_error("инварианты интерфейса не сошлись")
		quit(1)
		return true
	print("UI_EXIT 0")
	quit(0)
	return true


## Раскладка 1280×720 и вызовы случаев меню, паузы, настроек, счётчика кадров, ящика и широкого окна.
func _run(shell: Node, flow: Node) -> void:
	shell.call(&"layout_view", Vector2(1280, 720))
	_menu(shell, flow)
	_menu_audio()
	_new_run(shell)
	_records(shell)
	_codex(shell)
	_pause(shell, flow)
	_save_leave(shell, flow)
	_end(shell, flow)
	_copy_pause(shell, flow)
	_abort(shell, flow)
	_settings(shell, flow)
	_fps(shell)
	_crate()
	_wide(shell, flow)


## Порядок кнопок меню: при сейве первым «Продолжить операцию», иначе «Новая операция».
func _menu(shell: Node, flow: Node) -> void:
	shell.call(&"open_page", &"menu")
	var names := _button_texts(shell)
	var saved := bool(flow.call(&"has_run_file"))
	if saved:
		if names.is_empty() or names[0] != "Продолжить операцию":
			_fail("продолжить не первое при сохранении")
	else:
		if names.has("Продолжить операцию"):
			_fail("продолжить видно без сохранения")
		if names.is_empty() or names[0] != "Новая операция":
			_fail("новая операция не первое без сохранения")
	var want: PackedStringArray = ["Новая операция", "Результаты", "Досье", "Настройки", "Выход"]
	var start := 1 if saved else 0
	for index: int in want.size():
		var at := start + index
		if at >= names.size() or names[at] != want[index]:
			_fail("порядок меню %s" % want[index])
			break


## В меню фон не играет, цикл WAV выключен, флаг _bed_started снят.
func _menu_audio() -> void:
	var sound := get_first_node_in_group(&"sound")
	if sound == null:
		_fail("нет узла звука")
		return
	if sound.has_method(&"_stop_bed"):
		sound.call(&"_stop_bed")
	var bed: Variant = sound.get(&"_bed")
	if bed is AudioStreamPlayer:
		var player := bed as AudioStreamPlayer
		if player.playing:
			_fail("в меню играет фон")
		if player.stream is AudioStreamWAV:
			var wav := player.stream as AudioStreamWAV
			if wav.loop_mode != AudioStreamWAV.LOOP_DISABLED:
				_fail("в меню зациклен игровой звук")
	if bool(sound.get(&"_bed_started")):
		_fail("фон помещения не погашен в меню")
	print("MENU_AUDIO quiet")


## Шаги новой операции хранят сценарий, код, сложность и ствол; клавиша выхода возвращает шаг и меню; буквы в коде гасят «В бой».
func _new_run(shell: Node) -> void:
	var flow := get_first_node_in_group(&"flow")
	if flow != null:
		flow.set(&"state", Nav.MENU)
	shell.set(&"mode", &"night")
	shell.set(&"seed_text", "42")
	shell.set(&"difficulty", &"hard")
	shell.set(&"kit_index", 3)
	shell.set(&"step", 0)
	shell.call(&"open_page", &"new_run")
	shell.set(&"step", 1)
	shell.call(&"open_page", &"new_run")
	if StringName(shell.get(&"mode")) != &"night":
		_fail("сценарий не сохранился")
	if String(shell.get(&"seed_text")) != "42":
		_fail("код не сохранился")
	if StringName(shell.get(&"difficulty")) != &"hard":
		_fail("сложность не сохранилась")
	if int(shell.get(&"kit_index")) != 3:
		_fail("оружие не сохранилось")
	if String(shell.call(&"apply_esc")) != "new_run":
		_fail("Esc шага 2 не вернул шаг 1")
	if int(shell.get(&"step")) != 0:
		_fail("шаг после Esc не 1")
	if String(shell.call(&"apply_esc")) != "menu":
		_fail("Esc шага 1 не вернул меню")
	shell.set(&"step", 1)
	shell.set(&"seed_text", "42")
	shell.call(&"open_page", &"new_run")
	if not _has_label(
		shell,
		"Число, из которого строится операция. "
		+ "Одинаковый код и настройки дают одинаковую операцию.",
	):
		_fail("нет пояснения кода")
	if _button_off(shell, "В бой"):
		_fail("В бой выключен на 42")
	shell.set(&"seed_text", "abc")
	shell.call(&"open_page", &"new_run")
	if not _has_label(shell, "Код: только цифры от 1 до 2147483646"):
		_fail("нет ошибки кода")
	if not _button_off(shell, "В бой"):
		_fail("В бой активен на буквах")
	shell.set(&"seed_text", "42")


## Открывает второй шаг новой операции с кодом 42 на окне 1280×720.
func _open_kits(shell: Node) -> void:
	shell.call(&"layout_view", Vector2(1280, 720))
	shell.set(&"step", 1)
	shell.set(&"seed_text", "42")
	shell.call(&"open_page", &"new_run")


## Восемь карточек в двух колонках, длинное имя без обрезки, кнопки и строка слотов внутри окна и рамки.
func _kits_layout(shell: Node) -> void:
	if Relics.KITS.size() != 8:
		_fail("стартов не 8")
	var long_name := "Полуавтоматическая снайперская винтовка"
	var found := false
	for kit: Dictionary in Relics.KITS:
		if String(kit.get("name", "")) == long_name:
			found = true
	if not found:
		_fail("в данных нет полного имени полуавтоматической")
	var grid: GridContainer = null
	for child in _all(shell):
		if child is GridContainer and (child as GridContainer).columns == 2:
			if (child as GridContainer).get_child_count() == 8:
				grid = child as GridContainer
				break
	if grid == null:
		_fail("нет сетки 8 карточек в двух колонках")
		return
	var view := Rect2(Vector2.ZERO, Vector2(1280, 720))
	var frame := _kit_frame(shell, grid)
	var long_btn: Button = null
	for child in _all(grid):
		if child is Button and (child as Button).text == long_name:
			long_btn = child as Button
	if long_btn == null:
		_fail("карточка длинного имени не на экране")
	else:
		if long_btn.clip_text:
			_fail("длинное имя обрезается clip_text")
		if (
			long_btn.get_minimum_size().x > long_btn.size.x + 4.0
			and long_btn.autowrap_mode == TextServer.AUTOWRAP_OFF
		):
			_fail("длинное имя обрезано без переноса")
		if long_btn.get_minimum_size().y > long_btn.size.y + 4.0:
			_fail("длинное имя обрезано по высоте")
	if not _slot_visible(shell):
		_fail("нет строки слотов")
	for text: String in ["Назад", "В бой"]:
		var btn := _button_named(shell, text)
		if btn == null or not btn.visible:
			_fail("нет кнопки %s" % text)
			continue
		if not view.encloses(btn.get_global_rect().grow(-0.5)):
			_fail("%s выходит из окна" % text)
		if frame.size.x > 1.0 and not frame.encloses(btn.get_global_rect().grow(-0.5)):
			_fail("%s выходит из рамки шага" % text)
	var slots := _label_named(shell, "Слот 1:")
	if slots == null or not slots.visible:
		_fail("строка слотов скрыта")
	elif not view.intersects(slots.get_global_rect()):
		_fail("строка слотов вне окна")
	elif frame.size.x > 1.0 and not frame.encloses(slots.get_global_rect().grow(-0.5)):
		_fail("строка слотов вне рамки шага")
	if grid.get_child_count() == 8:
		for card in grid.get_children():
			if card is Control and frame.size.x > 1.0:
				var rect := (card as Control).get_global_rect()
				if rect.size.y > 1.0 and not frame.intersects(rect):
					_fail("карточка старта вне рамки")
					break
	print("KITS_OK cards=8 cols=2 frame=%.0fx%.0f" % [frame.size.x, frame.size.y])


## Прямоугольник _stage, иначе ближайший PanelContainer сетки, иначе окно 1280×720.
func _kit_frame(shell: Node, grid: GridContainer) -> Rect2:
	var stage: Variant = shell.get(&"_stage")
	if stage is Control and (stage as Control).visible:
		return (stage as Control).get_global_rect()
	var page := grid.get_parent()
	while page != null and page != shell:
		if page is PanelContainer:
			return (page as Control).get_global_rect()
		page = page.get_parent()
	return Rect2(Vector2.ZERO, Vector2(1280, 720))


## Видна ли подпись, начинающаяся с «Слот 1:».
func _slot_visible(root: Node) -> bool:
	for child in _all(root):
		if child is Label and (child as Label).visible and (child as Label).text.begins_with(
				"Слот 1:"
			):
			return true
	return false


## Видимая кнопка с точным текстом или пусто.
func _button_named(root: Node, text: String) -> Button:
	for child in _all(root):
		if child is Button and (child as Button).visible and (child as Button).text == text:
			return child as Button
	return null


## Видимая подпись, текст которой начинается с prefix, или пусто.
func _label_named(root: Node, prefix: String) -> Label:
	for child in _all(root):
		var label := child as Label
		if child is Label and label.visible and label.text.begins_with(prefix):
			return child as Label
	return null


## Экран результатов открывается и показывает заголовок «Результаты».
func _records(shell: Node) -> void:
	shell.call(&"open_page", &"records")
	if not _has_label(shell, "Результаты"):
		_fail("нет заголовка результатов")
	if not _has_label(shell, "Нет результатов") and _row_count(shell) <= 1:
		pass


## Досье: три вкладки и одинаковый размер панели при смене вкладки.
func _codex(shell: Node) -> void:
	shell.call(&"open_page", &"codex")
	var tabs := _tab_texts(shell)
	if tabs != PackedStringArray(["Противник", "Оружие", "Снаряжение"]):
		_fail("досье не три вкладки")
	var panel := _meta(shell, &"codex_panel")
	var a := Vector2.ZERO
	if panel != null:
		a = (panel as Control).size
	shell.set(&"codex_tab", 1)
	shell.call(&"open_page", &"codex")
	var b := Vector2.ZERO
	panel = _meta(shell, &"codex_panel")
	if panel != null:
		b = (panel as Control).size
	if a != Vector2.ZERO and b != Vector2.ZERO and a != b:
		_fail("досье меняет размер вкладки")


## В осаде нет «Сохранить и выйти», в операции есть и код 42; клавиша выхода подтверждения и настроек возвращает паузу или меню.
func _pause(shell: Node, flow: Node) -> void:
	flow.set(&"state", Nav.PAUSED)
	flow.set(&"mode", &"siege")
	shell.call(&"open_page", &"pause")
	if _button_texts(shell).has("Сохранить и выйти"):
		_fail("сохранить видно в осаде")
	flow.set(&"mode", &"operation")
	flow.set(&"seed_value", 42)
	shell.call(&"open_page", &"pause")
	if not _button_texts(shell).has("Сохранить и выйти"):
		_fail("нет сохранить в операции")
	if not _has_label(shell, "Код операции: 42"):
		_fail("нет кода в паузе")
	shell.call(&"open_page", &"confirm")
	if String(shell.call(&"apply_esc")) != "pause":
		_fail("подтверждение не отменяется")
	shell.call(&"open_page", &"settings")
	if String(shell.call(&"apply_esc")) != "pause":
		_fail("настройки паузы не вернули паузу")
	flow.set(&"state", Nav.MENU)
	shell.call(&"open_page", &"settings")
	if String(shell.call(&"apply_esc")) != "menu":
		_fail("настройки меню не вернули меню")


## _write_run создаёт run.cfg, после этого в меню есть «Продолжить операцию».
func _save_leave(shell: Node, flow: Node) -> void:
	flow.set(&"mode", &"operation")
	flow.set(&"seed_value", 42)
	flow.set(&"state", Nav.PAUSED)
	UserFiles.erase("run.cfg")
	flow.call(&"_write_run")
	if not flow.call(&"has_run_file"):
		_fail("сохранить не создало run.cfg")
		return
	flow.set(&"state", Nav.MENU)
	shell.call(&"open_page", &"menu")
	if not _button_texts(shell).has("Продолжить операцию"):
		_fail("после сохранения нет продолжить")
	print("SAVE_LEAVE run.cfg")


## На победе нет «Причина:»; на провале есть причина и множитель старта; copy_seed кладёт код и не меняет размер панели.
func _end(shell: Node, flow: Node) -> void:
	flow.set(&"state", Nav.END)
	flow.set(&"victory", true)
	flow.set(&"start_solo", false)
	flow.set(&"reason", "Операция выполнена")
	shell.call(&"open_page", &"end")
	if _has_label(shell, "Причина:"):
		_fail("причина на победе")
	flow.set(&"victory", false)
	flow.set(&"start_solo", true)
	flow.set(&"reason", "Причина: потеря боеспособности. Объект 1, помещение 1.")
	shell.call(&"open_page", &"end")
	if not _has_label(shell, "Причина: потеря боеспособности. Объект 1, помещение 1."):
		_fail("нет причины провала")
	if not _has_label(shell, "Множитель старта: ×1,25"):
		_fail("нет множителя старта")
	shell.call(&"copy_seed")
	if String(shell.get(&"last_copied")) != str(int(flow.get(&"seed_value"))):
		_fail("буфер не код")
	if not bool(shell.call(&"copy_flash_on")):
		_fail("нет отметки скопировано")
	var before := Vector2.ZERO
	var panel := _first_panel(shell)
	if panel != null:
		before = panel.size
	shell.call(&"_set_copy_flash", "Скопировано")
	if panel != null and panel.size != before:
		_fail("подпись копирования меняет панель")


## Подпись «Скопировано» видна на паузе и скрывается после _process 1,7 с.
func _copy_pause(shell: Node, flow: Node) -> void:
	flow.set(&"state", Nav.END)
	flow.set(&"victory", true)
	shell.call(&"open_page", &"end")
	paused = true
	shell.call(&"copy_seed")
	if not bool(shell.call(&"copy_flash_on")):
		_fail("нет подписи при паузе")
	if not _has_label(shell, "Скопировано"):
		_fail("подпись не видна при паузе")
	shell.call(&"_process", 1.7)
	if bool(shell.call(&"copy_flash_on")):
		_fail("подпись жива после 1,5 с на паузе")
	if _has_label(shell, "Скопировано"):
		_fail("подпись не скрылась на паузе")
	paused = false


## Шаблоны прерывания операции и осады; до первой волны нет «Волна 0»; старое слово прерывания на итоге нет.
func _abort(shell: Node, flow: Node) -> void:
	flow.set(&"state", Nav.END)
	flow.set(&"victory", false)
	flow.set(&"mode", &"operation")
	flow.set(&"floor_index", 0)
	flow.set(&"node_id", 1)
	var line := String(shell.call(&"_abort_reason", flow))
	if line != "Причина: операция прервана. Объект 1, помещение 2.":
		_fail("шаблон прерывания операции")
	flow.set(&"reason", line)
	shell.call(&"open_page", &"end")
	if not _has_label(shell, line):
		_fail("нет причины прерывания")
	if _has_forbidden_abort(shell):
		_fail("старое слово прерывания на итоге")
	if not _has_label(shell, "Операция провалена"):
		_fail("нет статуса провала")
	line = Text.abort_reason(&"siege", 1, 1, 5)
	if line != "Причина: операция прервана. Волна 5.":
		_fail("шаблон прерывания осады")
	flow.set(&"mode", &"siege")
	flow.set(&"reason", line)
	shell.call(&"open_page", &"end")
	if not _has_label(shell, line):
		_fail("нет причины прерывания осады")
	var early := Text.abort_reason(&"siege", 1, 1, 0)
	if early.contains("Волна 0"):
		_fail("прерывание до первой волны пишет Волна 0")
	if early != "Причина: операция прервана.":
		_fail("прерывание до первой волны")
	print("ABORT_SIEGE_EARLY %s" % early)
	flow.set(&"reason", early)
	shell.call(&"open_page", &"end")
	if _has_label(shell, "Волна 0") or _has_label(shell, "Причина: операция прервана. Волна 0."):
		_fail("на итоге видна Волна 0")
	var dummy := Node.new()
	dummy.add_to_group(&"siege")
	root.add_child(dummy)
	flow.set(&"mode", &"siege")
	var live := String(shell.call(&"_abort_reason", flow))
	print("ABORT_SIEGE_LIVE %s" % live)
	if live.contains("Волна 0"):
		_fail("shell прерывание до волны пишет Волна 0")
	dummy.free()


## Четыре вкладки настроек одного размера и положения; есть «Сбросить раздел»; подписи в одну строку, масштаб с запятой, ползунки.
func _settings(shell: Node, flow: Node) -> void:
	flow.set(&"state", Nav.MENU)
	shell.call(&"open_page", &"settings")
	var sizes: Array[Vector2] = []
	var pos: Array[Vector2] = []
	var heights: Array[float] = []
	for tab: int in 4:
		shell.set(&"settings_tab", tab)
		shell.call(&"open_page", &"settings")
		var panel := _meta(shell, &"settings_panel") as Control
		if panel == null:
			_fail("нет панели настроек")
			return
		sizes.append(panel.size)
		pos.append(panel.global_position)
		heights.append(_body_h(panel))
		if tab == 2:
			_interface_tab(panel)
	for index: int in range(1, sizes.size()):
		if sizes[index] != sizes[0]:
			_fail("размер настроек плывёт")
		if pos[index] != pos[0]:
			_fail("положение настроек плывёт")
		if absf(heights[index] - heights[0]) > 1.0:
			_fail("высота области настроек плывёт")
	if not _button_texts(shell).has("Сбросить раздел"):
		_fail("нет сброса раздела")
	_one_line_captions(shell)
	_scale_comma(shell)
	_sliders(shell)


## Подписи «Звуковые эффекты», «Прозрачность панели» и «Масштаб интерфейса» в одну строку без обрезки.
func _one_line_captions(shell: Node) -> void:
	shell.set(&"settings_tab", 1)
	shell.call(&"open_page", &"settings")
	_assert_one_line(shell, "Звуковые эффекты")
	shell.set(&"settings_tab", 2)
	shell.call(&"open_page", &"settings")
	_assert_one_line(shell, "Прозрачность панели")
	_assert_one_line(shell, "Масштаб интерфейса")


## Подпись text без переноса и без обрезки по ширине.
func _assert_one_line(root: Node, text: String) -> void:
	for child in _all(root):
		if child is Label and (child as Label).text == text:
			var label := child as Label
			if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
				_fail("%s переносится" % text)
			if label.get_minimum_size().x > label.size.x + 2.0:
				_fail("%s обрезается" % text)
			return
	_fail("нет подписи %s" % text)


## При ui_scale 0,9 на вкладке интерфейса видна строка «×0,9».
func _scale_comma(shell: Node) -> void:
	var data: Dictionary = shell.get(&"settings")
	data["ui_scale"] = 0.9
	shell.set(&"settings_tab", 2)
	shell.call(&"open_page", &"settings")
	if not _has_label(shell, "×0,9"):
		_fail("масштаб не ×0,9")
	data["ui_scale"] = 1.0


## Панель настроек целиком в окне 1920×1200, затем раскладка возвращается к 1280×720.
func _wide(shell: Node, flow: Node) -> void:
	flow.set(&"state", Nav.MENU)
	shell.call(&"layout_view", Vector2(1920, 1200))
	shell.call(&"open_page", &"settings")
	var panel := _meta(shell, &"settings_panel") as Control
	if panel == null:
		_fail("нет панели на 1920x1200")
		return
	if panel.global_position.x < 0.0 or panel.global_position.y < 0.0:
		_fail("настройки вне 1920x1200")
	if panel.global_position.x + panel.size.x > 1920.0 + 1.0:
		_fail("настройки шире 1920x1200")
	shell.call(&"layout_view", Vector2(1280, 720))


## Кнопка вкладки «Интерфейс» без переноса, без обрезки и не выше 1,4 высоты кнопки темы.
func _interface_tab(panel: Control) -> void:
	for child in _all(panel):
		if child is Button and (child as Button).text == "Интерфейс":
			var button := child as Button
			if button.autowrap_mode != TextServer.AUTOWRAP_OFF:
				_fail("интерфейс переносится")
			if button.get_minimum_size().x > button.size.x + 2.0:
				_fail("интерфейс обрезается")
			if button.size.y > UiTheme.button_h(720, 1.0) * 1.4:
				_fail("интерфейс не в одну строку")


## Ползунки звука одной ширины; пустые переключатели размера 48×26.
func _sliders(shell: Node) -> void:
	shell.set(&"settings_tab", 1)
	shell.call(&"open_page", &"settings")
	var widths: Array[float] = []
	var switches: Array[Vector2] = []
	for child in _all(shell):
		if child is HSlider:
			widths.append((child as HSlider).size.x)
		if child is Button and (child as Button).toggle_mode and (child as Button).text == "":
			switches.append((child as Control).custom_minimum_size)
	if widths.size() >= 2:
		for index: int in range(1, widths.size()):
			if absf(widths[index] - widths[0]) > 1.0:
				_fail("ползунки разной ширины")
				break
	for size: Vector2 in switches:
		if size != Vector2(48, 26):
			_fail("переключатели разного размера")
			break


## Счётчик кадров: выключение снимает узел, включение показывает целое число счётчика кадров в одну строку.
func _fps(shell: Node) -> void:
	var data: Dictionary = shell.get(&"settings")
	var menu := _first_panel(shell)
	var before := Vector2.ZERO
	if menu != null:
		before = menu.size
	data["fps"] = false
	shell.call(&"open_page", &"menu")
	shell.call(&"_tick_fps", 0.3)
	var box := _fps_box(shell)
	if box != null and box.is_inside_tree():
		_fail("скрытый FPS остаётся в дереве")
	if _has_fps_label(shell):
		_fail("скрытый FPS оставляет подпись")
	if menu != null and menu.size != before:
		_fail("выключение FPS меняет меню")
	data["fps"] = true
	shell.call(&"_tick_fps", 0.3)
	box = _fps_box(shell)
	if box == null or not box.visible:
		_fail("счётчик FPS скрыт при включении")
		return
	if _line_count_fps(box) != 1:
		_fail("счётчик FPS не одна строка")
	if not _fps_int(box):
		_fail("счётчик FPS не целое")
	if menu != null:
		before = menu.size
	shell.call(&"_place_fps")
	if menu != null and menu.size != before:
		_fail("FPS меняет меню")
	data["fps"] = false
	shell.call(&"_tick_fps", 0.3)
	box = _fps_box(shell)
	if box != null and box.is_inside_tree():
		_fail("FPS снова в дереве после выключения")
	print("FPS_OFF detached")


## Панель ящика на 1280×720 и 1920×1200 не пересекает панель боя и стоит над слотами или слева.
func _crate() -> void:
	for view: Vector2 in [Vector2(1280, 720), Vector2(1920, 1200)]:
		var hud: Dictionary = HudView.measure(view, 1.0, 0)
		var size := Vector2(Cfg.OFFER_PANEL_WIDTH, 400.0)
		var offer: Rect2 = Offers.place_rect(view, hud, size)
		if offer.position.x < 16.0 or offer.position.y < 16.0:
			_fail("панель ящика за краем")
		if offer.end.x > view.x - 16.0 + 0.5 or offer.end.y > view.y - 16.0 + 0.5:
			_fail("панель ящика выходит из экрана")
		for key: String in ["weapon", "vitals", "status"]:
			var zone: Rect2 = hud[key]
			if offer.intersects(zone):
				_fail("панель ящика пересекает %s" % key)
		if offer.intersects(Offers.fps_rect(view)):
			_fail("панель ящика пересекает FPS")
		var weapon: Rect2 = hud["weapon"]
		var above := offer.end.y <= weapon.position.y + 0.5
		var left := offer.end.x <= weapon.position.x + 0.5
		if above:
			if weapon.position.y - offer.end.y < 16.0 - 0.5:
				_fail("зазор ящика над слотами мал")
		elif not left:
			_fail("ящик не над слотами и не слева")
		print(
			"CRATE_OK %dx%d offer=%.0f,%.0f"
			% [int(view.x), int(view.y), offer.position.x, offer.position.y]
		)


## Подпись счётчика кадров — целое число без дробной части.
func _fps_int(box: Control) -> bool:
	for child in _all(box):
		if child is Label:
			var text := (child as Label).text
			if not text.begins_with("FPS: "):
				return false
			var tail := text.substr(5)
			if tail.contains(".") or tail.contains(",") or not tail.is_valid_int():
				return false
			return true
	return false


## В дереве есть видимая подпись, начинающаяся с «FPS:».
func _has_fps_label(root: Node) -> bool:
	for child in _all(root):
		if child is Label and (child as Label).is_inside_tree() and (child as Label).visible:
			if (child as Label).text.begins_with("FPS:"):
				return true
	return false


## Узел счётчика кадров: поле _fps оболочки или родитель подписи счётчика кадров.
func _fps_box(shell: Node) -> Control:
	var fps: Variant = shell.get(&"_fps")
	if fps is Control:
		return fps as Control
	for child in _all(shell):
		if child is Label and (child as Label).text.begins_with("FPS:"):
			return (child as Control).get_parent().get_parent() as Control
	return null


## 1, если подписи счётчика кадров без переноса; иначе 99.
func _line_count_fps(box: Control) -> int:
	for child in _all(box):
		if child is Label:
			var label := child as Label
			if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
				return 99
	return 1


## Тексты вкладок досье: Противник, Оружие, Снаряжение.
func _tab_texts(root: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child in _all(root):
		if child is Button:
			var text := (child as Button).text
			if text == "Противник" or text == "Оружие" or text == "Снаряжение":
				out.append(text)
	return out


## Тексты видимых кнопок в поддереве.
func _button_texts(root: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for child in _all(root):
		if child is Button and (child as Button).visible:
			out.append((child as Button).text)
	return out


## Видимая кнопка с этим текстом выключена.
func _button_off(root: Node, text: String) -> bool:
	for child in _all(root):
		if child is Button and (child as Button).visible and (child as Button).text == text:
			return (child as Button).disabled
	return false


## Видимая подпись или кнопка с точным текстом.
func _has_label(root: Node, text: String) -> bool:
	for child in _all(root):
		if child is Label and (child as Label).visible and (child as Label).text == text:
			return true
		if child is Button and (child as Button).visible and (child as Button).text == text:
			return true
	return false


## Сколько рядов HBoxContainer в поддереве.
func _row_count(root: Node) -> int:
	var n := 0
	for child in _all(root):
		if child is HBoxContainer:
			n += 1
	return n


## Первый узел поддерева с метой key.
func _meta(root: Node, key: StringName) -> Node:
	for child in _all(root):
		if child.has_meta(key):
			return child
	return null


## Первый PanelContainer в поддереве.
func _first_panel(root: Node) -> Control:
	for child in _all(root):
		if child is PanelContainer:
			return child as Control
	return null


## Высота прокрутки панели, иначе высота самой панели.
func _body_h(panel: Control) -> float:
	for child in _all(panel):
		if child is ScrollContainer:
			return (child as Control).size.y
	return panel.size.y


## Все потомки узла без самого узла.
func _all(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	_walk(node, out)
	return out


## Обходит детей в глубину и складывает их в out.
func _walk(node: Node, out: Array[Node]) -> void:
	for child in node.get_children():
		out.append(child)
		_walk(child, out)


## На экране есть запрещённое слово прерывания операции.
func _has_forbidden_abort(root: Node) -> bool:
	var needle := "Сда" + "ча"
	for child in _all(root):
		if child is Label and (child as Label).text.contains(needle):
			return true
		if child is Button and (child as Button).text.contains(needle):
			return true
	return false


## Пишет ошибку проверки и увеличивает счётчик bad.
func _fail(text: String) -> void:
	_bad += 1
	push_error(text)


## Ищет в scripts/ старые вызовы apply_offer вне папки проверок.
func _old_offer_calls() -> int:
	var needles := PackedStringArray([
		"has_method(&\"apply_offer\")",
		"call(&\"apply_offer\"",
	])
	var hits := _scan_dir("res://scripts", needles)
	if hits > 0:
		_fail("старый адрес apply_offer: %d" % hits)
	return 0


## Считает вхождения строк needles в файлах .gd каталога, папку проверок пропускает.
func _scan_dir(path: String, needles: PackedStringArray) -> int:
	var hits := 0
	var dir := DirAccess.open(path)
	if dir == null:
		return 0
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var child := path.path_join(name)
		if dir.current_is_dir():
			if name != "checks":
				hits += _scan_dir(child, needles)
		elif name.ends_with(".gd"):
			var body := FileAccess.get_file_as_string(child)
			for needle: String in needles:
				if body.contains(needle):
					hits += 1
		name = dir.get_next()
	return hits
