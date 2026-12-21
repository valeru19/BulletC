## Дверь в соседнюю помещение. Та же связь, что и ребро карты.
## Близкий шаг или E переносят в выбранный узел.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends Node3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")

var target_id: int = -1
var title: String = ""


## Собирает дверь и подпись помещения за ней.
func _ready() -> void:
	add_to_group(&"doors")
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.4, 2.4, 0.35)
	body.mesh = mesh
	body.position = Vector3(0.0, 1.2, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Config.UI_NEON
	material.emission_enabled = true
	material.emission = Config.UI_NEON
	material.emission_energy_multiplier = 1.4
	body.material_override = material
	add_child(body)


## Рядом с игроком и по E переходит в эту помещение, если дверь открыта.
func _physics_process(_delta: float) -> void:
	if not RunState.is_running(get_tree()):
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var distance := global_position.distance_to(player.global_position)
	if distance > 2.4:
		return
	var pressed := Input.is_action_just_pressed(&"interact")
	if distance > 1.25 and not pressed:
		return
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	if target_id < 0:
		flow.call(&"finish_floor")
	else:
		flow.call(&"travel", target_id)
