## Корень сборки. Одна сцена, арена строится в _ready, автозагрузки нет.
## Пул пуль создаётся после менеджера волн. Появившиеся враги встают
## перед этим пулом, чтобы убийство в том же кадре не открыло магазин.
extends Node3D

const Config := preload("res://scripts/data/config.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")
const WaveScript := preload("res://scripts/world/wave_manager.gd")
const ShopScript := preload("res://scripts/ui/shop.gd")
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
const DoorScript := preload("res://scripts/world/door.gd")
const Director := preload("res://scripts/world/director.gd")
const PedestalScript := preload("res://scripts/world/pedestal.gd")
const MerchantScript := preload("res://scripts/world/merchant.gd")
const SideScript := preload("res://scripts/ui/side_panel.gd")
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")
const Relics := preload("res://scripts/data/relics.gd")
const Biomes := preload("res://scripts/data/biomes.gd")
const HazardScript := preload("res://scripts/world/hazard.gd")
const FixtureScript := preload("res://scripts/world/fixture.gd")
const TacticsScript := preload("res://scripts/world/tactics.gd")

var _camera: Camera3D
var _player: Node3D
var _camera_offset: Vector3 = Vector3.ZERO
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
var _layout: Dictionary = {}
var _box_count: int = 0
var _arena_seed: int = 0
var _preview_salt: int = 0
var _debug: Label
var _window_slot: int = 0


func _ready() -> void:
	get_tree().root.close_requested.connect(_on_close)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_register_input()
	_build_bus()
	var tactics := Node.new()
	tactics.name = "Tactics"
	tactics.set_script(TacticsScript)
	add_child(tactics)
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
	_build_shop()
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


func _on_close() -> void:
	var sound := get_node_or_null("Sound")
	if sound != null and sound.has_method(&"shutdown"):
		sound.call(&"shutdown")
	get_tree().quit()


func is_running() -> bool:
	return _running


func set_playing(playing: bool) -> void:
	_running = playing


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
		text = "Забег закончен" if victory else "Герой пал"
	flow.set("reason", text)
	flow.call("change", flow.State.RUN_END)


func _process(delta: float) -> void:
	if _camera == null or _player == null:
		return
	if not _running:
		var angle := float(Time.get_ticks_msec()) * 0.001 * Config.MENU_ORBIT_SPEED
		var radius := Config.CAMERA_DISTANCE * 0.55
		_camera.global_position = Vector3(sin(angle) * radius, _camera_offset.y, cos(angle) * radius)
		_camera.look_at(Vector3.ZERO, Vector3.UP)
		return
	var target: Vector3 = _player.global_position + _camera_offset
	var blend: float = 1.0 - exp(-Config.CAMERA_FOLLOW_SPEED * delta)
	var now := Time.get_ticks_msec()
	if now >= _hit_stop_until:
		if now < _slow_until:
			Engine.time_scale = Config.BOSS_SLOW_SCALE
		else:
			Engine.time_scale = _tactical_scale()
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
	_camera.global_position = _camera.global_position.lerp(target + kick + _push, blend)
	_camera.look_at(_player.global_position, Vector3.UP)


func _tactical_scale() -> float:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null or not _running or not bool(flow.call(&"tactical_on")):
		return 1.0
	var acting := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back").length() > 0.1
	acting = acting or Input.is_action_pressed(&"fire") or Input.is_action_pressed(&"reload")
	acting = acting or Input.is_action_pressed(&"dodge") or Input.is_action_pressed(&"magnet")
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null and bool(weapon.call(&"is_reloading")):
		acting = true
	return 1.0 if acting else Config.TACTICAL_IDLE_TIME_SCALE


func _register_input() -> void:
	_bind_key(&"move_forward", KEY_W)
	_bind_key(&"move_back", KEY_S)
	_bind_key(&"move_left", KEY_A)
	_bind_key(&"move_right", KEY_D)
	_bind_key(&"reload", KEY_R)
	_bind_key(&"switch_weapon", KEY_F)
	_bind_key(&"fire_mode", KEY_B)
	_bind_key(&"select_light", KEY_1)
	_bind_key(&"select_main", KEY_2)
	_bind_key(&"select_heavy", KEY_3)
	_bind_key(&"pause", KEY_ESCAPE)
	_bind_key(&"interact", KEY_E)
	_bind_key(&"map", KEY_M)
	_bind_key(&"magnet", KEY_Q)
	_bind_key(&"melee", KEY_V)
	_bind_key(&"throw", KEY_G)
	_bind_key(&"dodge", KEY_SPACE)
	_bind_key(&"hints", KEY_H)
	_bind_mouse(&"fire", MOUSE_BUTTON_LEFT)
	_bind_wheel()


func _unhandled_input(event: InputEvent) -> void:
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


func _bind_key(action: StringName, key: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)


func _bind_mouse(action: StringName, button: MouseButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	InputMap.action_add_event(action, event)


func _bind_wheel() -> void:
	if not InputMap.has_action(&"wheel_ammo"):
		InputMap.add_action(&"wheel_ammo")
		for button: MouseButton in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var event := InputEventMouseButton.new()
			event.button_index = button
			event.pressed = true
			InputMap.action_add_event(&"wheel_ammo", event)
	for event: InputEvent in InputMap.action_get_events(&"wheel_ammo"):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_X:
			return
	var key := InputEventKey.new()
	key.physical_keycode = KEY_X
	InputMap.action_add_event(&"wheel_ammo", key)


func _build_arena() -> void:
	_build_environment()
	_build_light()
	_build_camera()
	_build_floor()
	_build_walls()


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


func _build_light() -> void:
	var light := DirectionalLight3D.new()
	_light = light
	light.light_energy = Config.LIGHT_ENERGY
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 36.0
	light.shadow_bias = 0.05
	var yaw: float = deg_to_rad(Config.LIGHT_YAW_DEGREES)
	var elevation: float = deg_to_rad(Config.LIGHT_ELEVATION_DEGREES)
	var offset := Vector3(
		sin(yaw) * cos(elevation),
		sin(elevation),
		cos(yaw) * cos(elevation)
	)
	light.position = Config.PLAYER_SPAWN + offset
	add_child(light)
	light.look_at(Config.PLAYER_SPAWN, Vector3.UP)


func _build_camera() -> void:
	var camera := Camera3D.new()
	camera.current = true
	var pitch: float = deg_to_rad(Config.CAMERA_PITCH_DEGREES)
	var height: float = Config.CAMERA_DISTANCE * sin(pitch)
	var back: float = Config.CAMERA_DISTANCE * cos(pitch)
	_camera_offset = Vector3(0.0, height, back)
	camera.position = Config.PLAYER_SPAWN + _camera_offset
	add_child(camera)
	camera.look_at(Config.PLAYER_SPAWN, Vector3.UP)
	_camera = camera


func _build_effects() -> void:
	var effects := Node.new()
	effects.name = "Effects"
	effects.set_script(EffectsScript)
	add_child(effects)
	var sound := Node.new()
	sound.name = "Sound"
	sound.set_script(SoundScript)
	add_child(sound)


func add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount * _shake_scale)


func add_kick(direction: Vector3, amount: float) -> void:
	if _shake_scale <= 0.0 or amount <= 0.0:
		return
	var flat := direction
	flat.y = 0.0
	if flat.length_squared() < 0.0001:
		return
	_push = flat.normalized() * amount * _shake_scale


func kick_length() -> float:
	return _push.length()


func stop_seconds() -> float:
	return _stop_seconds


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


func bump_glow() -> void:
	if _environment == null or _glow_base <= 0.0:
		return
	_environment.fog_enabled = false
	_environment.glow_intensity = _glow_base * 1.8
	_glow_until = Time.get_ticks_msec() + 180


func hit_stop(seconds: float = Config.HIT_STOP_TIME) -> void:
	if Time.get_ticks_msec() < _hit_stop_until:
		return
	seconds = clampf(seconds, 0.0, Config.HIT_STOP_CAP)
	_stop_seconds = seconds
	Engine.time_scale = Config.HIT_STOP_SCALE
	_hit_stop_until = Time.get_ticks_msec() + int(seconds * 1000.0)


func micro_slow() -> void:
	var now := Time.get_ticks_msec()
	var start := maxi(now, _hit_stop_until)
	_slow_until = start + int(Config.BOSS_SLOW_TIME * 1000.0)
	if now < _hit_stop_until:
		return
	Engine.time_scale = Config.BOSS_SLOW_SCALE


func set_blackout(enabled: bool) -> void:
	if _environment == null:
		return
	_environment.ambient_light_energy = Config.BLACKOUT_AMBIENT if enabled else Config.AMBIENT_ENERGY


func drop_kill_ammo(place: Vector3, source: Node = null) -> void:
	var rules := get_tree().get_first_node_in_group(&"flow")
	var scarce := rules != null and bool(rules.call(&"has_mutator", &"scarce"))
	var no_heal := rules != null and bool(rules.call(&"has_mutator", &"no_heal"))
	var courier := source != null and source.has_meta(&"courier")
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var gun := &"rifle"
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
	var spot := place
	spot.y = 0.4
	spot.x += randf_range(-0.45, 0.45)
	spot.z += randf_range(-0.45, 0.45)
	var kind: StringName = &"shell" if gun == &"shotgun" else &"ammo"
	if not scarce:
		var drop_kind := &"courier" if courier else _drop_kind(source)
		spawn_pickup(kind, spot, Config.roll_ammo(drop_kind), 0.0, gun)
	if not no_heal and (courier or randf() < Config.DROP_HEAL_CHANCE):
		spawn_pickup(&"heal", spot + Vector3(0.35, 0.0, 0.2), Config.DROP_HEAL_AMOUNT, 0.0)


func _drop_kind(source: Node) -> StringName:
	if source == null:
		return &"runner"
	var raw: Variant = source.get(&"kind")
	if raw == null and source.has_meta(&"kind"):
		raw = source.get_meta(&"kind")
	if raw == null:
		return &"runner"
	return StringName(raw)


func spawn_floor_gun(id: StringName, place: Vector3, loaded: String, stock: int, ap_n: int = 0, fire_n: int = 0) -> void:
	var pickup := Node3D.new()
	pickup.set_script(PickupScript)
	pickup.set("kind", &"gun")
	pickup.set("gun_id", id)
	pickup.set("rounds", loaded)
	pickup.set("amount", stock)
	pickup.set("ap_count", ap_n)
	pickup.set("fire_count", fire_n)
	pickup.position = place
	add_child(pickup)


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
	spawn_floor_gun(id, spot, String(weapon.call(&"partial_rounds", id)), int(weapon.call(&"partial_stock", id)))


func spawn_pickup(kind: StringName, place: Vector3, amount: int, life: float, gun_id: StringName = &"", ammo_kind: StringName = &"ap") -> void:
	var pickup := Node3D.new()
	pickup.set_script(PickupScript)
	pickup.set("kind", kind)
	pickup.set("amount", amount)
	pickup.set("life", life)
	pickup.set("gun_id", gun_id)
	pickup.set("ammo_kind", ammo_kind)
	pickup.position = place
	add_child(pickup)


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


func _build_bus() -> void:
	var bus := Node.new()
	bus.name = "EventBus"
	bus.set_script(BusScript)
	add_child(bus)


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


func _make_bullet() -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set("pool", _pool)
	_pool.add_child(bullet)
	return bullet


func _build_player() -> void:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.position = Config.PLAYER_SPAWN + Vector3(0.0, Config.PLAYER_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE, 0.0)
	add_child(player)
	_player = player


func _build_covers() -> void:
	for kind: String in ["column", "box", "wood", "barrel"]:
		var row: Dictionary = Catalog.COVERS[StringName(kind)]
		var spots: Array = row["positions"]
		for spot: Vector3 in spots:
			_add_cover(spot, row)


func present_map() -> void:
	if not get_tree().get_nodes_in_group(&"covers").is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_arena_seed = 11
	_layout = Layout.make_arena(rng, 0, Config.ARENA_SIZE_SMALL, 2)
	_apply_layout(_layout)


func enter_room() -> void:
	_free_group(&"doors")
	_free_group(&"goods")
	_free_group(&"grenades")
	_free_group(&"charges")
	_free_group(&"enemies")
	_free_group(&"pickups")
	_free_group(&"gadgets")
	_free_group(&"hazards")
	_free_group(&"gates")
	_free_group(&"fixtures")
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
	_layout = Layout.make_arena(
		arena_rng,
		int(flow.call(&"current_biome")),
		radius,
		maxi(1, nxt.size())
	)
	_apply_layout(_layout)
	_move_player()
	var room_type := StringName(node["type"])
	if Layout.fights(room_type) and not bool(flow.call(&"room_done")):
		if waves != null:
			var enemy_rng: RandomNumberGenerator = flow.get("streams").get("enemy")
			var plan: Array = Director.plan(room_type, int(flow.get("floor_index")), enemy_rng)
			_box_count = 0
			if room_type == Layout.ROOM_BOSS:
				_grant_boss_grenades()
			waves.call(&"fight_waves", plan, _spawn_points())
	else:
		flow.call(&"on_room_cleared")
	if _debug != null and _debug.visible:
		_debug.text = _debug_text()


func _grant_boss_grenades() -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	if player == null:
		return
	player.set(&"grenades", int(player.get(&"grenades")) + Config.BOSS_GRENADES)


func open_doors() -> void:
	_free_group(&"gates")
	_calm_turrets()
	_free_group(&"doors")
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	var node: Dictionary = flow.call(&"current_node")
	if node.is_empty():
		return
	var nxt: Array = node["next"]
	var doors: Array = _layout.get("doors", [])
	for index: int in nxt.size():
		if index >= doors.size():
			break
		var cell: Dictionary = doors[index]
		var target := int(nxt[index])
		var target_row: Dictionary = flow.call(&"node_at", target)
		var door := Node3D.new()
		door.set_script(DoorScript)
		door.set(&"target_id", target)
		var hidden := bool(target_row.get("hidden", false)) and not bool(flow.call(&"seen", target))
		door.set(&"title", Layout.room_title(StringName(target_row.get("type", &"combat")), hidden))
		door.position = Vector3(
			float(cell["x"]) * Config.GRID_STEP,
			0.0,
			float(cell["z"]) * Config.GRID_STEP
		)
		add_child(door)
	if nxt.is_empty() and not doors.is_empty():
		var exit_cell: Dictionary = doors[0]
		var exit_door := Node3D.new()
		exit_door.set_script(DoorScript)
		exit_door.set(&"target_id", -1)
		exit_door.set(&"title", "Дальше")
		exit_door.position = Vector3(
			float(exit_cell["x"]) * Config.GRID_STEP,
			0.0,
			float(exit_cell["z"]) * Config.GRID_STEP
		)
		add_child(exit_door)
	_furnish(flow, node)


func room_cleared() -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		flow.call(&"on_room_cleared")
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.call(&"show_event", _cleared_hint())


func pull_switch(at: Vector3 = Vector3.ZERO) -> void:
	var flow := get_tree().get_first_node_in_group(&"flow")
	var biome := 0 if flow == null else int(flow.call(&"current_biome"))
	_lights_on = true
	_apply_look(biome)
	_free_group(&"gates")
	_calm_turrets()
	for node in get_tree().get_nodes_in_group(&"hazards"):
		if not is_instance_valid(node):
			continue
		var hazard_kind: Variant = node.get(&"kind")
		if hazard_kind == &"plate" or hazard_kind == &"belt":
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
		hud.call(&"show_event", "Турель замолчала, створ открыт, патроны на полу")


func _calm_turrets() -> void:
	for node in get_tree().get_nodes_in_group(&"fixtures"):
		if is_instance_valid(node) and node.has_method(&"calm"):
			node.call(&"calm")


func _apply_layout(layout: Dictionary) -> void:
	_free_group(&"covers")
	_free_group(&"hazards")
	_free_group(&"gates")
	_free_group(&"fixtures")
	var tactics := get_tree().get_first_node_in_group(&"tactics")
	if tactics != null:
		tactics.call(&"bind", layout)
	var biome := int(layout.get("biome", 0))
	_lights_on = false
	_apply_look(biome)
	for cover: Dictionary in layout.get("covers", []):
		var kind := StringName(cover["kind"])
		var row: Dictionary = Catalog.COVERS.get(kind, {})
		if row.is_empty():
			continue
		var spot := Vector3(float(cover["x"]) * Config.GRID_STEP, 0.0, float(cover["z"]) * Config.GRID_STEP)
		_add_cover(spot, row)
	_place_fixtures(layout)
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call(&"reinforce")


func _apply_look(biome: int) -> void:
	var data := Biomes.row(biome)
	if _floor_material != null and biome >= 0 and biome < Config.BIOME_COLORS.size():
		_floor_material.albedo_color = Config.BIOME_COLORS[biome]
	var wall: Color = data["wall"]
	for material: StandardMaterial3D in _wall_materials:
		material.albedo_color = wall
	if _environment != null:
		_environment.ambient_light_color = data["ambient"]
		_environment.background_color = data["sky"]
		_environment.fog_enabled = false
	if _light != null:
		_light.light_color = data["light"]
		var energy := float(data["energy"])
		if biome == 2 and not _lights_on:
			energy *= Config.NIGHT_LIGHT_DIM
		elif _lights_on:
			energy *= 1.2
		var rules := get_tree().get_first_node_in_group(&"flow")
		if rules != null and bool(rules.call(&"has_mutator", &"dark")):
			energy *= Config.DARK_LIGHT
		_light.light_energy = energy


func _place_fixtures(layout: Dictionary) -> void:
	for hazard: Dictionary in layout.get("hazards", []):
		var body := StaticBody3D.new()
		body.set_script(HazardScript)
		body.set(&"kind", StringName(hazard.get("kind", &"plate")))
		body.set(&"push", float(hazard.get("push", 1.0)))
		body.set(&"axis", float(hazard.get("axis", 0.0)))
		body.position = Vector3(float(hazard["x"]) * Config.GRID_STEP, 0.0, float(hazard["z"]) * Config.GRID_STEP)
		add_child(body)
	_add_fixture(&"gate", layout.get("gate", {}))
	_add_fixture(&"switch", layout.get("switch", {}))
	_add_fixture(&"turret", layout.get("turret", {}))


func _add_fixture(mode: StringName, cell: Dictionary) -> void:
	if cell.is_empty():
		return
	var body := StaticBody3D.new()
	body.set_script(FixtureScript)
	body.set(&"mode", mode)
	body.position = Vector3(float(cell["x"]) * Config.GRID_STEP, 0.0, float(cell["z"]) * Config.GRID_STEP)
	add_child(body)


func _move_player() -> void:
	var cell: Dictionary = _layout.get("player", {"x": 0, "z": 0})
	var lift := Config.PLAYER_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE
	_player.position = Vector3(float(cell["x"]) * Config.GRID_STEP, lift, float(cell["z"]) * Config.GRID_STEP)
	if _player is CharacterBody3D:
		(_player as CharacterBody3D).velocity = Vector3.ZERO


func _spawn_points() -> Array:
	var points: Array = []
	for spawn: Dictionary in _layout.get("spawns", []):
		points.append(Vector3(float(spawn["x"]) * Config.GRID_STEP, 0.9, float(spawn["z"]) * Config.GRID_STEP))
	return points


func _build_side() -> void:
	var panel := CanvasLayer.new()
	panel.name = "Offers"
	panel.set_script(SideScript)
	add_child(panel)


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


func _cleared_hint() -> String:
	var flow := get_tree().get_first_node_in_group(&"flow")
	var text := "Q притягивает коробки. Пробел — кувырок. E — награда, лавка и двери."
	if flow != null and bool(flow.call(&"last_merchant_floor")):
		var node: Dictionary = flow.call(&"current_node")
		if not node.is_empty() and StringName(node.get("type", &"")) == Layout.ROOM_SHOP:
			text += "\nПоследний торговец."
	return text


func apply_offer(offer: Dictionary) -> bool:
	var offer_id := StringName(offer.get("id", &""))
	if offer_id == &"sell_ammo" or offer_id == &"sell_special" or offer_id == &"sell_gun":
		return _sell_offer(offer)
	if offer_id == &"gun" or offer_id == &"shotgun":
		return _buy_gun(offer)
	if not _can_give(offer):
		return false
	var price := int(offer.get("price", 0))
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if price > 0 and (weapon == null or not bool(weapon.call(&"spend_reserve", price))):
		return false
	var given := _give_offer(offer)
	if given:
		var rules := get_tree().get_first_node_in_group(&"flow")
		if rules != null:
			rules.call(&"mark_reward")
	return given


func _sell_offer(offer: Dictionary) -> bool:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon == null:
		return false
	var offer_id := StringName(offer.get("id", &""))
	if offer_id == &"sell_ammo":
		return int(weapon.call(&"sell_bundle")) > 0
	if offer_id == &"sell_special":
		return int(weapon.call(&"sell_special")) > 0
	if offer_id == &"sell_gun":
		return int(weapon.call(&"sell_slot", int(offer.get("slot", -1)))) > 0
	return false


func _buy_gun(offer: Dictionary) -> bool:
	if not _can_give(offer):
		return false
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon == null:
		return false
	var offer_id := StringName(offer.get("id", &""))
	var gun := &"shotgun" if offer_id == &"shotgun" else StringName(offer.get("gun", &""))
	var letters := ""
	var stock := -1
	if gun == &"shotgun":
		var loaded := mini(Config.SHOTGUN_START_TUBE, Config.SHOTGUN_RESERVE)
		letters = "a".repeat(loaded)
		stock = Config.SHOTGUN_RESERVE - loaded
	else:
		letters = String(weapon.call(&"partial_rounds", gun))
		stock = int(weapon.call(&"partial_stock", gun))
	var answer := String(weapon.call(&"try_take_gun", gun, letters, stock, 0, 0, int(offer.get("price", 0))))
	if answer != "taken":
		return false
	var rules := get_tree().get_first_node_in_group(&"flow")
	if rules != null:
		rules.call(&"mark_reward")
	return true


func _can_give(offer: Dictionary) -> bool:
	var offer_id := StringName(offer.get("id", &""))
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var player := get_tree().get_first_node_in_group(&"player")
	if offer_id == &"noop":
		return false
	if offer_id == &"ammo" or offer_id == &"shell":
		return weapon != null
	if offer_id == &"heal" or offer_id == &"event_risk":
		return player != null
	var rules := get_tree().get_first_node_in_group(&"flow")
	var one_gun := rules != null and bool(rules.call(&"has_mutator", &"one_gun"))
	if offer_id == &"shotgun":
		return weapon != null and not one_gun and not bool(weapon.get("has_shotgun"))
	if offer_id == &"relic" or offer_id == &"altar_curse" or offer_id == &"gadget":
		return get_tree().get_first_node_in_group(&"loadout") != null
	if offer_id == &"altar_hp":
		return player != null and int(player.get("hp")) > int(offer.get("amount", 0))
	if offer_id == &"altar_swap":
		return weapon != null and bool(weapon.call(&"has_second"))
	if offer_id == &"gun":
		return weapon != null and not one_gun
	return weapon != null and not bool(weapon.call(&"offer_closed", offer_id))


func _give_offer(offer: Dictionary) -> bool:
	var offer_id := StringName(offer.get("id", &""))
	var amount := int(offer.get("amount", 0))
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var player := get_tree().get_first_node_in_group(&"player")
	if offer_id == &"ammo":
		if weapon == null:
			return false
		weapon.call(&"add_reserve", amount)
		return true
	if offer_id == &"shell":
		if weapon == null:
			return false
		weapon.call(&"add_shells", amount)
		return true
	if offer_id == &"heal":
		if player == null:
			return false
		player.call(&"heal", amount)
		return true
	if offer_id == &"event_risk":
		if player == null or weapon == null:
			return false
		player.set(&"hp", maxi(1, int(player.get(&"hp")) - Config.EVENT_RISK_HURT))
		weapon.call(&"add_reserve", amount)
		return true
	if offer_id == &"shotgun":
		if weapon == null:
			return false
		weapon.call(&"equip_shotgun")
		return true
	var board := get_tree().get_first_node_in_group(&"loadout")
	if offer_id == &"relic" or offer_id == &"altar_curse":
		return board != null and bool(board.call(&"add_relic", StringName(offer.get("relic", &""))))
	if offer_id == &"altar_hp":
		if player == null or board == null:
			return false
		player.set("hp", maxi(1, int(player.get("hp")) - amount))
		return bool(board.call(&"add_relic", StringName(offer.get("relic", &""))))
	if offer_id == &"altar_swap":
		return weapon != null and bool(weapon.call(&"swap_second", StringName(offer.get("gun", &""))))
	if offer_id == &"gun":
		if weapon == null:
			return false
		weapon.call(&"equip_slot", StringName(offer.get("gun", &"")))
		return true
	if offer_id == &"gadget":
		if board == null:
			return false
		board.call(&"set_gadget", StringName(offer.get("gadget", &"")))
		return true
	if weapon == null:
		return false
	return bool(weapon.call(&"grant_offer", offer_id))


func _event_rows(flow: Node) -> Array:
	var ammo := Config.REWARD_AMMO
	var heal := int(Config.PLAYER_MAX_HP * 0.25)
	var risky := ammo * 2
	var second := {
		"id": &"heal",
		"amount": heal,
		"price": 0,
		"text": "Чужая аптечка. +%d здоровья." % heal,
	}
	if bool(flow.call(&"has_mutator", &"no_heal")):
		second = {
			"id": &"ammo",
			"amount": ammo,
			"price": 0,
			"text": "Ещё патроны, %d. Лечиться здесь нельзя." % ammo,
		}
	return [
		{
			"id": &"ammo",
			"amount": ammo,
			"price": 0,
			"text": "Ящик. Патроны лежат открыто, %d." % ammo,
		},
		second,
		{
			"id": &"event_risk",
			"amount": risky,
			"price": 0,
			"text": "Сигнал. +%d патронов и удар на %d. Ниже 1 здоровья не упадёте." % [risky, Config.EVENT_RISK_HURT],
		},
	]


func _furnish(flow: Node, node: Dictionary) -> void:
	_free_group(&"goods")
	var room_type := StringName(node.get("type", &""))
	var spot := _reward_spot()
	var loot: RandomNumberGenerator = flow.get("streams").get("loot")
	var rich := (
		room_type == Layout.ROOM_ELITE
		or room_type == Layout.ROOM_MINIBOSS
		or room_type == Layout.ROOM_BOSS
	)
	if room_type == Layout.ROOM_EVENT:
		if not bool(flow.call(&"reward_taken")):
			_place_pedestal("Событие", _event_rows(flow), spot)
		return
	if room_type == Layout.ROOM_SHOP:
		_place_merchant(flow, spot, loot)
		return
	if room_type == Layout.ROOM_REST:
		if not bool(flow.call(&"reward_taken")):
			_place_pedestal("Привал", _rest_rows(loot), spot)
		return
	if room_type == Layout.ROOM_ALTAR:
		if bool(flow.call(&"reward_taken")):
			return
		var board := get_tree().get_first_node_in_group(&"loadout")
		var weapon := get_tree().get_first_node_in_group(&"weapon")
		var rows: Array = []
		if board != null:
			var second := weapon != null and bool(weapon.call(&"has_second"))
			rows = board.call(&"altar_rows", loot, second)
		_place_pedestal("Алтарь", rows, spot)
		return
	if bool(flow.call(&"reward_taken")):
		return
	if Layout.fights(room_type) or room_type == Layout.ROOM_CHEST:
		var item_choice := room_type == Layout.ROOM_BOSS or room_type == Layout.ROOM_MINIBOSS
		_place_pedestal("Награда", _reward_rows(loot, rich, item_choice), spot)


func _place_pedestal(title: String, rows: Array, spot: Vector3) -> void:
	if rows.is_empty():
		return
	var pedestal := Node3D.new()
	pedestal.set_script(PedestalScript)
	pedestal.set(&"offer_title", title)
	pedestal.set(&"rows", rows)
	pedestal.position = spot
	add_child(pedestal)


func _place_merchant(flow: Node, spot: Vector3, loot: RandomNumberGenerator) -> void:
	var merchant := Node3D.new()
	merchant.set_script(MerchantScript)
	var open := bool(flow.call(&"merchant_here"))
	merchant.set(&"open", open)
	if open:
		merchant.set(&"rows", _merchant_rows(loot))
	merchant.position = spot + Vector3(2.2, 0.0, 0.0)
	add_child(merchant)


func _reward_spot() -> Vector3:
	var cell: Dictionary = _layout.get("reward", {"x": 0, "z": 0})
	return Vector3(float(cell.get("x", 0)) * Config.GRID_STEP, 0.0, float(cell.get("z", 0)) * Config.GRID_STEP)


func _reward_rows(loot: RandomNumberGenerator, rich: bool, item_choice: bool = false) -> Array:
	var scale := Config.ELITE_REWARD_MULT if rich else 1
	var rows: Array = [
		{"id": &"ammo", "amount": Config.REWARD_AMMO * scale, "price": 0, "text": "Патроны винтовки +%d" % (Config.REWARD_AMMO * scale)},
		{"id": &"heal", "amount": Config.REWARD_HEAL * scale, "price": 0, "text": "Лечение +%d" % (Config.REWARD_HEAL * scale)},
	]
	var upgrade := _open_upgrade(loot)
	if upgrade != &"":
		rows.append({"id": upgrade, "amount": 0, "price": 0, "text": _upgrade_name(upgrade)})
	else:
		rows.append({"id": &"shell", "amount": Config.REWARD_SHELLS * scale, "price": 0, "text": "Патроны дробовика +%d" % (Config.REWARD_SHELLS * scale)})
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board == null:
		return rows
	if item_choice:
		var relic_row: Dictionary = board.call(&"offer_relic", loot, false)
		if not relic_row.is_empty():
			rows[rows.size() - 1] = relic_row
		return rows
	var roll := loot.randf()
	if roll < 0.5:
		var relic_row: Dictionary = board.call(&"offer_relic", loot, false)
		if not relic_row.is_empty():
			rows[rows.size() - 1] = relic_row
	elif roll < 0.75:
		rows[rows.size() - 1] = _gadget_row(loot)
	else:
		var gun_row := _gun_row(loot)
		if not gun_row.is_empty():
			rows[rows.size() - 1] = gun_row
	return rows


func _gun_row(loot: RandomNumberGenerator) -> Dictionary:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var held: Array[StringName] = []
	if weapon != null:
		held.append(StringName(String(weapon.get("slot_a"))))
		held.append(StringName(String(weapon.get("slot_b"))))
		held.append(StringName(String(weapon.get("slot_c"))))
	var pool: Array[StringName] = []
	for id: StringName in [&"smg", &"revolver", &"machine_gun", &"shotgun", &"rifle", &"launcher"]:
		if not held.has(id):
			pool.append(id)
	if pool.is_empty():
		return {}
	var pick: StringName = pool[loot.randi() % pool.size()]
	return {
		"id": &"gun",
		"gun": pick,
		"amount": 0,
		"price": 0,
		"text": "Ствол: %s. Встаёт в свой слот, прежний в этом слоте пропадает." % Relics.gun_name(pick),
	}


func _gadget_row(loot: RandomNumberGenerator) -> Dictionary:
	var ids: Array[StringName] = [&"grenade", &"mine", &"turret", &"medkit"]
	var names := {&"grenade": "Граната", &"mine": "Мина", &"turret": "Турель", &"medkit": "Аптечка"}
	var pick: StringName = ids[loot.randi() % ids.size()]
	return {
		"id": &"gadget",
		"gadget": pick,
		"amount": 0,
		"price": 0,
		"text": "Гаджет: %s. Один слот, подбор меняет его. Q в бою." % String(names[pick]),
	}


func _rest_rows(loot: RandomNumberGenerator) -> Array:
	var heal := int(Config.PLAYER_MAX_HP * Config.REST_HEAL_FRACTION)
	var board := get_tree().get_first_node_in_group(&"loadout")
	var heal_text := "Полечиться +%d" % heal
	var heal_id: StringName = &"heal"
	var rules := get_tree().get_first_node_in_group(&"flow")
	if rules != null and bool(rules.call(&"has_mutator", &"no_heal")):
		heal_text = "Мутатор: лечение закрыто"
		heal_id = &"noop"
		heal = 0
	elif board != null and bool(board.call(&"blocks_rest")):
		heal_text = "Проклятие: привал не лечит"
		heal_id = &"noop"
		heal = 0
	var rows: Array = [
		{"id": heal_id, "amount": heal, "price": 0, "text": heal_text},
	]
	var upgrade := _open_upgrade(loot)
	if upgrade != &"":
		rows.append({"id": upgrade, "amount": 0, "price": 0, "text": "Улучшить: %s" % _upgrade_name(upgrade)})
	return rows


func _merchant_rows(loot: RandomNumberGenerator) -> Array:
	var ammo_cost := _priced(Config.MERCHANT_AMMO_COST)
	var heal_cost := _priced(Config.MERCHANT_HEAL_COST)
	var shell_cost := _priced(Config.MERCHANT_SHELL_COST)
	var rules := get_tree().get_first_node_in_group(&"flow")
	var sealed := rules != null and bool(rules.call(&"has_mutator", &"no_heal"))
	var rows: Array = [
		{"id": &"ammo", "amount": Config.MERCHANT_PACK_AMMO, "price": ammo_cost, "text": "Патроны +%d — %d" % [Config.MERCHANT_PACK_AMMO, ammo_cost]},
		{"id": &"heal" if not sealed else &"noop", "amount": Config.MERCHANT_PACK_HEAL if not sealed else 0, "price": heal_cost if not sealed else 0, "text": "Лечение закрыто мутатором" if sealed else "Лечение +%d — %d" % [Config.MERCHANT_PACK_HEAL, heal_cost]},
		{"id": &"shell", "amount": Config.MERCHANT_PACK_SHELLS, "price": shell_cost, "text": "Дробь +%d — %d" % [Config.MERCHANT_PACK_SHELLS, shell_cost]},
	]
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var one_gun := rules != null and bool(rules.call(&"has_mutator", &"one_gun"))
	if weapon != null and not one_gun and not bool(weapon.get("has_shotgun")):
		var gun_cost := _priced(Config.MERCHANT_SHOTGUN_COST)
		rows.append({"id": &"shotgun", "amount": 0, "price": gun_cost, "text": "Дробовик — %d" % gun_cost})
	var upgrade := _open_upgrade(loot)
	if upgrade != &"" and rows.size() < 5:
		var weapon_node := get_tree().get_first_node_in_group(&"weapon")
		var label := String(weapon_node.call(&"describe_offer", upgrade)) if weapon_node != null else _upgrade_name(upgrade)
		rows.append({"id": upgrade, "amount": 0, "price": _offer_price(upgrade), "text": label})
	return rows


func _open_upgrade(loot: RandomNumberGenerator) -> StringName:
	var deck: Array[StringName] = [
		&"reload", &"cover", &"magazine", &"spread", &"pierce", &"ricochet", &"barrel", &"reload_move"
	]
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var open: Array[StringName] = []
	for offer_id: StringName in deck:
		if weapon != null and bool(weapon.call(&"offer_closed", offer_id)):
			continue
		open.append(offer_id)
	if open.is_empty():
		return &""
	return open[loot.randi() % open.size()]


func _priced(base: int) -> int:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return base
	return int(flow.call(&"priced", base))


func _offer_price(offer_id: StringName) -> int:
	return _priced(_raw_price(offer_id))


func _raw_price(offer_id: StringName) -> int:
	match offer_id:
		&"reload":
			return Config.SHOP_RELOAD_COST
		&"cover":
			return Config.SHOP_COVER_COST
		&"magazine":
			return Config.SHOP_MAG_COST
		&"spread":
			return Config.SHOP_SPREAD_COST
		&"pierce":
			return Config.SHOP_PIERCE_COST
		&"ricochet":
			return Config.SHOP_RICOCHET_COST
		&"barrel":
			return Config.SHOP_BARREL_COST
		&"reload_move":
			return Config.SHOP_RELOAD_MOVE_COST
	return 0


func _upgrade_name(offer_id: StringName) -> String:
	match offer_id:
		&"reload":
			return "Быстрее перезарядка"
		&"cover":
			return "Крепче укрытия"
		&"magazine":
			return "Больше магазин"
		&"spread":
			return "Ровнее ствол"
		&"pierce":
			return "Глубже пробитие"
		&"ricochet":
			return "Ещё рикошет"
		&"barrel":
			return "Толще бочки"
		&"reload_move":
			return "Быстрее на перезарядке"
	return "Улучшение"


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
		maxi(1, exits)
	)
	_apply_layout(_layout)
	if state == int(flow.State.CLEARED):
		open_doors()
	_debug.visible = true
	_debug.text = _debug_text()


func _debug_text() -> String:
	if _layout.is_empty():
		return "Арена ещё не собрана"
	var radius := int(_layout.get("radius", 6))
	var blocked: Dictionary = {}
	for cover: Dictionary in _layout.get("covers", []):
		blocked[Vector2i(int(cover["x"]), int(cover["z"]))] = str(cover["kind"]).substr(0, 1)
	var spawns: Dictionary = {}
	for spawn: Dictionary in _layout.get("spawns", []):
		spawns[Vector2i(int(spawn["x"]), int(spawn["z"]))] = true
	var doors: Dictionary = {}
	for door: Dictionary in _layout.get("doors", []):
		doors[Vector2i(int(door["x"]), int(door["z"]))] = true
	var player_cell: Dictionary = _layout.get("player", {})
	var start := Vector2i(int(player_cell.get("x", 0)), int(player_cell.get("z", 0)))
	var lines: PackedStringArray = PackedStringArray()
	lines.append("Сид арены %d, попытка %d" % [_arena_seed + _preview_salt, int(_layout.get("attempts", 1))])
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


func _build_debug_layer() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 25
	add_child(layer)
	_debug = Label.new()
	_debug.position = Vector2(12, 12)
	_debug.add_theme_color_override(&"font_color", Config.UI_NEON)
	_debug.visible = false
	layer.add_child(_debug)


func _free_group(group_name: StringName) -> void:
	for node in get_tree().get_nodes_in_group(group_name):
		node.queue_free()


func _add_cover(spot: Vector3, row: Dictionary) -> void:
	var cover := StaticBody3D.new()
	cover.set_script(row["script"])
	cover.set("is_column", bool(row["is_column"]))
	cover.set("hp", int(row["hp"]))
	cover.set("_max_hp", int(row["hp"]))
	cover.set("material_id", row["material_id"])
	cover.set("ap_pierces", bool(row["ap_pierces"]))
	cover.set("explosive", bool(row["explosive"]))
	cover.position = spot
	add_child(cover)


func _build_waves() -> void:
	var waves := Node.new()
	waves.set_script(WaveScript)
	add_child(waves)


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.set_script(HudScript)
	add_child(hud)


func _build_shop() -> void:
	var shop := CanvasLayer.new()
	shop.set_script(ShopScript)
	add_child(shop)


func _build_floor() -> void:
	var size := Vector3(
		Config.ARENA_HALF_EXTENT * 2.0,
		Config.FLOOR_THICKNESS,
		Config.ARENA_HALF_EXTENT * 2.0
	)
	var body := _make_static_box(size, Config.FLOOR_COLOR)
	body.position = Vector3(0.0, -Config.FLOOR_THICKNESS * 0.5, 0.0)
	for child in body.get_children():
		if child is MeshInstance3D:
			_floor_material = (child as MeshInstance3D).material_override as StandardMaterial3D
	add_child(body)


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


func _place_wall(size: Vector3, position: Vector3) -> void:
	var body := _make_static_box(size, Config.WALL_COLOR)
	body.position = position
	add_child(body)
	var mesh := body.get_child(1) as MeshInstance3D
	if mesh != null and mesh.material_override is StandardMaterial3D:
		_wall_materials.append(mesh.material_override as StandardMaterial3D)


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
