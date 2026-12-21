## Шесть поздних врагов. Форма и цвет задаёт поведение, опасный удар сначала показывает цель.
## Медик, радист, диверсант, марксман, снайпер-враг, сварщик. Тело — enemy_body.gd.
## Связан с: catalog.gd (карточка), telegraph_check.gd (замах).
## Док: docs/DESIGN_BIBLE.md › 6. Враги
extends "res://scripts/actors/enemy_body.gd"

## Собирает особого врага и выбирает роль по behavior.
func _ready() -> void:
	add_to_group(&"enemies")
	_max_hp = hp
	_wait = 0.6
	if behavior == &"sniper":
		_sniper_mag = Config.SNIPER_MAG
	collision_layer = Config.LAYER_ENEMY
	Squad.attach(self)
	collision_mask = Config.MASK_MOVE
	motion_mode = MOTION_MODE_FLOATING
	_build_body()
	_spawn_cue()
	Affix.dress(self)

## Отдаёт кадр роли: снайпер, таран, рой, медик, призыватель или диверсант.
func _physics_process(delta: float) -> void:
	if hp <= 0 or not RunState.is_running(get_tree()):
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
	if siege != null and bool(siege.call(&"tick_actor", self, player, Steer.pace(get_tree(), speed))):
		return
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null and bool(night.call(&"tick_night", self, player, Steer.pace(get_tree(), speed))):
		return
	match behavior:
		&"sniper":
			_sniper(delta, player)
		&"charger":
			_charger(delta, player)
		&"medic":
			_medic(delta, player)
		&"summoner":
			_summoner(delta, player)
		&"saboteur":
			_saboteur(delta, player)
		_:
			_swarm(delta, player)
	Steer.apart(self)
	move_and_slide()
	_lock_y()

## Лазер, затем выстрел. Между выстрелами смещается.
func _sniper(delta: float, player: Node3D) -> void:
	if Squad.bound(self) and _wind <= 0.0:
		var dest := Squad.goal(self, player.global_position)
		var to_post := dest - global_position
		to_post.y = 0.0
		if not Steer.sees(self, player.global_position):
			var open := Steer.move_target(self, player.global_position) - global_position
			open.y = 0.0
			if open.length_squared() > 0.01:
				velocity = Steer.pace(get_tree(), speed) * open.normalized()
				_face(open)
			else:
				velocity = Vector3.ZERO
			return
		if to_post.length() > 1.2 or not Squad.may_shoot(self):
			if to_post.length() > 0.2:
				var steered := Steer.move_target(self, dest) - global_position
				steered.y = 0.0
				if steered.length_squared() > 0.01:
					velocity = Steer.pace(get_tree(), speed) * steered.normalized()
					_face(steered)
				else:
					velocity = Vector3.ZERO
			else:
				velocity = Vector3.ZERO
			return
	var offset := _flat(player)
	var distance := offset.length()
	_face(offset)
	if _wind > 0.0:
		_wind -= delta
		_show_laser(player.global_position, true)
		if _wind <= 0.0:
			_show_laser(player.global_position, false)
			if Steer.sees(self, player.global_position):
				# The laser tracks the live target. The shot must use that
				# same direction, not the aim stored when the windup began.
				_fire(_dir(_flat(player)))
		velocity = Vector3.ZERO
		return
	if distance > Config.SNIPER_RANGE or not Steer.sees(self, player.global_position):
		var post := Squad.goal(self, player.global_position)
		var step := Steer.move_target(self, post) - global_position
		step.y = 0.0
		if step.length_squared() > 0.01:
			velocity = Steer.pace(get_tree(), speed) * step.normalized()
			_face(step)
		else:
			_sidestep(player)
		return
	if _sniper_reload > 0.0:
		_sniper_reload -= delta
		_sidestep(player)
		return
	_wait -= delta
	if _wait > 0.0:
		_sidestep(player)
		return
	if _sniper_mag <= 0:
		_sniper_mag = Config.SNIPER_MAG
		_sniper_reload = Config.SNIPER_RELOAD
		_sidestep(player)
		return
	_sniper_mag -= 1
	_wait = 2.2
	_aim = _dir(offset)
	_wind = Config.attack_warn(&"sniper_laser")
	_show_laser(player.global_position, true)
	velocity = Vector3.ZERO

## Таран по коридору после замаха. В стену оглушается.
func _charger(delta: float, player: Node3D) -> void:
	var offset := _flat(player)
	if _dash > 0.0:
		_dash -= delta
		velocity = _aim * Config.CHARGER_DASH
		if not _hurt_player and global_position.distance_to(player.global_position) < 1.15:
			_hurt_player = true
			player.call(&"take_damage", maxi(melee_damage, Config.CHARGER_HIT), "рывок")
		return
	if _wind > 0.0:
		_wind -= delta
		_paint(true)
		velocity = Vector3.ZERO
		if _wind <= 0.0:
			_dash = 0.38
			_hurt_player = false
			_paint(false)
		return
	_face(offset)
	if offset.length() < 7.0 and Squad.may_melee(self):
		_aim = _dir(offset)
		_wind = Config.attack_warn(&"charger_dash")
		velocity = Vector3.ZERO
		return
	var dest := Squad.goal(self, player.global_position)
	var step := Steer.move_target(self, dest) - global_position
	step.y = 0.0
	velocity = Vector3.ZERO if step.length_squared() < 0.01 else Steer.pace(get_tree(), speed) * step.normalized()

## Кусает, только если игрок ближе дистанции внимания.
func _swarm(delta: float, player: Node3D) -> void:
	var offset := _flat(player)
	var distance := offset.length()
	var seen := Steer.sees(self, player.global_position)
	if seen and distance <= Config.SWARM_NOTICE:
		_face(offset)
		if distance <= melee_range and Squad.may_melee(self):
			velocity = Vector3.ZERO
			_wait -= delta
			if _wait <= 0.0:
				_wait = melee_cooldown
				player.call(&"take_damage", melee_damage, "рой")
			return
		var dest := Squad.goal(self, player.global_position)
		_walk(dest)
		return
	_search_left -= delta
	if _search_left <= 0.0:
		_search_left = randf_range(0.45, 1.05)
		var bearing := atan2(offset.x, offset.z)
		var fan := 1.15 if distance > Config.SWARM_NOTICE else 0.55
		var self_bias := float(get_instance_id() % 5) - 2.0
		_search_yaw = bearing + randf_range(-fan, fan) + self_bias * 0.22
	var heading := Vector3(sin(_search_yaw), 0.0, cos(_search_yaw))
	_face(heading)
	_walk(global_position + heading * 3.5)

## Лечит раненого союзника. Если лечить некого, стреляет из пистолета.
func _medic(delta: float, player: Node3D) -> void:
	var offset := _flat(player)
	_face(offset)
	if Squad.bound(self):
		var dest := Squad.goal(self, player.global_position)
		var step := Steer.move_target(self, dest) - global_position
		step.y = 0.0
		if step.length() > 0.35:
			velocity = Steer.pace(get_tree(), speed) * step.normalized()
		else:
			velocity = Vector3.ZERO
	elif offset.length() < 6.0:
		velocity = -_dir(offset) * Steer.pace(get_tree(), speed)
	else:
		velocity = Steer.pace(get_tree(), speed) * _step(player) * 0.6
	if _channel > 0.0:
		_channel -= delta
		_channel_tick -= delta
		if _channel_tick <= 0.0 and _patient != null and is_instance_valid(_patient):
			_channel_tick = 0.5
			_heal(_patient)
		if velocity.length_squared() < 0.01:
			_sidestep(player)
		return
	_wait -= delta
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
			velocity = Steer.pace(get_tree(), speed) * step.normalized()
	else:
		var seen := Steer.sees(self, player.global_position)
		if seen and offset.length() < 8.0:
			_sidestep(player)
		else:
			velocity = Steer.pace(get_tree(), speed) * _step(player)
	if _portal_left > 0.0:
		_portal_left -= delta
		if _portal != null:
			_portal.scale = Vector3.ONE * (1.0 - _portal_left / Config.attack_warn(&"summon_portal"))
		if _portal_left <= 0.0:
			_drop_portal()
		return
	_wait -= delta
	if _wait > 0.0 or offset.length() > 16.0 or not Steer.sees(self, player.global_position):
		return
	_wait = Config.SUMMON_INTERVAL
	_open_portal(global_position + _dir(offset) * 2.2)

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
		_wait -= delta
		if _wait <= 0.0:
			_plant(global_position)
			_wait = 2.0
		return
	velocity = Vector3.ZERO if steered.length_squared() < 0.01 else Steer.pace(get_tree(), speed) * steered.normalized()
