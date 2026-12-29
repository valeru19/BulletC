## Собирает окружение и ведёт игровой контекст.
## Пол, стены, проёмы, зажим камеры — модули в scripts/world/.
## Связан с: flow.gd (состояния), shell.gd (меню), night.gd (ночь), siege.gd (осада).
## Док: docs/IMPLEMENTED.md › Мир и состояния; README.md › Запуск; docs/CODE_GUIDE.md
extends Node3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает binds.gd.
const Binds := preload("res://scripts/runtime/binds.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает wave_manager.gd.
const WaveScript := preload("res://scripts/world/wave_manager.gd")
## Подключает hud.gd.
const HudScript := preload("res://scripts/ui/hud/hud.gd")
## Подключает event_bus.gd.
const BusScript := preload("res://scripts/runtime/event_bus.gd")
## Подключает pool.gd.
const PoolScript := preload("res://scripts/combat/pool.gd")
## Подключает bullet.gd.
const BulletScript := preload("res://scripts/combat/bullet.gd")
## Подключает effects.gd.
const EffectsScript := preload("res://scripts/fx/effects.gd")
## Подключает sound.gd.
const SoundScript := preload("res://scripts/fx/sound.gd")
## Подключает flow.gd.
const FlowScript := preload("res://scripts/runtime/flow.gd")
## Подключает shell.gd.
const ShellScript := preload("res://scripts/ui/shell.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает room_fill.gd.
const RoomFillScript := preload("res://scripts/world/room/room_fill.gd")
## Подключает side_panel.gd.
const SideScript := preload("res://scripts/ui/side_panel.gd")
## Подключает loadout.gd.
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")
## Подключает biomes.gd (карточки объектов).
const Biomes := preload("res://scripts/data/biomes.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает night.gd.
const NightScript := preload("res://scripts/world/night/night.gd")
## Подключает siege.gd.
const SiegeScript := preload("res://scripts/world/siege/siege.gd")
## Подключает cover_fade.gd.
const FadeScript := preload("res://scripts/world/cover/cover_fade.gd")
## Подключает room_shell.gd.
const RoomShell := preload("res://scripts/world/room/room_shell.gd")
## Подключает room_portals.gd.
const RoomPortals := preload("res://scripts/world/room/room_portals.gd")
## Подключает camera_rig.gd.
const CameraRig := preload("res://scripts/world/camera_rig.gd")
## Подключает room_loot.gd.
const RoomLoot := preload("res://scripts/world/room/room_loot.gd")
## Подключает room_run.gd.
const RoomRun := preload("res://scripts/world/room/room_run.gd")
## Подключает debug_f7.gd.
const DebugF7 := preload("res://scripts/world/debug_f7.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Сумка ссылок сцены: герой, волны, камера, склад пуль, ход операции.
var ctx: RefCounted
## Бой в помещении или на зачистке: камера следует за героем.
var _running: bool = false


## Собирает сцену: контекст, шина, тактика, арена, герой, волны, панели боя, операция, меню.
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
	ctx.night = night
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
	var camera: Camera3D = ctx.camera
	var hero: Node3D = ctx.player
	ctx.rig.bind(camera, hero)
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


## Глушит звук через shutdown и закрывает окно.
func _on_close() -> void:
	var sound := get_node_or_null("Sound")
	if sound != null and sound.has_method(&"shutdown"):
		sound.call(&"shutdown")
	get_tree().quit()


## Сбрасывает SceneContext.current (текущий контекст сцены), если хозяин — этот узел.
func _exit_tree() -> void:
	if SceneContext.current != null and SceneContext.current.host == self:
		SceneContext.current = null


## Операция в помещении или на зачистке: камера следует за героем.
func is_running() -> bool:
	return _running


## Включает или выключает бой по команде flow.gd (ход операции).
## Зум не сбрасывается: переход из помещения на зачистку снова зовёт set_playing(true).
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


## Конец операции: победа или смерть. Состояние пишет flow.gd (ход операции).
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


## Камера за героем в бою, облёт меню. Тряска и остановка кадра живут в rig (камера).
func _process(delta: float) -> void:
	if ctx != null and ctx.debug != null:
		ctx.debug.tick(delta)
	if ctx != null and ctx.rig != null:
		ctx.rig.tick(delta, _running)


## Зум камеры, действие hints (подсказки), действие map (карта после зачистки). F3/F4/F6/F7 — отладка.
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


## Полный экран, vsync, тряска и качество эффектов.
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
	if ctx != null and ctx.world_environment != null:
		ctx.world_environment.glow_enabled = quality > 0
		ctx.world_environment.fog_enabled = false
		var glow := Config.GLOW_INTENSITY
		if quality > 1:
			glow *= 1.35
		ctx.world_environment.glow_intensity = glow
		ctx.glow_base = glow
	if ctx != null and ctx.world_light != null:
		ctx.world_light.shadow_enabled = quality > 0


## Показывает карту объекта: помещения боя ещё нет, ставит превью раскладки.
func present_map() -> void:
	if not get_tree().get_nodes_in_group(&"covers").is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	ctx.arena_seed = 11
	ctx.layout = Layout.make_arena(rng, 0, Config.ARENA_SIZE_SMALL, 2)
	ctx.room_run.apply_layout(ctx.layout)


## Подсказка после зачистки. На последнем объекте в пункте снабжения пишет, что снабженец последний.
func cleared_hint() -> String:
	return _cleared_hint()


## Собирает строку подсказки зачистки: магнит, уклонение, взаимодействие; на последнем объекте — снабженец.
func _cleared_hint() -> String:
	var flow := get_tree().get_first_node_in_group(&"flow")
	var Text := preload("res://scripts/data/text_ru.gd")
	var text := "%s. %s. %s." % [
		Text.action_line(&"magnet", "Притянуть лут"),
		Text.action_line(&"dodge", "Уклонение"),
		Text.action_line(&"interact", "Взаимодействие"),
	]
	if flow != null and bool(flow.call(&"last_merchant_floor")):
		var node: Dictionary = flow.call(&"current_node")
		if not node.is_empty() and StringName(node.get("type", &"")) == Layout.ROOM_SHOP:
			text += " Последний пункт снабжения."
	return text


## Удаляет все узлы группы через queue_free.
func free_group(group_name: StringName) -> void:
	for node in get_tree().get_nodes_in_group(group_name):
		node.queue_free()


## Создаёт event_bus.gd (шина убийств, попаданий и выстрелов) и кладёт ссылку в ctx.
func _build_bus() -> void:
	var bus := Node.new()
	bus.name = "EventBus"
	bus.set_script(BusScript)
	add_child(bus)
	ctx.bus = bus


## Создаёт effects.gd (вспышки, кровь, обломки) и sound.gd (процедурный звук).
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


## Собирает свет, камеру, пол и стены через walls, rig и room_run.
func _build_arena() -> void:
	var walls: RefCounted = ctx.walls
	var rig: RefCounted = ctx.rig
	var room_run: RefCounted = ctx.room_run
	walls.build_environment()
	walls.build_light()
	rig.build_camera()
	room_run.build_floor()
	room_run.build_walls()


## Создаёт героя (player.gd) и кладёт ссылку в ctx. Ствол вешает сам герой.
func _build_player() -> void:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	var lift := Config.PLAYER_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE
	player.position = Config.PLAYER_SPAWN + Vector3(0.0, lift, 0.0)
	add_child(player)
	ctx.player = player


## Создаёт wave_manager.gd (узел, который по таймеру выпускает группы противника в помещение).
func _build_waves() -> void:
	var waves := Node.new()
	waves.set_script(WaveScript)
	add_child(waves)
	ctx.waves = waves


## Создаёт hud.gd (панели боя: ствол, жизнь, подсказки) и кладёт ссылку в ctx.
func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.set_script(HudScript)
	add_child(hud)
	ctx.hud = hud


## Создаёт side_panel.gd (список рядов тумбы и снабженца) как слой Offers.
func _build_side() -> void:
	var panel := CanvasLayer.new()
	panel.name = "Offers"
	panel.set_script(SideScript)
	add_child(panel)


## Создаёт pool.gd (склад повторно используемых снарядов) после волн и отдаёт склад герою и волнам.
func _build_pool() -> void:
	var pool := Node.new()
	pool.name = "BulletPool"
	pool.set_script(PoolScript)
	add_child(pool)
	ctx.pool = pool
	pool.call("setup", Config.BULLET_POOL_LIMIT, _make_bullet)
	pool.call("prewarm", 8)
	var hero: Node3D = ctx.player
	var weapon: Node = hero.get_node_or_null("Weapon")
	if weapon != null:
		weapon.call("set_pool", pool)
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call("set_pool", pool)


## Фабрика тела пули для pool (склад повторно используемых снарядов, чтобы каждый выстрел не создавал новый узел).
func _make_bullet() -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set("pool", ctx.pool)
	ctx.pool.add_child(bullet)
	return bullet
