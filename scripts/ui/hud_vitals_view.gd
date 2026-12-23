## Здоровье, пластины, рывок, гранаты, батарея — через ui/widgets, без дублей.
## Вызывает владелец. Ссылка на HUD — аргумент v.
## Док: docs/IMPLEMENTED.md › Оружие
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const HpBar := preload("res://scripts/ui/widgets/hp_bar.gd")
const PlateBar := preload("res://scripts/ui/widgets/plate_bar.gd")


## Собирает жизнь, пластины, полоску рывка и гранаты.
func build(v: Node, panel: Panel) -> void:
	panel.set_meta(&"hud_zone", &"vitals")
	var box: VBoxContainer = v._column(panel)
	v._hp_label = v._make_label(Config.UI_TEXT_PX)
	v._hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(v._hp_label)
	v._hp_bar = HpBar.new()
	v._hp_bar.custom_minimum_size = Vector2(0, 14)
	v._hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v._hp_bar)
	v._armor_bar = PlateBar.new()
	v._armor_bar.custom_minimum_size = Vector2(0, 8)
	v._armor_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v._armor_bar)
	var dodge_name: Label = v._make_label(Config.UI_TEXT_PX)
	dodge_name.text = "Рывок"
	dodge_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(dodge_name)
	v._dodge = ProgressBar.new()
	v._dodge.min_value = 0.0
	v._dodge.max_value = 1.0
	v._dodge.show_percentage = false
	v._dodge.custom_minimum_size = Vector2(0, 8)
	v._dodge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v._dodge.value = 1.0
	var dodge_bg := StyleBoxFlat.new()
	dodge_bg.bg_color = Config.HUD_BAR_BG_COLOR
	v._dodge_fill = StyleBoxFlat.new()
	v._dodge_fill.bg_color = Config.UI_AMBER
	v._dodge.add_theme_stylebox_override(&"background", dodge_bg)
	v._dodge.add_theme_stylebox_override(&"fill", v._dodge_fill)
	box.add_child(v._dodge)
	v._grenade_label = v._make_label(Config.UI_TEXT_PX)
	v._grenade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(v._grenade_label)
	v._scrap_label = v._make_label(Config.UI_TEXT_PX)
	v._scrap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(v._scrap_label)
	v._battery_label = v._make_label(Config.UI_TEXT_PX)
	v._battery_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v._battery_label.visible = false
	box.add_child(v._battery_label)
	v._battery_bar = ProgressBar.new()
	v._battery_bar.min_value = 0.0
	v._battery_bar.max_value = 1.0
	v._battery_bar.show_percentage = false
	v._battery_bar.custom_minimum_size = Vector2(0, 8)
	v._battery_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v._battery_bar.visible = false
	box.add_child(v._battery_bar)
	var melee_name: Label = v._make_label(Config.UI_TEXT_PX)
	melee_name.text = "Рукопашный удар"
	melee_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(melee_name)
	v._melee_bar = ProgressBar.new()
	v._melee_bar.min_value = 0.0
	v._melee_bar.max_value = 1.0
	v._melee_bar.show_percentage = false
	v._melee_bar.custom_minimum_size = Vector2(0, 8)
	v._melee_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v._melee_bar)
