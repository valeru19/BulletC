## Сущность: стрелок (дальний рядовой). Отдельное тело, не act_*.
## Держит пост, очередь, отход. Часть бьёт с упреждением, часть в текущую точку героя. После
## очереди меняет пост.
## Док: docs/DESIGN_BIBLE.md › 6. Враги
extends CharacterBody3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Affix := preload("res://scripts/actors/enemies/core/affix.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Вид. Стрелок — shooter.
var kind: StringName = &"shooter"
## Текущее здоровье.
var hp: int = 0
var speed: float = -1.0
var color: Color = Color.BLACK
var fire_range: float = -1.0
var fire_interval: float = -1.0
var hunt_interval: float = -1.0
var shot_damage: int = 0
var retarget_interval: float = -1.0
## Откуда брать чужие пули.
var bullet_pool: Node = null
var killed_by_ap: bool = false
## Метки на этом теле.
var affixes: Array = []
var _max_hp: int = 1
var _retreat: float = 0.0
var _fire_wait: float = 0.0
var _line: float = 0.0
var _aim_line: MeshInstance3D
var _aim_wait: float = 0.0
var _aim_point: Vector3 = Vector3.ZERO
var _stagger: float = 0.0
var _knock: Vector3 = Vector3.ZERO
var _base_color: Color = Color.WHITE
var _material: StandardMaterial3D
var _mag: int = 0
var _own_reload: float = 0.0
## Половина стрелков ведёт перехватом. Проверка может зафиксировать.
var lead_aim: bool = true
## -1 случайные 30% очередей по маршруту, 0 выкл, 1 всегда.
var route_mode: int = -1
var _route_now: bool = false
## Ночь: ходит по точкам, пока игрока не обнаружил.
var patrol: bool = false
var night_alert: bool = false
var patrol_points: Array = []
var patrol_i: int = 0


## Собирает стрелка и регистрирует его в тактике.
## Публичные имена для модулей (линтер считает `_` приватным).
## Хранение остаётся в `_поле`.
func aim_dir(fallback: Vector3) -> Vector3:
	return _aim_dir(fallback)


func cue(hz: float) -> void:
	_cue(hz)


func die() -> void:
	_die()


func face(direction: Vector3) -> void:
	_face(direction)


var material: StandardMaterial3D:
	get:
		return _material
	set(value):
		_material = value


func _ready() -> void:
	if fire_interval < 0.0:
		hp = Config.SHOOTER_HP
		speed = Config.SHOOTER_SPEED
		color = Config.SHOOTER_COLOR
		fire_range = Config.SHOOTER_RANGE
		fire_interval = Config.SHOOTER_FIRE_INTERVAL
		hunt_interval = Config.SHOOTER_HUNT_INTERVAL
		shot_damage = Config.SHOOTER_DAMAGE
		retarget_interval = Config.SHOOTER_TARGET_INTERVAL
	_max_hp = hp
	_fire_wait = fire_interval
	_mag = Config.SHOOTER_MAG
	if not has_meta(&"lead_fixed"):
		lead_aim = randf() < Config.SHOOTER_LEAD_SHARE
	add_to_group(&"enemies")
	collision_layer = Config.LAYER_ENEMY
	collision_mask = Config.MASK_BODY
	motion_mode = MOTION_MODE_FLOATING
	max_slides = Config.ENEMY_MAX_SLIDES
	safe_margin = 0.05
	set_meta(&"home_mask", collision_mask)
	_build_body(color)
	_spawn_cue()
	Affix.dress(self)
	Squad.attach(self)


## Держит дистанцию, отступает и стреляет. Таймер выстрела идёт и во время отхода.
func _physics_process(delta: float) -> void:
	if SpawnEntry.locked(self):
		return
	if hp <= 0 or not _match_running():
		return
	Affix.tick(self, delta)
	if Affix.holds(self, delta):
		Steer.unstick(self)
		Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var siege := get_tree().get_first_node_in_group(&"siege")
	if (
		siege != null
		and bool(siege.call(&"tick_actor", self, player, Steer.pace(get_tree(), speed, self)))
	):
		return
	var night := get_tree().get_first_node_in_group(&"night")
	if (
		night != null
		and bool(night.call(&"tick_night", self, player, Steer.pace(get_tree(), speed, self)))
	):
		return
	if _own_reload > 0.0:
		_own_reload -= delta
		velocity = Vector3.ZERO
		Steer.finish_move(self, false, false, 99.0, false)
		Steer.unstick(self)
		Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		if _own_reload <= 0.0:
			_mag = Config.SHOOTER_MAG
			if _reload_danger() > 0.0:
				_fire_wait = 0.0
		return
	if _stagger > 0.0:
		_stagger -= delta
		velocity = _knock
		_knock = _knock.move_toward(Vector3.ZERO, Config.RAW_KNOCK_DECAY * delta)
		Steer.finish_move(self, true, false, 0.0, false)
		Steer.unstick(self)
		Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		_paint(false, true)
		return
	var danger: float = _reload_danger()
	var hunting: bool = danger > 0.0
	var shot_gap: float = fire_interval + danger * (hunt_interval - fire_interval)
	var dist_sq := global_position.distance_squared_to(player.global_position)
	var far := dist_sq > Config.LOD_FAR * Config.LOD_FAR
	if far:
		var pull: Vector3 = player.global_position - global_position
		pull.y = 0.0
		if pull.length() > Config.AIM_RAY_EPSILON:
			velocity = pull.normalized() * Steer.pace(get_tree(), speed, self)
		Steer.finish_move(self, true, true, sqrt(dist_sq), false)
		Steer.unstick(self)
		Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		return
	if not Steer.think_now(self, _fire_wait <= 0.05):
		Steer.coast_combat(self, delta)
		Steer.finish_move(
			self,
			velocity.length_squared() > 0.0004,
			false,
			sqrt(dist_sq),
			Squad.may_shoot(self),
		)
		Steer.unstick(self)
		Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		return
	if Squad.bound(self):
		_posted(delta, player, shot_gap)
		Steer.finish_move(
			self,
			velocity.length_squared() > 0.0004,
			false,
			sqrt(dist_sq),
			Squad.may_shoot(self),
		)
		Steer.unstick(self)
		Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		_paint(hunting, false)
		return
	var offset: Vector3 = player.global_position - global_position
	offset.y = 0.0
	var distance: float = offset.length()
	var direction: Vector3 = Vector3.FORWARD
	if distance > Config.AIM_RAY_EPSILON:
		direction = offset / distance
	var seen := Steer.sees(self, player.global_position)
	if distance > fire_range or _retreat > 0.0 or not seen:
		if _retreat > 0.0:
			_retreat -= delta
			_fire_wait = maxf(0.0, _fire_wait - delta)
			velocity = Vector3(-direction.x, 0.0, -direction.z) * Steer.pace(
				get_tree(),
				speed,
				self,
			)
			_face(direction)
		else:
			var dest := Squad.goal(self, player.global_position)
			var goal := Steer.move_target(self, dest)
			var step := goal - global_position
			step.y = 0.0
			if step.length() > Config.AIM_RAY_EPSILON:
				var step_dir := step / step.length()
				velocity = Vector3(step_dir.x, 0.0, step_dir.z) * Steer.pace(
					get_tree(),
					speed,
					self,
				)
				_face(step_dir)
			else:
				velocity = Vector3.ZERO
			if not seen:
				var chip: float = shot_gap
				_fire_wait -= Steer.cool_delta(self, delta)
				if _fire_wait <= 0.0:
					_fire_wait = chip
					var cover := _cover_hiding_player(player)
					if cover != null:
						var at_cover := cover.global_position - global_position
						at_cover.y = 0.0
						if at_cover.length() > Config.AIM_RAY_EPSILON:
							_shoot(at_cover.normalized())
	else:
		velocity = Vector3.ZERO
		_aim_wait -= delta
		if _aim_wait <= 0.0:
			_aim_wait = retarget_interval
			_aim_point = _pick_aim_point(player)
		var aim_offset: Vector3 = _aim_point - global_position
		aim_offset.y = 0.0
		var aim_direction: Vector3 = direction
		if aim_offset.length_squared() > Config.AIM_RAY_EPSILON:
			aim_direction = aim_offset.normalized()
		_face(aim_direction)
		var interval: float = shot_gap
		_fire_wait -= Steer.cool_delta(self, delta)
		if _fire_wait <= 0.0:
			_fire_wait = interval
			_shoot(aim_direction)
	Steer.finish_move(
		self,
		velocity.length_squared() > 0.0004,
		false,
		distance,
		Squad.may_shoot(self),
	)
	Steer.unstick(self)
	Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
	_paint(hunting, false)


## Обычный удар отбрасывает и сбивает прицел.
func apply_raw_hit(from_position: Vector3) -> void:
	var away: Vector3 = global_position - from_position
	away.y = 0.0
	if away.length_squared() < Config.AIM_RAY_EPSILON:
		away = Vector3.FORWARD
	else:
		away = away.normalized()
	_knock = away * Config.RAW_KNOCKBACK
	_stagger = Config.RAW_STAGGER_TIME
	Steer.wake(self)


## Входящий урон после меток.
func take_damage(amount: int) -> void:
	if hp <= 0 or SpawnEntry.locked(self):
		return
	if _own_reload > 0.0:
		amount = int(round(float(amount) * Config.SHOOTER_RELOAD_VULN))
		_roll_box(Config.DROP_BOX_HIT)
	amount = Affix.filter(self, amount)
	if amount <= 0:
		return
	hp -= amount
	_retreat = Config.SHOOTER_RETREAT_TIME
	Steer.wake(self)
	Squad.told_hit(self)
	if hp <= 0:
		_die()


## Снимает стрелка с тактики.
func _exit_tree() -> void:
	Squad.detach(self)


## Стрелок уже стоит на точке, которую дала тактика.
func _posted(delta: float, player: Node3D, shot_gap: float) -> void:
	var dest := Squad.goal(self, player.global_position)
	var to_post := dest - global_position
	to_post.y = 0.0
	var offset := player.global_position - global_position
	offset.y = 0.0
	var direction := Vector3.FORWARD
	if offset.length() > Config.AIM_RAY_EPSILON:
		direction = offset / offset.length()
	var pace := Steer.pace(get_tree(), speed, self)
	if _retreat > 0.0:
		_retreat -= delta
		_fire_wait = maxf(0.0, _fire_wait - delta)
		velocity = Vector3(-direction.x, 0.0, -direction.z) * pace
		_face(direction)
		return
	var at_post := to_post.length() <= 1.15
	if _line <= 0.0 and (not at_post or not Squad.may_shoot(self)):
		var steered := Steer.move_target(self, dest)
		var step := steered - global_position
		step.y = 0.0
		if step.length() > Config.AIM_RAY_EPSILON:
			var step_dir := step / step.length()
			velocity = Vector3(step_dir.x, 0.0, step_dir.z) * pace
			_face(step_dir)
		else:
			velocity = Vector3.ZERO
		return
	velocity = Vector3.ZERO
	if _line > 0.0:
		var locked := _aim_dir(direction)
		_face(locked)
		_line -= delta
		if _aim_line != null:
			_aim_line.visible = true
		if _line <= 0.0:
			if _aim_line != null:
				_aim_line.visible = false
			_shoot(locked)
			_shoot(locked)
			_fire_wait = shot_gap
		return
	_fire_wait -= Steer.cool_delta(self, delta)
	if _fire_wait <= 0.0:
		_lock_aim(player)
		_line = Config.attack_warn(&"shooter_burst")
		_cue(float(Config.TELEGRAPHS[&"shooter_burst"]["hz"]))
		_face(_aim_dir(direction))


## Фиксирует точку очереди: перехват, маршрут или текущая.
func _lock_aim(player: Node3D) -> void:
	if route_mode > 0:
		_route_now = true
	elif route_mode == 0:
		_route_now = false
	else:
		_route_now = randf() < Config.SHOOTER_ROUTE_CHANCE
	_aim_point = _pick_aim_point(player, Config.attack_warn(&"shooter_burst"))


func _aim_dir(fallback: Vector3) -> Vector3:
	var aim_offset: Vector3 = _aim_point - global_position
	aim_offset.y = 0.0
	if aim_offset.length_squared() > Config.AIM_RAY_EPSILON:
		return aim_offset.normalized()
	return fallback


## Точка прицела: укрытие, маршрут 0,8 с, перехват или живая цель.
func _pick_aim_point(player: Node3D, extra_t: float = 0.0) -> Vector3:
	var cover := _cover_hiding_player(player)
	if cover != null:
		return cover.global_position
	if _route_now:
		return Predict.point(self, player, Config.SHOOTER_ROUTE_TIME + extra_t, get_instance_id())
	if lead_aim:
		var muzzle := global_position
		muzzle.y = Config.BULLET_HEIGHT
		return Predict.intercept(
			self,
			muzzle,
			Config.ENEMY_BULLET_SPEED,
			Config.LEAD_SHOOTER,
			player,
			get_instance_id(),
			extra_t,
		)
	return player.global_position


## Игрок за ящиком, прямой выстрел не проходит.
func _cover_hiding_player(player: Node3D) -> Node3D:
	var segment: Vector3 = player.global_position - global_position
	segment.y = 0.0
	var length_squared: float = segment.length_squared()
	if length_squared < Config.AIM_RAY_EPSILON:
		return null
	var best: Node3D = null
	var best_distance: float = Config.COVER_HIDE_DISTANCE
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null:
			continue
		var from_player: Vector3 = player.global_position - cover.global_position
		from_player.y = 0.0
		var player_distance: float = from_player.length()
		if player_distance > Config.COVER_HIDE_DISTANCE or player_distance >= best_distance:
			continue
		var from_shooter: Vector3 = cover.global_position - global_position
		from_shooter.y = 0.0
		var along: float = from_shooter.dot(segment) / length_squared
		if along <= 0.0 or along >= 1.0:
			continue
		var closest: Vector3 = global_position + segment * along
		closest.y = 0.0
		var cover_flat: Vector3 = cover.global_position
		cover_flat.y = 0.0
		if closest.distance_to(cover_flat) > Config.COVER_LINE_TOLERANCE:
			continue
		best = cover
		best_distance = player_distance
	return best


## Звук появления.
func _spawn_cue() -> void:
	_cue(float(Config.SPAWN_HZ.get(kind, 440.0)))


## Короткий звук.
func _cue(hz: float) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"cue", hz)


## Один выстрел, если дистанция и таймер позволяют.
func _shoot(direction: Vector3) -> void:
	if _own_reload > 0.0 or _mag <= 0:
		if _mag <= 0 and _own_reload <= 0.0:
			_begin_reload()
		return
	if direction.length_squared() < Config.AIM_RAY_EPSILON:
		return
	var night := get_tree().get_first_node_in_group(&"night")
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if night != null and player != null and not bool(night.call(&"may_attack", self, player)):
		return
	if night != null:
		direction = direction.rotated(
			Vector3.UP,
			randf_range(
				-float(night.call(&"aim_error", self)),
				float(night.call(&"aim_error", self)),
			),
		)
	var forward: Vector3 = direction.normalized()
	var origin: Vector3 = global_position + forward * Config.MUZZLE_DISTANCE
	origin.y = Config.BULLET_HEIGHT
	if bullet_pool == null or get_tree().current_scene == null:
		return
	if not bool(bullet_pool.call(&"try_enemy_slot")):
		return
	var bullet := bullet_pool.call("acquire") as Node
	if bullet == null:
		return
	bullet.call("launch", forward, origin, false, shot_damage, false, Config.ENEMY_BULLET_SPEED)
	if night != null:
		night.call(&"mark_flash", self)
	Squad.told_shot(self)
	_mag -= 1
	if _mag <= 0:
		_begin_reload()


## Рядом рванула граната: шанс уронить коробку спецпатронов.
func note_blast() -> void:
	_roll_box(Config.DROP_BOX_BLAST)


## Начинает перезарядку обоймы стрелка.
func _begin_reload() -> void:
	if _mag > 0 and _reload_danger() > 0.0:
		return
	_own_reload = Config.SHOOTER_RELOAD
	_roll_box(Config.DROP_BOX_RELOAD)


## Решает, уронить ли коробку спецпатрона в этом окне.
func _roll_box(chance: float) -> void:
	if randf() >= chance:
		return
	var bag = null if SceneContext.current == null else SceneContext.current.loot
	if bag != null:
		bag.drop_special_box(global_position)


## Смерть роняет патроны ствола в руках игрока.
func _die() -> void:
	if bool(get_meta(&"dead", false)):
		return
	set_meta(&"dead", true)
	_roll_box(Config.DROP_BOX_KILL)
	Affix.on_death(self)
	var bag = null if SceneContext.current == null else SceneContext.current.loot
	if bag != null:
		bag.drop_kill_ammo(global_position, self)
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call("enemy_died")
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"enemy_killed", kind, global_position, killed_by_ap)
	queue_free()


## Поворот к точке прицела.
func _face(direction: Vector3) -> void:
	var aim := global_position + direction
	aim.y = global_position.y
	if global_position.distance_squared_to(aim) < Config.AIM_RAY_EPSILON:
		return
	look_at(aim, Vector3.UP)


## Собирает тело стрелка и линию прицела.
func _build_body(color: Color) -> void:
	var shape_node := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = Config.body_radius(kind)
	shape_node.shape = ball
	add_child(shape_node)

	_base_color = color
	var material := StandardMaterial3D.new()
	_material = material
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = Config.ENEMY_EMISSION_ENERGY

	var mesh_node := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = Config.body_radius(kind)
	mesh.height = Config.ENEMY_HEIGHT
	mesh_node.mesh = mesh
	mesh_node.material_override = material
	add_child(mesh_node)

	var nose := MeshInstance3D.new()
	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(0.12, 0.12, 0.72)
	nose.mesh = nose_mesh
	nose.material_override = material
	nose.position = Vector3(0.0, 0.15, -0.55)
	add_child(nose)
	_aim_line = MeshInstance3D.new()
	var line_mesh := BoxMesh.new()
	line_mesh.size = Vector3(0.06, 0.06, 6.0)
	_aim_line.mesh = line_mesh
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Config.TELEGRAPH_LINE
	line_mat.emission_enabled = true
	line_mat.emission = Config.TELEGRAPH_LINE
	line_mat.emission_energy_multiplier = 3.0
	_aim_line.material_override = line_mat
	_aim_line.position = Vector3(0.0, 0.2, -3.2)
	_aim_line.visible = false
	add_child(_aim_line)


## Красит тело по состоянию охоты и оглушения.
func _paint(hunting: bool, staggered: bool) -> void:
	if _material == null:
		return
	if staggered:
		_material.albedo_color = Config.STAGGER_COLOR
		_material.emission = Config.STAGGER_COLOR
		_material.emission_energy_multiplier = Config.STAGGER_EMISSION
		Affix.apply_flash(self, _material)
		return
	if hunting:
		_material.albedo_color = Config.HUNT_COLOR
		_material.emission = Config.HUNT_COLOR
		_material.emission_energy_multiplier = Config.HUNT_EMISSION
		Affix.apply_flash(self, _material)
		return
	_material.albedo_color = _base_color
	_material.emission = _base_color
	_material.emission_energy_multiplier = Config.ENEMY_EMISSION_ENERGY
	Affix.apply_flash(self, _material)


## Опасность перезарядки есть, но hunt_interval равен fire_interval — темп тот же.
func _reload_danger() -> float:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon == null:
		return 0.0
	return float(weapon.get("reload_danger"))


## Бой идёт.
func _match_running() -> bool:
	return RunState.is_running(get_tree())
