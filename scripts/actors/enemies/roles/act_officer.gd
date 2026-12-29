## Офицер: аура для рядовых рядом, слабые очереди, отход если игрок близко, без удара в упор.
## enemy_profile.gd (общий каркас ролей) зовёт run, build_body и dress_shape. Числа ауры и очереди — config.gd. extends RefCounted.
## Док: docs/ENEMIES.md

extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает enemy_silhouette.gd (силуэт тела).
const EnemySilhouette := preload("res://scripts/actors/enemies/core/enemy_silhouette.gd")


## Кадр офицера: показ ауры, отход вблизи, перезарядка, очередь, замах или пост.
func run(
	body: CharacterBody3D,
	delta: float,
	player: Node3D,
	direction: Vector3,
	distance: float,
) -> void:
	body.note_seen(player, direction)
	if body.aura_mark != null:
		body.aura_mark.visible = true
	if distance < Config.OFFICER_CLOSE:
		body.gun_left = 0
		body.telegraph = 0.0
		body.walk_post(player)
		return
	if body.gun_reload > 0.0:
		body.gun_reload -= Steer.cool_delta(body, delta)
		body.velocity = Vector3.ZERO
		return
	if body.gun_left > 0:
		body.gun_gap -= delta
		body.velocity = Vector3.ZERO
		body.face(direction)
		if body.gun_gap <= 0.0:
			body.gun_shot(Config.OFFICER_DAMAGE, 0.05)
			body.gun_left -= 1
			body.gun_gap = 0.2
			if body.gun_left <= 0:
				body.gun_reload = Config.OFFICER_WAIT
		return
	if body.telegraph > 0.0:
		body.telegraph -= delta
		body.velocity = Vector3.ZERO
		body.face(direction)
		if body.telegraph <= 0.0:
			body.gun_left = Config.OFFICER_BURST
			body.gun_gap = 0.0
		return
	if not body.at_post(player, 2.0) or not Steer.sees(body, player.global_position):
		body.walk_post(player)
		return
	body.velocity = Vector3.ZERO
	body.face(direction)
	body.gun_wait_ready(delta, &"officer_burst")


## Собирает капсулу, сетку по роли, круги удара и падения, кольцо ауры офицера.
func build_body(body: CharacterBody3D) -> void:
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = Config.body_radius(body.kind)
	shape.height = Config.ENEMY_HEIGHT
	shape_node.shape = shape
	body.add_child(shape_node)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	body.material = material
	material.albedo_color = body.color
	material.emission_enabled = true
	material.emission = body.color
	material.emission_energy_multiplier = Config.ENEMY_EMISSION_ENERGY
	var mesh_node: MeshInstance3D = MeshInstance3D.new()
	if body.behavior == &"shield" or body.behavior == &"elite" or body.behavior == &"officer":
		var mesh: BoxMesh = BoxMesh.new()
		mesh.size = Vector3(0.9, 1.3, 0.45)
		mesh_node.mesh = mesh
	elif body.behavior == &"heavy":
		var heavy_mesh: BoxMesh = BoxMesh.new()
		heavy_mesh.size = Vector3(0.8, 1.5, 0.8)
		mesh_node.mesh = heavy_mesh
	else:
		var mesh: CapsuleMesh = CapsuleMesh.new()
		mesh.radius = Config.body_radius(body.kind)
		mesh.height = Config.ENEMY_HEIGHT
		mesh_node.mesh = mesh
	mesh_node.material_override = material
	body.add_child(mesh_node)
	EnemySilhouette.attach(mesh_node, body.color)
	dress_shape(body, mesh_node)
	body.mark = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 1.1
	disc.bottom_radius = 1.1
	disc.height = 0.04
	body.mark.mesh = disc
	var disc_mat: StandardMaterial3D = StandardMaterial3D.new()
	disc_mat.albedo_color = Config.TELEGRAPH_FLOOR
	disc_mat.emission_enabled = true
	disc_mat.emission = Config.TELEGRAPH_FLOOR
	disc_mat.emission_energy_multiplier = 3.2
	body.mark.material_override = disc_mat
	body.mark.position = Vector3(0.0, -0.55, 0.0)
	body.mark.visible = false
	body.mark.set_meta(&"fog_keep", true)
	body.mark.name = "Line"
	body.add_child(body.mark)
	body.fall_mark = MeshInstance3D.new()
	var fall_disc: CylinderMesh = CylinderMesh.new()
	fall_disc.top_radius = 1.1
	fall_disc.bottom_radius = 1.1
	fall_disc.height = 0.04
	body.fall_mark.mesh = fall_disc
	var fall_mat: StandardMaterial3D = StandardMaterial3D.new()
	fall_mat.albedo_color = Config.TELEGRAPH_FLOOR
	fall_mat.emission_enabled = true
	fall_mat.emission = Config.TELEGRAPH_FLOOR
	fall_mat.emission_energy_multiplier = 3.6
	body.fall_mark.material_override = fall_mat
	body.fall_mark.visible = false
	body.fall_mark.top_level = true
	body.fall_mark.set_meta(&"fog_keep", true)
	body.fall_mark.name = "Line"
	body.add_child(body.fall_mark)
	if body.behavior == &"officer":
		body.aura_mark = MeshInstance3D.new()
		var ring: CylinderMesh = CylinderMesh.new()
		ring.top_radius = Config.OFFICER_AURA
		ring.bottom_radius = Config.OFFICER_AURA
		ring.height = 0.04
		body.aura_mark.mesh = ring
		var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
		ring_mat.albedo_color = Color(0.95, 0.82, 0.25, 0.35)
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.emission_enabled = true
		ring_mat.emission = Color(0.95, 0.75, 0.2)
		body.aura_mark.material_override = ring_mat
		body.aura_mark.position = Vector3(0.0, -0.62, 0.0)
		body.add_child(body.aura_mark)


## Добавляет отличительную деталь сетки: шлем ветерана, шар гранатомётчика, шар медика, ранец подрывника, приплюснутый диверсант.
func dress_shape(body: CharacterBody3D, body_mesh: MeshInstance3D) -> void:
	var material: StandardMaterial3D = body.material
	if body.behavior == &"elite":
		var cap: MeshInstance3D = MeshInstance3D.new()
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = 0.28
		ball.height = 0.56
		cap.mesh = ball
		cap.material_override = material
		cap.position = Vector3(0.0, 0.85, 0.0)
		body.add_child(cap)
	elif body.behavior == &"grenadier":
		var ball_node: MeshInstance3D = MeshInstance3D.new()
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = 0.22
		ball.height = 0.44
		ball_node.mesh = ball
		ball_node.material_override = material
		ball_node.position = Vector3(0.0, 0.15, -0.45)
		body.add_child(ball_node)
	elif body.behavior == &"medic":
		var ball_node: MeshInstance3D = MeshInstance3D.new()
		var ball: SphereMesh = SphereMesh.new()
		ball.radius = 0.18
		ball.height = 0.36
		ball_node.mesh = ball
		ball_node.material_override = material
		ball_node.position = Vector3(0.0, 0.95, 0.0)
		body.add_child(ball_node)
	elif body.behavior == &"sapper":
		var pack: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.45, 0.35, 0.28)
		pack.mesh = box
		pack.material_override = material
		pack.position = Vector3(0.0, 0.2, 0.4)
		body.add_child(pack)
	elif body.behavior == &"saboteur":
		body_mesh.scale = Vector3(1.15, 0.55, 1.15)
