## Общее тело особого врага: урон, выстрел, лазер, портал, смерть и сетка.
## enemy_special.gd (особые роли) наследует этот файл. Бегун и стрелок — свои скрипты. extends CharacterBody3D.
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
## Подключает charge.gd (заряд опасности).
const ChargeScript := preload("res://scripts/world/hazards/charge.gd")
## Подключает spawn_entry.gd (вход тела через дверь).
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
## Подключает enemy_silhouette.gd (силуэт тела).
const EnemySilhouette := preload("res://scripts/actors/enemies/core/enemy_silhouette.gd")

## Вид особого врага.
var kind: StringName = &"swarm"
## Роль: снайпер, таран, рой, медик, призыватель, диверсант.
var behavior: StringName = &"swarm"
## Текущее здоровье.
var hp: int = 1
## Шаг по полу.
var speed: float = 3.0
## Цвет тела вне замаха.
var color: Color = Color.WHITE
## Урон удара в упор.
var melee_damage: int = 8
## Дистанция удара в упор.
var melee_range: float = 1.1
## Пауза между ударами в упор.
var melee_cooldown: float = 0.8
## Склад пуль противника.
var bullet_pool: Node = null
## Убит бронебойным патроном.
var killed_by_ap: bool = false
## Метки на этом теле.
var affixes: Array = []

## Здоровье на старте.
var _max_hp: int = 1
## Пауза до следующего действия роли.
var _wait: float = 0.0
## Остаток замаха.
var _wind: float = 0.0
## Остаток рывка тарана.
var _dash: float = 0.0
## Направление удара.
var _aim: Vector3 = Vector3.FORWARD
## Луч замаха снайпера или особой роли.
var _laser: MeshInstance3D
## Метка точки призыва радиста.
var _portal: MeshInstance3D
## Остаток показа метки призыва.
var _portal_left: float = 0.0
## Таран уже ударил игрока в этом рывке.
var _hurt_player: bool = false
## Материал тела особой роли.
var _material: StandardMaterial3D
## Остаток оглушения после обычного удара.
var _stagger: float = 0.0
## Остаток отбрасывания.
var _knock: Vector3 = Vector3.ZERO
## Остаток поиска у роя.
var _search_left: float = 0.0
## Угол поиска у роя.
var _search_yaw: float = 0.0
## Патроны в обойме снайпера.
var _sniper_mag: int = 0
## Остаток перезарядки снайпера.
var _sniper_reload: float = 0.0
## Остаток канала лечения медика.
var _channel: float = 0.0
## Пауза между тиками лечения.
var _channel_tick: float = 0.0
## Кого медик сейчас лечит.
var _patient: Node3D
## Остаток отдыха тарана после рывка.
var _rest: float = 0.0
## Остаток отскока роя после укуса.
var _bounce: float = 0.0
## Направление отскока роя.
var _bounce_dir: Vector3 = Vector3.BACK
## Рой уже кусал хотя бы раз.
var _bit_once: bool = false
## Линия рывка тарана на полу.
var _dash_line: MeshInstance3D
## Снайпер уже зафиксировал точку выстрела.
var _lock_hold: bool = false
## Зафиксированная точка выстрела снайпера.
var _lock_at: Vector3 = Vector3.ZERO


## Публичные имена для FSM-ролей (act_*.gd).
## Линтер считает `_` приватным. Проверки и золото читают `_поле`.
var wait: float:
	get:
		return _wait
	set(value):
		_wait = value
## Остаток замаха. Публичное имя для ролей.
var wind: float:
	get:
		return _wind
	set(value):
		_wind = value
## Остаток рывка тарана. Публичное имя для ролей.
var dash: float:
	get:
		return _dash
	set(value):
		_dash = value
## Направление удара. Публичное имя для ролей.
var aim: Vector3:
	get:
		return _aim
	set(value):
		_aim = value
## Таран уже ударил игрока в этом рывке.
var hurt_player: bool:
	get:
		return _hurt_player
	set(value):
		_hurt_player = value
## Остаток отдыха тарана после рывка.
var rest: float:
	get:
		return _rest
	set(value):
		_rest = value
## Остаток отскока роя после укуса.
var bounce: float:
	get:
		return _bounce
	set(value):
		_bounce = value
## Направление отскока роя.
var bounce_dir: Vector3:
	get:
		return _bounce_dir
	set(value):
		_bounce_dir = value
## Рой уже кусал хотя бы раз.
var bit_once: bool:
	get:
		return _bit_once
	set(value):
		_bit_once = value
## Остаток поиска у роя.
var search_left: float:
	get:
		return _search_left
	set(value):
		_search_left = value
## Угол поиска у роя.
var search_yaw: float:
	get:
		return _search_yaw
	set(value):
		_search_yaw = value
## Патроны в обойме снайпера.
var sniper_mag: int:
	get:
		return _sniper_mag
	set(value):
		_sniper_mag = value
## Остаток перезарядки снайпера.
var sniper_reload: float:
	get:
		return _sniper_reload
	set(value):
		_sniper_reload = value
## Снайпер уже зафиксировал точку выстрела.
var lock_hold: bool:
	get:
		return _lock_hold
	set(value):
		_lock_hold = value
## Зафиксированная точка выстрела снайпера.
var lock_at: Vector3:
	get:
		return _lock_at
	set(value):
		_lock_at = value

## Публичные имена для модулей (линтер считает `_` приватным).
## Хранение остаётся в `_поле`.
## Смерть тела: обёртка над _die для act_*.gd (поведение роли).
func die() -> void:
	_die()
## Держит тело на высоте пола: обёртка над _lock_y.
func lock_y() -> void:
	_lock_y()
## Материал тела. Публичное имя для ролей.
var material: StandardMaterial3D:
	get:
		return _material
	set(value):
		_material = value

## Шаг к точке: обёртка над _walk для act_*.gd (поведение роли).
func walk(dest: Vector3) -> void:
	_walk(dest)


## Один выстрел: обёртка над _fire.
func fire(direction: Vector3) -> void:
	_fire(direction)


## Лазер замаха: обёртка над _show_laser.
func show_laser(target: Vector3, show: bool, locked: bool = false) -> void:
	_show_laser(target, show, locked)


## Линия рывка: обёртка над _show_dash_line.
func show_dash_line(target: Vector3, show: bool) -> void:
	_show_dash_line(target, show)


## Короткий звук: обёртка над _cue.
func cue(hz: float) -> void:
	_cue(hz)


## Красит тело: обёртка над _paint.
func paint(wind_up: bool) -> void:
	_paint(wind_up)


## Вектор к игроку по полу: обёртка над _flat.
func flat(player: Node3D) -> Vector3:
	return _flat(player)


## Нормализованный горизонтальный вектор: обёртка над _dir.
func dir(offset: Vector3) -> Vector3:
	return _dir(offset)


## Поворот корпуса: обёртка над _face.
func face(direction: Vector3) -> void:
	_face(direction)


## Шаг вбок: обёртка над _sidestep.
func sidestep(player: Node3D) -> void:
	_sidestep(player)

## Снимает здоровье особого врага после меток. Если здоровье кончилось — смерть.
func take_damage(amount: int) -> void:
	if hp <= 0 or SpawnEntry.locked(self):
		return
	amount = Affix.filter(self, amount)
	if amount <= 0:
		return
	hp -= amount
	Steer.wake(self)
	Squad.told_hit(self)
	if hp <= 0:
		_die()


## Обычный удар без брони: отброс и короткое оглушение.
func apply_raw_hit(from_position: Vector3) -> void:
	var away := global_position - from_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.FORWARD
	_knock = away.normalized() * Config.RAW_KNOCKBACK
	_stagger = Config.RAW_STAGGER_TIME
	Steer.wake(self)


## Шаг к точке. Стены и ящики не пропускает steer.
func _walk(dest: Vector3) -> void:
	var step := Steer.move_target(self, dest) - global_position
	step.y = 0.0
	if step.length_squared() < 0.01:
		velocity = Vector3.ZERO
	else:
		velocity = Steer.pace(get_tree(), speed, self) * step.normalized()


## Убирает лазер и портал, когда тело уходит со сцены.
func _exit_tree() -> void:
	Squad.detach(self)
	_drop_fx()


## Вспышка смерти.
func _drop_fx() -> void:
	if _laser != null:
		_laser.queue_free()
		_laser = null
	if _portal != null:
		_portal.queue_free()
		_portal = null
	if _dash_line != null:
		_dash_line.queue_free()
		_dash_line = null


## Смерть: эффект, дроп и снятие с волны.
func _die() -> void:
	if bool(get_meta(&"dead", false)):
		return
	set_meta(&"dead", true)
	_drop_fx()
	Affix.on_death(self)
	var bag = null if SceneContext.current == null else SceneContext.current.loot
	if bag != null:
		bag.drop_kill_ammo(global_position, self)
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call(&"enemy_died")
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"enemy_killed", kind, global_position, killed_by_ap)
	queue_free()


## Один выстрел особого врага в эту сторону.
func _fire(direction: Vector3) -> void:
	if bullet_pool == null or direction.length_squared() < 0.01:
		return
	if not bool(bullet_pool.call(&"try_enemy_slot")):
		return
	var bullet := bullet_pool.call(&"acquire") as Node
	if bullet == null:
		return
	var origin := global_position + direction * 0.6
	origin.y = Config.BULLET_HEIGHT
	bullet.call(
		&"launch",
		direction,
		origin,
		false,
		Config.SNIPER_DAMAGE,
		false,
		Config.SNIPER_BULLET_SPEED,
	)
	Squad.told_shot(self)
	var speaker := get_tree().get_first_node_in_group(&"sound")
	if speaker != null and speaker.has_method(&"enemy_shot"):
		speaker.call(&"enemy_shot", &"sniper", origin)
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null:
		night.call(&"mark_flash", self)


## Лазер снайпера или смотрителя. Гаснет, когда выстрел уже решён.
func _show_laser(target: Vector3, show: bool, locked: bool = false) -> void:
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
		var host := get_tree().current_scene
		if host == null:
			host = get_parent()
		host.add_child(_laser)
	_laser.visible = show
	if not show:
		return
	var mat := _laser.material_override as StandardMaterial3D
	if mat != null:
		if locked:
			mat.albedo_color = Color(1.0, 0.9, 0.35)
			mat.emission = Color(1.0, 0.92, 0.4)
			mat.emission_energy_multiplier = 5.0
		else:
			mat.albedo_color = Color(1.0, 0.15, 0.15)
			mat.emission = Color(1.0, 0.2, 0.15)
			mat.emission_energy_multiplier = 3.2
	var from := global_position
	from.y = 0.9
	var to := target
	to.y = 0.9
	var length := maxf(from.distance_to(to), 0.4)
	_laser.global_position = (from + to) * 0.5
	_laser.look_at(to, Vector3.UP)
	var thick := 1.8 if locked else 1.0
	_laser.scale = Vector3(thick, thick, length)


## Линия рывка тарана по полу в предсказанную точку.
func _show_dash_line(target: Vector3, show: bool) -> void:
	if _dash_line == null:
		_dash_line = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.18, 0.04, 1.0)
		_dash_line.mesh = box
		var material := StandardMaterial3D.new()
		material.albedo_color = Config.TELEGRAPH_LINE
		material.emission_enabled = true
		material.emission = Config.TELEGRAPH_LINE
		material.emission_energy_multiplier = 2.4
		_dash_line.material_override = material
		var host := get_tree().current_scene
		if host == null:
			host = get_parent()
		host.add_child(_dash_line)
	_dash_line.visible = show
	if not show:
		return
	var from := global_position
	from.y = 0.05
	var to := target
	to.y = 0.05
	var length := maxf(from.distance_to(to), 0.4)
	_dash_line.global_position = (from + to) * 0.5
	_dash_line.look_at(to, Vector3.UP)
	_dash_line.scale = Vector3(1.0, 1.0, length)


## Метка на полу у двери (или запасной точки появления).
func _open_portal(at: Vector3) -> void:
	if _portal != null:
		_portal.queue_free()
	_portal = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.7
	disc.bottom_radius = 0.7
	disc.height = 0.04
	_portal.mesh = disc
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.65, 0.3, 0.95)
	material.emission_enabled = true
	material.emission = Color(0.7, 0.25, 1.0)
	material.emission_energy_multiplier = 3.2
	_portal.material_override = material
	at.y = 0.04
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(_portal)
	_portal.global_position = at
	_portal_left = Config.attack_warn(&"summon_portal")


## Точка призыва: те же правила двери, что у группы (8 м, проём).
func _summon_at() -> Vector3:
	var SpawnDoors := load("res://scripts/world/spawn_doors.gd")
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var best: Vector3 = SpawnDoors.pick_one(get_tree(), player, global_position)
	return Steer.inside(best, Config.ENEMY_RADIUS + 1.1)


## Выпускает боевиков, не больше свободных мест cap.
func _drop_portal() -> void:
	if _portal == null:
		return
	var at := _portal.global_position
	_portal.queue_free()
	_portal = null
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves == null:
		return
	var room := 0
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if String(node.get(&"kind")) == "runner" and int(node.get(&"hp")) > 0:
			room += 1
	var slots := mini(
		Config.SUMMON_COUNT,
		maxi(0, int(Config.ENEMY_CAP[&"runner"]) - room),
	)
	at.y = 0.35
	for index: int in slots:
		var spot := Steer.muster(
			at,
			Vector3(float(index) - 1.0, 0.0, 0.6),
			Config.ENEMY_RADIUS + 1.1,
		)
		spot.y = 0.35
		waves.call(&"spawn_extra", "runner", spot)


## Кладёт заряд диверсанта. Попадание его гасит.
func _plant(at: Vector3) -> void:
	var mark := Node3D.new()
	mark.set_script(ChargeScript)
	at.y = 0.35
	var host := get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(mark)
	mark.global_position = at


## Шаг вбок, чтобы очередь не стояла на месте.
func _sidestep(player: Node3D) -> void:
	var right := _flat(player).cross(Vector3.UP)
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	velocity = right * Steer.pace(get_tree(), speed, self) * 0.55


## Цель уже горит. Медик такую не лечит.
func _burning(target: Node) -> bool:
	return target.has_meta(&"burn") and float(target.get_meta(&"burn")) > 0.0


## Лечит союзника каналом и не трогает горящего.
func _heal(target: Node3D) -> void:
	if _burning(target):
		return
	var hp_now := int(target.get("hp"))
	var cap := hp_now
	if target.has_meta(&"affix"):
		cap = int(target.get_meta(&"affix").get("max_hp", hp_now))
	elif "_max_hp" in target:
		cap = int(target.get("_max_hp"))
	target.set("hp", mini(cap, hp_now + Config.MEDIC_HEAL))


## У цели ещё есть запас лечения, потолок не выбран.
func _below_cap(target: Node) -> bool:
	var hp_now := int(target.get("hp"))
	var cap := hp_now
	if target.has_meta(&"affix"):
		cap = int(target.get_meta(&"affix").get("max_hp", hp_now))
	elif "_max_hp" in target:
		cap = int(target.get("_max_hp"))
	return hp_now < cap


## Ближайший раненый союзник, которого медик может лечить.
func _wounded(from: Node3D) -> Node3D:
	if from == self:
		var mate := Squad.partner(self)
		if mate != null and mate != self and int(mate.get("hp")) > 0 and _below_cap(mate):
			return mate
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


## Свободное укрытие, куда диверсант кладёт заряд.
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


## Собирает капсулу, цвет и лазер под эту роль.
func _build_body() -> void:
	var radius := Config.body_radius(kind)
	var height := Config.ENEMY_HEIGHT
	if behavior == &"swarm":
		# Пуля летит на высоте из config.gd. Низкий шар до неё не достаёт, поэтому стойка выше видимого тела.
		height = 1.2
	elif behavior == &"sniper":
		height = 1.8
	elif behavior == &"charger":
		height = 0.9
	var shape_node := CollisionShape3D.new()
	if behavior == &"swarm":
		var ball := SphereShape3D.new()
		ball.radius = radius
		shape_node.shape = ball
		shape_node.position.y = Config.BULLET_HEIGHT - Config.SWARM_STAND
	elif behavior == &"medic" or behavior == &"saboteur":
		var ball := SphereShape3D.new()
		ball.radius = radius
		shape_node.shape = ball
	else:
		var shape := CapsuleShape3D.new()
		shape.radius = radius
		shape.height = height
		shape_node.shape = shape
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
	elif behavior == &"summoner":
		var box := BoxMesh.new()
		box.size = Vector3(0.55, 1.5, 0.55)
		mesh_node.mesh = box
	elif behavior == &"charger":
		var box := BoxMesh.new()
		box.size = Vector3(0.9, 0.7, 0.9)
		mesh_node.mesh = box
	elif behavior == &"sniper":
		var sniper_mesh := CapsuleMesh.new()
		sniper_mesh.radius = 0.22
		sniper_mesh.height = height
		mesh_node.mesh = sniper_mesh
	else:
		var body_mesh := CapsuleMesh.new()
		body_mesh.radius = radius
		body_mesh.height = height
		mesh_node.mesh = body_mesh
	mesh_node.material_override = material
	add_child(mesh_node)
	EnemySilhouette.attach(mesh_node, color)


## Звук появления этой роли.
func _spawn_cue() -> void:
	var tone: StringName = behavior
	_cue(float(Config.SPAWN_HZ.get(tone, 220.0)))


## Короткий звук на заданной частоте.
func _cue(hz: float) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"cue", hz)


## Красит тело. На замахе цвет предупреждает удар.
func _paint(wind: bool) -> void:
	if _material == null:
		return
	var tint := Color(1.0, 0.85, 0.4) if wind else color
	if behavior == &"summoner" and not wind:
		# Радист пульсирует цветом, чтобы его было видно среди своих.
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.008)
		tint = color.lerp(Color(0.85, 0.7, 1.0), pulse)
	_material.albedo_color = tint
	_material.emission = tint
	var energy := Config.ENEMY_EMISSION_ENERGY
	if behavior == &"summoner":
		energy += 0.9
	_material.emission_energy_multiplier = energy
	Affix.apply_flash(self, _material)


## Вектор к игроку по полу.
func _flat(player: Node3D) -> Vector3:
	var offset := player.global_position - global_position
	offset.y = 0.0
	return offset


## Нормализованный горизонтальный вектор.
func _dir(offset: Vector3) -> Vector3:
	if offset.length_squared() < 0.01:
		return Vector3.FORWARD
	return offset.normalized()


## Точка шага роя или тарана относительно игрока.
func _step(player: Node3D) -> Vector3:
	var goal := Steer.move_target(self, player.global_position) - global_position
	goal.y = 0.0
	if goal.length_squared() < 0.01:
		return Vector3.ZERO
	return goal.normalized()


## Поворачивает корпус к направлению.
func _face(direction: Vector3) -> void:
	if direction.length_squared() < 0.01:
		return
	look_at(global_position + direction, Vector3.UP)


## Держит тело на высоте пола.
func _lock_y() -> void:
	Steer.unstick(self)
	var height := Config.ENEMY_HEIGHT * 0.5
	if behavior == &"swarm":
		height = Config.SWARM_STAND
	elif behavior == &"sniper":
		# Капсула снайпера выше рядового. Общая стойка рядового утапливала ноги в пол.
		height = 0.9
	Steer.keep_height(self, height)
