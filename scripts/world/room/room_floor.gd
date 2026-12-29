## Пол помещения по маске клеток. Пустая маска — квадрат арены.
## Зовут room_run.gd (вход в помещение). extends Object. Полоса маршрута — отдельный меш.
## Док: docs/IMPLEMENTED.md
extends Object

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает room_shell.gd.
const RoomShell := preload("res://scripts/world/room/room_shell.gd")


## Квадрат арены без маски.
static func build(host: Node3D) -> StandardMaterial3D:
	return rebuild(host, { })


## Собирает пол по маске: непрерывные полосы по X в каждом ряду Z.
static func rebuild(host: Node3D, layout: Dictionary) -> StandardMaterial3D:
	for node in host.get_tree().get_nodes_in_group(&"arena_floor"):
		node.queue_free()
	var material: StandardMaterial3D = null
	var mask: Dictionary = layout.get("mask", { })
	var y := -Config.FLOOR_THICKNESS * 0.5
	if mask.is_empty():
		var size := Vector3(
			Config.ARENA_HALF_EXTENT * 2.0,
			Config.FLOOR_THICKNESS,
			Config.ARENA_HALF_EXTENT * 2.0,
		)
		var body := _box(host, size, Config.FLOOR_COLOR)
		body.position = Vector3(0.0, y, 0.0)
		body.add_to_group(&"arena_floor")
		host.add_child(body)
		return _remember(body, material)
	var rows: Dictionary = {}
	for key: Vector2i in mask.keys():
		var list: Array = rows.get(key.y, [])
		list.append(key.x)
		rows[key.y] = list
	for z: int in rows.keys():
		var xs: Array = rows[z]
		xs.sort()
		var start: int = xs[0]
		var prev: int = xs[0]
		for i: int in range(1, xs.size()):
			var x: int = xs[i]
			if x == prev + 1:
				prev = x
				continue
			material = _strip(host, start, prev, z, y, material)
			start = x
			prev = x
		material = _strip(host, start, prev, z, y, material)
	return material


## Полоса на полу вдоль длинной оси помещения.
static func paint_lanes(host: Node3D, layout: Dictionary, floor_color: Color) -> void:
	for node in host.get_tree().get_nodes_in_group(&"floor_lane"):
		node.queue_free()
	var b: Rect2i = layout.get("shape_bounds", Rect2i())
	if b.size.x < 4 or b.size.y < 4:
		return
	var step := Config.GRID_STEP
	var long_z := b.size.y >= b.size.x
	var mesh := BoxMesh.new()
	if long_z:
		mesh.size = Vector3(0.12, 0.02, float(b.size.y) * step * 0.7)
	else:
		mesh.size = Vector3(float(b.size.x) * step * 0.7, 0.02, 0.12)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = floor_color.lightened(0.18)
	var stripe := MeshInstance3D.new()
	stripe.mesh = mesh
	stripe.material_override = mat
	stripe.add_to_group(&"floor_lane")
	stripe.position = Vector3(0.0, 0.03, 0.0)
	host.add_child(stripe)


## Одна полоса пола от клетки x0 до x1 в ряду z.
static func _strip(
	host: Node3D,
	x0: int,
	x1: int,
	z: int,
	y: float,
	material: StandardMaterial3D,
) -> StandardMaterial3D:
	var step := Config.GRID_STEP
	var n := x1 - x0 + 1
	var size := Vector3(float(n) * step, Config.FLOOR_THICKNESS, step)
	var mid_x := (float(x0 + x1) * 0.5) * step
	var body := _box(host, size, Config.FLOOR_COLOR)
	body.position = Vector3(mid_x, y, float(z) * step)
	body.add_to_group(&"arena_floor")
	host.add_child(body)
	return _remember(body, material)


## Запоминает материал первой полосы, чтобы потом красить весь пол одним цветом.
static func _remember(body: Node, material: StandardMaterial3D) -> StandardMaterial3D:
	if material != null:
		return material
	for child in body.get_children():
		if child is MeshInstance3D:
			return (child as MeshInstance3D).material_override as StandardMaterial3D
	return material


## Коробка пола через room_shell.gd (стены помещения).
static func _box(_host: Node, size: Vector3, color: Color) -> StaticBody3D:
	return RoomShell.make_static_box(size, color)
