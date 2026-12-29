## Панель ствола: обойма, клик по типу патрона, клетки обоймы.
## Вызывает hud.gd. Ссылка на панели боя — аргумент v.
## Док: docs/IMPLEMENTED.md › Оружие
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")


## Клик по строке вида патрона.
func pick_ammo(v: Node, pool: StringName) -> void:
	if v.weapon != null and is_instance_valid(v.weapon) and v.weapon.has_method(&"select_wheel"):
		v.weapon.call(&"select_wheel", pool)
	v.signature = ""


## Панель ствола: имя, обойма, запас, вид патрона, Средства.
func paint_weapon(
	v: Node,
	weapon: Node,
	gun: StringName,
	mag: int,
	stock: int,
	ap: int,
	fire: int,
	shrap: int,
	scrap: int,
	active: int,
) -> void:
	if weapon == null or v.ammo == null:
		return
	v.weapon_name.text = String(weapon.call(&"hud_name"))
	v.gun_mark.kind = v.class_of(gun)
	v.gun_mark.empty = false
	v.gun_mark.dry = mag == 0
	v.gun_mark.active = true
	v.gun_mark.queue_redraw()
	v.ammo.text = "Патроны: %d/%d" % [mag, stock]
	var rejected: bool = weapon.call(&"reject_active") == true
	v.ammo.add_theme_color_override(
		&"font_color",
		Config.HUD_LOSS_COLOR if rejected or mag == 0 else Config.HUD_TEXT_COLOR,
	)
	var picked: StringName = StringName(weapon.get(&"wheel"))
	var ink: Color = type_ink(gun, picked, ap, fire)
	v.type_label.visible = false
	v.special_label.visible = false
	v.weapon_panel.add_theme_stylebox_override(&"panel", v.flat(ink, 1.0))
	var cap: int = maxi(1, int(weapon.call(&"active_cap")))
	paint_mag(v, mag, cap, ink)
	paint_picks(v, gun, picked, stock, ap, fire, shrap)
	v.wheel_label.visible = true
	v.wheel_label.text = ammo_hint(gun, picked, ap, fire, shrap)
	var rifle: bool = gun == &"rifle"
	v.mode_label.visible = rifle
	if rifle:
		var mode_key: String = Text.key_name(&"fire_mode")
		var mode: StringName = StringName(String(weapon.get(&"fire_mode")))
		v.mode_label.text = "%s — %s" % [
			mode_key if mode_key != "" else "B",
			Text.rifle_mode_name(mode),
		]
	v.scrap_label.text = "Средства: %d" % scrap
	v.paint_slots(weapon, active)


## Клетки обоймы: светлые — патроны, тёмные — пустые места. Их ровно столько, сколько влезает.
func paint_mag(v: Node, filled: int, cap: int, ink: Color) -> void:
	var count: int = maxi(1, cap)
	var loaded: int = clampi(filled, 0, count)
	var width: float = v.cells.size.x if v.cells != null else 0.0
	if width < 24.0 and v.weapon_panel != null:
		width = maxf(24.0, v.weapon_panel.size.x - 28.0)
	var key: String = "%d/%d/%d/%s" % [loaded, count, int(width), ink.to_html()]
	if v.cells == null or key == v.cell_key:
		return
	v.cell_key = key
	for child: Node in v.cells.get_children():
		child.free()
	var gap: float = 3.0
	var min_w: float = 6.0
	var max_w: float = 14.0
	var cols: int = count
	var cell_w: float = max_w
	var rows: int = 1
	while rows < count:
		var span: float = width - gap * float(maxi(0, cols - 1))
		var w: float = span / float(maxi(1, cols))
		if w >= min_w or cols <= 1:
			cell_w = minf(max_w, maxf(min_w, w))
			break
		rows += 1
		cols = int(ceil(float(count) / float(rows)))
	v.cells.columns = maxi(1, cols)
	var cell_h: float = maxf(8.0, float(v.font_px) * 0.55)
	for index: int in count:
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(cell_w, cell_h)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.color = ink if index < loaded else Config.HUD_BAR_BG_COLOR
		v.cells.add_child(cell)


## Три кнопки видов патрона: обычные, бронебойные, огонь.
func paint_picks(
	v: Node,
	id: StringName,
	picked: StringName,
	stock: int,
	ap: int,
	fire: int,
	shrap: int,
) -> void:
	var names: PackedStringArray = [
		"Обычные (FMJ)",
		"Бронебойные (AP)",
		"Зажигательные",
		"Шрапнельная граната",
	]
	var pools: Array[StringName] = [&"fmj", &"ap", &"fire", &"shrap"]
	var counts: Array[int] = [stock, ap, fire, shrap]
	if id == &"launcher":
		names[0] = "Фугасная граната (HE)"
	for index: int in v.ammo_picks.size():
		var button: Button = v.ammo_picks[index]
		var pool: StringName = pools[index]
		var show: bool = (
			(id == &"launcher" and (pool == &"fmj" or pool == &"shrap"))
			or (id != &"launcher" and pool != &"shrap")
		)
		button.visible = show
		if not show:
			continue
		var blocked: bool = id == &"launcher" and pool == &"ap"
		var selected: bool = pool == picked
		var mark: String = "▶ " if selected else "○ "
		if blocked:
			button.text = "%s%s  нет" % [mark, names[index]]
		else:
			button.text = "%s%s  %d" % [mark, names[index], counts[index]]
		button.add_theme_font_size_override(&"font_size", maxi(12, v.font_px - 2))
		var ink: Color = Color(0.62, 0.64, 0.68)
		if selected:
			ink = type_ink(id, pool, 1, 1)
		button.add_theme_color_override(&"font_color", ink)
		button.add_theme_color_override(&"font_hover_color", ink)
		button.add_theme_color_override(&"font_pressed_color", ink)
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color(ink.r, ink.g, ink.b, 0.28) if selected else Color(
			0.08,
			0.09,
			0.12,
			0.9,
		)
		plate.border_color = ink
		plate.set_border_width_all(2 if selected else 1)
		plate.set_corner_radius_all(4)
		plate.content_margin_left = 6.0
		plate.content_margin_right = 6.0
		plate.content_margin_top = 1.0
		plate.content_margin_bottom = 1.0
		button.add_theme_stylebox_override(&"normal", plate)
		button.add_theme_stylebox_override(&"hover", plate)
		button.add_theme_stylebox_override(&"pressed", plate)
		button.add_theme_stylebox_override(&"focus", plate)


## Подсказка, как выбрать вид и чем заряжает R.
func ammo_hint(id: StringName, picked: StringName, ap: int, fire: int, shrap: int = 0) -> String:
	if id != &"launcher" and picked == &"ap" and ap <= 0:
		return "Бронебойных нет. Перезарядка возьмёт FMJ."
	if id != &"launcher" and picked == &"fire" and fire <= 0:
		return "Зажигательных нет. Перезарядка возьмёт FMJ."
	if id == &"launcher" and picked == &"shrap" and shrap <= 0:
		return "Шрапнельных гранат нет. Перезарядка возьмёт HE."
	if id == &"launcher" and picked == &"ap":
		return "У гранатомёта нет AP."
	if picked == &"ap":
		return "Бронебойные (AP)."
	if picked == &"fire":
		return "Зажигательные."
	if picked == &"shrap":
		return "Шрапнельная граната."
	if id == &"launcher":
		return "Фугасная граната (HE)."
	return "Обычные (FMJ)."


## Имя выбранного вида.
func type_name(id: StringName, wheel: StringName, ap: int, fire: int) -> String:
	if id == &"launcher":
		if wheel == &"shrap":
			return "Шрапнельная граната"
		return "Фугасная граната (HE)"
	if wheel == &"fire" and fire > 0:
		return "Зажигательные"
	if wheel == &"ap" and ap > 0:
		return "Бронебойные (AP)"
	return "Обычные (FMJ)"


## Цвет выбранного вида.
func type_ink(id: StringName, wheel: StringName, ap: int, fire: int) -> Color:
	if id == &"launcher":
		if wheel == &"shrap":
			return Color(0.85, 0.75, 0.35)
		return Color(0.45, 0.7, 1.0)
	if wheel == &"fire" and fire > 0:
		return Color(1.0, 0.5, 0.15)
	if wheel == &"ap" and ap > 0:
		return Color(0.95, 0.78, 0.28)
	return Color(0.9, 0.9, 0.92)


## Красит клетки обоймы по буквам.
func paint_cells(v: Node, markup: String) -> void:
	if v.cells == null or markup == v.cell_key:
		return
	v.cell_key = markup
	for child: Node in v.cells.get_children():
		child.free()
	v.cells.visible = markup != ""
	for index: int in markup.length():
		var mark: String = markup.substr(index, 1)
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(8, 14)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if mark == "a":
			cell.color = Config.AP_CELL_COLOR
		elif mark == "r":
			cell.color = Config.RAW_CELL_COLOR
		else:
			cell.color = Config.HUD_BAR_BG_COLOR
		v.cells.add_child(cell)
