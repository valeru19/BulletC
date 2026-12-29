## Внешние стены помещения: контур по маске и квадрат арены.
## Зовут room_run.gd (вход в помещение). extends RefCounted. Камеру не собирает.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает room_graph.gd.
const RoomGraph := preload("res://scripts/world/room/room_graph.gd")
## Подключает room_zones.gd.
const RoomZones := preload("res://scripts/world/room/room_zones.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Узел сцены, куда кладутся стены, небо и свет.
var host: Node3D


## Запоминает узел сцены для сборки стен и света.
func setup(p_host: Node3D) -> void:
	host = p_host


## Небо, туман и свечение. Пишет ctx.world_environment и ctx.glow_base.
func build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Config.BACKGROUND_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Config.AMBIENT_COLOR
	environment.ambient_light_energy = Config.AMBIENT_ENERGY
	environment.glow_enabled = true
	environment.glow_intensity = Config.GLOW_INTENSITY
	environment.fog_enabled = false
	var bag := SceneContext.current
	if bag != null:
		bag.glow_base = Config.GLOW_INTENSITY
		bag.world_environment = environment
	world.environment = environment
	host.add_child(world)


## Направленный свет объекта. Пишет ctx.world_light.
func build_light() -> void:
	var light := DirectionalLight3D.new()
	var bag := SceneContext.current
	if bag != null:
		bag.world_light = light
	light.light_energy = Config.LIGHT_ENERGY
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 36.0
	light.shadow_bias = 0.05
	var yaw: float = deg_to_rad(Config.LIGHT_YAW_DEGREES)
	var elevation: float = deg_to_rad(Config.LIGHT_ELEVATION_DEGREES)
	var offset := Vector3(sin(yaw) * cos(elevation), sin(elevation), cos(yaw) * cos(elevation))
	light.position = Config.PLAYER_SPAWN + offset
	host.add_child(light)
	light.look_at(Config.PLAYER_SPAWN, Vector3.UP)


## Держит тело на полу помещения. Без маски зажимает в квадрат арены.
func clamp_inside(at: Vector3, pad: float) -> Vector3:
	var layout: Dictionary = { }
	if SceneContext.current != null:
		layout = SceneContext.current.layout
	var mask: Dictionary = layout.get("mask", { })
	if mask.is_empty():
		var h := Config.ARENA_HALF_EXTENT - pad
		return Vector3(clampf(at.x, -h, h), at.y, clampf(at.z, -h, h))
	var held := RoomShape.nearest_floor(mask, at, pad)
	return RoomGraph.clamp_inside(layout, held, pad)


## Коробка мира: пол или стена, слой WALL.
static func make_static_box(size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = Config.LAYER_WORLD
	body.collision_mask = 0
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(shape_node)
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh_node.material_override = material
	body.add_child(mesh_node)
	return body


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
	var doors: Dictionary = { }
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
		var run = null if SceneContext.current == null else SceneContext.current.room_run
		if run != null:
			run.apply_look(int(layout.get("biome", 0)), layout)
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
		mid = _nudge_corridor(layout, cells, wall, mid)
		_place(host, materials, size, mid)
	for key: Vector2i in cores.keys():
		var size := Vector3(step, height, step)
		_place(host, materials, size, Vector3(float(key.x) * step, lift, float(key.y) * step))
	RoomZones.stamp(host, layout)
	var look = null if SceneContext.current == null else SceneContext.current.room_run
	if look != null:
		look.apply_look(int(layout.get("biome", 0)), layout)
	return materials


## Квадрат арены: в осаде выключается.
static func set_enabled(host: Node, on: bool) -> void:
	for node in host.get_tree().get_nodes_in_group(&"arena_shell"):
		var body := node as CollisionObject3D
		if body == null:
			continue
		body.visible = on
		body.collision_layer = Config.LAYER_WORLD if on else 0


## Стена квадрата с вырезами под двери. Пустой список проёмов — цельная стена.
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
				_place(
					host,
					materials,
					Vector3(length, height, thick),
					Vector3(mid, center.y, center.z),
				)
			else:
				_place(
					host,
					materials,
					Vector3(thick, height, length),
					Vector3(center.x, center.y, mid),
				)
		cursor = gap + Config.DOOR_GAP * 0.5
	if half - cursor >= 0.4:
		var mid2 := (cursor + half) * 0.5
		var length2 := half - cursor
		if along_x:
			_place(
				host,
				materials,
				Vector3(length2, height, thick),
				Vector3(mid2, center.y, center.z),
			)
		else:
			_place(
				host,
				materials,
				Vector3(thick, height, length2),
				Vector3(center.x, center.y, mid2),
			)


## Сдвигает стену коридора внутрь или наружу по полю inset_m штампа.
static func _nudge_corridor(
	layout: Dictionary,
	cells: Array,
	wall: StringName,
	mid: Vector3,
) -> Vector3:
	var hall: Dictionary = { }
	for cell: Vector2i in cells:
		for row: Dictionary in layout.get("corridors", []):
			if (row.get("cells", { }) as Dictionary).has(cell):
				hall = row
				break
		if not hall.is_empty():
			break
	if hall.is_empty():
		return mid
	var inset := float(hall.get("inset_m", Config.CORRIDOR_WIDE_INSET_M))
	if bool(hall.get("outset", false)):
		inset = -inset
	match wall:
		&"s":
			mid.z -= inset
		&"n":
			mid.z += inset
		&"e":
			mid.x -= inset
		&"w":
			mid.x += inset
	return mid


## Ставит одну коробку стены и запоминает её материал.
static func _place(
	host: Node3D,
	materials: Array[StandardMaterial3D],
	size: Vector3,
	position: Vector3,
) -> void:
	var body := make_static_box(size, Config.WALL_COLOR)
	body.position = position
	body.add_to_group(&"arena_shell")
	host.add_child(body)
	var mesh := body.get_child(1) as MeshInstance3D
	if mesh != null and mesh.material_override is StandardMaterial3D:
		materials.append(mesh.material_override as StandardMaterial3D)
