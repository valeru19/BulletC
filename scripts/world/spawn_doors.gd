## Выбор двери противника для группы: другая комната, дистанция, свободный проём.
## Не узел: wave_manager (выпуск групп) зовёт try_spawn. Верёвка и выход из-за укрытия — spawn_entry.gd.
## Док: docs/ENEMIES.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает room_portals.gd.
const RoomPortals := preload("res://scripts/world/room/room_portals.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Сколько уже ждали свободную дверь, если все проёмы заняты или слишком близко.
var wait_acc: float = 0.0
## Остаток предупреждения перед появлением тела.
var warn_left: float = 0.0
## Зона последней выбранной двери, чтобы следующая была из другой комнаты.
var last_zone: int = -999
## Идентификаторы уже использованных дверей этой пачки.
var last_ids: Array[int] = []
## Дверь, на которой сейчас идёт предупреждение.
var _warn_door: Node3D = null
## Дверь, выбранная после предупреждения, пока проём не освободится.
var _hold: Node3D = null


## Сброс на новую пачку.
func reset_wave() -> void:
	wait_acc = 0.0
	warn_left = 0.0
	last_zone = -999
	last_ids.clear()
	_warn_door = null
	_hold = null


## Ждёт предупреждение или свободный проём. ok — можно ставить тело.
func try_spawn(delta: float, tree: SceneTree, player: Node3D, camera: Camera3D) -> Dictionary:
	if warn_left > 0.0:
		warn_left = maxf(0.0, warn_left - delta)
		if _warn_door != null and is_instance_valid(_warn_door) and _warn_door.has_method(&"tick_warn"):
			_warn_door.call(&"tick_warn", delta)
		if warn_left > 0.0:
			return { "ok": false, "wait": true }
		_hold = _warn_door
		_warn_door = null
	if _hold != null and is_instance_valid(_hold):
		if _mouth_busy(_hold, tree, player):
			return { "ok": false, "wait": true }
		return _take(_hold, player, camera)
	var doors := _enemy_doors(tree)
	if doors.is_empty():
		return { "ok": true, "pos": null, "no_doors": true }
	var far := _farthest(doors, player)
	var open: Array[Node3D] = []
	for door: Node3D in doors:
		if _usable(door, player, tree):
			open.append(door)
	if open.is_empty():
		wait_acc += delta
		if wait_acc < Config.SPAWN_DOOR_WAIT or far == null:
			return { "ok": false, "wait": true, "fallback": wait_acc >= Config.SPAWN_DOOR_WAIT }
		wait_acc = 0.0
		if _mouth_busy(far, tree, player):
			return { "ok": false, "wait": true, "fallback": true }
		return _arm(far, player, camera, true)
	wait_acc = 0.0
	var pick := _pair_pick(open)
	if pick == null:
		pick = open[0]
	return _arm(pick, player, camera, false)


## Одна дверь по тем же правилам (радист).
static func pick_one(tree: SceneTree, player: Node3D, from: Vector3) -> Vector3:
	var picker := new()
	var doors: Array[Node3D] = picker._enemy_doors(tree)
	var open: Array[Node3D] = []
	for door: Node3D in doors:
		if picker._usable(door, player, tree):
			open.append(door)
	var chosen: Node3D = null
	if not open.is_empty():
		chosen = picker._pair_pick(open)
		if chosen == null:
			chosen = open[0]
	elif not doors.is_empty():
		chosen = picker._farthest(doors, player)
	if chosen == null:
		var points: Array = []
		if SceneContext.current != null and SceneContext.current.room_run != null:
			points = SceneContext.current.room_run.spawn_points()
		else:
			var scene := tree.current_scene
			if scene != null and scene.has_method(&"_spawn_points"):
				points = scene.call(&"_spawn_points")
		var best := from
		var score := 1.0e12
		for raw: Variant in points:
			if not (raw is Vector3):
				continue
			var pos: Vector3 = raw
			if player != null:
				var d := player.global_position.distance_to(pos)
				if d <= Config.SPAWN_DOOR_MIN_M:
					continue
			var dist := from.distance_to(pos)
			if dist < score:
				score = dist
				best = pos
		if score >= 1.0e12 and not points.is_empty() and points[0] is Vector3:
			best = points[0]
		return best
	return picker._inside(chosen)


## Выбор двери на бумажных строках проверки: дистанция, занятость, другая комната.
static func paper_pick(rows: Array, player: Vector3, look: Vector3, wait: float) -> Dictionary:
	var open: Array = []
	var far: Dictionary = { }
	var far_d := -1.0
	for row: Dictionary in rows:
		var pos: Vector3 = row.get("pos", Vector3.ZERO)
		var d := player.distance_to(pos)
		if d > far_d:
			far_d = d
			far = row
		if d <= Config.SPAWN_DOOR_MIN_M:
			continue
		if bool(row.get("occupied", false)) or bool(row.get("player_in", false)):
			continue
		open.append(row)
	if open.is_empty():
		if wait + 0.001 < Config.SPAWN_DOOR_WAIT:
			return { "ok": false, "wait": true }
		return { "ok": true, "id": far.get("id", -1), "fallback": true, "warn": _paper_warn(far, player, look) }
	var zones: Dictionary = { }
	for row: Dictionary in open:
		zones[int(row.get("zone", 0))] = true
	var first: Dictionary = open[0]
	var second: Dictionary = { }
	for row: Dictionary in open:
		if int(row.get("zone", 0)) != int(first.get("zone", 0)):
			second = row
			break
	var pick: Dictionary = first if second.is_empty() else second
	return {
		"ok": true,
		"id": pick.get("id", -1),
		"zones": zones.size(),
		"warn": _paper_warn(pick, player, look),
		"fallback": false,
	}


## На бумаге предупреждение нужно, если дверь за спиной игрока или вне кадра.
static func _paper_warn(row: Dictionary, player: Vector3, look: Vector3) -> bool:
	if row.is_empty():
		return false
	var pos: Vector3 = row.get("pos", Vector3.ZERO)
	var to := pos - player
	to.y = 0.0
	if to.length_squared() < 0.0001:
		return true
	look.y = 0.0
	if look.length_squared() < 0.0001:
		look = Vector3.FORWARD
	else:
		look = look.normalized()
	return look.dot(to.normalized()) < 0.0 or bool(row.get("offscreen", false))


## Либо запускает предупреждение на двери, либо сразу отдаёт точку появления.
func _arm(door: Node3D, player: Node3D, camera: Camera3D, fallback: bool) -> Dictionary:
	if _needs_warn(door, player, camera):
		warn_left = Config.SPAWN_WARN_TIME
		_warn_door = door
		if door.has_method(&"begin_warn"):
			door.call(&"begin_warn", Config.SPAWN_WARN_TIME)
		_ping(door, player)
		return { "ok": false, "wait": true, "warn": true, "fallback": fallback }
	return _take(door, player, camera)


## Фиксирует выбранную дверь и возвращает точку внутри проёма.
func _take(door: Node3D, _player: Node3D, _camera: Camera3D) -> Dictionary:
	_hold = null
	last_zone = int(door.get(&"zone"))
	last_ids.append(int(door.get_instance_id()))
	return { "ok": true, "pos": _inside(door), "door": door, "zone": last_zone }


## Берёт дверь из другой зоны, чем прошлая. Если такой нет — первую из списка.
func _pair_pick(open: Array[Node3D]) -> Node3D:
	if open.is_empty():
		return null
	if last_zone == -999:
		return open[0]
	for door: Node3D in open:
		if int(door.get(&"zone")) != last_zone:
			return door
	return open[0]


## Дверь годится: достаточно далеко от игрока и проём свободен.
func _usable(door: Node3D, player: Node3D, tree: SceneTree) -> bool:
	if player == null:
		return not _mouth_busy(door, tree, player)
	var d := _planar(door.global_position, player.global_position)
	if d <= Config.SPAWN_DOOR_MIN_M:
		return false
	return not _mouth_busy(door, tree, player)


## Проём занят, если рядом игрок или живой враг.
func _mouth_busy(door: Node3D, tree: SceneTree, player: Node3D) -> bool:
	if player != null:
		if _planar(door.global_position, player.global_position) <= Config.SPAWN_MOUTH_PLAYER:
			return true
	if tree == null:
		return false
	for node: Node in tree.get_nodes_in_group(&"enemies"):
		if node == null or not is_instance_valid(node) or not (node is Node3D):
			continue
		if int(node.get(&"hp")) <= 0:
			continue
		if _planar(door.global_position, (node as Node3D).global_position) <= Config.SPAWN_MOUTH_BODY:
			return true
	return false


## Предупреждение нужно, если дверь за спиной игрока или вне кадра камеры.
func _needs_warn(door: Node3D, player: Node3D, camera: Camera3D) -> bool:
	if player == null:
		return false
	var to := door.global_position - player.global_position
	to.y = 0.0
	if to.length_squared() < 0.0001:
		return true
	var look := -player.global_transform.basis.z
	look.y = 0.0
	if look.length_squared() < 0.0001:
		look = Vector3.FORWARD
	else:
		look = look.normalized()
	if look.dot(to.normalized()) < 0.0:
		return true
	if camera != null and is_instance_valid(camera):
		return not camera.is_position_in_frustum(door.global_position + Vector3(0.0, 1.6, 0.0))
	return false


## Все двери группы enemy_doors на сцене.
func _enemy_doors(tree: SceneTree) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if tree == null:
		return out
	for node: Node in tree.get_nodes_in_group(&"enemy_doors"):
		if node is Node3D:
			out.append(node as Node3D)
	return out


## Дверь, самая дальняя от игрока по полу.
func _farthest(doors: Array[Node3D], player: Node3D) -> Node3D:
	var best: Node3D = null
	var score := -1.0
	for door: Node3D in doors:
		var d := 0.0 if player == null else _planar(door.global_position, player.global_position)
		if d > score:
			score = d
			best = door
	return best


## Точка появления чуть внутри помещения от двери, по стороне стены.
func _inside(door: Node3D) -> Vector3:
	var at := door.global_position
	var wall := StringName(String(door.get(&"wall")))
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


## Расстояние по полу, без высоты.
func _planar(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Звук предупреждения: сначала у двери, иначе общий ping сцены.
func _ping(door: Node3D, player: Node3D) -> void:
	if door != null and door.has_method(&"warn_sound"):
		door.call(&"warn_sound")
		return
	if player == null or player.get_tree() == null:
		return
	var sound := player.get_tree().get_first_node_in_group(&"sound")
	if sound != null and sound.has_method(&"ping"):
		sound.call(&"ping")
