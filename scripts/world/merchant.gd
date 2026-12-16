## Торговец в комнате. Панель сбоку, арена не встаёт на паузу.
## На последнем этаже вместо него табличка.
extends Node3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")

var once: bool = false
var open: bool = true
var rows: Array = []


func _ready() -> void:
	add_to_group(&"goods")
	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.35
	capsule.height = 1.5
	mesh.mesh = capsule
	mesh.position = Vector3(0.0, 0.75, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Config.UI_NEON if open else Color(0.35, 0.35, 0.38)
	material.emission_enabled = open
	material.emission = Config.UI_NEON
	mesh.material_override = material
	add_child(mesh)
	var label := Label3D.new()
	label.text = "Торговец\nE" if open else "Торговец ушёл"
	label.font_size = 42
	label.position = Vector3(0.0, 2.1, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Config.UI_NEON if open else Color(0.7, 0.7, 0.72)
	add_child(label)


func _physics_process(_delta: float) -> void:
	if not open or not RunState.is_running(get_tree()):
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
	panel.call(&"show_rows", "Лавка", rows, self)
