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
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
const Predict := preload("res://scripts/actors/predict.gd")
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")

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
var shield_raised: bool = true
var _gun_left: int = 0
var _gun_gap: float = 0.0
var _gun_reload: float = 0.0
var _hang: float = 0.0
var _aim_dir: Vector3 = Vector3.FORWARD
var _last_seen: Vector3 = Vector3.ZERO
var _saw: bool = false
var _armed: bool = false
var _aura_mark: MeshInstance3D


## Собирает тяжёлого, щит, гранатомётчика, подрывника или элиту и отдаёт их тактике.
func _ready() -> void:
	_max_hp = hp
	add_to_group(&"enemies")
	_grenade_wait = Config.GRENADE_INTERVAL
	_telegraph = 0.0
	collision_layer = Config.LAYER_ENEMY
	collision_mask = Config.MASK_BODY
	motion_mode = MOTION_MODE_FLOATING
	max_slides = Config.ENEMY_MAX_SLIDES
	safe_margin = 0.05
	set_meta(&"home_mask", collision_mask)
	_build_body()
	_spawn_cue()
	Affix.dress(self)
	Squad.attach(self)
	if behavior == &"shield":
		shield_hp = Config.SHIELD_POOL
		shield_raised = true
	elif behavior == &"heavy":
		armor = Config.HEAVY_ARMOR
		plate_front = Config.HEAVY_PLATE_FRONT
		plate_side = Config.HEAVY_PLATE_SIDE
	elif behavior == &"elite" or behavior == &"officer":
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
	Steer.wake(self)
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
	Steer.wake(self)


## Входящий урон после брони, пластины и меток.
func take_damage(amount: int) -> void:
	if hp <= 0 or SpawnEntry.locked(self):
		return
	amount = Affix.filter(self, amount)
	if amount <= 0:
		return
	hp -= amount
	if hp <= 0:
		_die()


## Выбирает действие роли: удар, бросок, подрыв или шаг к игроку.
func _physics_process(delta: float) -> void:
	if hp <= 0 or not _match_running() or SpawnEntry.locked(self):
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
		and bool(siege.call(&"tick_actor", self, player, _pace()))
	):
		return
	var night := get_tree().get_first_node_in_group(&"night")
	if (
		night != null
		and bool(night.call(&"tick_night", self, player, _pace()))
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
	var far := Steer.is_far(self, player)
	var urgent := (
		_telegraph > 0.0
		or _gun_left > 0
		or _stagger > 0.0
		or _hang > 0.0
		or _gun_reload > 0.0
		or distance <= melee_range
	)
	if far:
		if offset.length() > Config.AIM_RAY_EPSILON:
			velocity = offset.normalized() * _pace()
		Steer.finish_move(self, true, true, distance, false)
		_lock_y()
		return
	if not Steer.think_now(self, urgent):
		Steer.coast_combat(self, delta)
		Steer.finish_move(
			self,
			velocity.length_squared() > 0.0004,
			false,
			distance,
			Squad.may_shoot(self) or Squad.may_melee(self),
		)
		_lock_y()
		return
	var direction := Vector3.FORWARD
	if distance > Config.AIM_RAY_EPSILON:
		direction = offset / distance
	if behavior == &"grenadier":
		_act_grenadier(delta, player, direction, distance)
	elif behavior == &"sapper":
		_act_sapper(delta, player, direction, distance)
	elif behavior == &"heavy":
		_act_heavy(delta, player, direction, distance)
	elif behavior == &"shield":
		_act_shield(delta, player, direction, distance)
	elif behavior == &"elite":
		_act_elite(delta, player, direction, distance)
	elif behavior == &"officer":
		_act_officer(delta, player, direction, distance)
	else:
		_act_melee(delta, player, direction, distance)
	Steer.finish_move(
		self,
		velocity.length_squared() > 0.0004 or _telegraph > 0.0,
		false,
		distance,
		Squad.may_shoot(self) or Squad.may_melee(self),
	)
	_lock_y()
	_paint(distance < melee_range * 2.0)


## Снимает тело с тактики.
func _exit_tree() -> void:
	Squad.detach(self)


## Какая атака сейчас разрешена карточкой этой роли.
func _attack_key() -> StringName:
	match behavior:
		&"heavy":
			return &"heavy_burst"
		&"shield":
			return &"shield_bash" if _hang < 0.0 and _gun_left <= 0 else &"shield_burst"
		&"elite":
			return &"elite_bash" if _gun_left <= 0 and _telegraph <= 0.0 else &"elite_burst"
		&"officer":
			return &"officer_burst"
		&"grenadier":
			return &"grenade_lob"
		&"sapper":
			return &"sapper_blast"
		_:
			return &"heavy_burst"


## Ближний удар после замаха, если жетон тактики выдан.
func _act_melee(delta: float, player: Node, direction: Vector3, distance: float) -> void:
	var dest := Squad.goal(self, player.global_position)
	var reach := melee_range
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
			velocity = Vector3(around.x, 0.0, around.z) * _pace()
			_face(around)
		else:
			velocity = Vector3.ZERO
		return
	velocity = Vector3.ZERO
	_face(direction)
	_melee_wait -= Steer.cool_delta(self, delta)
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
				velocity = Vector3(around.x, 0.0, around.z) * _pace()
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
			velocity = Vector3(around.x, 0.0, around.z) * _pace()
			_face(around)
		return
	if _step_off_landing():
		return
	velocity = Vector3.ZERO
	_face(direction)
	_grenade_wait -= Steer.cool_delta(self, delta)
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
		_armed = false
		_telegraph = 0.0
		velocity = to_goal.normalized() * _pace()
		_face(to_goal.normalized())
		return
	velocity = Vector3.ZERO
	if not _armed:
		_armed = true
		_telegraph = Config.attack_warn(&"sapper_blast")
		_cue(float(Config.TELEGRAPHS[&"sapper_blast"]["hz"]))
	_telegraph -= delta
	if _telegraph > 0.0:
		return
	_explode()


## Пулемётчик: пост 10–16 м, очередь 12×4, медленный поворот, отход от ближнего.
func _act_heavy(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_note_seen(player, direction)
	if distance < Config.HEAVY_CLOSE:
		_gun_left = 0
		_telegraph = 0.0
		_walk_post(player)
		return
	if _gun_reload > 0.0:
		_gun_reload -= Steer.cool_delta(self, delta)
		velocity = Vector3.ZERO
		_face(_aim_dir)
		return
	if _gun_left > 0:
		_turn_slow(delta)
		_gun_gap -= delta
		velocity = Vector3.ZERO
		if _gun_gap <= 0.0:
			_gun_shot(Config.HEAVY_DAMAGE, Config.HEAVY_SPREAD)
			_gun_left -= 1
			_gun_gap = Config.HEAVY_GAP
			if _gun_left <= 0:
				_gun_reload = Config.HEAVY_RELOAD
		return
	if _telegraph > 0.0:
		_telegraph -= delta
		velocity = Vector3.ZERO
		_face(direction)
		if _telegraph <= 0.0:
			_gun_left = Config.HEAVY_BURST
			_gun_gap = 0.0
		return
	if not _at_post(player, 2.2) or not Squad.may_shoot(self):
		_walk_post(player)
		return
	velocity = Vector3.ZERO
	_face(direction)
	_aim_dir = direction
	_gun_wait_ready(delta, &"heavy_burst")


## Щит: очередь 3×6, щит опущен на замахе, очереди, 1 с после и перезарядке.
func _act_shield(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_note_seen(player, direction)
	if distance <= melee_range and Squad.may_melee(self) and _gun_left <= 0:
		shield_raised = false
		_act_melee(delta, player, direction, distance)
		return
	if _gun_reload > 0.0:
		shield_raised = false
		_gun_reload -= Steer.cool_delta(self, delta)
		velocity = Vector3.ZERO
		if _gun_reload <= 0.0:
			shield_raised = true
		return
	if _hang > 0.0:
		shield_raised = false
		_hang -= delta
		velocity = Vector3.ZERO
		_face(direction)
		if _hang <= 0.0:
			_gun_reload = Config.SHIELD_RELOAD
		return
	if _gun_left > 0:
		shield_raised = false
		_gun_gap -= delta
		velocity = direction * Config.SHIELD_SPEED
		_face(direction)
		if _gun_gap <= 0.0:
			_gun_shot(Config.SHIELD_DAMAGE, 0.06)
			_gun_left -= 1
			_gun_gap = Config.SHIELD_GAP
			if _gun_left <= 0:
				_hang = Config.SHIELD_HANG
		return
	if _telegraph > 0.0:
		shield_raised = false
		_telegraph -= delta
		velocity = Vector3.ZERO
		_face(direction)
		if _telegraph <= 0.0:
			_gun_left = Config.SHIELD_BURST
			_gun_gap = 0.0
		return
	shield_raised = true
	_walk_post(player)
	if distance > 2.4 and Squad.may_shoot(self) and Steer.sees(self, player.global_position):
		_gun_wait_ready(delta, &"shield_burst")


## Ветеран: точные очереди 3×8, сдвиг 3–5 м, в упор редкий приклад.
func _act_elite(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_note_seen(player, direction)
	if distance < Config.ELITE_CLOSE and _gun_left <= 0 and _telegraph <= 0.0:
		if Squad.may_melee(self) and randf() < Config.ELITE_BASH_CHANCE:
			_act_melee(delta, player, direction, distance)
			return
		_walk_post(player)
		return
	if _gun_reload > 0.0:
		_gun_reload -= Steer.cool_delta(self, delta)
		_sidestep_post(player)
		return
	if _gun_left > 0:
		_gun_gap -= delta
		velocity = Vector3.ZERO
		_face(direction)
		if _gun_gap <= 0.0:
			_gun_shot(Config.ELITE_DAMAGE, Config.ELITE_SPREAD)
			_gun_left -= 1
			_gun_gap = Config.ELITE_GAP
			if _gun_left <= 0:
				_gun_reload = Config.ELITE_WAIT
				Squad.told_shot(self)
		return
	if _telegraph > 0.0:
		_telegraph -= delta
		velocity = Vector3.ZERO
		_face(direction)
		if _telegraph <= 0.0:
			_gun_left = Config.ELITE_BURST
			_gun_gap = 0.0
		return
	if not _at_post(player, 2.0) or not Squad.may_shoot(self):
		_walk_post(player)
		return
	velocity = Vector3.ZERO
	_face(direction)
	_gun_wait_ready(delta, &"elite_burst")


## Офицер: аура 7 м, слабые очереди, отход от ближнего, без удара в упор.
func _act_officer(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_note_seen(player, direction)
	if _aura_mark != null:
		_aura_mark.visible = true
	if distance < Config.OFFICER_CLOSE:
		_gun_left = 0
		_telegraph = 0.0
		_walk_post(player)
		return
	if _gun_reload > 0.0:
		_gun_reload -= Steer.cool_delta(self, delta)
		velocity = Vector3.ZERO
		return
	if _gun_left > 0:
		_gun_gap -= delta
		velocity = Vector3.ZERO
		_face(direction)
		if _gun_gap <= 0.0:
			_gun_shot(Config.OFFICER_DAMAGE, 0.05)
			_gun_left -= 1
			_gun_gap = 0.2
			if _gun_left <= 0:
				_gun_reload = Config.OFFICER_WAIT
		return
	if _telegraph > 0.0:
		_telegraph -= delta
		velocity = Vector3.ZERO
		_face(direction)
		if _telegraph <= 0.0:
			_gun_left = Config.OFFICER_BURST
			_gun_gap = 0.0
		return
	if not _at_post(player, 2.0) or not Steer.sees(self, player.global_position):
		_walk_post(player)
		return
	velocity = Vector3.ZERO
	_face(direction)
	_gun_wait_ready(delta, &"officer_burst")


func _gun_wait_ready(_delta: float, attack: StringName) -> void:
	_aim_dir = _aim_dir if _aim_dir.length_squared() > 0.01 else Vector3.FORWARD
	_telegraph = Config.attack_warn(attack)
	_cue(float(Config.TELEGRAPHS[attack]["hz"]))


func _note_seen(player: Node3D, direction: Vector3) -> void:
	_saw = Steer.sees(self, player.global_position)
	if _saw:
		_last_seen = player.global_position
		_aim_dir = direction
	elif _last_seen.length_squared() < 0.01:
		_last_seen = player.global_position


func _turn_slow(delta: float) -> void:
	var want := _aim_dir
	if not _saw:
		var to_last := _last_seen - global_position
		to_last.y = 0.0
		if to_last.length_squared() > 0.01:
			want = to_last.normalized()
	var now := -global_transform.basis.z
	now.y = 0.0
	if now.length_squared() < 0.01:
		now = Vector3.FORWARD
	else:
		now = now.normalized()
	var yaw := now.signed_angle_to(want, Vector3.UP)
	var step := clampf(yaw, -Config.HEAVY_TURN * delta, Config.HEAVY_TURN * delta)
	_aim_dir = now.rotated(Vector3.UP, step)
	_face(_aim_dir)


func _walk_post(player: Node3D) -> void:
	var dest := Squad.goal(self, player.global_position)
	var goal := Steer.move_target(self, dest)
	var step := goal - global_position
	step.y = 0.0
	if step.length() > Config.AIM_RAY_EPSILON:
		var around := step / step.length()
		velocity = Vector3(around.x, 0.0, around.z) * _pace()
		_face(around)
	else:
		velocity = Vector3.ZERO


func _sidestep_post(player: Node3D) -> void:
	var dest := Squad.goal(self, player.global_position)
	var span := randf_range(Config.ELITE_REPOST_MIN, Config.ELITE_REPOST_MAX)
	var right := _aim_dir.cross(Vector3.UP)
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var side := dest + right * span
	var step := Steer.move_target(self, side) - global_position
	step.y = 0.0
	if step.length_squared() < 0.01:
		velocity = Vector3.ZERO
	else:
		velocity = _pace() * 1.35 * step.normalized()


func _at_post(player: Node3D, slack: float) -> bool:
	if not Squad.bound(self):
		var dist := global_position.distance_to(player.global_position)
		var hold := Config.SHOOTER_POST_MIN
		if behavior == &"elite" or behavior == &"officer":
			hold = Config.ELITE_POST_MIN
		elif behavior == &"heavy":
			hold = Config.HEAVY_POST_MIN
		return dist >= hold - slack
	return global_position.distance_to(Squad.goal(self, player.global_position)) <= slack


func _pace() -> float:
	return Steer.pace(get_tree(), speed, self)


func _gun_shot(harm: int, spread: float) -> void:
	var forward := _aim_dir
	if not _saw:
		var to_last := _last_seen - global_position
		to_last.y = 0.0
		if to_last.length_squared() > 0.01:
			forward = to_last.normalized()
	if forward.length_squared() < Config.AIM_RAY_EPSILON:
		return
	forward = forward.rotated(Vector3.UP, randf_range(-spread, spread))
	if bullet_pool == null:
		return
	if not bool(bullet_pool.call(&"try_enemy_slot")):
		return
	var bullet := bullet_pool.call(&"acquire") as Node
	if bullet == null:
		return
	var origin := global_position + forward * Config.MUZZLE_DISTANCE
	origin.y = Config.BULLET_HEIGHT
	bullet.call(&"launch", forward, origin, false, harm, false, Config.ENEMY_BULLET_SPEED)
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null:
		night.call(&"mark_flash", self)
	if behavior != &"officer":
		Squad.told_shot(self)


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
	velocity = offset.normalized() * _pace()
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
	velocity = away.normalized() * _pace()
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
	var bag = null if SceneContext.current == null else SceneContext.current.loot
	if bag == null:
		var scene := get_tree().current_scene
		bag = null if scene == null else scene.get("loot")
	if bag != null:
		bag.drop_kill_ammo(global_position, self)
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
	if behavior == &"shield" or behavior == &"elite" or behavior == &"officer":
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
	if behavior == &"officer":
		_aura_mark = MeshInstance3D.new()
		var ring := CylinderMesh.new()
		ring.top_radius = Config.OFFICER_AURA
		ring.bottom_radius = Config.OFFICER_AURA
		ring.height = 0.04
		_aura_mark.mesh = ring
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = Color(0.95, 0.82, 0.25, 0.35)
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.emission_enabled = true
		ring_mat.emission = Color(0.95, 0.75, 0.2)
		_aura_mark.material_override = ring_mat
		_aura_mark.position = Vector3(0.0, -0.62, 0.0)
		add_child(_aura_mark)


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
