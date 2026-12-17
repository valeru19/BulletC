## Интерфейс, который считается даже на паузе. Показывает ствол в руках, его патроны и второй ствол.
## Esc ставит дерево на паузу. Этот слой остаётся живым, чтобы поймать повторный Esc.
extends CanvasLayer

const Config := preload("res://scripts/data/config.gd")
const Biomes := preload("res://scripts/data/biomes.gd")

var _weapon_name: Label
var _ammo: Label
var _cells: HBoxContainer
var _cell_key: String = ""
var _ring: HoldRing
var _cross: Crosshair
var _holster: Label
var _hint: Label
var _info: Label
var _bar: ProgressBar
var _popup_host: Control
var _pause_root: Control
var _end_root: Control
var _end_title: Label
var _end_line: Label
var _popups: Array[Dictionary] = []
var _vignette: ColorRect
var _chroma: ColorRect
var _chroma_mat: ShaderMaterial
var _chroma_left: float = 0.0
var _event: Label
var _boss_bar: ProgressBar
var _boss_label: Label
var _arrows: Array[Label] = []
var _tactics: Node


func _ready() -> void:
	add_to_group(&"hud")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = Config.HUD_CANVAS_LAYER
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -Config.HUD_PANEL_WIDTH * 0.5
	box.offset_right = Config.HUD_PANEL_WIDTH * 0.5
	box.offset_top = -Config.HUD_BOTTOM_OFFSET
	box.offset_bottom = -Config.HUD_BOTTOM_MARGIN
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(box)
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.color = Color(0.6, 0.02, 0.02, 0.0)
	root.add_child(_vignette)
	_build_chroma(root)
	_event = _make_label(Config.HUD_INFO_FONT_SIZE)
	_event.visible = false
	_event.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_event.offset_top = 24.0
	_event.offset_bottom = 56.0
	_event.offset_left = -220.0
	_event.offset_right = 220.0
	root.add_child(_event)

	_weapon_name = _make_label(Config.HUD_INFO_FONT_SIZE)
	_ammo = _make_label(Config.HUD_AMMO_FONT_SIZE)
	_holster = _make_label(Config.HUD_INFO_FONT_SIZE)
	_holster.visible = false
	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(Config.HUD_PANEL_WIDTH, Config.HUD_BAR_HEIGHT)
	_bar.visible = false
	_style_bar()
	_hint = _make_label(Config.HUD_INFO_FONT_SIZE)
	_hint.visible = false
	_info = _make_label(Config.HUD_INFO_FONT_SIZE)
	box.add_child(_weapon_name)
	box.add_child(_ammo)
	_cells = HBoxContainer.new()
	_cells.alignment = BoxContainer.ALIGNMENT_CENTER
	_cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cells.add_theme_constant_override(&"separation", 3)
	box.add_child(_cells)
	box.add_child(_holster)
	_ring = HoldRing.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_ring.size = Vector2(44, 44)
	root.add_child(_ring)
	_cross = Crosshair.new()
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_cross.size = Vector2(64, 64)
	_cross.custom_minimum_size = Vector2(64, 64)
	root.add_child(_cross)
	box.add_child(_bar)
	box.add_child(_hint)
	box.add_child(_info)

	_popup_host = Control.new()
	_popup_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_host.anchor_left = 0.5
	_popup_host.anchor_right = 0.5
	_popup_host.anchor_top = 1.0
	_popup_host.anchor_bottom = 1.0
	_popup_host.offset_left = -Config.HUD_PANEL_WIDTH * 0.5
	_popup_host.offset_right = Config.HUD_PANEL_WIDTH * 0.5
	_popup_host.offset_top = -Config.HUD_BOTTOM_OFFSET - Config.HUD_POPUP_RISE
	_popup_host.offset_bottom = -Config.HUD_BOTTOM_OFFSET
	root.add_child(_popup_host)

	_pause_root = _build_pause(root)
	_end_root = _build_end(root)


func popup_reserve(amount: int) -> void:
	if amount == 0:
		return
	var label := _make_label(Config.HUD_POPUP_FONT_SIZE)
	label.text = "+%d" % amount if amount > 0 else str(amount)
	label.custom_minimum_size = Vector2(Config.HUD_PANEL_WIDTH, 0.0)
	var color: Color = Config.HUD_GAIN_COLOR if amount > 0 else Config.HUD_LOSS_COLOR
	label.add_theme_color_override(&"font_color", color)
	label.position = Vector2(0.0, -float(_popups.size()) * Config.HUD_POPUP_STACK)
	_popup_host.add_child(label)
	_popups.append({"label": label, "age": 0.0, "start_y": label.position.y})


func show_end(_victory: bool) -> void:
	_pause_root.visible = false
	_end_root.visible = false


func _unhandled_input(_event: InputEvent) -> void:
	# Паузу ловит оболочка меню, иначе Esc открывает два слоя.
	return


func _process(delta: float) -> void:
	if not get_tree().paused:
		_tick_popups(delta)
		_ease_vignette(delta)
		_ease_chroma(delta)
	_follow_cursor()
	if _cross != null and _cross.marker > 0.0:
		_cross.marker = maxf(0.0, _cross.marker - delta)
		if _cross.marker <= 0.0:
			_cross.marker_rank = 0
		_cross.queue_redraw()
	_refresh()
	_edge_arrows()


func _edge_arrows() -> void:
	if _arrows.is_empty():
		var root := get_child(0) as Control
		if root == null:
			return
		for _index: int in Config.EDGE_ARROW_COUNT:
			var arrow := Label.new()
			arrow.text = ">"
			arrow.add_theme_font_size_override(&"font_size", 28)
			arrow.add_theme_color_override(&"font_color", Config.TELEGRAPH_LINE)
			arrow.visible = false
			arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(arrow)
			_arrows.append(arrow)
	if _tactics == null or not is_instance_valid(_tactics):
		_tactics = get_tree().get_first_node_in_group(&"tactics")
	if _tactics == null:
		for arrow: Label in _arrows:
			arrow.visible = false
		return
	var marks: Array = []
	marks.append_array(_tactics.call(&"marked", &"sniper"))
	marks.append_array(_tactics.call(&"marked", &"grenadier"))
	var boss: Variant = _tactics.call(&"boss_body")
	if boss is Node3D:
		marks.append(boss)
	var camera := get_viewport().get_camera_3d()
	var size := get_viewport().get_visible_rect().size
	var used := 0
	for body: Variant in marks:
		if used >= _arrows.size() or camera == null or not (body is Node3D):
			break
		var node := body as Node3D
		var screen := camera.unproject_position(node.global_position)
		var behind := camera.is_position_behind(node.global_position)
		var inside := not behind and screen.x >= 0.0 and screen.y >= 0.0 and screen.x <= size.x and screen.y <= size.y
		var arrow := _arrows[used]
		used += 1
		if inside:
			arrow.visible = false
			continue
		var point := screen
		if behind:
			point = size - screen
		var margin := Config.EDGE_ARROW_MARGIN
		point.x = clampf(point.x, margin, size.x - margin)
		point.y = clampf(point.y, margin, size.y - margin)
		arrow.position = point
		arrow.visible = true
	for index: int in range(used, _arrows.size()):
		_arrows[index].visible = false


func pulse_damage() -> void:
	if _vignette != null:
		var tint := _vignette.color
		tint.a = maxf(tint.a, Config.VIGNETTE_ALPHA)
		_vignette.color = tint


func flash_chroma() -> void:
	_chroma_left = 0.28


func _ease_vignette(delta: float) -> void:
	if _vignette == null:
		return
	var ratio := 1.0
	var player := _first_in_group(&"player")
	if player != null and player.has_method(&"max_hp"):
		var cap := int(player.call(&"max_hp"))
		if cap > 0:
			ratio = clampf(float(player.get(&"hp")) / float(cap), 0.0, 1.0)
	var floor_alpha := (1.0 - ratio) * 0.7
	var tint := _vignette.color
	tint.a = move_toward(tint.a, floor_alpha, delta)
	_vignette.color = tint


func _ease_chroma(delta: float) -> void:
	if _chroma_mat == null:
		return
	if _chroma_left > 0.0:
		_chroma_left = maxf(0.0, _chroma_left - delta)
	_chroma_mat.set_shader_parameter(&"amount", _chroma_left / 0.28)


func _build_chroma(root: Control) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_chroma = ColorRect.new()
	_chroma.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chroma.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; uniform sampler2D screen_tex : hint_screen_texture, filter_linear; uniform float amount = 0.0; void fragment() { vec2 uv = SCREEN_UV; float shift = amount * 0.008; float r = texture(screen_tex, uv + vec2(shift, 0.0)).r; float g = texture(screen_tex, uv).g; float b = texture(screen_tex, uv - vec2(shift, 0.0)).b; COLOR = vec4(r, g, b, amount); }"
	_chroma_mat = ShaderMaterial.new()
	_chroma_mat.shader = shader
	_chroma.material = _chroma_mat
	root.add_child(_chroma)


func show_event(text: String) -> void:
	_event.text = text
	_event.visible = text != ""


func _refresh() -> void:
	var weapon := _first_in_group(&"weapon")
	var player := _first_in_group(&"player")
	if weapon == null:
		_weapon_name.text = ""
		_ammo.text = "— / —"
		_holster.visible = false
		_bar.visible = false
		_hint.visible = false
		_paint_cells("")
		if _ring != null:
			_ring.ratio = 0.0
			_ring.queue_redraw()
	else:
		_weapon_name.text = String(weapon.call(&"hud_name"))
		var name_color: Color = weapon.call(&"gun_color") as Color
		_weapon_name.add_theme_color_override(&"font_color", name_color)
		_ammo.text = String(weapon.call(&"hud_ammo"))
		if player != null:
			_ammo.text += "    Гранаты %d" % int(player.get(&"grenades"))
		_ammo.text += "    Скрап %d" % int(weapon.get(&"scrap"))
		var other := String(weapon.call(&"hud_other"))
		_holster.visible = other != ""
		_holster.text = other
		var reloading: bool = bool(weapon.call("is_reloading"))
		_bar.visible = reloading
		_bar.value = float(weapon.call("reload_ratio"))
		var ammo_color: Color = Config.HUD_TEXT_COLOR
		if bool(weapon.call(&"reject_active")):
			ammo_color = Config.HUD_LOSS_COLOR
		elif reloading:
			ammo_color = Config.PLAYER_RELOAD_COLOR
		_ammo.add_theme_color_override(&"font_color", ammo_color)
		_paint_cells(String(weapon.call(&"mag_markup")))
		if _ring != null:
			_ring.ratio = float(weapon.call(&"hold_ratio"))
			_ring.queue_redraw()
		if _cross != null:
			_cross.spread = float(weapon.call(&"spread_ratio"))
			_cross.drawing = bool(weapon.call(&"drawing"))
			_cross.queue_redraw()
		var hint := String(weapon.call(&"hud_hint"))
		if bool(weapon.call(&"drawing")):
			hint = "Достаю    " + hint
		var board := _first_in_group(&"loadout")
		if board != null and String(board.get("gadget")) != "":
			hint += "    Q — %s" % _gadget_name(StringName(String(board.get("gadget"))))
		_hint.visible = hint != ""
		_hint.text = hint
	var hp: int = Config.PLAYER_MAX_HP
	if player != null:
		hp = int(player.get("hp"))
	var wave_text := "—"
	var enemies: int = 0
	var waves := _first_in_group(&"waves")
	if waves != null:
		wave_text = str(int(waves.get("wave")))
		enemies = int(waves.call("remaining"))
	var mood := ""
	var flow := _first_in_group(&"flow")
	if flow != null and flow.get("run_map") != null:
		mood = "    " + Biomes.mood(int(flow.call(&"current_biome")))
		if flow.get("mode") != &"run" or flow.get("difficulty") != &"normal" or not (flow.get("mutators") as Array).is_empty():
			mood += "    " + String(flow.call(&"rules_line"))
	_info.text = "HP %d    Волна %s    Враги %d%s" % [hp, wave_text, enemies, mood]
	_show_boss()


func _show_boss() -> void:
	if _boss_bar == null:
		_boss_label = Label.new()
		_boss_label.position = Vector2(420, 18)
		_boss_label.add_theme_font_size_override(&"font_size", 18)
		_boss_label.add_theme_color_override(&"font_color", Config.UI_AMBER)
		add_child(_boss_label)
		_boss_bar = ProgressBar.new()
		_boss_bar.position = Vector2(420, 46)
		_boss_bar.size = Vector2(440, 16)
		_boss_bar.show_percentage = false
		add_child(_boss_bar)
	var bosses := get_tree().get_nodes_in_group(&"bosses")
	var alive: Node = null
	for node in bosses:
		if int(node.get("hp")) > 0:
			alive = node
			break
	_boss_label.visible = alive != null
	_boss_bar.visible = alive != null
	if alive == null:
		return
	var cap := maxi(1, int(alive.get("_max_hp")))
	_boss_bar.max_value = cap
	_boss_bar.value = int(alive.get("hp"))
	_boss_label.text = "%s   %d / %d   фаза %d" % [String(alive.get("title")), int(alive.get("hp")), cap, int(alive.get("phase"))]


func _gadget_name(id: StringName) -> String:
	match id:
		&"grenade":
			return "граната"
		&"mine":
			return "мина"
		&"turret":
			return "турель"
		&"medkit":
			return "аптечка"
	return "гаджет"


func _tick_popups(delta: float) -> void:
	var alive: Array[Dictionary] = []
	for entry: Dictionary in _popups:
		var label := entry["label"] as Label
		if label == null:
			continue
		var age: float = float(entry["age"]) + delta
		if age >= Config.HUD_POPUP_LIFETIME:
			label.queue_free()
			continue
		var ratio: float = age / Config.HUD_POPUP_LIFETIME
		label.position.y = float(entry["start_y"]) - Config.HUD_POPUP_RISE * ratio
		label.modulate.a = 1.0 - ratio
		entry["age"] = age
		alive.append(entry)
	_popups = alive


func _style_bar() -> void:
	var background := StyleBoxFlat.new()
	background.bg_color = Config.HUD_BAR_BG_COLOR
	var fill := StyleBoxFlat.new()
	fill.bg_color = Config.PLAYER_RELOAD_COLOR
	_bar.add_theme_stylebox_override(&"background", background)
	_bar.add_theme_stylebox_override(&"fill", fill)


func _build_pause(parent: Node) -> Control:
	var overlay := _dim_overlay(parent)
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
	var title := _make_label(Config.HUD_PAUSE_FONT_SIZE)
	title.text = "Пауза"
	var hint := _make_label(Config.HUD_INFO_FONT_SIZE)
	hint.text = "Esc — продолжить"
	box.add_child(title)
	box.add_child(hint)
	return overlay


func _build_end(parent: Node) -> Control:
	var overlay := _dim_overlay(parent)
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
	_end_title = _make_label(Config.HUD_END_FONT_SIZE)
	_end_line = _make_label(Config.HUD_INFO_FONT_SIZE)
	box.add_child(_end_title)
	box.add_child(_end_line)
	var restart := Button.new()
	restart.text = "Заново"
	restart.custom_minimum_size = Vector2(
		Config.HUD_END_PANEL_WIDTH - Config.SHOP_PANEL_PADDING * 2.0,
		Config.SHOP_BUTTON_HEIGHT
	)
	restart.pressed.connect(_on_restart)
	box.add_child(restart)
	return overlay


func _dim_overlay(parent: Node) -> Control:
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


func mark_hit(kind: StringName) -> void:
	if _cross == null:
		return
	var rank := 1
	if kind == &"ap":
		rank = 2
	elif kind == &"kill":
		rank = 3
	if _cross.marker > 0.0 and rank < _cross.marker_rank:
		return
	_cross.marker = 0.12
	_cross.marker_rank = rank
	if kind == &"kill":
		_cross.marker_color = Color(1.0, 0.25, 0.22)
	elif kind == &"ap":
		_cross.marker_color = Color(1.0, 0.82, 0.25)
	else:
		_cross.marker_color = Color.WHITE
	_cross.queue_redraw()


func _follow_cursor() -> void:
	var mouse := get_viewport().get_mouse_position()
	if _ring != null:
		_ring.position = mouse - Vector2(22, 22)
	if _cross != null:
		_cross.position = mouse - _cross.size * 0.5


func _on_restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", Config.HUD_TEXT_COLOR)
	return label


func _first_in_group(group_name: StringName) -> Node:
	var nodes := get_tree().get_nodes_in_group(group_name)
	if nodes.is_empty():
		return null
	return nodes[0]


func _paint_cells(markup: String) -> void:
	if _cells == null or markup == _cell_key:
		return
	_cell_key = markup
	for child in _cells.get_children():
		child.free()
	_cells.visible = markup != ""
	for index: int in markup.length():
		var mark := markup.substr(index, 1)
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(8, 14)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if mark == "a":
			cell.color = Config.AP_CELL_COLOR
		elif mark == "r":
			cell.color = Config.RAW_CELL_COLOR
		else:
			cell.color = Config.HUD_BAR_BG_COLOR
		_cells.add_child(cell)


class HoldRing extends Control:
	var ratio: float = 0.0

	func _draw() -> void:
		if ratio <= 0.0:
			return
		draw_arc(size * 0.5, 16.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 28, Color(0.95, 0.78, 0.28), 3.0)


class Crosshair extends Control:
	var spread: float = 0.0
	var drawing: bool = false
	var marker: float = 0.0
	var marker_rank: int = 0
	var marker_color: Color = Color.WHITE

	func _draw() -> void:
		var center := size * 0.5
		var gap := 5.0 + spread * 16.0
		var ink := Color(0.25, 1.0, 0.86, 0.92)
		draw_line(center + Vector2(-gap - 8.0, 0.0), center + Vector2(-gap, 0.0), ink, 2.0)
		draw_line(center + Vector2(gap, 0.0), center + Vector2(gap + 8.0, 0.0), ink, 2.0)
		draw_line(center + Vector2(0.0, -gap - 8.0), center + Vector2(0.0, -gap), ink, 2.0)
		draw_line(center + Vector2(0.0, gap), center + Vector2(0.0, gap + 8.0), ink, 2.0)
		draw_arc(center, 3.0 + spread * 12.0, 0.0, TAU, 24, ink, 1.2)
		if drawing:
			draw_arc(center, 18.0, -PI * 0.5, PI, 20, Color(0.95, 0.95, 0.95, 0.85), 2.0)
		if marker > 0.0:
			draw_circle(center, 4.0, marker_color)
