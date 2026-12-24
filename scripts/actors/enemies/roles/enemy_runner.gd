## Сущность: бегун (ближний рядовой). Отдельное тело, не act_*.
## Давит в упор. Пока герой перезаряжается — быстрее. Смерть роняет патроны ствола в руках героя.
## Док: docs/DESIGN_BIBLE.md › 6. Враги
extends CharacterBody3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Affix := preload("res://scripts/actors/enemies/core/affix.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Вид. Бегун — runner.
var kind: StringName = &"runner"
## Текущее здоровье.
var hp: int = 0
## Шаг. Отрицательное — взять из карточки.
var speed: float = -1.0
var hunt_speed: float = -1.0
var color: Color = Color.BLACK
var melee_damage: int = 0
var melee_range: float = -1.0
var melee_cooldown: float = -1.0
var killed_by_ap: bool = false
## Метки, которые висят на этом теле.
var affixes: Array = []
var _max_hp: int = 1
var _melee_wait: float = 0.0
var _wind: float = 0.0
var _stagger: float = 0.0
var _knock: Vector3 = Vector3.ZERO
var _base_color: Color = Color.WHITE
var _material: StandardMaterial3D
## Перехватчик бежит в предсказанную точку; прямой — в текущую.
var intercept: bool = true
## После удара уходит на новый слот, потом снова давит.
var peel: float = 0.0


## Собирает бегуна и регистрирует его в тактике.
## Публичные имена для модулей (линтер считает `_` приватным).
## Хранение остаётся в `_поле`.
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
var melee_wait: float:
	get:
		return _melee_wait
	set(value):
		_melee_wait = value

func _ready() -> void:
	if speed < 0.0:
		hp = Config.RUNNER_HP
		speed = Config.RUNNER_SPEED
		hunt_speed = Config.RELOAD_HUNT_SPEED
		color = Config.RUNNER_COLOR
		melee_damage = Config.RUNNER_MELEE_DAMAGE
		melee_range = Config.RUNNER_MELEE_RANGE
		melee_cooldown = Config.RUNNER_MELEE_COOLDOWN
	_max_hp = hp
	if not has_meta(&"intercept_set"):
		intercept = randf() < Config.RUNNER_INTERCEPT_SHARE
	add_to_group(&"enemies")
	collision_layer = Config.LAYER_ENEMY
	collision_mask = Config.MASK_MOVE
	motion_mode = MOTION_MODE_FLOATING
	max_slides = Config.ENEMY_MAX_SLIDES
	safe_margin = 0.05
	set_meta(&"home_mask", collision_mask)
	_build_body(color)
	_spawn_cue()
	Affix.dress(self)
	Squad.attach(self)


## Бежит к игроку. На перезарядке игрока быстрее, в упор бьёт после замаха.
func _physics_process(delta: float) -> void:
	if hp <= 0 or not _match_running() or SpawnEntry.locked(self):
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
	if _stagger > 0.0:
		_stagger -= delta
		velocity = _knock
		_knock = _knock.move_toward(Vector3.ZERO, Config.RAW_KNOCK_DECAY * delta)
		Steer.apart(self)
		move_and_slide()
		Steer.unstick(self)
		Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		_paint(false, true)
		return
	Affix.tick(self, delta)
	if Affix.holds(self, delta):
		Steer.unstick(self)
		Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		return
	var danger: float = _reload_danger()
	var hunting: bool = danger > 0.0
	var player_offset: Vector3 = player.global_position - global_position
	player_offset.y = 0.0
	var distance: float = player_offset.length()
	var far := Steer.is_far(self, player)
	var urgent := _wind > 0.0 or peel > 0.0
	if far:
		var chase := player_offset
		if chase.length() > Config.AIM_RAY_EPSILON:
			var dir := chase / chase.length()
			velocity = Vector3(dir.x, 0.0, dir.z) * Steer.pace(get_tree(), speed, self)
			_face(dir)
		Steer.finish_move(self, true, true, distance, false)
		Steer.unstick(self)
		Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		return
	if not Steer.think_now(self, urgent):
		Steer.coast_combat(self, delta)
		Steer.finish_move(
			self,
			velocity.length_squared() > 0.0004,
			false,
			distance,
			Squad.may_melee(self),
		)
		Steer.unstick(self)
		Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		return
	var pace: float = Steer.pace(get_tree(), speed + danger * (hunt_speed - speed), self)
	if peel > 0.0:
		peel = maxf(0.0, peel - delta)
	var dest := Squad.goal(self, player.global_position)
	if _wind > 0.0:
		_wind -= delta
		var lunge := player_offset
		velocity = Vector3.ZERO
		if lunge.length() > Config.AIM_RAY_EPSILON:
			var lunge_dir := lunge / lunge.length()
			velocity = Vector3(lunge_dir.x, 0.0, lunge_dir.z) * pace * 1.45
			_face(lunge_dir)
		if _wind <= 0.0 and distance <= melee_range * 1.35:
			var before: int = int(player.get("hp"))
			player.call("take_damage", melee_damage, "бегун")
			if int(player.get("hp")) != before:
				_emit_hit(&"player", &"runner_melee", player.global_position, melee_damage)
			_melee_wait = melee_cooldown
			peel = Config.RUNNER_PEEL_TIME
			var side := 1.0 if (get_instance_id() % 2) == 0 else -1.0
			Squad.shift_slot(self, side * Config.RUNNER_SHIFT_ANGLE)
	elif not Squad.may_melee(self) or (
		distance > melee_range and distance > Config.AIM_RAY_EPSILON
	):
		var goal := Steer.move_target(self, dest)
		var step := goal - global_position
		step.y = 0.0
		if step.length() > Config.AIM_RAY_EPSILON:
			var direction := step / step.length()
			velocity = Vector3(direction.x, 0.0, direction.z) * pace
			_face(direction)
		else:
			velocity = Vector3.ZERO
	else:
		velocity = Vector3.ZERO
		_melee_wait -= Steer.cool_delta(self, delta)
		if _melee_wait <= 0.0:
			_wind = Config.attack_warn(&"runner_dash")
			_cue(float(Config.TELEGRAPHS[&"runner_dash"]["hz"]))
	Steer.finish_move(
		self,
		velocity.length_squared() > 0.0004 or _wind > 0.0,
		false,
		distance,
		Squad.may_melee(self),
	)
	Steer.unstick(self)
	Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
	_paint(hunting or _wind > 0.0, false)


## Снимает бегуна с тактики.
func _exit_tree() -> void:
	Squad.detach(self)


## Обычный удар отбрасывает и оглушает.
func apply_raw_hit(from_position: Vector3) -> void:
	var away: Vector3 = global_position - from_position
	away.y = 0.0
	if away.length_squared() < Config.AIM_RAY_EPSILON:
		away = Vector3.FORWARD
	else:
		away = away.normalized()
	_knock = away * Config.RAW_KNOCKBACK
	_stagger = Config.RAW_STAGGER_TIME


## Входящий урон после меток.
func take_damage(amount: int) -> void:
	if hp <= 0 or SpawnEntry.locked(self):
		return
	amount = Affix.filter(self, amount)
	if amount <= 0:
		return
	hp -= amount
	if hp <= 0:
		_die()


## Смерть роняет патроны ствола, который сейчас в руках.
func _die() -> void:
	if bool(get_meta(&"dead", false)):
		return
	set_meta(&"dead", true)
	Affix.on_death(self)
	var bag = null if SceneContext.current == null else SceneContext.current.loot
	if bag != null:
		bag.drop_kill_ammo(global_position, self)
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call("enemy_died")
	_emit_killed()
	queue_free()


## Поворот к направлению бега.
func _face(direction: Vector3) -> void:
	var aim := global_position + direction
	aim.y = global_position.y
	if global_position.distance_squared_to(aim) < Config.AIM_RAY_EPSILON:
		return
	look_at(aim, Vector3.UP)


## Собирает капсулу бегуна.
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
	nose_mesh.size = Config.ENEMY_NOSE_SIZE
	nose.mesh = nose_mesh
	nose.material_override = material
	nose.position = Vector3(0.0, 0.0, -Config.ENEMY_NOSE_OFFSET)
	add_child(nose)


## Звук появления.
func _spawn_cue() -> void:
	_cue(float(Config.SPAWN_HZ.get(kind, 180.0)))


## Короткий звук.
func _cue(hz: float) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"cue", hz)


## Сообщает шине, что бегун получил урон.
func _emit_hit(victim: StringName, source: StringName, place: Vector3, amount: int) -> void:
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"entity_hit", victim, source, place, amount)


## Сообщает шине, что бегун умер и чем его убили.
func _emit_killed() -> void:
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"enemy_killed", kind, global_position, killed_by_ap)


## Красит тело: охота на перезарядке, оглушение, обычный бег.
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


## Игрок сейчас на долгой перезарядке, бегун ускоряется.
func _reload_danger() -> float:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon == null:
		return 0.0
	return float(weapon.get("reload_danger"))


## Бой идёт, а не меню и не пауза.
func _match_running() -> bool:
	return RunState.is_running(get_tree())
