## Roles, tokens, and grid paths. One walk every 0.4 s, at most four paths.
## Bosses stay out. A shot still needs a clear line of sight.
extends Node

const Config := preload("res://scripts/data/config.gd")
const Steer := preload("res://scripts/actors/steer.gd")

var paths_built: int = 0

var _grid: AStarGrid2D
var _shift: int = 0
var _bodies: Array = []
var _boss: Node = null
var _covers: Array = []
var _known: Dictionary = {}
var _rated: Dictionary = {}
var _wish: Dictionary = {}
var _melee: Dictionary = {}
var _shots: Dictionary = {}
var _paths: Dictionary = {}
var _stamps: Dictionary = {}
var _post_dirty: Dictionary = {}
var _favored: Dictionary = {}
var _samples: Array = []
var _player: Node3D
var _danger_override: float = -1.0
var _mode: StringName = &"press"
var _clock: float = 0.0
var _spin: float = 0.0
var _cursor: int = 0


func _ready() -> void:
	add_to_group(&"tactics")
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.connect(&"cover_destroyed", Callable(self, &"_on_cover_destroyed"))


func _process(delta: float) -> void:
	_clock += delta
	if _clock < Config.TACTICS_TICK:
		return
	_clock = 0.0
	step()


func bind(layout: Dictionary) -> void:
	_paths.clear()
	_wish.clear()
	_stamps.clear()
	_covers.clear()
	var radius := int(layout.get("radius", 12))
	var span := int(ceil(Config.ARENA_HALF_EXTENT / Config.GRID_STEP))
	if span < radius:
		span = radius
	_shift = span
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(0, 0, span * 2 + 1, span * 2 + 1)
	_grid.cell_size = Vector2(Config.GRID_STEP, Config.GRID_STEP)
	_grid.offset = Vector2(-float(span) * Config.GRID_STEP, -float(span) * Config.GRID_STEP)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_AT_LEAST_ONE_WALKABLE
	_grid.update()
	var blocked: Dictionary = layout.get("blocked", {})
	for key: Variant in blocked.keys():
		if key is Vector2i:
			var raw: Vector2i = key
			_solid(_stored(raw))
	_grid.update()


func set_player(body: Node3D) -> void:
	_player = body


func set_danger(value: float) -> void:
	_danger_override = value


func register_body(body: Node) -> void:
	if body == null or _bodies.has(body):
		return
	var kind := _kind(body)
	if str(kind).begins_with("boss_") or str(kind).begins_with("mini_"):
		return
	_bodies.append(body)
	_known[body.get_instance_id()] = true


func bind_boss(body: Node) -> void:
	_boss = body


func clear_boss(body: Node) -> void:
	if _boss == body:
		_boss = null


func boss_body() -> Node:
	if _boss != null and not is_instance_valid(_boss):
		_boss = null
	return _boss


func marked(kind: StringName) -> Array:
	var found: Array = []
	for body: Variant in _bodies:
		if body == null or not is_instance_valid(body):
			continue
		var node := body as Node
		if node != null and str(node.get(&"kind")) == str(kind):
			found.append(node)
	return found


func unregister_body(body: Node) -> void:
	if body == null:
		return
	_bodies.erase(body)
	var id := body.get_instance_id()
	_known.erase(id)
	_rated.erase(id)
	_wish.erase(id)
	_melee.erase(id)
	_shots.erase(id)
	_paths.erase(id)
	_stamps.erase(id)
	_post_dirty.erase(id)
	_favored.erase(id)


func register_cover(cover: Node3D) -> void:
	if cover == null or _covers.has(cover):
		return
	_covers.append(cover)
	if _grid == null:
		return
	var cell := _cell(cover.global_position)
	if _inside(cell):
		_grid.set_point_solid(cell, true)
		_grid.update()


func unregister_cover(cover: Node) -> void:
	if cover == null:
		return
	_covers.erase(cover)
	if cover is Node3D:
		cover_gone((cover as Node3D).global_position)


var last_tick_ms: float = 0.0
var last_paths: int = 0


func step() -> void:
	var started := Time.get_ticks_usec()
	var paths_before := paths_built
	_spin += Config.TACTICS_TICK * 0.8
	_observe()
	_prune()
	var player := _player_node()
	if player == null:
		last_paths = 0
		last_tick_ms = float(Time.get_ticks_usec() - started) / 1000.0
		return
	var origin := player.global_position
	var cap := _token_cap(true)
	if _danger() >= Config.RELOAD_LONG_DANGER:
		cap += int(Config.TACTIC_REACT[&"reload"][&"melee_extra"])
	_melee.clear()
	_shots.clear()
	_favored.clear()
	_mark_pairs()
	var melee_list: Array = []
	var shot_list: Array = []
	for body: Variant in _bodies:
		if not _alive(body):
			continue
		var role := _role(body)
		var holding_line := _kind(body) == &"shield" and _nearest_of(body, &"shooter") != null
		if (role == &"pressure" or role == &"tank") and not holding_line:
			melee_list.append(body)
		if role == &"fire" or role == &"grenade":
			shot_list.append(body)
	var melee_order := _by_distance(melee_list, origin, false)
	var shot_order := _by_distance(shot_list, origin, _flag(&"sniper"))
	var given := 0
	for body: Variant in melee_order:
		if given >= cap:
			break
		_melee[body.get_instance_id()] = true
		given += 1
	var shots := 0
	for body: Variant in shot_order:
		if shots >= _token_cap(false):
			break
		if _kind(body) == &"grenadier":
			if not _grenade_sees(body, origin):
				continue
		elif not _sees(body, origin):
			continue
		_shots[body.get_instance_id()] = true
		shots += 1
	var slot := 0
	var total := maxi(_bodies.size(), 1)
	for body: Variant in _bodies:
		if not _alive(body):
			continue
		var id: int = body.get_instance_id()
		_wish[id] = _wish_for(body, origin, slot, total, player)
		_rated[id] = true
		slot += 1
	_apply_pairs(origin)
	_refresh_paths()
	last_paths = paths_built - paths_before
	last_tick_ms = float(Time.get_ticks_usec() - started) / 1000.0


func goal(body: Node) -> Variant:
	var id: int = body.get_instance_id()
	if not _wish.has(id):
		return null
	var wish: Vector3 = _wish[id]
	var spot := (body as Node3D).global_position
	if _grid == null or (_line_open(spot, wish) and Steer.sees(body as Node3D, wish)):
		return wish
	var found: PackedVector2Array = _paths.get(id, PackedVector2Array())
	if found.size() < 2:
		return wish
	return _waypoint(body as Node3D, found)


func allow_melee(body: Node) -> bool:
	var id: int = body.get_instance_id()
	if not _known.has(id) or not _rated.has(id):
		return true
	var role := _role(body)
	if role != &"pressure" and role != &"tank":
		return false
	return _melee.has(id)


func allow_shot(body: Node) -> bool:
	var id: int = body.get_instance_id()
	if not _known.has(id) or not _rated.has(id):
		return true
	var role := _role(body)
	if role != &"fire" and role != &"grenade":
		return false
	if not _shots.has(id):
		return false
	var player := _player_node()
	if player == null:
		return false
	if role == &"grenade":
		return _grenade_sees(body, player.global_position)
	return Steer.sees(body as Node3D, player.global_position)


func strike(body: Node) -> Variant:
	var player := _player_node()
	if player == null:
		return null
	var cover := _nearest_cover(player.global_position)
	if cover == null:
		return null
	var gap := cover.global_position.distance_to(player.global_position)
	if _flag(&"cover") or gap <= 8.0:
		return cover.global_position
	return null


func focus_cover(_body: Node) -> Node:
	var player := _player_node()
	if player == null:
		return null
	return _nearest_cover(player.global_position)


func partner(body: Node) -> Node:
	if _kind(body) != &"medic":
		return null
	var heavy := _nearest_of(body, &"heavy")
	if heavy != null:
		return heavy
	return _nearest_of(body, &"elite")


func note_shot(body: Node) -> void:
	if _role(body) != &"fire":
		return
	_post_dirty[body.get_instance_id()] = true


func note_hit(body: Node) -> void:
	note_shot(body)


func path_of(body: Node) -> PackedVector2Array:
	var found: PackedVector2Array = _paths.get(body.get_instance_id(), PackedVector2Array())
	var raw := PackedVector2Array()
	for point: Vector2 in found:
		raw.append(Vector2(point.x - float(_shift), point.y - float(_shift)))
	return raw


func path_stamp(body: Node) -> int:
	return int(_stamps.get(body.get_instance_id(), 0))


func repath(body: Node) -> void:
	_build_path(body)


func block_at(place: Vector3) -> void:
	if _grid == null:
		return
	var cell := _cell(place)
	if not _inside(cell):
		return
	_grid.set_point_solid(cell, true)
	_grid.update()


func cover_gone(place: Vector3) -> void:
	if _grid == null:
		return
	var cell := _cell(place)
	if not _inside(cell):
		return
	_grid.set_point_solid(cell, false)
	_grid.update()


func _on_cover_destroyed(place: Vector3) -> void:
	cover_gone(place)


func _observe() -> void:
	var player := _player_node()
	if player == null:
		return
	var speed := 0.0
	if player is CharacterBody3D:
		var velocity := (player as CharacterBody3D).velocity
		speed = Vector2(velocity.x, velocity.z).length()
	var hiding := false
	var cover := _nearest_cover(player.global_position)
	if cover != null and cover.global_position.distance_to(player.global_position) <= Config.HIDE_DISTANCE:
		hiding = true
	_samples.append({"t": Time.get_ticks_msec(), "s": speed, "h": hiding})
	var cutoff := Time.get_ticks_msec() - int(Config.TACTIC_WINDOW * 1000.0)
	while _samples.size() > 0 and int(_samples[0]["t"]) < cutoff:
		_samples.pop_front()
	_mode = _mode_from_samples()


func _mode_from_samples() -> StringName:
	if _samples.size() < 8:
		return &"press"
	var hide_n := 0
	var still_n := 0
	var open_n := 0
	for row: Variant in _samples:
		var hiding: bool = row["h"]
		var speed := float(row["s"])
		if hiding:
			hide_n += 1
		elif speed < Config.STILL_SPEED:
			still_n += 1
		elif speed > 1.2:
			open_n += 1
	var count := float(_samples.size())
	if float(hide_n) / count > 0.6:
		return &"hide"
	if float(still_n) / count > 0.6:
		return &"still"
	if float(open_n) / count > 0.6:
		return &"circle"
	return &"press"


func _mark_pairs() -> void:
	for body: Variant in _bodies:
		if not _alive(body) or _kind(body) != &"grenadier":
			continue
		var mate := _nearest_of(body, &"runner")
		if mate == null:
			mate = _nearest_of(body, &"charger")
		if mate != null:
			_favored[mate.get_instance_id()] = true


func _wish_for(body: Node, origin: Vector3, slot: int, total: int, player: Node) -> Vector3:
	var role := _role(body)
	var id: int = body.get_instance_id()
	if role == &"pressure" or role == &"tank":
		var radius := Config.RING_RADIUS
		if _melee.has(id):
			radius = 1.15
		if _mode == &"still":
			radius *= float(Config.TACTIC_REACT[&"still"][&"ring"])
		if _favored.has(id) or (_flag(&"flank") and not _melee.has(id)):
			var side := 1.0 if slot % 2 == 0 else -1.0
			var flank := _spin + side * PI * 0.5 + float(slot) * 0.2
			var reach := 1.2 if _melee.has(id) else 5.2
			return origin + Vector3(cos(flank), 0.0, sin(flank)) * reach
		var angle := _spin + TAU * float(slot) / float(total)
		return origin + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
	if role == &"fire":
		return _fire_post(body, origin, player)
	if role == &"grenade":
		return _grenade_post(origin)
	if role == &"support":
		return _support_post(body, origin)
	if role == &"breaker":
		var cover := _nearest_cover(origin)
		if cover != null:
			return cover.global_position
		return origin
	return origin


func _fire_post(body: Node, origin: Vector3, player: Node) -> Vector3:
	var id: int = body.get_instance_id()
	var dir := (body as Node3D).global_position - origin
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = Vector3.FORWARD
	else:
		dir = dir.normalized()
	var paired := _nearest_of(body, &"shield") != null
	if _post_dirty.has(id) and not paired:
		dir = dir.rotated(Vector3.UP, 1.1)
		_post_dirty.erase(id)
	var lead := _amount(&"lead")
	var flat := Vector3.ZERO
	if lead > 0.0 and player is CharacterBody3D:
		var raw := (player as CharacterBody3D).velocity
		flat = Vector3(raw.x, 0.0, raw.z)
		if flat.length() > Config.STILL_SPEED:
			var side := Vector3(-flat.z, 0.0, flat.x).normalized()
			dir = (flat.normalized() + side * 0.65).normalized()
	if _flag(&"repost"):
		dir = dir.rotated(Vector3.UP, _spin)
	var cover := _nearest_cover(origin + dir * Config.MIN_SHOOTER_RANGE)
	for attempt: int in 6:
		var spin := dir.rotated(Vector3.UP, float(attempt) * 0.7)
		var post := _post_near_cover(origin, spin, cover, attempt == 0)
		if lead > 0.0 and flat.length() > Config.STILL_SPEED:
			post += flat.normalized() * minf(flat.length(), 8.0) * lead
		if Steer.sees_from(body as Node3D, post, origin):
			return post
	return origin + dir * Config.MIN_SHOOTER_RANGE


func _post_near_cover(origin: Vector3, dir: Vector3, cover: Node3D, blend: bool) -> Vector3:
	var post := origin + dir * Config.MIN_SHOOTER_RANGE
	if cover == null or not blend:
		return post
	var mixed := post.lerp(cover.global_position, 0.35)
	mixed.y = 0.0
	var away := mixed - origin
	away.y = 0.0
	if away.length() < Config.MIN_SHOOTER_RANGE:
		if away.length_squared() < 0.01:
			away = dir
		return origin + away.normalized() * Config.MIN_SHOOTER_RANGE
	return origin + away


func _flag(key: StringName) -> bool:
	var value: Variant = _react(key, false)
	return value == true


func _amount(key: StringName) -> float:
	var value: Variant = _react(key, 0.0)
	if value is bool:
		return 1.0 if value else 0.0
	if value == null:
		return 0.0
	return float(value)


func _react(key: StringName, fallback: Variant) -> Variant:
	var row: Dictionary = Config.TACTIC_REACT.get(_mode, {})
	return row.get(key, fallback)


func _grenade_post(origin: Vector3) -> Vector3:
	var cover := _nearest_cover(origin)
	if cover == null:
		return origin + Vector3(4.0, 0.0, 4.0)
	var away := cover.global_position - origin
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.FORWARD
	var side := Vector3(-away.z, 0.0, away.x).normalized()
	return cover.global_position + side * 3.0


func _support_post(body: Node, origin: Vector3) -> Vector3:
	var spot := (body as Node3D).global_position
	if _kind(body) == &"medic":
		if origin.distance_to(spot) < 6.0:
			var cover := _nearest_cover(spot)
			if cover != null:
				return cover.global_position
			var away := spot - origin
			away.y = 0.0
			if away.length_squared() < 0.01:
				away = Vector3.FORWARD
			return spot + away.normalized() * 4.0
		var heavy := _nearest_of(body, &"heavy")
		if heavy == null:
			heavy = _nearest_of(body, &"elite")
		if heavy != null:
			var back := (heavy as Node3D).global_position - origin
			back.y = 0.0
			if back.length_squared() < 0.01:
				back = Vector3.FORWARD
			return (heavy as Node3D).global_position + back.normalized() * 1.4
	var rear := spot - origin
	rear.y = 0.0
	if rear.length_squared() < 0.01:
		rear = Vector3.BACK
	return origin + rear.normalized() * 8.0


func _apply_pairs(origin: Vector3) -> void:
	var used: Dictionary = {}
	for body: Variant in _bodies:
		if not _alive(body) or _kind(body) != &"shield":
			continue
		var shooter: Node = _nearest_free(body, &"shooter", used)
		if shooter == null:
			continue
		used[shooter.get_instance_id()] = true
		var away := (shooter as Node3D).global_position - origin
		away.y = 0.0
		if away.length_squared() < 0.04:
			away = Vector3.FORWARD
		else:
			away = away.normalized()
		var shooter_id: int = shooter.get_instance_id()
		if _post_dirty.has(shooter_id):
			away = away.rotated(Vector3.UP, 1.1)
			_post_dirty.erase(shooter_id)
		var shooter_goal := origin + away * Config.MIN_SHOOTER_RANGE
		var shield_goal := shooter_goal - away * 1.5
		_wish[body.get_instance_id()] = shield_goal
		_wish[shooter.get_instance_id()] = shooter_goal


func _refresh_paths() -> void:
	var pending: Array = []
	for body: Variant in _bodies:
		if not _alive(body):
			continue
		var id: int = body.get_instance_id()
		if not _wish.has(id):
			continue
		var wish: Vector3 = _wish[id]
		if _line_open((body as Node3D).global_position, wish):
			continue
		pending.append(body)
	if pending.is_empty():
		return
	var start := _cursor % pending.size()
	_cursor += 1
	var built := 0
	for index: int in pending.size():
		if built >= Config.PATHS_PER_TICK:
			break
		var body: Node = pending[(start + index) % pending.size()]
		var id: int = body.get_instance_id()
		var age := int(_stamps.get(id, 0))
		if age > 0 and (id + _cursor) % 3 != 0 and _paths.has(id):
			continue
		_build_path(body)
		built += 1


func _build_path(body: Node) -> void:
	paths_built += 1
	var id: int = body.get_instance_id()
	_stamps[id] = int(_stamps.get(id, 0)) + 1
	if _grid == null or not _wish.has(id):
		return
	var wish: Vector3 = _wish[id]
	var start := _nearest_open(_cell((body as Node3D).global_position))
	var finish := _nearest_open(_cell(wish))
	if not _inside(start) or not _inside(finish):
		return
	if _grid.is_point_solid(start) or _grid.is_point_solid(finish):
		return
	_paths[id] = _grid.get_id_path(start, finish)


func _nearest_open(cell: Vector2i) -> Vector2i:
	if _inside(cell) and not _grid.is_point_solid(cell):
		return cell
	var best := cell
	var best_score := 99
	for dz: int in range(-4, 5):
		for dx: int in range(-4, 5):
			var next := Vector2i(cell.x + dx, cell.y + dz)
			if not _inside(next) or _grid.is_point_solid(next):
				continue
			var score := absi(dx) + absi(dz)
			if score < best_score:
				best_score = score
				best = next
	return best


func _waypoint(body: Node3D, path: PackedVector2Array) -> Vector3:
	var here := _cell(body.global_position)
	var index := 0
	for i: int in path.size():
		if Vector2i(path[i]) == here:
			index = i
	var next := mini(index + 1, path.size() - 1)
	var point := _world(Vector2i(path[next]))
	if body.global_position.distance_to(point) < 0.45 and next + 1 < path.size():
		point = _world(Vector2i(path[next + 1]))
	return point


func _line_open(from: Vector3, to: Vector3) -> bool:
	if _grid == null:
		return true
	var cells := _segment(_cell(from), _cell(to))
	for cell: Vector2i in cells:
		if not _inside(cell):
			return false
		if cell == cells[0] or cell == cells[cells.size() - 1]:
			continue
		if _grid.is_point_solid(cell):
			return false
	return true


func _segment(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var x := a.x
	var z := a.y
	var dx := absi(b.x - a.x)
	var dz := absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sz := 1 if a.y < b.y else -1
	var err := dx - dz
	for _step: int in dx + dz + 1:
		cells.append(Vector2i(x, z))
		if x == b.x and z == b.y:
			break
		var doubled := err * 2
		if doubled > -dz:
			err -= dz
			x += sx
		if doubled < dx:
			err += dx
			z += sz
	return cells


func _by_distance(list: Array, origin: Vector3, snipers_first: bool) -> Array:
	var ranked: Array = []
	for body: Variant in list:
		var spot := (body as Node3D).global_position
		var score := origin.distance_squared_to(spot)
		if snipers_first and _kind(body) == &"sniper":
			score -= 100000.0
		if _favored.has(body.get_instance_id()):
			score -= 50000.0
		ranked.append({"d": score, "n": body})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
	var ordered: Array = []
	for row: Variant in ranked:
		ordered.append(row["n"])
	return ordered


func _nearest_of(from: Node, kind: StringName) -> Node:
	return _nearest_free(from, kind, {})


func _nearest_free(from: Node, kind: StringName, used: Dictionary) -> Node:
	var best: Node = null
	var best_d := 999999.0
	var origin := (from as Node3D).global_position
	for body: Variant in _bodies:
		if body == from or not _alive(body):
			continue
		if used.has(body.get_instance_id()):
			continue
		if _kind(body) != kind:
			continue
		var dist := origin.distance_squared_to((body as Node3D).global_position)
		if dist < best_d:
			best_d = dist
			best = body
	return best


func _nearest_cover(origin: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := 999999.0
	for cover: Variant in _covers:
		if not is_instance_valid(cover):
			continue
		var node := cover as Node3D
		if node == null:
			continue
		var hp = node.get("hp")
		if hp != null and int(hp) <= 0:
			continue
		var dist := origin.distance_squared_to(node.global_position)
		if dist < best_d:
			best_d = dist
			best = node
	return best


func _sees(body: Node, origin: Vector3) -> bool:
	return Steer.sees(body as Node3D, origin)


func _grenade_sees(body: Node, origin: Vector3) -> bool:
	var cover := _nearest_cover(origin)
	if cover != null and Steer.sees(body as Node3D, cover.global_position):
		return true
	return _sees(body, origin)


func _token_cap(melee: bool) -> int:
	var row: Array = Config.MELEE_TOKENS if melee else Config.SHOT_TOKENS
	var floor := 0
	var tree := get_tree()
	if tree != null:
		var flow := tree.get_first_node_in_group(&"flow")
		if flow != null:
			var raw: Variant = flow.get(&"floor_index")
			if raw == null and flow.has_meta(&"floor_index"):
				raw = flow.get_meta(&"floor_index")
			if raw is int or raw is float:
				floor = clampi(int(raw), 0, row.size() - 1)
	return int(row[floor])


func _danger() -> float:
	if _danger_override >= 0.0:
		return _danger_override
	var tree := get_tree()
	if tree == null:
		return 0.0
	var weapon := tree.get_first_node_in_group(&"weapon")
	if weapon == null:
		return 0.0
	var value: Variant = weapon.get(&"reload_danger")
	if value == null and weapon.has_meta(&"reload_danger"):
		value = weapon.get_meta(&"reload_danger")
	if value == null:
		return 0.0
	return float(value)


func _player_node() -> Node3D:
	if _player != null and is_instance_valid(_player):
		return _player
	var tree := get_tree()
	if tree == null:
		return null
	_player = tree.get_first_node_in_group(&"player") as Node3D
	return _player


func _prune() -> void:
	var kept: Array = []
	for body: Variant in _bodies:
		if is_instance_valid(body) and _alive(body):
			kept.append(body)
		elif is_instance_valid(body):
			unregister_body(body)
	_bodies = kept
	var covers: Array = []
	for cover: Variant in _covers:
		if is_instance_valid(cover):
			covers.append(cover)
	_covers = covers


func _alive(body: Node) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	var value = body.get("hp")
	if value == null:
		value = body.get_meta(&"hp", 1)
	return int(value) > 0


func _kind(body: Node) -> StringName:
	var value = body.get("kind")
	if value != null:
		return StringName(value)
	return StringName(body.get_meta(&"kind", &"runner"))


func _role(body: Node) -> StringName:
	return StringName(Config.TACTIC_ROLES.get(_kind(body), &"pressure"))


func _solid(cell: Vector2i) -> void:
	if _grid != null and _inside(cell):
		_grid.set_point_solid(cell, true)


func _inside(cell: Vector2i) -> bool:
	return _grid != null and _grid.region.has_point(cell)


func _cell(world: Vector3) -> Vector2i:
	return _stored(Vector2i(int(round(world.x / Config.GRID_STEP)), int(round(world.z / Config.GRID_STEP))))


func _stored(raw: Vector2i) -> Vector2i:
	return Vector2i(raw.x + _shift, raw.y + _shift)


func _world(cell: Vector2i) -> Vector3:
	return Vector3(float(cell.x - _shift) * Config.GRID_STEP, 0.0, float(cell.y - _shift) * Config.GRID_STEP)
