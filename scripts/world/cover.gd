## Укрытие. Бронебойные отскакивают от бетона и металла, проходят сквозь дерево
## и взрывают бочки. Пули игрока не крошат укрытие, если оно не взрывное.
extends StaticBody3D

const Config := preload("res://scripts/data/config.gd")

var is_column: bool = false
var material_id: StringName = &"concrete"
var ap_pierces: bool = false
var explosive: bool = false
var hp: int = 0

var _max_hp: int = 0
var _material: StandardMaterial3D
var _mesh: MeshInstance3D


func _ready() -> void:
	add_to_group(&"covers")
	collision_layer = Config.LAYER_COVER
	collision_mask = 0
	if _max_hp <= 0:
		_max_hp = Config.COVER_HP
		hp = _max_hp
	if is_column:
		_build_column()
		position.y = Config.COVER_COLUMN_HEIGHT * 0.5
	else:
		_build_box()
		position.y = Config.COVER_BOX_SIZE.y * 0.5
	_refresh()


func take_damage(amount: int) -> void:
	if hp <= 0:
		return
	hp -= amount
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"cover")
	if hp <= 0:
		var place: Vector3 = global_position
		if explosive:
			explosive = false
			var effects := get_tree().get_first_node_in_group(&"effects")
			if effects != null:
				effects.call("explode", place, self)
		_emit(&"cover_destroyed", [place])
		queue_free()
		return
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null:
		effects.call("mark_wall", global_position, Vector3.UP)
	_refresh()


func restore(max_hp: int) -> void:
	_max_hp = max_hp
	hp = max_hp
	_refresh()


func _emit(signal_name: StringName, args: Array) -> void:
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus == null:
		return
	match signal_name:
		&"cover_destroyed":
			bus.emit_signal(signal_name, args[0])


func _refresh() -> void:
	if _material == null or _max_hp <= 0:
		return
	var intact := Config.COVER_COLOR
	if material_id == &"wood":
		intact = Color(0.45, 0.28, 0.14)
	elif material_id == &"metal":
		intact = Color(0.55, 0.58, 0.62)
	elif material_id == &"barrel":
		intact = Color(0.62, 0.18, 0.1)
	var ratio: float = clampf(float(hp) / float(_max_hp), 0.0, 1.0)
	_material.albedo_color = intact.lerp(Config.COVER_COLOR_BROKEN, 1.0 - ratio)
	if _mesh != null:
		var size: float = lerpf(Config.COVER_MIN_SCALE, 1.0, ratio)
		_mesh.scale = Vector3(size, size, size)


func _build_column() -> void:
	var shape_node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = Config.COVER_COLUMN_RADIUS
	shape.height = Config.COVER_COLUMN_HEIGHT
	shape_node.shape = shape
	add_child(shape_node)
	var mesh := CylinderMesh.new()
	mesh.top_radius = Config.COVER_COLUMN_RADIUS
	mesh.bottom_radius = Config.COVER_COLUMN_RADIUS
	mesh.height = Config.COVER_COLUMN_HEIGHT
	_add_mesh(mesh)


func _build_box() -> void:
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Config.COVER_BOX_SIZE
	shape_node.shape = shape
	add_child(shape_node)
	var mesh := BoxMesh.new()
	mesh.size = Config.COVER_BOX_SIZE
	_add_mesh(mesh)


func _add_mesh(mesh: Mesh) -> void:
	_material = StandardMaterial3D.new()
	_material.albedo_color = Config.COVER_COLOR
	_mesh = MeshInstance3D.new()
	_mesh.mesh = mesh
	_mesh.material_override = _material
	add_child(_mesh)
