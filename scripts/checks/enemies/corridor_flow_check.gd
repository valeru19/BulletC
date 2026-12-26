## Пропускная способность коридора G-fix3b: живая физика, 20 кодов, 4–10 м.
## Боевики, собаки, смесь, встречные. Проба 6 кодов Склада пишет источники направления.
## Проверка, в игру не входит. Док: docs/ENEMIES.md
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const Layout := preload("res://scripts/world/room/layout.gd")
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
const RoomBench := preload("res://scripts/world/room/room_bench.gd")
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")
const PoolScript := preload("res://scripts/combat/pool.gd")
const BulletScript := preload("res://scripts/combat/bullet.gd")
const EffectsScript := preload("res://scripts/fx/effects.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")

const NEED_MAPS := 20
const RUN_S := 14.0
const STEP := 1.0 / 60.0

var _maps: Array = []
var _jobs: Array = []
var _job_i := -1
var _world: Node3D
var _tactics: Node
var _player: CharacterBody3D
var _pool: Node
var _bodies: Array = []
var _elapsed := 0.0
var _bad := 0
var _phase := 0
var _enter_s: PackedFloat32Array
var _exit_s: PackedFloat32Array
var _still: PackedFloat32Array
var _last_pos: Array = []
var _last_yaw: PackedFloat32Array
var _stops := 0
var _walls := 0
var _turns := 0
var _inside := 0
var _src_n: Dictionary = {}
var _probe_left := 6
var _pass10 := 0.0
var _pass10_n := 0


func _init() -> void:
	Engine.time_scale = 8.0


func _process(delta: float) -> bool:
	if _phase == 0:
		_maps = _collect()
		if _maps.size() < NEED_MAPS:
			push_error("мало карт коридора: %d" % _maps.size())
			print("CORRIDOR_FLOW_EXIT 1")
			quit(1)
			return true
		_jobs = _make_jobs()
		_phase = 1
		_next()
		return false
	if _phase == 1:
		_tick_job(delta)
		if _elapsed >= RUN_S or _all_out():
			_score_job()
			_clear()
			_next()
		return false
	print("CORRIDOR_FLOW jobs=%d bad=%d pass10=%.2f n=%d" % [_jobs.size(), _bad, _pass10, _pass10_n])
	if _bad != 0:
		print("CORRIDOR_FLOW_EXIT 1")
		quit(1)
	else:
		print("CORRIDOR_FLOW_EXIT 0")
		quit(0)
	return true


func _collect() -> Array:
	var maps: Array = []
	for biome: int in 3:
		for code: int in 900:
			var rng := RandomNumberGenerator.new()
			rng.seed = code * 17 + biome * 1009 + 9
			var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
			var rooms: Array = built.get("rooms", [])
			var halls: Array = built.get("corridors", [])
			if rooms.size() < 2 or halls.is_empty():
				continue
			var hall: Dictionary = _pick_hall(halls)
			if hall.is_empty():
				continue
			var a := _open_in_room(built, rooms[int(hall.get("a", 0))])
			var b := _open_in_room(built, rooms[int(hall.get("b", 0))])
			if a.x == 999 or b.x == 999:
				continue
			maps.append(
				{
					"built": built,
					"biome": biome,
					"code": code,
					"hall": hall,
					"len": _hall_m(hall),
					"cell_a": a,
					"cell_b": b,
					"wh": biome == 0,
				}
			)
			if maps.size() >= NEED_MAPS:
				break
		if maps.size() >= NEED_MAPS:
			break
	print("CORRIDOR_FLOW maps=%d" % maps.size())
	return maps


func _make_jobs() -> Array:
	var jobs: Array = []
	for row: Dictionary in _maps:
		jobs.append(_job(row, &"runners", [&"runner", &"runner", &"runner", &"runner", &"runner", &"runner"]))
		jobs.append(_job(row, &"swarms", [&"swarm", &"swarm", &"swarm", &"swarm", &"swarm", &"swarm"]))
		jobs.append(_job(row, &"mix", [&"runner", &"runner", &"swarm", &"swarm", &"shooter", &"heavy"]))
		jobs.append(_job(row, &"meet", [&"runner", &"runner", &"runner", &"runner", &"runner", &"runner"]))
	return jobs


func _job(row: Dictionary, mode: StringName, kinds: Array) -> Dictionary:
	var job := row.duplicate()
	job["mode"] = mode
	job["kinds"] = kinds
	return job


func _next() -> void:
	_job_i += 1
	if _job_i >= _jobs.size():
		_phase = 2
		return
	_boot(_jobs[_job_i])
	_elapsed = 0.0
	_stops = 0
	_walls = 0
	_turns = 0
	_inside = 0
	_src_n.clear()


func _boot(job: Dictionary) -> void:
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	var built: Dictionary = job["built"]
	RoomBench.stamp(_world, built, false)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	_world.add_child(_tactics)
	_tactics.set_process(true)
	_tactics.call(&"bind", _bind(built))
	var effects := Node.new()
	effects.set_script(EffectsScript)
	_world.add_child(effects)
	_pool = Node.new()
	_pool.set_script(PoolScript)
	_world.add_child(_pool)
	_pool.call(&"setup", 16, _make_bullet.bind(_pool))
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_player.add_to_group(&"player")
	_world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	var weapon := _player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.set_physics_process(false)
		weapon.set_process(false)
	_player.hp = 900
	_player.global_position = RoomShape.world_cell(job["cell_b"], 0.9)
	_tactics.call(&"set_player", _player)
	_tactics.call(&"_tick_nav", 1.0)
	if _tactics.has_method(&"warm_nav"):
		_tactics.call(&"warm_nav")
	_bodies.clear()
	var kinds: Array = job["kinds"]
	var n := kinds.size()
	_enter_s = PackedFloat32Array()
	_exit_s = PackedFloat32Array()
	_still = PackedFloat32Array()
	_last_yaw = PackedFloat32Array()
	_enter_s.resize(n)
	_exit_s.resize(n)
	_still.resize(n)
	_last_yaw.resize(n)
	_last_pos.clear()
	var hall: Dictionary = job["hall"]
	var mode: StringName = job["mode"]
	for i: int in n:
		var from_a := true
		if mode == &"meet":
			from_a = i < 3
		var cell: Vector2i = job["cell_a"] if from_a else job["cell_b"]
		var at := RoomShape.world_cell(cell, 0.9)
		at.x += (float(i % 3) - 1.0) * 0.45
		at.z += (float(i / 3) - 0.5) * 0.45
		var body := _spawn(kinds[i], at)
		if mode == &"meet":
			var goal: Vector3 = (
				RoomShape.world_cell(job["cell_b"], 0.9)
				if from_a
				else RoomShape.world_cell(job["cell_a"], 0.9)
			)
			body.set_meta(&"corridor_goal", goal)
		_bodies.append(body)
		_enter_s[i] = -1.0
		_exit_s[i] = -1.0
		_still[i] = 0.0
		_last_yaw[i] = 0.0
		_last_pos.append(at)
	_tactics.call(&"step")


func _tick_job(delta: float) -> void:
	if _tactics != null:
		_tactics.call(&"_tick_nav", delta)
	if Engine.get_process_frames() % 4 == 0 and _tactics != null:
		_tactics.call(&"step")
	var job: Dictionary = _jobs[_job_i]
	var hall: Dictionary = job["hall"]
	var probe := bool(job.get("wh", false)) and _probe_left > 0 and StringName(job["mode"]) == &"runners"
	for i: int in _bodies.size():
		var raw: Variant = _bodies[i]
		if raw == null or not is_instance_valid(raw) or not (raw is CharacterBody3D):
			continue
		var body := raw as CharacterBody3D
		_drive(body, delta)
		var here := body.global_position
		var on := bool(body.get_meta(&"corridor_on", false))
		var wait := bool(body.get_meta(&"corridor_wait", false))
		var in_cells := _in_hall(hall, here)
		if on and not wait and _enter_s[i] < 0.0 and in_cells:
			_enter_s[i] = _elapsed
		if _enter_s[i] >= 0.0 and _exit_s[i] < 0.0:
			if not on:
				_exit_s[i] = _elapsed
			elif not in_cells and here.distance_to(_player.global_position) < 3.5:
				_exit_s[i] = _elapsed
		var moved: Vector3 = here - _last_pos[i]
		moved.y = 0.0
		var speed := moved.length() / maxf(delta, 0.0001)
		if on and in_cells and not wait:
			if speed < 0.2:
				_still[i] += delta
				if _still[i] >= Config.CORRIDOR_STOP_S:
					_stops += 1
					_still[i] = 0.0
			else:
				_still[i] = 0.0
			var yaw := atan2(body.velocity.x, body.velocity.z)
			if speed > 0.4 and absf(angle_difference(yaw, _last_yaw[i])) > PI * 0.5:
				_turns += 1
			_last_yaw[i] = yaw
			if _hit_world(body):
				_walls += 1
		if _buried(built_mask(), here):
			_inside += 1
		var src := StringName(body.get_meta(&"steer_src", &""))
		if src != &"":
			_src_n[src] = int(_src_n.get(src, 0)) + 1
		if probe and i == 0 and on and Engine.get_process_frames() % 20 == 0:
			var v := Vector3(body.velocity.x, 0.0, body.velocity.z)
			print(
				"CORRIDOR_PROBE code=%d t=%.2f spd=%.2f dir=(%.2f,%.2f) src=%s wait=%s hit=%d"
				% [
					int(job["code"]),
					_elapsed,
					v.length(),
					v.x,
					v.z,
					String(src),
					str(wait),
					body.get_slide_collision_count(),
				]
			)
		_last_pos[i] = here
	if probe and _elapsed > 2.4:
		_probe_left -= 1
		print("CORRIDOR_PROBE src=%s code=%d biome=%d" % [str(_src_n), int(job["code"]), int(job["biome"])])
	_elapsed += delta


func _all_out() -> bool:
	if _bodies.is_empty():
		return true
	for i: int in _bodies.size():
		if _exit_s[i] < 0.0:
			return false
	return true


func _score_job() -> void:
	var job: Dictionary = _jobs[_job_i]
	var passed := 0
	var first := 99.0
	var last := 0.0
	for i: int in _bodies.size():
		if _exit_s[i] >= 0.0 and _enter_s[i] >= 0.0:
			passed += 1
			first = minf(first, _enter_s[i])
			last = maxf(last, _exit_s[i])
		elif _enter_s[i] >= 0.0 and _bodies[i].global_position.distance_to(_player.global_position) < 4.0:
			passed += 1
			first = minf(first, _enter_s[i])
			last = maxf(last, _elapsed)
	var span := last - first if passed > 0 else -1.0
	print(
		(
			"CORRIDOR_FLOW %s code=%d biome=%d len=%.1f passed=%d/%d span=%.2f "
			+ "stops=%d walls=%d turns=%d inside=%d src=%s"
		)
		% [
			String(job["mode"]),
			int(job["code"]),
			int(job["biome"]),
			float(job["len"]),
			passed,
			_bodies.size(),
			span,
			_stops,
			_walls,
			_turns,
			_inside,
			str(_src_n),
		]
	)
	if passed < _bodies.size():
		push_error("не все прошли коридор")
		_bad += 1
	if _stops > 0:
		push_error("остановка дольше 0,3 с в коридоре")
		_bad += 1
	if _walls > 0:
		push_error("контакт со стеной или косяком")
		_bad += 1
	if _turns > 0:
		push_error("разворот больше 90° в коридоре")
		_bad += 1
	if _inside > 0:
		push_error("тело внутри стены")
		_bad += 1
	if (
		StringName(job["mode"]) == &"runners"
		and float(job["len"]) >= 9.5
		and span > Config.CORRIDOR_PASS_S
		and span > 0.0
	):
		push_error("6 боевиков 10 м за %.2f с" % span)
		_bad += 1
	if StringName(job["mode"]) == &"runners" and float(job["len"]) >= 9.5 and span > 0.0:
		_pass10 += span
		_pass10_n += 1


func _drive(body: CharacterBody3D, delta: float) -> void:
	if not body.has_method(&"_physics_process"):
		return
	var left := delta
	while left > 0.0001:
		var dt := minf(STEP, left)
		body._physics_process(dt)
		left -= dt


func _spawn(kind: StringName, at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[kind]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", kind)
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	body.set(&"color", row["color"])
	if row.has("hunt_speed"):
		body.set(&"hunt_speed", float(row["hunt_speed"]))
	if row.has("melee_damage"):
		body.set(&"melee_damage", int(row["melee_damage"]))
		body.set(&"melee_range", float(row["melee_range"]))
		body.set(&"melee_cooldown", float(row["melee_cooldown"]))
	if row.has("fire_interval"):
		body.set(&"fire_range", float(row["fire_range"]))
		body.set(&"fire_interval", float(row["fire_interval"]))
		body.set(&"hunt_interval", float(row["hunt_interval"]))
		body.set(&"shot_damage", int(row["shot_damage"]))
		body.set(&"retarget_interval", float(row["retarget_interval"]))
		body.set(&"bullet_pool", _pool)
	if row.has("behavior"):
		body.set(&"behavior", row["behavior"])
	body.position = at
	_world.add_child(body)
	body.set_physics_process(false)
	return body


func _make_bullet(pool: Node) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set(&"pool", pool)
	pool.add_child(bullet)
	return bullet


func _bind(built: Dictionary) -> Dictionary:
	var span := maxi(14, int(built.get("span", 14)))
	return {
		"radius": span,
		"span": span,
		"mask": built.get("mask", { }),
		"cores": built.get("cores", { }),
		"corridor_walls": built.get("corridor_walls", []),
		"zone_of": built.get("zone_of", { }),
		"corridors": built.get("corridors", []),
		"rooms": built.get("rooms", []),
	}


func _pick_hall(halls: Array) -> Dictionary:
	for hall: Dictionary in halls:
		var m := _hall_m(hall)
		if m >= Config.CORRIDOR_LEN_M.x - 0.05 and m <= Config.CORRIDOR_LEN_M.y + 0.05:
			return hall
	return { }


func _hit_world(body: CharacterBody3D) -> bool:
	for i: int in body.get_slide_collision_count():
		var hit := body.get_slide_collision(i)
		var col := hit.get_collider()
		if col is CollisionObject3D:
			if int((col as CollisionObject3D).collision_layer) & Config.LAYER_WORLD != 0:
				return true
	return false


func _hall_m(hall: Dictionary) -> float:
	var n: int = (hall.get("cells", { }) as Dictionary).size()
	var cw := maxi(1, Config.CORRIDOR_WIDE_CELLS)
	return float(n / cw) * Config.GRID_STEP


func _in_hall(hall: Dictionary, at: Vector3) -> bool:
	return (hall.get("cells", { }) as Dictionary).has(RoomShape.cell_of(at))


func built_mask() -> Dictionary:
	if _job_i < 0 or _job_i >= _jobs.size():
		return { }
	return _jobs[_job_i]["built"].get("mask", { })


func _buried(mask: Dictionary, at: Vector3) -> bool:
	if mask.is_empty():
		return false
	var cell := RoomShape.cell_of(at)
	return not mask.has(cell)


func _open_in_room(built: Dictionary, room: Dictionary) -> Vector2i:
	if room.is_empty():
		return Vector2i(999, 999)
	var mask: Dictionary = built.get("mask", { })
	var cores: Dictionary = built.get("cores", { })
	var cx := int(room["x"]) + int(room["w"]) / 2
	var cz := int(room["z"]) + int(room["h"]) / 2
	var mid := Vector2i(cx, cz)
	if mask.has(mid) and not cores.has(mid):
		return mid
	for z: int in range(int(room["z"]), int(room["z"]) + int(room["h"])):
		for x: int in range(int(room["x"]), int(room["x"]) + int(room["w"])):
			var cell := Vector2i(x, z)
			if mask.has(cell) and not cores.has(cell):
				return cell
	return Vector2i(999, 999)


func _clear() -> void:
	if _world != null and is_instance_valid(_world):
		_world.free()
	_world = null
	_tactics = null
	_player = null
	_bodies.clear()
