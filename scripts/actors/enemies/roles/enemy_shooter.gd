## Стрелок: держит дистанцию, показывает линию и стреляет очередью, после попадания отходит.
## Фабрика ставит этот скрипт. Бой каждый кадр зовёт act_shooter.gd (перезарядка, пост, линия, прицел). extends CharacterBody3D.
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
## Подключает predict.gd (упреждение хода игрока).
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
## Подключает spawn_entry.gd (вход тела через дверь).
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")
## Подключает tension.gd (напряжение помещения).
const Tension := preload("res://scripts/world/tension.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
## Подключает rng_tap.gd (поток случайных чисел).
const RngTap := preload("res://scripts/runtime/rng_tap.gd")
## Подключает act_shooter.gd.
const ActShooter := preload("res://scripts/actors/enemies/roles/act_shooter.gd")
## Подключает enemy_silhouette.gd (силуэт тела).
const EnemySilhouette := preload("res://scripts/actors/enemies/core/enemy_silhouette.gd")

## Вид. Стрелок — shooter.
var kind: StringName = &"shooter"
## Текущее здоровье.
var hp: int = 0
## Шаг по полу.
var speed: float = -1.0
## Цвет тела.
var color: Color = Color.BLACK
## Дальность выстрела.
var fire_range: float = -1.0
## Пауза между выстрелами.
var fire_interval: float = -1.0
## Пауза между выстрелами на перезарядке игрока.
var hunt_interval: float = -1.0
## Урон одного выстрела.
var shot_damage: int = 0
## Как часто меняет точку прицела.
var retarget_interval: float = -1.0
## Откуда брать чужие пули.
var bullet_pool: Node = null
## Убит бронебойным патроном.
var killed_by_ap: bool = false
## Метки на этом теле.
var affixes: Array = []
## Здоровье на старте.
var _max_hp: int = 1
## Остаток отхода после попадания.
var _retreat: float = 0.0
## Пауза до следующего выстрела.
var _fire_wait: float = 0.0
## Остаток показа линии перед очередью.
var _line: float = 0.0
## Линия прицела стрелка перед очередью.
var _aim_line: MeshInstance3D
## Пауза до смены точки прицела.
var _aim_wait: float = 0.0
## Точка, куда смотрит очередь.
var _aim_point: Vector3 = Vector3.ZERO
## Остаток оглушения.
var _stagger: float = 0.0
## Остаток отбрасывания.
var _knock: Vector3 = Vector3.ZERO
## Цвет тела вне охоты и оглушения.
var _base_color: Color = Color.WHITE
## Материал тела стрелка.
var _material: StandardMaterial3D
## Патроны в обойме.
var _mag: int = 0
## Остаток своей перезарядки.
var _own_reload: float = 0.0
## Ведёт перехватом. Проверка может зафиксировать.
var lead_aim: bool = true
## Режим очереди по маршруту: случайно, выкл или всегда. Доля — config.gd.
var route_mode: int = -1
## Эта очередь идёт по маршруту.
var _route_now: bool = false
## Ночь: ходит по точкам, пока игрока не обнаружил.
var patrol: bool = false
## Ночь: игрок уже обнаружен.
var night_alert: bool = false
## Точки ночного патруля.
var patrol_points: Array = []
## Индекс текущей точки патруля.
var patrol_i: int = 0
## Поведение стрелка: перезарядка, пост, линия, прицел.
var _act := ActShooter.new()

## Публичные имена для FSM-ролей (act_*.gd).
## Линтер считает `_` приватным. Проверки и золото читают `_поле`.
var retreat: float:
	get:
		return _retreat
	set(value):
		_retreat = value
## Пауза до следующего выстрела.
var fire_wait: float:
	get:
		return _fire_wait
	set(value):
		_fire_wait = value
## Остаток показа линии перед очередью.
var line: float:
	get:
		return _line
	set(value):
		_line = value
## Линия прицела стрелка. Публичное имя для роли.
var aim_line: MeshInstance3D:
	get:
		return _aim_line
	set(value):
		_aim_line = value
## Пауза до смены точки прицела.
var aim_wait: float:
	get:
		return _aim_wait
	set(value):
		_aim_wait = value
## Точка, куда смотрит очередь.
var aim_point: Vector3:
	get:
		return _aim_point
	set(value):
		_aim_point = value
## Остаток оглушения.
var stagger: float:
	get:
		return _stagger
	set(value):
		_stagger = value
## Остаток отбрасывания.
var knock: Vector3:
	get:
		return _knock
	set(value):
		_knock = value
## Патроны в обойме.
var mag: int:
	get:
		return _mag
	set(value):
		_mag = value
## Остаток своей перезарядки.
var own_reload: float:
	get:
		return _own_reload
	set(value):
		_own_reload = value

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

## Фиксирует точку очереди: обёртка над _lock_aim.
func lock_aim(player: Node3D) -> void:
	_lock_aim(player)

## Направление к зафиксированной точке: обёртка над _aim_dir.
func aim_dir(fallback: Vector3) -> Vector3:
	return _aim_dir(fallback)

## Точка прицела: обёртка над _pick_aim_point.
func pick_aim_point(player: Node3D, extra_t: float = 0.0) -> Vector3:
	return _pick_aim_point(player, extra_t)

## Укрытие, за которым стоит игрок: обёртка над _cover_hiding_player.
func cover_hiding_player(player: Node3D) -> Node3D:
	return _cover_hiding_player(player)

## Короткий звук: обёртка над _cue.
func cue(hz: float) -> void:
	_cue(hz)

## Один выстрел: обёртка над _shoot.
func shoot(direction: Vector3) -> void:
	_shoot(direction)

## Поворот к точке прицела: обёртка над _face.
func face(direction: Vector3) -> void:
	_face(direction)

## Красит тело: обёртка над _paint.
func paint(hunting: bool, staggered: bool) -> void:
	_paint(hunting, staggered)

## Насколько игрок сейчас на перезарядке: обёртка над _reload_danger.
func reload_danger() -> float:
	return _reload_danger()

## Собирает стрелка и регистрирует его в тактике.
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
		lead_aim = RngTap.rf() < Config.SHOOTER_LEAD_SHARE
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
	if Tension.hold(self):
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
	_act.tick(self, delta, player)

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

## Входящий урон после меток. На своей перезарядке урон другой, числа в config.gd.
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
	set_meta(&"ai_hurt", true)
	Steer.wake(self)
	Squad.told_hit(self)
	if hp <= 0:
		_die()

## Снимает стрелка с тактики.
func _exit_tree() -> void:
	Squad.detach(self)

## Фиксирует точку очереди: перехват, маршрут или текущая.
func _lock_aim(player: Node3D) -> void:
	if route_mode > 0:
		_route_now = true
	elif route_mode == 0:
		_route_now = false
	else:
		_route_now = RngTap.rf() < Config.SHOOTER_ROUTE_CHANCE
	_aim_point = _pick_aim_point(player, Config.attack_warn(&"shooter_burst"))

## Направление к зафиксированной точке очереди. Если точка совпала с телом — запасное направление.
func _aim_dir(fallback: Vector3) -> Vector3:
	var aim_offset: Vector3 = _aim_point - global_position
	aim_offset.y = 0.0
	if aim_offset.length_squared() > Config.AIM_RAY_EPSILON:
		return aim_offset.normalized()
	return fallback

## Точка прицела: укрытие, маршрут, перехват или живая цель. Время маршрута — config.gd.
func _pick_aim_point(player: Node3D, extra_t: float = 0.0) -> Vector3:
	var cover := _cover_hiding_player(player)
	if cover != null:
		return cover.global_position
	if _route_now:
		return Predict.point(self, player, Config.SHOOTER_ROUTE_TIME + extra_t, Steer.nid(self))
	if lead_aim:
		var muzzle := global_position
		muzzle.y = Config.BULLET_HEIGHT
		return Predict.intercept(
			self,
			muzzle,
			Config.ENEMY_BULLET_SPEED,
			Config.LEAD_SHOOTER,
			player,
			Steer.nid(self),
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

## Один выстрел, если обойма и ночь позволяют.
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
			RngTap.rr(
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
	var speaker := get_tree().get_first_node_in_group(&"sound")
	if speaker != null and speaker.has_method(&"enemy_shot"):
		speaker.call(&"enemy_shot", &"shooter", origin)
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
	if RngTap.rf() >= chance:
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

## Поворот к точке прицела. На линии очереди резкий разворот не делает.
func _face(direction: Vector3) -> void:
	var aim := global_position + direction
	aim.y = global_position.y
	if global_position.distance_squared_to(aim) < Config.AIM_RAY_EPSILON:
		return
	if _line > 0.0:
		var now := -transform.basis.z
		now.y = 0.0
		var want := direction
		want.y = 0.0
		if now.length_squared() > 0.01 and want.length_squared() > 0.01:
			if now.normalized().dot(want.normalized()) < 0.25:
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
	EnemySilhouette.attach(mesh_node, color)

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
	_aim_line.set_meta(&"fog_keep", true)
	_aim_line.name = "Aim"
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

## Насколько игрок сейчас на перезарядке. Темп стрелка задают fire_interval и hunt_interval.
func _reload_danger() -> float:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon == null:
		return 0.0
	return float(weapon.get("reload_danger"))

## Бой идёт.
func _match_running() -> bool:
	return RunState.is_running(get_tree())
