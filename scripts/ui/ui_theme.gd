## Шрифт, рамка и кнопка меню от высоты окна. Один масштаб на все экраны оболочки.
## Панели боя этот файл не читают. Экраны зовут label (подпись), button (кнопка), panel (рамка), chain (ряд).
## Док: docs/IMPLEMENTED.md › Навигация
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Цвет фона оболочки.
const BG := Color("1a1c1e")
## Цвет панели меню.
const PANEL := Color("24282c")
## Полупрозрачный цвет стекла меню.
const GLASS := Color(0.14, 0.16, 0.18, 0.94)
## Песочный цвет акцента меню.
const SAND := Color("c4b08a")
## Тёмный цвет текста на песочном фоне.
const SAND_INK := Color("1a1610")
## Цвет опасного действия.
const DANGER := Color("a85a5a")
## Тёмный цвет текста на опасном фоне.
const DANGER_INK := Color("1a1010")
## Основной цвет текста меню.
const TEXT := Color("d0d4d8")
## Приглушённый цвет второстепенного текста.
const MUTED := Color("8a9096")
## Ещё более тусклый цвет подписей.
const DIM := Color("6e747a")
## Цвет линий и рамок меню.
const LINE := Color("2c3238")
## Цвет выделенной кнопки.
const FOCUS := Color("e4dcc8")
## Старое имя песочного акцента.
const CYAN := SAND
## Старое имя песочного акцента.
const AMBER := SAND
## Старое имя тёмного текста на акценте.
const AMBER_INK := SAND_INK

## Отступ страницы меню от края окна.
const PAGE_PAD := 48.0
## Отступ колонки меню слева.
const MENU_LEFT := 80.0
## Ширина колонки меню.
const MENU_WIDTH := 340.0
## Высота кнопки меню.
const BUTTON_H := 48.0
## Размер шрифта заголовка.
const TITLE_PX := 32
## Размер шрифта основного текста.
const BODY_PX := 18
## Размер шрифта мелкой подписи.
const CAPTION_PX := 16
## Шаг сетки отступов меню.
const STEP := 8
## Размер окна настроек.
const SETTINGS_SIZE := Vector2(840, 560)
## Размер окна досье.
const CODEX_SIZE := Vector2(800, 520)
## Размер переключателя настроек.
const SWITCH_SIZE := Vector2(48, 26)
## Ширина колонки значения в настройках.
const VALUE_W := 72.0
## Ширина колонки имени в настройках.
const NAME_W := 300.0
## Высота строки настроек.
const ROW_H := 46.0
## Прозрачность затемнения под окном.
const DIM_A := 0.6

## Текущий размер шрифта тела после bind.
static var text_px: int = 18
## Текущее поле рамки после bind.
static var frame: int = 8
## Текущий зазор после bind.
static var gap: int = 8


## Считает размер шрифта, рамки и зазора от высоты окна и масштаба.
static func bind(view_h: float, user: float) -> void:
	text_px = font_px(view_h, user, "body")
	frame = maxi(8, int(round(float(STEP) * scale_of(view_h, user))))
	gap = maxi(8, int(round(float(STEP) * scale_of(view_h, user))))


## Масштаб от логической высоты 720.
static func scale_of(view_h: float, user: float) -> float:
	return maxf(0.55, view_h / 720.0) * clampf(user, 0.8, 1.5)


## Размер шрифта роли: заголовок, раздел, тело, подпись.
static func font_px(view_h: float, user: float, role: String) -> int:
	var base := BODY_PX
	if role == "title":
		base = TITLE_PX
	elif role == "section":
		base = 24
	elif role == "caption":
		base = CAPTION_PX
	return maxi(12, int(round(float(base) * scale_of(view_h, user))))


## Высота кнопки.
static func button_h(view_h: float, user: float) -> float:
	bind(view_h, user)
	return BUTTON_H * scale_of(view_h, user)


## Безопасный отступ от края окна.
static func margin(view: Vector2) -> float:
	return maxf(Config.UI_SAFE_MIN, view.y * Config.UI_SAFE_MARGIN)


## Ширина колонки меню.
static func content_width(view: Vector2, user: float) -> float:
	var band := 1100.0 * scale_of(view.y, user)
	return minf(band, view.x - margin(view) * 2.0)


## Размер модального окна внутри доступной области.
static func modal_size(want: Vector2, view: Vector2) -> Vector2:
	var pad := margin(view) + float(STEP * 2)
	return Vector2(
		minf(want.x, maxf(320.0, view.x - pad * 2.0)),
		minf(want.y, maxf(240.0, view.y - pad * 2.0)),
	)


## Помечает узел ролью навигации.
static func tag(node: Control) -> void:
	node.set_meta(&"nav_item", true)


## Обычная панель.
static func panel(node: Control) -> void:
	if node is PanelContainer:
		(node as PanelContainer).add_theme_stylebox_override(&"panel", glass())


## Стеклянная панель с полем рамки.
static func glass() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = GLASS
	style.border_color = Color(LINE.r, LINE.g, LINE.b, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.set_content_margin_all(frame)
	return style


## Подпись. Длинный текст переносится, не обрезается.
static func label(text: String, size: int, color: Color = TEXT) -> Label:
	var node := Label.new()
	node.text = text
	node.clip_text = false
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_theme_font_size_override(&"font_size", size)
	node.add_theme_color_override(&"font_color", color)
	return node


## Кнопка. Текст переносится, не обрезается.
static func button(text: String, key: String, kind: String, height: float) -> Button:
	var node := Button.new()
	node.text = text
	node.alignment = HORIZONTAL_ALIGNMENT_LEFT
	node.clip_text = false
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.focus_mode = Control.FOCUS_ALL
	node.custom_minimum_size = Vector2(0, height)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tag(node)
	paint_button(node, kind, false)
	if key != "":
		node.tooltip_text = key
	return node


## Вкладка одной строки без переноса.
static func tab_button(text: String, on: bool, height: float) -> Button:
	var node := Button.new()
	node.text = text
	node.alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.clip_text = false
	node.autowrap_mode = TextServer.AUTOWRAP_OFF
	node.focus_mode = Control.FOCUS_ALL
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.custom_minimum_size = Vector2(0, height)
	tag(node)
	paint_button(node, "tab_on" if on else "tab_off", false)
	return node


## Красит кнопку.
static func paint_button(node: Button, kind: String, _padded: bool) -> void:
	var fill := LINE
	var ink := TEXT
	var border := Color(LINE.r, LINE.g, LINE.b, 1.0)
	var thick := 1
	if kind == "primary" or kind == "selected":
		fill = Color(SAND.r, SAND.g, SAND.b, 0.22)
		ink = TEXT
		border = SAND
		thick = 2
	elif kind == "danger":
		fill = Color(DANGER.r, DANGER.g, DANGER.b, 0.22)
		ink = TEXT
		border = DANGER
		thick = 2
	elif kind == "ghost":
		fill = Color(PANEL.r, PANEL.g, PANEL.b, 0.6)
		border = LINE
	elif kind == "tab_on":
		fill = Color(SAND.r, SAND.g, SAND.b, 0.16)
		border = SAND
		thick = 2
		ink = TEXT
	elif kind == "tab_off":
		fill = PANEL
		border = LINE
		ink = MUTED
	var left := float(frame)
	node.add_theme_stylebox_override(&"normal", _box(fill, border, thick, left))
	node.add_theme_stylebox_override(&"hover", _box(fill.lightened(0.06), SAND, 2, left))
	node.add_theme_stylebox_override(&"pressed", _box(fill.darkened(0.08), border, 2, left))
	node.add_theme_stylebox_override(&"focus", _box(fill, FOCUS, 2, left))
	node.add_theme_stylebox_override(
		&"disabled",
		_box(Color(0.12, 0.13, 0.14, 0.8), Color(0.3, 0.32, 0.34), 1, left),
	)
	for key: StringName in [
		&"font_color",
		&"font_hover_color",
		&"font_pressed_color",
		&"font_focus_color",
	]:
		node.add_theme_color_override(key, ink)
	node.add_theme_color_override(&"font_disabled_color", DIM)
	node.add_theme_font_size_override(&"font_size", text_px)


## Компактный переключатель.
static func make_switch(on: bool) -> Button:
	var node := Button.new()
	node.toggle_mode = true
	node.button_pressed = on
	node.text = ""
	node.focus_mode = Control.FOCUS_ALL
	node.custom_minimum_size = SWITCH_SIZE
	node.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tag(node)
	paint_switch(node)
	node.toggled.connect(
		func(_v: bool) -> void:
			paint_switch(node),
	)
	return node


## Красит переключатель.
static func paint_switch(box: Button) -> void:
	var on: bool = box.button_pressed
	var fill := Color(SAND.r, SAND.g, SAND.b, 0.55) if on else Color(0.12, 0.13, 0.14, 1.0)
	var border := SAND if on else DIM
	box.add_theme_stylebox_override(&"normal", _switch_box(fill, border, 1))
	box.add_theme_stylebox_override(&"hover", _switch_box(fill.lightened(0.06), SAND, 1))
	box.add_theme_stylebox_override(&"pressed", _switch_box(fill, border, 1))
	box.add_theme_stylebox_override(&"focus", _switch_box(fill, FOCUS, 2))
	box.custom_minimum_size = SWITCH_SIZE
	tag(box)


## Цепочка крошек.
static func chain(root: Node) -> void:
	var list: Array[Control] = []
	_collect(root, list)
	var previous: Control = null
	for item: Control in list:
		if previous != null:
			item.focus_neighbor_top = previous.get_path()
			previous.focus_neighbor_bottom = item.get_path()
			item.focus_previous = previous.get_path()
			previous.focus_next = item.get_path()
		previous = item


## Собирает дочерние подписи.
static func _collect(node: Node, list: Array[Control]) -> void:
	for child in node.get_children():
		if child is Control:
			var control := child as Control
			var focusable := (
				control is Button or control is LineEdit
				or control is HSlider or control is OptionButton
			)
			if focusable and control.focus_mode != Control.FOCUS_NONE and control.visible:
				list.append(control)
			_collect(control, list)


## Стиль рамки.
static func _box(fill: Color, border: Color, thickness: int, left: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(thickness)
	style.set_corner_radius_all(2)
	style.content_margin_left = left
	style.content_margin_right = left
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


## Рамка переключателя.
static func _switch_box(fill: Color, border: Color, thickness: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(thickness)
	style.set_corner_radius_all(13)
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


## Силуэт ствола на карточке старта новой операции.
class Mark extends Control:
	## Ствол, чей силуэт рисуют.
	var gun: StringName = &"revolver"


	## Готовит силуэт ствола.
	func _ready() -> void:
		custom_minimum_size = Vector2(84, 32)
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	## Рисует силуэт ствола.
	func _draw() -> void:
		var ink := Color(0.82, 0.84, 0.86)
		draw_rect(Rect2(6, 12, 46, 8), ink)
		draw_rect(Rect2(48, 8, 22, 16), ink)
		draw_rect(Rect2(18, 20, 8, 8), ink)
