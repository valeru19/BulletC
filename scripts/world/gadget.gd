## Мина ждёт шаг, турель коротко стреляет ближайшему. Один скрипт на оба гаджета.
## Док: docs/IMPLEMENTED.md › Прокачка
extends Node3D

const Config = preload("res://scripts/data/config.gd")

var mode: StringName = &"mine"
var _life: float = 0.0
var _wait: float = 0.4


## Собирает мину или турель гаджета.
func _ready() -> void:
	add_to_group(&"gadgets")
	_life = Config.GADGET_MINE_LIFE if mode == &"mine" else Config.GADGET_TURRET_LIFE
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(0.45, 0.2, 0.45) if mode == &"mine" else Vector3(0.35, 0.55, 0.35)
	mesh.mesh = shape
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.95, 0.75, 0.2) if mode == &"mine" else Color(0.4, 0.85, 0.95)
	mesh.material_override = material
	mesh.position.y = 0.15 if mode == &"mine" else 0.4
	add_child(mesh)


## Мина ждёт врага, турель стреляет.
func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	if mode == &"mine":
		_mine()
	else:
		_wait -= delta
		if _wait <= 0.0:
			_wait = 0.7
			_shoot()


## Взрыв, когда враг наступил.
func _mine() -> void:
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy == null:
			continue
		if global_position.distance_to(enemy.global_position) > 1.6:
			continue
		var effects := get_tree().get_first_node_in_group(&"effects")
		if effects != null:
			effects.call("explode", global_position, self, 0.85)
		queue_free()
		return


## Выстрел гаджет-турели.
func _shoot() -> void:
	var target: Node3D = null
	var best := 12.0
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy == null:
			continue
		var distance := global_position.distance_to(enemy.global_position)
		if distance < best:
			best = distance
			target = enemy
	if target != null and target.has_method(&"take_damage"):
		target.call("take_damage", 2)
