## Бегун: ближний бой, на перезарядке игрока бежит быстрее, сырой удар отбрасывает и оглушает.
## Фабрика ставит этот скрипт. Бой каждый кадр зовёт act_runner.gd (погоня, замах, удар, отход). extends CharacterBody3D.
## Док: docs/ENEMIES.md

extends CharacterBody3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает run_state.gd (состояние операции).
const RunState := preload("res://scripts/runtime/run_state.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает affix.gd (усиление тела).
const Affix := preload("res://scripts/actors/enemies/core/affix.gd")
## Подключает squad.gd (слоты окружения).
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
## Подключает spawn_entry.gd (вход тела через дверь).
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")
## Подключает tension.gd (напряжение помещения).
const Tension := preload("res://scripts/world/tension.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
## Подключает rng_tap.gd (поток случайных чисел).
const RngTap := preload("res://scripts/runtime/rng_tap.gd")
## Подключает act_runner.gd.
const ActRunner := preload("res://scripts/actors/enemies/roles/act_runner.gd")
## Подключает enemy_silhouette.gd (силуэт тела).
const EnemySilhouette := preload("res://scripts/actors/enemies/core/enemy_silhouette.gd")

## Вид. Бегун — runner.
var kind: StringName = &"runner"
## Текущее здоровье.
var hp: int = 0
## Шаг. Отрицательное — взять из карточки.
var speed: float = -1.0
## Шаг на перезарядке игрока.
var hunt_speed: float = -1.0
## Цвет тела.
var color: Color = Color.BLACK
## Урон удара в упор.
var melee_damage: int = 0
## Дистанция удара в упор.
var melee_range: float = -1.0
## Пауза между ударами.
var melee_cooldown: float = -1.0
## Убит бронебойным патроном.
var killed_by_ap: bool = false
## Метки, которые висят на этом теле.
var affixes: Array = []
## Здоровье на старте.
var _max_hp: int = 1
## Пауза до следующего удара.
var _melee_wait: float = 0.0
## Остаток замаха.
var _wind: float = 0.0
## Остаток оглушения.
var _stagger: float = 0.0
## Остаток отбрасывания.
var _knock: Vector3 = Vector3.ZERO
## Цвет тела вне охоты и оглушения.
var _base_color: Color = Color.WHITE
## Материал тела бегуна.
var _material: StandardMaterial3D
## Если включено, бежит скоростью охоты даже без перезарядки игрока.
var intercept: bool = true
## После удара уходит на новый слот, потом снова давит.
var peel: float = 0.0
## Поведение бегуна: погоня, замах, удар, отход.
var _act := ActRunner.new()

## Публичные имена для FSM-ролей (act_*.gd).
## Линтер считает `_` приватным. Проверки и золото читают `_поле`.
var melee_wait: float:
	get:
		return _melee_wait
	set(value):
		_melee_wait = value
## Остаток замаха. Публичное имя для роли.
var wind: float:
	get:
		return _wind
	set(value):
		_wind = value

## Публичные имена для модулей (линтер считает `_` приватным).
## Хранение остаётся в `_поле`.
## Смерть тела: обёртка над _die.
func die() -> void:
	_die()
## Материал тела. Публичное имя для роли.
var material: StandardMaterial3D:
	get:
		return _material
	set(value):
		_material = value

## Поворот к направлению бега: обёртка над _face.
func face(direction: Vector3) -> void:
	_face(direction)

## Короткий звук: обёртка над _cue.
func cue(hz: float) -> void:
	_cue(hz)

## Сообщает шине об ударе: обёртка над _emit_hit.
func emit_hit(victim: StringName, source: StringName, place: Vector3, amount: int) -> void:
	_emit_hit(victim, source, place, amount)

## Красит тело: обёртка над _paint.
func paint(hunting: bool, staggered: bool) -> void:
	_paint(hunting, staggered)

## Насколько игрок сейчас на перезарядке: обёртка над _reload_danger.
func reload_danger() -> float:
	return _reload_danger()

## Собирает бегуна и регистрирует его в тактике.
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
		intercept = RngTap.rf() < Config.RUNNER_INTERCEPT_SHARE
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
	if Tension.hold(self):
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
	_act.tick(self, delta, player)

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
	EnemySilhouette.attach(mesh_node, color)
	EnemySilhouette.attach(nose, color)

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
