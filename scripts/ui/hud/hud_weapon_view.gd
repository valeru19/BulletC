## Собирает панель ствола: имя, клетки обоймы, виды патрона, слоты.
## Вызывает hud_view.gd. Ссылка на панели боя — аргумент v.
## Док: docs/IMPLEMENTED.md › Оружие
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")
## Подключает gun_mark.gd.
const GunMark := preload("res://scripts/ui/widgets/gun_mark.gd")


## Собирает панель ствола: имя, клетки обоймы, три вида патрона, слоты.
func build(v: Node, panel: Panel) -> void:
	panel.set_meta(&"hud_zone", &"weapon")
	var box: VBoxContainer = v.column(panel)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	v.gun_mark = GunMark.new()
	v.gun_mark.custom_minimum_size = Vector2(72, 28)
	v.gun_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(v.gun_mark)
	v.weapon_name = v.make_label(Config.UI_TEXT_PX)
	v.weapon_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.weapon_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(v.weapon_name)
	v.ammo = v.make_label(Config.UI_AMMO_PX)
	v.ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.tabular(v.ammo)
	box.add_child(v.ammo)
	v.cells = GridContainer.new()
	v.cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.cells.add_theme_constant_override(&"h_separation", 3)
	v.cells.add_theme_constant_override(&"v_separation", 3)
	v.cells.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(v.cells)
	v.ammo_title = v.make_label(Config.UI_TEXT_PX)
	v.ammo_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.ammo_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.ammo_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.ammo_title.text = Text.action_line(&"wheel_ammo", "Тип патрона")
	box.add_child(v.ammo_title)
	for pool: String in ["fmj", "ap", "fire", "shrap"]:
		var pick := Button.new()
		pick.focus_mode = Control.FOCUS_NONE
		pick.flat = false
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.mouse_filter = Control.MOUSE_FILTER_STOP
		pick.set_meta(&"hud_press", true)
		pick.pressed.connect(Callable(v, &"_pick_ammo").bind(StringName(pool)))
		box.add_child(pick)
		v.ammo_picks.append(pick)
	var types := HBoxContainer.new()
	types.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(types)
	v.type_label = v.make_label(Config.UI_TEXT_PX)
	v.type_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	types.add_child(v.type_label)
	v.special_label = v.make_label(Config.UI_TEXT_PX)
	v.special_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.special_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	types.add_child(v.special_label)
	v.wheel_label = v.make_label(Config.UI_TEXT_PX)
	v.wheel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.wheel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.wheel_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(v.wheel_label)
	v.mode_label = v.make_label(Config.UI_TEXT_PX)
	v.mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(v.mode_label)
	v.holster = v.mode_label
	v.bar = ProgressBar.new()
	v.bar.min_value = 0.0
	v.bar.max_value = 1.0
	v.bar.show_percentage = false
	v.bar.custom_minimum_size = Vector2(0, 10)
	v.bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.bar.visible = false
	box.add_child(v.bar)
	style_bar(v)
	v.slot_row = HBoxContainer.new()
	v.slot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.slot_row.add_theme_constant_override(&"separation", 6)
	box.add_child(v.slot_row)
	for index: int in 4:
		var slot := VBoxContainer.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mark := GunMark.new()
		mark.custom_minimum_size = Vector2(52, 18)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(mark)
		var count: Label = v.make_label(14)
		slot.add_child(count)
		v.slot_row.add_child(slot)


## Стиль полоски.
func style_bar(v: Node) -> void:
	var background := StyleBoxFlat.new()
	background.bg_color = Config.HUD_BAR_BG_COLOR
	v.bar_fill = StyleBoxFlat.new()
	v.bar_fill.bg_color = Config.UI_NEON
	v.bar.add_theme_stylebox_override(&"background", background)
	v.bar.add_theme_stylebox_override(&"fill", v.bar_fill)


## Четыре слота: силуэт и патроны в стволе и в запасе.
func paint_slots(v: Node, weapon: Node, active: int) -> void:
	if v.slot_row == null:
		return
	for index: int in v.slot_row.get_child_count():
		var slot: VBoxContainer = v.slot_row.get_child(index) as VBoxContainer
		if slot == null or slot.get_child_count() < 2:
			continue
		var mark: Node = slot.get_child(0)
		var count: Label = slot.get_child(1) as Label
		var id: StringName = StringName(weapon.call(&"slot_gun", index))
		var pack := Vector2i(-1, -1)
		if id != &"":
			pack = weapon.call(&"slot_rounds", index)
		mark.kind = v.class_of(id)
		mark.empty = id == &""
		mark.dry = id != &"" and pack.x <= 0
		mark.active = index == active
		mark.queue_redraw()
		count.add_theme_font_size_override(&"font_size", maxi(12, v.font_px - 4))
		if id == &"":
			count.text = "—"
			count.add_theme_color_override(&"font_color", Color(0.45, 0.45, 0.48))
		else:
			count.text = "Патроны: %d/%d" % [pack.x, pack.y]
			count.add_theme_color_override(
				&"font_color",
				Config.HUD_LOSS_COLOR if pack.x <= 0 else Config.HUD_TEXT_COLOR,
			)
