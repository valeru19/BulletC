## Дальние обходят капитальную стену по сетке. Проверка, в игру не входит.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")

var _phase := 0
var _bad := 0
var _tactics: Node
var _player: Node3D
var _bodies: Array[Node3D] = []
var _frames := 0


func _process(_delta: float) -> bool:
	if _phase == 0:
		_boot()
		_phase = 1
		return false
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
	_frames += 1
	if _frames < 80:
		return false
	var stuck := 0
	for body: Node3D in _bodies:
		if body.global_position.z < 2.0:
			stuck += 1
	var rate := float(stuck) / 20.0
	print("OBSTACLE_NAV stuck=%.3f far=%s" % [rate, str(Config.NAV_FAR)])
	if rate >= 0.01:
		_bad += 1
		push_error("застряло слишком много: %.3f" % rate)
	print("OBSTACLE_NAV bad=%d" % _bad)
	if _bad != 0:
		quit(1)
	else:
		print("OBSTACLE_NAV_EXIT 0")
		quit(0)
	return true


func _boot() -> void:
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
