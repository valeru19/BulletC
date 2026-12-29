## Собирает панель жизни: здоровье, броня, рывок, гранаты, батарея, удар.
## Вызывает hud_view.gd. Ссылка на панели боя — аргумент v. Виджеты — ui/widgets/.
## Док: docs/IMPLEMENTED.md › Оружие
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает hp_bar.gd.
const HpBar := preload("res://scripts/ui/widgets/hp_bar.gd")
## Подключает plate_bar.gd.
const PlateBar := preload("res://scripts/ui/widgets/plate_bar.gd")


## Собирает жизнь, броню, полоску рывка и гранаты.
func build(v: Node, panel: Panel) -> void:
	panel.set_meta(&"hud_zone", &"vitals")
	var box: VBoxContainer = v.column(panel)
	v.hp_label = v.make_label(Config.UI_TEXT_PX)
	v.hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(v.hp_label)
	v.armor_label = v.make_label(Config.UI_TEXT_PX)
	v.armor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(v.armor_label)
	v.kit_label = v.make_label(Config.UI_TEXT_PX)
	v.kit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(v.kit_label)
	v.hp_bar = HpBar.new()
	v.hp_bar.custom_minimum_size = Vector2(0, 14)
	v.hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v.hp_bar)
	v.armor_bar = PlateBar.new()
	v.armor_bar.custom_minimum_size = Vector2(0, 12)
	v.armor_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v.armor_bar)
	var dodge_name: Label = v.make_label(Config.UI_TEXT_PX)
	dodge_name.text = "Рывок"
	dodge_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(dodge_name)
	v.dodge = ProgressBar.new()
	v.dodge.min_value = 0.0
	v.dodge.max_value = 1.0
	v.dodge.show_percentage = false
	v.dodge.custom_minimum_size = Vector2(0, 8)
	v.dodge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.dodge.value = 1.0
	var dodge_bg := StyleBoxFlat.new()
	dodge_bg.bg_color = Config.HUD_BAR_BG_COLOR
	v.dodge_fill = StyleBoxFlat.new()
	v.dodge_fill.bg_color = Config.UI_AMBER
	v.dodge.add_theme_stylebox_override(&"background", dodge_bg)
	v.dodge.add_theme_stylebox_override(&"fill", v.dodge_fill)
	box.add_child(v.dodge)
	v.grenade_label = v.make_label(Config.UI_TEXT_PX)
	v.grenade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(v.grenade_label)
	v.scrap_label = v.make_label(Config.UI_TEXT_PX)
	v.scrap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(v.scrap_label)
	v.battery_label = v.make_label(Config.UI_TEXT_PX)
	v.battery_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.battery_label.visible = false
	box.add_child(v.battery_label)
	v.battery_bar = ProgressBar.new()
	v.battery_bar.min_value = 0.0
	v.battery_bar.max_value = 1.0
	v.battery_bar.show_percentage = false
	v.battery_bar.custom_minimum_size = Vector2(0, 8)
	v.battery_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.battery_bar.visible = false
	box.add_child(v.battery_bar)
	var melee_name: Label = v.make_label(Config.UI_TEXT_PX)
	melee_name.text = "Рукопашный удар"
	melee_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(melee_name)
	v.melee_bar = ProgressBar.new()
	v.melee_bar.min_value = 0.0
	v.melee_bar.max_value = 1.0
	v.melee_bar.show_percentage = false
	v.melee_bar.custom_minimum_size = Vector2(0, 8)
	v.melee_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v.melee_bar)
