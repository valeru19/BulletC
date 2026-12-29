## Особые противники: снайпер, таран, рой, медик, призыватель, диверсант. Опасный удар сначала показывает цель.
## extends enemy_body.gd (общее тело). Таран, снайпер и рой — act_charger.gd, act_sniper.gd, act_swarm.gd. Медик, призыватель и диверсант крутятся в этом файле. catalog.gd ставит карточку.
## Док: docs/ENEMIES.md

extends "res://scripts/actors/enemies/core/enemy_body.gd"

## Подключает act_charger.gd.
const ActCharger := preload("res://scripts/actors/enemies/roles/act_charger.gd")
## Подключает act_sniper.gd.
const ActSniper := preload("res://scripts/actors/enemies/roles/act_sniper.gd")
## Подключает act_swarm.gd.
const ActSwarm := preload("res://scripts/actors/enemies/roles/act_swarm.gd")
## Подключает tension.gd (напряжение помещения).
const Tension := preload("res://scripts/world/tension.gd")

## Поведение тарана.
var _charger_act := ActCharger.new()
## Поведение снайпера.
var _sniper_act := ActSniper.new()
## Поведение роя.
var _swarm_act := ActSwarm.new()


## Собирает особого врага и выбирает роль по behavior.
func _ready() -> void:
	add_to_group(&"enemies")
	_max_hp = hp
	_wait = 0.6
	if behavior == &"sniper":
		_sniper_mag = Config.SNIPER_MAG
	collision_layer = Config.LAYER_ENEMY
	Squad.attach(self)
	if behavior == &"swarm" or behavior == &"charger":
		collision_mask = Config.MASK_MOVE
	else:
		collision_mask = Config.MASK_BODY
	motion_mode = MOTION_MODE_FLOATING
	max_slides = Config.ENEMY_MAX_SLIDES
	safe_margin = 0.05
	set_meta(&"home_mask", collision_mask)
	_build_body()
	_spawn_cue()
	Affix.dress(self)


## Отдаёт кадр роли: снайпер, таран, рой, медик, призыватель или диверсант.
func _physics_process(delta: float) -> void:
	if hp <= 0 or not RunState.is_running(get_tree()) or SpawnEntry.locked(self):
		return
	if Tension.hold(self):
		return
	Affix.tick(self, delta)
	if Affix.holds(self, delta):
		_lock_y()
		return
	if _stagger > 0.0:
		_stagger -= delta
		velocity = _knock
		_knock = _knock.move_toward(Vector3.ZERO, Config.RAW_KNOCK_DECAY * delta)
		Steer.apart(self)
		move_and_slide()
		_lock_y()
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
	var far := Steer.is_far(self, player)
	var urgent := _wind > 0.0 or _wait < 0.05
	if far and not Steer.is_ranged(self):
		Steer.rush_chase(self, player)
		Steer.finish_move(self, true, true, global_position.distance_to(player.global_position), false)
		_lock_y()
		return
	if not Steer.think_now(self, urgent):
		Steer.coast_combat(self, delta)
		Steer.finish_move(
			self,
			velocity.length_squared() > 0.0004,
			false,
			global_position.distance_to(player.global_position),
			Squad.may_melee(self) or Squad.may_shoot(self),
		)
		_lock_y()
		return
	match behavior:
		&"sniper":
			_sniper_act.tick(self, delta, player)
		&"charger":
			_charger_act.tick(self, delta, player)
		&"medic":
			_medic(delta, player)
		&"summoner":
			_summoner(delta, player)
		&"saboteur":
			_saboteur(delta, player)
		_:
			_swarm_act.tick(self, delta, player)
	Steer.finish_move(
		self,
		velocity.length_squared() > 0.0004 or _wind > 0.0,
		false,
		global_position.distance_to(player.global_position),
		Squad.may_melee(self) or Squad.may_shoot(self),
	)
	_lock_y()


## Укус роя: обёртка над try_bite модуля роя.
func _try_bite(player: Node3D, offset: Vector3) -> void:
	_swarm_act.try_bite(self, player, offset)


## Дуга роя к цели: обёртка над walk_arc модуля роя.
func _walk_arc(dest: Vector3) -> void:
	_swarm_act.walk_arc(self, dest)


## Лечит раненого союзника. Если лечить некого, стреляет из пистолета.
func _medic(delta: float, player: Node3D) -> void:
	var offset := _flat(player)
	_face(offset)
	if Squad.bound(self):
		var dest := Squad.goal(self, player.global_position)
		var step := Steer.move_target(self, dest) - global_position
		step.y = 0.0
		if step.length() > 0.35:
			velocity = Steer.pace(get_tree(), speed, self) * step.normalized()
		else:
			velocity = Vector3.ZERO
	elif offset.length() < 6.0:
		velocity = -_dir(offset) * Steer.pace(get_tree(), speed, self)
	else:
		velocity = Steer.pace(get_tree(), speed, self) * _step(player) * 0.6
	if _channel > 0.0:
		_channel -= delta
		_channel_tick -= delta
		if _channel_tick <= 0.0 and _patient != null and is_instance_valid(_patient):
			_channel_tick = 0.5
			_heal(_patient)
		if velocity.length_squared() < 0.01:
			_sidestep(player)
		return
	_wait -= Steer.cool_delta(self, delta)
	if _wait > 0.0:
		if velocity.length_squared() < 0.01:
			_sidestep(player)
		return
	var first := _wounded(self)
	if first != null and not _burning(first):
		_patient = first
		_channel = Config.MEDIC_CHANNEL
		_channel_tick = 0.0
		_heal(first)
		_wait = Config.MEDIC_INTERVAL
		return
	if offset.length() <= Config.MEDIC_PISTOL_RANGE and Steer.sees(self, player.global_position):
		if _wind <= 0.0:
			_wind = 0.4
		else:
			_wind -= delta
			if _wind <= 0.0:
				player.call(&"take_damage", Config.MEDIC_PISTOL, "медик")
				var speaker := get_tree().get_first_node_in_group(&"sound")
				if speaker != null and speaker.has_method(&"enemy_shot"):
					speaker.call(&"enemy_shot", &"medic", global_position)
				_wait = Config.MEDIC_INTERVAL
		velocity = Vector3.ZERO
		return
	_wait = Config.MEDIC_INTERVAL


## Ставит маркер и выпускает свиту. В ожидании не стоит столбом.
func _summoner(delta: float, player: Node3D) -> void:
	var offset := _flat(player)
	_face(offset)
	if Squad.bound(self):
		var dest := Squad.goal(self, player.global_position)
		var step := Steer.move_target(self, dest) - global_position
		step.y = 0.0
		if step.length() < 1.2:
			_sidestep(player)
		else:
			velocity = Steer.pace(get_tree(), speed, self) * step.normalized()
	else:
		var seen := Steer.sees(self, player.global_position)
		if seen and offset.length() < 8.0:
			_sidestep(player)
		else:
			velocity = Steer.pace(get_tree(), speed, self) * _step(player)
	if _portal_left > 0.0:
		_portal_left -= delta
		if _portal != null:
			_portal.scale = Vector3.ONE * (
				1.0 - _portal_left / Config.attack_warn(&"summon_portal")
			)
		if _portal_left <= 0.0:
			_drop_portal()
		return
	_wait -= Steer.cool_delta(self, delta)
	if _wait > 0.0 or offset.length() > 16.0 or not Steer.sees(self, player.global_position):
		return
	_wait = Config.SUMMON_INTERVAL
	_open_portal(_summon_at())


## Кладёт заряд у укрытия. Попадание заряд гасит.
func _saboteur(delta: float, player: Node3D) -> void:
	var cover: Node3D = null
	if Squad.bound(self):
		var posted := Squad.cover(self)
		if posted != null and not posted.has_meta(&"charged"):
			cover = posted
	else:
		cover = _free_cover()
	var goal := Squad.goal(self, player.global_position if cover == null else cover.global_position)
	var steered := Steer.move_target(self, goal) - global_position
	steered.y = 0.0
	_face(steered if steered.length_squared() > 0.01 else _flat(player))
	if cover != null and global_position.distance_to(cover.global_position) < 1.5:
		velocity = Vector3.ZERO
		_plant(cover.global_position)
		cover.set_meta(&"charged", true)
		_wait = 1.4
		return
	if steered.length() < 1.3 and cover == null:
		velocity = Vector3.ZERO
		_wait -= Steer.cool_delta(self, delta)
		if _wait <= 0.0:
			_plant(global_position)
			_wait = 2.0
		return
	if steered.length_squared() < 0.01:
		velocity = Vector3.ZERO
	else:
		velocity = Steer.pace(get_tree(), speed, self) * steered.normalized()
