## Полный маршрут G-fix3a: 20 кодов, 6 форм, три комнаты и два коридора, живая физика.
## Отдельно боевик, собаки, стрелок. Короткая `transit_rush_check` рядом, её не заменяет.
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
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")

const FORMS: Array[StringName] = [&"L", &"T", &"U", &"ring", &"cross", &"row"]
const KINDS: Array[StringName] = [&"runner", &"swarm", &"shooter"]
const NEED_MAPS := 20
const RUN_S := 22.0
const STOP_S := 0.5
const TURN_DEG := 140.0
const BITE_S := 2.0
const CLUSTER_M := 2.0

var _jobs: Array = []
var _job_i := -1
var _world: Node3D
var _tactics: Node
var _player: CharacterBody3D
var _pool: Node
var _body: CharacterBody3D
var _elapsed := 0.0
var _still := 0.0
var _turns := 0
var _stops := 0
var _walls := 0
var _inside := 0
var _attacks := 0
var _engage_s := -1.0
var _bite_s := -1.0
var _shot_s := -1.0
var _shot_dist := -1.0
var _min_dist := 99.0
var _start_dist := 0.0
var _last_yaw := 0.0
var _last_pos := Vector3.ZERO
var _hp0 := 0
var _bad := 0
var _rows: Array = []
var _phase := 0
var _fail_dumped := false


func _init() -> void:
	Engine.time_scale = 8.0


func _process(delta: float) -> bool:
	if _phase == 0:
		_jobs = _collect()
		if _jobs.is_empty():
			push_error("нет карт 3 комнаты / 2 коридора")
			print("TRANSIT_ROUTE_EXIT 1")
			quit(1)
			return true
		_phase = 1
		_next()
		return false
	if _phase == 1:
		_tick_job(delta)
		if _elapsed >= RUN_S or _done_kind():
			_score_job()
			_clear_world()
			_next()
		return false
	if _phase == 2:
		_elapsed += delta
		if _tactics != null:
			_tactics.call(&"_tick_nav", delta)
		for node: Node in _world.get_children():
			if node is CharacterBody3D and node != _player:
				_drive_body(node as CharacterBody3D, delta)
		if _elapsed < 5.0:
			return false
		_bad += _score_arena()
		print("TRANSIT_ROUTE jobs=%d bad=%d" % [_rows.size(), _bad])
		if _bad != 0:
			print("TRANSIT_ROUTE_EXIT 1")
			quit(1)
		else:
			print("TRANSIT_ROUTE_EXIT 0")
			quit(0)
		return true
	return true


func _collect() -> Array:
	var maps: Array = []
	var have: Dictionary = { }
	for form: StringName in FORMS:
		have[form] = 0
	for biome: int in 3:
		for code: int in 800:
			var rng := RandomNumberGenerator.new()
			rng.seed = code * 17 + biome * 1009 + 5
			var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
			var rooms: Array = built.get("rooms", [])
			var halls: Array = built.get("corridors", [])
			if rooms.size() < 3 or halls.size() < 2:
				continue
			var form := StringName(built.get("shape_kind", &""))
			if FORMS.find(form) < 0:
				continue
			var need := 4
			if form == &"ring":
				need = 2
			if int(have.get(form, 0)) >= need:
				continue
			var a := _open_in_room(built, rooms[0])
			var b := _open_in_room(built, rooms[rooms.size() - 1])
			if a == Vector2i(999, 999) or b == Vector2i(999, 999):
				continue
			var pa := RoomShape.world_cell(a, 0.9)
			var pb := RoomShape.world_cell(b, 0.9)
			if pa.distance_to(pb) < Config.TRANSIT_DIST + 6.0:
				continue
			have[form] = int(have.get(form, 0)) + 1
			maps.append(
				{
					"built": built,
					"form": form,
					"biome": biome,
					"code": code,
					"player": a,
					"spawn": b,
				}
			)
			if maps.size() >= NEED_MAPS and _forms_ready(have):
				break
		if maps.size() >= NEED_MAPS and _forms_ready(have):
			break
	var jobs: Array = []
	for row: Dictionary in maps:
		for kind: StringName in KINDS:
			var job := row.duplicate()
			job["kind"] = kind
			jobs.append(job)
	print("TRANSIT_ROUTE maps=%d forms=%s" % [maps.size(), str(have)])
	return jobs


func _forms_ready(have: Dictionary) -> bool:
	for form: StringName in FORMS:
		if int(have.get(form, 0)) < 1:
			return false
	return true


func _next() -> void:
	_job_i += 1
	if _job_i >= _jobs.size():
		_boot_arena()
		_phase = 2
		_elapsed = 0.0
		return
	var job: Dictionary = _jobs[_job_i]
	_boot_map(job)
	_elapsed = 0.0
	_still = 0.0
	_turns = 0
	_stops = 0
	_walls = 0
	_inside = 0
	_attacks = 0
	_engage_s = -1.0
	_bite_s = -1.0
	_shot_s = -1.0
	_shot_dist = -1.0
	_min_dist = 99.0
	_last_yaw = 0.0
	_last_pos = _body.global_position if _body != null else Vector3.ZERO
	_start_dist = (
		_body.global_position.distance_to(_player.global_position)
		if _body != null and _player != null
		else 0.0
	)


func _boot_map(job: Dictionary) -> void:
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	var built: Dictionary = job["built"]
	RoomBench.stamp(_world, built, false)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	_world.add_child(_tactics)
	_tactics.set_process(true)
	var span := maxi(14, int(built.get("span", 14)))
	_tactics.call(
		&"bind",
		{
			"radius": span,
			"span": span,
			"mask": built.get("mask", { }),
			"cores": built.get("cores", { }),
			"corridor_walls": built.get("corridor_walls", []),
			"zone_of": built.get("zone_of", { }),
		}
	)
	var effects := Node.new()
	effects.set_script(EffectsScript)
	_world.add_child(effects)
	_pool = Node.new()
	_pool.set_script(PoolScript)
	_world.add_child(_pool)
	_pool.call(&"setup", 24, _make_bullet.bind(_pool))
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	var weapon := _player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.set_physics_process(false)
		weapon.set_process(false)
	_player.hp = 800
	_hp0 = int(_player.hp)
	var pcell: Vector2i = job["player"]
	_player.global_position = RoomShape.world_cell(pcell, 0.9)
	_tactics.call(&"set_player", _player)
	_tactics.call(&"_tick_nav", 1.0)
	var kind: StringName = job["kind"]
	_body = _spawn(kind, RoomShape.world_cell(job["spawn"], 0.9))
	_tactics.call(&"step")
	if _tactics.has_method(&"warm_nav"):
		_tactics.call(&"warm_nav")


func _tick_job(delta: float) -> void:
	if _body == null or not is_instance_valid(_body) or _player == null:
		_elapsed += delta
		return
	_tactics.call(&"_tick_nav", delta)
	if Engine.get_process_frames() % 4 == 0:
		_tactics.call(&"step")
	_drive_body(_body, delta)
	_elapsed += delta
	var here := _body.global_position
	var dist := here.distance_to(_player.global_position)
	_min_dist = minf(_min_dist, dist)
	if _engage_s < 0.0 and not Steer.rush_mode(_body, _player):
		_engage_s = _elapsed
	var moved := here - _last_pos
	moved.y = 0.0
	var speed := moved.length() / maxf(delta, 0.0001)
	var yaw := atan2(_body.velocity.x, _body.velocity.z)
	if speed < 0.25:
		_still += delta
		if _still >= STOP_S and not _combat_hold():
			_stops += 1
			_still = 0.0
		if absf(angle_difference(yaw, _last_yaw)) > deg_to_rad(TURN_DEG) and speed < 0.15:
			_turns += 1
	else:
		_still = 0.0
	_last_yaw = yaw
	_last_pos = here
	if _body.get_slide_collision_count() > 0:
		_walls += 1
	_sample_cover(here)
	_sample_attacks(dist)


func _combat_hold() -> bool:
	if _body == null or _player == null:
		return false
	if not Steer.rush_mode(_body, _player):
		return true
	if Steer.is_ranged(_body):
		var dest := Squad.goal(_body, _player.global_position)
		if _body.global_position.distance_to(dest) <= 1.3:
			return true
	if _num(_body, &"wind") > 0.0:
		return true
	if _num(_body, &"line") > 0.0:
		return true
	if _num(_body, &"bounce") > 0.0:
		return true
	if bool(_body.get_meta(&"post_rest", false)):
		return true
	return false


func _num(body: Object, key: StringName) -> float:
	var raw: Variant = body.get(key)
	if raw is float or raw is int:
		return float(raw)
	return 0.0


## Контакт дальше 6 м — шаг к цели с обходом (move_target). Дальние и ближний бой — физика.
func _drive_body(body: CharacterBody3D, delta: float) -> void:
	if body == null or not is_instance_valid(body) or _player == null:
		return
	var dist := body.global_position.distance_to(_player.global_position)
	var contact_far := (
		(not Steer.is_ranged(body))
		and Steer.rush_mode(body, _player)
	)
	if contact_far:
		var dest := Squad.goal(body, _player.global_position)
		var steered := Steer.move_target(body, dest)
		steered.y = body.global_position.y
		var pull := steered - body.global_position
		pull.y = 0.0
		if pull.length() > 0.05:
			var hop := minf(pull.length(), 4.2 * delta)
			body.global_position += pull / pull.length() * hop
		return
	if not body.has_method(&"_physics_process"):
		return
	var left := delta
	var step := 1.0 / 60.0
	while left > 0.0001:
		var dt := minf(step, left)
		body._physics_process(dt)
		left -= dt


func _sample_cover(here: Vector3) -> void:
	if _player != null and here.distance_to(_player.global_position) > Config.ENGAGE_DIST:
		return
	for node: Node in _world.get_tree().get_nodes_in_group(&"covers"):
		if node == null or not (node is Node3D):
			continue
		var at := (node as Node3D).global_position
		var gap := here - at
		gap.y = 0.0
		if gap.length() < 0.32:
			_inside += 1
			return


func _sample_attacks(dist: float) -> void:
	var hp := int(_player.hp)
	if hp < _hp0:
		_attacks += 1
		_hp0 = hp
		if StringName(_jobs[_job_i]["kind"]) == &"swarm" and _bite_s < 0.0:
			_bite_s = _elapsed
		if StringName(_jobs[_job_i]["kind"]) == &"shooter" and _shot_s < 0.0:
			_shot_s = _elapsed
			_shot_dist = dist


func _done_kind() -> bool:
	var kind: StringName = _jobs[_job_i]["kind"]
	if kind == &"swarm":
		return _bite_s >= 0.0
	if kind == &"shooter":
		return _shot_s >= 0.0
	return _attacks > 0 and _elapsed >= 3.0


func _score_job() -> void:
	var job: Dictionary = _jobs[_job_i]
	var kind: StringName = job["kind"]
	var row := (
		"TRANSIT_ROUTE %s form=%s code=%d biome=%d engage=%.2f stops=%d turns=%d "
		+ "walls=%d inside=%d atk=%d bite=%.2f shot=%.2f shot_d=%.1f min_d=%.1f"
	)
	print(
		row
		% [
			String(kind),
			String(job["form"]),
			int(job["code"]),
			int(job["biome"]),
			_engage_s,
			_stops,
			_turns,
			_walls,
			_inside,
			_attacks,
			_bite_s,
			_shot_s,
			_shot_dist,
			_min_dist,
		]
	)
	_rows.append(
		{
			"kind": kind,
			"stops": _stops,
			"turns": _turns,
			"inside": _inside,
			"attacks": _attacks,
			"bite": _bite_s,
			"shot": _shot_s,
			"shot_d": _shot_dist,
			"min_d": _min_dist,
			"engage": _engage_s,
		}
	)
	var before := _bad
	if _stops > 0:
		push_error("%s остановка без боя" % String(kind))
		_bad += 1
	if _turns >= 6:
		push_error("%s крутится на месте" % String(kind))
		_bad += 1
	if _inside > 0:
		push_error("%s тело в укрытии" % String(kind))
		_bad += 1
	if _start_dist - _min_dist < 2.0:
		push_error("%s почти не шёл (%.1f→%.1f)" % [String(kind), _start_dist, _min_dist])
		_bad += 1
	if kind == &"swarm":
		if _engage_s >= 0.0 and _bite_s < 0.0:
			push_error("собака не укусила")
			_bad += 1
		elif _bite_s >= 0.0 and _engage_s >= 0.0 and _bite_s - _engage_s > BITE_S + 1.5:
			push_error("укус позже 2 с после входа в бой")
			_bad += 1
	if kind == &"shooter":
		if _shot_dist > 0.0 and _shot_dist < Config.SHOOTER_POST_MIN - 1.5:
			push_error("стрелок стреляет слишком близко %.1f" % _shot_dist)
			_bad += 1
		if _min_dist + 0.05 < Config.ENGAGE_DIST and _shot_s < 0.0:
			push_error("стрелок добежал до 6 м без выстрела")
			_bad += 1
		if _engage_s >= 0.0 and _shot_s < 0.0:
			push_error("стрелок в комнате со взглядом не выстрелил")
			_bad += 1
	if kind == &"runner" and _engage_s >= 0.0 and _attacks <= 0:
		push_error("боевик в бою не ударил")
		_bad += 1
	if _bad > before:
		_dump_fail()


func _dump_fail() -> void:
	if _fail_dumped:
		return
	_fail_dumped = true
	var job: Dictionary = _jobs[_job_i]
	var ez := -1
	var pz := -1
	var goal_s := "null"
	var melee := false
	var los := false
	var rush := false
	var dist := -1.0
	var rst := ""
	if _body != null and is_instance_valid(_body) and _player != null:
		dist = _body.global_position.distance_to(_player.global_position)
		if _tactics != null:
			ez = int(_tactics.call(&"_zone_at", _body.global_position))
			pz = int(_tactics.call(&"_zone_at", _player.global_position))
			rst = str(_tactics.call(&"room_state", ez))
			var posted: Variant = _tactics.call(&"goal", _body)
			goal_s = str(posted)
			melee = bool(_tactics.call(&"allow_melee", _body))
		los = Steer.sees(_body, _player.global_position)
		rush = Steer.rush_mode(_body, _player)
	print(
		"TRANSIT_ROUTE FAIL form=%s code=%d kind=%s eroom=%d proom=%d rst=%s dist=%.2f los=%s rush=%s melee=%s goal=%s engage=%.2f atk=%d"
		% [
			String(job["form"]),
			int(job["code"]),
			String(job["kind"]),
			ez,
			pz,
			rst,
			dist,
			str(los),
			str(rush),
			str(melee),
			goal_s,
			_engage_s,
			_attacks,
		]
	)


func _boot_arena() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Config.LAYER_WORLD
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	floor_shape.shape = box
	floor_shape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	_world.add_child(floor_body)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	_world.add_child(_tactics)
	_tactics.call(&"bind", { "radius": 16 })
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_world.add_child(_player)
	_player.set_physics_process(false)
	_player.hp = 800
	_player.global_position = Vector3(0.0, 0.9, 0.0)
	_tactics.call(&"set_player", _player)
	for i: int in 8:
		var yaw := TAU * float(i) / 8.0
		var at := Vector3(cos(yaw) * 16.0, 0.7, sin(yaw) * 16.0)
		_spawn(&"runner", at)


func _score_arena() -> int:
	var mid := Vector3.ZERO
	var live := 0
	var pack: Array = _world.get_tree().get_nodes_in_group(&"enemies")
	if pack.is_empty():
		for node: Node in _world.get_children():
			if node is CharacterBody3D and node != _player:
				pack.append(node)
	for body: Variant in pack:
		if body == null or not is_instance_valid(body) or not (body is Node3D):
			continue
		if body == _player:
			continue
		mid += (body as Node3D).global_position
		live += 1
	if live <= 1:
		return 0
	mid /= float(live)
	var rad := 0.0
	for body: Variant in pack:
		if body == null or not is_instance_valid(body) or not (body is Node3D):
			continue
		if body == _player:
			continue
		var off := (body as Node3D).global_position - mid
		off.y = 0.0
		rad = maxf(rad, off.length())
	print("TRANSIT_ROUTE arena cluster_r=%.2f n=%d" % [rad, live])
	if rad < CLUSTER_M:
		push_error("на арене все в одной точке r=%.2f" % rad)
		return 1
	return 0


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


func _clear_world() -> void:
	if _world != null and is_instance_valid(_world):
		_world.free()
	_world = null
	_body = null
	_player = null
	_tactics = null


func _open_in_room(built: Dictionary, room: Dictionary) -> Vector2i:
	var mask: Dictionary = built.get("mask", { })
	var cores: Dictionary = built.get("cores", { })
	var cx := int(room["x"]) + int(room["w"]) / 2
	var cz := int(room["z"]) + int(room["h"]) / 2
	var mid := Vector2i(cx, cz)
	var fallback := Vector2i(999, 999)
	if _cell_open(mask, cores, mid):
		if _cell_pad(mask, cores, mid):
			return mid
		fallback = mid
	for z: int in range(int(room["z"]), int(room["z"]) + int(room["h"])):
		for x: int in range(int(room["x"]), int(room["x"]) + int(room["w"])):
			var cell := Vector2i(x, z)
			if not _cell_open(mask, cores, cell):
				continue
			if _cell_pad(mask, cores, cell):
				return cell
			if fallback.x == 999:
				fallback = cell
	return fallback


func _cell_open(mask: Dictionary, cores: Dictionary, cell: Vector2i) -> bool:
	return mask.has(cell) and not cores.has(cell)


func _cell_pad(mask: Dictionary, cores: Dictionary, cell: Vector2i) -> bool:
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx == 0 and dz == 0:
				continue
			var n := Vector2i(cell.x + dx, cell.y + dz)
			if cores.has(n) or not mask.has(n):
				return false
	return true
