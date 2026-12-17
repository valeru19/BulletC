## Интерфейс, который считается даже на паузе. Показывает ствол в руках, его патроны и второй ствол.
## Esc ставит дерево на паузу. Этот слой остаётся живым, чтобы поймать повторный Esc.
extends CanvasLayer

const Config := preload("res://scripts/data/config.gd")
const Biomes := preload("res://scripts/data/biomes.gd")
const Text := preload("res://scripts/data/text_ru.gd")

var _weapon_name: Label
var _ammo: Label
var _cells: GridContainer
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
var _weapon: Node
var _player: Node
var _waves: Node
var _flow: Node
var _bus: Node
var _user_scale: float = 1.0
var _weapon_right: bool = true
var _panel_alpha: float = 0.62
var _hint_mode: String = "auto"
var _placed: Vector2 = Vector2.ZERO
var _banner_host: Panel
var _banner_box: VBoxContainer
var _status_panel: Panel
var _weapon_panel: Panel
var _vitals_panel: Panel
var _hints_panel: Panel
var _hint_chip: Label
var _hint_body: VBoxContainer
var _hint_close: Button
var _hint_px: int = 14
var _status_label: Label
var _hp_bar: HpBar
var _armor_bar: PlateBar
var _loadout: Node
var _hp_label: Label
var _dodge: HoldRing
var _melee_bar: ProgressBar
var _grenade_label: Label
var _scrap_label: Label
var _mag_label: Label
var _type_label: Label
var _special_label: Label
var _mode_label: Label
var _ammo_title: Label
var _wheel_label: Label
var _ammo_picks: Array[Button] = []
var _slot_row: HBoxContainer
var _gun_mark: GunMark
var _banners: Array[Dictionary] = []
var _banner_nodes: Array[Label] = []
var _seen_room: int = -999
var _hp_flash: float = 0.0
var _dirty: bool = true
var _view_size: Vector2 = Vector2.ZERO
var _font_px: int = 18
var _ammo_px: int = 32
var _boss: Node
var _boss_scan: float = 0.0
var _pulse: float = 0.0
var _fade: float = 1.0
var _signature: String = ""
var _rooms_lock: int = -1
var _bar_fill: StyleBoxFlat


func _ready() -> void:
	add_to_group(&"hud")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = Config.HUD_CANVAS_LAYER
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.color = Color(0.6, 0.02, 0.02, 0.0)
	root.add_child(_vignette)
	_build_chroma(root)
	_banner_host = Panel.new()
	_banner_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_host.add_theme_stylebox_override(&"panel", _flat(Color(0.25, 0.95, 1.0, 0.35)))
	root.add_child(_banner_host)
	_banner_box = VBoxContainer.new()
	_banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_banner_box.offset_left = 10.0
	_banner_box.offset_top = 6.0
	_banner_box.offset_right = -10.0
	_banner_box.offset_bottom = -6.0
	_banner_box.add_theme_constant_override(&"separation", 4)
	_banner_host.add_child(_banner_box)
	_event = _make_label(Config.UI_TEXT_PX)
	_event.visible = false
	_status_panel = _panel()
	_status_label = _make_label(Config.UI_TEXT_PX)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var status_box := _column(_status_panel)
	status_box.add_child(_status_label)
	root.add_child(_status_panel)
	_weapon_panel = _panel()
	root.add_child(_weapon_panel)
	_build_weapon(_weapon_panel)
	_vitals_panel = _panel()
	root.add_child(_vitals_panel)
	_build_vitals(_vitals_panel)
	_hints_panel = _panel()
	root.add_child(_hints_panel)
	_build_hints(_hints_panel)
	_status_meta()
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
	_load_ui_settings()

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
	_ensure_nodes()
	if _rooms_lock < 0:
		var view := get_viewport().get_visible_rect().size
		if view != _view_size:
			_view_size = view
			apply_layout(view)
	_fit_side()
	_tick_banners(delta)
	_tick_live(delta)
	_refresh_text()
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
	_hp_flash = 0.25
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
	var player: Node = _player if _player != null and is_instance_valid(_player) else null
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
	if text == "":
		_banners.clear()
		_sync_banners()
		return
	if not _banners.is_empty() and String(_banners.back()["text"]) == text:
		return
	if _banners.size() >= 2:
		_banners.pop_front()
	_banners.append({"text": text, "age": 0.0})
	_sync_banners()


func apply_ui(data: Dictionary) -> void:
	_user_scale = clampf(float(data.get("ui_scale", 1.0)), Config.UI_SCALE_MIN, Config.UI_SCALE_MAX)
	_weapon_right = String(data.get("weapon_side", "right")) != "left"
	_panel_alpha = clampf(float(data.get("panel_alpha", Config.UI_PANEL_ALPHA)), 0.3, 1.0)
	_fade = _panel_alpha
	var mode := String(data.get("hints", "auto"))
	_hint_mode = mode if mode == "on" or mode == "off" or mode == "auto" else "auto"
	_view_size = Vector2.ZERO
	_signature = ""


func toggle_hints() -> void:
	_hint_mode = "off" if _hint_mode == "on" else "on"
	_persist_hints()
	_note_shell()
	_view_size = Vector2.ZERO
	_signature = ""


func hide_hints() -> void:
	_hint_mode = "off"
	_persist_hints()
	_note_shell()
	_view_size = Vector2.ZERO
	_signature = ""


func _note_shell() -> void:
	var shell := get_tree().get_first_node_in_group(&"shell")
	if shell != null and shell.has_method(&"note_hints"):
		shell.call(&"note_hints", _hint_mode)


func preview(view: Vector2, user_scale: float, mode: String, weapon_right: bool) -> void:
	_user_scale = user_scale
	_hint_mode = mode
	_weapon_right = weapon_right
	_rooms_lock = 0 if mode == "auto" else 9
	_view_size = view
	apply_layout(view)


static func measure(view: Vector2, user_scale: float, hint_state: int, weapon_right: bool) -> Dictionary:
	var scale := view.y / Config.UI_BASE_HEIGHT * user_scale
	var margin := maxf(Config.UI_SAFE_MIN, view.y * Config.UI_SAFE_MARGIN)
	var gap := maxf(8.0, 8.0 * scale)
	var font := int(round(float(Config.UI_TEXT_PX) * scale))
	if view.y >= Config.UI_BASE_HEIGHT and user_scale >= 1.0:
		font = maxi(font, Config.UI_TEXT_PX)
	font = maxi(font, 14)
	var ammo := int(round(float(Config.UI_AMMO_PX) * scale))
	if view.y >= Config.UI_BASE_HEIGHT and user_scale >= 1.0:
		ammo = maxi(ammo, Config.UI_AMMO_PX)
	ammo = maxi(ammo, 20)
	var side := minf(360.0 * maxf(scale, 0.75), view.x * 0.28 - margin)
	var outer := view.x * 0.30 - margin - gap
	side = minf(side, outer)
	side = maxf(side, 128.0)
	var status := Rect2(margin, margin, minf(side, 280.0 * maxf(scale, 0.75)), float(font) * 4.8 + 28.0)
	var banner_left := status.end.x + gap
	var banner_w := minf(view.x * 0.60, view.x - margin - banner_left)
	banner_w = maxf(80.0, banner_w)
	var banner := Rect2(banner_left, margin, banner_w, float(font) * 2.8 + 16.0)
	var weapon_h := float(ammo) * 1.8 + float(font) * 16.6 + 108.0
	var vitals_h := float(font) * 5.4 + 78.0
	var hint_font := maxi(12, font - 4)
	var hints_h := (float(hint_font) + 4.0) * 8.0 + 30.0
	if hint_state == 1:
		hints_h = float(hint_font) * 2.2 + 16.0
	var weapon := Rect2(view.x - margin - side, view.y - margin - weapon_h, side, weapon_h)
	var vitals := Rect2(margin, view.y - margin - vitals_h, side, vitals_h)
	if not weapon_right:
		weapon.position.x = margin
		vitals.position.x = view.x - margin - side
	var hints := Rect2()
	if hint_state != 0:
		var hint_w := minf(side * 0.86, view.x * 0.20)
		hints = Rect2(vitals.position.x, vitals.position.y - gap - hints_h, hint_w, hints_h)
		var ceiling := status.end.y + gap
		if hints.position.y < ceiling:
			hints.size.y = maxf(float(font) * 2.0, hints.end.y - ceiling)
			hints.position.y = ceiling
	var boss := Rect2(banner.position.x, banner.end.y + gap, minf(banner.size.x, 460.0 * maxf(scale, 0.75)), float(font) * 2.4)
	var center := Rect2(view.x * 0.30, view.y * 0.62, view.x * 0.40, view.y - margin - view.y * 0.62)
	return {
		"status": status,
		"banner": banner,
		"weapon": weapon,
		"vitals": vitals,
		"hints": hints,
		"boss": boss,
		"center": center,
		"margin": margin,
		"font": font,
		"ammo": ammo,
		"scale": scale,
	}


func _load_ui_settings() -> void:
	_ensure_boss()
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null and flow.has_method(&"load_settings"):
		apply_ui(flow.call(&"load_settings"))
	elif is_inside_tree():
		apply_layout(get_viewport().get_visible_rect().size)


func _persist_hints() -> void:
	var flow: Node = _flow if _flow != null and is_instance_valid(_flow) else null
	if flow == null:
		flow = get_tree().get_first_node_in_group(&"flow")
	if flow == null or not flow.has_method(&"load_settings"):
		return
	var data: Dictionary = flow.call(&"load_settings")
	data["hints"] = _hint_mode
	data["ui_scale"] = _user_scale
	data["weapon_side"] = "right" if _weapon_right else "left"
	data["panel_alpha"] = _panel_alpha
	flow.call(&"store_settings", data)


func _panel() -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.clip_contents = true
	panel.add_theme_stylebox_override(&"panel", _flat(Color(0.25, 0.95, 1.0, 0.55)))
	return panel


func _flat(border: Color, alpha: float = Config.UI_PANEL_ALPHA) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.04, 0.05, 0.07, alpha)
	box.border_color = border
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	return box


func _column(panel: Control) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 10.0
	box.offset_top = 8.0
	box.offset_right = -10.0
	box.offset_bottom = -8.0
	box.add_theme_constant_override(&"separation", 4)
	panel.add_child(box)
	return box


func _build_weapon(panel: Panel) -> void:
	panel.set_meta(&"hud_zone", &"weapon")
	var box := _column(panel)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	_gun_mark = GunMark.new()
	_gun_mark.custom_minimum_size = Vector2(72, 28)
	_gun_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_gun_mark)
	_weapon_name = _make_label(Config.UI_TEXT_PX)
	_weapon_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_weapon_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_weapon_name)
	_ammo = _make_label(Config.UI_AMMO_PX)
	_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_tabular(_ammo)
	box.add_child(_ammo)
	_cells = GridContainer.new()
	_cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cells.add_theme_constant_override(&"h_separation", 3)
	_cells.add_theme_constant_override(&"v_separation", 3)
	_cells.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_cells)
	_ammo_title = _make_label(Config.UI_TEXT_PX)
	_ammo_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_ammo_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ammo_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ammo_title.text = "Вид патрона: клик, X, колесо"
	box.add_child(_ammo_title)
	for pool: String in ["fmj", "ap", "fire"]:
		var pick := Button.new()
		pick.focus_mode = Control.FOCUS_NONE
		pick.flat = false
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.mouse_filter = Control.MOUSE_FILTER_STOP
		pick.set_meta(&"hud_press", true)
		pick.pressed.connect(_pick_ammo.bind(StringName(pool)))
		box.add_child(pick)
		_ammo_picks.append(pick)
	var types := HBoxContainer.new()
	types.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(types)
	_type_label = _make_label(Config.UI_TEXT_PX)
	_type_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	types.add_child(_type_label)
	_special_label = _make_label(Config.UI_TEXT_PX)
	_special_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_special_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	types.add_child(_special_label)
	_wheel_label = _make_label(Config.UI_TEXT_PX)
	_wheel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_wheel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wheel_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_wheel_label)
	_mode_label = _make_label(Config.UI_TEXT_PX)
	_mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_mode_label)
	_holster = _mode_label
	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 10)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.visible = false
	box.add_child(_bar)
	_style_bar()
	_slot_row = HBoxContainer.new()
	_slot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_row.add_theme_constant_override(&"separation", 6)
	box.add_child(_slot_row)
	for index: int in 3:
		var slot := VBoxContainer.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mark := GunMark.new()
		mark.custom_minimum_size = Vector2(52, 18)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(mark)
		var count := _make_label(14)
		slot.add_child(count)
		_slot_row.add_child(slot)


func _build_vitals(panel: Panel) -> void:
	panel.set_meta(&"hud_zone", &"vitals")
	var box := _column(panel)
	_hp_label = _make_label(Config.UI_TEXT_PX)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_hp_label)
	_hp_bar = HpBar.new()
	_hp_bar.custom_minimum_size = Vector2(0, 14)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_hp_bar)
	_armor_bar = PlateBar.new()
	_armor_bar.custom_minimum_size = Vector2(0, 8)
	_armor_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_armor_bar)
	var dodge_row := HBoxContainer.new()
	dodge_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(dodge_row)
	_dodge = HoldRing.new()
	_dodge.custom_minimum_size = Vector2(28, 28)
	_dodge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dodge_row.add_child(_dodge)
	var dodge_name := _make_label(Config.UI_TEXT_PX)
	dodge_name.text = "Кувырок"
	dodge_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	dodge_row.add_child(dodge_name)
	_grenade_label = _make_label(Config.UI_TEXT_PX)
	_grenade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_grenade_label)
	_scrap_label = _make_label(Config.UI_TEXT_PX)
	_scrap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_scrap_label)
	var melee_name := _make_label(Config.UI_TEXT_PX)
	melee_name.text = "Удар"
	melee_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(melee_name)
	_melee_bar = ProgressBar.new()
	_melee_bar.min_value = 0.0
	_melee_bar.max_value = 1.0
	_melee_bar.show_percentage = false
	_melee_bar.custom_minimum_size = Vector2(0, 8)
	_melee_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_melee_bar)


func _build_hints(panel: Panel) -> void:
	panel.set_meta(&"hud_zone", &"hints")
	var box := _column(panel)
	box.add_theme_constant_override(&"separation", 2)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override(&"separation", 6)
	box.add_child(head)
	_hint_chip = _make_label(Config.UI_TEXT_PX)
	_hint_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hint_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_hint_chip)
	_hint = _hint_chip
	_hint_close = Button.new()
	_hint_close.text = "Скрыть"
	_hint_close.focus_mode = Control.FOCUS_NONE
	_hint_close.flat = true
	_hint_close.mouse_filter = Control.MOUSE_FILTER_STOP
	_hint_close.set_meta(&"hud_press", true)
	_hint_close.custom_minimum_size = Vector2(68, 22)
	_hint_close.pressed.connect(hide_hints)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.1, 0.12, 0.16, 0.95)
	plate.border_color = Config.UI_NEON
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(6)
	plate.content_margin_left = 8.0
	plate.content_margin_right = 8.0
	plate.content_margin_top = 1.0
	plate.content_margin_bottom = 1.0
	_hint_close.add_theme_stylebox_override(&"normal", plate)
	_hint_close.add_theme_stylebox_override(&"hover", plate)
	_hint_close.add_theme_stylebox_override(&"pressed", plate)
	_hint_close.add_theme_color_override(&"font_color", Config.UI_NEON)
	head.add_child(_hint_close)
	_hint_body = VBoxContainer.new()
	_hint_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_body.add_theme_constant_override(&"separation", 1)
	box.add_child(_hint_body)


func _status_meta() -> void:
	_status_panel.set_meta(&"hud_zone", &"status")
	_banner_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_host.set_meta(&"hud_zone", &"banner")
	_info = _status_label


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
	_bar_fill = StyleBoxFlat.new()
	_bar_fill.bg_color = Config.UI_NEON
	_bar.add_theme_stylebox_override(&"background", background)
	_bar.add_theme_stylebox_override(&"fill", _bar_fill)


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


func apply_layout(view: Vector2) -> void:
	if _status_panel == null or view.x < 8.0 or view.y < 8.0:
		return
	var state := _hint_state()
	var box := measure(view, _user_scale, state, _weapon_right)
	_font_px = int(box["font"])
	_ammo_px = int(box["ammo"])
	_place(_status_panel, box["status"])
	_place(_banner_host, box["banner"])
	_place(_weapon_panel, box["weapon"])
	_place(_vitals_panel, box["vitals"])
	var hints: Rect2 = box["hints"]
	_hints_panel.visible = state != 0
	_hint_body.visible = state == 2
	_hint_chip.visible = state == 1
	_hint_px = maxi(12, _font_px - 4)
	if _hint_close != null:
		_hint_close.visible = state != 0
		_hint_close.add_theme_font_size_override(&"font_size", _hint_px)
	if state != 0:
		_place(_hints_panel, hints)
	if _boss_bar != null:
		var boss: Rect2 = box["boss"]
		_boss_label.position = boss.position
		_boss_label.size = Vector2(boss.size.x, float(_font_px) + 6.0)
		_boss_bar.position = Vector2(boss.position.x, boss.position.y + float(_font_px) + 6.0)
		_boss_bar.size = Vector2(boss.size.x, 12.0)
	if _popup_host != null:
		var weapon: Rect2 = box["weapon"]
		_popup_host.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_popup_host.offset_left = 0.0
		_popup_host.offset_top = 0.0
		_popup_host.offset_right = 0.0
		_popup_host.offset_bottom = 0.0
		_popup_host.position = weapon.position + Vector2(0.0, -34.0)
		_popup_host.size = Vector2(weapon.size.x, 30.0)
	_apply_fonts()
	_fill_hints()
	_fit_side()
	_signature = ""


func _fit_side() -> void:
	if _vitals_panel == null or _status_panel == null or _vitals_panel.size.y < 8.0:
		return
	var scale := 1.0
	if _view_size.y > 1.0:
		scale = _view_size.y / Config.UI_BASE_HEIGHT * _user_scale
	var gap := maxf(8.0, 8.0 * scale)
	var bottom := _vitals_panel.position.y + _vitals_panel.size.y
	var ceiling := _status_panel.position.y + _status_panel.size.y + gap
	var vitals_need := _panel_need(_vitals_panel)
	var vitals_h := minf(vitals_need, maxf(24.0, bottom - ceiling))
	_vitals_panel.position.y = bottom - vitals_h
	_vitals_panel.size.y = vitals_h
	if not _hints_panel.visible:
		return
	var room_bottom := _vitals_panel.position.y - gap
	var room := room_bottom - ceiling
	if room < 20.0:
		return
	var hints_h := minf(_panel_need(_hints_panel), room)
	_hints_panel.position.y = room_bottom - hints_h
	_hints_panel.size.y = hints_h


func _panel_need(panel: Control) -> float:
	if panel.get_child_count() == 0:
		return panel.size.y
	var column := panel.get_child(0) as Control
	if column == null:
		return panel.size.y
	var inner := column.get_combined_minimum_size().y
	if inner < 8.0:
		return panel.size.y
	return inner + 16.0


func _place(control: Control, rect: Rect2) -> void:
	control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	control.anchor_right = 0.0
	control.anchor_bottom = 0.0
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0
	control.position = rect.position
	control.size = rect.size


func _hint_state() -> int:
	if _hint_mode == "off":
		return 0
	if _hint_mode == "on":
		return 2
	if _rooms() <= 2:
		return 2
	return 1


func _rooms() -> int:
	if _rooms_lock >= 0:
		return _rooms_lock
	if _flow != null and is_instance_valid(_flow) and _flow.has_method(&"rooms_seen"):
		return int(_flow.call(&"rooms_seen"))
	return 0


func _ensure_boss() -> void:
	if _boss_bar != null:
		return
	var root := get_child(0) as Control
	if root == null:
		return
	_boss_label = _make_label(Config.UI_TEXT_PX)
	_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_boss_label.visible = false
	_boss_label.set_meta(&"hud_zone", &"boss")
	root.add_child(_boss_label)
	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = false
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.visible = false
	_boss_bar.set_meta(&"hud_zone", &"boss")
	root.add_child(_boss_bar)


func _ensure_nodes() -> void:
	if _weapon == null or not is_instance_valid(_weapon):
		_weapon = get_tree().get_first_node_in_group(&"weapon")
		_signature = ""
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player")
		_signature = ""
	if _waves == null or not is_instance_valid(_waves):
		_waves = get_tree().get_first_node_in_group(&"waves")
		_signature = ""
	if _flow == null or not is_instance_valid(_flow):
		_flow = get_tree().get_first_node_in_group(&"flow")
		_signature = ""
	if _bus == null or not is_instance_valid(_bus):
		_bus = get_tree().get_first_node_in_group(&"bus")
		if _bus != null and not _bus.is_connected(&"reserve_changed", _on_reserve):
			_bus.connect(&"reserve_changed", _on_reserve)


func _on_reserve(_delta: int, _after: int, _reason: StringName) -> void:
	_signature = ""


func _tick_banners(delta: float) -> void:
	if _banners.is_empty():
		return
	var keep: Array[Dictionary] = []
	var changed := false
	for index: int in _banners.size():
		var row := _banners[index]
		var age := float(row["age"]) + delta
		row["age"] = age
		var alpha := 1.0
		if age < Config.UI_BANNER_IN:
			alpha = age / Config.UI_BANNER_IN
		elif age > Config.UI_BANNER_HOLD:
			alpha = 1.0 - (age - Config.UI_BANNER_HOLD) / Config.UI_BANNER_IN
		if alpha <= 0.0 and age > Config.UI_BANNER_HOLD:
			changed = true
			continue
		if index < _banner_nodes.size() and is_instance_valid(_banner_nodes[index]):
			_banner_nodes[index].modulate.a = clampf(alpha, 0.0, 1.0)
		keep.append(row)
	_banners = keep
	if changed:
		_sync_banners()


func _sync_banners() -> void:
	for label: Label in _banner_nodes:
		if is_instance_valid(label):
			label.queue_free()
	_banner_nodes.clear()
	_banner_host.visible = not _banners.is_empty()
	for row: Dictionary in _banners:
		var label := _make_label(_font_px)
		label.text = String(row["text"])
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_banner_box.add_child(label)
		_banner_nodes.append(label)


func _tick_live(delta: float) -> void:
	_pulse += delta
	_hp_flash = maxf(0.0, _hp_flash - delta)
	var weapon: Node = _weapon if _weapon != null and is_instance_valid(_weapon) else null
	if weapon != null and _bar != null:
		var reloading: bool = weapon.call(&"is_reloading") == true
		_bar.visible = reloading
		_bar.value = float(weapon.call(&"reload_ratio"))
		if _bar_fill != null:
			var next := Config.UI_AMBER if float(weapon.get(&"reload_danger")) >= 0.9 else Config.UI_NEON
			if _bar_fill.bg_color != next:
				_bar_fill.bg_color = next
		if _ring != null:
			_ring.ratio = float(weapon.call(&"hold_ratio"))
			_ring.queue_redraw()
		if _cross != null:
			_cross.spread = float(weapon.call(&"spread_ratio"))
			_cross.drawing = weapon.call(&"drawing") == true
			_cross.queue_redraw()
		_fade_weapon(weapon, delta)
	_tick_vitals()


func _tick_vitals() -> void:
	if _player == null or not is_instance_valid(_player) or _hp_bar == null:
		return
	if _player.has_method(&"dodge_ratio") and _dodge != null:
		_dodge.ratio = float(_player.call(&"dodge_ratio"))
		_dodge.queue_redraw()
	if _player.has_method(&"melee_ratio") and _melee_bar != null:
		_melee_bar.value = float(_player.call(&"melee_ratio"))
	if _player.has_method(&"max_hp"):
		var cap := maxi(1, int(_player.call(&"max_hp")))
		_hp_bar.ratio = clampf(float(_player.get(&"hp")) / float(cap), 0.0, 1.0)
		_hp_bar.low = _hp_bar.ratio <= 0.3
		_hp_bar.flash = _hp_flash
		_hp_bar.blink = 0.5 + 0.5 * sin(_pulse * 8.0)
		_hp_bar.queue_redraw()
	if _armor_bar != null:
		if _loadout == null or not is_instance_valid(_loadout):
			_loadout = get_tree().get_first_node_in_group(&"loadout")
		var plates := 0
		if _loadout != null:
			plates = int(_loadout.get(&"plates"))
		_armor_bar.filled = plates
		_armor_bar.slots = Config.PLATE_CAP
		_armor_bar.queue_redraw()


func _fade_weapon(weapon: Node, delta: float) -> void:
	if _weapon_panel == null:
		return
	var rect := _weapon_panel.get_global_rect()
	var near := _near_rect(get_viewport().get_mouse_position(), rect)
	var camera := get_viewport().get_camera_3d()
	if camera != null and _player is Node3D and is_instance_valid(_player):
		var screen := camera.unproject_position((_player as Node3D).global_position)
		near = near or _near_rect(screen, rect)
	var target := Config.UI_PANEL_FADE if near else _panel_alpha
	_fade = move_toward(_fade, target, delta * 3.0)
	var dry := false
	var low := false
	if weapon.has_method(&"slot_rounds"):
		var pack: Vector2i = weapon.call(&"slot_rounds", int(weapon.get(&"active_slot")))
		dry = pack.x == 0
		low = pack.y < 8
	var ink := Color.WHITE
	if dry or low:
		var wave := 0.72 + 0.28 * sin(_pulse * 5.0)
		ink = Color(1.0, wave if dry else 0.82, 0.72 if dry else 0.78, _fade)
	else:
		ink.a = _fade
	_weapon_panel.modulate = ink


func _near_rect(point: Vector2, rect: Rect2) -> bool:
	var closest := Vector2(clampf(point.x, rect.position.x, rect.end.x), clampf(point.y, rect.position.y, rect.end.y))
	return point.distance_to(closest) <= Config.UI_FADE_RADIUS


func _refresh_text() -> void:
	var weapon: Node = _weapon if _weapon != null and is_instance_valid(_weapon) else null
	var player: Node = _player if _player != null and is_instance_valid(_player) else null
	var gun := &""
	var mag := 0
	var stock := 0
	var ap := 0
	var fire := 0
	var scrap := 0
	var active := 0
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
		active = int(weapon.get(&"active_slot"))
		if weapon.has_method(&"slot_rounds"):
			var pack: Vector2i = weapon.call(&"slot_rounds", active)
			mag = pack.x
			stock = pack.y
		ap = int(weapon.call(&"special_stock", gun, &"ap"))
		fire = int(weapon.call(&"special_stock", gun, &"fire"))
		scrap = int(weapon.get(&"scrap"))
	var hp := Config.PLAYER_MAX_HP
	var grenades := 0
	if player != null:
		hp = int(player.get(&"hp"))
		grenades = int(player.get(&"grenades"))
	var enemies := 0
	var wave := 0
	if _waves != null and is_instance_valid(_waves):
		enemies = int(_waves.call(&"remaining"))
		wave = int(_waves.get(&"wave"))
	var room := -1
	var floor_n := 1
	var kind := ""
	var biome := ""
	if _flow != null and is_instance_valid(_flow) and _flow.get(&"run_map") != null:
		room = int(_flow.get(&"node_id"))
		floor_n = int(_flow.get(&"floor_index")) + 1
		var node: Dictionary = _flow.call(&"current_node")
		kind = Text.room_kind(String(node.get("type", "")))
		biome = Text.biome_short(int(_flow.call(&"current_biome")))
		if int(_flow.get(&"state")) == int(_flow.State.ROOM) and room != _seen_room:
			_seen_room = room
			show_event(Biomes.mood(int(_flow.call(&"current_biome"))))
	var chosen := ""
	if weapon != null:
		chosen = String(weapon.get(&"wheel"))
	var sign := "%s|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s|%s|%d" % [String(gun), chosen, mag, stock, ap, fire, scrap, active, hp, grenades, enemies, wave, kind, biome, _hint_state()]
	if sign == _signature:
		_show_boss_bar()
		return
	_signature = sign
	_paint_status(floor_n, kind, enemies, wave, biome, hp)
	_paint_weapon(weapon, gun, mag, stock, ap, fire, scrap, active)
	_grenade_label.text = "Гранаты %d" % grenades
	_show_boss_bar()


func _paint_status(floor_n: int, kind: String, enemies: int, wave: int, biome: String, hp: int) -> void:
	var room := kind if kind != "" else "Комната"
	var place := biome if biome != "" else "—"
	_status_label.text = "Этаж %d · %s\nВраги: %d · Волна %d\n%s" % [floor_n, room, enemies, wave, place]
	_hp_label.text = "HP %d" % hp
	var low := hp <= int(float(Config.PLAYER_MAX_HP) * 0.3)
	_hp_label.add_theme_color_override(&"font_color", Config.HUD_LOSS_COLOR if low else Config.HUD_TEXT_COLOR)


func _paint_weapon(weapon: Node, gun: StringName, mag: int, stock: int, ap: int, fire: int, scrap: int, active: int) -> void:
	if weapon == null or _ammo == null:
		return
	_weapon_name.text = String(weapon.call(&"hud_name"))
	_gun_mark.kind = _class_of(gun)
	_gun_mark.empty = false
	_gun_mark.dry = mag == 0
	_gun_mark.active = true
	_gun_mark.queue_redraw()
	_ammo.text = "%d / %d" % [mag, stock]
	var rejected: bool = weapon.call(&"reject_active") == true
	_ammo.add_theme_color_override(&"font_color", Config.HUD_LOSS_COLOR if rejected or mag == 0 else Config.HUD_TEXT_COLOR)
	var picked := StringName(weapon.get(&"wheel"))
	var ink := _type_ink(gun, picked, ap, fire)
	_type_label.visible = false
	_special_label.visible = false
	_weapon_panel.add_theme_stylebox_override(&"panel", _flat(ink, 1.0))
	var cap := maxi(1, int(weapon.call(&"active_cap")))
	_paint_mag(mag, cap, ink)
	_paint_picks(gun, picked, stock, ap, fire)
	_wheel_label.visible = true
	_wheel_label.text = _ammo_hint(gun, picked, ap, fire)
	var rifle := gun == &"rifle"
	_mode_label.visible = rifle
	if rifle:
		var single: bool = weapon.get(&"fire_single") == true
		var mode_key := Text.key_name(&"fire_mode")
		_mode_label.text = "%s — %s" % [mode_key if mode_key != "" else "B", "одиночный" if single else "очередь"]
	_scrap_label.text = "Скрап %d" % scrap
	_paint_slots(weapon, active)


func _paint_slots(weapon: Node, active: int) -> void:
	if _slot_row == null:
		return
	for index: int in _slot_row.get_child_count():
		var slot := _slot_row.get_child(index) as VBoxContainer
		if slot == null or slot.get_child_count() < 2:
			continue
		var mark := slot.get_child(0) as GunMark
		var count := slot.get_child(1) as Label
		var id := StringName(weapon.call(&"slot_gun", index))
		var pack := Vector2i(-1, -1)
		if id != &"":
			pack = weapon.call(&"slot_rounds", index)
		mark.kind = _class_of(id)
		mark.empty = id == &""
		mark.dry = id != &"" and pack.x <= 0
		mark.active = index == active
		mark.queue_redraw()
		count.add_theme_font_size_override(&"font_size", maxi(12, _font_px - 4))
		if id == &"":
			count.text = "—"
			count.add_theme_color_override(&"font_color", Color(0.45, 0.45, 0.48))
		else:
			count.text = str(pack.x)
			count.add_theme_color_override(&"font_color", Config.HUD_LOSS_COLOR if pack.x <= 0 else Config.HUD_TEXT_COLOR)


func _paint_mag(filled: int, cap: int, ink: Color) -> void:
	var count := maxi(1, cap)
	var loaded := clampi(filled, 0, count)
	var width := _cells.size.x if _cells != null else 0.0
	if width < 24.0 and _weapon_panel != null:
		width = maxf(24.0, _weapon_panel.size.x - 28.0)
	var key := "%d/%d/%d/%s" % [loaded, count, int(width), ink.to_html()]
	if _cells == null or key == _cell_key:
		return
	_cell_key = key
	for child: Node in _cells.get_children():
		child.free()
	var gap := 3.0
	var min_w := 6.0
	var max_w := 14.0
	var cols := count
	var cell_w := max_w
	var rows := 1
	while rows < count:
		var span := width - gap * float(maxi(0, cols - 1))
		var w := span / float(maxi(1, cols))
		if w >= min_w or cols <= 1:
			cell_w = minf(max_w, maxf(min_w, w))
			break
		rows += 1
		cols = int(ceil(float(count) / float(rows)))
	_cells.columns = maxi(1, cols)
	var cell_h := maxf(8.0, float(_font_px) * 0.55)
	for index: int in count:
		var cell := ColorRect.new()
		cell.custom_minimum_size = Vector2(cell_w, cell_h)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.color = ink if index < loaded else Config.HUD_BAR_BG_COLOR
		_cells.add_child(cell)


func _show_boss_bar() -> void:
	var alive := _boss_node()
	if _boss_label != null:
		_boss_label.visible = alive != null
	if _boss_bar != null:
		_boss_bar.visible = alive != null
	if alive == null:
		return
	var cap := maxi(1, int(alive.get(&"_max_hp")))
	_boss_bar.max_value = cap
	_boss_bar.value = int(alive.get(&"hp"))
	_boss_label.text = "%s   %d / %d   фаза %d" % [String(alive.get(&"title")), int(alive.get(&"hp")), cap, int(alive.get(&"phase"))]


func _boss_node() -> Node:
	if _boss != null and is_instance_valid(_boss) and int(_boss.get(&"hp")) > 0:
		return _boss
	_boss = null
	_boss_scan -= get_process_delta_time()
	if _boss_scan > 0.0:
		return null
	_boss_scan = 0.5
	for node: Node in get_tree().get_nodes_in_group(&"bosses"):
		if int(node.get(&"hp")) > 0:
			_boss = node
			return _boss
	return null


func _fill_hints() -> void:
	if _hint_body == null:
		return
	for child: Node in _hint_body.get_children():
		child.free()
	var key := Text.key_name(&"hints")
	_hint_chip.text = "%s — подсказки" % (key if key != "" else "H")
	_hint_chip.add_theme_font_size_override(&"font_size", _font_px)
	for group: Dictionary in Text.hint_groups():
		var rows: Array = group["rows"]
		for row: Dictionary in rows:
			var line := HBoxContainer.new()
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_theme_constant_override(&"separation", 4)
			_hint_body.add_child(line)
			line.add_child(_capsule(String(row["keys"])))
			var note := _make_label(_hint_px)
			note.text = String(row["text"])
			note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(note)


func _capsule(text: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.12, 0.14, 0.18, 0.95)
	box.border_color = Config.UI_NEON
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.content_margin_left = 6.0
	box.content_margin_right = 6.0
	box.content_margin_top = 1.0
	box.content_margin_bottom = 1.0
	panel.add_theme_stylebox_override(&"panel", box)
	var label := _make_label(_hint_px)
	label.text = text
	panel.add_child(label)
	return panel


func _apply_fonts() -> void:
	var labels: Array[Label] = [_weapon_name, _ammo_title, _type_label, _special_label, _wheel_label, _mode_label, _status_label, _hp_label, _grenade_label, _scrap_label, _hint_chip, _boss_label]
	for label: Label in labels:
		if label != null:
			label.add_theme_font_size_override(&"font_size", _font_px)
	if _ammo != null:
		_ammo.add_theme_font_size_override(&"font_size", _ammo_px)


func _tabular(label: Label) -> void:
	var variation := FontVariation.new()
	variation.base_font = ThemeDB.fallback_font
	variation.opentype_features = {"tnum": 1}
	label.add_theme_font_override(&"font", variation)


func _class_of(id: StringName) -> String:
	if id == &"rifle":
		return "rifle"
	if id == &"shotgun":
		return "shotgun"
	return String(id)


func _pick_ammo(pool: StringName) -> void:
	if _weapon != null and is_instance_valid(_weapon) and _weapon.has_method(&"select_wheel"):
		_weapon.call(&"select_wheel", pool)
	_signature = ""


func _paint_picks(id: StringName, picked: StringName, stock: int, ap: int, fire: int) -> void:
	var names: PackedStringArray = ["Обычные", "Бронебойные", "Поджог"]
	var pools: Array[StringName] = [&"fmj", &"ap", &"fire"]
	var counts: Array[int] = [stock, ap, fire]
	for index: int in _ammo_picks.size():
		var button := _ammo_picks[index]
		var pool := pools[index]
		var blocked := id == &"launcher" and pool == &"ap"
		var selected := pool == picked
		var mark := "▶ " if selected else "○ "
		if blocked:
			button.text = "%s%s  нет" % [mark, names[index]]
		else:
			button.text = "%s%s  %d" % [mark, names[index], counts[index]]
		button.add_theme_font_size_override(&"font_size", maxi(12, _font_px - 2))
		var ink := Color(0.62, 0.64, 0.68)
		if selected:
			ink = _type_ink(id, pool, 1, 1)
		button.add_theme_color_override(&"font_color", ink)
		button.add_theme_color_override(&"font_hover_color", ink)
		button.add_theme_color_override(&"font_pressed_color", ink)
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color(ink.r, ink.g, ink.b, 0.28) if selected else Color(0.08, 0.09, 0.12, 0.9)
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


func _ammo_hint(id: StringName, picked: StringName, ap: int, fire: int) -> String:
	if id != &"launcher" and picked == &"ap" and ap <= 0:
		return "Бронебойных нет — R возьмёт обычные"
	if picked == &"fire" and fire <= 0:
		return "Зажигательных нет — R возьмёт обычные"
	if id == &"launcher" and picked == &"ap":
		return "У гранатомёта нет бронебойных"
	if picked == &"ap":
		return "Бронебойные бьют сквозь щит. Клик, X, колесо."
	if picked == &"fire":
		return "Поджог жжёт. Клик, X или колесо — другой вид."
	return "Обычные. Клик по строке, X или колесо — другой вид."


func _type_name(id: StringName, wheel: StringName, ap: int, fire: int) -> String:
	if id == &"launcher":
		return "Гранаты"
	if wheel == &"fire" and fire > 0:
		return "Зажигательные"
	if wheel == &"ap" and ap > 0:
		return "Бронебойные"
	return "Обычные"


func _type_ink(id: StringName, wheel: StringName, ap: int, fire: int) -> Color:
	if id == &"launcher":
		return Color(0.45, 0.7, 1.0)
	if wheel == &"fire" and fire > 0:
		return Color(1.0, 0.5, 0.15)
	if wheel == &"ap" and ap > 0:
		return Color(0.95, 0.78, 0.28)
	return Color(0.9, 0.9, 0.92)


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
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


class PlateBar extends Control:
	var filled: int = 0
	var slots: int = 3

	func _draw() -> void:
		var count := maxi(1, slots)
		var gap := 3.0
		var width := (size.x - gap * float(count - 1)) / float(count)
		if width <= 0.0:
			return
		for index: int in count:
			var ink := Color(0.16, 0.18, 0.22)
			if index < filled:
				ink = Color(0.55, 0.78, 0.95)
			draw_rect(Rect2(float(index) * (width + gap), 0.0, width, size.y), ink)


class HpBar extends Control:
	var ratio: float = 1.0
	var low: bool = false
	var flash: float = 0.0
	var blink: float = 1.0

	func _draw() -> void:
		var segments := 10
		var gap := 3.0
		var width := (size.x - gap * float(segments - 1)) / float(segments)
		if width <= 0.0:
			return
		var filled := int(ceil(ratio * float(segments) - 0.001))
		for index: int in segments:
			var ink := Color(0.16, 0.17, 0.2)
			if index < filled:
				ink = Color(0.95, 0.28, 0.24) if low else Color(0.4, 0.9, 0.55)
				if low:
					ink.a = 0.45 + 0.55 * blink
			draw_rect(Rect2(float(index) * (width + gap), 0.0, width, size.y), ink)
		if flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.85, 0.85, flash * 1.4))


class GunMark extends Control:
	var kind: String = ""
	var empty: bool = false
	var dry: bool = false
	var active: bool = false

	func _draw() -> void:
		var ink := Color(0.75, 0.9, 0.95)
		if empty:
			ink = Color(0.38, 0.4, 0.44)
		elif dry:
			ink = Color(0.95, 0.32, 0.26)
		elif active:
			ink = Color(0.45, 1.0, 0.88)
		var w := size.x
		var h := size.y
		var barrel := 0.58
		match kind:
			"revolver":
				barrel = 0.4
			"smg":
				barrel = 0.5
			"rifle":
				barrel = 0.74
			"shotgun":
				barrel = 0.64
			"dmr":
				barrel = 0.8
			"sniper":
				barrel = 0.9
			"machine_gun":
				barrel = 0.7
			"launcher":
				barrel = 0.66
		if kind == "launcher":
			draw_rect(Rect2(w * 0.12, h * 0.3, w * barrel, h * 0.34), ink)
		else:
			draw_rect(Rect2(w * 0.08, h * 0.4, w * barrel, h * 0.16), ink)
		draw_rect(Rect2(w * 0.08, h * 0.52, w * 0.26, h * 0.28), ink)
		if kind == "revolver":
			draw_circle(Vector2(w * 0.36, h * 0.58), h * 0.22, ink)
		if kind == "shotgun":
			draw_rect(Rect2(w * 0.55, h * 0.34, w * 0.16, h * 0.12), ink)
		if kind == "sniper" or kind == "dmr":
			draw_rect(Rect2(w * 0.42, h * 0.2, w * 0.18, h * 0.16), ink)
		if kind == "machine_gun":
			draw_line(Vector2(w * 0.32, h * 0.78), Vector2(w * 0.22, h * 0.98), ink, 2.0)
			draw_line(Vector2(w * 0.32, h * 0.78), Vector2(w * 0.46, h * 0.98), ink, 2.0)
		if active and not empty:
			draw_rect(Rect2(Vector2.ZERO, size), Color(ink.r, ink.g, ink.b, 0.0), false, 1.5)
