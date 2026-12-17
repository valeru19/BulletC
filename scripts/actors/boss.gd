## Босс этажа и мини-босс. Две или три фазы, крупный удар только после замаха.
extends CharacterBody3D

const Config := preload("res://scripts/data/config.gd")
const Affix := preload("res://scripts/actors/affix.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const Steer := preload("res://scripts/actors/steer.gd")
const GrenadeScript := preload("res://scripts/world/grenade.gd")
const Harm := preload("res://scripts/combat/harm.gd")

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
var _cool: float = 0.0
var _attack: StringName = &""
var _aim: Vector3 = Vector3.FORWARD
var _charging: bool = false
var _sliding: bool = false
var _slide_dir: Vector3 = Vector3.RIGHT
var _hurt: bool = false
var _stun: float = 0.0
var _alt: bool = false
var _called_phase: int = 1
var _escort: float = 0.0
var _threw: bool = false
var _rubble: Node = null
var _volley: int = 0
var _volley_tick: float = 0.0
var _knock: Vector3 = Vector3.ZERO
var _laser: MeshInstance3D
var _material: StandardMaterial3D


func _ready() -> void:
	add_to_group(&"enemies")
	add_to_group(&"bosses")
	_max_hp = hp
	plate_front = Config.BOSS_PLATE
	collision_layer = Config.LAYER_ENEMY
	collision_mask = Config.MASK_MOVE
	motion_mode = MOTION_MODE_FLOATING
	_build_body()
	_bind_boss()
	_cue(float(Config.SPAWN_HZ.get(behavior, 85.0)))


var armor: float = 0.0
var shield_hp: int = 0
var plate_front: int = 0
var plate_side: int = 0
var front_open: bool = false
var side_open: bool = false


func take_damage(amount: int) -> void:
	hurt(amount, &"fmj", -global_transform.basis.z)


func hurt(amount: int, kind: StringName, travel: Vector3) -> void:
	if hp <= 0 or amount <= 0:
		return
	Harm.strike(self, amount, travel, kind)


func _physics_process(delta: float) -> void:
	if hp <= 0 or not RunState.is_running(get_tree()):
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	phase = _phase_now()
	_call_escort(delta)
	if _stun > 0.0:
		_stun -= delta
		_charging = false
		_wind = 0.0
		velocity = Vector3.ZERO
		_apply_knock(delta)
		move_and_slide()
		_lock_y()
		return
	if _wind > 0.0:
		_wind -= delta
		_show_laser(_aim_point(player), true)
		velocity = Vector3.ZERO
		if _attack == &"melee":
			var step := player.global_position - global_position
			step.y = 0.0
			if step.length_squared() > 0.04:
				velocity = Steer.pace(get_tree(), speed) * step.normalized()
		elif _attack == &"shot" or _attack == &"laser" or _attack == &"lob" or _attack == &"blink":
			_sidestep()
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
			if not _hurt and _flat_distance(player) <= Config.BOSS_CHARGE_REACH:
				_hurt = true
				player.call(&"take_damage", Config.BOSS_CHARGE, title, false)
		elif _volley > 0:
			_sidestep()
			_volley_tick -= delta
			if _volley_tick <= 0.0:
				_volley_tick = 0.1
				_volley -= 1
				if _on_beam(player):
					_strike(player, Config.BOSS_SHOT)
		else:
			_sidestep()
		if _busy <= 0.0:
			_charging = false
			_sliding = false
		_apply_knock(delta)
		move_and_slide()
		if _charging:
			_break_touched()
			if _hit_wall():
				_charging = false
				_busy = 0.0
				_stun = Config.BOSS_STUN
		_lock_y()
		return
	var offset := player.global_position - global_position
	offset.y = 0.0
	var dist := offset.length()
	if dist > 0.01:
		_face(offset.normalized())
		var pace := speed * (1.25 if phase >= 3 and behavior == &"stock" else 1.0)
		var heading := offset.normalized()
		if behavior == &"stock" and dist >= 5.0 and dist <= 9.0:
			heading = offset.cross(Vector3.UP)
			if heading.length_squared() < 0.01:
				heading = Vector3.RIGHT
			heading = heading.normalized()
		velocity = Steer.pace(get_tree(), pace) * heading
	else:
		_sidestep()
	_cool -= delta
	if _cool <= 0.0:
		_begin(player)
	_apply_knock(delta)
	move_and_slide()
	_lock_y()


func _phase_now() -> int:
	var ratio := float(hp) / float(maxi(1, _max_hp))
	var next := 1
	if phases >= 3 and ratio <= 0.34:
		next = 3
	elif ratio <= 0.67:
		next = 2
	if next > _called_phase:
		_called_phase = next
		if next >= 2:
			_cue(140.0)
			_reinforce(next)
	return next


func _begin(player: Node3D) -> void:
	var offset := player.global_position - global_position
	offset.y = 0.0
	_aim = offset.normalized() if offset.length_squared() > 0.01 else Vector3.FORWARD
	_hurt = false
	if behavior == &"stock":
		var cover := _player_cover(player)
		if cover != null and offset.length() > 6.0 and not _threw:
			_threw = true
			_rubble = cover
			_attack = &"rubble"
			_wind = Config.attack_warn(&"boss_slam")
		elif offset.length() > 3.4:
			_attack = &"charge"
			_wind = Config.attack_warn(&"boss_charge")
		elif phase >= 2 and _alt:
			_attack = &"slam"
			_wind = Config.attack_warn(&"boss_slam")
			_alt = false
		else:
			_attack = &"melee"
			_wind = Config.attack_warn(&"boss_melee")
			_alt = true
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
			if _in_arc(player, Config.BOSS_MELEE_REACH, Config.BOSS_MELEE_DOT):
				_strike(player, Config.BOSS_MELEE)
		&"charge":
			_charging = true
			_busy = Config.BOSS_CHARGE_TIME
			_cool = 1.1
		&"slam":
			_slam(player)
		&"shot":
			_volley = 8
			_volley_tick = 0.0
			_busy = 0.9
			_cool = 1.2
		&"lob":
			_lob(player.global_position)
		&"rubble":
			var place := global_position
			if _rubble != null and is_instance_valid(_rubble):
				place = (_rubble as Node3D).global_position
				if _rubble.has_method(&"take_damage"):
					_rubble.call(&"take_damage", 99)
			_rubble = null
			if _near(player, place, Config.BOSS_RUBBLE_REACH):
				_strike(player, Config.BOSS_SLAM)
		&"portal":
			var waves := get_tree().get_first_node_in_group(&"waves")
			if waves != null:
				var at := Steer.muster(global_position, _aim * 2.4, Config.ENEMY_RADIUS + 1.1)
				at.y = 0.4
				waves.call(&"spawn_extra", "swarm", at)
		&"laser":
			_volley = 3
			_volley_tick = 0.0
			_busy = 0.45
			if _on_beam(player):
				_strike(player, Config.BOSS_SHOT)
		&"break":
			_mortar(player)
			_break_column()
		&"blink":
			_slide_dir = _aim.cross(Vector3.UP)
			if _slide_dir.length_squared() < 0.01:
				_slide_dir = Vector3.RIGHT
			_slide_dir = _slide_dir.normalized()
			_sliding = true
			_busy = 0.32
	_attack = &""


func _sidestep() -> void:
	var right := _aim.cross(Vector3.UP)
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	velocity = right * Steer.pace(get_tree(), speed) * 0.7


func _call_escort(delta: float) -> void:
	if behavior != &"stock" or phases < 3 or phase < 2 or _escort <= 0.0:
		return
	_escort -= delta
	if _escort > 0.0:
		return
	_drop(Config.STOCK_TRICKLE, true)
	_escort = Config.STOCK_CALL_GAP


func _reinforce(rank: int) -> void:
	if behavior == &"stock" and phases >= 3:
		var pack := Config.STOCK_PHASE2 if rank < 3 else Config.STOCK_PHASE3
		_drop(pack, true)
		_escort = Config.STOCK_CALL_GAP
		return
	var pack: PackedStringArray = ["runner", "runner"]
	if behavior == &"weld":
		pack = ["shooter", "runner", "runner"]
	elif behavior == &"watch":
		pack = ["shield", "shooter", "medic"]
	_drop(pack, false)


func _drop(pack: PackedStringArray, fierce: bool) -> void:
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves == null:
		return
	var count := pack.size()
	for index: int in count:
		var angle := TAU * float(index) / float(maxi(count, 1))
		var spot := Steer.muster(global_position, Vector3(sin(angle), 0.0, cos(angle)) * 2.6, Config.ENEMY_RADIUS + 1.1)
		spot.y = 0.4
		var body := waves.call(&"spawn_extra", String(pack[index]), spot) as Node
		if fierce:
			_arm(body)


func _arm(body: Node) -> void:
	if body == null:
		return
	_scale_int(body, &"melee_damage")
	_scale_int(body, &"shot_damage")
	_scale_float(body, &"speed", Config.STOCK_ADD_PACE, 0.1)
	_scale_float(body, &"melee_cooldown", Config.STOCK_ADD_WAIT, 0.35)
	_scale_float(body, &"fire_interval", Config.STOCK_ADD_WAIT, 0.35)
	var gap: Variant = body.get(&"fire_interval")
	if typeof(gap) == TYPE_FLOAT or typeof(gap) == TYPE_INT:
		body.set(&"_fire_wait", float(gap))


func _scale_int(body: Node, key: StringName) -> void:
	var value: Variant = body.get(key)
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return
	var amount := int(value)
	if amount <= 0:
		return
	body.set(key, maxi(1, int(round(float(amount) * Config.STOCK_ADD_HARM))))


func _scale_float(body: Node, key: StringName, mult: float, floor: float) -> void:
	var value: Variant = body.get(key)
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return
	var amount := float(value)
	if amount <= 0.0:
		return
	body.set(key, maxf(floor, amount * mult))


func _player_cover(player: Node3D) -> Node:
	var best: Node = null
	var score := 4.0
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null:
			continue
		var distance := player.global_position.distance_to(cover.global_position)
		if distance < score:
			score = distance
			best = cover
	return best


func _mortar(player: Node3D) -> void:
	for index: int in 5:
		var angle := float(index) / 5.0 * TAU
		var spot := player.global_position + Vector3(cos(angle), 0.0, sin(angle)) * 2.2
		_lob(spot)


func _strike(player: Node, amount: int) -> void:
	if player == null or amount <= 0 or not player.has_method(&"take_damage"):
		return
	player.call(&"take_damage", amount, title, false)


func _flat_distance(player: Node3D) -> float:
	var offset := player.global_position - global_position
	offset.y = 0.0
	return offset.length()


func _near(player: Node3D, place: Vector3, reach: float) -> bool:
	var offset := player.global_position - place
	offset.y = 0.0
	return offset.length() <= reach


func _in_arc(player: Node3D, reach: float, min_dot: float) -> bool:
	var offset := player.global_position - global_position
	offset.y = 0.0
	if offset.length() > reach:
		return false
	if offset.length_squared() < 0.04:
		return true
	return _aim.dot(offset.normalized()) >= min_dot


func _on_beam(player: Node3D) -> bool:
	var offset := player.global_position - global_position
	offset.y = 0.0
	var along := offset.dot(_aim)
	if along < 0.4 or along > Config.BOSS_BEAM_LENGTH:
		return false
	return (offset - _aim * along).length() <= Config.BOSS_BEAM_WIDTH


func _slam(player: Node3D) -> void:
	if _flat_distance(player) <= Config.BOSS_SLAM_HIT:
		_strike(player, Config.BOSS_SLAM)
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null:
			continue
		if global_position.distance_to(cover.global_position) > Config.BOSS_SLAM_RADIUS:
			continue
		if cover.has_method(&"take_damage"):
			cover.call(&"take_damage", 99)


func _shoot(harm: int = -1) -> void:
	if bullet_pool == null:
		return
	if int(bullet_pool.call(&"enemy_live")) >= Config.ENEMY_BULLET_CAP:
		return
	var bullet := bullet_pool.call(&"acquire") as Node
	if bullet == null:
		return
	var origin := global_position + _aim * 0.8
	origin.y = Config.BULLET_HEIGHT
	var damage := Config.BOSS_SHOT if harm < 0 else harm
	bullet.call(&"launch", _aim, origin, false, damage, false, 28.0)


func _lob(target: Vector3) -> void:
	var shell := Node3D.new()
	shell.set_script(GrenadeScript)
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(shell)
	shell.call(&"launch", global_position + Vector3(0.0, 1.2, 0.0), target)


func _break_touched() -> void:
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null or not cover.has_method(&"take_damage"):
			continue
		if global_position.distance_to(cover.global_position) > 1.7:
			continue
		cover.call(&"take_damage", 99)


func _hit_wall() -> bool:
	for index: int in get_slide_collision_count():
		var hit := get_slide_collision(index)
		var other := hit.get_collider()
		if not other is CollisionObject3D:
			continue
		var layer := (other as CollisionObject3D).collision_layer
		if (layer & Config.LAYER_WORLD) == 0 or (layer & Config.LAYER_COVER) != 0:
			continue
		if absf(hit.get_normal().y) < 0.45:
			return true
	return false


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
		var host := get_tree().current_scene
		if host == null:
			host = get_parent()
		host.add_child(_laser)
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
	# The capsule is taller than a regular enemy. Locking to the shared
	# eye height buried the body in the floor, so move_and_slide never
	# closed to melee range.
	var stand := Config.ENEMY_HEIGHT * 0.5
	var shape_node := get_child(0) as CollisionShape3D
	if shape_node != null and shape_node.shape is CapsuleShape3D:
		stand = (shape_node.shape as CapsuleShape3D).height * 0.5
	Steer.keep_height(self, stand)
