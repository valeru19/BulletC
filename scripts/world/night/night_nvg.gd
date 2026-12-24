## ПНВ-флаги по видам, ослепление (+1,5 с / +2,5 с), разброс прицела 0,18/0,32.
## Вызывает владелец из своего тика. Ссылка на ночь — n.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")


func nvg_dots(n: Node, body: Node3D) -> void:
	var lamp: Light3D = body.get_node_or_null("IrLight") as Light3D
	if lamp != null:
		lamp.visible = false
	var on: bool = n.active() and not n.room_lit and Catalog.nvg(n._kind(body))
	var hold: Node3D = body.get_node_or_null("NvgDots") as Node3D
	if not on:
		if hold != null:
			hold.visible = false
		return
	if hold == null:
		hold = Node3D.new()
		hold.name = "NvgDots"
		body.add_child(hold)
		var swarm: bool = n._kind(body) == &"swarm"
		var y: float = 0.14 if swarm else 0.52
		var z: float = -0.16 if swarm else -0.22
		var x: float = 0.05 if swarm else 0.07
		for index: int in 2:
			var dot: MeshInstance3D = MeshInstance3D.new()
			dot.set_meta(&"night_keep", true)
			var ball: SphereMesh = SphereMesh.new()
			ball.radius = Config.NVG_DOT_RADIUS
			ball.height = Config.NVG_DOT_RADIUS * 2.0
			dot.mesh = ball
			var mat: StandardMaterial3D = StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Config.NVG_DOT_COLOR
			mat.emission_enabled = true
			mat.emission = Config.NVG_DOT_COLOR
			mat.emission_energy_multiplier = 1.1
			dot.material_override = mat
			dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dot.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			var side: float = -1.0 if index == 0 else 1.0
			dot.position = Vector3(side * x, y, z)
			hold.add_child(dot)
	hold.visible = true


func apply_blind(n: Node, body: Node3D, player: Node3D) -> void:
	if player == null:
		return
	if not n._player_beam_on(player, body.global_position) or not facing_us(body, player):
		return
	var extra: float = Config.BLIND_NVG if Catalog.nvg(n._kind(body)) else Config.BLIND_PLAIN
	n._blind[Steer.nid(body)] = extra


func age_blind(n: Node, delta: float) -> void:
	var drop: Array[int] = []
	for id: Variant in n._blind.keys():
		var left: float = float(n._blind[id]) - delta
		if left <= 0.0:
			drop.append(int(id))
		else:
			n._blind[id] = left
	for id: int in drop:
		n._blind.erase(id)


func aim_error(n: Node, body: Node3D) -> float:
	var left: float = float(n._blind.get(Steer.nid(body), 0.0))
	if left <= 0.0:
		return 0.0
	if Catalog.nvg(n._kind(body)):
		return Config.BLIND_SPREAD_NVG
	return Config.BLIND_SPREAD


func facing_us(body: Node3D, player: Node3D) -> bool:
	var to_player: Vector3 = player.global_position - body.global_position
	to_player.y = 0.0
	var face: Vector3 = -body.global_transform.basis.z
	face.y = 0.0
	if to_player.length_squared() < 0.01 or face.length_squared() < 0.01:
		return false
	return face.normalized().dot(to_player.normalized()) > 0.35


func mark(n: Node, body: Node3D, on: bool) -> void:
	var mark_mesh: MeshInstance3D = body.get_node_or_null("DetectMark") as MeshInstance3D
	if mark_mesh == null:
		mark_mesh = MeshInstance3D.new()
		mark_mesh.name = "DetectMark"
		mark_mesh.set_meta(&"night_keep", true)
		var mesh: PrismMesh = PrismMesh.new()
		mesh.size = Vector3(0.28, 0.22, 0.28)
		mark_mesh.mesh = mesh
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.95, 0.2, 0.15)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mark_mesh.material_override = mat
		mark_mesh.position = Vector3(0.0, Config.ENEMY_HEIGHT * 0.5 + 0.45, 0.0)
		body.add_child(mark_mesh)
	mark_mesh.visible = on
