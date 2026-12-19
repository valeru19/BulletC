## Узкая панель справа. Не ставит игру на паузу и не закрывает арену.
## Награда и привал сгорают после выбора. Лавка остаётся, пока стоишь рядом.
## Док: docs/IMPLEMENTED.md › Прокачка; docs/BALANCE.md › Деньги и модель склада
extends CanvasLayer

const Config := preload("res://scripts/data/config.gd")

var source: Node = null
var _title: Label
var _list: VBoxContainer
var _rows: Array = []


## Боковая панель рядов тумбы и торговца.
func _ready() -> void:
	add_to_group(&"offers")
	layer = 18
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -(Config.OFFER_PANEL_WIDTH + 16.0)
	panel.offset_right = -16.0
	panel.offset_top = -200.0
	panel.offset_bottom = 200.0
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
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
		button.pressed.connect(_pick.bind(index))
		_list.add_child(button)
	visible = true


## Прячет панель.
func hide_offers() -> void:
	visible = false
	source = null


## Нажатие ряда. Обновление откладывает: кнопку нельзя удалить внутри её сигнала.
func _pick(index: int) -> void:
	if index < 0 or index >= _rows.size():
		return
	var scene := get_tree().current_scene
	if scene == null or not bool(scene.call(&"apply_offer", _rows[index])):
		return
	call_deferred(&"_after_pick")


## После нажатия просит источник обновить ряды или закрывается.
func _after_pick() -> void:
	if source != null and is_instance_valid(source) and source.has_method(&"refresh_rows"):
		source.call(&"refresh_rows")
		return
	if source != null and is_instance_valid(source) and bool(source.get("once")):
		var who := source
		source = null
		who.queue_free()
	if source == null:
		visible = false
