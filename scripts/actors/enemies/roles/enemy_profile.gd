## Общий каркас тяжёлого, щита, гранатомётчика, подрывника, ветерана и офицера.
## Фабрика ставит этот скрипт. Каждый кадр зовёт act_*.gd (поведение роли) по полю behavior. Бегун и стрелок — свои скрипты. extends CharacterBody3D.
## Док: docs/ENEMIES.md

extends CharacterBody3D

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает run_state.gd (состояние операции).
const RunState := preload("res://scripts/runtime/run_state.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает squad.gd (слоты окружения).
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
## Подключает affix.gd (усиление тела).
const Affix := preload("res://scripts/actors/enemies/core/affix.gd")
## Подключает harm.gd (расчёт урона).
const Harm := preload("res://scripts/combat/harm.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
## Подключает spawn_entry.gd (вход тела через дверь).
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")
## Подключает tension.gd (напряжение помещения).
const Tension := preload("res://scripts/world/tension.gd")
## Подключает act_heavy.gd.
const ActHeavy := preload("res://scripts/actors/enemies/roles/act_heavy.gd")
## Подключает act_shield.gd.
const ActShield := preload("res://scripts/actors/enemies/roles/act_shield.gd")
## Подключает act_elite.gd.
const ActElite := preload("res://scripts/actors/enemies/roles/act_elite.gd")
## Подключает act_grenadier.gd.
const ActGrenadier := preload("res://scripts/actors/enemies/roles/act_grenadier.gd")
## Подключает act_sapper.gd.
const ActSapper := preload("res://scripts/actors/enemies/roles/act_sapper.gd")
## Подключает act_officer.gd.
const ActOfficer := preload("res://scripts/actors/enemies/roles/act_officer.gd")

## Вид из каталога: тяжёлый, щит, элита и другие.
var kind: StringName = &"heavy"
## Какое действие крутить каждый кадр.
var behavior: StringName = &"heavy"
## Текущее здоровье.
var hp: int = 1
## Шаг по полу.
var speed: float = 2.0
## Цвет тела.
var color: Color = Color.WHITE
## Урон удара в упор.
var melee_damage: int = 25
## Дистанция удара в упор.
var melee_range: float = 1.3
## Пауза между ударами в упор.
var melee_cooldown: float = 1.0
## Склад пуль противника.
var bullet_pool: Node = null
## Убит бронебойным патроном.
var killed_by_ap: bool = false
## Метки на этом теле.
var affixes: Array = []
## Здоровье на старте.
var _max_hp: int = 1

## Пауза до следующего удара в упор.
var _melee_wait: float = 0.0
## Остаток замаха.
var _telegraph: float = 0.0
## Пауза до следующего броска гранаты.
var _grenade_wait: float = 0.0
## Остаток оглушения.
var _stagger: float = 0.0
## Остаток отбрасывания.
var _knock: Vector3 = Vector3.ZERO
## Материал тела роли.
var _material: StandardMaterial3D
## Круг удара на полу.
var _mark: MeshInstance3D
## Круг падения гранаты.
var _fall_mark: MeshInstance3D
## Точка падения гранаты.
var _fall_point: Vector3 = Vector3.ZERO
## Точка падения уже зафиксирована.
var _fall_ready: bool = false
## Подрывник уже взорвался.
var _exploded: bool = false
## Броня тела.
var armor: float = 0.0
## Пул щита.
var shield_hp: int = 0
## Пластина спереди.
var plate_front: int = 0
## Пластина сбоку.
var plate_side: int = 0
## Передняя пластина пробита.
var front_open: bool = false
## Боковая пластина пробита.
var side_open: bool = false
## Щит поднят и держит удар в лицо.
var shield_raised: bool = true
## Сколько выстрелов очереди ещё осталось.
var _gun_left: int = 0
## Пауза между выстрелами очереди.
var _gun_gap: float = 0.0
## Остаток перезарядки очереди.
var _gun_reload: float = 0.0
## Пауза щита после очереди.
var _hang: float = 0.0
## Направление очереди.
var _aim_dir: Vector3 = Vector3.FORWARD
## Последняя увиденная точка игрока.
var _last_seen: Vector3 = Vector3.ZERO
## Игрок сейчас в прямой видимости.
var _saw: bool = false
## Подрывник уже начал замах.
var _armed: bool = false
## Кольцо ауры офицера.
var _aura_mark: MeshInstance3D
## Поведение тяжёлого.
var _heavy_mod := ActHeavy.new()
## Поведение щита.
var _shield_mod := ActShield.new()
## Поведение ветерана.
var _elite_mod := ActElite.new()
## Поведение гранатомётчика.
var _gren_mod := ActGrenadier.new()
## Поведение подрывника.
var _sapper_mod := ActSapper.new()
## Поведение офицера и сборка сетки.
var _officer_mod := ActOfficer.new()

## Публичные имена для FSM-ролей (act_*.gd).
## Линтер считает `_` приватным. Проверки и золото читают `_поле`.
var melee_wait: float:
	get:
		return _melee_wait
	set(value):
		_melee_wait = value
## Остаток замаха. Публичное имя для ролей.
var telegraph: float:
	get:
		return _telegraph
	set(value):
		_telegraph = value
## Пауза до следующего броска гранаты.
var grenade_wait: float:
	get:
		return _grenade_wait
	set(value):
		_grenade_wait = value
## Материал тела. Публичное имя для ролей.
var material: StandardMaterial3D:
	get:
		return _material
	set(value):
		_material = value
## Круг удара на полу.
var mark: MeshInstance3D:
	get:
		return _mark
	set(value):
		_mark = value
## Круг падения гранаты.
var fall_mark: MeshInstance3D:
	get:
		return _fall_mark
	set(value):
		_fall_mark = value
## Точка падения гранаты.
var fall_point: Vector3:
	get:
		return _fall_point
	set(value):
		_fall_point = value
## Граната уже выбрана и ждёт броска.
var fall_ready: bool:
	get:
		return _fall_ready
	set(value):
		_fall_ready = value
## Заряд подрывника уже взорвался.
var exploded: bool:
	get:
		return _exploded
	set(value):
		_exploded = value
## Патроны в обойме роли.
var gun_left: int:
	get:
		return _gun_left
	set(value):
		_gun_left = value
## Пауза между выстрелами очереди.
var gun_gap: float:
	get:
		return _gun_gap
	set(value):
		_gun_gap = value
## Остаток перезарядки роли.
var gun_reload: float:
	get:
		return _gun_reload
	set(value):
		_gun_reload = value
## Остаток зависания после очереди.
var hang: float:
	get:
		return _hang
	set(value):
		_hang = value
## Направление очереди.
var aim_dir: Vector3:
	get:
		return _aim_dir
	set(value):
		_aim_dir = value
## Последняя увиденная точка игрока.
var last_seen: Vector3:
	get:
		return _last_seen
	set(value):
		_last_seen = value
## Роль уже видела игрока.
var saw: bool:
	get:
		return _saw
	set(value):
		_saw = value
## Роль готова стрелять или бросать.
var armed: bool:
	get:
		return _armed
	set(value):
		_armed = value
## Круг ауры офицера на полу.
var aura_mark: MeshInstance3D:
	get:
		return _aura_mark
	set(value):
		_aura_mark = value


## Удар в упор: обёртка над _act_melee для act_*.gd (поведение роли).
func act_melee(delta: float, player: Node, direction: Vector3, distance: float) -> void:
	_act_melee(delta, player, direction, distance)


## Начинает замах очереди: обёртка над _gun_wait_ready.
func gun_wait_ready(_delta: float, attack: StringName) -> void:
	_gun_wait_ready(_delta, attack)


## Запоминает, видит ли тело игрока: обёртка над _note_seen.
func note_seen(player: Node3D, direction: Vector3) -> void:
	_note_seen(player, direction)


## Медленный поворот очереди: обёртка над _turn_slow.
func turn_slow(delta: float) -> void:
	_turn_slow(delta)


## Шаг к посту: обёртка над _walk_post.
func walk_post(player: Node3D) -> void:
	_walk_post(player)


## Сдвиг в сторону от поста: обёртка над _sidestep_post.
func sidestep_post(player: Node3D) -> void:
	_sidestep_post(player)


## Тело на посту: обёртка над _at_post.
func at_post(player: Node3D, slack: float) -> bool:
	return _at_post(player, slack)


## Скорость шага с аурой офицера: обёртка над _pace.
func pace() -> float:
	return _pace()


## Один выстрел очереди: обёртка над _gun_shot.
func gun_shot(harm: int, spread: float) -> void:
	_gun_shot(harm, spread)


## Смерть тела: обёртка над _die.
func die() -> void:
	_die()


## Красит тело: обёртка над _paint.
func paint(warning: bool) -> void:
	_paint(warning)


## Поворот корпуса: обёртка над _face.
func face(direction: Vector3) -> void:
	_face(direction)


## Держит тело на высоте пола: обёртка над _lock_y.
func lock_y() -> void:
	_lock_y()


## Короткий звук: обёртка над _cue.
func cue(hz: float) -> void:
	_cue(hz)


## Ключ текущей атаки: обёртка над _attack_key.
func attack_key() -> StringName:
	return _attack_key()

## Собирает тяжёлого, щит, гранатомётчика, подрывника, ветерана или офицера и отдаёт их тактике.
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

## Взрыв и пуля с явным типом. Не подменяет бронебойный на обычный.
func hurt(amount: int, kind: StringName, travel: Vector3, head: bool = false) -> void:
	Steer.wake(self)
	Harm.strike(self, amount, travel, kind, head)

## Обычный удар: отброс и оглушение.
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

## Входящий урон после меток. Если здоровье кончилось — смерть.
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


## Отдаёт кадр модулю роли по полю behavior.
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


## Удар в упор через модуль щита: замах, затем урон.
func _act_melee(delta: float, player: Node, direction: Vector3, distance: float) -> void:
	_shield_mod.melee(self, delta, player, direction, distance)


## Кадр гранатомётчика: пост, бросок, отход от своих гранат.
func _act_grenadier(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_gren_mod.run(self, delta, player, direction, distance)


## Кадр подрывника: шаг к цели и взрыв после замаха.
func _act_sapper(delta: float, player: Node3D, _direction: Vector3, distance: float) -> void:
	_sapper_mod.run(self, delta, player, _direction, distance)


## Кадр тяжёлого: пост и очередь.
func _act_heavy(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_heavy_mod.run(self, delta, player, direction, distance)


## Кадр щита: щит поднят на шаге, опущен на очереди и ударе.
func _act_shield(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_shield_mod.run(self, delta, player, direction, distance)


## Кадр ветерана: очередь, сдвиг, иногда удар прикладом.
func _act_elite(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_elite_mod.run(self, delta, player, direction, distance)


## Кадр офицера: аура, очередь, отход от ближнего боя.
func _act_officer(delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	_officer_mod.run(self, delta, player, direction, distance)


## Начинает замах очереди через модуль тяжёлого.
func _gun_wait_ready(_delta: float, attack: StringName) -> void:
	_heavy_mod.gun_wait_ready(self, _delta, attack)


## Запоминает видимость игрока через модуль тяжёлого.
func _note_seen(player: Node3D, direction: Vector3) -> void:
	_heavy_mod.note_seen(self, player, direction)


## Медленный поворот очереди через модуль тяжёлого.
func _turn_slow(delta: float) -> void:
	_heavy_mod.turn_slow(self, delta)


## Шаг к посту через модуль тяжёлого.
func _walk_post(player: Node3D) -> void:
	_heavy_mod.walk_post(self, player)


## Сдвиг в сторону от поста через модуль тяжёлого.
func _sidestep_post(player: Node3D) -> void:
	_heavy_mod.sidestep_post(self, player)


## Тело на посту через модуль тяжёлого.
func _at_post(player: Node3D, slack: float) -> bool:
	return _heavy_mod.at_post(self, player, slack)


## Скорость шага с аурой офицера.
func _pace() -> float:
	return Steer.pace(get_tree(), speed, self)


## Один выстрел очереди через модуль тяжёлого.
func _gun_shot(harm: int, spread: float) -> void:
	_heavy_mod.gun_shot(self, harm, spread)


## Фиксирует точку падения гранаты.
func _commit_landing(player: Node3D) -> void:
	_gren_mod.commit_landing(self, player)


## Снимает фиксацию точки падения и гасит круг.
func _clear_landing() -> void:
	_gren_mod.clear_landing(self)


## Показывает или гасит круг падения гранаты.
func _show_fall(show: bool) -> void:
	_gren_mod.show_fall(self, show)


## Отходит от своей точки падения, если стоит в радиусе взрыва.
func _step_off_landing() -> bool:
	return _gren_mod.step_off_landing(self)


## Бросает гранату в выбранную точку.
func _throw_at(lead: Vector3) -> void:
	_gren_mod.throw_at(self, lead)


## Взрыв подрывника и смерть тела.
func _explode() -> void:
	_sapper_mod.explode(self)


## Отходит от лежащих гранат. да — этот кадр уже закрыт.
func _avoid_grenade() -> bool:
	return _gren_mod.avoid_grenade(self)


## Ближайшее укрытие в радиусе поиска гранатомётчика.
func _nearest_cover() -> Node3D:
	return _gren_mod.nearest_cover(self)


## Смерть: метки, дроп патронов, волна и шина.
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


## Красит тело на замахе и показывает круг удара на полу.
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


## Поворачивает корпус к направлению.
func _face(direction: Vector3) -> void:
	var aim := global_position + direction
	aim.y = global_position.y
	if global_position.distance_squared_to(aim) < Config.AIM_RAY_EPSILON:
		return
	look_at(aim, Vector3.UP)


## Держит тело на высоте пола.
func _lock_y() -> void:
	Steer.unstick(self)
	Steer.keep_height(self, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)


## Собирает сетку, метки на полу и силуэт. Форму задаёт модуль офицера.
func _build_body() -> void:
	_officer_mod.build_body(self)


## Добавляет отличительную деталь сетки по роли.
func _dress_shape(body_mesh: MeshInstance3D) -> void:
	_officer_mod.dress_shape(self, body_mesh)


## Звук появления этой роли.
func _spawn_cue() -> void:
	_cue(float(Config.SPAWN_HZ.get(behavior, 120.0)))


## Короткий звук на заданной частоте.
func _cue(hz: float) -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"cue", hz)


## Бой идёт, а не меню и не пауза.
func _match_running() -> bool:
	return RunState.is_running(get_tree())
