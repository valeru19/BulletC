## Ящик с аптечками у входа в помещение командира объекта. Подбор клавишей взаимодействия.
## Ставит room_run.gd (вход в помещение). extends StaticBody3D. Правила лечения не меняет.
## Док: docs/ARCHETYPES.md
extends StaticBody3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Сколько аптечек ещё лежит в ящике.
var left: int = 2
## Модель ящика аптечек.
var _mesh: MeshInstance3D


## Собирает ящик: столкновение укрытия, зелёный меш, группа kit_crates.
func _ready() -> void:
	add_to_group(&"kit_crates")
	collision_layer = Config.LAYER_COVER
	collision_mask = 0
	var size := Vector3(1.2, 0.8, 0.8)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	add_child(shape_node)
	var mesh := BoxMesh.new()
	mesh.size = size
	_mesh = MeshInstance3D.new()
	_mesh.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.62, 0.36)
	mat.emission_enabled = true
	mat.emission = Color(0.12, 0.45, 0.24)
	_mesh.material_override = mat
	add_child(_mesh)
	position.y = size.y * 0.5
	_paint()


## Рядом с игроком по клавише кладёт аптечку в запас, если лимит ещё не полный.
func _physics_process(_delta: float) -> void:
	if left <= 0:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	if global_position.distance_to(player.global_position) > Config.PICKUP_RANGE:
		return
	if not Input.is_action_just_pressed(&"interact"):
		return
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board == null:
		return
	if not bool(board.call(&"add_kit")):
		return
	left -= 1
	_paint()


## Пустой ящик гасит свечение, полный остаётся зелёным.
func _paint() -> void:
	if _mesh == null or _mesh.material_override == null:
		return
	var mat: StandardMaterial3D = _mesh.material_override
	if left <= 0:
		mat.albedo_color = Color(0.22, 0.24, 0.22)
		mat.emission_enabled = false
	else:
		mat.albedo_color = Color(0.18, 0.62, 0.36)
		mat.emission_enabled = true
