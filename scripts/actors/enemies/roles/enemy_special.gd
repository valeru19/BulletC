## Шесть поздних врагов. Форма и цвет задаёт поведение, опасный удар сначала показывает цель.
## Медик, радист, диверсант, марксман, снайпер-враг, сварщик. Тело — enemy_body.gd.
## Связан с: catalog.gd (карточка), telegraph_check.gd (замах).
## Док: docs/DESIGN_BIBLE.md › 6. Враги
extends "res://scripts/actors/enemies/core/enemy_body.gd"

const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
const RngTap := preload("res://scripts/runtime/rng_tap.gd")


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
	if far:
		var pull: Vector3 = player.global_position - global_position
		pull.y = 0.0
		if pull.length() > Config.AIM_RAY_EPSILON:
			velocity = pull.normalized() * Steer.pace(get_tree(), speed, self)
		Steer.finish_move(self, true, true, pull.length(), false)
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
	Steer.finish_move(
		self,
		velocity.length_squared() > 0.0004 or _wind > 0.0,
		false,
		global_position.distance_to(player.global_position),
		Squad.may_melee(self) or Squad.may_shoot(self),
	)
	_lock_y()


## 0,7 с лазер следит, 0,3 с фиксация предсказанной точки, выстрел в неё.
func _sniper(delta: float, player: Node3D) -> void:
	if Squad.bound(self) and _wind <= 0.0:
		var dest := Squad.goal(self, player.global_position)
		var to_post := dest - global_position
		to_post.y = 0.0
		if not Steer.sees(self, player.global_position):
			var open := Steer.move_target(self, player.global_position) - global_position
			open.y = 0.0
			if open.length_squared() > 0.01:
				velocity = Steer.pace(get_tree(), speed, self) * open.normalized()
				_face(open)
			else:
				velocity = Vector3.ZERO
			return
		if to_post.length() > 1.2 or not Squad.may_shoot(self):
			if to_post.length() > 0.2:
				var steered := Steer.move_target(self, dest) - global_position
				steered.y = 0.0
				if steered.length_squared() > 0.01:
					velocity = Steer.pace(get_tree(), speed, self) * steered.normalized()
					_face(steered)
				else:
					velocity = Vector3.ZERO
			else:
				velocity = Vector3.ZERO
			return
	var offset := _flat(player)
	var distance := offset.length()
	if _wind > 0.0:
		_wind -= delta
		if _wind > Config.SNIPER_LOCK:
			_lock_hold = false
			_lock_at = player.global_position
			_face(offset)
			_show_laser(_lock_at, true, false)
		else:
			if not _lock_hold:
				_lock_hold = true
				var muzzle := global_position
				muzzle.y = Config.BULLET_HEIGHT
				_lock_at = Predict.intercept(
					self,
					muzzle,
					Config.SNIPER_BULLET_SPEED,
					Config.SNIPER_LOCK + 0.55,
					player,
					Steer.nid(self),
				)
			var lock_off := _lock_at - global_position
			lock_off.y = 0.0
			if lock_off.length_squared() > 0.01:
				_face(lock_off)
			_show_laser(_lock_at, true, true)
		if _wind <= 0.0:
			_show_laser(_lock_at, false, false)
			_fire(_dir(_lock_at - global_position))
			_lock_hold = false
		velocity = Vector3.ZERO
		return
	_face(offset)
	if distance > Config.SNIPER_RANGE or not Steer.sees(self, player.global_position):
		var post := Squad.goal(self, player.global_position)
		var step := Steer.move_target(self, post) - global_position
		step.y = 0.0
		if step.length_squared() > 0.01:
			velocity = Steer.pace(get_tree(), speed, self) * step.normalized()
			_face(step)
		else:
			_sidestep(player)
		return
	if _sniper_reload > 0.0:
		_sniper_reload -= delta
		_sidestep(player)
		return
	_wait -= Steer.cool_delta(self, delta)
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
	_lock_hold = false
	_wind = Config.attack_warn(&"sniper_laser")
	_show_laser(player.global_position, true, false)
	velocity = Vector3.ZERO


## Таран по коридору после замаха. В стену рядовой не оглушается.
func _charger(delta: float, player: Node3D) -> void:
	var offset := _flat(player)
	if _dash > 0.0:
		_dash -= delta
		velocity = _aim * Config.CHARGER_DASH
		if not _hurt_player and global_position.distance_to(player.global_position) < 1.15:
			_hurt_player = true
			player.call(&"take_damage", maxi(melee_damage, Config.CHARGER_HIT), "рывок")
		if _dash <= 0.0:
			_rest = RngTap.rr(Config.CHARGER_REST_MIN, Config.CHARGER_REST_MAX)
			_show_dash_line(Vector3.ZERO, false)
		return
	if _wind > 0.0:
		_wind -= delta
		_paint(true)
		velocity = Vector3.ZERO
		_show_dash_line(global_position + _aim * 8.0, true)
		if _wind <= 0.0:
			_dash = Config.CHARGER_DASH_TIME
			_hurt_player = false
			_paint(false)
			_show_dash_line(Vector3.ZERO, false)
		return
	if _rest > 0.0:
		_rest -= delta
		_show_dash_line(Vector3.ZERO, false)
		var rest_dest := Squad.goal(self, player.global_position)
		var rest_step := Steer.move_target(self, rest_dest) - global_position
		rest_step.y = 0.0
		velocity = Vector3.ZERO if rest_step.length_squared() < 0.01 else Steer.pace(
			get_tree(),
			speed,
			self,
		) * 0.55 * rest_step.normalized()
		return
	var predicted := Predict.point(self, player, Config.LEAD_CHARGER, Steer.nid(self))
	var to_pred := predicted - global_position
	to_pred.y = 0.0
	_face(to_pred)
	if Squad.may_melee(self) and _charger_lane(player, offset):
		_aim = _dir(to_pred)
		_wind = Config.attack_warn(&"charger_dash")
		velocity = Vector3.ZERO
		_show_dash_line(predicted, true)
		return
	var dest := Squad.goal(self, predicted)
	if not _charger_lane(player, offset):
		dest = _charger_flank(player)
	var step := Steer.move_target(self, dest) - global_position
	step.y = 0.0
	if step.length_squared() < 0.01:
		velocity = Vector3.ZERO
	else:
		velocity = Steer.pace(get_tree(), speed, self) * step.normalized()


## Рывок с 5–7 м поперёк хода игрока, 45–90°.
func _charger_lane(player: Node3D, offset: Vector3) -> bool:
	if offset.length() < Config.CHARGER_MIN_RANGE or offset.length() > Config.CHARGER_MAX_RANGE:
		return false
	var head := Predict.heading()
	var from_player: Vector3 = global_position - player.global_position
	from_player.y = 0.0
	if from_player.length_squared() < 0.01 or head.length_squared() < 0.01:
		return false
	var ang := absf(head.normalized().angle_to(from_player.normalized()))
	if ang > PI:
		ang = TAU - ang
	if ang > PI * 0.5:
		ang = PI - ang
	return ang >= Config.CHARGER_FLANK_MIN and ang <= Config.CHARGER_FLANK_MAX


## Точка захода поперёк, если ещё не в коридоре рывка.
func _charger_flank(player: Node3D) -> Vector3:
	var head := Predict.heading()
	if head.length_squared() < 0.01:
		head = Vector3.FORWARD
	head = head.normalized()
	var side := Vector3(-head.z, 0.0, head.x)
	if Steer.nid(self) % 2 == 1:
		side = -side
	var origin := Predict.point(self, player, Config.LEAD_CHARGER, Steer.nid(self))
	return Steer.inside(origin + side * 6.2 + head * 1.2, Config.body_radius(&"charger") + 0.4)


## Кусает, только если игрок ближе дистанции внимания.
func _swarm(delta: float, player: Node3D) -> void:
	var offset := _flat(player)
	var distance := offset.length()
	if _bounce > 0.0:
		_bounce -= delta
		velocity = _bounce_dir * Steer.pace(get_tree(), speed, self)
		if _bounce <= 0.0:
			var side := 1.0 if (Steer.nid(self) % 2) == 0 else -1.0
			Squad.shift_slot(self, side * 0.9)
		return
	var seen := Steer.sees(self, player.global_position)
	if seen and distance <= Config.SWARM_NOTICE:
		_face(offset)
		if distance <= melee_range and Squad.may_melee(self):
			velocity = Vector3.ZERO
			_wait -= Steer.cool_delta(self, delta)
			if _wait <= 0.0:
				_wait = melee_cooldown
				_try_bite(player, offset)
			return
		var dest := Squad.goal(
			self,
			Predict.point(self, player, Config.LEAD_SWARM, Steer.nid(self)),
		)
		_walk_arc(dest)
		return
	_search_left -= delta
	if _search_left <= 0.0:
		_search_left = RngTap.rr(0.45, 1.05)
		var bearing := atan2(offset.x, offset.z)
		var fan := 1.15 if distance > Config.SWARM_NOTICE else 0.55
		var self_bias := float(Steer.nid(self) % 5) - 2.0
		_search_yaw = bearing + RngTap.rr(-fan, fan) + self_bias * 0.22
	var heading := Vector3(sin(_search_yaw), 0.0, cos(_search_yaw))
	_face(heading)
	_walk_arc(global_position + heading * 3.5)


## Первый укус проходит, дальше шанс. Уклонение уже режет take_damage. Отскок скоростью.
func _try_bite(player: Node3D, offset: Vector3) -> void:
	var land := not _bit_once or RngTap.rf() < Config.SWARM_BITE_CHANCE
	_bit_once = true
	if land:
		player.call(&"take_damage", melee_damage, "рой")
	var away := -offset
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.FORWARD
	_bounce_dir = away.normalized()
	var span := RngTap.rr(Config.SWARM_BOUNCE_MIN, Config.SWARM_BOUNCE_MAX)
	_bounce = span / maxf(speed, 0.4)


## К слоту по дуге, не по прямой, знак дуги разный у соседних собак.
func _walk_arc(dest: Vector3) -> void:
	var to := dest - global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 0.55:
		_walk(dest)
		return
	var sign := 1.0 if (Steer.nid(self) % 2) == 0 else -1.0
	if (Steer.nid(self) % 5) >= 3:
		sign = -sign
	var side := Vector3(-to.z, 0.0, to.x).normalized() * sign * minf(2.2, dist * 0.42)
	_walk(global_position + to * 0.55 + side)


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
