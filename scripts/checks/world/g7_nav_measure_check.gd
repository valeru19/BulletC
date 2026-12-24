## Замер навигации до G7: сколько путей за тик и где тела стоят дольше 1,5 с.
## Не порог приёмки: всегда EXIT 0. Проверка, в игру не входит.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")

const FORMS: Array[StringName] = [&"L", &"T", &"U", &"corridor", &"ring", &"rect_long"]
const FRAMES := 240
const STUCK_S := 1.5

var _phase := 0
var _form_i := 0
var _frame := 0
var _tactics: Node
var _player: Node3D
var _world: Node3D
var _bodies: Array[Node3D] = []
var _still: PackedFloat32Array = PackedFloat32Array()
var _reach: PackedFloat32Array = PackedFloat32Array()
var _stuck_at: Array = []
var _paths_peak := 0
var _paths_sum := 0
var _paths_n := 0
var _live_n := 0


func _process(_delta: float) -> bool:
	if _phase == 0:
		print(
			(
				"G7_MEASURE paths_per_tick=%d nav_far=%.1f tactics_tick=%.2f grid=%.1f "
				+ "file=tactics_grid.gd:_refresh_paths"
			)
			% [Config.PATHS_PER_TICK, Config.NAV_FAR, Config.TACTICS_TICK, Config.GRID_STEP]
		)
		print(
			"G7_MEASURE far_astar=only dist>NAV_FAR and blocked line (tactics_grid.gd:61-76)"
		)
		print("G7_MEASURE near=Steer.move_target wall follow (steer.gd:330-371)")
		_world = Node3D.new()
		root.add_child(_world)
		_phase = 1
		_boot_form()
		return false
	if _phase == 1:
		_tick()
		_frame += 1
		if _frame >= FRAMES:
			_report_form()
			_clear_form()
			_form_i += 1
			if _form_i >= FORMS.size():
				print(
					"G7_MEASURE paths_avg=%.2f paths_peak=%d live_avg=%.1f"
					% [
						float(_paths_sum) / float(maxi(_paths_n, 1)),
						_paths_peak,
						float(_live_n) / float(maxi(_paths_n, 1)),
					]
				)
				print("G7_MEASURE bad=0")
				print("G7_MEASURE_EXIT 0")
				quit(0)
				return true
			_boot_form()
		return false
	return true


func _boot_form() -> void:
	_frame = 0
	_stuck_at.clear()
	var kind: StringName = FORMS[_form_i]
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pack: Dictionary = RoomShape.make(kind, Vector2(22, 26), Vector2(18, 24), rng)
	var mask: Dictionary = pack["mask"]
	var cores: Dictionary = pack.get("cores", { })
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	_world.add_child(_tactics)
	_tactics.set_process(false)
	var span := 14
	_tactics.call(&"bind", { "radius": span, "span": span, "mask": mask, "cores": cores })
	_player = Node3D.new()
	_world.add_child(_player)
	var keys: Array = mask.keys()
	_player.global_position = RoomShape.world_cell(keys[0], 0.9)
	_tactics.call(&"set_player", _player)
	_bodies.clear()
	_still = PackedFloat32Array()
	_reach = PackedFloat32Array()
	var doors: Array = RoomShape.contour_runs(mask)
	var n := 0
	for i: int in mini(8, doors.size()):
		var run: Dictionary = doors[i]
		var cells: Array = run.get("cells", [])
		if cells.is_empty():
			continue
		var cell: Vector2i = cells[cells.size() / 2]
		var body := Node3D.new()
		body.set_meta(&"hp", 10)
		body.set_meta(&"kind", &"runner")
		_world.add_child(body)
		body.global_position = RoomShape.world_cell(cell, 0.9)
		_tactics.call(&"register_body", body)
		_bodies.append(body)
		_still.append(0.0)
		_reach.append(-1.0)
		n += 1
	if n == 0:
		for i: int in mini(6, keys.size()):
			var cell: Vector2i = keys[keys.size() - 1 - i]
			var body := Node3D.new()
			body.set_meta(&"hp", 10)
			body.set_meta(&"kind", &"runner")
			_world.add_child(body)
			body.global_position = RoomShape.world_cell(cell, 0.9)
			_tactics.call(&"register_body", body)
			_bodies.append(body)
			_still.append(0.0)
			_reach.append(-1.0)


func _tick() -> void:
	_tactics.call(&"step")
	_paths_peak = maxi(_paths_peak, int(_tactics.get(&"last_paths")))
	_paths_sum += int(_tactics.get(&"last_paths"))
	_paths_n += 1
	_live_n += _bodies.size()
	var origin := _player.global_position
	for i: int in _bodies.size():
		var body: Node3D = _bodies[i]
		var posted: Variant = _tactics.call(&"goal", body)
		if not (posted is Vector3):
			_still[i] += 1.0 / 60.0
			continue
		var dest: Vector3 = posted
		dest.y = body.global_position.y
		var before := body.global_position
		var step: Vector3 = dest - before
		step.y = 0.0
		if step.length() > 0.05:
			body.global_position += step.limit_length(0.55)
		var moved := body.global_position.distance_to(before)
		if moved < 0.08 and body.global_position.distance_to(origin) > 3.0:
			_still[i] += 1.0 / 60.0
			if _still[i] >= STUCK_S and _still[i] < STUCK_S + 0.03:
				var cell := RoomShape.cell_of(body.global_position)
				_stuck_at.append("%s cell=%s" % [str(FORMS[_form_i]), str(cell)])
		else:
			_still[i] = 0.0
		if _reach[i] < 0.0 and body.global_position.distance_to(origin) <= 3.2:
			_reach[i] = float(_frame) / 60.0


func _report_form() -> void:
	var stuck := 0
	var reach_sum := 0.0
	var reach_n := 0
	var reach_miss := 0
	for i: int in _bodies.size():
		if _still[i] >= STUCK_S:
			stuck += 1
		if _reach[i] >= 0.0:
			reach_sum += _reach[i]
			reach_n += 1
		else:
			reach_miss += 1
	var avg := reach_sum / float(maxi(reach_n, 1))
	print(
		(
			"G7_MEASURE form=%s bodies=%d stuck_1_5s=%d reach_avg_s=%.2f reach_miss=%d "
			+ "paths_last=%d spots=%s"
		)
		% [
			str(FORMS[_form_i]),
			_bodies.size(),
			stuck,
			avg,
			reach_miss,
			int(_tactics.get(&"last_paths")),
			",".join(_stuck_at) if not _stuck_at.is_empty() else "-",
		]
	)


func _clear_form() -> void:
	for body in _bodies:
		if is_instance_valid(body):
			body.queue_free()
	_bodies.clear()
	if is_instance_valid(_player):
		_player.queue_free()
	if is_instance_valid(_tactics):
		_tactics.queue_free()
