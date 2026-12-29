## Восемь секунд: тела потолка двора с физикой, тактика, искры, звук. Гонять отдельно: худший кадр физики и среднее время процессора.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/data/catalog.gd, scripts/world/tactics/tactics.gd, scripts/actors/enemies/core/predict.gd, scripts/actors/enemies/core/steer.gd, scripts/fx/effects.gd, scripts/fx/sound.gd, scripts/combat/pool.gd, scripts/combat/bullet.gd, scripts/world/cover/cover.gd, scripts/actors/player.gd, scripts/world/room/room_bench.gd.
## Док: docs/IMPLEMENTED.md
## Рядом с другими процессами Godot замер врёт.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает predict.gd (упреждение хода игрока).
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает effects.gd.
const EffectsScript := preload("res://scripts/fx/effects.gd")
## Подключает sound.gd.
const SoundScript := preload("res://scripts/fx/sound.gd")
## Подключает pool.gd.
const PoolScript := preload("res://scripts/combat/pool.gd")
## Подключает bullet.gd.
const BulletScript := preload("res://scripts/combat/bullet.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает room_bench.gd.
const PeakRoom := preload("res://scripts/world/room/room_bench.gd")

## Служебное поле стенда проверки.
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

## Служебное поле стенда проверки.
var _built := false
## Прогон начат.
var _started := 0
## Служебное поле стенда проверки.
var _angle := 0.0
## Служебное поле стенда проверки.
var _spark_at := 0.0
## Служебное поле стенда проверки.
var _recycle_at := 0.0
## Служебное поле стенда проверки.
var _spawned := 0
## Тела противника.
var _bodies: Array[Node] = []
## Склад пуль стенда.
var _pool: Node
## Герой стенда.
var _player: CharacterBody3D
## Тактика стенда.
var _tactics: Node
## Служебное поле стенда проверки.
var _effects: Node
## Служебное поле стенда проверки.
var _sound: Node
## Миллисекунды.
var _wall_ms: Array[float] = []
## Миллисекунды.
var _cpu_ms: Array[float] = []
## Миллисекунды.
var _physics_ms: Array[float] = []
## Миллисекунды.
var _process_ms: Array[float] = []
## Миллисекунды.
var _tick_ms: Array[float] = []
## Пути стенда.
var _paths: Array[int] = []
## Служебное поле стенда проверки.
var _parts: Dictionary = { }
## Служебное поле стенда проверки.
var _sampled := false


## Собирает сцену, 8 с двигает игрока и копит кадры, затем отчёт и выход.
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
	if _tactics != null:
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


## Комната ring, тактика, игрок, камера, эффекты, звук, склад пуль и PERF_BODIES тел смеси MIX.
func _build() -> void:
	var world := Node3D.new()
	world.name = "Peak"
	root.add_child(world)
	current_scene = world
	var layout: Dictionary = PeakRoom.make(&"ring")
	var room: Dictionary = PeakRoom.stamp(world, layout, false)
	print(
		"PEAK room form=%s walls=%d covers=%d kits=%d hazards=%d"
		% [
			String(room.get("form", "")),
			int(room.get("walls", 0)),
			int(room.get("covers", 0)),
			int(room.get("kits", 0)),
			int(room.get("hazards", 0)),
		]
	)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	world.add_child(_tactics)
	_tactics.call(&"bind", layout)
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_player.add_to_group(&"player")
	world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	var weapon := _player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.set_physics_process(false)
		weapon.set_process(false)
	_player.hp = 400
	_tactics.call(&"set_player", _player)
	var cam := Camera3D.new()
	cam.add_to_group(&"camera")
	world.add_child(cam)
	cam.position = Vector3(0.0, 18.0, 12.0)
	cam.look_at(Vector3.ZERO)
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
	_fill_live_on(layout)


## Игрок ходит по кругу радиуса 5 м; каждые 0,2 с искра и выстрел штурмовой; hp не ниже 200.
func _drive(delta: float) -> void:
	if _player == null:
		return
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


## Добирает тела до PERF_BODIES на площадках комнаты и регистрирует их в тактике.
func _fill_live_on(layout: Dictionary) -> void:
	var goal := int(Config.PERF_BODIES)
	var pads: Array[Vector3] = PeakRoom.pads(layout, goal)
	while _bodies.size() < goal:
		var kind: StringName = MIX[_spawned % MIX.size()]
		var at: Vector3 = pads[_spawned % pads.size()]
		var body := _spawn(kind, at, _pool)
		if body == null:
			break
		_bodies.append(body)
		if _tactics != null:
			_tactics.call(&"register_body", body)
		_spawned += 1


## Через 1 с меряет apart, predict и step тактики и число пар столкновений.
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


## Тело вида из каталога с полями карточки и складом пуль, если вид стреляет.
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


## Фабрика тела пули для склада pool.
func _make_bullet(pool: Node) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set(&"pool", pool)
	pool.add_child(bullet)
	return bullet


## Печатает кадры и процессор; код 1 если тел меньше PERF_BODIES, худшая физика выше PERF_FRAME_MS или среднее время процессора выше PERF_CPU_MS.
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
	var cpu_p95 := _pct_from(_cpu_ms, 0.95, warm)
	var phys_p95 := _pct_from(_physics_ms, 0.95, warm)
	print(
		(
			"PEAK build_wall_ms=%.2f frames=%d wall_avg_ms=%.2f wall_worst_ms=%.2f "
			+ "wall_worst_at=%d cpu_avg_ms=%.2f cpu_p95_ms=%.2f cpu_worst_ms=%.2f "
			+ "physics_worst_ms=%.2f physics_p95_ms=%.2f process_worst_ms=%.2f"
		)
		% [
			build_wall,
			maxi(0, _wall_ms.size() - warm),
			wall_avg,
			wall_worst,
			_index_of_from(_wall_ms, wall_worst, warm),
			cpu_avg,
			cpu_p95,
			cpu_worst,
			physics_worst,
			phys_p95,
			process_worst,
		]
	)
	var skips := 0
	if _pool != null:
		skips = int(_pool.get(&"enemy_skips"))
	print(
		(
			"PEAK tick_avg_ms=%.3f tick_worst_ms=%.3f paths_avg=%.2f "
			+ "paths_worst=%d spawned=%d live=%d enemy_skips=%d"
		)
		% [tick_avg, tick_worst, paths_avg, paths_worst, _spawned, _bodies.size(), skips]
	)
	var rest := 0
	for body: Node in _bodies:
		if body != null and is_instance_valid(body) and bool(body.get_meta(&"post_rest", false)):
			rest += 1
	var tp: Dictionary = { }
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
			+ "(hard: same caps) siege_cap=%d room_total=%d scene_bodies=%d"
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
	print(
		"PEAK cpu_target_ms=%.2f cpu_avg_ms=%.2f physics_target_ms=%.2f physics_worst_ms=%.2f"
		% [Config.PERF_CPU_MS, cpu_avg, Config.PERF_FRAME_MS, physics_worst]
	)
	if physics_worst > Config.PERF_FRAME_MS:
		push_error("худший кадр физики %.2f > %.2f" % [physics_worst, Config.PERF_FRAME_MS])
		print("PEAK_EXIT 1")
		return 1
	if cpu_avg > Config.PERF_CPU_MS:
		push_error("среднее CPU %.2f > %.2f" % [cpu_avg, Config.PERF_CPU_MS])
		print("PEAK_EXIT 1")
		return 1
	print("PEAK_EXIT 0")
	return 0


## Среднее массива или 0.
func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var sum := 0.0
	for value: float in values:
		sum += value
	return sum / float(values.size())


## Максимум массива.
func _worst(values: Array[float]) -> float:
	var worst := 0.0
	for value: float in values:
		worst = maxf(worst, value)
	return worst


## Среднее с индекса start.
func _mean_from(values: Array[float], start: int) -> float:
	if values.size() <= start:
		return 0.0
	var sum := 0.0
	for index: int in range(start, values.size()):
		sum += values[index]
	return sum / float(values.size() - start)


## Максимум с индекса start.
func _worst_from(values: Array[float], start: int) -> float:
	var worst := 0.0
	for index: int in range(start, values.size()):
		worst = maxf(worst, values[index])
	return worst


## Первый индекс с start, где значение равно цели target, иначе −1.
func _index_of_from(values: Array[float], target: float, start: int) -> int:
	for index: int in range(start, values.size()):
		if is_equal_approx(values[index], target):
			return index
	return -1


## Перцентиль p отсортированной копии с индекса start.
func _pct_from(values: Array[float], p: float, start: int) -> float:
	if values.size() <= start:
		return 0.0
	var copy: Array[float] = []
	for index: int in range(start, values.size()):
		copy.append(values[index])
	copy.sort()
	var i := clampi(int(round(float(copy.size() - 1) * p)), 0, copy.size() - 1)
	return copy[i]


## Среднее целого массива или 0.
func _mean_int(values: Array[int]) -> float:
	if values.is_empty():
		return 0.0
	var sum := 0
	for value: int in values:
		sum += value
	return float(sum) / float(values.size())
