## Ссылки на удалённых врагов: free и queue_free, затем тактика и ход 5 с.
## Без снятия со списков и Variant на входе — SCRIPT ERROR. Проверка, в игру не входит.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")

const LIMIT := 5.0

var _world: Node3D
var _tactics: Node
var _player: Node3D
var _all: Array = []
var _live: Array = []
var _elapsed := 0.0
var _phase := 0
var _bad := 0


func _init() -> void:
	Engine.time_scale = 1.0


func _process(_delta: float) -> bool:
	if _phase != 0:
		return false
	_boot()
	_phase = 1
	return false


func _physics_process(delta: float) -> bool:
	if _phase != 1:
		return false
	_elapsed += delta
	_tick()
	if _elapsed < LIMIT:
		return false
	_finish()
	return true


func _boot() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	_world.add_child(_tactics)
	_tactics.set_process(true)
	_tactics.call(&"bind", {"radius": 12, "span": 12})
	_player = Node3D.new()
	_player.add_to_group(&"player")
	_world.add_child(_player)
	_player.global_position = Vector3.ZERO
	_tactics.call(&"set_player", _player)
	for i: int in 6:
		_all.append(_spawn(Vector3(float(i) * 1.2, 0.0, 4.0)))
	_tactics.call(&"step")
	var n0: int = int(_tactics.call(&"enrolled"))
	if n0 != 6:
		push_error("учёт до удаления %d" % n0)
		_bad += 1
	_all[0].free()
	_all[1].free()
	_all[2].queue_free()
	_all[3].queue_free()
	_live = [_all[4], _all[5]]
	_tactics.call(&"step")
	_reparent_live()
	_ping_stale()
	var after_free: int = int(_tactics.call(&"enrolled"))
	if after_free > 4:
		push_error("после free список %d" % after_free)
		_bad += 1


func _tick() -> void:
	if _tactics != null:
		_tactics.call(&"step")
	_ping_stale()
	for item: Variant in _live:
		if item == null or not is_instance_valid(item):
			continue
		var body := item as CharacterBody3D
		var dest: Variant = _tactics.call(&"goal", body)
		var hunt := _player.global_position
		if dest is Vector3:
			hunt = dest as Vector3
		var pull := hunt - body.global_position
		pull.y = 0.0
		if pull.length() > 0.05:
			body.velocity = pull.normalized() * 2.4
		Steer.apart(body)
		Steer.slide(body, true)
		Steer.in_corridor(body)
		_tactics.call(&"hall_goal", body, _player.global_position)
		_tactics.call(&"allow_melee", body)
		_tactics.call(&"allow_shot", body)


func _ping_stale() -> void:
	for item: Variant in _all:
		_tactics.call(&"goal", item)
		_tactics.call(&"allow_melee", item)
		_tactics.call(&"allow_shot", item)
		_tactics.call(&"hall_goal", item, Vector3.ZERO)
		Steer.in_corridor(item)
		Steer.apart(item)
		Steer.slide(item, true)
		Steer.hall_duty(item, _player)
		Squad.goal(item, Vector3.ZERO)
		Squad.living(item)


## Живой вышел из сцены (смена родителя) и вернулся — снова на учёте.
func _reparent_live() -> void:
	if _live.is_empty() or _tactics == null:
		return
	var body: CharacterBody3D = _live[0]
	var before: int = int(_tactics.call(&"enrolled"))
	var holder := Node3D.new()
	_world.add_child(holder)
	var parent := body.get_parent()
	parent.remove_child(body)
	holder.add_child(body)
	_tactics.call(&"step")
	var after: int = int(_tactics.call(&"enrolled"))
	if after != before:
		push_error("после смены родителя учёт %d, ждали %d" % [after, before])
		_bad += 1
	print("FREED_BODY reparent enrolled=%d" % after)


func _spawn(at: Vector3) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.set_meta(&"kind", &"runner")
	body.set_meta(&"hp", 10)
	body.set(&"hp", 10)
	body.set(&"kind", &"runner")
	body.set(&"speed", 2.4)
	body.position = at
	_world.add_child(body)
	_tactics.call(&"register_body", body)
	return body


func _finish() -> void:
	var n: int = int(_tactics.call(&"enrolled"))
	if n != 2:
		push_error("через 5 с учёт %d, ждали 2" % n)
		_bad += 1
	print("FREED_BODY enrolled=%d" % n)
	print("FREED_BODY bad=%d" % _bad)
	print("FREED_BODY_EXIT %d" % (1 if _bad > 0 else 0))
	quit(1 if _bad > 0 else 0)
