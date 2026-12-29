## Регистрация рядового в тактике пачки: цель, жетон удара, напарник и офицер рядом.
## Тело в _ready зовёт attach. Без этого тактика не выдаёт жетоны, тело идёт простой погоней. extends RefCounted.
## Док: docs/ENEMIES.md

extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")


## Отдаёт тело тактике, чтобы ему выдавали цель и жетон.
static func attach(body: Variant) -> void:
	if body == null or not is_instance_valid(body) or not (body is Node):
		return
	var enemy := body as Node
	var tree := enemy.get_tree()
	if tree == null:
		return
	var tactics := tree.get_first_node_in_group(&"tactics")
	if tactics == null:
		return
	enemy.set_meta(&"tactics", tactics)
	tactics.call(&"register_body", enemy)


## Снимает тело с тактики.
static func detach(body: Variant) -> void:
	var tactics := _node(body)
	if tactics == null:
		return
	tactics.call(&"unregister_body", body)
	if is_instance_valid(body) and (body as Object).has_meta(&"tactics"):
		(body as Object).remove_meta(&"tactics")


## Тело уже стоит на учёте тактики.
static func bound(body: Node) -> bool:
	return _node(body) != null


## Кадр, на котором собран кэш живых тел.
static var _live_frame: int = -1
## Живые тела этого кадра.
static var _live_cache: Array = []
## Кадр, на котором найден офицер.
static var _off_frame: int = -1
## Найденный офицер этого кадра.
static var _off_cache: Node3D = null


## Сбрасывает кэш живых тел и офицера. Стенд зовёт при сбросе.
static func reset_cache() -> void:
	_live_frame = -1
	_live_cache = []
	_off_frame = -1
	_off_cache = null


## Живые тела с учёта тактики. Пусто, если координатора нет.
## Кадр кэша: trace_frame стенда, иначе кадры физики движка.
static func living(body: Variant) -> Array:
	var node := _node(body)
	if node == null:
		return []
	var frame := Engine.get_physics_frames()
	if is_instance_valid(body) and (body as Object).has_meta(&"trace_frame"):
		frame = int((body as Object).get_meta(&"trace_frame"))
	if frame == _live_frame:
		return _live_cache
	_live_frame = frame
	_live_cache = node.call(&"living") as Array
	return _live_cache


## Сдвигает слот давления на угол (после удара или укуса).
static func shift_slot(body: Node, delta: float) -> void:
	var node := _node(body)
	if node != null:
		node.call(&"shift_slot", body, delta)


## Точка, куда тактика просит это тело идти.
static func goal(body: Variant, fallback: Vector3) -> Vector3:
	var node := _node(body)
	if node == null:
		return fallback
	var posted: Variant = node.call(&"goal", body)
	if posted is Vector3:
		return posted
	return fallback


## Тактика выдала жетон ближнего удара.
static func may_melee(body: Node) -> bool:
	var node := _node(body)
	if node == null:
		return true
	return bool(node.call(&"allow_melee", body))


## Тактика выдала жетон выстрела.
static func may_shoot(body: Node) -> bool:
	var node := _node(body)
	if node == null:
		return true
	return bool(node.call(&"allow_shot", body))


## Тактика разрешила конкретный удар этой роли.
static func strike(body: Node, fallback: Vector3) -> Vector3:
	var node := _node(body)
	if node == null:
		return fallback
	var posted: Variant = node.call(&"strike", body)
	if posted is Vector3:
		return posted
	return fallback


## Укрытие, которое тактика назначила этому телу.
static func cover(body: Node) -> Node3D:
	var node := _node(body)
	if node == null:
		return null
	return node.call(&"focus_cover", body) as Node3D


## Напарник пары, например щит у стрелка.
static func partner(body: Node) -> Node3D:
	var node := _node(body)
	if node == null:
		return null
	return node.call(&"partner", body) as Node3D


## Сообщает тактике, что тело выстрелило.
static func told_shot(body: Node) -> void:
	var node := _node(body)
	if node != null:
		node.call(&"note_shot", body)


## Сообщает тактике, что тело попало.
static func told_hit(body: Node) -> void:
	var node := _node(body)
	if node != null:
		node.call(&"note_hit", body)


## Живой офицер в радиусе ауры. Сам офицер и командиры не входят.
static func nearest_officer(body: Node) -> Node3D:
	if body == null or not is_instance_valid(body):
		return null
	var kind := String(body.get(&"kind"))
	if kind == "officer" or kind.begins_with("boss") or kind.begins_with("mini"):
		return null
	var spatial := body as Node3D
	if spatial == null or spatial.get_tree() == null:
		return null
	var frame := (
		int(body.get_meta(&"trace_frame"))
		if body.has_meta(&"trace_frame")
		else Engine.get_physics_frames()
	)
	if frame != _off_frame:
		_off_frame = frame
		_off_cache = _scan_officer(body, spatial)
	# Кэш кадра сбрасываем, если офицер уже мёртв.
	if _off_cache != null and is_instance_valid(_off_cache) and int(_off_cache.get(&"hp")) <= 0:
		_off_cache = _scan_officer(body, spatial)
	if _off_cache == null or not is_instance_valid(_off_cache):
		return null
	if spatial.global_position.distance_to(_off_cache.global_position) > Config.OFFICER_AURA:
		return null
	return _off_cache


## Ищет ближайшего живого офицера среди живых тел или группы enemies.
static func _scan_officer(body: Node, spatial: Node3D) -> Node3D:
	var pack: Array = living(body)
	if pack.is_empty():
		pack = spatial.get_tree().get_nodes_in_group(&"enemies")
	var best: Node3D = null
	var score := Config.OFFICER_AURA
	for node: Variant in pack:
		var mate := node as Node3D
		if mate == null or mate == body or not is_instance_valid(mate):
			continue
		if String(mate.get(&"kind")) != "officer":
			continue
		if int(mate.get(&"hp")) <= 0:
			continue
		var dist := spatial.global_position.distance_to(mate.global_position)
		if dist <= score:
			score = dist
			best = mate
	return best


## Узел тактики на сцене. Без него тело ходит само.
static func _node(body: Variant) -> Node:
	if body == null or not is_instance_valid(body):
		return null
	var obj := body as Object
	if not obj.has_meta(&"tactics"):
		return null
	var node: Variant = obj.get_meta(&"tactics")
	if node == null or not is_instance_valid(node):
		return null
	return node
