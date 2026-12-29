## Список выбора у тумбы и снабженца. Не пауза и не экран меню.
## Создаёт main.gd. Ряды даёт room_fill.gd. После клика кнопку не удаляет внутри сигнала.
## Док: docs/IMPLEMENTED.md › Прокачка
extends CanvasLayer

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Узел тумбы или снабженца, чьи ряды сейчас показаны.
var source: Node = null
## Заголовок списка.
var _title: Label
## Столбец кнопок рядов.
var _list: VBoxContainer
## Текущие ряды выбора.
var _rows: Array = []
## Панель списка.
var _panel: PanelContainer
## Подключает hud_view.gd.
const HudView := preload("res://scripts/ui/hud/hud_view.gd")


## Боковая панель рядов тумбы и снабженца.
func _ready() -> void:
	add_to_group(&"offers")
	layer = 18
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var panel := PanelContainer.new()
	_panel = panel
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.set_meta(&"hud_zone", &"offer")
	panel.set_meta(&"hud_press", true)
	var style := StyleBoxFlat.new()
	style.bg_color = Config.UI_PANEL
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override(&"panel", style)
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	panel.add_child(box)
	_title = Label.new()
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.add_theme_color_override(&"font_color", Config.UI_AMBER)
	box.add_child(_title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 320)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override(&"separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)


## Показывает ряды. Старые кнопки снимает здесь, не внутри нажатия.
func show_rows(title: String, rows: Array, who: Node) -> void:
	source = who
	_rows = rows
	_title.text = title
	for child in _list.get_children():
		_list.remove_child(child)
		child.free()
	for index: int in rows.size():
		var button := Button.new()
		button.text = String(rows[index].get("text", ""))
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(0, 72)
		button.focus_mode = Control.FOCUS_NONE
		button.set_meta(&"hud_press", true)
		if (
			SceneContext.current != null
			and SceneContext.current.fill != null
			and rows[index] is Dictionary
		):
			button.disabled = not bool(
				SceneContext.current.fill.call(&"_can_give", rows[index])
			)
		button.pressed.connect(_pick.bind(index))
		_list.add_child(button)
	visible = true
	call_deferred(&"layout_view", Vector2.ZERO)


## Прячет панель.
func hide_offers() -> void:
	visible = false
	source = null


## Нажатие ряда. Обновление откладывает: кнопку нельзя удалить внутри её сигнала.
func _pick(index: int) -> void:
	if index < 0 or index >= _rows.size():
		return
	if SceneContext.current == null or SceneContext.current.fill == null:
		return
	if not bool(SceneContext.current.fill.apply_offer(_rows[index])):
		return
	call_deferred(&"_after_pick", index)


## После нажатия снимает взятый ряд или закрывает одноразовую тумбу.
func _after_pick(index: int = 0) -> void:
	if source != null and is_instance_valid(source) and source.has_method(&"consume_offer"):
		source.call(&"consume_offer", index)
		if source != null and is_instance_valid(source):
			var left: Array = source.get(&"rows")
			if left is Array and not (left as Array).is_empty():
				show_rows(String(source.get(&"offer_title")), left, source)
				return
		source = null
		visible = false
		return
	if source != null and is_instance_valid(source) and source.has_method(&"refresh_rows"):
		source.call(&"refresh_rows")
		return
	if source != null and is_instance_valid(source) and bool(source.get("once")):
		var who := source
		source = null
		who.queue_free()
	if source == null:
		visible = false


## Ставит панель над слотами или слева от них.
func layout_view(view: Vector2) -> void:
	if _panel == null or not visible:
		return
	var size := view
	if size.x < 8.0 or size.y < 8.0:
		if is_inside_tree():
			size = get_viewport().get_visible_rect().size
	if size.x < 8.0 or size.y < 8.0:
		return
	var need := _panel.get_combined_minimum_size()
	need.x = maxf(need.x, Config.OFFER_PANEL_WIDTH)
	need.y = maxf(need.y, 160.0)
	var hud: Dictionary = HudView.measure(size, 1.0, 0)
	var rect := place_rect(size, hud, need)
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.anchor_right = 0.0
	_panel.anchor_bottom = 0.0
	_panel.offset_left = 0.0
	_panel.offset_top = 0.0
	_panel.offset_right = 0.0
	_panel.offset_bottom = 0.0
	_panel.position = rect.position
	_panel.size = rect.size


## Прямоугольник панели ящика без пересечения панелей боя.
static func place_rect(view: Vector2, hud: Dictionary, size: Vector2) -> Rect2:
	var pad := 16.0
	var weapon: Rect2 = hud["weapon"]
	var blocked: Array[Rect2] = [hud["weapon"], hud["vitals"], hud["status"], fps_rect(view)]
	var hints: Rect2 = hud["hints"]
	if hints.size.x > 1.0 and hints.size.y > 1.0:
		blocked.append(hints)
	var right := view.x - pad - size.x
	var above := Rect2(right, weapon.position.y - pad - size.y, size.x, size.y)
	if _fits(above, view, blocked, pad):
		return above
	var fps := fps_rect(view)
	var shifted := above
	shifted.position.x = minf(right, fps.position.x - pad - size.x)
	if _fits(shifted, view, blocked, pad):
		return shifted
	var left := Rect2(weapon.position.x - pad - size.x, weapon.end.y - size.y, size.x, size.y)
	if _fits(left, view, blocked, pad):
		return left
	left.position.y = clampf(left.position.y, pad, view.y - pad - size.y)
	if _fits(left, view, blocked, pad):
		return left
	return Rect2(pad, pad, size.x, size.y)


## Прямоугольник счётчика кадров в правом верхнем углу.
static func fps_rect(view: Vector2) -> Rect2:
	return Rect2(view.x - 112.0, 24.0, 88.0, 28.0)


## Панель внутри экрана и не пересекает чужие зоны.
static func _fits(rect: Rect2, view: Vector2, blocked: Array[Rect2], pad: float) -> bool:
	if rect.position.x < pad or rect.position.y < pad:
		return false
	if rect.end.x > view.x - pad or rect.end.y > view.y - pad:
		return false
	for zone: Rect2 in blocked:
		if zone.size.x < 1.0 or zone.size.y < 1.0:
			continue
		if rect.intersects(zone):
			return false
	return true
