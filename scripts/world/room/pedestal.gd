## Тумба: награда зачистки, тайник или медпункт. E открывает список справа (side_panel), один раз.
## Какие ряды лежат — room_fill. Не снабженец (merchant).
## Док: docs/IMPLEMENTED.md › Прокачка
extends Node3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")

var once: bool = true
var offer_title: String = "Награда"
var rows: Array = []


## Собирает тумбу и ждёт игрока.
func _ready() -> void:
	add_to_group(&"goods")
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 0.9, 0.8)
	mesh.mesh = box
	mesh.position = Vector3(0.0, 0.45, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Config.UI_AMBER
	material.emission_enabled = true
	material.emission = Config.UI_AMBER
	material.emission_energy_multiplier = 1.2
	mesh.material_override = material
	add_child(mesh)


## Рядом с игроком показывает ряды награды.
func _physics_process(_delta: float) -> void:
	if not RunState.is_running(get_tree()):
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var panel := get_tree().get_first_node_in_group(&"offers")
	if player == null or panel == null:
		return
	var distance := global_position.distance_to(player.global_position)
	if panel.visible and panel.get("source") == self and distance > 3.2:
		panel.call(&"hide_offers")
		return
	if distance > 2.0 or not Input.is_action_just_pressed(&"interact"):
		return
	panel.call(&"show_rows", offer_title, rows, self)
