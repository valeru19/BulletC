## Сборка панелей боя один раз: статус, ствол, жизнь, подсказки, прицел.
## hud.gd (цифры каждый кадр) наследует этот файл. Виджеты — в ui/widgets/.
## Док: docs/IMPLEMENTED.md › Оружие; docs/IMPLEMENTED.md › Навигация
extends CanvasLayer

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает biomes.gd (карточки объектов).
const Biomes := preload("res://scripts/data/biomes.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")

## Подключает hold_ring.gd.
const HoldRing = preload("res://scripts/ui/widgets/hold_ring.gd")
## Подключает crosshair.gd.
const Crosshair = preload("res://scripts/ui/widgets/crosshair.gd")
## Подключает plate_bar.gd.
const PlateBar = preload("res://scripts/ui/widgets/plate_bar.gd")
## Подключает hp_bar.gd.
const HpBar = preload("res://scripts/ui/widgets/hp_bar.gd")
## Подключает gun_mark.gd.
const GunMark = preload("res://scripts/ui/widgets/gun_mark.gd")
## Подключает hud_weapon_view.gd.
const HudWeaponView := preload("res://scripts/ui/hud/hud_weapon_view.gd")
## Подключает hud_vitals_view.gd.
const HudVitalsView := preload("res://scripts/ui/hud/hud_vitals_view.gd")
## Подключает hud_hint_view.gd.
const HudHintView := preload("res://scripts/ui/hud/hud_hint_view.gd")
## Подключает hud_edge_arrows.gd.
const HudEdgeArrows := preload("res://scripts/ui/hud/hud_edge_arrows.gd")
## Подключает hud_dead_roots.gd.
const HudDeadRoots := preload("res://scripts/ui/hud/hud_dead_roots.gd")

## Имя ствола в руках.
var _weapon_name: Label
## Крупные цифры патронов.
var _ammo: Label
## Клетки обоймы.
var _cells: GridContainer
## Ключ последней отрисовки клеток, чтобы не пересобирать без нужды.
var _cell_key: String = ""
## Дуга удержания перезарядки у курсора.
var _ring: HoldRing
## Прицел у курсора.
var _cross: Crosshair
## Старое имя подписи режима стрельбы. Сейчас указывает на _mode_label.
var _holster: Label
## Старое имя подсказки. Сейчас указывает на _hint_chip.
var _hint: Label
## Старое имя левой панели. Сейчас указывает на _status_label.
var _info: Label
## Полоска перезарядки.
var _bar: ProgressBar
## Место всплывающих чисел патронов.
var _popup_host: Control
## Старый корень паузы, скрыт.
var _pause_root: Control
## Старый корень конца, скрыт.
var _end_root: Control
## Заголовок старого конца.
var _end_title: Label
## Строка старого конца.
var _end_line: Label
## Живые всплывающие числа патронов.
var _popups: Array[Dictionary] = []
## Красная виньетка урона.
var _vignette: ColorRect
## Слой хроматической вспышки.
var _chroma: ColorRect
## Материал хроматической вспышки.
var _chroma_mat: ShaderMaterial
## Остаток хроматической вспышки.
var _chroma_left: float = 0.0
## Старая подпись события. Сейчас баннеры рисует _banner_box.
var _event: Label
## Полоска командира.
var _boss_bar: ProgressBar
## Подпись командира.
var _boss_label: Label
## Стрелки края экрана.
var _arrows: Array[Label] = []
## Тактика: метки снайпера, гранатомётчика, командира.
var _tactics: Node
## Ствол героя.
var _weapon: Node
## Герой.
var _player: Node
## Выпуск групп.
var _waves: Node
## Ход операции.
var _flow: Node
## Шина событий.
var _bus: Node
## Масштаб интерфейса из настроек.
var _user_scale: float = 1.0
## Прозрачность панелей из настроек.
var _panel_alpha: float = 0.62
## Режим подсказок: auto, on, off.
var _hint_mode: String = "auto"
## Последний размер, под который ставили панели.
var _placed: Vector2 = Vector2.ZERO
## Панель верхних баннеров.
var _banner_host: Panel
## Столбец текстов баннеров.
var _banner_box: VBoxContainer
## Левая панель статуса.
var _status_panel: Panel
## Панель ствола.
var _weapon_panel: Panel
## Панель жизни.
var _vitals_panel: Panel
## Панель подсказок.
var _hints_panel: Panel
## Короткая строка подсказок.
var _hint_chip: Label
## Полный список подсказок.
var _hint_body: VBoxContainer
## Кнопка «Скрыть».
var _hint_close: Button
## Размер шрифта подсказок.
var _hint_px: int = 14
## Текст левой панели.
var _status_label: Label
## Полоска здоровья.
var _hp_bar: HpBar
## Полоска брони.
var _armor_bar: PlateBar
## Набор старта: аптечки, первитин.
var _loadout: Node
## Подпись здоровья.
var _hp_label: Label
## Подпись брони.
var _armor_label: Label
## Подпись аптечек.
var _kit_label: Label
## Полоска рывка.
var _dodge: ProgressBar
## Заливка полоски рывка.
var _dodge_fill: StyleBoxFlat
## Полоска отката удара.
var _melee_bar: ProgressBar
## Подпись гранат.
var _grenade_label: Label
## Подпись Средств.
var _scrap_label: Label
## Подпись батареи фонаря.
var _battery_label: Label
## Полоска батареи фонаря.
var _battery_bar: ProgressBar
## Старая подпись обоймы. Сейчас цифры пишет _ammo.
var _mag_label: Label
## Подпись вида патрона.
var _type_label: Label
## Подпись спецпатронов.
var _special_label: Label
## Подпись режима штурмовой.
var _mode_label: Label
## Заголовок выбора патрона.
var _ammo_title: Label
## Подсказка выбора патрона и перезарядки.
var _wheel_label: Label
## Кнопки видов патрона.
var _ammo_picks: Array[Button] = []
## Ряд четырёх слотов.
var _slot_row: HBoxContainer
## Силуэт ствола в руках.
var _gun_mark: GunMark
## Живые баннеры.
var _banners: Array[Dictionary] = []
## Подписи баннеров на экране.
var _banner_nodes: Array[Label] = []
## Последнее помещение, для которого показали настроение биома.
var _seen_room: int = -999
## Остаток вспышки полоски здоровья.
var _hp_flash: float = 0.0
## Панели ещё не собраны или требуют перерисовки.
var _dirty: bool = true
## Размер окна последней раскладки.
var _view_size: Vector2 = Vector2.ZERO
## Размер шрифта панелей.
var _font_px: int = 18
## Размер крупных цифр патронов.
var _ammo_px: int = 32
## Найденный командир.
var _boss: Node
## Пауза повторного поиска командира.
var _boss_scan: float = 0.0
## Фаза мигания.
var _pulse: float = 0.0
## Текущая прозрачность панели ствола.
var _fade: float = 1.0
## Сводка чисел прошлого кадра: без изменений подписи не переписывают.
var _signature: String = ""
## Принудительное число помещений для превью. −1 — брать у хода операции.
var _rooms_lock: int = -1
## Заливка полоски перезарядки.
var _bar_fill: StyleBoxFlat
## Сборка панели ствола.
var _weapon_view := HudWeaponView.new()
## Сборка панели жизни.
var _vitals_view := HudVitalsView.new()
## Сборка панели подсказок.
var _hint_view := HudHintView.new()
## Стрелки края.
var _edge_mod := HudEdgeArrows.new()
## Старые корни паузы и конца.
var _dead_roots := HudDeadRoots.new()


## Публичные имена для модулей панелей: линтер считает поля с `_` закрытыми. Хранение остаётся в `_поле`.
var ammo: Label:
	get:
		return _ammo
	set(value):
		_ammo = value
## Кнопки выбора патрона на панели.
var ammo_picks: Array[Button]:
	get:
		return _ammo_picks
	set(value):
		_ammo_picks = value
## Заголовок выбора патрона.
var ammo_title: Label:
	get:
		return _ammo_title
	set(value):
		_ammo_title = value
## Полоса брони героя.
var armor_bar: PlateBar:
	get:
		return _armor_bar
	set(value):
		_armor_bar = value
## Стрелки края экрана.
var arrows: Array[Label]:
	get:
		return _arrows
	set(value):
		_arrows = value
## Столбец баннеров.
var banner_box: VBoxContainer:
	get:
		return _banner_box
	set(value):
		_banner_box = value
## Рамка баннеров.
var banner_host: Panel:
	get:
		return _banner_host
	set(value):
		_banner_host = value
## Подписи баннеров.
var banner_nodes: Array[Label]:
	get:
		return _banner_nodes
	set(value):
		_banner_nodes = value
## Очередь баннеров.
var banners: Array[Dictionary]:
	get:
		return _banners
	set(value):
		_banners = value
## Общая полоса панели.
var bar: ProgressBar:
	get:
		return _bar
	set(value):
		_bar = value
## Заливка общей полосы.
var bar_fill: StyleBoxFlat:
	get:
		return _bar_fill
	set(value):
		_bar_fill = value
## Полоса батареи фонаря.
var battery_bar: ProgressBar:
	get:
		return _battery_bar
	set(value):
		_battery_bar = value
## Подпись батареи фонаря.
var battery_label: Label:
	get:
		return _battery_label
	set(value):
		_battery_label = value
## Тело командира на панели.
var boss: Node:
	get:
		return _boss
	set(value):
		_boss = value
## Полоса здоровья командира.
var boss_bar: ProgressBar:
	get:
		return _boss_bar
	set(value):
		_boss_bar = value
## Подпись командира.
var boss_label: Label:
	get:
		return _boss_label
	set(value):
		_boss_label = value
## Таймер поиска командира для панели.
var boss_scan: float:
	get:
		return _boss_scan
	set(value):
		_boss_scan = value
## Ключ текущей клетки карты.
var cell_key: String:
	get:
		return _cell_key
	set(value):
		_cell_key = value
## Сетка клеток карты на панели.
var cells: GridContainer:
	get:
		return _cells
	set(value):
		_cells = value
## Класс ствола для силуэта.
func class_of(id: StringName) -> String:
	return _class_of(id)
## Вертикальный столбец внутри панели.
func column(panel: Control) -> VBoxContainer:
	return _column(panel)
## Полоса отката уклонения.
var dodge: ProgressBar:
	get:
		return _dodge
	set(value):
		_dodge = value
## Заливка полосы уклонения.
var dodge_fill: StyleBoxFlat:
	get:
		return _dodge_fill
	set(value):
		_dodge_fill = value
## Строка итога операции.
var end_line: Label:
	get:
		return _end_line
	set(value):
		_end_line = value
## Заголовок итога операции.
var end_title: Label:
	get:
		return _end_title
	set(value):
		_end_title = value
## Прозрачность панели.
var fade: float:
	get:
		return _fade
	set(value):
		_fade = value
## Плоский стиль панели.
func flat(border: Color, alpha: float = Config.UI_PANEL_ALPHA) -> StyleBoxFlat:
	return _flat(border, alpha)
## Текущий размер шрифта панели.
var font_px: int:
	get:
		return _font_px
	set(value):
		_font_px = value
## Подпись числа гранат.
var grenade_label: Label:
	get:
		return _grenade_label
	set(value):
		_grenade_label = value
## Силуэт ствола на панели.
var gun_mark: GunMark:
	get:
		return _gun_mark
	set(value):
		_gun_mark = value
## Строка подсказки.
var hint: Label:
	get:
		return _hint
	set(value):
		_hint = value
## Тело панели подсказок.
var hint_body: VBoxContainer:
	get:
		return _hint_body
	set(value):
		_hint_body = value
## Короткая метка подсказки.
var hint_chip: Label:
	get:
		return _hint_chip
	set(value):
		_hint_chip = value
## Кнопка закрытия подсказки.
var hint_close: Button:
	get:
		return _hint_close
	set(value):
		_hint_close = value
## Размер шрифта подсказки.
var hint_px: int:
	get:
		return _hint_px
	set(value):
		_hint_px = value
## Подпись ствола в кобуре.
var holster: Label:
	get:
		return _holster
	set(value):
		_holster = value
## Полоса здоровья героя.
var hp_bar: HpBar:
	get:
		return _hp_bar
	set(value):
		_hp_bar = value
## Подпись здоровья.
var hp_label: Label:
	get:
		return _hp_label
	set(value):
		_hp_label = value
## Подпись брони.
var armor_label: Label:
	get:
		return _armor_label
	set(value):
		_armor_label = value
## Подпись аптечек.
var kit_label: Label:
	get:
		return _kit_label
	set(value):
		_kit_label = value
## Подпись панели.
func make_label(font_size: int) -> Label:
	return _make_label(font_size)
## Полоса отката удара вблизи.
var melee_bar: ProgressBar:
	get:
		return _melee_bar
	set(value):
		_melee_bar = value
## Подпись режима огня.
var mode_label: Label:
	get:
		return _mode_label
	set(value):
		_mode_label = value
## Четыре слота: силуэт и патроны.
func paint_slots(weapon: Node, active: int) -> void:
	_paint_slots(weapon, active)
## Ставит контрол в прямоугольник.
func place(control: Control, rect: Rect2) -> void:
	_place(control, rect)
## Герой, чьи числа показывает панель.
var player: Node:
	get:
		return _player
	set(value):
		_player = value
## Подпись Средств.
var scrap_label: Label:
	get:
		return _scrap_label
	set(value):
		_scrap_label = value
## Слепок чисел панели, чтобы не перерисовывать зря.
var signature: String:
	get:
		return _signature
	set(value):
		_signature = value
## Ряд слотов стволов.
var slot_row: HBoxContainer:
	get:
		return _slot_row
	set(value):
		_slot_row = value
## Подпись спецпатронов.
var special_label: Label:
	get:
		return _special_label
	set(value):
		_special_label = value
## Цифры одной ширины.
func tabular(label: Label) -> void:
	_tabular(label)
## Тактика помещения для панели.
var tactics: Node:
	get:
		return _tactics
	set(value):
		_tactics = value
## Подпись типа патрона.
var type_label: Label:
	get:
		return _type_label
	set(value):
		_type_label = value
## Ствол в руках, чьи числа показывает панель.
var weapon: Node:
	get:
		return _weapon
	set(value):
		_weapon = value
## Имя ствола на панели.
var weapon_name: Label:
	get:
		return _weapon_name
	set(value):
		_weapon_name = value
## Рамка панели ствола.
var weapon_panel: Panel:
	get:
		return _weapon_panel
	set(value):
		_weapon_panel = value
## Подпись колеса патрона.
var wheel_label: Label:
	get:
		return _wheel_label
	set(value):
		_wheel_label = value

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
	_weapon_view.build(self, _weapon_panel)
	_vitals_panel = _panel()
	root.add_child(_vitals_panel)
	_vitals_view.build(self, _vitals_panel)
	_hints_panel = _panel()
	root.add_child(_hints_panel)
	_hint_view.build(self, _hints_panel)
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

	_pause_root = _dead_roots.build_pause(self, root)
	_end_root = _dead_roots.build_end(self, root)


## Стрелки к врагам за краем экрана.
func _edge_arrows() -> void:
	_edge_mod.edge_arrows(self)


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
	_weapon_view.build(self, panel)


## Собирает жизнь, пластины, полоску рывка и гранаты.
func _build_vitals(panel: Panel) -> void:
	_vitals_view.build(self, panel)


## Собирает окно подсказок и кнопку «Скрыть».
func _build_hints(panel: Panel) -> void:
	_hint_view.build(self, panel)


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
	_weapon_view.style_bar(self)


## Старый корень паузы. Паузу рисует оболочка, этот корень скрыт.
func _build_pause(parent: Node) -> Control:
	return _dead_roots.build_pause(self, parent)


## Старый корень конца. Конец рисует оболочка.
func _build_end(parent: Node) -> Control:
	return _dead_roots.build_end(self, parent)


## Затемнение на паузе и конце.
func _dim_overlay(parent: Node) -> Control:
	return _dead_roots.dim_overlay(parent)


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
	_weapon_view.paint_slots(self, weapon, active)


## Строки подсказок.
func _fill_hints() -> void:
	_hint_view.fill(self)


## Капсула одной подсказки.
func _capsule(text: String) -> PanelContainer:
	return _hint_view.capsule(self, text)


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
		_armor_label,
		_kit_label,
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


## Цифры одной ширины, чтобы обойма не прыгала.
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
