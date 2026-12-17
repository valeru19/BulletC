## Торговец в комнате. Панель сбоку, арена не встаёт на паузу.
## На последнем этаже вместо него табличка.
extends Node3D

const Config := preload("res://scripts/data/config.gd")
const Relics := preload("res://scripts/data/relics.gd")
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


func refresh_rows() -> void:
	var panel := get_tree().get_first_node_in_group(&"offers")
	if panel == null:
		return
	panel.call(&"show_rows", _stall_title(), trade_rows(), self)


func _stall_title() -> String:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	var purse := 0
	if weapon != null:
		purse = int(weapon.get(&"scrap"))
	return "Лавка · скрап %d" % purse


func trade_rows() -> Array:
	var list: Array = rows.duplicate()
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon == null:
		return list
	list.append({
		"id": &"sell_ammo",
		"amount": 0,
		"price": 0,
		"text": "Сдать %d патронов активного ствола за 1 скрап." % Config.AMMO_PER_SCRAP,
	})
	list.append({
		"id": &"sell_special",
		"amount": 0,
		"price": 0,
		"text": "Сдать %d спецпатронов за 1 скрап." % Config.SPECIAL_PER_SCRAP,
	})
	var index := int(weapon.get(&"active_slot"))
	var id := StringName(weapon.call(&"slot_gun", index))
	var worth := int(weapon.call(&"quote_slot", index))
	if id != &"" and worth > 0:
		list.append({
			"id": &"sell_gun",
			"slot": index,
			"amount": 0,
			"price": 0,
			"text": "Продать %s за %d скрап." % [Relics.gun_name(id), worth],
		})
	return list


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
	refresh_rows()
