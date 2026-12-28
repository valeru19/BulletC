## Тяжёлый, щит, гранатомётчик, подрывник и элита. Поведение задаёт строка каталога.
## Гранатомётчик — act_grenadier.gd (пост, ожидание, замах). Остальные act_* пока без FSM.
## У бегуна и стрелка свои скрипты, чтобы общий _die не выдал патроны дважды.
## Док: docs/DESIGN_BIBLE.md › 6. Враги
extends CharacterBody3D

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
const Affix := preload("res://scripts/actors/enemies/core/affix.gd")
const Harm := preload("res://scripts/combat/harm.gd")
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")
const Tension := preload("res://scripts/world/tension.gd")
const ActHeavy := preload("res://scripts/actors/enemies/roles/act_heavy.gd")
const ActShield := preload("res://scripts/actors/enemies/roles/act_shield.gd")
const ActElite := preload("res://scripts/actors/enemies/roles/act_elite.gd")
const ActGrenadier := preload("res://scripts/actors/enemies/roles/act_grenadier.gd")
const ActSapper := preload("res://scripts/actors/enemies/roles/act_sapper.gd")
const ActOfficer := preload("res://scripts/actors/enemies/roles/act_officer.gd")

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
var _heavy_mod := ActHeavy.new()
var _shield_mod := ActShield.new()
var _elite_mod := ActElite.new()
var _gren_mod := ActGrenadier.new()
var _sapper_mod := ActSapper.new()
var _officer_mod := ActOfficer.new()

## Публичные имена для FSM-ролей (act_*.gd).
## Линтер считает `_` приватным. Проверки и золото читают `_поле`.
var melee_wait: float:
	get:
		return _melee_wait
	set(value):
		_melee_wait = value
var telegraph: float:
	get:
		return _telegraph
	set(value):
		_telegraph = value
var grenade_wait: float:
	get:
		return _grenade_wait
	set(value):
		_grenade_wait = value
var material: StandardMaterial3D:
	get:
		return _material
	set(value):
		_material = value
var mark: MeshInstance3D:
	get:
		return _mark
	set(value):
		_mark = value
var fall_mark: MeshInstance3D:
	get:
		return _fall_mark
	set(value):
		_fall_mark = value
var fall_point: Vector3:
	get:
		return _fall_point
	set(value):
		_fall_point = value
var fall_ready: bool:
	get:
		return _fall_ready
	set(value):
		_fall_ready = value
var exploded: bool:
	get:
		return _exploded
	set(value):
		_exploded = value
var gun_left: int:
	get:
		return _gun_left
	set(value):
		_gun_left = value
var gun_gap: float:
	get:
		return _gun_gap
	set(value):
		_gun_gap = value
var gun_reload: float:
	get:
		return _gun_reload
	set(value):
		_gun_reload = value
var hang: float:
	get:
		return _hang
	set(value):
		_hang = value
var aim_dir: Vector3:
	get:
		return _aim_dir
	set(value):
		_aim_dir = value
var last_seen: Vector3:
	get:
		return _last_seen
	set(value):
		_last_seen = value
var saw: bool:
	get:
		return _saw
	set(value):
		_saw = value
var armed: bool:
	get:
		return _armed
	set(value):
		_armed = value
var aura_mark: MeshInstance3D:
	get:
		return _aura_mark
	set(value):
		_aura_mark = value


func act_melee(delta: float, player: Node, direction: Vector3, distance: float) -> void:
	_act_melee(delta, player, direction, distance)


func gun_wait_ready(_delta: float, attack: StringName) -> void:
	_gun_wait_ready(_delta, attack)


func note_seen(player: Node3D, direction: Vector3) -> void:
	_note_seen(player, direction)


func turn_slow(delta: float) -> void:
	_turn_slow(delta)


func walk_post(player: Node3D) -> void:
	_walk_post(player)


func sidestep_post(player: Node3D) -> void:
	_sidestep_post(player)


func at_post(player: Node3D, slack: float) -> bool:
	return _at_post(player, slack)


func pace() -> float:
	return _pace()


func gun_shot(harm: int, spread: float) -> void:
	_gun_shot(harm, spread)


func die() -> void:
	_die()


func paint(warning: bool) -> void:
	_paint(warning)


func face(direction: Vector3) -> void:
	_face(direction)


func lock_y() -> void:
	_lock_y()


func cue(hz: float) -> void:
	_cue(hz)


func attack_key() -> StringName:
	return _attack_key()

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
	set_meta(&"ai_hurt", true)
	hp -= amount
	if hp <= 0:
		_die()

## Выбирает действие роли: удар, бросок, подрыв или шаг к игроку.


func _physics_process(delta: float) -> void:
	if hp <= 0 or not _match_running() or SpawnEntry.locked(self):
		return
	if Tension.hold(self):
		return
	Affix.tick(self, delta)
	if Affix.holds(self, delta):
		_lock_y()
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var siege := get_tree().get_first_node_in_group(&"siege")
	if (siege != null and bool(siege.call(&"tick_actor", self, player, _pace()))):
		return
	var night := get_tree().get_first_node_in_group(&"night")
	if (night != null and bool(night.call(&"tick_night", self, player, _pace()))):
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
		_telegraph > 0.0 or _gun_left > 0 or _stagger > 0.0
		or _hang > 0.0 or _gun_reload > 0.0 or distance <= melee_range
	)
	if far and not Steer.is_ranged(self):
		Steer.rush_chase(self, player)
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
	_dispatch_act(delta, player, direction, distance)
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


func _dispatch_act(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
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


func _act_melee(delta: float, player: Node, direction: Vector3, distance: float) -> void:
	_shield_mod.melee(self, delta, player, direction, distance)


func _act_grenadier(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_gren_mod.run(self, delta, player, direction, distance)


func _act_sapper(delta: float, player: Node3D, _direction: Vector3, distance: float) -> void:
	_sapper_mod.run(self, delta, player, _direction, distance)


func _act_heavy(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_heavy_mod.run(self, delta, player, direction, distance)


func _act_shield(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_shield_mod.run(self, delta, player, direction, distance)


func _act_elite(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_elite_mod.run(self, delta, player, direction, distance)


func _act_officer(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_officer_mod.run(self, delta, player, direction, distance)


func _gun_wait_ready(_delta: float, attack: StringName) -> void:
	_heavy_mod.gun_wait_ready(self, _delta, attack)


func _note_seen(player: Node3D, direction: Vector3) -> void:
	_heavy_mod.note_seen(self, player, direction)


func _turn_slow(delta: float) -> void:
	_heavy_mod.turn_slow(self, delta)


func _walk_post(player: Node3D) -> void:
	_heavy_mod.walk_post(self, player)


func _sidestep_post(player: Node3D) -> void:
	_heavy_mod.sidestep_post(self, player)


func _at_post(player: Node3D, slack: float) -> bool:
	return _heavy_mod.at_post(self, player, slack)


func _pace() -> float:
	return Steer.pace(get_tree(), speed, self)


func _gun_shot(harm: int, spread: float) -> void:
	_heavy_mod.gun_shot(self, harm, spread)


func _commit_landing(player: Node3D) -> void:
	_gren_mod.commit_landing(self, player)


func _clear_landing() -> void:
	_gren_mod.clear_landing(self)


func _show_fall(show: bool) -> void:
	_gren_mod.show_fall(self, show)


func _step_off_landing() -> bool:
	return _gren_mod.step_off_landing(self)


func _throw_at(lead: Vector3) -> void:
	_gren_mod.throw_at(self, lead)


func _explode() -> void:
	_sapper_mod.explode(self)


func _avoid_grenade() -> bool:
	return _gren_mod.avoid_grenade(self)


func _nearest_cover() -> Node3D:
	return _gren_mod.nearest_cover(self)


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
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"enemy_killed", kind, global_position, killed_by_ap)
	queue_free()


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


func _face(direction: Vector3) -> void:
	var aim := global_position + direction
	aim.y = global_position.y
	if global_position.distance_squared_to(aim) < Config.AIM_RAY_EPSILON:
		return
	look_at(aim, Vector3.UP)


func _lock_y() -> void:
	Steer.unstick(self)
	Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)


func _build_body() -> void:
	_officer_mod.build_body(self)


func _dress_shape(body_mesh: MeshInstance3D) -> void:
	_officer_mod.dress_shape(self, body_mesh)


func _spawn_cue() -> void:
	_cue(float(Config.SPAWN_HZ.get(behavior, 120.0)))


func _cue(hz: float) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"cue", hz)


func _match_running() -> bool:
	return RunState.is_running(get_tree())
