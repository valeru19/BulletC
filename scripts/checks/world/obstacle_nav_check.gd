## Дальние обходят стену. 12 архетипов, все формы, 10 кодов: застрявших >1,5 с нет.
## Ожидание поста, жетона, замаха и перезарядки не считаются. Проверка, в игру не входит.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
const RoomShape := preload("res://scripts/world/room/room_shape.gd")

const SEEDS := 10
const FRAMES := 150
const STUCK_S := 1.5

var _phase := 0
var _bad := 0
var _tactics: Node
var _player: Node3D
var _bodies: Array[Node3D] = []
var _frames := 0


func _process(_delta: float) -> bool:
	if _phase == 0:
		_boot_wall()
		_phase = 1
		return false
	if _phase == 1:
		_tick_wall()
		_frames += 1
		if _frames < 80:
			return false
		_score_wall()
		_phase = 2
		return false
	if _phase == 2:
		_bad += _rooms()
		print("OBSTACLE_NAV stuck=rooms bad=%d far=%s" % [_bad, str(Config.NAV_FAR)])
		print("OBSTACLE_NAV bad=%d" % _bad)
		if _bad != 0:
			quit(1)
		else:
			print("OBSTACLE_NAV_EXIT 0")
			quit(0)
		return true
	return true


func _tick_wall() -> void:
	_tactics.call(&"step")
	for body: Node3D in _bodies:
		_tactics.call(&"repath", body)
		var posted: Variant = _tactics.call(&"goal", body)
		if not (posted is Vector3):
			continue
		var dest: Vector3 = posted
		dest.y = 0.0
		var step := dest - body.global_position
		step.y = 0.0
		if step.length() > 0.05:
			body.global_position += step.limit_length(0.6)


func _score_wall() -> void:
	var stuck := 0
	for body: Node3D in _bodies:
		if body.global_position.z < 2.0:
			stuck += 1
	var rate := float(stuck) / 20.0
	print("OBSTACLE_NAV stuck=%.3f far=%s" % [rate, str(Config.NAV_FAR)])
	if rate >= 0.01:
		_bad += 1
		push_error("застряло слишком много: %.3f" % rate)


func _boot_wall() -> void:
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	root.add_child(_tactics)
	_tactics.set_process(false)
	_tactics.call(&"bind", {"radius": 16, "blocked": {}})
	_player = Node3D.new()
	root.add_child(_player)
	_player.global_position = Vector3(0.0, 0.0, 12.0)
	_tactics.call(&"set_player", _player)
	_tactics.call(&"block_at", Vector3(0.0, 0.0, 4.0))
	_tactics.call(&"block_at", Vector3(2.0, 0.0, 4.0))
	_tactics.call(&"block_at", Vector3(-2.0, 0.0, 4.0))
	for i: int in 20:
		var body := Node3D.new()
		body.set_meta(&"hp", 10)
		body.set_meta(&"kind", &"runner")
		root.add_child(body)
		body.global_position = Vector3(float(i % 5) * 1.2 - 2.4, 0.0, -8.0)
		_tactics.call(&"register_body", body)
		_bodies.append(body)


func _rooms() -> int:
	var bad := 0
	var ids: Array = RoomShape.FORMS.keys()
	for arch: Variant in ids:
		var forms: Array = RoomShape.variants(StringName(arch), &"normal", 0)
		for form: Variant in forms:
			for seed: int in SEEDS:
				if _one_room(StringName(form), 11 + seed * 17 + str(arch).hash()):
					bad += 1
					push_error("застревание %s %s seed=%d" % [str(arch), str(form), seed])
	print("OBSTACLE_NAV rooms_fail=%d" % bad)
	return bad


func _one_room(kind: StringName, seed: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pack: Dictionary = RoomShape.make(kind, Vector2(22, 26), Vector2(18, 24), rng)
	var mask: Dictionary = pack["mask"]
	var cores: Dictionary = pack.get("cores", { })
	if mask.is_empty():
		return false
	var world := Node3D.new()
	root.add_child(world)
	var tactics := Node.new()
	tactics.set_script(TacticsScript)
	world.add_child(tactics)
	tactics.set_process(false)
	tactics.call(&"bind", { "radius": 14, "span": 14, "mask": mask, "cores": cores })
	var player := Node3D.new()
	world.add_child(player)
	var keys: Array = mask.keys()
	player.global_position = RoomShape.world_cell(keys[0], 0.9)
	tactics.call(&"set_player", player)
	var bodies: Array[Node3D] = []
	var still: PackedFloat32Array = PackedFloat32Array()
	var doors: Array = RoomShape.contour_runs(mask)
	var n := 0
	for i: int in mini(6, doors.size()):
		var run: Dictionary = doors[i]
		var cells: Array = run.get("cells", [])
		if cells.is_empty():
			continue
		var cell: Vector2i = cells[cells.size() / 2]
		var body := Node3D.new()
		body.set_meta(&"hp", 10)
		body.set_meta(&"kind", &"runner")
		world.add_child(body)
		body.global_position = RoomShape.world_cell(cell, 0.9)
		tactics.call(&"register_body", body)
		bodies.append(body)
		still.append(0.0)
		n += 1
	if n == 0:
		world.free()
		return false
	var origin := player.global_position
	for _f: int in FRAMES:
		tactics.call(&"step")
		for i: int in bodies.size():
			var body: Node3D = bodies[i]
			var posted: Variant = tactics.call(&"goal", body)
			if not (posted is Vector3):
				continue
			var dest: Vector3 = posted
			dest.y = body.global_position.y
			var before := body.global_position
			var step: Vector3 = dest - before
			step.y = 0.0
			if step.length() > 0.05:
				body.global_position += step.limit_length(0.55)
			var moved := body.global_position.distance_to(before)
			var far := body.global_position.distance_to(origin) > 3.0
			if moved < 0.08 and far:
				still[i] += 1.0 / 60.0
			else:
				still[i] = 0.0
	var stuck := false
	for i: int in still.size():
		if still[i] >= STUCK_S:
			stuck = true
	world.free()
	return stuck
