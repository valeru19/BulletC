## Сборка панелей интерфейса боя: статус, ствол, жизнь, подсказки.
## Док: docs/IMPLEMENTED.md › Оружие; docs/IMPLEMENTED.md › Навигация
extends CanvasLayer

const Config := preload("res://scripts/data/config.gd")
const Biomes := preload("res://scripts/data/biomes.gd")
const Text := preload("res://scripts/data/text_ru.gd")

const HoldRing = preload("res://scripts/ui/widgets/hold_ring.gd")
const Crosshair = preload("res://scripts/ui/widgets/crosshair.gd")
const PlateBar = preload("res://scripts/ui/widgets/plate_bar.gd")
const HpBar = preload("res://scripts/ui/widgets/hp_bar.gd")
const GunMark = preload("res://scripts/ui/widgets/gun_mark.gd")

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
var _dodge: ProgressBar
var _dodge_fill: StyleBoxFlat
var _melee_bar: ProgressBar
var _grenade_label: Label
var _scrap_label: Label
var _battery_label: Label
var _battery_bar: ProgressBar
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


## Собирает панели боя один раз: статус, ствол, жизнь, подсказки, прицел.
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


## Стрелки к врагам за краем экрана.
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
		var inside := (
			not behind and screen.x >= 0.0 and screen.y >= 0.0
			and screen.x <= size.x and screen.y <= size.y
		)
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


## Слой хроматической вспышки.
func _build_chroma(root: Control) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_chroma = ColorRect.new()
	_chroma.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chroma.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = (
		"shader_type canvas_item; "
		+ "uniform sampler2D screen_tex : hint_screen_texture, filter_linear; "
		+ "uniform float amount = 0.0; "
		+ "void fragment() { vec2 uv = SCREEN_UV; float shift = amount * 0.008; "
		+ "float r = texture(screen_tex, uv + vec2(shift, 0.0)).r; "
		+ "float g = texture(screen_tex, uv).g; "
		+ "float b = texture(screen_tex, uv - vec2(shift, 0.0)).b; "
		+ "COLOR = vec4(r, g, b, amount); }"
	)
	_chroma_mat = ShaderMaterial.new()
	_chroma_mat.shader = shader
	_chroma.material = _chroma_mat
	root.add_child(_chroma)


## Масштаб и прозрачность из настроек. Панель ствола всегда справа снизу.
func apply_ui(data: Dictionary) -> void:
	_user_scale = clampf(float(data.get("ui_scale", 1.0)), Config.UI_SCALE_MIN, Config.UI_SCALE_MAX)
	_panel_alpha = clampf(float(data.get("panel_alpha", Config.UI_PANEL_ALPHA)), 0.3, 1.0)
	_fade = _panel_alpha
	var mode := String(data.get("hints", "auto"))
	_hint_mode = mode if mode == "on" or mode == "off" or mode == "auto" else "auto"
	_view_size = Vector2.ZERO
	_signature = ""


## Сообщает оболочке, какой режим подсказок выбран.
func _note_shell() -> void:
	var shell := get_tree().get_first_node_in_group(&"shell")
	if shell != null and shell.has_method(&"note_hints"):
		shell.call(&"note_hints", _hint_mode)


## Высоты панелей для раскладки.
static func measure(view: Vector2, user_scale: float, hint_state: int) -> Dictionary:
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
	var status := Rect2(
		margin,
		margin,
		minf(side, 280.0 * maxf(scale, 0.75)),
		float(font) * 4.8 + 28.0,
	)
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
	var hints := Rect2()
	if hint_state != 0:
		var hint_w := minf(side * 0.86, view.x * 0.20)
		hints = Rect2(vitals.position.x, vitals.position.y - gap - hints_h, hint_w, hints_h)
		var ceiling := status.end.y + gap
		if hints.position.y < ceiling:
			hints.size.y = maxf(float(font) * 2.0, hints.end.y - ceiling)
			hints.position.y = ceiling
	var boss := Rect2(
		banner.position.x,
		banner.end.y + gap,
		minf(banner.size.x, 460.0 * maxf(scale, 0.75)),
		float(font) * 2.4,
	)
	var center := Rect2(
		view.x * 0.30,
		view.y * 0.62,
		view.x * 0.40,
		view.y - margin - view.y * 0.62,
	)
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


## Читает масштаб и подсказки из файла настроек.
func _load_ui_settings() -> void:
	_ensure_boss()
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null and flow.has_method(&"load_settings"):
		apply_ui(flow.call(&"load_settings"))
	elif is_inside_tree():
		apply_layout(get_viewport().get_visible_rect().size)


## Пишет, спрятаны ли подсказки.
func _persist_hints() -> void:
	var flow: Node = _flow if _flow != null and is_instance_valid(_flow) else null
	if flow == null:
		flow = get_tree().get_first_node_in_group(&"flow")
	if flow == null or not flow.has_method(&"load_settings"):
		return
	var data: Dictionary = flow.call(&"load_settings")
	data["hints"] = _hint_mode
	data["ui_scale"] = _user_scale
	data["panel_alpha"] = _panel_alpha
	flow.call(&"store_settings", data)


## Стеклянная панель.
func _panel() -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.clip_contents = true
	panel.add_theme_stylebox_override(&"panel", _flat(Color(0.25, 0.95, 1.0, 0.55)))
	return panel


## Плоский стиль панели.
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


## Вертикальный столбец внутри панели.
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


## Собирает панель ствола: имя, клетки обоймы, три вида патрона, слоты.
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
	_ammo_title.text = Text.action_line(&"wheel_ammo", "Тип патрона")
	box.add_child(_ammo_title)
	for pool: String in ["fmj", "ap", "fire", "shrap"]:
		var pick := Button.new()
		pick.focus_mode = Control.FOCUS_NONE
		pick.flat = false
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.mouse_filter = Control.MOUSE_FILTER_STOP
		pick.set_meta(&"hud_press", true)
		pick.pressed.connect(Callable(self, &"_pick_ammo").bind(StringName(pool)))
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
	for index: int in 4:
		var slot := VBoxContainer.new()
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mark := GunMark.new()
		mark.custom_minimum_size = Vector2(52, 18)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(mark)
		var count := _make_label(14)
		slot.add_child(count)
		_slot_row.add_child(slot)


## Собирает жизнь, пластины, полоску рывка и гранаты.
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
	var dodge_name := _make_label(Config.UI_TEXT_PX)
	dodge_name.text = "Рывок"
	dodge_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(dodge_name)
	_dodge = ProgressBar.new()
	_dodge.min_value = 0.0
	_dodge.max_value = 1.0
	_dodge.show_percentage = false
	_dodge.custom_minimum_size = Vector2(0, 8)
	_dodge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dodge.value = 1.0
	var dodge_bg := StyleBoxFlat.new()
	dodge_bg.bg_color = Config.HUD_BAR_BG_COLOR
	_dodge_fill = StyleBoxFlat.new()
	_dodge_fill.bg_color = Config.UI_AMBER
	_dodge.add_theme_stylebox_override(&"background", dodge_bg)
	_dodge.add_theme_stylebox_override(&"fill", _dodge_fill)
	box.add_child(_dodge)
	_grenade_label = _make_label(Config.UI_TEXT_PX)
	_grenade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_grenade_label)
	_scrap_label = _make_label(Config.UI_TEXT_PX)
	_scrap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(_scrap_label)
	_battery_label = _make_label(Config.UI_TEXT_PX)
	_battery_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_battery_label.visible = false
	box.add_child(_battery_label)
	_battery_bar = ProgressBar.new()
	_battery_bar.min_value = 0.0
	_battery_bar.max_value = 1.0
	_battery_bar.show_percentage = false
	_battery_bar.custom_minimum_size = Vector2(0, 8)
	_battery_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_battery_bar.visible = false
	box.add_child(_battery_bar)
	var melee_name := _make_label(Config.UI_TEXT_PX)
	melee_name.text = "Рукопашный удар"
	melee_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(melee_name)
	_melee_bar = ProgressBar.new()
	_melee_bar.min_value = 0.0
	_melee_bar.max_value = 1.0
	_melee_bar.show_percentage = false
	_melee_bar.custom_minimum_size = Vector2(0, 8)
	_melee_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_melee_bar)


## Собирает окно подсказок и кнопку «Скрыть».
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
	_hint_close.pressed.connect(Callable(self, &"hide_hints"))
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


## Подпись левой панели.
func _status_meta() -> void:
	_status_panel.set_meta(&"hud_zone", &"status")
	_banner_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_host.set_meta(&"hud_zone", &"banner")
	_info = _status_label


## Имя гаджета на панели.
func _gadget_name(id: StringName) -> String:
	match id:
		&"medkit":
			return "Аптечка"
	return "расходник"


## Стиль полоски.
func _style_bar() -> void:
	var background := StyleBoxFlat.new()
	background.bg_color = Config.HUD_BAR_BG_COLOR
	_bar_fill = StyleBoxFlat.new()
	_bar_fill.bg_color = Config.UI_NEON
	_bar.add_theme_stylebox_override(&"background", background)
	_bar.add_theme_stylebox_override(&"fill", _bar_fill)


## Старый корень паузы. Паузу рисует оболочка, этот корень скрыт.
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


## Старый корень конца. Конец рисует оболочка.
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
	restart.text = "Новая операция"
	restart.custom_minimum_size = Vector2(
		Config.HUD_END_PANEL_WIDTH - Config.SHOP_PANEL_PADDING * 2.0,
		Config.SHOP_BUTTON_HEIGHT,
	)
	restart.pressed.connect(Callable(self, &"_on_restart"))
	box.add_child(restart)
	return overlay


## Затемнение на паузе и конце.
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


## Раскладывает панели по окну.
func apply_layout(view: Vector2) -> void:
	if _status_panel == null or view.x < 8.0 or view.y < 8.0:
		return
	var state := _hint_state()
	var box := measure(view, _user_scale, state)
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
	if is_inside_tree():
		var offers := get_tree().get_first_node_in_group(&"offers")
		if offers != null and offers.has_method(&"layout_view"):
			offers.call(&"layout_view", view)


## Подгоняет ширину боковой панели.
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


## Минимальная высота панели по содержимому.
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


## Ставит контрол в прямоугольник.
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


## Подсказки видны, спрятаны или только в бою.
func _hint_state() -> int:
	if _hint_mode == "off":
		return 0
	if _hint_mode == "on":
		return 2
	if _rooms() <= 2:
		return 2
	return 1


## Сколько помещений пройдено.
func _rooms() -> int:
	if _rooms_lock >= 0:
		return _rooms_lock
	if _flow != null and is_instance_valid(_flow) and _flow.has_method(&"rooms_seen"):
		return int(_flow.call(&"rooms_seen"))
	return 0


## Собирает полоску босса, когда он появляется.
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


## Четыре слота: силуэт и патроны в стволе и в запасе.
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
			count.text = "Патроны: %d/%d" % [pack.x, pack.y]
			count.add_theme_color_override(
				&"font_color",
				Config.HUD_LOSS_COLOR if pack.x <= 0 else Config.HUD_TEXT_COLOR,
			)


## Строки подсказок.
func _fill_hints() -> void:
	if _hint_body == null:
		return
	for child: Node in _hint_body.get_children():
		child.free()
	_hint_chip.text = Text.action_line(&"hints", "Подсказки")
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


## Капсула одной подсказки.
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


## Размер шрифта панелей от масштаба.
func _apply_fonts() -> void:
	var labels: Array[Label] = [
		_weapon_name,
		_ammo_title,
		_type_label,
		_special_label,
		_wheel_label,
		_mode_label,
		_status_label,
		_hp_label,
		_grenade_label,
		_scrap_label,
		_battery_label,
		_hint_chip,
		_boss_label,
	]
	for label: Label in labels:
		if label != null:
			label.add_theme_font_size_override(&"font_size", _font_px)
	if _ammo != null:
		_ammo.add_theme_font_size_override(&"font_size", _ammo_px)


## Цифры одной ширины, чтобы обойма не прыгал.
func _tabular(label: Label) -> void:
	var variation := FontVariation.new()
	variation.base_font = ThemeDB.fallback_font
	variation.opentype_features = { "tnum": 1 }
	label.add_theme_font_override(&"font", variation)


## Класс ствола для силуэта.
func _class_of(id: StringName) -> String:
	if id == &"rifle":
		return "rifle"
	if id == &"shotgun":
		return "shotgun"
	return String(id)


## Подпись панели.
func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", Config.HUD_TEXT_COLOR)
	return label


## Первый узел группы.
func _first_in_group(group_name: StringName) -> Node:
	var nodes := get_tree().get_nodes_in_group(group_name)
	if nodes.is_empty():
		return null
	return nodes[0]
