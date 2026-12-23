## Внешние стены помещения: укрупнённые коллайдеры контура и квадрат арены.
## Проёмы дверей вырезает merged_walls. В осаде квадрат гасится.
## Док: docs/IMPLEMENTED.md › Арены
extends Object

const Config := preload("res://scripts/data/config.gd")
const RoomShape := preload("res://scripts/world/room_shape.gd")
const RoomZones := preload("res://scripts/world/room_zones.gd")


## Четыре стены квадрата арены.
static func build(host: Node3D) -> Array[StandardMaterial3D]:
	var materials: Array[StandardMaterial3D] = []
	var span: float = Config.ARENA_HALF_EXTENT * 2.0 + Config.WALL_THICKNESS
	var along_x := Vector3(span, Config.WALL_HEIGHT, Config.WALL_THICKNESS)
	var along_z := Vector3(Config.WALL_THICKNESS, Config.WALL_HEIGHT, span)
	var inset: float = Config.ARENA_HALF_EXTENT + Config.WALL_THICKNESS * 0.5
	var lift: float = Config.WALL_HEIGHT * 0.5
	_place(host, materials, along_x, Vector3(0.0, lift, -inset))
	_place(host, materials, along_x, Vector3(0.0, lift, inset))
	_place(host, materials, along_z, Vector3(-inset, lift, 0.0))
	_place(host, materials, along_z, Vector3(inset, lift, 0.0))
	return materials


## Контур по маске. Пустая маска — квадрат с проёмами gaps.
static func rebuild(host: Node3D, layout: Dictionary) -> Array[StandardMaterial3D]:
	for node in host.get_tree().get_nodes_in_group(&"arena_shell"):
		node.queue_free()
	var materials: Array[StandardMaterial3D] = []
	var mask: Dictionary = layout.get("mask", { })
	var cores: Dictionary = layout.get("cores", { })
	var lift: float = Config.WALL_HEIGHT * 0.5
	var thick := Config.WALL_THICKNESS
	var height := Config.WALL_HEIGHT
	var step := Config.GRID_STEP
	var doors: Dictionary = {}
	var door_rows: Array = layout.get("player_doors", []) + layout.get("enemy_doors", [])
	var entry_row: Dictionary = layout.get("entry_door", { })
	if not entry_row.is_empty():
		door_rows.append(entry_row)
	for row: Dictionary in door_rows:
		var mark := "%s:%d:%d" % [
			String(row.get("wall", &"n")),
			int(row.get("x", 0)),
			int(row.get("z", 0)),
		]
		doors[mark] = true
	if mask.is_empty():
		var inset: float = Config.ARENA_HALF_EXTENT + thick * 0.5
		_gapped(host, materials, true, Vector3(0.0, lift, -inset), [])
		_gapped(host, materials, true, Vector3(0.0, lift, inset), [])
		_gapped(host, materials, false, Vector3(-inset, lift, 0.0), [])
		_gapped(host, materials, false, Vector3(inset, lift, 0.0), [])
		host.call(&"_apply_look", int(layout.get("biome", 0)), layout)
		return materials
	for run: Dictionary in RoomShape.merged_walls(mask, doors):
		var cells: Array = run.get("cells", [])
		if cells.is_empty():
			continue
		var wall := StringName(run.get("wall", &"n"))
		var a: Vector2i = cells[0]
		var b: Vector2i = cells[cells.size() - 1]
		var ax := float(a.x) * step
		var az := float(a.y) * step
		var bx := float(b.x) * step
		var bz := float(b.y) * step
		var mid := Vector3((ax + bx) * 0.5, lift, (az + bz) * 0.5)
		var size := Vector3.ZERO
		match wall:
			&"s":
				size = Vector3(absi(b.x - a.x) * step + step, height, thick)
				mid.z += step * 0.5
			&"e":
				size = Vector3(thick, height, absi(b.y - a.y) * step + step)
				mid.x += step * 0.5
			&"w":
				size = Vector3(thick, height, absi(b.y - a.y) * step + step)
				mid.x -= step * 0.5
			_:
				size = Vector3(absi(b.x - a.x) * step + step, height, thick)
				mid.z -= step * 0.5
		_place(host, materials, size, mid)
	for key: Vector2i in cores.keys():
		var size := Vector3(step, height, step)
		_place(
			host,
			materials,
			size,
			Vector3(float(key.x) * step, lift, float(key.y) * step),
		)
	RoomZones.stamp(host, layout)
	host.call(&"_apply_look", int(layout.get("biome", 0)), layout)
	return materials


## Квадрат арены: в осаде выключается.
static func set_enabled(host: Node, on: bool) -> void:
	for node in host.get_tree().get_nodes_in_group(&"arena_shell"):
		var body := node as CollisionObject3D
		if body == null:
			continue
		body.visible = on
		body.collision_layer = Config.LAYER_WORLD if on else 0


static func _gapped(
	host: Node3D,
	materials: Array[StandardMaterial3D],
	along_x: bool,
	center: Vector3,
	gaps: Array[float],
) -> void:
	var half := Config.ARENA_HALF_EXTENT
	var thick := Config.WALL_THICKNESS
	var height := Config.WALL_HEIGHT
	var span := half * 2.0 + thick
	var sorted: Array[float] = gaps.duplicate()
	sorted.sort()
	if sorted.is_empty():
		if along_x:
			_place(host, materials, Vector3(span, height, thick), center)
		else:
			_place(host, materials, Vector3(thick, height, span), center)
		return
	var cursor := -half
	for gap: float in sorted:
		var a := cursor
		var b := gap - Config.DOOR_GAP * 0.5
		if b - a >= 0.4:
			var mid := (a + b) * 0.5
			var length := b - a
			if along_x:
				_place(host, materials, Vector3(length, height, thick), Vector3(mid, center.y, center.z))
			else:
				_place(host, materials, Vector3(thick, height, length), Vector3(center.x, center.y, mid))
		cursor = gap + Config.DOOR_GAP * 0.5
	if half - cursor >= 0.4:
		var mid2 := (cursor + half) * 0.5
		var length2 := half - cursor
		if along_x:
			_place(host, materials, Vector3(length2, height, thick), Vector3(mid2, center.y, center.z))
		else:
			_place(host, materials, Vector3(thick, height, length2), Vector3(center.x, center.y, mid2))


static func _place(
	host: Node3D,
	materials: Array[StandardMaterial3D],
	size: Vector3,
	position: Vector3,
) -> void:
	var body := host.call(&"_make_static_box", size, Config.WALL_COLOR) as StaticBody3D
	body.position = position
	body.add_to_group(&"arena_shell")
	host.add_child(body)
	var mesh := body.get_child(1) as MeshInstance3D
	if mesh != null and mesh.material_override is StandardMaterial3D:
		materials.append(mesh.material_override as StandardMaterial3D)
