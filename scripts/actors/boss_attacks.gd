## Набор приёмов командира: луч, таран, миномёт, дуга, круг. Не отдельное тело на арене.
## boss.gd (командир) наследует этот файл. Фазы и выбор удара живут в boss.gd. extends CharacterBody3D.
## Док: docs/ENEMIES.md

extends CharacterBody3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает affix.gd (усиление тела).
const Affix := preload("res://scripts/actors/enemies/core/affix.gd")
## Подключает run_state.gd (состояние операции).
const RunState := preload("res://scripts/runtime/run_state.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает grenade.gd (граната).
const GrenadeScript := preload("res://scripts/combat/grenade.gd")
## Подключает harm.gd (расчёт урона).
const Harm := preload("res://scripts/combat/harm.gd")
## Подключает predict.gd (упреждение хода игрока).
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
## Подключает spawn_entry.gd (вход тела через дверь).
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")
## Подключает text_ru.gd (строки экрана).
const Text := preload("res://scripts/data/text_ru.gd")

## Какой это босс объекта.
var kind: StringName = &"boss_0"
## Какой набор ударов: склад, сварщик, смотритель.
var behavior: StringName = &"stock"
## Имя на экране.
var title: String = "Командир объекта"
## Текущее здоровье.
var hp: int = 36
## Шаг по полу.
var speed: float = 2.4
## Цвет тела вне замаха.
var color: Color = Color.WHITE
## Сколько фаз у этого босса.
var phases: int = 3
## Склад пуль противника.
var bullet_pool: Node = null
## Убит бронебойным патроном.
var killed_by_ap: bool = false
## Метки на теле. У командира обычно пусто.
var affixes: Array = []

## Текущая фаза по остатку здоровья.
var phase: int = 1
## Здоровье на старте, для доли фазы.
var _max_hp: int = 36
## Остаток замаха.
var _wind: float = 0.0
## Остаток исполнения удара после замаха.
var _busy: float = 0.0
## Пауза до следующего замаха.
var _cool: float = 0.0
## Имя текущего приёма.
var _attack: StringName = &""
## Направление удара по полу.
var _aim: Vector3 = Vector3.FORWARD
## Идёт таран.
var _charging: bool = false
## Идёт боковой рывок.
var _sliding: bool = false
## Направление бокового рывка.
var _slide_dir: Vector3 = Vector3.RIGHT
## Таран уже ударил игрока в этом рывке.
var _hurt: bool = false
## Остаток оглушения после стены.
var _stun: float = 0.0
## Чередование удара по земле и удара в упор у склада.
var _alt: bool = false
## Фаза, на которой уже вызвали свиту.
var _called_phase: int = 1
## Таймер пополнения свиты.
var _escort: float = 0.0
## Обломок в укрытие уже брошен в этой фазе.
var _threw: bool = false
## Укрытие, в которое летит обломок.
var _rubble: Node = null
## Сколько тиков луча ещё осталось.
var _volley: int = 0
## Пауза между тиками луча.
var _volley_tick: float = 0.0
## Остаток отбрасывания.
var _knock: Vector3 = Vector3.ZERO
## Луч замаха командира на полу.
var _laser: MeshInstance3D
## Линия рывка командира на полу.
var _dash_line: MeshInstance3D
## Метка точки призыва командира.
var _portal: MeshInstance3D
## Материал тела командира.
var _material: StandardMaterial3D
## Точка, куда смотрит таран или очередь.
var _charge_at: Vector3 = Vector3.ZERO
## Точка метки призыва.
var _portal_at: Vector3 = Vector3.ZERO
## Сколько выстрелов очереди ещё осталось.
var _burst_left: int = 0
## Пауза между выстрелами очереди.
var _burst_gap: float = 0.0
## Пауза до следующей очереди.
var _burst_cool: float = 0.0
## Сколько выстрелов очереди уже выпущено.
var _burst_fired: int = 0


## Укрытие, за которым сейчас стоит игрок.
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


## Кладёт снаряд в точку, где игрок стоит в конце замаха.
func _mortar(player: Node3D) -> void:
	for index: int in 5:
		var angle := float(index) / 5.0 * TAU
		# Пять точек кольцом в 2,2 м вокруг игрока.
		var spot := player.global_position + Vector3(cos(angle), 0.0, sin(angle)) * 2.2
		_lob(spot)


## Снимает здоровье игроку этим ударом босса.
func _strike(player: Node, amount: int) -> void:
	if player == null or amount <= 0 or not player.has_method(&"take_damage"):
		return
	player.call(&"take_damage", amount, Text.enemy_name(kind), false)


## Дистанция до игрока по полу, без высоты.
func _flat_distance(player: Node3D) -> float:
	var offset := player.global_position - global_position
	offset.y = 0.0
	return offset.length()


## Игрок ещё внутри радиуса удара.
func _near(player: Node3D, place: Vector3, reach: float) -> bool:
	var offset := player.global_position - place
	offset.y = 0.0
	return offset.length() <= reach


## Игрок в дуге перед боссом, а не за спиной.
func _in_arc(player: Node3D, reach: float, min_dot: float) -> bool:
	var offset := player.global_position - global_position
	offset.y = 0.0
	if offset.length() > reach:
		return false
	if offset.length_squared() < 0.04:
		return true
	return _aim.dot(offset.normalized()) >= min_dot


## Игрок остался в луче и получает урон очереди.
func _on_beam(player: Node3D) -> bool:
	var offset := player.global_position - global_position
	offset.y = 0.0
	var along := offset.dot(_aim)
	if along < 0.4 or along > Config.BOSS_BEAM_LENGTH:
		return false
	# Поперечное расстояние до оси луча не больше ширины луча.
	return (offset - _aim * along).length() <= Config.BOSS_BEAM_WIDTH


## Удар по площади вокруг босса.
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
			cover.call(&"take_damage", Config.COVER_SMASH)


## Очередь или одиночный выстрел босса в игрока.
func _shoot(harm: int = -1) -> void:
	if bullet_pool == null:
		return
	if not bool(bullet_pool.call(&"try_enemy_slot")):
		return
	var bullet := bullet_pool.call(&"acquire") as Node
	if bullet == null:
		return
	var origin := global_position + _aim * 0.8
	origin.y = Config.BULLET_HEIGHT
	var damage := Config.BOSS_SHOT if harm < 0 else harm
	bullet.call(&"launch", _aim, origin, false, damage, false, 28.0)
	var speaker := get_tree().get_first_node_in_group(&"sound")
	if speaker != null and speaker.has_method(&"enemy_shot"):
		speaker.call(&"enemy_shot", &"shooter", origin)
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null:
		night.call(&"mark_flash", self)


## Бросает обломок в укрытие, у которого стоит игрок.
func _lob(target: Vector3) -> void:
	var shell := Node3D.new()
	shell.set_script(GrenadeScript)
	var host := get_tree().current_scene
	if host == null:
		host = get_parent()
	host.add_child(shell)
	shell.call(&"launch", global_position + Vector3(0.0, 1.2, 0.0), target)
	shell.set_meta(&"blast_kind", &"grenade")


## Ломает укрытие, в которое босс упёрся корпусом.
func _break_touched() -> void:
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null or not cover.has_method(&"take_damage"):
			continue
		if global_position.distance_to(cover.global_position) > 1.7:
			continue
		cover.call(&"take_damage", Config.COVER_SMASH)


## Босс дошёл до стены арены и оглушается.
func _hit_wall() -> bool:
	for index: int in get_slide_collision_count():
		var hit := get_slide_collision(index)
		var other := hit.get_collider()
		if not other is CollisionObject3D:
			continue
		var layer := (other as CollisionObject3D).collision_layer
		# Стена мира, не укрытие и не пол: нормаль почти горизонтальная.
		if (layer & Config.LAYER_WORLD) == 0 or (layer & Config.LAYER_COVER) != 0:
			continue
		if absf(hit.get_normal().y) < 0.45:
			return true
	return false


## Ломает колонну на пути тарана.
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
		best.call(&"take_damage", Config.COVER_SMASH)


## Игрок всё ещё на линии, куда босс смотрел в начале замаха.
func _along_aim(player: Node3D) -> bool:
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	if to_player.length_squared() < 0.01:
		return true
	return _aim.dot(to_player.normalized()) > 0.82 and to_player.length() < 16.0


## Точка на игроке, куда смотрит лазер и выстрел.
func _aim_point(player: Node3D) -> Vector3:
	if _attack == &"laser" or _attack == &"break":
		return global_position + _aim * 8.0
	return player.global_position


## Показывает или гасит лазер замаха.
func _show_laser(target: Vector3, show: bool) -> void:
	var laser_attack := (
		_attack == &"laser" or _attack == &"break" or _attack == &"slam"
	)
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


## Снимает босса с тактики, когда узел уходит со сцены.
func _exit_tree() -> void:
	var tactics := get_tree().get_first_node_in_group(&"tactics")
	if tactics != null and tactics.has_method(&"clear_boss"):
		tactics.call(&"clear_boss", self)
	_drop_fx()


## Отдаёт это тело тактике как текущего босса.
func _bind_boss() -> void:
	var tactics := get_tree().get_first_node_in_group(&"tactics")
	if tactics != null and tactics.has_method(&"bind_boss"):
		tactics.call(&"bind_boss", self)


## Короткий звук появления или смены фазы.
func _cue(hz: float) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"cue", hz)


## Вспышка и обломки в момент смерти.
func _drop_fx() -> void:
	if _laser != null:
		_laser.queue_free()
		_laser = null
	if _dash_line != null:
		_dash_line.queue_free()
		_dash_line = null
	if _portal != null:
		_portal.queue_free()
		_portal = null


## Линия рывка или очереди по полу в точку удара.
func _show_dash_line(target: Vector3, show: bool) -> void:
	if not show:
		if _dash_line != null:
			_dash_line.visible = false
		return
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
		add_child(_dash_line)
	_dash_line.visible = show
	if not show:
		return
	var from := global_position
	from.y = 0.05
	var to := target
	to.y = 0.05
	var length := maxf(from.distance_to(to), 0.4)
	_dash_line.global_position = (from + to) * 0.5
	if from.distance_squared_to(to) > 0.05:
		_dash_line.look_at(to, Vector3.UP)
	_dash_line.scale = Vector3(1.0, 1.0, length)


## Метка на полу у двери: собака заходит сюда после паузы.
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
	add_child(_portal)
	_portal.global_position = at


## Ближайшая дверь, иначе ближайшая точка появления.
func _summon_at() -> Vector3:
	var best := Vector3.ZERO
	var score := 999.0
	var found := false
	for node in get_tree().get_nodes_in_group(&"doors"):
		var door := node as Node3D
		if door == null:
			continue
		var dist := global_position.distance_to(door.global_position)
		if dist < score:
			score = dist
			best = door.global_position
			found = true
	if found:
		return best
	var points: Array = []
	if SceneContext.current != null and SceneContext.current.room_run != null:
		points = SceneContext.current.room_run.spawn_points()
	else:
		var scene := get_tree().current_scene
		if scene != null and scene.has_method(&"_spawn_points"):
			points = scene.call(&"_spawn_points")
	for raw: Variant in points:
		if not (raw is Vector3):
			continue
		var dist := global_position.distance_to(raw)
		if dist < score:
			score = dist
			best = raw
			found = true
	if found:
		return best
	return global_position + _aim * 2.4


## Смерть босса: эффекты и сигнал конца помещения.
func _die() -> void:
	if bool(get_meta(&"dead", false)):
		return
	set_meta(&"dead", true)
	_drop_fx()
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


## Собирает сетку, капсулу и лазер.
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


## Красит тело. На замахе цвет другой.
func _paint(wind: bool) -> void:
	if _material == null:
		return
	var tint := Color(1.0, 0.55, 0.15) if wind else color
	_material.albedo_color = tint
	_material.emission = tint
	_material.emission_energy_multiplier = Config.ENEMY_EMISSION_ENERGY
	Affix.apply_flash(self, _material)


## Поворачивает корпус к направлению удара.
func _face(direction: Vector3) -> void:
	look_at(global_position + direction, Vector3.UP)


## Доигрывает отбрасывание, если босса сдвинули.
func _apply_knock(delta: float) -> void:
	if _knock.length_squared() < 0.0001:
		return
	velocity += _knock
	_knock = _knock.move_toward(Vector3.ZERO, Config.RAW_KNOCK_DECAY * delta)


## Держит корпус на высоте пола, без провала и взлёта.
func _lock_y() -> void:
	Steer.unstick(self)
	# Капсула командира выше рядового. Общая высота глаз рядового утапливала тело в пол, и move_and_slide не доходил до удара в упор.
	var stand := Config.ENEMY_HEIGHT * 0.5
	var shape_node := get_child(0) as CollisionShape3D
	if shape_node != null and shape_node.shape is CapsuleShape3D:
		stand = (shape_node.shape as CapsuleShape3D).height * 0.5
	Steer.keep_height(self, stand)
