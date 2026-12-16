## Босс этажа и мини-босс. Две или три фазы, крупный удар только после замаха.
extends CharacterBody3D

const Config := preload("res://scripts/data/config.gd")
const Affix := preload("res://scripts/actors/affix.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const Steer := preload("res://scripts/actors/steer.gd")
const GrenadeScript := preload("res://scripts/world/grenade.gd")

var kind: StringName = &"boss_0"
var behavior: StringName = &"stock"
var title: String = "Громила"
var hp: int = 36
var speed: float = 2.4
var color: Color = Color.WHITE
var phases: int = 3
var bullet_pool: Node = null
var killed_by_ap: bool = false
var affixes: Array = []

var phase: int = 1
var _max_hp: int = 36
var _wind: float = 0.0
var _busy: float = 0.0
var _cool: float = 0.8
var _attack: StringName = &""
var _aim: Vector3 = Vector3.FORWARD
var _charging: bool = false
var _sliding: bool = false
var _slide_dir: Vector3 = Vector3.RIGHT
var _hurt: bool = false
var _knock: Vector3 = Vector3.ZERO
var _laser: MeshInstance3D
var _material: StandardMaterial3D


func _ready() -> void:
	add_to_group(&"enemies")
	add_to_group(&"bosses")
	_max_hp = hp
	collision_layer = Config.LAYER_ENEMY
	collision_mask = Config.MASK_MOVE
	motion_mode = MOTION_MODE_FLOATING
	_build_body()
	_bind_boss()
	_cue(float(Config.SPAWN_HZ.get(behavior, 85.0)))


func take_damage(amount: int) -> void:
	if hp <= 0 or amount <= 0:
		return
	hp -= amount
	if hp <= 0:
		_die()


func _physics_process(delta: float) -> void:
	if hp <= 0 or not RunState.is_running(get_tree()):
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	phase = _phase_now()
	if _wind > 0.0:
		_wind -= delta
		_show_laser(_aim_point(player), true)
		velocity = Vector3.ZERO
		if _wind <= 0.0:
			_show_laser(_aim_point(player), false)
			_resolve(player)
		_apply_knock(delta)
		move_and_slide()
		_lock_y()
		return
	if _busy > 0.0:
		_busy -= delta
		if _sliding:
			velocity = _slide_dir * 8.0
		elif _charging:
			velocity = _aim * Config.CHARGER_DASH
			if not _hurt and global_position.distance_to(player.global_position) < 1.3:
				_hurt = true
				player.call(&"take_damage", Config.BOSS_MELEE, title)
		else:
			velocity = Vector3.ZERO
		if _busy <= 0.0:
			_charging = false
			_sliding = false
		_apply_knock(delta)
		move_and_slide()
		_lock_y()
		return
	var offset := player.global_position - global_position
	offset.y = 0.0
	if offset.length_squared() > 0.01:
		_face(offset.normalized())
		velocity = Steer.pace(get_tree(), speed) * offset.normalized()
	_cool -= delta
	if _cool <= 0.0:
		_begin(player)
	_apply_knock(delta)
	move_and_slide()
	_lock_y()


func _phase_now() -> int:
	var ratio := float(hp) / float(maxi(1, _max_hp))
	if phases >= 3 and ratio <= 0.34:
		return 3
	if ratio <= 0.67:
		return 2
	return 1


func _begin(player: Node3D) -> void:
	var offset := player.global_position - global_position
	offset.y = 0.0
	_aim = offset.normalized() if offset.length_squared() > 0.01 else Vector3.FORWARD
	_hurt = false
	if behavior == &"stock":
		if phase <= 1:
			_attack = &"melee"
			_wind = Config.attack_warn(&"boss_melee")
		elif phase == 2:
			_attack = &"charge"
			_wind = Config.attack_warn(&"boss_charge")
		else:
			_attack = &"slam"
			_wind = Config.attack_warn(&"boss_slam")
	elif behavior == &"weld":
		if phase <= 1:
			_attack = &"shot"
			_wind = Config.attack_warn(&"boss_shot")
		elif phase == 2:
			_attack = &"lob"
			_wind = Config.attack_warn(&"boss_lob")
		else:
			_attack = &"portal"
			_wind = Config.attack_warn(&"boss_portal")
	else:
		if phase <= 1:
			_attack = &"laser"
			_wind = Config.attack_warn(&"boss_laser")
		elif phase == 2:
			_attack = &"blink"
			_wind = Config.attack_warn(&"boss_blink")
		else:
			_attack = &"break"
			_wind = Config.attack_warn(&"boss_break")
	_paint(true)


func _resolve(player: Node3D) -> void:
	_paint(false)
	_cool = 0.85 if phase < 3 else 0.55
	match _attack:
		&"melee":
			if global_position.distance_to(player.global_position) < 2.0:
				player.call(&"take_damage", Config.BOSS_MELEE, title)
		&"charge":
			_charging = true
			_busy = 0.42
			_cool = 1.1
		&"slam":
			_slam(player)
		&"shot":
			_shoot()
		&"lob":
			_lob(player.global_position)
		&"portal":
			var waves := get_tree().get_first_node_in_group(&"waves")
			if waves != null:
				var at := global_position + _aim * 2.4
				at.y = 0.4
				waves.call(&"spawn_extra", "swarm", at)
		&"laser", &"break":
			if _along_aim(player):
				player.call(&"take_damage", Config.BOSS_SHOT, title)
			if _attack == &"break":
				_break_column()
		&"blink":
			_slide_dir = _aim.cross(Vector3.UP)
			if _slide_dir.length_squared() < 0.01:
				_slide_dir = Vector3.RIGHT
			_slide_dir = _slide_dir.normalized()
			_sliding = true
			_busy = 0.32
	_attack = &""


func _slam(player: Node3D) -> void:
	if global_position.distance_to(player.global_position) <= Config.BOSS_SLAM_RADIUS:
		player.call(&"take_damage", Config.BOSS_SLAM, title)
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null:
			continue
		if global_position.distance_to(cover.global_position) > Config.BOSS_SLAM_RADIUS:
			continue
		if bool(cover.get("is_column")):
			cover.call(&"take_damage", 99)


func _shoot() -> void:
	if bullet_pool == null:
		return
	if int(bullet_pool.call(&"enemy_live")) >= Config.ENEMY_BULLET_CAP:
		return
	var bullet := bullet_pool.call(&"acquire") as Node
	if bullet == null:
		return
	var origin := global_position + _aim * 0.8
	origin.y = Config.BULLET_HEIGHT
	bullet.call(&"launch", _aim, origin, false, Config.BOSS_SHOT, false, 28.0)


func _lob(target: Vector3) -> void:
	var shell := Node3D.new()
	shell.set_script(GrenadeScript)
	get_tree().current_scene.add_child(shell)
	shell.call(&"launch", global_position + Vector3(0.0, 1.2, 0.0), target)


func _break_column() -> void:
	var best: Node = null
	var score := 8.0
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null or not bool(cover.get("is_column")):
			continue
		var distance := global_position.distance_to(cover.global_position)
		if distance < score:
			score = distance
			best = cover
	if best != null:
		best.call(&"take_damage", 99)


func _along_aim(player: Node3D) -> bool:
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	if to_player.length_squared() < 0.01:
		return true
	return _aim.dot(to_player.normalized()) > 0.82 and to_player.length() < 16.0


func _aim_point(player: Node3D) -> Vector3:
	return global_position + _aim * 8.0 if _attack == &"laser" or _attack == &"break" else player.global_position


func _show_laser(target: Vector3, show: bool) -> void:
	var laser_attack := _attack == &"laser" or _attack == &"break" or _attack == &"charge" or _attack == &"slam"
	if not laser_attack and show:
		return
	if _laser == null:
		_laser = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.08, 0.08, 1.0)
		_laser.mesh = box
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(1.0, 0.45, 0.1)
		material.emission_enabled = true
		material.emission = Color(1.0, 0.35, 0.1)
		_laser.material_override = material
		get_tree().current_scene.add_child(_laser)
	_laser.visible = show
	if not show:
		return
	var from := global_position
	from.y = 1.0
	var to := target
	to.y = 1.0
	var length := maxf(from.distance_to(to), 0.4)
	_laser.global_position = (from + to) * 0.5
	if from.distance_squared_to(to) > 0.05:
		_laser.look_at(to, Vector3.UP)
	_laser.scale = Vector3(1.0, 1.0, length)


func _exit_tree() -> void:
	var tactics := get_tree().get_first_node_in_group(&"tactics")
	if tactics != null and tactics.has_method(&"clear_boss"):
		tactics.call(&"clear_boss", self)
	_drop_fx()


func _bind_boss() -> void:
	var tactics := get_tree().get_first_node_in_group(&"tactics")
	if tactics != null and tactics.has_method(&"bind_boss"):
		tactics.call(&"bind_boss", self)


func _cue(hz: float) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"cue", hz)


func _drop_fx() -> void:
	if _laser != null:
		_laser.queue_free()
		_laser = null


func _die() -> void:
	_drop_fx()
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


func _build_body() -> void:
	var scale := 1.35 if phases < 3 else 1.7
	var shape_node := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = Config.ENEMY_RADIUS * scale
	shape.height = Config.ENEMY_HEIGHT * scale
	shape_node.shape = shape
	add_child(shape_node)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	_material = material
	var mesh_node := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = shape.radius
	mesh.height = shape.height
	mesh_node.mesh = mesh
	mesh_node.material_override = material
	add_child(mesh_node)
	var label := Label3D.new()
	label.text = title
	label.font_size = 48
	label.outline_size = 8
	label.position = Vector3(0.0, shape.height * 0.55, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)


func _paint(wind: bool) -> void:
	if _material == null:
		return
	var tint := Color(1.0, 0.55, 0.15) if wind else color
	_material.albedo_color = tint
	_material.emission = tint
	_material.emission_energy_multiplier = Config.ENEMY_EMISSION_ENERGY
	Affix.apply_flash(self, _material)


func _face(direction: Vector3) -> void:
	look_at(global_position + direction, Vector3.UP)


func _apply_knock(delta: float) -> void:
	if _knock.length_squared() < 0.0001:
		return
	velocity += _knock
	_knock = _knock.move_toward(Vector3.ZERO, Config.RAW_KNOCK_DECAY * delta)


func _lock_y() -> void:
	Steer.unstick(self)
	Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5)
