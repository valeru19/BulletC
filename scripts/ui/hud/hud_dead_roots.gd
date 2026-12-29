## Старые корни паузы и конца операции. Рисует оболочка, эти корни скрыты.
## Вызывает hud_view.gd. Ссылка на панели боя — аргумент v.
## Док: docs/IMPLEMENTED.md › Навигация
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")


## Старый корень паузы. Паузу рисует оболочка, этот корень скрыт.
func build_pause(v: Node, parent: Node) -> Control:
	var overlay: Control = dim_overlay(parent)
	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 0.5
	box.anchor_bottom = 0.5
	box.offset_left = -Config.HUD_PANEL_WIDTH * 0.5
	box.offset_right = Config.HUD_PANEL_WIDTH * 0.5
	box.offset_top = -Config.HUD_PAUSE_FONT_SIZE
	box.offset_bottom = Config.HUD_INFO_FONT_SIZE + Config.SHOP_ROW_GAP
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", int(Config.SHOP_ROW_GAP))
	overlay.add_child(box)
	var title: Label = v.make_label(Config.HUD_PAUSE_FONT_SIZE)
	title.text = "Пауза"
	var hint: Label = v.make_label(Config.HUD_INFO_FONT_SIZE)
	hint.text = "Esc — продолжить"
	box.add_child(title)
	box.add_child(hint)
	return overlay


## Старый корень конца. Конец рисует оболочка.
func build_end(v: Node, parent: Node) -> Control:
	var overlay: Control = dim_overlay(parent)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -Config.HUD_END_PANEL_WIDTH * 0.5
	panel.offset_right = Config.HUD_END_PANEL_WIDTH * 0.5
	panel.offset_top = -Config.HUD_END_PANEL_HEIGHT * 0.5
	panel.offset_bottom = Config.HUD_END_PANEL_HEIGHT * 0.5
	var style := StyleBoxFlat.new()
	style.bg_color = Config.SHOP_PANEL_COLOR
	style.content_margin_left = Config.SHOP_PANEL_PADDING
	style.content_margin_right = Config.SHOP_PANEL_PADDING
	style.content_margin_top = Config.SHOP_PANEL_PADDING
	style.content_margin_bottom = Config.SHOP_PANEL_PADDING
	panel.add_theme_stylebox_override(&"panel", style)
	overlay.add_child(panel)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", int(Config.SHOP_ROW_GAP))
	panel.add_child(box)
	v.end_title = v.make_label(Config.HUD_END_FONT_SIZE)
	v.end_line = v.make_label(Config.HUD_INFO_FONT_SIZE)
	box.add_child(v.end_title)
	box.add_child(v.end_line)
	var restart := Button.new()
	restart.text = "Новая операция"
	restart.custom_minimum_size = Vector2(
		Config.HUD_END_PANEL_WIDTH - Config.SHOP_PANEL_PADDING * 2.0,
		Config.SHOP_BUTTON_HEIGHT,
	)
	restart.pressed.connect(Callable(v, &"_on_restart"))
	box.add_child(restart)
	return overlay


## Затемнение на паузе и конце.
func dim_overlay(parent: Node) -> Control:
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Config.HUD_DIM_COLOR
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(dim)
	parent.add_child(overlay)
	return overlay
