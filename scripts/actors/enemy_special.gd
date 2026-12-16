## Шесть поздних врагов. Форма и цвет задаёт поведение, опасный удар сначала показывает цель.
extends CharacterBody3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const Steer := preload("res://scripts/actors/steer.gd")
const Affix := preload("res://scripts/actors/affix.gd")
const ChargeScript := preload("res://scripts/world/charge.gd")

var kind: StringName = &"swarm"
var behavior: StringName = &"swarm"
var hp: int = 1
var speed: float = 3.0
var color: Color = Color.WHITE
var melee_damage: int = 8
var melee_range: float = 1.1
var melee_cooldown: float = 0.8
var bullet_pool: Node = null
var killed_by_ap: bool = false
var affixes: Array = []

var _max_hp: int = 1
var _wait: float = 0.0
var _wind: float = 0.0
var _dash: float = 0.0
var _aim: Vector3 = Vector3.FORWARD
var _laser: MeshInstance3D
var _portal: MeshInstance3D
var _portal_left: float = 0.0
var _hurt_player: bool = false
var _material: StandardMaterial3D
var _stagger: float = 0.0
var _knock: Vector3 = Vector3.ZERO


func _ready() -> void:
	add_to_group(&"enemies")
	_max_hp = hp
	_wait = 0.6
	collision_layer = Config.LAYER_ENEMY
	collision_mask = Config.MASK_MOVE
	motion_mode = MOTION_MODE_FLOATING
	_build_body()
	Affix.dress(self)


func take_damage(amount: int) -> void:
	if hp <= 0:
		return
	amount = Affix.filter(self, amount)
	if amount <= 0:
		return
	hp -= amount
	if hp <= 0:
		_die()


func apply_raw_hit(from_position: Vector3) -> void:
	var away := global_position - from_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.FORWARD
	_knock = away.normalized() * Config.RAW_KNOCKBACK
	_stagger = Config.RAW_STAGGER_TIME


func _physics_process(delta: float) -> void:
	if hp <= 0 or not RunState.is_running(get_tree()):
		return
	Affix.tick(self, delta)
	if Affix.holds(self, delta):
		_lock_y()
		return
	if _stagger > 0.0:
		_stagger -= delta
		velocity = _knock
		_knock = _knock.move_toward(Vector3.ZERO, Config.RAW_KNOCK_DECAY * delta)
		move_and_slide()
		_lock_y()
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	match behavior:
		&"sniper":
			_sniper(delta, player)
		&"charger":
			_charger(delta, player)
		&"medic":
			_medic(delta, player)
		&"summoner":
			_summoner(delta, player)
		&"saboteur":
			_saboteur(delta, player)
		_:
			_swarm(delta, player)
	move_and_slide()
	_lock_y()


func _sniper(delta: float, player: Node3D) -> void:
	var offset := _flat(player)
	var distance := offset.length()
	_face(offset)
	if _wind > 0.0:
		_wind -= delta
		_show_laser(player.global_position, true)
		if _wind <= 0.0:
			_show_laser(player.global_position, false)
			_fire(_aim)
		velocity = Vector3.ZERO
		return
	if distance > Config.SNIPER_RANGE:
		velocity = Steer.pace(get_tree(), speed) * _dir(offset)
		return
	velocity = Vector3.ZERO
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 2.2
	_aim = _dir(offset)
	_wind = Config.SNIPER_LASER
	_show_laser(player.global_position, true)


func _charger(delta: float, player: Node3D) -> void:
	var offset := _flat(player)
	if _dash > 0.0:
		_dash -= delta
		velocity = _aim * Config.CHARGER_DASH
		if not _hurt_player and global_position.distance_to(player.global_position) < 1.15:
			_hurt_player = true
			player.call(&"take_damage", Config.CHARGER_HIT, "рывок")
		return
	if _wind > 0.0:
		_wind -= delta
		_paint(true)
		velocity = Vector3.ZERO
		if _wind <= 0.0:
			_dash = 0.38
			_hurt_player = false
			_paint(false)
		return
	_face(offset)
	if offset.length() < 7.0:
		_aim = _dir(offset)
		_wind = Config.CHARGER_WIND
		velocity = Vector3.ZERO
		return
	velocity = Steer.pace(get_tree(), speed) * _step(player)


func _swarm(delta: float, player: Node3D) -> void:
	var offset := _flat(player)
	_face(offset)
	if offset.length() <= melee_range:
		velocity = Vector3.ZERO
		_wait -= delta
		if _wait <= 0.0:
			_wait = melee_cooldown
			player.call(&"take_damage", melee_damage, "рой")
		return
	var step := Steer.move_target(self, player.global_position) - global_position
	step.y = 0.0
	velocity = Vector3.ZERO if step.length_squared() < 0.01 else Steer.pace(get_tree(), speed) * step.normalized()


func _medic(delta: float, player: Node3D) -> void:
	var offset := _flat(player)
	_face(offset)
	if offset.length() < 6.0:
		velocity = -_dir(offset) * Steer.pace(get_tree(), speed)
	else:
		velocity = Steer.pace(get_tree(), speed) * _step(player) * 0.6
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = Config.MEDIC_INTERVAL
	var healed: Array[Node3D] = []
	var first := _wounded(self)
	if first == null:
		return
	_heal(first)
	healed.append(first)
	for _link: int in 2:
		var origin := healed[healed.size() - 1]
		var next := _wounded(origin)
		if next == null or healed.has(next):
			break
		if healed.back().global_position.distance_to(next.global_position) > Config.MEDIC_CHAIN:
			break
		_heal(next)
		healed.append(next)


func _summoner(delta: float, player: Node3D) -> void:
	var offset := _flat(player)
	_face(offset)
	velocity = Vector3.ZERO if offset.length() < 8.0 else Steer.pace(get_tree(), speed) * _step(player)
	if _portal_left > 0.0:
		_portal_left -= delta
		if _portal != null:
			_portal.scale = Vector3.ONE * (1.0 - _portal_left / Config.SUMMON_PORTAL)
		if _portal_left <= 0.0:
			_drop_portal()
		return
	_wait -= delta
	if _wait > 0.0 or offset.length() > 16.0:
		return
	_wait = Config.SUMMON_INTERVAL
	_open_portal(global_position + _dir(offset) * 2.2)


func _saboteur(delta: float, player: Node3D) -> void:
	var cover := _free_cover()
	var goal := player.global_position if cover == null else cover.global_position
	var offset := goal - global_position
	offset.y = 0.0
	_face(offset)
	if cover != null and offset.length() < 1.5:
		velocity = Vector3.ZERO
		_plant(cover.global_position)
		cover.set_meta(&"charged", true)
		_wait = 1.4
		return
	if offset.length() < 1.3 and cover == null:
		velocity = Vector3.ZERO
		_wait -= delta
		if _wait <= 0.0:
			_plant(global_position)
			_wait = 2.0
		return
	velocity = Steer.pace(get_tree(), speed) * _dir(offset)


func _exit_tree() -> void:
	_drop_fx()


func _drop_fx() -> void:
	if _laser != null:
		_laser.queue_free()
		_laser = null
	if _portal != null:
		_portal.queue_free()
		_portal = null


func _die() -> void:
	_drop_fx()
	Affix.on_death(self)
	var scene := get_tree().current_scene
	if scene != null and scene.has_method(&"drop_kill_ammo"):
		scene.call(&"drop_kill_ammo", global_position, self)
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call(&"enemy_died")
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"enemy_killed", kind, global_position, killed_by_ap)
	queue_free()


func _fire(direction: Vector3) -> void:
	if bullet_pool == null or direction.length_squared() < 0.01:
		return
	var bullet := bullet_pool.call(&"acquire") as Node
	if bullet == null:
		return
	var origin := global_position + direction * 0.6
	origin.y = Config.BULLET_HEIGHT
	bullet.call(&"launch", direction, origin, false, Config.SNIPER_DAMAGE, false, 36.0)


func _show_laser(target: Vector3, show: bool) -> void:
	if _laser == null:
		_laser = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.05, 0.05, 1.0)
		_laser.mesh = box
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(1.0, 0.15, 0.15)
		material.emission_enabled = true
		material.emission = Color(1.0, 0.2, 0.15)
		_laser.material_override = material
		get_tree().current_scene.add_child(_laser)
	_laser.visible = show
	if not show:
		return
	var from := global_position
	from.y = 0.9
	var to := target
	to.y = 0.9
	var length := maxf(from.distance_to(to), 0.4)
	_laser.global_position = (from + to) * 0.5
	_laser.look_at(to, Vector3.UP)
	_laser.scale = Vector3(1.0, 1.0, length)


func _open_portal(at: Vector3) -> void:
	if _portal != null:
		_portal.queue_free()
	_portal = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.25
	torus.outer_radius = 0.55
	_portal.mesh = torus
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.65, 0.3, 0.95)
	material.emission_enabled = true
	material.emission = Color(0.7, 0.25, 1.0)
	_portal.material_override = material
	at.y = 0.4
	get_tree().current_scene.add_child(_portal)
	_portal.global_position = at
	_portal_left = Config.SUMMON_PORTAL


func _drop_portal() -> void:
	if _portal == null:
		return
	var at := _portal.global_position
	_portal.queue_free()
	_portal = null
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		at.y = 0.35
		waves.call(&"spawn_extra", "swarm", at)


func _plant(at: Vector3) -> void:
	var mark := Node3D.new()
	mark.set_script(ChargeScript)
	at.y = 0.35
	get_tree().current_scene.add_child(mark)
	mark.global_position = at


func _heal(target: Node3D) -> void:
	var hp_now := int(target.get("hp"))
	var cap := hp_now
	if target.has_meta(&"affix"):
		cap = int(target.get_meta(&"affix").get("max_hp", hp_now))
	elif "_max_hp" in target:
		cap = int(target.get("_max_hp"))
	target.set("hp", mini(cap, hp_now + Config.MEDIC_HEAL))


func _wounded(from: Node3D) -> Node3D:
	var best: Node3D = null
	var score := 8.0
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy == null or enemy == self:
			continue
		if int(enemy.get("hp")) <= 0:
			continue
		var cap := int(enemy.get("hp"))
		if "_max_hp" in enemy:
			cap = int(enemy.get("_max_hp"))
		if int(enemy.get("hp")) >= cap:
			continue
		var distance := from.global_position.distance_to(enemy.global_position)
		if distance < score:
			score = distance
			best = enemy
	return best


func _free_cover() -> Node3D:
	var best: Node3D = null
	var score := 12.0
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null or cover.has_meta(&"charged"):
			continue
		var distance := global_position.distance_to(cover.global_position)
		if distance < score:
			score = distance
			best = cover
	return best


func _build_body() -> void:
	var radius := Config.ENEMY_RADIUS
	var height := Config.ENEMY_HEIGHT
	if behavior == &"swarm":
		# Пуля летит на высоте 0,8. Низкий шар до неё не достаёт, поэтому стойка выше видимого тела.
		radius = 0.32
		height = 1.2
	elif behavior == &"sniper":
		radius = 0.22
		height = 1.8
	elif behavior == &"charger":
		radius = 0.48
		height = 0.9
	var shape_node := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	shape_node.shape = shape
	if behavior == &"swarm":
		shape_node.position.y = 0.46
	add_child(shape_node)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = Config.ENEMY_EMISSION_ENERGY
	_material = material
	var mesh_node := MeshInstance3D.new()
	if behavior == &"swarm":
		var ball := SphereMesh.new()
		ball.radius = 0.22
		ball.height = 0.44
		mesh_node.mesh = ball
		var tag := Label3D.new()
		tag.text = "рой"
		tag.font_size = 28
		tag.outline_size = 6
		tag.modulate = Color(0.7, 1.0, 0.45)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.position = Vector3(0.0, 0.55, 0.0)
		add_child(tag)
	elif behavior == &"summoner":
		var box := BoxMesh.new()
		box.size = Vector3(0.55, 1.5, 0.55)
		mesh_node.mesh = box
	else:
		var body_mesh := CapsuleMesh.new()
		body_mesh.radius = radius
		body_mesh.height = height
		mesh_node.mesh = body_mesh
	mesh_node.material_override = material
	add_child(mesh_node)


func _paint(wind: bool) -> void:
	if _material == null:
		return
	var tint := Color(1.0, 0.85, 0.4) if wind else color
	_material.albedo_color = tint
	_material.emission = tint


func _flat(player: Node3D) -> Vector3:
	var offset := player.global_position - global_position
	offset.y = 0.0
	return offset


func _dir(offset: Vector3) -> Vector3:
	if offset.length_squared() < 0.01:
		return Vector3.FORWARD
	return offset.normalized()


func _step(player: Node3D) -> Vector3:
	var goal := Steer.move_target(self, player.global_position) - global_position
	goal.y = 0.0
	if goal.length_squared() < 0.01:
		return Vector3.ZERO
	return goal.normalized()


func _face(direction: Vector3) -> void:
	if direction.length_squared() < 0.01:
		return
	look_at(global_position + direction, Vector3.UP)


func _lock_y() -> void:
	Steer.unstick(self)
	var height := 0.28 if behavior == &"swarm" else Config.ENEMY_HEIGHT * 0.5
	Steer.keep_height(self, height)
