## Командир объекта и командир группы: фазы, замах, удар и вызов свиты.
## extends boss_attacks.gd (набор приёмов). catalog.gd ставит карточку, wave_manager.gd (выпуск групп противника по таймеру) создаёт тело. Крупный удар только после замаха.
## Док: docs/ENEMIES.md

extends "res://scripts/actors/boss_attacks.gd"

## Подключает tension.gd (напряжение помещения).
const Tension := preload("res://scripts/world/tension.gd")


## Ставит босса в группы, собирает тело и привязывает его к тактике.
func _ready() -> void:
	add_to_group(&"enemies")
	add_to_group(&"bosses")
	_max_hp = hp
	plate_front = Config.BOSS_PLATE
	collision_layer = Config.LAYER_ENEMY
	collision_mask = Config.MASK_BODY
	motion_mode = MOTION_MODE_FLOATING
	_build_body()
	_bind_boss()
	_cue(float(Config.SPAWN_HZ.get(behavior, 85.0)))


## Броня командира: Harm.strike (расчёт удара) читает её до здоровья.
var armor: float = 0.0
## Пул щита, если карточка его задала.
var shield_hp: int = 0
## Пластина спереди: сколько ударов ещё держит.
var plate_front: int = 0
## Пластина сбоку: сколько ударов ещё держит.
var plate_side: int = 0
## Передняя пластина уже пробита.
var front_open: bool = false
## Боковая пластина уже пробита.
var side_open: bool = false
## Тип последнего удара по командиру.
var last_hit_kind: StringName = &""


## Принимает удар без типа (рукопашный, ловушка). Пуля игрока идёт в hurt.
func take_damage(amount: int, kind: Variant = &"fmj") -> void:
	if SpawnEntry.locked(self):
		return
	var hit: StringName = &"fmj"
	if kind is StringName:
		hit = kind
	elif kind is String:
		var text := String(kind)
		if text == "ap" or text == "fmj" or text == "blast" or text == "burn":
			hit = StringName(text)
	hurt(amount, hit, -global_transform.basis.z)


## Снимает здоровье после потолка урона и решает, сменить ли фазу.
func hurt(amount: int, kind: StringName, travel: Vector3, head: bool = false) -> void:
	last_hit_kind = kind
	if hp <= 0 or amount <= 0:
		return
	Harm.strike(self, amount, travel, kind, head)


## Держит фазу: замах, удар, шаг в сторону и вызов свиты.
func _physics_process(delta: float) -> void:
	if hp <= 0 or not RunState.is_running(get_tree()) or SpawnEntry.locked(self):
		return
	if Tension.hold(self):
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var siege := get_tree().get_first_node_in_group(&"siege")
	var stride := Steer.pace(get_tree(), speed)
	if siege != null and bool(siege.call(&"tick_actor", self, player, stride)):
		return
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null and bool(night.call(&"tick_night", self, player, stride)):
		return
	phase = _phase_now()
	_call_escort(delta)
	if _stun > 0.0:
		_stun -= delta
		_charging = false
		_wind = 0.0
		velocity = Vector3.ZERO
		_apply_knock(delta)
		move_and_slide()
		_lock_y()
		return
	if _wind > 0.0:
		_wind -= delta
		velocity = Vector3.ZERO
		if _attack == &"charge" or _attack == &"burst":
			_show_dash_line(_charge_at, true)
			_show_laser(_aim_point(player), false)
		elif _attack == &"portal":
			_show_laser(_aim_point(player), false)
		else:
			_show_laser(_aim_point(player), true)
		if _attack == &"melee":
			var step := player.global_position - global_position
			step.y = 0.0
			if step.length_squared() > 0.04:
				velocity = Steer.pace(get_tree(), speed) * step.normalized()
		# На замахе дальних ударов командир шагает вбок, чтобы не стоять на месте.
		elif _attack == &"shot" or _attack == &"laser" or _attack == &"lob" or _attack == &"blink":
			_sidestep()
		if _wind <= 0.0:
			_show_laser(_aim_point(player), false)
			_show_dash_line(Vector3.ZERO, false)
			_resolve(player)
		_apply_knock(delta)
		move_and_slide()
		_lock_y()
		return
	if _busy > 0.0:
		_busy -= delta
		if _sliding:
			velocity = _slide_dir * 8.0
		elif _charging:
			velocity = _aim * Config.CHARGER_DASH
			if not _hurt and _flat_distance(player) <= Config.BOSS_CHARGE_REACH:
				_hurt = true
				player.call(&"take_damage", Config.BOSS_CHARGE, Text.enemy_name(kind), false)
		elif _burst_left > 0:
			var gun := player.global_position - global_position
			gun.y = 0.0
			if gun.length_squared() > 0.01:
				_aim = gun.normalized()
			velocity = Vector3.ZERO
			_burst_gap -= delta
			if _burst_gap <= 0.0:
				_burst_fired += 1
				_shoot(Config.BOSS_BURST_DAMAGE)
				_burst_left -= 1
				_burst_gap = Config.BOSS_BURST_GAP
				if _burst_left > 0:
					_busy = maxf(_busy, _burst_gap + 0.05)
		elif _volley > 0:
			_sidestep()
			_volley_tick -= delta
			if _volley_tick <= 0.0:
				_volley_tick = 0.1
				_volley -= 1
				var speaker := get_tree().get_first_node_in_group(&"sound")
				if speaker != null and speaker.has_method(&"beam_at"):
					speaker.call(&"beam_at", global_position)
				if _on_beam(player):
					_strike(player, Config.BOSS_SHOT)
		else:
			_sidestep()
		if _busy <= 0.0:
			_charging = false
			_sliding = false
			_burst_left = 0
		_apply_knock(delta)
		move_and_slide()
		if _charging:
			_break_touched()
			if _hit_wall():
				_charging = false
				_busy = 0.0
				_stun = Config.BOSS_STUN
		_lock_y()
		return
	if _burst_cool > 0.0:
		_burst_cool -= delta
	var offset := player.global_position - global_position
	offset.y = 0.0
	var dist := offset.length()
	if dist > 0.01:
		_face(offset.normalized())
		# На третьей фазе командир склада ходит быстрее на четверть.
		var pace := speed * (1.25 if phase >= 3 and behavior == &"stock" else 1.0)
		var heading := offset.normalized()
		if behavior == &"stock" and dist >= 5.0 and dist <= 9.0:
			heading = offset.cross(Vector3.UP)
			if heading.length_squared() < 0.01:
				heading = Vector3.RIGHT
			heading = heading.normalized()
		velocity = Steer.pace(get_tree(), pace) * heading
	else:
		_sidestep()
	_cool -= delta
	if _cool <= 0.0:
		_begin(player)
	_apply_knock(delta)
	move_and_slide()
	_lock_y()


## Номер фазы по тому, сколько здоровья осталось.
func _phase_now() -> int:
	var ratio := float(hp) / float(maxi(1, _max_hp))
	var next := 1
	if phases >= 3 and ratio <= 0.34:
		next = 3
	elif ratio <= 0.67:
		next = 2
	if next > _called_phase:
		_called_phase = next
		if next >= 2:
			_cue(140.0)
			_reinforce(next)
	return next


## Начинает замах текущей атаки и показывает, куда она придёт.
func _begin(player: Node3D) -> void:
	var offset := player.global_position - global_position
	offset.y = 0.0
	_aim = offset.normalized() if offset.length_squared() > 0.01 else Vector3.FORWARD
	_hurt = false
	if behavior == &"stock":
		var cover := _player_cover(player)
		var reach := offset.length()
		if cover != null and reach > 6.0 and not _threw:
			_threw = true
			_rubble = cover
			_attack = &"rubble"
			_wind = Config.attack_warn(&"boss_slam")
		elif (
			phases >= 3
			and _burst_cool <= 0.0
			and reach >= Config.BOSS_BURST_MIN
			and reach <= Config.BOSS_BURST_MAX
		):
			_attack = &"burst"
			_wind = Config.attack_warn(&"boss_burst")
			_charge_at = player.global_position
		elif reach > 3.4:
			_attack = &"charge"
			_wind = Config.attack_warn(&"boss_charge")
			var predicted := Predict.point(self, player, Config.LEAD_BOSS_CHARGE, get_instance_id())
			_charge_at = predicted
			var to_pred := predicted - global_position
			to_pred.y = 0.0
			if to_pred.length_squared() > 0.01:
				_aim = to_pred.normalized()
		elif phase >= 2 and _alt:
			_attack = &"slam"
			_wind = Config.attack_warn(&"boss_slam")
			_alt = false
		else:
			_attack = &"melee"
			_wind = Config.attack_warn(&"boss_melee")
			_alt = true
	elif behavior == &"weld":
		if phase <= 1:
			_attack = &"shot"
			_wind = Config.attack_warn(&"boss_shot")
		elif phase == 2:
			_attack = &"lob"
			_wind = Config.attack_warn(&"boss_lob")
		else:
			_attack = &"portal"
			_wind = Config.attack_warn(&"boss_portal")
			_portal_at = _summon_at()
			_open_portal(_portal_at)
	else:
		if phase <= 1:
			_attack = &"laser"
			_wind = Config.attack_warn(&"boss_laser")
		elif phase == 2:
			_attack = &"blink"
			_wind = Config.attack_warn(&"boss_blink")
		else:
			_attack = &"break"
			_wind = Config.attack_warn(&"boss_break")
	_paint(true)


## Наносит удар, если игрок ещё в зоне после замаха.
func _resolve(player: Node3D) -> void:
	_paint(false)
	_cool = 0.85 if phase < 3 else 0.55
	match _attack:
		&"melee":
			if _in_arc(player, Config.BOSS_MELEE_REACH, Config.BOSS_MELEE_DOT):
				_strike(player, Config.BOSS_MELEE)
		&"charge":
			_charging = true
			_busy = Config.BOSS_CHARGE_TIME
			_cool = 1.1
		&"burst":
			_burst_left = Config.BOSS_BURST_COUNT
			_burst_gap = 0.0
			_burst_fired = 0
			_burst_cool = Config.BOSS_BURST_WAIT
			# Занятость очереди: паузы между выстрелами плюс короткий хвост.
			_busy = float(Config.BOSS_BURST_COUNT - 1) * Config.BOSS_BURST_GAP + 0.2
		&"slam":
			_slam(player)
		&"shot":
			_volley = 8
			_volley_tick = 0.0
			_busy = 0.9
			_cool = 1.2
		&"lob":
			_lob(player.global_position)
		&"rubble":
			var place := global_position
			if _rubble != null and is_instance_valid(_rubble):
				place = (_rubble as Node3D).global_position
				if _rubble.has_method(&"take_damage"):
					_rubble.call(&"take_damage", Config.COVER_SMASH)
			_rubble = null
			if _near(player, place, Config.BOSS_RUBBLE_REACH):
				_strike(player, Config.BOSS_SLAM)
		&"portal":
			var waves := get_tree().get_first_node_in_group(&"waves")
			if waves != null:
				var at := _portal_at
				at.y = 0.4
				waves.call(&"spawn_extra", "swarm", at)
			if _portal != null:
				_portal.queue_free()
				_portal = null
		&"laser":
			_volley = 3
			_volley_tick = 0.0
			_busy = 0.45
			var beam_sound := get_tree().get_first_node_in_group(&"sound")
			if beam_sound != null and beam_sound.has_method(&"beam_at"):
				beam_sound.call(&"beam_at", global_position)
			if _on_beam(player):
				_strike(player, Config.BOSS_SHOT)
		&"break":
			_mortar(player)
			_break_column()
		&"blink":
			_slide_dir = _aim.cross(Vector3.UP)
			if _slide_dir.length_squared() < 0.01:
				_slide_dir = Vector3.RIGHT
			_slide_dir = _slide_dir.normalized()
			_sliding = true
			_busy = 0.32
	_attack = &""


## Сдвигает босса в сторону, чтобы удар не стоял на месте.
func _sidestep() -> void:
	var right := _aim.cross(Vector3.UP)
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	velocity = right * Steer.pace(get_tree(), speed) * 0.7


## По таймеру добирает убитых до состава текущей фазы.
func _call_escort(delta: float) -> void:
	if phases < 3 or phase < 2 or _escort <= 0.0:
		return
	_escort -= delta
	if _escort > 0.0:
		return
	_fill_escort(phase)
	_escort = Config.STOCK_CALL_GAP


## На входе фазы ставит состав свиты и запускает таймер пополнения.
func _reinforce(rank: int) -> void:
	if phases < 3 or rank < 2:
		return
	_fill_escort(rank)
	_escort = Config.STOCK_CALL_GAP


## Ставит только недостающих до пачки фазы, не выше потолка вида.
func _fill_escort(rank: int) -> void:
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves == null:
		return
	var pack := Config.escort_pack(behavior, rank)
	var want: Dictionary = {}
	for kind: String in pack:
		want[kind] = int(want.get(kind, 0)) + 1
	var index := 0
	for kind: String in want:
		var need := int(want[kind])
		var have := _kind_alive(kind)
		var cap := int(Config.ENEMY_CAP.get(StringName(kind), 99))
		var room := mini(need, cap) - have
		for _n: int in maxi(0, room):
			if waves.has_method(&"can_spawn_live") and not bool(waves.call(&"can_spawn_live")):
				return
			_drop_one(waves, kind, index)
			index += 1


## Сколько живых этого вида уже на поле, не считая командира.
func _kind_alive(kind: String) -> int:
	var n := 0
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if node == self or not is_instance_valid(node):
			continue
		if int(node.get(&"hp")) <= 0:
			continue
		if String(node.get(&"kind")) != kind:
			continue
		n += 1
	return n


## Ставит одно тело свиты кольцом вокруг командира, внутри арены.
func _drop_one(waves: Node, kind: String, index: int) -> void:
	var angle := TAU * float(index) / 8.0
	var ring := Vector3(sin(angle), 0.0, cos(angle)) * 2.6
	var spot := Steer.muster(global_position, ring, Config.ENEMY_RADIUS + 1.1)
	spot.y = 0.4
	waves.call(&"spawn_extra", kind, spot)
