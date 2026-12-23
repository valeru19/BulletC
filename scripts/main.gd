## Собирает окружение и ведёт игровой контекст.
## Пол, стены, проёмы, зажим камеры — модули в scripts/world/.
## Связан с: flow.gd (состояния), shell.gd (меню), night.gd, siege.gd.
## Док: docs/IMPLEMENTED.md › Мир и состояния; README.md › Запуск; docs/CODE_GUIDE.md
extends Node3D

const Config := preload("res://scripts/data/config.gd")
const Binds := preload("res://scripts/boot/binds.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")
const WaveScript := preload("res://scripts/world/wave_manager.gd")
const HudScript := preload("res://scripts/ui/hud.gd")
const BusScript := preload("res://scripts/runtime/event_bus.gd")
const PoolScript := preload("res://scripts/combat/pool.gd")
const BulletScript := preload("res://scripts/combat/bullet.gd")
const EffectsScript := preload("res://scripts/fx/effects.gd")
const SoundScript := preload("res://scripts/fx/sound.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const FlowScript := preload("res://scripts/runtime/flow.gd")
const ShellScript := preload("res://scripts/ui/shell.gd")
const Layout := preload("res://scripts/world/layout.gd")
const RoomFillScript := preload("res://scripts/world/room_fill.gd")
const SideScript := preload("res://scripts/ui/side_panel.gd")
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")
const Biomes := preload("res://scripts/data/biomes.gd")
const TacticsScript := preload("res://scripts/world/tactics.gd")
const NightScript := preload("res://scripts/world/night.gd")
const SiegeScript := preload("res://scripts/world/siege.gd")
const FadeScript := preload("res://scripts/world/cover_fade.gd")
const RoomShell := preload("res://scripts/world/room_shell.gd")
const RoomPortals := preload("res://scripts/world/room_portals.gd")
const CameraRig := preload("res://scripts/world/camera_rig.gd")
const RoomLoot := preload("res://scripts/world/room_loot.gd")
const RoomRun := preload("res://scripts/world/room_run.gd")

var _fill: RefCounted
var rig: RefCounted
var walls: RefCounted
var portals: RefCounted
var loot: RefCounted
var room_run: RefCounted
var _camera: Camera3D
var _player: Node3D
var _running: bool = false
var _pool: Node = null
var _environment: Environment
var _light: DirectionalLight3D
var _glow_base: float = 0.0
var _floor_material: StandardMaterial3D
var _wall_materials: Array[StandardMaterial3D] = []
var _lights_on: bool = false
var _layout: Dictionary = { }
var _arena_seed: int = 0
var _preview_salt: int = 0
var _debug: Label
var _window_slot: int = 0
var _stress_slot: int = 0
var _stress_left: int = 0
var _stress_kinds: Array[StringName] = [
	&"runner",
	&"shooter",
	&"swarm",
	&"charger",
	&"heavy",
	&"shield",
	&"grenadier",
	&"sniper",
]


## Собирает сцену: шина, тактика, арена, игрок, волны, интерфейс, операция, меню.
func _ready() -> void:
	_fill = RoomFillScript.new()
	_fill.host = self
	rig = CameraRig.new()
	rig.setup(self)
	walls = RoomShell.new()
	walls.setup(self)
	portals = RoomPortals.new()
	portals.setup(self)
	loot = RoomLoot.new()
	loot.setup(self)
	room_run = RoomRun.new()
	room_run.setup(self)
	get_tree().root.close_requested.connect(_on_close)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Binds.register()
	_build_bus()
	var night := Node.new()
	night.name = "Night"
	night.set_script(NightScript)
	add_child(night)
	var siege := Node.new()
	siege.name = "Siege"
	siege.set_script(SiegeScript)
	add_child(siege)
	var tactics := Node.new()
	tactics.name = "Tactics"
	tactics.set_script(TacticsScript)
	add_child(tactics)
	var fade := Node.new()
	fade.name = "CoverFade"
	fade.set_script(FadeScript)
	add_child(fade)
	var loadout := Node.new()
	loadout.name = "Loadout"
	loadout.set_script(LoadoutScript)
	add_child(loadout)
	_build_effects()
	_build_arena()
	_build_player()
	rig.bind(_camera, _player)
	_build_waves()
	_build_pool()
	_build_hud()
	_build_side()
	loot.spawn_floor_gun(&"smg", Vector3(6.0, 0.4, 6.0), "rrrrrr", 40)
	var flow := Node.new()
	flow.name = "Flow"
	flow.set_script(FlowScript)
	add_child(flow)
	var shell := CanvasLayer.new()
	shell.name = "Shell"
	shell.set_script(ShellScript)
	add_child(shell)
	flow.call("boot")
	_build_debug_layer()
	if get_tree().get_nodes_in_group(&"covers").is_empty():
		present_map()


## Глушит звук и выходит.
func _on_close() -> void:
	var sound := get_node_or_null("Sound")
	if sound != null and sound.has_method(&"shutdown"):
		sound.call(&"shutdown")
	get_tree().quit()


## Забег в помещении или на зачистке, камера следует за игроком.
func is_running() -> bool:
	return _running


## Включает или выключает бой по команде flow.
## Зум не сбрасывается: ROOM→CLEARED снова зовёт set_playing(true).
func set_playing(playing: bool) -> void:
	var was_running := _running
	_running = playing
	if playing:
		if not was_running:
			rig.apply_zoom(true)
		return
	var sound := get_node_or_null("Sound")
	if sound != null and sound.has_method(&"hush_game"):
		sound.call(&"hush_game")


## Конец операции: победа или смерть. Состояние пишет flow.
func end_game(victory: bool, why: String = "") -> void:
	if not _running:
		return
	Engine.time_scale = 1.0
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		_running = false
		return
	flow.set("victory", victory)
	var text := why
	if text == "":
		text = "Операция выполнена" if victory else "Операция провалена"
	flow.set("reason", text)
	flow.call("change", flow.State.RUN_END)


## Камера за игроком в бою, облёт меню. Тряска и хит-стоп живут в rig.
func _process(delta: float) -> void:
	_drain_stress()
	if rig != null:
		rig.tick(delta, _running)


## H прячет подсказки, M открывает карту после зачистки. F3/F4/F6 — отладка.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"zoom_in"):
		rig.nudge_zoom(-1, _running)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"zoom_out"):
		rig.nudge_zoom(1, _running)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"hints"):
		var hud := get_tree().get_first_node_in_group(&"hud")
		if hud != null and hud.has_method(&"toggle_hints"):
			hud.call(&"toggle_hints")
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"map"):
		var flow := get_tree().get_first_node_in_group(&"flow")
		if flow != null and int(flow.get("state")) == int(flow.State.CLEARED):
			flow.call(&"leave_to_map")
			get_viewport().set_input_as_handled()
		return
	if not OS.is_debug_build() or not event is InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_F3:
		_debug.visible = not _debug.visible
		_debug.text = _debug_text()
	elif key.keycode == KEY_F4:
		_preview_salt += 1
		_preview_arena()
	elif key.keycode == KEY_F6:
		_cycle_window()
	elif key.keycode == KEY_F7:
		_start_stress()


## Собирает свет, камеру, пол и стены.
func _build_arena() -> void:
	_build_environment()
	_build_light()
	_build_camera()
	room_run.build_floor()
	room_run.build_walls()


## Небо, туман и свечение.
func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Config.BACKGROUND_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Config.AMBIENT_COLOR
	environment.ambient_light_energy = Config.AMBIENT_ENERGY
	environment.glow_enabled = true
	environment.glow_intensity = Config.GLOW_INTENSITY
	environment.fog_enabled = false
	_glow_base = Config.GLOW_INTENSITY
	world.environment = environment
	_environment = environment
	add_child(world)


## Направленный свет объекта.
func _build_light() -> void:
	var light := DirectionalLight3D.new()
	_light = light
	light.light_energy = Config.LIGHT_ENERGY
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 36.0
	light.shadow_bias = 0.05
	var yaw: float = deg_to_rad(Config.LIGHT_YAW_DEGREES)
	var elevation: float = deg_to_rad(Config.LIGHT_ELEVATION_DEGREES)
	var offset := Vector3(sin(yaw) * cos(elevation), sin(elevation), cos(yaw) * cos(elevation))
	light.position = Config.PLAYER_SPAWN + offset
	add_child(light)
	light.look_at(Config.PLAYER_SPAWN, Vector3.UP)


## Камера сверху под углом.
func _build_camera() -> void:
	var camera := Camera3D.new()
	camera.current = true
	rig.zoom_index = Config.CAMERA_ZOOM_START
	rig.offset = Config.camera_offset_at(Config.zoom_distance(rig.zoom_index))
	camera.position = Config.PLAYER_SPAWN + rig.offset
	add_child(camera)
	camera.add_to_group(&"camera")
	camera.look_at(Config.PLAYER_SPAWN, Vector3.UP)
	_camera = camera


## Узлы вспышек и звука.
func _build_effects() -> void:
	var effects := Node.new()
	effects.name = "Effects"
	effects.set_script(EffectsScript)
	add_child(effects)
	var sound := Node.new()
	sound.name = "Sound"
	sound.set_script(SoundScript)
	add_child(sound)


## Полный экран, vsync, тряска и качество эффектов.
func apply_video(data: Dictionary) -> void:
	if rig != null:
		rig.shake_scale = float(data.get("shake", Config.SHAKE_SCALE_DEFAULT))
	var effects := get_node_or_null("Effects")
	if effects != null and effects.has_method(&"set_quality"):
		effects.call(&"set_quality", int(data.get("fx", Config.FX_QUALITY_DEFAULT)))
	if DisplayServer.get_name() == "headless":
		return
	var window_mode := DisplayServer.WINDOW_MODE_WINDOWED
	if bool(data.get("fullscreen", true)):
		window_mode = DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(window_mode)
	var vsync_mode := DisplayServer.VSYNC_DISABLED
	if bool(data.get("vsync", true)):
		vsync_mode = DisplayServer.VSYNC_ENABLED
	DisplayServer.window_set_vsync_mode(vsync_mode)
	var quality := int(data.get("fx", Config.FX_QUALITY_DEFAULT))
	if _environment != null:
		_environment.glow_enabled = quality > 0
		_environment.fog_enabled = false
		var glow := Config.GLOW_INTENSITY
		if quality > 1:
			glow *= 1.35
		_environment.glow_intensity = glow
		_glow_base = glow
	if _light != null:
		_light.shadow_enabled = quality > 0


## Шина убийств и попаданий.
func _build_bus() -> void:
	var bus := Node.new()
	bus.name = "EventBus"
	bus.set_script(BusScript)
	add_child(bus)


## Склад пуль. Создаётся после волн.
func _build_pool() -> void:
	var pool := Node.new()
	pool.name = "BulletPool"
	pool.set_script(PoolScript)
	add_child(pool)
	_pool = pool
	pool.call("setup", Config.BULLET_POOL_LIMIT, _make_bullet)
	pool.call("prewarm", 8)
	var weapon := _player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.call("set_pool", pool)
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call("set_pool", pool)


## Одна пуля для склада.
func _make_bullet() -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set("pool", _pool)
	_pool.add_child(bullet)
	return bullet


## Герой и ствол в руках.
func _build_player() -> void:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	var lift := Config.PLAYER_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE
	player.position = Config.PLAYER_SPAWN + Vector3(0.0, lift, 0.0)
	add_child(player)
	_player = player


## Укрытия с карты помещения.
func _build_covers() -> void:
	for kind: String in ["column", "box", "wood", "barrel"]:
		var row: Dictionary = Catalog.covers()[StringName(kind)]
		var spots: Array = row["positions"]
		for spot: Vector3 in spots:
			room_run.add_cover(spot, row)


## Показывает карту объекта, помещения ещё нет.
func present_map() -> void:
	if not get_tree().get_nodes_in_group(&"covers").is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_arena_seed = 11
	_layout = Layout.make_arena(rng, 0, Config.ARENA_SIZE_SMALL, 2)
	room_run.apply_layout(_layout)


## Собирает помещение по узлу карты: сетка, враги, награды.
func enter_room() -> void:
	if room_run != null:
		room_run.enter_room()


func _resume_fight(fight: Dictionary, waves: Node) -> void:
	if room_run != null:
		room_run.resume_fight(fight, waves)


func room_cleared() -> void:
	if room_run != null:
		room_run.room_cleared()


func pull_switch(at: Vector3 = Vector3.ZERO) -> void:
	if room_run != null:
		room_run.pull_switch(at)


func _apply_layout(layout: Dictionary) -> void:
	if room_run != null:
		room_run.apply_layout(layout)


func _apply_look(biome: int, layout: Dictionary = { }) -> void:
	if room_run != null:
		room_run.apply_look(biome, layout)


func _calm_turrets() -> void:
	if room_run != null:
		room_run.calm_turrets()


func room_layout() -> Dictionary:
	return { } if room_run == null else room_run.room_layout()


func _build_side() -> void:
	var panel := CanvasLayer.new()
	panel.name = "Offers"
	panel.set_script(SideScript)
	add_child(panel)


## Отладка: следующий тестовый размер окна.
func _cycle_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var sizes := Config.ui_test_sizes()
	if sizes.is_empty():
		return
	_window_slot = (_window_slot + 1) % sizes.size()
	var next := sizes[_window_slot]
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(next)


## Подсказка после зачистки. На последней пункте снабжения пишет, что снабженец последний.
func _cleared_hint() -> String:
	var flow := get_tree().get_first_node_in_group(&"flow")
	var Text := preload("res://scripts/data/text_ru.gd")
	var text := "%s. %s. %s." % [
		Text.action_line(&"magnet", "Расходник"),
		Text.action_line(&"dodge", "Уклонение"),
		Text.action_line(&"interact", "Взаимодействие"),
	]
	if flow != null and bool(flow.call(&"last_merchant_floor")):
		var node: Dictionary = flow.call(&"current_node")
		if not node.is_empty() and StringName(node.get("type", &"")) == Layout.ROOM_SHOP:
			text += " Последний пункт снабжения."
	return text


## Выбор ряда тумбы или пункта снабжения. Счёт ведёт room_fill.
func apply_offer(offer: Dictionary) -> bool:
	return _fill.apply_offer(offer)


## Отладка: пересобирает помещение другим сидом.
func _preview_arena() -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null or _layout.is_empty():
		return
	var state := int(flow.get("state"))
	if state != int(flow.State.CLEARED) and state != int(flow.State.MAP):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _arena_seed + _preview_salt
	var exits := (_layout.get("doors", []) as Array).size()
	_layout = Layout.make_arena(
		rng,
		int(_layout.get("biome", 0)),
		int(_layout.get("radius", Config.ARENA_SIZE_SMALL)),
		maxi(1, exits),
		StringName(_layout.get("room_type", Layout.ROOM_COMBAT)),
	)
	_apply_layout(_layout)
	if state == int(flow.State.CLEARED):
		if portals != null:
			portals.open_doors()
	_debug.visible = true
	_debug.text = _debug_text()


## F7: стресс-пачка 20/30/40/50 в текущем помещении. Только debug-сборка.
func _start_stress() -> void:
	if not OS.is_debug_build() or not _running or _player == null:
		return
	var sizes: Array[int] = Config.STRESS_PACK
	_stress_slot = (_stress_slot + 1) % sizes.size()
	_stress_left = int(sizes[_stress_slot])
	_debug.visible = true
	_debug.text = "F7 стресс %d (очередь %d)" % [_stress_left, _stress_left]


func _drain_stress() -> void:
	if not OS.is_debug_build() or not _running:
		_stress_left = 0
		return
	if _stress_left <= 0 or _player == null:
		return
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves == null or not waves.has_method(&"debug_force_spawn"):
		_stress_left = 0
		return
	var burst := mini(4, _stress_left)
	for index: int in burst:
		var kind: StringName = _stress_kinds[(_stress_left + index) % _stress_kinds.size()]
		var yaw := TAU * float(_stress_left) / 12.0
		var at := _player.global_position + Vector3(cos(yaw) * 10.0, 0.0, sin(yaw) * 10.0)
		waves.call(&"debug_force_spawn", String(kind), at)
		_stress_left -= 1
	if _debug != null:
		_debug.visible = true
		_debug.text = "F7 живых ~%d, очередь %d" % [get_tree().get_nodes_in_group(&"enemies").size(), _stress_left]


## Текст слоя F3.
func _debug_text() -> String:
	if _layout.is_empty():
		return "Арена ещё не собрана"
	var radius := int(_layout.get("radius", 6))
	var blocked: Dictionary = { }
	for cover: Dictionary in _layout.get("covers", []):
		blocked[Vector2i(int(cover["x"]), int(cover["z"]))] = str(cover["kind"]).substr(0, 1)
	var spawns: Dictionary = { }
	for spawn: Dictionary in _layout.get("spawns", []):
		spawns[Vector2i(int(spawn["x"]), int(spawn["z"]))] = true
	var doors: Dictionary = { }
	for door: Dictionary in _layout.get("doors", []):
		doors[Vector2i(int(door["x"]), int(door["z"]))] = true
	var player_cell: Dictionary = _layout.get("player", { })
	var start := Vector2i(int(player_cell.get("x", 0)), int(player_cell.get("z", 0)))
	var lines: PackedStringArray = PackedStringArray()
	var tries := int(_layout.get("attempts", 1))
	lines.append("Код арены %d, попытка %d" % [_arena_seed + _preview_salt, tries])
	var template_names: PackedStringArray = _layout.get("names", PackedStringArray())
	lines.append("Шаблоны: %s" % ", ".join(template_names))
	for z: int in range(radius, -radius - 1, -1):
		var row := ""
		for x: int in range(-radius, radius + 1):
			var cell := Vector2i(x, z)
			if cell == start:
				row += "И"
			elif spawns.has(cell):
				row += "В"
			elif doors.has(cell):
				row += "Д"
			elif blocked.has(cell):
				row += String(blocked[cell])
			elif x == 0 or x == 1:
				row += "+"
			else:
				row += "."
		lines.append(row)
	return "\n".join(lines)


## Слой отладочного текста.
func _build_debug_layer() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 25
	add_child(layer)
	_debug = Label.new()
	_debug.position = Vector2(12, 12)
	_debug.add_theme_color_override(&"font_color", Config.UI_NEON)
	_debug.visible = false
	layer.add_child(_debug)


## Удаляет все узлы группы.
func free_group(group_name: StringName) -> void:
	for node in get_tree().get_nodes_in_group(group_name):
		node.queue_free()


## Менеджер пачек.
func _build_waves() -> void:
	var waves := Node.new()
	waves.set_script(WaveScript)
	add_child(waves)


## Интерфейс боя.
func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.set_script(HudScript)
	add_child(hud)

