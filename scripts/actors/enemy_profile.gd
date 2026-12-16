## Тяжёлый, щит, гранатомётчик, подрывник и элита. Поведение задаёт строка каталога.
## У бегуна и стрелка свои скрипты, чтобы общий _die не выдал патроны дважды.
extends CharacterBody3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const GrenadeScript := preload("res://scripts/world/grenade.gd")
const Steer := preload("res://scripts/actors/steer.gd")
const Squad := preload("res://scripts/actors/squad.gd")
const Affix := preload("res://scripts/actors/affix.gd")

var kind: StringName = &"heavy"
var behavior: StringName = &"heavy"
var hp: int = 1
var speed: float = 2.0
var color: Color = Color.WHITE
var melee_damage: int = 25
var melee_range: float = 1.3
var melee_cooldown: float = 1.0
var bullet_pool: Node = null
var killed_by_ap: bool = false
var affixes: Array = []
var _max_hp: int = 1

var _melee_wait: float = 0.0
var _telegraph: float = 0.0
var _grenade_wait: float = 0.0
var _stagger: float = 0.0
var _knock: Vector3 = Vector3.ZERO
var _material: StandardMaterial3D
var _mark: MeshInstance3D
var _exploded: bool = false


func _ready() -> void:
	_max_hp = hp
	add_to_group(&"enemies")
	_grenade_wait = Config.GRENADE_INTERVAL
	_telegraph = 0.0
	collision_layer = Config.LAYER_ENEMY
	collision_mask = Config.MASK_MOVE
	motion_mode = MOTION_MODE_FLOATING
	_build_body()
	_spawn_cue()
	Affix.dress(self)
	Squad.attach(self)


func absorb_hit(amount: int, travel: Vector3, ricochets: int, armor_piercing: bool) -> void:
	if behavior == &"heavy" or behavior == &"elite":
		if not armor_piercing:
			amount = Config.HEAVY_RAW_DAMAGE
			if behavior == &"heavy":
				set_meta(&"blocked", true)
	if (behavior == &"shield" or behavior == &"elite") and Time.get_ticks_msec() >= int(get_meta(&"shield_until", 0)):
		var facing := -global_transform.basis.z
		var travel_dir := travel
		if travel_dir.length_squared() > 0.0001:
			travel_dir = travel_dir.normalized()
		# Лицо смотрит по -Z. Пуля в лицо летит навстречу, поэтому скалярное произведение отрицательное.
		if facing.dot(travel_dir) < -Config.SHIELD_BLOCK_DOT and ricochets <= 0:
			var blocks := int(get_meta(&"shield_blocks", 0)) + 1
			set_meta(&"shield_blocks", blocks)
			if has_meta(&"hit_raw"):
				remove_meta(&"hit_raw")
			if blocks < Config.SHIELD_BLOCK_HITS:
				return
			set_meta(&"shield_blocks", 0)
			set_meta(&"shield_until", Time.get_ticks_msec() + int(Config.SHIELD_OPEN_TIME * 1000.0))
	take_damage(maxi(1, amount))


func apply_raw_hit(from_position: Vector3) -> void:
	var away: Vector3 = global_position - from_position
	away.y = 0.0
	if away.length_squared() < Config.AIM_RAY_EPSILON:
		away = Vector3.FORWARD
	else:
		away = away.normalized()
	_knock = away * Config.RAW_KNOCKBACK
	_stagger = Config.RAW_STAGGER_TIME


func take_damage(amount: int) -> void:
	if hp <= 0:
		return
	amount = Affix.filter(self, amount)
	if amount <= 0:
		return
	hp -= amount
	if hp <= 0:
		_die()


func _physics_process(delta: float) -> void:
	if hp <= 0 or not _match_running():
		return
	Affix.tick(self, delta)
	if Affix.holds(self, delta):
		_lock_y()
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	if _avoid_grenade():
		_paint(false)
		return
	if _stagger > 0.0:
		_stagger -= delta
		velocity = _knock
		_knock = _knock.move_toward(Vector3.ZERO, Config.RAW_KNOCK_DECAY * delta)
		move_and_slide()
		_lock_y()
		return
	var offset := player.global_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	var direction := Vector3.FORWARD
	if distance > Config.AIM_RAY_EPSILON:
		direction = offset / distance
	if behavior == &"grenadier":
		_act_grenadier(delta, player, direction, distance)
	elif behavior == &"sapper":
		_act_sapper(delta, player, direction, distance)
	else:
		_act_melee(delta, player, direction, distance)
	move_and_slide()
	_lock_y()
	_paint(distance < melee_range * 2.0)


func _exit_tree() -> void:
	Squad.detach(self)


func _attack_key() -> StringName:
	match behavior:
		&"heavy":
			return &"heavy_stomp"
		&"shield":
			return &"shield_bash"
		&"elite":
			return &"elite_bash"
		&"grenadier":
			return &"grenade_lob"
		&"sapper":
			return &"sapper_blast"
		_:
			return &"heavy_stomp"


func _act_melee(delta: float, player: Node, direction: Vector3, distance: float) -> void:
	var dest := Squad.goal(self, player.global_position)
	var reach := melee_range
	if behavior == &"heavy":
		reach = Config.HEAVY_STOMP_RADIUS
	if _telegraph > 0.0:
		_telegraph -= delta
		velocity = Vector3.ZERO
		_face(direction)
		if _telegraph <= 0.0 and distance <= reach:
			player.call("take_damage", melee_damage, String(kind))
			_melee_wait = melee_cooldown
		return
	if distance > reach or not Squad.may_melee(self):
		var goal := Steer.move_target(self, dest)
		var step := goal - global_position
		step.y = 0.0
		if step.length() > Config.AIM_RAY_EPSILON:
			var around := step / step.length()
			velocity = Vector3(around.x, 0.0, around.z) * Steer.pace(get_tree(), speed)
			_face(around)
		else:
			velocity = Vector3.ZERO
		return
	velocity = Vector3.ZERO
	_face(direction)
	_melee_wait -= delta
	if _melee_wait <= 0.0:
		_telegraph = Config.attack_warn(_attack_key())
		_cue(float(Config.TELEGRAPHS[_attack_key()]["hz"]))


func _act_grenadier(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	if Squad.bound(self):
		var dest := Squad.goal(self, player.global_position)
		var to_post := dest - global_position
		to_post.y = 0.0
		if to_post.length() > 2.2 or not Squad.may_shoot(self):
			var goal := Steer.move_target(self, dest)
			var step := goal - global_position
			step.y = 0.0
			if step.length() > Config.AIM_RAY_EPSILON:
				var around := step / step.length()
				velocity = Vector3(around.x, 0.0, around.z) * Steer.pace(get_tree(), speed)
				_face(around)
			else:
				velocity = Vector3.ZERO
			return
		velocity = Vector3.ZERO
		_face(direction)
		_grenade_wait -= delta
		if _grenade_wait > Config.attack_warn(&"grenade_lob"):
			return
		_telegraph = _grenade_wait
		if _grenade_wait > 0.0:
			return
		_throw_at(Squad.strike(self, player.global_position))
		_grenade_wait = Config.GRENADE_INTERVAL
		return
	if distance > Config.SHOOTER_RANGE:
		var goal := Steer.move_target(self, player.global_position)
		var step := goal - global_position
		step.y = 0.0
		if step.length() > Config.AIM_RAY_EPSILON:
			var around := step / step.length()
			velocity = Vector3(around.x, 0.0, around.z) * Steer.pace(get_tree(), speed)
			_face(around)
		return
	velocity = Vector3.ZERO
	_face(direction)
	_grenade_wait -= delta
	if _grenade_wait > Config.attack_warn(&"grenade_lob"):
		return
	_telegraph = _grenade_wait
	if _grenade_wait > 0.0:
		return
	_throw(player)
	_grenade_wait = Config.GRENADE_INTERVAL


func _act_sapper(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	var cover: Node3D = null
	var goal := player.global_position
	if Squad.bound(self):
		cover = Squad.cover(self)
		goal = Squad.goal(self, cover.global_position if cover != null else player.global_position)
	else:
		cover = _nearest_cover()
		if cover != null and global_position.distance_to(cover.global_position) < distance:
			goal = cover.global_position
	var steered := Steer.move_target(self, goal)
	var to_goal := steered - global_position
	to_goal.y = 0.0
	if to_goal.length() > Config.SAPPER_BLAST_RANGE:
		velocity = to_goal.normalized() * Steer.pace(get_tree(), speed)
		_face(to_goal.normalized())
		return
	velocity = Vector3.ZERO
	_telegraph -= delta
	if _telegraph > 0.0:
		return
	_explode()


func _throw(player: Node3D) -> void:
	var lead := player.global_position
	if player is CharacterBody3D:
		var body := player as CharacterBody3D
		lead += Vector3(body.velocity.x, 0.0, body.velocity.z) * Config.SHOOTER_LEAD_TIME
	_throw_at(lead)


func _throw_at(lead: Vector3) -> void:
	var grenade := Node3D.new()
	grenade.set_script(GrenadeScript)
	var scene := get_tree().current_scene
	if scene == null:
		return
	scene.add_child(grenade)
	grenade.call("launch", global_position, lead)


func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null:
		effects.call("explode", global_position, self)
	_die()


func _avoid_grenade() -> bool:
	if get_tree().get_node_count_in_group(&"grenades") == 0:
		return false
	var away := Vector3.ZERO
	for node in get_tree().get_nodes_in_group(&"grenades"):
		var grenade := node as Node3D
		if grenade == null:
			continue
		var offset := global_position - grenade.global_position
		offset.y = 0.0
		if offset.length() > Config.BLAST_RADIUS or offset.length_squared() < Config.AIM_RAY_EPSILON:
			continue
		away += offset.normalized()
	if away.length_squared() < Config.AIM_RAY_EPSILON:
		return false
	velocity = away.normalized() * Steer.pace(get_tree(), speed)
	_face(away.normalized())
	move_and_slide()
	_lock_y()
	return true


func _nearest_cover() -> Node3D:
	var best: Node3D = null
	var best_distance := 8.0
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null:
			continue
		var distance := global_position.distance_to(cover.global_position)
		if distance < best_distance:
			best = cover
			best_distance = distance
	return best


func _die() -> void:
	Affix.on_death(self)
	if behavior == &"sapper" and not _exploded:
		_explode()
		return
	var scene := get_tree().current_scene
	if scene != null and scene.has_method(&"drop_kill_ammo"):
		scene.call("drop_kill_ammo", global_position, self)
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call("enemy_died")
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"enemy_killed", kind, global_position, killed_by_ap)
	queue_free()


func _paint(warning: bool) -> void:
	if _material == null:
		return
	var open := Time.get_ticks_msec() < int(get_meta(&"shield_until", 0))
	var shown := color.lightened(0.45) if warning or _telegraph > 0.0 or open else color
	if _telegraph > 0.0 and str(Config.TELEGRAPHS[_attack_key()].get("visual", &"")) == "floor":
		shown = Config.TELEGRAPH_FLOOR
	_material.albedo_color = shown
	_material.emission = shown
	var energy := Config.ENEMY_EMISSION_ENERGY
	if behavior == &"medic" or behavior == &"sapper":
		energy += sin(float(Time.get_ticks_msec()) * 0.008) * 0.9
	_material.emission_energy_multiplier = energy
	if _mark != null:
		_mark.visible = _telegraph > 0.0 and str(Config.TELEGRAPHS[_attack_key()].get("visual", &"")) == "floor"
	Affix.apply_flash(self, _material)


func _caption(text: String) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 28
	label.outline_size = 6
	label.modulate = Color(0.9, 0.95, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.0, Config.ENEMY_HEIGHT * 0.85, 0.0)
	add_child(label)


func _face(direction: Vector3) -> void:
	var aim := global_position + direction
	aim.y = global_position.y
	if global_position.distance_squared_to(aim) < Config.AIM_RAY_EPSILON:
		return
	look_at(aim, Vector3.UP)


func _lock_y() -> void:
	Steer.unstick(self)
	Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)


func _build_body() -> void:
	var shape_node := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = Config.ENEMY_RADIUS
	shape.height = Config.ENEMY_HEIGHT
	shape_node.shape = shape
	add_child(shape_node)
	var material := StandardMaterial3D.new()
	_material = material
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = Config.ENEMY_EMISSION_ENERGY
	var mesh_node := MeshInstance3D.new()
	if behavior == &"shield" or behavior == &"elite":
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.9, 1.3, 0.45)
		mesh_node.mesh = mesh
		_caption("щит спереди")
	elif behavior == &"heavy":
		var heavy_mesh := BoxMesh.new()
		heavy_mesh.size = Vector3(0.8, 1.5, 0.8)
		mesh_node.mesh = heavy_mesh
		_caption("сырые пули слабые")
	else:
		var mesh := CapsuleMesh.new()
		mesh.radius = Config.ENEMY_RADIUS
		mesh.height = Config.ENEMY_HEIGHT
		mesh_node.mesh = mesh
	mesh_node.material_override = material
	add_child(mesh_node)
	_dress_shape(mesh_node)
	_mark = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.1
	disc.bottom_radius = 1.1
	disc.height = 0.04
	_mark.mesh = disc
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = Config.TELEGRAPH_FLOOR
	disc_mat.emission_enabled = true
	disc_mat.emission = Config.TELEGRAPH_FLOOR
	disc_mat.emission_energy_multiplier = 3.2
	_mark.material_override = disc_mat
	_mark.position = Vector3(0.0, -0.55, 0.0)
	_mark.visible = false
	add_child(_mark)


func _dress_shape(body_mesh: MeshInstance3D) -> void:
	var material := _material
	if behavior == &"elite":
		var cap := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.28
		ball.height = 0.56
		cap.mesh = ball
		cap.material_override = material
		cap.position = Vector3(0.0, 0.85, 0.0)
		add_child(cap)
	elif behavior == &"grenadier":
		var ball_node := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.22
		ball.height = 0.44
		ball_node.mesh = ball
		ball_node.material_override = material
		ball_node.position = Vector3(0.0, 0.15, -0.45)
		add_child(ball_node)
	elif behavior == &"medic":
		var ball_node := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.18
		ball.height = 0.36
		ball_node.mesh = ball
		ball_node.material_override = material
		ball_node.position = Vector3(0.0, 0.95, 0.0)
		add_child(ball_node)
	elif behavior == &"sapper":
		var pack := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.45, 0.35, 0.28)
		pack.mesh = box
		pack.material_override = material
		pack.position = Vector3(0.0, 0.2, 0.4)
		add_child(pack)
	elif behavior == &"saboteur":
		body_mesh.scale = Vector3(1.15, 0.55, 1.15)


func _spawn_cue() -> void:
	_cue(float(Config.SPAWN_HZ.get(behavior, 120.0)))


func _cue(hz: float) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"cue", hz)


func _match_running() -> bool:
	return RunState.is_running(get_tree())
