## Пьедестал награды или привала. E открывает выбор справа, один раз.
extends Node3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")

var once: bool = true
var offer_title: String = "Награда"
var rows: Array = []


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
	var label := Label3D.new()
	label.text = "%s\nE" % offer_title
	label.font_size = 42
	label.position = Vector3(0.0, 1.8, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Config.UI_AMBER
	add_child(label)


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
