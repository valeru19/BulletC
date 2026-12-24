## Сущность: главная сцена (узел Main, единственный игровой мир).
## Собирает узлы и отдаёт ход операции. Сама не считает урон, не рисует меню, не выпускает пачки.
## Атрибуты: ctx — контекст сцены (ссылки на модули); player_body — герой; pool — склад пуль;
## layout — план текущего помещения; lights_on — горит ли свет комнаты.
## Модули (камера, стены, двери, лут…) — не наследование, а поля ctx. Карта: scripts/README.md.
## Док: docs/IMPLEMENTED.md › Мир и состояния; README.md › Запуск; docs/CODE_GUIDE.md
extends Node3D

const Config := preload("res://scripts/data/config.gd")
const Binds := preload("res://scripts/runtime/binds.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")
const WaveScript := preload("res://scripts/world/wave_manager.gd")
const HudScript := preload("res://scripts/ui/hud/hud.gd")
const BusScript := preload("res://scripts/runtime/event_bus.gd")
const PoolScript := preload("res://scripts/combat/pool.gd")
const BulletScript := preload("res://scripts/combat/bullet.gd")
const EffectsScript := preload("res://scripts/fx/effects.gd")
const SoundScript := preload("res://scripts/fx/sound.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const FlowScript := preload("res://scripts/runtime/flow.gd")
const ShellScript := preload("res://scripts/ui/shell.gd")
const Layout := preload("res://scripts/world/room/layout.gd")
const RoomFillScript := preload("res://scripts/world/room/room_fill.gd")
const SideScript := preload("res://scripts/ui/side_panel.gd")
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")
const Biomes := preload("res://scripts/data/biomes.gd")
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
const NightScript := preload("res://scripts/world/night/night.gd")
const SiegeScript := preload("res://scripts/world/siege/siege.gd")
const FadeScript := preload("res://scripts/world/cover/cover_fade.gd")
const RoomShell := preload("res://scripts/world/room/room_shell.gd")
const RoomPortals := preload("res://scripts/world/room/room_portals.gd")
const CameraRig := preload("res://scripts/world/camera_rig.gd")
const RoomLoot := preload("res://scripts/world/room/room_loot.gd")
const RoomRun := preload("res://scripts/world/room/room_run.gd")
const DebugF7 := preload("res://scripts/world/debug_f7.gd")
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Контекст сцены: сумка ссылок на камеру, волны, HUD, flow и остальные модули.
var ctx: RefCounted
var _camera: Camera3D
## Герой (CharacterBody3D со скриптом player.gd).
var _player: Node3D
## true, пока идёт стычка или зачистка (камера следует за героем, враги ходят).
var _running: bool = false
## Склад пуль (pool.gd): выдаёт снаряд на выстрел, не создаёт узел каждый раз.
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
## План помещения (где пол, двери, точки спавна). Тот же словарь, что `_layout`, без копии — модули
## читают это поле.
var layout: Dictionary:
	get:
		return _layout
	set(value):
		_layout = value
var arena_seed: int:
	get:
		return _arena_seed
	set(value):
		_arena_seed = value
var preview_salt: int:
	get:
		return _preview_salt
	set(value):
		_preview_salt = value
var pool: Node:
	get:
		return _pool
	set(value):
		_pool = value
var player_body: Node3D:
	get:
		return _player
	set(value):
		_player = value
var lights_on: bool:
	get:
		return _lights_on
	set(value):
		_lights_on = value
var floor_material: StandardMaterial3D:
	get:
		return _floor_material
	set(value):
		_floor_material = value
var wall_materials: Array[StandardMaterial3D]:
	get:
		return _wall_materials
	set(value):
		_wall_materials = value
var world_environment: Environment:
	get:
		return _environment
	set(value):
		_environment = value
var world_light: DirectionalLight3D:
	get:
		return _light
	set(value):
		_light = value
var glow_base: float:
	get:
		return _glow_base
	set(value):
		_glow_base = value


func get_layout() -> Dictionary:
	return _layout


## Старт сцены: создаёт модули мира, героя, выпуск групп, HUD, ход операции (flow) и оболочку меню
## (shell).
func _ready() -> void:
	ctx = SceneContext.new()
	ctx.host = self
	ctx.fill = RoomFillScript.new()
	ctx.fill.setup(self)
	ctx.rig = CameraRig.new()
	ctx.rig.setup(self)
	ctx.walls = RoomShell.new()
	ctx.walls.setup(self)
	ctx.portals = RoomPortals.new()
	ctx.portals.setup(self)
	ctx.loot = RoomLoot.new()
	ctx.loot.setup(self)
	ctx.room_run = RoomRun.new()
	ctx.room_run.setup(self)
	ctx.debug = DebugF7.new()
	ctx.debug.setup(self)
	SceneContext.current = ctx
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
	ctx.tactics = tactics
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
	ctx.rig.bind(_camera, _player)
	_build_waves()
	_build_pool()
	_build_hud()
	_build_side()
	ctx.loot.spawn_floor_gun(&"smg", Vector3(6.0, 0.4, 6.0), "rrrrrr", 40)
	var flow := Node.new()
	flow.name = "Flow"
	flow.set_script(FlowScript)
	add_child(flow)
	ctx.flow = flow
	var shell := CanvasLayer.new()
	shell.name = "Shell"
	shell.set_script(ShellScript)
	add_child(shell)
	flow.call("boot")
	ctx.debug.build_layer()
	if get_tree().get_nodes_in_group(&"covers").is_empty():
		present_map()


## Закрытие окна: глушит звук (shutdown у sound) и завершает процесс.
func _on_close() -> void:
	var sound := get_node_or_null("Sound")
	if sound != null and sound.has_method(&"shutdown"):
		sound.call(&"shutdown")
	get_tree().quit()


func _exit_tree() -> void:
	if SceneContext.current != null and SceneContext.current.host == self:
		SceneContext.current = null


## Идёт ли сейчас стычка или зачистка (герой управляется, камера за ним).
func is_running() -> bool:
	return _running


## Включает или выключает стычку по команде flow (ход операции).
## Зум камеры не сбрасывается: из помещения в зачистку flow снова зовёт set_playing(true).
func set_playing(playing: bool) -> void:
	var was_running := _running
	_running = playing
	if playing:
		if not was_running:
			ctx.rig.apply_zoom(true)
		return
	var sound := get_node_or_null("Sound")
	if sound != null and sound.has_method(&"hush_game"):
		sound.call(&"hush_game")


## Победа или гибель героя: просит flow (ход операции) перейти в экран итога.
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


## Каждый кадр: отладка F7 и камера (rig: слежение, зум, тряска). Сама сцена не двигает героя.
func _process(delta: float) -> void:
	if ctx != null and ctx.debug != null:
		ctx.debug.tick(delta)
	if ctx != null and ctx.rig != null:
		ctx.rig.tick(delta, _running)


## Клавиши сцены: зум −/+, H прячет подсказки HUD, M — карта после зачистки. F3/F4/F6/F7 — только
## debug.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"zoom_in"):
		ctx.rig.nudge_zoom(-1, _running)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"zoom_out"):
		ctx.rig.nudge_zoom(1, _running)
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
	if (
		key.keycode == KEY_F3 or key.keycode == KEY_F4
		or key.keycode == KEY_F6 or key.keycode == KEY_F7
	):
		ctx.debug.handle_key(key)


## Применяет настройки картинки: полный экран, V-Sync, сила тряски камеры, качество вспышек.
func apply_video(data: Dictionary) -> void:
	if ctx != null and ctx.rig != null:
		ctx.rig.shake_scale = float(data.get("shake", Config.SHAKE_SCALE_DEFAULT))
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


## Пока нет ящиков на сцене — показывает макет карты объекта (ещё не вошли в помещение).
func present_map() -> void:
	if not get_tree().get_nodes_in_group(&"covers").is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_arena_seed = 11
	_layout = Layout.make_arena(rng, 0, Config.ARENA_SIZE_SMALL, 2)
	ctx.room_run.apply_layout(_layout)


## Текст подсказки после зачистки помещения (магнит, уклонение, взаимодействие; у последнего
## снабженца — пометка).
func cleared_hint() -> String:
	return _cleared_hint()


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


## Снимает со сцены все узлы группы Godot (ящики, враги, двери) — уборка при смене помещения.
func free_group(group_name: StringName) -> void:
	for node in get_tree().get_nodes_in_group(group_name):
		node.queue_free()


## Создаёт event_bus (шина: «убит», «выстрел», «попадание»). Подписчики сами решают, что делать.
func _build_bus() -> void:
	var bus := Node.new()
	bus.name = "EventBus"
	bus.set_script(BusScript)
	add_child(bus)
	ctx.bus = bus


## Создаёт effects (вспышки, кровь) и sound (выстрелы, UI). На урон не влияют.
func _build_effects() -> void:
	var effects := Node.new()
	effects.name = "Effects"
	effects.set_script(EffectsScript)
	add_child(effects)
	ctx.effects = effects
	var sound := Node.new()
	sound.name = "Sound"
	sound.set_script(SoundScript)
	add_child(sound)


## Собирает пустую арену: небо, направленный свет, камера, пол и стены. Ящики ставит room_run позже.
func _build_arena() -> void:
	_build_environment()
	_build_light()
	_build_camera()
	ctx.room_run.build_floor()
	ctx.room_run.build_walls()


## Небо и свечение кадра (Environment). Туман выключен: мешает читать помещение.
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


## Солнце объекта (DirectionalLight3D): энергия и тени из настроек качества.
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


## Камера сверху под углом. Смещение и зум дальше крутит camera_rig (слежение за героем).
func _build_camera() -> void:
	var camera := Camera3D.new()
	camera.current = true
	ctx.rig.zoom_index = Config.CAMERA_ZOOM_START
	ctx.rig.offset = Config.camera_offset_at(Config.zoom_distance(ctx.rig.zoom_index))
	camera.position = Config.PLAYER_SPAWN + ctx.rig.offset
	add_child(camera)
	camera.add_to_group(&"camera")
	camera.look_at(Config.PLAYER_SPAWN, Vector3.UP)
	_camera = camera
	ctx.camera = camera


## Ставит героя (player.gd) в точку спавна. Ствол в руках создаёт сам герой узлом Weapon.
func _build_player() -> void:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	var lift := Config.PLAYER_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE
	player.position = Config.PLAYER_SPAWN + Vector3(0.0, lift, 0.0)
	add_child(player)
	_player = player
	ctx.player = player


## Ставит ящики и колонны по точкам каталога. Обычный вход в комнату идёт через room_run, не через
## эту функцию.
func _build_covers() -> void:
	for kind: String in ["column", "box", "wood", "barrel"]:
		var row: Dictionary = Catalog.covers()[StringName(kind)]
		var spots: Array = row["positions"]
		for spot: Vector3 in spots:
			ctx.room_run.add_cover(spot, row)


## Создаёт wave_manager (выпуск групп противника по таймеру). Следующая пачка не ждёт, пока умрёт
## предыдущая.
func _build_waves() -> void:
	var waves := Node.new()
	waves.set_script(WaveScript)
	add_child(waves)
	ctx.waves = waves


## Создаёт HUD (панели боя: патроны, жизнь, подсказки). Меню рисует shell, не этот слой.
func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.set_script(HudScript)
	add_child(hud)
	ctx.hud = hud


## Создаёт боковую панель выбора (тумба награды и снабженец). Не HUD и не экран меню.
func _build_side() -> void:
	var panel := CanvasLayer.new()
	panel.name = "Offers"
	panel.set_script(SideScript)
	add_child(panel)


## Создаёт pool (склад повторно используемых пуль) и отдаёт его стволу героя и выпуску групп
## (вражеские выстрелы).
## Склад после волн: волнам нужна ссылка, чтобы стрелок брал снаряд из того же пула.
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


## Фабрика одного тела пули (bullet.gd) для склада. Не выстрел: только создаёт узел, чтобы pool мог
## копить свободные снаряды.
func _make_bullet() -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set("pool", _pool)
	_pool.add_child(bullet)
	return bullet
