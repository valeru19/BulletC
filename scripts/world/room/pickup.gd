## Коробка или ствол на полу. kind задаётся до add_child: патроны нужного ствола, спецзапас, подбор
## оружия, аптечка, броня. У ствола на полу едут его обвесы.
## Не тумба награды (pedestal) и не ящик осады (siege_crate). Ставит room_loot.
## Док: docs/DESIGN_BIBLE.md › 4. Патроны
extends Node3D

const Config := preload("res://scripts/data/config.gd")
const Relics := preload("res://scripts/data/relics.gd")

var kind: StringName = &"ammo"
var amount: int = 0
var life: float = 0.0
var gun_id: StringName = &""
var rounds: String = ""
var ammo_kind: StringName = &"ap"
var ap_count: int = 0
var fire_count: int = 0
var shrap_count: int = 0
## Обвесы ствола на полу. Пустой список — ствол без обвесов.
var attachments: Array = []
## Средства за подбор патронов с трупа. Ноль — эта коробка Средств не даёт.
var scrap_pay: int = 0
var _held: bool = false
var _passed: bool = false


## Собирает коробку: размер и цвет по тому, что внутри.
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


## Размер коробки по виду содержимого.
func _mesh_size() -> Vector3:
	if kind == &"shell":
		return Vector3(0.16, 0.12, 0.42)
	if kind == &"shotgun":
		return Vector3(0.7, 0.18, 0.22)
	if kind == &"heal" or kind == &"kit" or kind == &"armor" or kind == &"stim":
		return Vector3(0.32, 0.32, 0.32)
	return Vector3(0.28, 0.18, 0.28)


## Цвет коробки. Ствол красится в свой цвет.
func _mesh_color() -> Color:
	if kind == &"box":
		return _gun_color()
	if gun_id != &"" and gun_id != &"rifle" and gun_id != &"shotgun":
		return Relics.gun(gun_id).get("color", Config.BULLET_COLOR)
	if kind == &"heal":
		return Color(0.3, 0.9, 0.45)
	if kind == &"kit":
		return Color(0.2, 0.78, 0.42)
	if kind == &"armor":
		return Color(0.42, 0.72, 0.95)
	if kind == &"stim":
		return Color(0.95, 0.55, 0.2)
	if kind == &"shotgun":
		return Config.SHOTGUN_COLOR
	if kind == &"shell":
		return Config.SHELL_COLOR
	return Config.BULLET_COLOR


## Цвет ствола, который лежит в коробке.
func _gun_color() -> Color:
	if gun_id == &"rifle":
		return Config.RIFLE_COLOR
	if gun_id == &"shotgun":
		return Config.SHOTGUN_COLOR
	return Relics.gun(gun_id).get("color", Config.BULLET_COLOR)


## Подбирает коробку, когда игрок наступил, и крутит её.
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
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if global_position.distance_to(player.global_position) > Config.PICKUP_RANGE:
		if weapon != null and (_held or _passed):
			weapon.call(&"close_offer")
		_held = false
		_passed = false
		return
	if weapon != null and bool(weapon.call(&"offer_waiting")) and not _held:
		return
	if _held and weapon != null:
		if bool(weapon.call(&"offer_waiting")):
			return
		if bool(weapon.call(&"offer_took")):
			queue_free()
			return
		_held = false
		_passed = true
		return
	if kind == &"gun" and gun_id != &"" and weapon != null:
		if _held:
			if bool(weapon.call(&"offer_waiting")):
				return
			if bool(weapon.call(&"offer_took")):
				queue_free()
			return
		if not Input.is_action_just_pressed(&"interact"):
			return
		var answer := String(
			weapon.call(
				&"try_take_gun",
				gun_id,
				rounds,
				amount,
				ap_count,
				fire_count,
				0,
				shrap_count,
				attachments,
			)
		)
		if answer == "taken":
			queue_free()
		elif answer == "wait":
			_held = true
		return
	if kind == &"box" and gun_id != &"" and weapon != null:
		weapon.call(&"add_special", gun_id, ammo_kind, amount)
		queue_free()
		return
	if gun_id != &"" and weapon != null:
		weapon.call(&"add_gun_ammo", gun_id, amount)
		_pay_scrap(weapon)
		queue_free()
		return
	if kind == &"shotgun":
		if weapon != null:
			if not Input.is_action_just_pressed(&"interact") and not _held:
				return
			var answer := String(weapon.call(&"equip_shotgun"))
			if answer == "wait":
				_held = true
				return
			if answer != "taken":
				return
	elif kind == &"heal":
		player.call("heal", amount)
	elif kind == &"armor":
		if int(player.call(&"add_armor", amount)) <= 0:
			return
	elif kind == &"kit":
		if not Input.is_action_just_pressed(&"interact"):
			return
		var board := get_tree().get_first_node_in_group(&"loadout")
		if board == null or not bool(board.call(&"add_kit")):
			return
	elif kind == &"stim":
		var board_s := get_tree().get_first_node_in_group(&"loadout")
		if board_s == null or not bool(board_s.call(&"take_stim")):
			return
	elif kind == &"grenade":
		player.set(&"grenades", int(player.get(&"grenades")) + amount)
	elif kind == &"shell":
		if weapon != null:
			weapon.call("add_shells", amount)
			_pay_scrap(weapon)
	elif weapon != null:
		weapon.call("add_reserve", amount)
		_pay_scrap(weapon)
	queue_free()


## Кладёт Средства за эту коробку. В «Осаде» касса идёт с смерти тела, не с подбора.
func _pay_scrap(weapon: Node) -> void:
	if scrap_pay <= 0 or weapon == null or _siege():
		return
	weapon.call(&"add_scrap", scrap_pay)


## В осаде Средства только с трупов, не с патронов.
func _siege() -> bool:
	var siege := get_tree().get_first_node_in_group(&"siege")
	return siege != null and bool(siege.call(&"active"))
