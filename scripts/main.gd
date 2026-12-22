## Корень сборки. Одна сцена, арена строится в _ready, автозагрузки нет.
## Пул пуль создаётся после менеджера волн.
## Здесь же вход в помещение, зум камеры, оболочка осады и ночной свет.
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
const PickupScript := preload("res://scripts/world/pickup.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const FlowScript := preload("res://scripts/runtime/flow.gd")
const ShellScript := preload("res://scripts/ui/shell.gd")
const Layout := preload("res://scripts/world/layout.gd")
const RoomFillScript := preload("res://scripts/world/room_fill.gd")
const DoorScript := preload("res://scripts/world/door.gd")
const Director := preload("res://scripts/world/director.gd")
const SideScript := preload("res://scripts/ui/side_panel.gd")
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")
const Relics := preload("res://scripts/data/relics.gd")
const Biomes := preload("res://scripts/data/biomes.gd")
const HazardScript := preload("res://scripts/world/hazard.gd")
const FixtureScript := preload("res://scripts/world/fixture.gd")
const TacticsScript := preload("res://scripts/world/tactics.gd")
const NightScript := preload("res://scripts/world/night.gd")
const SiegeScript := preload("res://scripts/world/siege.gd")
const FadeScript := preload("res://scripts/world/cover_fade.gd")
const CoverKit := preload("res://scripts/world/cover_kit.gd")
const RoomShape := preload("res://scripts/world/room_shape.gd")
const RoomZones := preload("res://scripts/world/room_zones.gd")
const Archetypes := preload("res://scripts/data/archetypes.gd")

var _fill: RefCounted
var _camera: Camera3D
var _player: Node3D
var _camera_offset: Vector3 = Vector3.ZERO
var _zoom_index: int = Config.CAMERA_ZOOM_START
var _running: bool = false
var _pool: Node = null
var _environment: Environment
var _light: DirectionalLight3D
var _shake_scale: float = 1.0
var _shake: float = 0.0
var _push: Vector3 = Vector3.ZERO
var _hit_stop_until: int = 0
var _slow_until: int = 0
var _stop_seconds: float = 0.0
var _glow_until: int = 0
var _glow_base: float = 0.0
var _floor_material: StandardMaterial3D
var _wall_materials: Array[StandardMaterial3D] = []
var _lights_on: bool = false
var _layout: Dictionary = { }
var _box_count: int = 0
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
	_build_waves()
	_build_pool()
	_build_hud()
	_build_side()
	spawn_floor_gun(&"smg", Vector3(6.0, 0.4, 6.0), "rrrrrr", 40)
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
			_apply_zoom(true)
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


## Камера за игроком в бою, облёт меню. Тряска и хит-стоп живут здесь.
func _process(delta: float) -> void:
	_drain_stress()
	if _camera == null or _player == null:
		return
	if not _running:
		var angle := float(Time.get_ticks_msec()) * 0.001 * Config.MENU_ORBIT_SPEED
		var radius := Config.CAMERA_DISTANCE * 0.55
		var orbit := Vector3(sin(angle) * radius, _camera_offset.y, cos(angle) * radius)
		_camera.global_position = orbit
		_camera.look_at(Vector3.ZERO, Vector3.UP)
		return
	var target: Vector3 = _player.global_position + _camera_offset
	var blend: float = 1.0 - exp(-Config.CAMERA_FOLLOW_SPEED * delta)
	var now := Time.get_ticks_msec()
	if now >= _hit_stop_until:
		if now < _slow_until:
			Engine.time_scale = Config.BOSS_SLOW_SCALE
		else:
			Engine.time_scale = 1.0
	if _environment != null and _glow_until > 0 and Time.get_ticks_msec() >= _glow_until:
		_environment.glow_enabled = true
		_environment.fog_enabled = false
		_environment.glow_intensity = _glow_base
		_glow_until = 0
	var kick := Vector3.ZERO
	if _shake > 0.0:
		kick = Vector3(randf_range(-_shake, _shake), 0.0, randf_range(-_shake, _shake))
		_shake = move_toward(_shake, 0.0, Config.SHAKE_DECAY * delta)
	_push = _push.move_toward(Vector3.ZERO, Config.SHAKE_DECAY * 3.0 * delta)
	var cam_at := _camera.global_position.lerp(target + kick + _push, blend)
	cam_at = _clamp_camera(cam_at, _player.global_position)
	_camera.global_position = cam_at
	_camera.look_at(_player.global_position, Vector3.UP)


## H прячет подсказки, M открывает карту после зачистки. F3/F4/F6 — отладка.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"zoom_in"):
		_nudge_zoom(-1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"zoom_out"):
		_nudge_zoom(1)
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
	_build_floor()
	_build_walls()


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
	_zoom_index = Config.CAMERA_ZOOM_START
	_camera_offset = Config.camera_offset_at(Config.zoom_distance(_zoom_index))
	camera.position = Config.PLAYER_SPAWN + _camera_offset
	add_child(camera)
	camera.add_to_group(&"camera")
	camera.look_at(Config.PLAYER_SPAWN, Vector3.UP)
	_camera = camera


## Зум только в бою, не в паузе и не в меню.
func _zoom_allowed() -> bool:
	if not _running:
		return false
	if get_tree().paused:
		return false
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return false
	var state := int(flow.get(&"state"))
	if state != flow.State.ROOM and state != flow.State.CLEARED:
		return false
	var shell := get_tree().get_first_node_in_group(&"shell")
	if shell != null:
		var stage: Control = shell.get(&"_stage") as Control
		if stage != null and stage.visible:
			return false
	return true


## Сдвигает шаг зума и сразу ставит смещение камеры.
func _nudge_zoom(delta: int) -> void:
	if not _zoom_allowed():
		return
	var next := Config.zoom_index(_zoom_index + delta)
	if next == _zoom_index:
		return
	_zoom_index = next
	_apply_zoom(true)


## Пишет смещение камеры по текущему шагу.
func _apply_zoom(snap: bool) -> void:
	_camera_offset = Config.camera_offset_at(Config.zoom_distance(_zoom_index))
	if not snap or _camera == null:
		return
	if _player != null and is_instance_valid(_player):
		_camera.global_position = _player.global_position + _camera_offset
		_camera.look_at(_player.global_position, Vector3.UP)
	else:
		_camera.global_position = Config.PLAYER_SPAWN + _camera_offset
		_camera.look_at(Config.PLAYER_SPAWN, Vector3.UP)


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


## Трясёт камеру.
func add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount * _shake_scale)


## Толкает камеру в сторону отдачи.
func add_kick(direction: Vector3, amount: float) -> void:
	if _shake_scale <= 0.0 or amount <= 0.0:
		return
	var flat := direction
	flat.y = 0.0
	if flat.length_squared() < 0.0001:
		return
	_push = flat.normalized() * amount * _shake_scale


## Насколько силён текущий толчок камеры.
func kick_length() -> float:
	return _push.length()


## Сколько ещё длится хит-стоп.
func stop_seconds() -> float:
	return _stop_seconds


## Полный экран, vsync, тряска и качество эффектов.
func apply_video(data: Dictionary) -> void:
	_shake_scale = float(data.get("shake", Config.SHAKE_SCALE_DEFAULT))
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


## Короткая вспышка свечения после сильного удара.
func bump_glow() -> void:
	if _environment == null or _glow_base <= 0.0:
		return
	_environment.fog_enabled = false
	_environment.glow_intensity = _glow_base * 1.8
	_glow_until = Time.get_ticks_msec() + 180


## Замирает время на долю секунды.
func hit_stop(seconds: float = Config.HIT_STOP_TIME) -> void:
	if Time.get_ticks_msec() < _hit_stop_until:
		return
	seconds = clampf(seconds, 0.0, Config.HIT_STOP_CAP)
	_stop_seconds = seconds
	Engine.time_scale = Config.HIT_STOP_SCALE
	_hit_stop_until = Time.get_ticks_msec() + int(seconds * 1000.0)


## Короткое замедление после удара босса.
func micro_slow() -> void:
	var now := Time.get_ticks_msec()
	var start := maxi(now, _hit_stop_until)
	_slow_until = start + int(Config.BOSS_SLOW_TIME * 1000.0)
	if now < _hit_stop_until:
		return
	Engine.time_scale = Config.BOSS_SLOW_SCALE


## Роняет патроны с трупа. Вид и число зависят от убитого и ствола в руках.
func drop_kill_ammo(place: Vector3, source: Node = null) -> void:
	var courier := source != null and source.has_meta(&"courier")
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var gun := &"rifle"
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
	var spot := place
	spot.y = 0.4
	spot.x += randf_range(-0.45, 0.45)
	spot.z += randf_range(-0.45, 0.45)
	var siege := get_tree().get_first_node_in_group(&"siege")
	if siege != null and bool(siege.call(&"active")):
		_siege_drop(spot, gun)
		return
	var kind: StringName = &"shell" if gun == &"shotgun" else &"ammo"
	var drop_kind := &"courier" if courier else _drop_kind(source)
	spawn_pickup(kind, spot, Config.roll_ammo(drop_kind), 0.0, gun)
	if courier or randf() < Config.DROP_HEAL_CHANCE:
		spawn_pickup(&"heal", spot + Vector3(0.35, 0.0, 0.2), Config.DROP_HEAL_AMOUNT, 0.0)


## Дроп осады: обычные 40%, бронебойные 20%, зажигательные 8%, гранаты 2%.
func _siege_drop(spot: Vector3, gun: StringName) -> void:
	var roll := randf()
	if roll < 0.40:
		var ammo := &"ammo" if gun != &"shotgun" else &"shell"
		spawn_pickup(ammo, spot, Config.roll_ammo(&"runner"), 0.0, gun)
	elif roll < 0.60:
		spawn_pickup(&"box", spot, 6, 0.0, gun, &"ap")
	elif roll < 0.68:
		spawn_pickup(&"box", spot, 6, 0.0, gun, &"fire")
	elif roll < 0.70:
		if randf() < 0.5:
			spawn_pickup(&"grenade", spot, 1, 0.0)
		else:
			spawn_pickup(&"box", spot, 1, 0.0, &"launcher", &"shrap")


## Какие патроны падают с этого трупа.
func _drop_kind(source: Node) -> StringName:
	if source == null:
		return &"runner"
	var raw: Variant = source.get(&"kind")
	if raw == null and source.has_meta(&"kind"):
		raw = source.get_meta(&"kind")
	if raw == null:
		return &"runner"
	return StringName(raw)


## Кладёт ствол на пол с заданной обоймой и запасом.
func spawn_floor_gun(
	id: StringName,
	place: Vector3,
	loaded: String,
	stock: int,
	ap_n: int = 0,
	fire_n: int = 0,
	shrap_n: int = 0,
) -> void:
	var pickup := Node3D.new()
	pickup.set_script(PickupScript)
	pickup.set("kind", &"gun")
	pickup.set("gun_id", id)
	pickup.set("rounds", loaded)
	pickup.set("amount", stock)
	pickup.set("ap_count", ap_n)
	pickup.set("fire_count", fire_n)
	pickup.set("shrap_count", shrap_n)
	pickup.position = place
	add_child(pickup)


## После боя иногда кладёт ещё не надетый ствол.
func _offer_gun() -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if flow == null or weapon == null or player == null:
		return
	var node: Dictionary = flow.call(&"node_at", int(flow.get(&"node_id")))
	var room := StringName(String(node.get("type", "")))
	if room != &"combat" and room != &"elite":
		return
	if randf() > 0.45:
		return
	var id := StringName(weapon.call(&"missing_gun"))
	if id == &"":
		return
	var spot := player.global_position + Vector3(1.4, 0.0, 0.6)
	spot.y = 0.4
	var rounds := String(weapon.call(&"partial_rounds", id))
	var stock := int(weapon.call(&"partial_stock", id))
	spawn_floor_gun(id, spot, rounds, stock)


## Ставит коробку: патроны, спецзапас или ствол.
func spawn_pickup(
	kind: StringName,
	place: Vector3,
	amount: int,
	life: float,
	gun_id: StringName = &"",
	ammo_kind: StringName = &"ap",
) -> void:
	var pickup := Node3D.new()
	pickup.set_script(PickupScript)
	pickup.set("kind", kind)
	pickup.set("amount", amount)
	pickup.set("life", life)
	pickup.set("gun_id", gun_id)
	pickup.set("ammo_kind", ammo_kind)
	pickup.position = place
	add_child(pickup)


## Коробка спецпатронов для ствола в руках.
func drop_special_box(place: Vector3) -> void:
	if _box_count >= Config.AMMO_BOX_CAP:
		return
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon == null:
		return
	var id := StringName(weapon.call(&"active_gun"))
	var pool := StringName(weapon.call(&"wheel_name"))
	if pool != &"ap" and pool != &"fire":
		var ap := int(weapon.call(&"special_stock", id, &"ap"))
		var fire := int(weapon.call(&"special_stock", id, &"fire"))
		pool = &"fire" if ap > fire else &"ap"
	if id == &"launcher" and pool == &"ap":
		pool = &"fire"
	var key := "ap_box" if pool == &"ap" else "fire_box"
	var amount := int(Relics.slot(id).get(key, 0))
	if amount <= 0:
		return
	_box_count += 1
	var spot := place
	spot.y = 0.4
	spawn_pickup(&"box", spot, amount, 0.0, id, pool)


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
			_add_cover(spot, row)


## Показывает карту объекта, помещения ещё нет.
func present_map() -> void:
	if not get_tree().get_nodes_in_group(&"covers").is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_arena_seed = 11
	_layout = Layout.make_arena(rng, 0, Config.ARENA_SIZE_SMALL, 2)
	_apply_layout(_layout)


## Собирает помещение по узлу карты: сетка, враги, награды.
func enter_room() -> void:
	free_group(&"doors")
	free_group(&"goods")
	free_group(&"grenades")
	free_group(&"charges")
	free_group(&"enemies")
	free_group(&"pickups")
	free_group(&"gadgets")
	free_group(&"hazards")
	free_group(&"gates")
	free_group(&"fixtures")
	free_group(&"siege_crates")
	free_group(&"siege_shell")
	free_group(&"siege_doors")
	_set_arena_shell(true)
	var panel := get_tree().get_first_node_in_group(&"offers")
	if panel != null:
		panel.call(&"hide_offers")
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	var node: Dictionary = flow.call(&"current_node")
	if node.is_empty():
		return
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call(&"stop_fight")
	if _pool != null:
		_pool.call(&"disarm")
	var nxt: Array = node["next"]
	var radius := Config.ARENA_SIZE_SMALL
	if int(node["layer"]) >= 3 or StringName(node["type"]) == Layout.ROOM_BOSS:
		radius = Config.ARENA_SIZE_MEDIUM
	var arena_rng: RandomNumberGenerator = flow.get("streams").get("arena")
	_arena_seed = int(arena_rng.seed)
	_preview_salt = 0
	var siege := get_tree().get_first_node_in_group(&"siege")
	if siege != null and bool(siege.call(&"active")):
		var biome := posmod(int(flow.get(&"seed_value")), 3)
		flow.set(&"floor_index", biome)
		_layout = siege.call(&"make_layout", biome, arena_rng)
		var night := get_tree().get_first_node_in_group(&"night")
		if night != null:
			night.call(&"enter_room")
		_apply_layout(_layout)
		if siege.has_method(&"build_shell"):
			siege.call(&"build_shell", self)
		_set_arena_shell(false)
		_move_player()
		siege.call(&"begin")
		return
	var room_type := StringName(node["type"])
	var map_rng: RandomNumberGenerator = flow.get("streams").get("map")
	_layout = Layout.make_arena(
		arena_rng,
		int(flow.call(&"current_biome")),
		radius,
		maxi(1, nxt.size()),
		room_type,
		map_rng,
	)
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null:
		night.call(&"enter_room")
	_apply_layout(_layout)
	_move_player()
	var fight: Dictionary = { }
	if flow.has_method(&"take_fight"):
		fight = flow.call(&"take_fight")
	if not fight.is_empty():
		if Layout.fights(room_type):
			var sync_rng: RandomNumberGenerator = flow.get("streams").get("enemy")
			Director.plan(room_type, int(flow.get("floor_index")), sync_rng)
		_resume_fight(fight, waves)
	elif Layout.fights(room_type) and not bool(flow.call(&"room_done")):
		if waves != null:
			var enemy_rng: RandomNumberGenerator = flow.get("streams").get("enemy")
			var plan: Array = Director.plan(
				room_type,
				int(flow.get("floor_index")),
				enemy_rng,
				Archetypes.body_k(_layout),
			)
			_box_count = 0
			if room_type == Layout.ROOM_BOSS:
				_grant_boss_grenades()
			waves.call(&"fight_waves", plan, _spawn_points())
	else:
		flow.call(&"on_room_cleared")
		_ensure_player_doors()
	if _debug != null and _debug.visible:
		_debug.text = _debug_text()


## Ставит тела, очередь и игрока из сейва.
func _resume_fight(fight: Dictionary, waves: Node) -> void:
	_box_count = 0
	if _player != null and fight.has("px"):
		_player.global_position = Vector3(
			float(fight.get("px", 0.0)),
			float(fight.get("py", _player.global_position.y)),
			float(fight.get("pz", 0.0)),
		)
		_player.rotation.y = float(fight.get("pr", 0.0))
		if _player is CharacterBody3D:
			(_player as CharacterBody3D).velocity = Vector3.ZERO
	var saved: Array = fight.get("cv", [])
	var covers: Array = get_tree().get_nodes_in_group(&"covers")
	for index: int in mini(saved.size(), covers.size()):
		var cover: Node = covers[index]
		var left := int(saved[index])
		cover.set(&"hp", left)
		if cover.has_method(&"_refresh"):
			cover.call(&"_refresh")
		if left <= 0:
			cover.queue_free()
	if waves != null and waves.has_method(&"restore_fight"):
		waves.call(&"restore_fight", fight, _spawn_points())


## В помещении босса выдаёт гранаты.
func _grant_boss_grenades() -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	if player == null:
		return
	player.set(&"grenades", int(player.get(&"grenades")) + Config.BOSS_GRENADES)


## В помещении без боя поджигает выход, если зачистка не открыла двери.
func _ensure_player_doors() -> void:
	for item in get_tree().get_nodes_in_group(&"doors"):
		if StringName(item.get(&"role")) != &"player":
			continue
		if bool(item.get(&"lit")):
			return
	open_doors()


## После зачистки открывает выходы.
func open_doors() -> void:
	free_group(&"gates")
	_calm_turrets()
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	var node: Dictionary = flow.call(&"current_node")
	if node.is_empty():
		return
	if get_tree().get_nodes_in_group(&"doors").is_empty():
		_place_portals(_layout)
	var nxt: Array = node["next"]
	var player_doors: Array = []
	for item in get_tree().get_nodes_in_group(&"doors"):
		if StringName(item.get(&"role")) == &"player":
			player_doors.append(item)
	for index: int in player_doors.size():
		var door: Node = player_doors[index]
		if nxt.is_empty():
			door.set(&"target_id", -1)
			door.set(&"title", "Дальше")
		elif index < nxt.size():
			var target := int(nxt[index])
			var target_row: Dictionary = flow.call(&"node_at", target)
			var hidden := bool(target_row.get("hidden", false)) and not bool(flow.call(&"seen", target))
			var kind := StringName(target_row.get("type", &"combat"))
			door.set(&"target_id", target)
			door.set(&"title", Layout.room_title(kind, hidden))
		if door.has_method(&"light_up"):
			door.call(&"light_up")
	_fill.furnish(flow, node)


## Бой кончился: турели молчат, ставится награда.
func room_cleared() -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		flow.call(&"on_room_cleared")
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.call(&"show_event", _cleared_hint())


## Игрок дёрнул рубильник.
func pull_switch(at: Vector3 = Vector3.ZERO) -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	var biome := 0 if flow == null else int(flow.call(&"current_biome"))
	var night := get_tree().get_first_node_in_group(&"night")
	var night_on := night != null and bool(night.call(&"active"))
	var lit := true
	if night_on:
		lit = bool(night.call(&"try_switch_lights"))
	elif night != null:
		night.set(&"room_lit", true)
	_lights_on = lit
	_apply_look(biome, _layout)
	free_group(&"gates")
	_calm_turrets()
	for node in get_tree().get_nodes_in_group(&"hazards"):
		if not is_instance_valid(node):
			continue
		var hazard_kind: Variant = node.get(&"kind")
		if hazard_kind == &"plate":
			if node.has_method(&"disarm"):
				node.call(&"disarm")
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var gun := &"rifle"
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
	var spot := at + Vector3(0.0, 0.4, 0.8)
	var drop: StringName = &"shell" if gun == &"shotgun" else &"ammo"
	spawn_pickup(drop, spot, Config.SWITCH_AMMO, 0.0, gun)
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		var note := "Турель охраны отключена. Ворота открыты."
		if night_on and lit:
			note = "Турель охраны отключена. Свет включён."
		elif night_on:
			note = "Турель охраны отключена."
		hud.call(&"show_event", note)


## Турели помещения больше не стреляют.
func _calm_turrets() -> void:
	for node in get_tree().get_nodes_in_group(&"fixtures"):
		if is_instance_valid(node) and node.has_method(&"calm"):
			node.call(&"calm")


## Ставит укрытия, двери и ловушки из словаря помещения. В осаде hp ящика может быть в stamp.
func _apply_layout(layout: Dictionary) -> void:
	free_group(&"covers")
	free_group(&"hazards")
	free_group(&"gates")
	free_group(&"fixtures")
	var tactics := get_tree().get_first_node_in_group(&"tactics")
	if tactics != null:
		tactics.call(&"bind", layout)
	var biome := int(layout.get("biome", 0))
	_lights_on = false
	_apply_look(biome, layout)
	for cover: Dictionary in layout.get("covers", []):
		var kind := StringName(cover["kind"])
		var row: Dictionary = Catalog.covers().get(kind, { }).duplicate(true)
		if row.is_empty():
			continue
		if cover.has("hp"):
			row["hp"] = int(cover["hp"])
		if cover.has("is_column"):
			row["is_column"] = bool(cover["is_column"])
		if cover.has("material_id"):
			row["material_id"] = cover["material_id"]
		if bool(cover.get("foreign", false)):
			row["foreign"] = true
		var spot := _grid_at(cover)
		var assembled := StringName(cover.get("assembled", &""))
		if assembled != &"":
			row["assembled"] = assembled
			CoverKit.place(self, spot, row, assembled)
			continue
		_add_cover(spot, row)
	_place_fixtures(layout)
	var siege := get_tree().get_first_node_in_group(&"siege")
	if siege == null or not bool(siege.call(&"active")):
		_rebuild_floor(layout)
		_rebuild_shell(layout)
		_place_portals(layout)
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call(&"reinforce")


## Красит пол и стены под объект и архетип.
func _apply_look(biome: int, layout: Dictionary = { }) -> void:
	var data := Biomes.row(biome)
	var floor_color := Config.FLOOR_COLOR
	if biome >= 0 and biome < Config.BIOME_COLORS.size():
		floor_color = Config.BIOME_COLORS[biome]
	if layout.has("floor_color"):
		floor_color = layout["floor_color"]
	for node in get_tree().get_nodes_in_group(&"arena_floor"):
		for child in node.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).material_override is StandardMaterial3D:
				((child as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = floor_color
	if _floor_material != null:
		_floor_material.albedo_color = floor_color
	_paint_lanes(layout, floor_color)
	var wall: Color = data["wall"]
	if layout.has("wall_color"):
		wall = layout["wall_color"]
	for material: StandardMaterial3D in _wall_materials:
		material.albedo_color = wall
	if _environment != null:
		_environment.ambient_light_color = data["ambient"]
		_environment.background_color = data["sky"]
		_environment.fog_enabled = false
	if _light != null:
		_light.light_color = data["light"]
		var energy := float(data["energy"])
		var night := get_tree().get_first_node_in_group(&"night")
		var night_on := night != null and bool(night.call(&"active"))
		var room_lit := true if night == null else bool(night.get(&"room_lit"))
		if night_on and not room_lit and not _lights_on:
			energy = Config.NIGHT_DARK_ENERGY
		elif biome == 2 and not _lights_on:
			energy *= Config.NIGHT_LIGHT_DIM
		elif _lights_on:
			energy *= 1.2
		_light.light_energy = energy
		if _environment != null and night_on and not room_lit and not _lights_on:
			_environment.ambient_light_energy = Config.NIGHT_DARK_ENERGY
			_environment.ambient_light_color = Color.BLACK
			_environment.background_color = Color.BLACK
			_environment.glow_enabled = false
		elif _environment != null:
			_environment.ambient_light_energy = 1.0
			_environment.glow_enabled = _glow_base > 0.0
		_light.shadow_enabled = not (night_on and not room_lit and not _lights_on)


## Полосы на полу вдоль длинной оси — маршрут, не декор.
func _paint_lanes(layout: Dictionary, floor_color: Color) -> void:
	for node in get_tree().get_nodes_in_group(&"floor_lane"):
		node.queue_free()
	var b: Rect2i = layout.get("shape_bounds", Rect2i())
	if b.size.x < 4 or b.size.y < 4:
		return
	var step := Config.GRID_STEP
	var long_z := b.size.y >= b.size.x
	var mesh := BoxMesh.new()
	if long_z:
		mesh.size = Vector3(0.12, 0.02, float(b.size.y) * step * 0.7)
	else:
		mesh.size = Vector3(float(b.size.x) * step * 0.7, 0.02, 0.12)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = floor_color.lightened(0.18)
	var stripe := MeshInstance3D.new()
	stripe.mesh = mesh
	stripe.material_override = mat
	stripe.add_to_group(&"floor_lane")
	stripe.position = Vector3(0.0, 0.03, 0.0)
	add_child(stripe)


## Ставит рубильник и турель.
func _place_fixtures(layout: Dictionary) -> void:
	for hazard: Dictionary in layout.get("hazards", []):
		var body := StaticBody3D.new()
		body.set_script(HazardScript)
		body.set(&"kind", StringName(hazard.get("kind", &"plate")))
		body.position = _grid_at(hazard)
		add_child(body)
	_add_fixture(&"gate", layout.get("gate", { }))
	_add_fixture(&"switch", layout.get("switch", { }))
	_add_fixture(&"turret", layout.get("turret", { }))


func _grid_at(cell: Dictionary, y: float = 0.0) -> Vector3:
	return Vector3(float(cell["x"]) * Config.GRID_STEP, y, float(cell["z"]) * Config.GRID_STEP)


## Один рубильник или турель в клетку.
func _add_fixture(mode: StringName, cell: Dictionary) -> void:
	if cell.is_empty():
		return
	var body := StaticBody3D.new()
	body.set_script(FixtureScript)
	body.set(&"mode", mode)
	body.position = _grid_at(cell)
	add_child(body)


## Ставит игрока в точку входа помещения.
func _move_player() -> void:
	var lift := Config.PLAYER_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE
	var entry: Dictionary = _layout.get("entry_door", { })
	if not entry.is_empty():
		var at := _portal_inside(entry)
		var wall := StringName(entry.get("wall", &"n"))
		match wall:
			&"s":
				at.z -= 0.7
				_player.rotation.y = 0.0
			&"e":
				at.x -= 0.7
				_player.rotation.y = PI * 0.5
			&"w":
				at.x += 0.7
				_player.rotation.y = -PI * 0.5
			_:
				at.z += 0.7
				_player.rotation.y = PI
		at.y = lift
		_player.position = at
	else:
		var cell: Dictionary = _layout.get("player", { "x": 0, "z": 0 })
		_player.position = _grid_at(cell, lift)
	if _player is CharacterBody3D:
		(_player as CharacterBody3D).velocity = Vector3.ZERO


## Точки выхода врагов: двери в стене, чуть внутри.
func _spawn_points() -> Array:
	var points: Array = []
	for door: Dictionary in _layout.get("enemy_doors", []):
		points.append(_portal_inside(door))
	if points.is_empty():
		for spawn: Dictionary in _layout.get("spawns", []):
			points.append(_grid_at(spawn, 0.9))
	return points


func _portal_world(row: Dictionary) -> Vector3:
	var wall := StringName(row.get("wall", &"n"))
	var x := float(row.get("x", 0)) * Config.GRID_STEP
	var z := float(row.get("z", 0)) * Config.GRID_STEP
	var half := Config.GRID_STEP * 0.5
	match wall:
		&"s":
			return Vector3(x, 0.0, z + half)
		&"e":
			return Vector3(x + half, 0.0, z)
		&"w":
			return Vector3(x - half, 0.0, z)
		_:
			return Vector3(x, 0.0, z - half)


func _portal_inside(row: Dictionary) -> Vector3:
	var at := _portal_world(row)
	var wall := StringName(row.get("wall", &"n"))
	match wall:
		&"s":
			at.z -= 1.2
		&"e":
			at.x -= 1.2
		&"w":
			at.x += 1.2
		_:
			at.z += 1.2
	at.y = 0.9
	return at


func _place_portals(layout: Dictionary) -> void:
	free_group(&"doors")
	for row: Dictionary in layout.get("player_doors", layout.get("doors", [])):
		_add_portal(row, &"player")
	for row: Dictionary in layout.get("enemy_doors", []):
		_add_portal(row, &"enemy")
	var entry: Dictionary = layout.get("entry_door", { })
	if not entry.is_empty():
		_add_portal(entry, &"entry")


func _add_portal(row: Dictionary, role: StringName) -> void:
	var door := Node3D.new()
	door.set_script(DoorScript)
	door.set(&"role", role)
	door.set(&"wall", StringName(row.get("wall", &"n")))
	door.position = _portal_world(row)
	add_child(door)


func _rebuild_shell(layout: Dictionary) -> void:
	for node in get_tree().get_nodes_in_group(&"arena_shell"):
		node.queue_free()
	_wall_materials.clear()
	var mask: Dictionary = layout.get("mask", { })
	var cores: Dictionary = layout.get("cores", { })
	var lift: float = Config.WALL_HEIGHT * 0.5
	var thick := Config.WALL_THICKNESS
	var height := Config.WALL_HEIGHT
	var step := Config.GRID_STEP
	var doors: Dictionary = {}
	var door_rows: Array = layout.get("player_doors", []) + layout.get("enemy_doors", [])
	var entry_row: Dictionary = layout.get("entry_door", { })
	if not entry_row.is_empty():
		door_rows.append(entry_row)
	for row: Dictionary in door_rows:
		var mark := "%s:%d:%d" % [
			String(row.get("wall", &"n")),
			int(row.get("x", 0)),
			int(row.get("z", 0)),
		]
		doors[mark] = true
	if mask.is_empty():
		var inset: float = Config.ARENA_HALF_EXTENT + thick * 0.5
		_gapped_wall(true, Vector3(0.0, lift, -inset), [])
		_gapped_wall(true, Vector3(0.0, lift, inset), [])
		_gapped_wall(false, Vector3(-inset, lift, 0.0), [])
		_gapped_wall(false, Vector3(inset, lift, 0.0), [])
		_apply_look(int(layout.get("biome", 0)), layout)
		return
	for run: Dictionary in RoomShape.merged_walls(mask, doors):
		var cells: Array = run.get("cells", [])
		if cells.is_empty():
			continue
		var wall := StringName(run.get("wall", &"n"))
		var a: Vector2i = cells[0]
		var b: Vector2i = cells[cells.size() - 1]
		var ax := float(a.x) * step
		var az := float(a.y) * step
		var bx := float(b.x) * step
		var bz := float(b.y) * step
		var mid := Vector3((ax + bx) * 0.5, lift, (az + bz) * 0.5)
		var size := Vector3.ZERO
		match wall:
			&"s":
				size = Vector3(absi(b.x - a.x) * step + step, height, thick)
				mid.z += step * 0.5
			&"e":
				size = Vector3(thick, height, absi(b.y - a.y) * step + step)
				mid.x += step * 0.5
			&"w":
				size = Vector3(thick, height, absi(b.y - a.y) * step + step)
				mid.x -= step * 0.5
			_:
				size = Vector3(absi(b.x - a.x) * step + step, height, thick)
				mid.z -= step * 0.5
		_place_wall(size, mid)
	for key: Vector2i in cores.keys():
		var size := Vector3(step, height, step)
		_place_wall(size, _grid_at({ "x": key.x, "z": key.y }, lift))
	RoomZones.stamp(self, layout)
	_apply_look(int(layout.get("biome", 0)), layout)


func _gapped_wall(along_x: bool, center: Vector3, gaps: Array[float]) -> void:
	var half := Config.ARENA_HALF_EXTENT
	var thick := Config.WALL_THICKNESS
	var height := Config.WALL_HEIGHT
	var span := half * 2.0 + thick
	var sorted: Array[float] = gaps.duplicate()
	sorted.sort()
	if sorted.is_empty():
		if along_x:
			_place_wall(Vector3(span, height, thick), center)
		else:
			_place_wall(Vector3(thick, height, span), center)
		return
	var cursor := -half
	for gap: float in sorted:
		var a := cursor
		var b := gap - Config.DOOR_GAP * 0.5
		if b - a >= 0.4:
			var mid := (a + b) * 0.5
			var length := b - a
			if along_x:
				_place_wall(Vector3(length, height, thick), Vector3(mid, center.y, center.z))
			else:
				_place_wall(Vector3(thick, height, length), Vector3(center.x, center.y, mid))
		cursor = gap + Config.DOOR_GAP * 0.5
	if half - cursor >= 0.4:
		var mid2 := (cursor + half) * 0.5
		var length2 := half - cursor
		if along_x:
			_place_wall(Vector3(length2, height, thick), Vector3(mid2, center.y, center.z))
		else:
			_place_wall(Vector3(thick, height, length2), Vector3(center.x, center.y, mid2))


## Боковая панель рядов тумбы и снабженца.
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
		open_doors()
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


## Словарь текущего помещения для расстановки.
func room_layout() -> Dictionary:
	return _layout


## Удаляет все узлы группы.
func free_group(group_name: StringName) -> void:
	for node in get_tree().get_nodes_in_group(group_name):
		node.queue_free()


## Ставит одно укрытие в клетку.
func _add_cover(spot: Vector3, row: Dictionary) -> void:
	var cover := StaticBody3D.new()
	cover.set_script(row["script"])
	cover.set("is_column", bool(row["is_column"]))
	cover.set("hp", int(row["hp"]))
	cover.set("_max_hp", int(row["hp"]))
	cover.set("material_id", row["material_id"])
	cover.set("ap_pierces", bool(row["ap_pierces"]))
	cover.set("explosive", bool(row["explosive"]))
	if row.has("height"):
		cover.set("box_height", float(row["height"]))
	cover.position = spot
	add_child(cover)
	if bool(row.get("foreign", false)):
		var mat: StandardMaterial3D = cover.get("_material")
		if mat != null:
			mat.albedo_color = Color(0.72, 0.22, 0.48)
			mat.emission_enabled = true
			mat.emission = Color(0.55, 0.08, 0.32)
			mat.emission_energy_multiplier = 0.8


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


## Пол арены.
func _build_floor() -> void:
	_rebuild_floor({ })


func _rebuild_floor(layout: Dictionary) -> void:
	for node in get_tree().get_nodes_in_group(&"arena_floor"):
		node.queue_free()
	_floor_material = null
	var mask: Dictionary = layout.get("mask", { })
	var y := -Config.FLOOR_THICKNESS * 0.5
	if mask.is_empty():
		var size := Vector3(
			Config.ARENA_HALF_EXTENT * 2.0,
			Config.FLOOR_THICKNESS,
			Config.ARENA_HALF_EXTENT * 2.0,
		)
		var body := _make_static_box(size, Config.FLOOR_COLOR)
		body.position = Vector3(0.0, y, 0.0)
		body.add_to_group(&"arena_floor")
		add_child(body)
		_remember_floor(body)
		return
	var rows: Dictionary = {}
	for key: Vector2i in mask.keys():
		var list: Array = rows.get(key.y, [])
		list.append(key.x)
		rows[key.y] = list
	for z: int in rows.keys():
		var xs: Array = rows[z]
		xs.sort()
		var start: int = xs[0]
		var prev: int = xs[0]
		for i: int in range(1, xs.size()):
			var x: int = xs[i]
			if x == prev + 1:
				prev = x
				continue
			_floor_strip(start, prev, z, y)
			start = x
			prev = x
		_floor_strip(start, prev, z, y)


func _floor_strip(x0: int, x1: int, z: int, y: float) -> void:
	var step := Config.GRID_STEP
	var n := x1 - x0 + 1
	var size := Vector3(float(n) * step, Config.FLOOR_THICKNESS, step)
	var mid_x := (float(x0 + x1) * 0.5) * step
	var body := _make_static_box(size, Config.FLOOR_COLOR)
	body.position = Vector3(mid_x, y, float(z) * step)
	body.add_to_group(&"arena_floor")
	add_child(body)
	_remember_floor(body)


func _remember_floor(body: Node) -> void:
	if _floor_material != null:
		return
	for child in body.get_children():
		if child is MeshInstance3D:
			_floor_material = (child as MeshInstance3D).material_override as StandardMaterial3D
			return


func clamp_inside(at: Vector3, pad: float) -> Vector3:
	var mask: Dictionary = _layout.get("mask", { })
	if mask.is_empty():
		var h := Config.ARENA_HALF_EXTENT - pad
		return Vector3(clampf(at.x, -h, h), at.y, clampf(at.z, -h, h))
	return RoomShape.nearest_floor(mask, at, pad)


func _clamp_camera(cam: Vector3, look: Vector3) -> Vector3:
	var mask: Dictionary = _layout.get("mask", { })
	if mask.is_empty():
		return cam
	var box := RoomShape.aabb_m(mask)
	var pad := 8.0
	cam.x = clampf(cam.x, box.position.x - pad, box.end.x + pad)
	cam.z = clampf(cam.z, box.position.y - pad, box.end.y + pad)
	var _look := look
	return cam


## Четыре стены. За них тела не выходят.
func _build_walls() -> void:
	var span: float = Config.ARENA_HALF_EXTENT * 2.0 + Config.WALL_THICKNESS
	var along_x := Vector3(span, Config.WALL_HEIGHT, Config.WALL_THICKNESS)
	var along_z := Vector3(Config.WALL_THICKNESS, Config.WALL_HEIGHT, span)
	var inset: float = Config.ARENA_HALF_EXTENT + Config.WALL_THICKNESS * 0.5
	var lift: float = Config.WALL_HEIGHT * 0.5
	_place_wall(along_x, Vector3(0.0, lift, -inset))
	_place_wall(along_x, Vector3(0.0, lift, inset))
	_place_wall(along_z, Vector3(-inset, lift, 0.0))
	_place_wall(along_z, Vector3(inset, lift, 0.0))


## Квадрат арены: в осаде выключается, стены комплекса ставит siege.build_shell.
func _set_arena_shell(on: bool) -> void:
	for node in get_tree().get_nodes_in_group(&"arena_shell"):
		var body := node as CollisionObject3D
		if body == null:
			continue
		body.visible = on
		body.collision_layer = Config.LAYER_WORLD if on else 0


## Одна стена квадрата арены, группа arena_shell.
func _place_wall(size: Vector3, position: Vector3) -> void:
	var body := _make_static_box(size, Config.WALL_COLOR)
	body.position = position
	body.add_to_group(&"arena_shell")
	add_child(body)
	var mesh := body.get_child(1) as MeshInstance3D
	if mesh != null and mesh.material_override is StandardMaterial3D:
		_wall_materials.append(mesh.material_override as StandardMaterial3D)


## Коробка мира: пол или стена, слой WALL.
func _make_static_box(size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Config.LAYER_WORLD
	body.collision_mask = 0

	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(shape_node)

	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh_node.material_override = material
	body.add_child(mesh_node)
	return body
