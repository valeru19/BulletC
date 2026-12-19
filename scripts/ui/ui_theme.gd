## Общие цвета и стили меню. Бой этот файл не читает.
## Док: docs/IMPLEMENTED.md › Навигация
extends RefCounted

const Config := preload("res://scripts/data/config.gd")

const BG := Color("0b0f14")
const GLASS := Color(0.09, 0.12, 0.16, 0.75)
const CYAN := Color("29e0ff")
const AMBER := Color("ffa22e")
const AMBER_INK := Color("1a1004")
const DANGER := Color("ff5d6c")
const DANGER_INK := Color("1a0608")
const TEXT := Color("f2f6fa")
const MUTED := Color("b7c2ce")
const DIM := Color("8e9bab")
const LINE := Color(0.16, 0.2, 0.26, 1.0)

static var text_px: int = 16
static var frame: int = 12
static var gap: int = 8


## Считает размер шрифта, рамки и зазора от высоты окна и масштаба.
static func bind(view_h: float, user: float) -> void:
	text_px = font_px(view_h, user, "body")
	frame = maxi(8, int(round(float(text_px) * 0.75)))
	gap = maxi(6, int(round(float(text_px) * 0.5)))


## Масштаб от высоты окна.
static func scale_of(view_h: float, user: float) -> float:
	return maxf(0.55, view_h / 1080.0) * clampf(user, 0.8, 1.5)


## Размер шрифта роли: заголовок, раздел, тело, подпись.
static func font_px(view_h: float, user: float, role: String) -> int:
	var base := 16
	if role == "title":
		base = 22
	elif role == "section":
		base = 20
	elif role == "caption":
		base = 14
	return maxi(12, int(round(float(base) * scale_of(view_h, user))))


## Высота кнопки: шрифт плюс две рамки.
static func button_h(view_h: float, user: float) -> float:
	bind(view_h, user)
	return float(text_px + frame * 2)


## Поле стекла.
static func margin(view: Vector2) -> float:
	return maxf(Config.UI_SAFE_MIN, view.y * Config.UI_SAFE_MARGIN)


## Ширина колонки меню.
static func content_width(view: Vector2, user: float) -> float:
	var band := 1400.0 * scale_of(view.y, user)
	return minf(band, view.x - margin(view) * 2.0)


## Помечает узел ролью навигации.
static func tag(node: Control) -> void:
	node.set_meta(&"nav_item", true)


## Обычная панель.
static func panel(node: Control) -> void:
	node.set_meta(&"nav_panel", true)
	if node is PanelContainer:
		(node as PanelContainer).add_theme_stylebox_override(&"panel", glass())


## Стеклянная панель с полем рамки.
static func glass() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = GLASS
	style.border_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.35)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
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


## Красит кнопку.
static func paint_button(node: Button, kind: String, _padded: bool) -> void:
	var fill := LINE
	var ink := TEXT
	var border := Color(CYAN.r, CYAN.g, CYAN.b, 0.45)
	if kind == "primary":
		fill = AMBER
		ink = AMBER_INK
		border = AMBER
	elif kind == "danger":
		fill = DANGER
		ink = DANGER_INK
		border = DANGER
	elif kind == "ghost":
		fill = Color(0.08, 0.1, 0.13, 0.4)
	var left := float(frame)
	node.add_theme_stylebox_override(&"normal", _box(fill, border, 1, left))
	node.add_theme_stylebox_override(&"hover", _box(fill.lightened(0.08), CYAN, 2, left))
	node.add_theme_stylebox_override(&"pressed", _box(fill.darkened(0.12), border, 2, left))
	node.add_theme_stylebox_override(&"focus", _box(fill, CYAN, 2, left))
	node.add_theme_stylebox_override(&"disabled", _box(Color(0.1, 0.11, 0.13, 0.8), Color(0.3, 0.34, 0.38), 1, left))
	for key: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		node.add_theme_color_override(key, ink)
	node.add_theme_color_override(&"font_disabled_color", DIM)
	node.add_theme_font_size_override(&"font_size", text_px)


## Красит переключатель.
static func paint_switch(box: CheckButton) -> void:
	var on: bool = box.button_pressed
	var fill := CYAN if on else LINE
	var ink := AMBER_INK if on else TEXT
	box.add_theme_stylebox_override(&"normal", _box(fill, CYAN if on else DIM, 1, 10.0))
	box.add_theme_stylebox_override(&"hover", _box(fill.lightened(0.06), CYAN, 2, 10.0))
	box.add_theme_stylebox_override(&"pressed", _box(fill.darkened(0.1), CYAN, 2, 10.0))
	box.add_theme_stylebox_override(&"focus", _box(fill, CYAN, 2, 10.0))
	box.add_theme_color_override(&"font_color", ink)
	box.add_theme_color_override(&"font_hover_color", ink)
	box.add_theme_color_override(&"font_focus_color", ink)
	box.custom_minimum_size = Vector2(float(text_px * 4), float(text_px + frame * 2))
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
			var focusable := control is Button or control is LineEdit or control is HSlider or control is OptionButton
			if focusable and control.focus_mode != Control.FOCUS_NONE and control.visible:
				list.append(control)
			_collect(control, list)


## Стиль рамки.
static func _box(fill: Color, border: Color, thickness: int, left: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(thickness)
	style.set_corner_radius_all(6)
	style.content_margin_left = left
	style.content_margin_right = left
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	return style


## Точка шага в цепочке нового забега.
class Mark extends Control:
	var gun: StringName = &"revolver"

	## Готовит метку.
	func _ready() -> void:
		custom_minimum_size = Vector2(84, 32)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## Рисует метку.
	func _draw() -> void:
		var ink := Color(0.86, 0.91, 0.95)
		draw_rect(Rect2(6, 12, 46, 8), ink)
		draw_rect(Rect2(48, 8, 22, 16), ink)
		draw_rect(Rect2(18, 20, 8, 8), ink)
