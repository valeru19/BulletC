## Предмет на земле. Золотая коробка кормит запас винтовки, оранжевая — дробовик,
## жёлтая планка берёт дробовик в руки, зелёная лечит. kind задаётся до add_child.
extends Node3D

const Config := preload("res://scripts/data/config.gd")
const Relics := preload("res://scripts/data/relics.gd")

var kind: StringName = &"ammo"
var amount: int = 0
var life: float = 0.0
var gun_id: StringName = &""
var rounds: String = ""
var ammo_kind: StringName = &"ap"


func _ready() -> void:
	add_to_group(&"pickups")
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = _mesh_size()
	mesh_node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.emission_enabled = true
	material.albedo_color = _mesh_color()
	material.emission = material.albedo_color
	mesh_node.material_override = material
	add_child(mesh_node)
	if (kind == &"ammo" or kind == &"shell") and amount > 0:
		var label := Label3D.new()
		label.text = str(amount)
		label.font_size = 56
		label.outline_size = 8
		label.position = Vector3(0.0, 0.38, 0.0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(label)


func _mesh_size() -> Vector3:
	if kind == &"shell":
		return Vector3(0.16, 0.12, 0.42)
	if kind == &"shotgun":
		return Vector3(0.7, 0.18, 0.22)
	if kind == &"heal":
		return Vector3(0.32, 0.32, 0.32)
	return Vector3(0.28, 0.18, 0.28)


func _mesh_color() -> Color:
	if kind == &"box":
		return _gun_color()
	if gun_id != &"" and gun_id != &"rifle" and gun_id != &"shotgun":
		return Relics.gun(gun_id).get("color", Config.BULLET_COLOR)
	if kind == &"heal":
		return Color(0.3, 0.9, 0.45)
	if kind == &"shotgun":
		return Config.SHOTGUN_COLOR
	if kind == &"shell":
		return Config.SHELL_COLOR
	return Config.BULLET_COLOR


func _gun_color() -> Color:
	if gun_id == &"rifle":
		return Config.RIFLE_COLOR
	if gun_id == &"shotgun":
		return Config.SHOTGUN_COLOR
	return Relics.gun(gun_id).get("color", Config.BULLET_COLOR)


func _physics_process(delta: float) -> void:
	if life > 0.0:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var flow := get_tree().get_first_node_in_group(&"flow")
	var magnet_open := flow != null and bool(flow.call(&"magnet_open"))
	if magnet_open and Input.is_action_pressed(&"magnet"):
		var pull := player.global_position - global_position
		pull.y = 0.0
		if pull.length() > 0.2:
			global_position += pull.normalized() * Config.MAGNET_SPEED * delta
			global_position.y = 0.4
	if global_position.distance_to(player.global_position) > Config.PICKUP_RANGE:
		return
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if kind == &"gun" and gun_id != &"" and weapon != null:
		var dropped: Dictionary = weapon.call(&"take_floor_gun", gun_id, rounds, amount)
		if not dropped.is_empty():
			var scene := get_tree().current_scene
			if scene != null and scene.has_method(&"spawn_floor_gun"):
				var spot := global_position + Vector3(2.2, 0.0, 0.0)
				scene.call(&"spawn_floor_gun", StringName(String(dropped["id"])), spot, String(dropped["rounds"]), int(dropped["reserve"]))
		queue_free()
		return
	if kind == &"box" and gun_id != &"" and weapon != null:
		weapon.call(&"add_special", gun_id, ammo_kind, amount)
		queue_free()
		return
	if gun_id != &"" and weapon != null:
		weapon.call(&"add_gun_ammo", gun_id, amount)
		queue_free()
		return
	if kind == &"shotgun":
		if weapon != null:
			weapon.call("equip_shotgun")
	elif kind == &"heal":
		player.call("heal", amount)
	elif kind == &"shell":
		if weapon != null:
			weapon.call("add_shells", amount)
			weapon.call("add_scrap", Config.SCRAP_PER_KILL)
	elif weapon != null:
		weapon.call("add_reserve", amount)
		weapon.call("add_scrap", Config.SCRAP_PER_KILL)
	queue_free()
