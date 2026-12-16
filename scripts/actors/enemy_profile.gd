## Тяжёлый, щит, гранатомётчик, подрывник и элита. Поведение задаёт строка каталога.
## У бегуна и стрелка свои скрипты, чтобы общий _die не выдал патроны дважды.
extends CharacterBody3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const GrenadeScript := preload("res://scripts/world/grenade.gd")
const Steer := preload("res://scripts/actors/steer.gd")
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
var _exploded: bool = false


func _ready() -> void:
	_max_hp = hp
	add_to_group(&"enemies")
	_grenade_wait = Config.GRENADE_INTERVAL
	_telegraph = Config.TELEGRAPH_TIME
	collision_layer = Config.LAYER_ENEMY
	collision_mask = Config.MASK_MOVE
	motion_mode = MOTION_MODE_FLOATING
	_build_body()
	Affix.dress(self)


func absorb_hit(amount: int, travel: Vector3, ricochets: int, armor_piercing: bool) -> void:
	if behavior == &"heavy" or behavior == &"elite":
		if not armor_piercing:
			amount = Config.HEAVY_RAW_DAMAGE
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


func _act_melee(delta: float, player: Node, direction: Vector3, distance: float) -> void:
	if distance > melee_range:
		var goal := Steer.move_target(self, player.global_position)
		var step := goal - global_position
		step.y = 0.0
		if step.length() > Config.AIM_RAY_EPSILON:
			var around := step / step.length()
			velocity = Vector3(around.x, 0.0, around.z) * Steer.pace(get_tree(), speed)
			_face(around)
		_telegraph = Config.TELEGRAPH_TIME
		return
	velocity = Vector3.ZERO
	_face(direction)
	_telegraph -= delta
	if _telegraph > 0.0:
		return
	_melee_wait -= delta
	if _melee_wait > 0.0:
		return
	player.call("take_damage", melee_damage, String(kind))
	_melee_wait = melee_cooldown
	_telegraph = Config.TELEGRAPH_TIME


func _act_grenadier(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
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
	if _grenade_wait > Config.GRENADE_WARN:
		return
	_telegraph = _grenade_wait
	if _grenade_wait > 0.0:
		return
	_throw(player)
	_grenade_wait = Config.GRENADE_INTERVAL


func _act_sapper(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	var cover := _nearest_cover()
	var goal := player.global_position
	if cover != null and global_position.distance_to(cover.global_position) < distance:
		goal = cover.global_position
	var to_goal := goal - global_position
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
	var grenade := Node3D.new()
	grenade.set_script(GrenadeScript)
	var scene := get_tree().current_scene
	if scene == null:
		return
	scene.add_child(grenade)
	var lead := player.global_position
	if player is CharacterBody3D:
		var body := player as CharacterBody3D
		lead += Vector3(body.velocity.x, 0.0, body.velocity.z) * Config.SHOOTER_LEAD_TIME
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
	_material.albedo_color = shown
	_material.emission = shown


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


func _match_running() -> bool:
	return RunState.is_running(get_tree())
