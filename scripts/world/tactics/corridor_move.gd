## Режим «Коридор»: ось, полосы, колонна, пропуск. Тело зовёт `tick`, своего `_process` нет.
## Соседи — `Squad.living`, не группа сцены. Контекст — SceneContext через Steer.
## Док: docs/ENEMIES.md
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
const CorridorMap := preload("res://scripts/world/tactics/corridor_map.gd")

var _map: CorridorMap
var _admit: Dictionary = {}


func setup(map: CorridorMap) -> void:
	_map = map
	_admit.clear()


func tick(body: CharacterBody3D, player: Node3D, _delta: float) -> bool:
	if body == null or not is_instance_valid(body) or _map == null or _map.empty():
		_clear(body)
		return false
	_sync(body, player)
	if not bool(body.get_meta(&"corridor_on", false)):
		return false
	if _may_fight(body, player):
		return false
	_steer(body)
	Steer.finish_move(body, true, false, 99.0, false)
	Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
	return true


func may_melee(body: CharacterBody3D, player: Node3D) -> bool:
	if not bool(body.get_meta(&"corridor_on", false)) or player == null:
		return false
	if not _player_in_hall(body, player):
		return false
	if not _player_ahead(body, player):
		return false
	var reach := float(body.get(&"melee_range")) if "melee_range" in body else 1.2
	return body.global_position.distance_to(player.global_position) <= reach * 1.35


func may_shoot(body: CharacterBody3D, player: Node3D) -> bool:
	if not bool(body.get_meta(&"corridor_on", false)) or player == null:
		return false
	if not _player_in_hall(body, player):
		return false
	var hi := int(body.get_meta(&"corridor_hi", -1))
	var hall: Dictionary = _map.hall(hi)
	if hall.is_empty():
		return false
	var axis: Vector3 = _map.axis_dir(hall)
	var to := player.global_position - body.global_position
	to.y = 0.0
	var lat := absf(to.dot(_map.right_of(hall)))
	return lat <= 1.15 and absf(to.normalized().dot(axis)) > 0.55


func _may_fight(body: CharacterBody3D, player: Node3D) -> bool:
	if Steer.is_ranged(body):
		return may_shoot(body, player)
	return may_melee(body, player)


func _sync(body: CharacterBody3D, player: Node3D) -> void:
	var here := body.global_position
	var hi: int = _map.hall_at(here)
	var near: Vector2i = _map.near_entry(here)
	if bool(body.get_meta(&"corridor_on", false)):
		var cur := int(body.get_meta(&"corridor_hi", -1))
		var hall: Dictionary = _map.hall(cur)
		if hall.is_empty():
			_clear(body)
			return
		var s: float = _map.progress(hall, here)
		var length := float(hall.get("length", 0.0))
		var dir := int(body.get_meta(&"corridor_dir", 1))
		var past := (dir >= 0 and s >= length + Config.CORRIDOR_ENTRY_M * 0.85) or (
			dir < 0 and s <= -Config.CORRIDOR_ENTRY_M * 0.85
		)
		if past:
			_clear(body)
		return
	if hi >= 0:
		_enter(body, player, hi, true)
		return
	if near.x < 0:
		return
	var hall2: Dictionary = _map.hall(near.x)
	var exit_end := _exit_end(hall2, player, body)
	if near.y == exit_end:
		return
	_enter(body, player, near.x, false)


func _enter(body: CharacterBody3D, player: Node3D, hi: int, inside: bool) -> void:
	var hall: Dictionary = _map.hall(hi)
	if hall.is_empty():
		return
	var exit_end := _exit_end(hall, player, body)
	var dir := 1 if exit_end > 0 else -1
	var lane := _prefer_lane(hall, dir)
	body.set_meta(&"corridor_hi", hi)
	body.set_meta(&"corridor_dir", dir)
	body.set_meta(&"corridor_lane", lane)
	body.set_meta(&"corridor_axis", _map.axis_dir(hall))
	body.set_meta(&"corridor_wait", not inside)
	body.set_meta(&"corridor_on", true)


func _clear(body: CharacterBody3D) -> void:
	if body == null:
		return
	if body.has_meta(&"corridor_on"):
		body.remove_meta(&"corridor_on")
	if body.has_meta(&"corridor_wait"):
		body.remove_meta(&"corridor_wait")


func _exit_end(hall: Dictionary, player: Node3D, body: Node3D) -> int:
	var a: Vector3 = hall.get("entry_a", Vector3.ZERO)
	var b: Vector3 = hall.get("entry_b", Vector3.ZERO)
	if body != null and body.has_meta(&"corridor_goal"):
		var g: Vector3 = body.get_meta(&"corridor_goal") as Vector3
		return 0 if g.distance_to(a) <= g.distance_to(b) else 1
	if player == null:
		return 1
	var nav: Object = _nav()
	if nav != null and nav.has_method(&"dist_at"):
		var da: float = 0.0
		var db: float = 0.0
		da = float(nav.call(&"dist_at", a, false, false))
		db = float(nav.call(&"dist_at", b, false, false))
		if da < 900.0 and db < 900.0:
			return 0 if da <= db else 1
	var p := player.global_position
	return 0 if p.distance_to(a) <= p.distance_to(b) else 1


func _snap_lane(body: CharacterBody3D, hall: Dictionary, s: float, axis: Vector3) -> void:
	var here := body.global_position
	var mid: Vector3 = _map.point_at(hall, s)
	var lat: Vector3 = here - mid
	lat.y = 0.0
	lat -= axis * lat.dot(axis)
	var rad := Config.body_radius(StringName(str(body.get(&"kind"))))
	var maxlat := float(hall.get("clear_m", Config.CORRIDOR_CLEAR_M)) * 0.5 - rad - 0.12
	if maxlat < 0.2:
		maxlat = 0.2
	if lat.length() <= maxlat:
		return
	var hold := mid + lat.normalized() * maxlat
	body.global_position = Vector3(hold.x, here.y, hold.z)


func _prefer_lane(hall: Dictionary, dir: int) -> int:
	if int(hall.get("lanes", 1)) < 2:
		return 0
	return -dir


func _steer(body: CharacterBody3D) -> void:
	var hi := int(body.get_meta(&"corridor_hi", -1))
	var hall: Dictionary = _map.hall(hi)
	if hall.is_empty():
		_clear(body)
		return
	var dir := int(body.get_meta(&"corridor_dir", 1))
	var lane := int(body.get_meta(&"corridor_lane", 0))
	var here := body.global_position
	var s: float = _map.progress(hall, here)
	var length := float(hall.get("length", 0.0))
	var wait := bool(body.get_meta(&"corridor_wait", false))
	if _wide(body) and not _hall_clear_dir(body, hall, dir):
		_hold_entry(body, hall, dir, 0)
		body.set_meta(&"steer_src", &"admit")
		return
	if wait:
		if not _admit_ok(body, hall, lane, dir):
			_hold_entry(body, hall, dir, _wait_rank(body, hall, dir))
			body.set_meta(&"steer_src", &"admit")
			return
		body.set_meta(&"corridor_wait", false)
		_mark_admit(hall, lane, dir)
	if int(hall.get("lanes", 1)) < 2 and _oncoming(body, hall, dir):
		_hold_entry(body, hall, dir, 0)
		body.set_meta(&"steer_src", &"admit")
		return
	lane = _overtake(body, hall, s, lane, dir)
	body.set_meta(&"corridor_lane", lane)
	var axis: Vector3 = _map.axis_dir(hall) * float(dir)
	if axis.length_squared() < 0.0001:
		axis = Vector3.RIGHT * float(dir)
	axis = axis.normalized()
	var want_lane: Vector3 = _map.lane_point(hall, s, lane)
	var lat: Vector3 = want_lane - here
	lat.y = 0.0
	lat -= axis * lat.dot(axis)
	var pace := Steer.pace(body.get_tree(), float(body.get(&"speed")), body)
	pace = _column(body, hall, s, lane, dir, pace)
	var v: Vector3 = axis * pace + lat * 1.8
	v.y = 0.0
	body.velocity = v
	_snap_lane(body, hall, s, axis)
	if body.has_method(&"face"):
		body.call(&"face", axis)
	body.set_meta(&"corridor_axis", axis)
	body.set_meta(&"steer_src", &"corridor")


func _hold_entry(body: CharacterBody3D, hall: Dictionary, dir: int, rank: int) -> void:
	var end := 0 if dir > 0 else 1
	var pt: Vector3 = _map.entry(hall, end)
	var axis: Vector3 = _map.axis_dir(hall)
	var into := -axis if dir > 0 else axis
	if rank >= Config.CORRIDOR_WAIT_CAP:
		pt += into * Config.CORRIDOR_WAIT_BACK_M
	pt.y = body.global_position.y
	var pull := pt - body.global_position
	pull.y = 0.0
	if pull.length() > 0.18:
		var pace := Steer.pace(body.get_tree(), float(body.get(&"speed")), body) * 0.55
		body.velocity = pull.normalized() * pace
	else:
		body.velocity = Vector3.ZERO
	if body.has_method(&"face"):
		body.call(&"face", axis * float(dir))
	body.set_meta(&"corridor_wait", true)


func _admit_ok(body: CharacterBody3D, hall: Dictionary, lane: int, dir: int) -> bool:
	if _wide(body):
		return _hall_clear_dir(body, hall, dir)
	var key := _admit_key(hall, lane, dir)
	var last := int(_admit.get(key, -100000))
	return float(_now_ms() - last) >= Config.CORRIDOR_ADMIT * 1000.0


func _mark_admit(hall: Dictionary, lane: int, dir: int) -> void:
	_admit[_admit_key(hall, lane, dir)] = _now_ms()


func _now_ms() -> int:
	if Steer.now_msec >= 0:
		return Steer.now_msec
	return int(float(Time.get_ticks_msec()) * maxf(Engine.time_scale, 1.0))


func _admit_key(hall: Dictionary, lane: int, dir: int) -> int:
	return int(hall.get("id", 0)) * 20 + (lane + 2) * 3 + (1 if dir >= 0 else 0)


func _wait_rank(body: CharacterBody3D, hall: Dictionary, dir: int) -> int:
	var hi := int(hall.get("id", -1))
	var n := 0
	for other: Variant in Squad.living(body):
		if other == body or other == null or not is_instance_valid(other):
			continue
		if not (other is Node3D):
			continue
		var mate := other as Node3D
		if not bool(mate.get_meta(&"corridor_on", false)):
			continue
		if int(mate.get_meta(&"corridor_hi", -2)) != hi:
			continue
		if int(mate.get_meta(&"corridor_dir", 0)) != dir:
			continue
		if bool(mate.get_meta(&"corridor_wait", false)):
			n += 1
	return n


func _column(
	body: CharacterBody3D, hall: Dictionary, s: float, lane: int, dir: int, pace: float
) -> float:
	var kind := StringName(str(body.get(&"kind")))
	var gap := Config.CORRIDOR_FOLLOW_DOG if kind == &"swarm" else Config.CORRIDOR_FOLLOW
	var hi := int(hall.get("id", -1))
	var front: Node3D = null
	var front_s := 1.0e9
	for other: Variant in Squad.living(body):
		if other == body or other == null or not is_instance_valid(other):
			continue
		if not (other is CharacterBody3D):
			continue
		var mate := other as CharacterBody3D
		if not bool(mate.get_meta(&"corridor_on", false)):
			continue
		if int(mate.get_meta(&"corridor_hi", -2)) != hi:
			continue
		if int(mate.get_meta(&"corridor_dir", 0)) != dir:
			continue
		if int(mate.get_meta(&"corridor_lane", 99)) != lane and not _wide(mate):
			continue
		var ms: float = _map.progress(hall, mate.global_position)
		var ahead := (ms - s) * float(dir)
		if ahead < 0.12 or ahead >= front_s:
			continue
		front_s = ahead
		front = mate
	if front == null or front_s >= gap:
		return pace
	var his := Vector3(front.velocity.x, 0.0, front.velocity.z).length()
	if his < 0.05:
		return 0.0
	return minf(pace, his)


func _overtake(body: CharacterBody3D, hall: Dictionary, s: float, lane: int, dir: int) -> int:
	if int(hall.get("lanes", 1)) < 2 or _wide(body):
		return lane
	var other := -lane if lane != 0 else dir
	if not _lane_free(body, hall, s, other, dir, Config.CORRIDOR_OVERTAKE_M):
		return lane
	var kind := StringName(str(body.get(&"kind")))
	var gap := Config.CORRIDOR_FOLLOW_DOG if kind == &"swarm" else Config.CORRIDOR_FOLLOW
	var hi := int(hall.get("id", -1))
	for peer: Variant in Squad.living(body):
		if peer == body or peer == null or not is_instance_valid(peer):
			continue
		if not (peer is CharacterBody3D):
			continue
		var mate := peer as CharacterBody3D
		if int(mate.get_meta(&"corridor_hi", -2)) != hi:
			continue
		if int(mate.get_meta(&"corridor_dir", 0)) != dir:
			continue
		if int(mate.get_meta(&"corridor_lane", 99)) != lane:
			continue
		var ms: float = _map.progress(hall, mate.global_position)
		var ahead := (ms - s) * float(dir)
		if ahead < 0.2 or ahead > gap + 0.8:
			continue
		var his := Vector3(mate.velocity.x, 0.0, mate.velocity.z).length()
		var mine := float(body.get(&"speed"))
		if his + 0.25 < mine:
			return other
	return lane


func _lane_free(
	body: CharacterBody3D, hall: Dictionary, s: float, lane: int, dir: int, span: float
) -> bool:
	var hi := int(hall.get("id", -1))
	for other: Variant in Squad.living(body):
		if other == body or other == null or not is_instance_valid(other):
			continue
		if not (other is Node3D):
			continue
		var mate := other as Node3D
		if int(mate.get_meta(&"corridor_hi", -2)) != hi:
			continue
		var ml := int(mate.get_meta(&"corridor_lane", 0))
		if ml != lane and not _wide(mate):
			continue
		var ms: float = _map.progress(hall, mate.global_position)
		var ahead := (ms - s) * float(dir)
		if ahead >= -0.4 and ahead <= span:
			return false
	return true


func _oncoming(body: CharacterBody3D, hall: Dictionary, dir: int) -> bool:
	var hi := int(hall.get("id", -1))
	var my_left: float = _remain(hall, _map.progress(hall, body.global_position), dir)
	for other: Variant in Squad.living(body):
		if other == body or other == null or not is_instance_valid(other):
			continue
		if not (other is Node3D):
			continue
		var mate := other as Node3D
		if int(mate.get_meta(&"corridor_hi", -2)) != hi:
			continue
		if int(mate.get_meta(&"corridor_dir", 0)) == dir:
			continue
		if bool(mate.get_meta(&"corridor_wait", false)):
			continue
		var his: float = _remain(hall, _map.progress(hall, mate.global_position), -dir)
		if my_left >= his:
			return true
	return false


func _remain(hall: Dictionary, s: float, dir: int) -> float:
	var length := float(hall.get("length", 0.0))
	if dir >= 0:
		return length - s
	return s


func _hall_clear_dir(body: CharacterBody3D, hall: Dictionary, dir: int) -> bool:
	var hi := int(hall.get("id", -1))
	for other: Variant in Squad.living(body):
		if other == body or other == null or not is_instance_valid(other):
			continue
		if not (other is Node3D):
			continue
		var mate := other as Node3D
		if not bool(mate.get_meta(&"corridor_on", false)):
			continue
		if int(mate.get_meta(&"corridor_hi", -2)) != hi:
			continue
		if bool(mate.get_meta(&"corridor_wait", false)):
			continue
		if int(mate.get_meta(&"corridor_dir", 0)) == dir:
			return false
		return false
	return true


func _player_in_hall(body: CharacterBody3D, player: Node3D) -> bool:
	var hi := int(body.get_meta(&"corridor_hi", -1))
	return _map.hall_at(player.global_position) == hi


func _player_ahead(body: CharacterBody3D, player: Node3D) -> bool:
	var hi := int(body.get_meta(&"corridor_hi", -1))
	var hall: Dictionary = _map.hall(hi)
	var dir := int(body.get_meta(&"corridor_dir", 1))
	var ds: float = _map.progress(hall, player.global_position) - _map.progress(
		hall, body.global_position
	)
	return ds * float(dir) > 0.15


func _wide(body: Object) -> bool:
	return Config.nav_wide(StringName(str(body.get(&"kind"))))


func _nav() -> Object:
	if SceneContext.current != null and SceneContext.current.tactics != null:
		var t: Node = SceneContext.current.tactics
		if t.has_method(&"nav_field"):
			var field: Variant = t.call(&"nav_field")
			if field is Object:
				return field as Object
	return null
