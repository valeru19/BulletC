## Сначала свободные тела, потом рост до предела, потом самое старое живое.
## Тело, чей удар ещё считается, не перерабатывается. Тогда acquire() возвращает null.
## Док: docs/IMPLEMENTED.md › Оружие
extends Node

const Config := preload("res://scripts/data/config.gd")

var _limit: int = 0
var _factory: Callable = Callable()
var _live: Array[Node] = []
var _idle: Array[Node] = []
var _resolving: Node = null


func setup(limit: int, factory: Callable) -> void:
	_limit = limit
	_factory = factory


func mark_resolving(body: Node) -> void:
	_resolving = body


func clear_resolving(body: Node) -> void:
	if _resolving == body:
		_resolving = null


func acquire() -> Node:
	var body: Node = null
	if not _idle.is_empty():
		body = _idle.pop_back()
	elif _live.size() < _limit:
		body = _factory.call() as Node
	elif not _live.is_empty() and _live[0] != _resolving:
		body = _live[0]
		_live.remove_at(0)
	else:
		return null
	if body == null:
		return null
	_live.append(body)
	body.set_physics_process(true)
	return body


func enemy_live() -> int:
	var count := 0
	for body: Node in _live:
		if body != null and body.get(&"from_player") == false:
			count += 1
	return count


func disarm() -> void:
	var live: Array[Node] = _live.duplicate()
	for body: Node in live:
		release(body)


func release(body: Node) -> void:
	if body == null or body == _resolving:
		return
	var index: int = _live.find(body)
	if index >= 0:
		_live.remove_at(index)
	if not _idle.has(body):
		_idle.append(body)
	_park_now.call_deferred(body)


func prewarm(count: int) -> void:
	for _i: int in count:
		if _idle.size() + _live.size() >= _limit:
			return
		var body: Node = _factory.call() as Node
		if body == null:
			return
		_idle.append(body)
		_park_now(body)


func _park(body: Node) -> void:
	_park_now(body)


func _park_now(body: Node) -> void:
	if body == null or _live.has(body):
		return
	body.set_physics_process(false)
	if body is Node3D:
		(body as Node3D).visible = false
		(body as Node3D).position = Config.POOL_PARK_POSITION
	if body is CollisionObject3D:
		var object := body as CollisionObject3D
		object.collision_layer = 0
		object.collision_mask = 0
	for child in body.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = true
