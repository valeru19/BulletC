## Восемь секунд: живые тела потолка двора с физикой, тактика, искры, звук. Гонять отдельно.
## Приёмка кадра: TIME_PHYSICS_PROCESS, худший ≤ 16,67 мс. Рядом с другими процессами врёт.
## Проверка, в игру не входит. Док: docs/DESIGN_BIBLE.md › 7. Масштаб.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const TacticsScript := preload("res://scripts/world/tactics.gd")
const Predict := preload("res://scripts/actors/predict.gd")
const Steer := preload("res://scripts/actors/steer.gd")
const EffectsScript := preload("res://scripts/fx/effects.gd")
const SoundScript := preload("res://scripts/fx/sound.gd")
const PoolScript := preload("res://scripts/combat/pool.gd")
const BulletScript := preload("res://scripts/combat/bullet.gd")
const CoverScript := preload("res://scripts/world/cover.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")

const MIX: Array[StringName] = [
	&"runner",
	&"runner",
	&"runner",
	&"runner",
	&"runner",
	&"runner",
	&"runner",
	&"runner",
	&"shooter",
	&"shooter",
	&"shooter",
	&"shooter",
	&"shooter",
	&"shooter",
	&"shooter",
	&"shooter",
	&"heavy",
	&"heavy",
	&"heavy",
	&"shield",
	&"shield",
	&"shield",
	&"grenadier",
	&"grenadier",
	&"grenadier",
	&"medic",
	&"medic",
	&"sniper",
	&"sniper",
	&"sapper",
	&"sapper",
	&"saboteur",
	&"saboteur",
	&"summoner",
	&"summoner",
	&"charger",
	&"charger",
	&"charger",
	&"swarm",
	&"swarm",
]

var _built := false
var _started := 0
var _angle := 0.0
var _spark_at := 0.0
var _recycle_at := 0.0
var _spawned := 0
var _bodies: Array[Node] = []
var _pool: Node
var _player: CharacterBody3D
var _tactics: Node
var _effects: Node
var _sound: Node
var _wall_ms: Array[float] = []
var _cpu_ms: Array[float] = []
var _physics_ms: Array[float] = []
var _process_ms: Array[float] = []
var _tick_ms: Array[float] = []
var _paths: Array[int] = []
var _parts: Dictionary = {}
var _sampled := false


func _process(delta: float) -> bool:
	if not _built:
		_build()
		_built = true
		_started = Time.get_ticks_msec()
		return false
	_drive(delta)
	_wall_ms.append(delta * 1000.0)
	var process_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_process_ms.append(process_ms)
	_physics_ms.append(physics_ms)
	_cpu_ms.append(process_ms + physics_ms)
	_tick_ms.append(float(_tactics.get(&"last_tick_ms")))
	_paths.append(int(_tactics.get(&"last_paths")))
	if not _sampled and Time.get_ticks_msec() - _started >= 1000:
		_sample_parts()
		_sampled = true
	if Time.get_ticks_msec() - _started < 8000:
		return false
	var code := _report()
	if _sound != null and _sound.has_method(&"shutdown"):
		_sound.call(&"shutdown")
	quit(code)
	return true


func _build() -> void:
	var world := Node3D.new()
	world.name = "Peak"
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Config.LAYER_WORLD
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	floor_shape.shape = box
	floor_shape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	world.add_child(_tactics)
	_tactics.call(&"bind", { "radius": 16 })
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	var weapon := _player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.set_physics_process(false)
		weapon.set_process(false)
	_player.hp = 400
	_tactics.call(&"set_player", _player)
	var door := Node3D.new()
	door.set_script(preload("res://scripts/world/door.gd"))
	door.position = Vector3(14.0, 0.0, 0.0)
	world.add_child(door)
	for index: int in 6:
		var cover := StaticBody3D.new()
		cover.set_script(CoverScript)
		var angle := TAU * float(index) / 6.0
		cover.position = Vector3(cos(angle) * 6.0, 0.0, sin(angle) * 6.0)
		world.add_child(cover)
	_effects = Node.new()
	_effects.set_script(EffectsScript)
	world.add_child(_effects)
	if _effects.has_method(&"set_quality"):
		_effects.call(&"set_quality", 2)
	_sound = Node.new()
	_sound.set_script(SoundScript)
	world.add_child(_sound)
	var pool := Node.new()
	pool.set_script(PoolScript)
	world.add_child(pool)
	pool.call(&"setup", Config.BULLET_POOL_LIMIT, _make_bullet.bind(pool))
	_pool = pool
	_fill_live()


func _drive(delta: float) -> void:
	_angle += delta * 0.9
	var speed := 4.2
	_player.velocity = Vector3(-sin(_angle) * speed, 0.0, cos(_angle) * speed)
	_player.global_position = Vector3(cos(_angle) * 5.0, 0.9, sin(_angle) * 5.0)
	if _player.hp < 200:
		_player.hp = 400
	_spark_at += delta
	if _spark_at >= 0.2 and _effects != null:
		_spark_at = 0.0
		_effects.call(&"impact", _player.global_position, &"enemy")
		if _sound != null:
			_sound.call(&"shot", &"rifle")
	_recycle_at += delta


## Живых не больше волны, суммарно — цель третьего объекта. Не держит очередь на удалённых.
func _prune() -> void:
	var keep: Array[Node] = []
	for body: Node in _bodies:
		if is_instance_valid(body) and not body.is_queued_for_deletion():
			keep.append(body)
	_bodies = keep


func _fill_live() -> void:
	var goal := int(Config.PERF_BODIES)
	while _bodies.size() < goal:
		var kind: StringName = MIX[_spawned % MIX.size()]
		var angle := TAU * float(_spawned) / float(goal)
		var ring := 12.0 + float(_spawned / MIX.size()) * 0.8
		var body := _spawn(kind, Vector3(cos(angle) * ring, 0.7, sin(angle) * ring), _pool)
		if body == null:
			break
		_bodies.append(body)
		_spawned += 1


func _sample_parts() -> void:
	var t0 := Time.get_ticks_usec()
	for body: Node in _bodies:
		if body is CharacterBody3D:
			Steer.apart(body as CharacterBody3D)
	var apart_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	for body: Node in _bodies:
		Predict.point(body, _player, Config.LEAD_RUNNER, body.get_instance_id())
	var predict_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	_tactics.call(&"step")
	var tactics_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var pairs := 0
	pairs = int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
	_parts = {
		"apart": apart_ms,
		"predict": predict_ms,
		"tactics": tactics_ms,
		"slots_posts": tactics_ms,
		"pairs": pairs,
	}


func _spawn(kind: StringName, at: Vector3, pool: Node) -> Node:
	var row: Dictionary = Catalog.enemies()[kind]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", kind)
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	body.set(&"color", row["color"])
	if row.has(&"behavior"):
		body.set(&"behavior", row[&"behavior"])
	if row.has(&"hunt_speed"):
		body.set(&"hunt_speed", float(row[&"hunt_speed"]))
	if row.has(&"melee_damage"):
		body.set(&"melee_damage", int(row[&"melee_damage"]))
		body.set(&"melee_range", float(row[&"melee_range"]))
		body.set(&"melee_cooldown", float(row[&"melee_cooldown"]))
	if row.has(&"fire_interval"):
		body.set(&"fire_range", float(row[&"fire_range"]))
		body.set(&"fire_interval", float(row[&"fire_interval"]))
		body.set(&"hunt_interval", float(row[&"hunt_interval"]))
		body.set(&"shot_damage", int(row[&"shot_damage"]))
		body.set(&"retarget_interval", float(row[&"retarget_interval"]))
		body.set(&"bullet_pool", pool)
	if bool(row.get(&"uses_pool", false)):
		body.set(&"bullet_pool", pool)
	body.position = at
	current_scene.add_child(body)
	return body


func _make_bullet(pool: Node) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set(&"pool", pool)
	pool.add_child(bullet)
	return bullet


func _report() -> int:
	var raw_wall := _worst(_wall_ms)
	print(
		"PEAK physics_engine=%s raw_wall_worst_ms=%.2f raw_wall_at=%d"
		% [
			str(ProjectSettings.get_setting("physics/3d/physics_engine")),
			raw_wall,
			_index_of_from(_wall_ms, raw_wall, 0),
		]
	)
	var build_wall := _wall_ms[0] if not _wall_ms.is_empty() else 0.0
	var warm := mini(20, maxi(0, _physics_ms.size() / 8))
	var wall_avg := _mean_from(_wall_ms, warm)
	var wall_worst := _worst_from(_wall_ms, warm)
	var cpu_avg := _mean_from(_cpu_ms, warm)
	var cpu_worst := _worst_from(_cpu_ms, warm)
	var tick_avg := _mean(_tick_ms)
	var tick_worst := _worst(_tick_ms)
	var paths_avg := _mean_int(_paths)
	var paths_worst := 0
	for value: int in _paths:
		paths_worst = maxi(paths_worst, value)
	var physics_worst := _worst_from(_physics_ms, warm)
	var process_worst := _worst_from(_process_ms, warm)
	print(
		(
			"PEAK build_wall_ms=%.2f frames=%d wall_avg_ms=%.2f wall_worst_ms=%.2f "
			+ "wall_worst_at=%d cpu_avg_ms=%.2f cpu_worst_ms=%.2f "
			+ "physics_worst_ms=%.2f process_worst_ms=%.2f"
		)
		% [
			build_wall,
			maxi(0, _wall_ms.size() - warm),
			wall_avg,
			wall_worst,
			_index_of_from(_wall_ms, wall_worst, warm),
			cpu_avg,
			cpu_worst,
			physics_worst,
			process_worst,
		]
	)
	var skips := 0
	if _pool != null:
		skips = int(_pool.get(&"enemy_skips"))
	print(
		"PEAK tick_avg_ms=%.3f tick_worst_ms=%.3f paths_avg=%.2f paths_worst=%d spawned=%d live=%d enemy_skips=%d"
		% [tick_avg, tick_worst, paths_avg, paths_worst, _spawned, _bodies.size(), skips]
	)
	var rest := 0
	for body: Node in _bodies:
		if body != null and is_instance_valid(body) and bool(body.get_meta(&"post_rest", false)):
			rest += 1
	var tp: Dictionary = {}
	if _tactics != null:
		tp = _tactics.get(&"last_parts") as Dictionary
	print(
		"PEAK parts apart_ms=%.3f predict_ms=%.3f tactics_ms=%.3f pairs=%d post_rest=%d"
		% [
			float(_parts.get("apart", 0.0)),
			float(_parts.get("predict", 0.0)),
			float(_parts.get("tactics", 0.0)),
			int(_parts.get("pairs", 0)),
			rest,
		]
	)
	print(
		"PEAK tactics_parts prune=%.3f slots=%.3f fire=%.3f tokens=%.3f paths=%.3f"
		% [
			float(tp.get("prune", 0.0)),
			float(tp.get("slots", 0.0)),
			float(tp.get("fire", 0.0)),
			float(tp.get("tokens", 0.0)),
			float(tp.get("paths", 0.0)),
		]
	)
	var yard_cap := int(Config.ROOM_LIVE_CAP[2])
	print(
		(
			"PEAK difficulty=normal live_cap yard=%d shop=%d store=%d "
			+ "(hard: room_live_cap unused=0/0/0) siege_cap=%d room_total=%d scene_bodies=%d"
		)
		% [
			yard_cap,
			int(Config.ROOM_LIVE_CAP[1]),
			int(Config.ROOM_LIVE_CAP[0]),
			Config.SIEGE_ALIVE_CAP,
			int(Config.ROOM_BODIES[2]),
			_bodies.size(),
		]
	)
	if _spawned < int(Config.PERF_BODIES):
		push_error("пик не добрал %d тел: %d" % [int(Config.PERF_BODIES), _spawned])
		print("PEAK_EXIT 1")
		return 1
	if physics_worst > Config.PERF_FRAME_MS:
		push_error("физика %d тел %.2f мс выше 16.67" % [int(Config.PERF_BODIES), physics_worst])
		print("PEAK_EXIT 1")
		return 1
	print("PEAK cpu_target_ms=%.2f cpu_avg_ms=%.2f (headless TIME_PROCESS+PHYSICS)" % [Config.PERF_CPU_MS, cpu_avg])
	if physics_worst > 10.0:
		print("PEAK physics_over_10ms=%.2f (отрисовка ещё в бюджете кадра)" % physics_worst)
	print("PEAK_EXIT 0")
	return 0


func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var sum := 0.0
	for value: float in values:
		sum += value
	return sum / float(values.size())


func _worst(values: Array[float]) -> float:
	var worst := 0.0
	for value: float in values:
		worst = maxf(worst, value)
	return worst


func _mean_from(values: Array[float], start: int) -> float:
	if values.size() <= start:
		return 0.0
	var sum := 0.0
	for index: int in range(start, values.size()):
		sum += values[index]
	return sum / float(values.size() - start)


func _worst_from(values: Array[float], start: int) -> float:
	var worst := 0.0
	for index: int in range(start, values.size()):
		worst = maxf(worst, values[index])
	return worst


func _index_of_from(values: Array[float], target: float, start: int) -> int:
	for index: int in range(start, values.size()):
		if is_equal_approx(values[index], target):
			return index
	return -1


func _mean_int(values: Array[int]) -> float:
	if values.is_empty():
		return 0.0
	var sum := 0
	for value: int in values:
		sum += value
	return float(sum) / float(values.size())
