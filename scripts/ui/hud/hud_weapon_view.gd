## Панель стволов и патронов: имя, клетки обоймы, виды, слоты.
## Вызывает владелец. Ссылка на HUD — аргумент v.
## Док: docs/IMPLEMENTED.md › Оружие
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Text := preload("res://scripts/data/text_ru.gd")
const GunMark := preload("res://scripts/ui/widgets/gun_mark.gd")


## Собирает панель ствола: имя, клетки обоймы, три вида патрона, слоты.
func build(v: Node, panel: Panel) -> void:
	panel.set_meta(&"hud_zone", &"weapon")
	var box: VBoxContainer = v._column(panel)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	v._gun_mark = GunMark.new()
	v._gun_mark.custom_minimum_size = Vector2(72, 28)
	v._gun_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(v._gun_mark)
	v._weapon_name = v._make_label(Config.UI_TEXT_PX)
	v._weapon_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v._weapon_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(v._weapon_name)
	v._ammo = v._make_label(Config.UI_AMMO_PX)
	v._ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v._tabular(v._ammo)
	box.add_child(v._ammo)
	v._cells = GridContainer.new()
	v._cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v._cells.add_theme_constant_override(&"h_separation", 3)
	v._cells.add_theme_constant_override(&"v_separation", 3)
	v._cells.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(v._cells)
	v._ammo_title = v._make_label(Config.UI_TEXT_PX)
	v._ammo_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v._ammo_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v._ammo_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v._ammo_title.text = Text.action_line(&"wheel_ammo", "Тип патрона")
	box.add_child(v._ammo_title)
	for pool: String in ["fmj", "ap", "fire", "shrap"]:
		var pick := Button.new()
		pick.focus_mode = Control.FOCUS_NONE
		pick.flat = false
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.mouse_filter = Control.MOUSE_FILTER_STOP
		pick.set_meta(&"hud_press", true)
		pick.pressed.connect(Callable(v, &"_pick_ammo").bind(StringName(pool)))
		box.add_child(pick)
		v._ammo_picks.append(pick)
	var types := HBoxContainer.new()
	types.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(types)
	v._type_label = v._make_label(Config.UI_TEXT_PX)
	v._type_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	types.add_child(v._type_label)
	v._special_label = v._make_label(Config.UI_TEXT_PX)
	v._special_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v._special_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	types.add_child(v._special_label)
	v._wheel_label = v._make_label(Config.UI_TEXT_PX)
	v._wheel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v._wheel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v._wheel_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(v._wheel_label)
	v._mode_label = v._make_label(Config.UI_TEXT_PX)
	v._mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(v._mode_label)
	v._holster = v._mode_label
	v._bar = ProgressBar.new()
	v._bar.min_value = 0.0
	v._bar.max_value = 1.0
	v._bar.show_percentage = false
	v._bar.custom_minimum_size = Vector2(0, 10)
	v._bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v._bar.visible = false
	box.add_child(v._bar)
	style_bar(v)
	v._slot_row = HBoxContainer.new()
	v._slot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v._slot_row.add_theme_constant_override(&"separation", 6)
	box.add_child(v._slot_row)
	for index: int in 4:
		var slot := VBoxContainer.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mark := GunMark.new()
		mark.custom_minimum_size = Vector2(52, 18)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(mark)
		var count: Label = v._make_label(14)
		slot.add_child(count)
		v._slot_row.add_child(slot)


## Стиль полоски.
func style_bar(v: Node) -> void:
	var background := StyleBoxFlat.new()
	background.bg_color = Config.HUD_BAR_BG_COLOR
	v._bar_fill = StyleBoxFlat.new()
	v._bar_fill.bg_color = Config.UI_NEON
	v._bar.add_theme_stylebox_override(&"background", background)
	v._bar.add_theme_stylebox_override(&"fill", v._bar_fill)


## Четыре слота: силуэт и патроны в стволе и в запасе.
func paint_slots(v: Node, weapon: Node, active: int) -> void:
	if v._slot_row == null:
		return
	for index: int in v._slot_row.get_child_count():
		var slot: VBoxContainer = v._slot_row.get_child(index) as VBoxContainer
		if slot == null or slot.get_child_count() < 2:
			continue
		var mark: Node = slot.get_child(0)
		var count: Label = slot.get_child(1) as Label
		var id: StringName = StringName(weapon.call(&"slot_gun", index))
		var pack := Vector2i(-1, -1)
		if id != &"":
			pack = weapon.call(&"slot_rounds", index)
		mark.kind = v._class_of(id)
		mark.empty = id == &""
		mark.dry = id != &"" and pack.x <= 0
		mark.active = index == active
		mark.queue_redraw()
		count.add_theme_font_size_override(&"font_size", maxi(12, v._font_px - 4))
		if id == &"":
			count.text = "—"
			count.add_theme_color_override(&"font_color", Color(0.45, 0.45, 0.48))
		else:
			count.text = "Патроны: %d/%d" % [pack.x, pack.y]
			count.add_theme_color_override(
				&"font_color",
				Config.HUD_LOSS_COLOR if pack.x <= 0 else Config.HUD_TEXT_COLOR,
			)
