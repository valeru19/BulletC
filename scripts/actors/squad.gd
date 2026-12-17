## Cached tactics handle. Missing coordinator keeps the old chase.
## Док: docs/DESIGN_BIBLE.md › 6. Враги; docs/IMPLEMENTED.md › Враги и комнаты
extends RefCounted


static func attach(body: Node) -> void:
	var tree := body.get_tree()
	if tree == null:
		return
	var node := tree.get_first_node_in_group(&"tactics")
	if node == null:
		return
	body.set_meta(&"tactics", node)
	node.call(&"register_body", body)


static func detach(body: Node) -> void:
	var node := _node(body)
	if node == null:
		return
	node.call(&"unregister_body", body)
	if body.has_meta(&"tactics"):
		body.remove_meta(&"tactics")


static func bound(body: Node) -> bool:
	return _node(body) != null


static func goal(body: Node, fallback: Vector3) -> Vector3:
	var node := _node(body)
	if node == null:
		return fallback
	var posted: Variant = node.call(&"goal", body)
	if posted is Vector3:
		return posted
	return fallback


static func may_melee(body: Node) -> bool:
	var node := _node(body)
	if node == null:
		return true
	return bool(node.call(&"allow_melee", body))


static func may_shoot(body: Node) -> bool:
	var node := _node(body)
	if node == null:
		return true
	return bool(node.call(&"allow_shot", body))


static func strike(body: Node, fallback: Vector3) -> Vector3:
	var node := _node(body)
	if node == null:
		return fallback
	var posted: Variant = node.call(&"strike", body)
	if posted is Vector3:
		return posted
	return fallback


static func cover(body: Node) -> Node3D:
	var node := _node(body)
	if node == null:
		return null
	return node.call(&"focus_cover", body) as Node3D


static func partner(body: Node) -> Node3D:
	var node := _node(body)
	if node == null:
		return null
	return node.call(&"partner", body) as Node3D


static func told_shot(body: Node) -> void:
	var node := _node(body)
	if node != null:
		node.call(&"note_shot", body)


static func told_hit(body: Node) -> void:
	var node := _node(body)
	if node != null:
		node.call(&"note_hit", body)


static func _node(body: Node) -> Node:
	if body == null or not is_instance_valid(body) or not body.has_meta(&"tactics"):
		return null
	var node: Variant = body.get_meta(&"tactics")
	if node == null or not is_instance_valid(node):
		return null
	return node
