## Тяжёлый, щит, гранатомётчик, подрывник и элита. Поведение задаёт строка каталога.
## У бегуна и стрелка свои скрипты, чтобы общий _die не выдал патроны дважды.
## Док: docs/DESIGN_BIBLE.md › 6. Враги
extends CharacterBody3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const GrenadeScript := preload("res://scripts/world/grenade.gd")
const Steer := preload("res://scripts/actors/steer.gd")
const Squad := preload("res://scripts/actors/squad.gd")
const Affix := preload("res://scripts/actors/affix.gd")
const Harm := preload("res://scripts/combat/harm.gd")
const Predict := preload("res://scripts/actors/predict.gd")

## Вид из каталога: тяжёлый, щит, элита и другие.
var kind: StringName = &"heavy"
## Какое действие крутить каждый кадр.
var behavior: StringName = &"heavy"
## Текущее здоровье.
var hp: int = 1
var speed: float = 2.0
var color: Color = Color.WHITE
var melee_damage: int = 25
var melee_range: float = 1.3
var melee_cooldown: float = 1.0
var bullet_pool: Node = null
var killed_by_ap: bool = false
## Метки на этом теле.
var affixes: Array = []
var _max_hp: int = 1

var _melee_wait: float = 0.0
var _telegraph: float = 0.0
var _grenade_wait: float = 0.0
var _stagger: float = 0.0
var _knock: Vector3 = Vector3.ZERO
var _material: StandardMaterial3D
var _mark: MeshInstance3D
var _fall_mark: MeshInstance3D
var _fall_point: Vector3 = Vector3.ZERO
var _fall_ready: bool = false
var _exploded: bool = false
var armor: float = 0.0
var shield_hp: int = 0
var plate_front: int = 0
var plate_side: int = 0
var front_open: bool = false
var side_open: bool = false


## Собирает тяжёлого, щит, гранатомётчика, подрывника или элиту и отдаёт их тактике.
func _ready() -> void:
	_max_hp = hp
	add_to_group(&"enemies")
	_grenade_wait = Config.GRENADE_INTERVAL
	_telegraph = 0.0
	collision_layer = Config.LAYER_ENEMY
	collision_mask = Config.MASK_SOLID
	motion_mode = MOTION_MODE_FLOATING
	max_slides = 4
	_build_body()
	_spawn_cue()
	Affix.dress(self)
	Squad.attach(self)
	if behavior == &"shield":
		shield_hp = Config.SHIELD_POOL
	elif behavior == &"heavy":
		armor = Config.HEAVY_ARMOR
		plate_front = Config.HEAVY_PLATE_FRONT
		plate_side = Config.HEAVY_PLATE_SIDE
	elif behavior == &"elite":
		armor = Config.ELITE_ARMOR


## Пластина или щит съедают удар раньше здоровья.
func absorb_hit(
	amount: int,
	travel: Vector3,
	_ricochets: int,
	armor_piercing: bool,
	head: bool = false,
) -> void:
	var kind: StringName = &"ap" if armor_piercing else &"fmj"
	Harm.strike(self, amount, travel, kind, head)


## Взрыв и пуля с явным типом. Не подменяет AP на FMJ.
func hurt(amount: int, kind: StringName, travel: Vector3, head: bool = false) -> void:
	Harm.strike(self, amount, travel, kind, head)


## Обычный удар: отброс и оглушение, если броню уже прошли.
func apply_raw_hit(from_position: Vector3) -> void:
	var away: Vector3 = global_position - from_position
	away.y = 0.0
	if away.length_squared() < Config.AIM_RAY_EPSILON:
		away = Vector3.FORWARD
	else:
		away = away.normalized()
	_knock = away * Config.RAW_KNOCKBACK
	_stagger = Config.RAW_STAGGER_TIME


## Входящий урон после брони, пластины и меток.
func take_damage(amount: int) -> void:
	if hp <= 0:
		return
	amount = Affix.filter(self, amount)
	if amount <= 0:
		return
	hp -= amount
	if hp <= 0:
		_die()


## Выбирает действие роли: удар, бросок, подрыв или шаг к игроку.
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
	var siege := get_tree().get_first_node_in_group(&"siege")
	if (
		siege != null
		and bool(siege.call(&"tick_actor", self, player, Steer.pace(get_tree(), speed)))
	):
		return
	var night := get_tree().get_first_node_in_group(&"night")
	if (
		night != null
		and bool(night.call(&"tick_night", self, player, Steer.pace(get_tree(), speed)))
	):
		return
	if _avoid_grenade():
		_paint(false)
		return
	if _stagger > 0.0:
		_stagger -= delta
		velocity = _knock
		_knock = _knock.move_toward(Vector3.ZERO, Config.RAW_KNOCK_DECAY * delta)
		Steer.apart(self)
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
	Steer.apart(self)
	move_and_slide()
	_lock_y()
	_paint(distance < melee_range * 2.0)


## Снимает тело с тактики.
func _exit_tree() -> void:
	Squad.detach(self)


## Какая атака сейчас разрешена карточкой этой роли.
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


## Ближний удар после замаха, если жетон тактики выдан.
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


## Бросок: 60% в маршрут, 40% в укрытие. Круг на полу 0,6 с в точке падения.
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
	elif distance > Config.SHOOTER_RANGE:
		var chase := Steer.move_target(self, player.global_position)
		var step := chase - global_position
		step.y = 0.0
		if step.length() > Config.AIM_RAY_EPSILON:
			var around := step / step.length()
			velocity = Vector3(around.x, 0.0, around.z) * Steer.pace(get_tree(), speed)
			_face(around)
		return
	if _step_off_landing():
		return
	velocity = Vector3.ZERO
	_face(direction)
	_grenade_wait -= delta
	if _grenade_wait <= Config.GRENADE_FLOOR_WARN:
		_commit_landing(player)
		_show_fall(true)
	if _grenade_wait > Config.attack_warn(&"grenade_lob"):
		return
	_telegraph = _grenade_wait
	if _grenade_wait > 0.0:
		return
	_throw_at(_fall_point if _fall_ready else player.global_position)
	_clear_landing()
	_grenade_wait = Config.GRENADE_INTERVAL


## Подрыв ближайшего укрытия, за которым прячется игрок.
func _act_sapper(delta: float, player: Node3D, _direction: Vector3, distance: float) -> void:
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


## 60% предсказанный маршрут, 40% ящик. Проверка может зафиксировать долю.
func _commit_landing(player: Node3D) -> void:
	if _fall_ready:
		return
	var cover_shot := false
	if has_meta(&"cover_shot"):
		cover_shot = get_meta(&"cover_shot") == true
	else:
		cover_shot = randf() >= Config.GRENADE_PRED_SHARE
	if cover_shot:
		var cover := Squad.cover(self)
		if cover == null:
			cover = _nearest_cover()
		_fall_point = cover.global_position if cover != null else player.global_position
	else:
		var t := maxf(_grenade_wait, 0.0) + Config.GRENADE_TIME
		_fall_point = Predict.point(self, player, t, get_instance_id())
	_fall_ready = true


func _clear_landing() -> void:
	_fall_ready = false
	_show_fall(false)


func _show_fall(show: bool) -> void:
	if _fall_mark == null:
		return
	_fall_mark.visible = show
	if show:
		_fall_mark.global_position = Vector3(_fall_point.x, 0.04, _fall_point.z)


func _step_off_landing() -> bool:
	if not _fall_ready:
		return false
	var offset := global_position - _fall_point
	offset.y = 0.0
	if offset.length() > Config.BLAST_RADIUS or offset.length_squared() < Config.AIM_RAY_EPSILON:
		return false
	velocity = offset.normalized() * Steer.pace(get_tree(), speed)
	_face(offset.normalized())
	return true


## Кладёт гранату в конкретную точку.
func _throw_at(lead: Vector3) -> void:
	var grenade := Node3D.new()
	grenade.set_script(GrenadeScript)
	var scene := get_tree().current_scene
	if scene == null:
		return
	scene.add_child(grenade)
	grenade.call("launch", global_position, lead)
	Squad.told_shot(self)


## Взрыв гранаты: урон, укрытия и огонь.
func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null:
		effects.call("explode", global_position, self)
	_die()


## Шаг в сторону от своей же гранаты.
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
		var far := offset.length() > Config.BLAST_RADIUS
		if far or offset.length_squared() < Config.AIM_RAY_EPSILON:
			continue
		away += offset.normalized()
	if away.length_squared() < Config.AIM_RAY_EPSILON:
		return false
	velocity = away.normalized() * Steer.pace(get_tree(), speed)
	_face(away.normalized())
	Steer.apart(self)
	move_and_slide()
	_lock_y()
	return true


## Ближайшее живое укрытие.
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


## Смерть этой роли. Патроны роняет один раз, без второго скрипта.
func _die() -> void:
	if bool(get_meta(&"dead", false)):
		return
	set_meta(&"dead", true)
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


## Красит тело по состоянию: замах, оглушение, обычный шаг.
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
		_mark.visible = (
			_telegraph > 0.0 and str(Config.TELEGRAPHS[_attack_key()].get("visual", &"")) == "floor"
		)
	Affix.apply_flash(self, _material)


## Поворот корпуса к цели.
func _face(direction: Vector3) -> void:
	var aim := global_position + direction
	aim.y = global_position.y
	if global_position.distance_squared_to(aim) < Config.AIM_RAY_EPSILON:
		return
	look_at(aim, Vector3.UP)


## Высота корпуса над полом.
func _lock_y() -> void:
	Steer.unstick(self)
	Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)


## Собирает сетку под вид из каталога.
func _build_body() -> void:
	var shape_node := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = Config.body_radius(kind)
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
	elif behavior == &"heavy":
		var heavy_mesh := BoxMesh.new()
		heavy_mesh.size = Vector3(0.8, 1.5, 0.8)
		mesh_node.mesh = heavy_mesh
	else:
		var mesh := CapsuleMesh.new()
		mesh.radius = Config.body_radius(kind)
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
	_fall_mark = MeshInstance3D.new()
	var fall_disc := CylinderMesh.new()
	fall_disc.top_radius = 1.1
	fall_disc.bottom_radius = 1.1
	fall_disc.height = 0.04
	_fall_mark.mesh = fall_disc
	var fall_mat := StandardMaterial3D.new()
	fall_mat.albedo_color = Config.TELEGRAPH_FLOOR
	fall_mat.emission_enabled = true
	fall_mat.emission = Config.TELEGRAPH_FLOOR
	fall_mat.emission_energy_multiplier = 3.6
	_fall_mark.material_override = fall_mat
	_fall_mark.visible = false
	_fall_mark.top_level = true
	add_child(_fall_mark)


## Меняет пропорции сетки: щит шире, элита выше.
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


## Звук появления.
func _spawn_cue() -> void:
	_cue(float(Config.SPAWN_HZ.get(behavior, 120.0)))


## Короткий звук.
func _cue(hz: float) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"cue", hz)


## Бой ещё идёт, меню и пауза этот шаг не крутят.
func _match_running() -> bool:
	return RunState.is_running(get_tree())
