## Командир объекта и командир группы. Две или три фазы, крупный удар только после замаха.
## Док: docs/DESIGN_BIBLE.md › 8. Боссы; docs/BALANCE.md › Чем какая цель берётся
## Связан с: catalog.gd и wave_manager.gd.
extends "res://scripts/actors/boss_attacks.gd"


## Ставит босса в группы, собирает тело и привязывает его к тактике.
func _ready() -> void:
	add_to_group(&"enemies")
	add_to_group(&"bosses")
	_max_hp = hp
	plate_front = Config.BOSS_PLATE
	collision_layer = Config.LAYER_ENEMY
	collision_mask = Config.MASK_SOLID
	motion_mode = MOTION_MODE_FLOATING
	_build_body()
	_bind_boss()
	_cue(float(Config.SPAWN_HZ.get(behavior, 85.0)))


var armor: float = 0.0
var shield_hp: int = 0
var plate_front: int = 0
var plate_side: int = 0
var front_open: bool = false
var side_open: bool = false
var last_hit_kind: StringName = &""


## Принимает удар без типа (рукопашный, ловушка). Пуля игрока идёт в hurt.
func take_damage(amount: int, kind: Variant = &"fmj") -> void:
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
	if hp <= 0 or not RunState.is_running(get_tree()):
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
		_show_laser(_aim_point(player), true)
		velocity = Vector3.ZERO
		if _attack == &"melee":
			var step := player.global_position - global_position
			step.y = 0.0
			if step.length_squared() > 0.04:
				velocity = Steer.pace(get_tree(), speed) * step.normalized()
		elif _attack == &"shot" or _attack == &"laser" or _attack == &"lob" or _attack == &"blink":
			_sidestep()
		if _wind <= 0.0:
			_show_laser(_aim_point(player), false)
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
				player.call(&"take_damage", Config.BOSS_CHARGE, title, false)
		elif _volley > 0:
			_sidestep()
			_volley_tick -= delta
			if _volley_tick <= 0.0:
				_volley_tick = 0.1
				_volley -= 1
				if _on_beam(player):
					_strike(player, Config.BOSS_SHOT)
		else:
			_sidestep()
		if _busy <= 0.0:
			_charging = false
			_sliding = false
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
	var offset := player.global_position - global_position
	offset.y = 0.0
	var dist := offset.length()
	if dist > 0.01:
		_face(offset.normalized())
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
		if cover != null and offset.length() > 6.0 and not _threw:
			_threw = true
			_rubble = cover
			_attack = &"rubble"
			_wind = Config.attack_warn(&"boss_slam")
		elif offset.length() > 3.4:
			_attack = &"charge"
			_wind = Config.attack_warn(&"boss_charge")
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
				var at := Steer.muster(global_position, _aim * 2.4, Config.ENEMY_RADIUS + 1.1)
				at.y = 0.4
				waves.call(&"spawn_extra", "swarm", at)
		&"laser":
			_volley = 3
			_volley_tick = 0.0
			_busy = 0.45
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


## По таймеру зовёт очередную пачку свиты.
func _call_escort(delta: float) -> void:
	if behavior != &"stock" or phases < 3 or phase < 2 or _escort <= 0.0:
		return
	_escort -= delta
	if _escort > 0.0:
		return
	_drop(Config.STOCK_TRICKLE, true)
	_escort = Config.STOCK_CALL_GAP


## Добавляет свиту этой фазы: состав зависит от номера фазы.
func _reinforce(rank: int) -> void:
	if behavior == &"stock" and phases >= 3:
		var pack := Config.STOCK_PHASE2 if rank < 3 else Config.STOCK_PHASE3
		_drop(pack, true)
		_escort = Config.STOCK_CALL_GAP
		return
	var pack: PackedStringArray = ["runner", "runner"]
	if behavior == &"weld":
		pack = ["shooter", "runner", "runner"]
	elif behavior == &"watch":
		pack = ["shield", "shooter", "medic"]
	_drop(pack, false)


## Ставит свиту кольцом вокруг босса, но внутрь арены, не за стену.
func _drop(pack: PackedStringArray, fierce: bool) -> void:
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves == null:
		return
	var count := pack.size()
	for index: int in count:
		var angle := TAU * float(index) / float(maxi(count, 1))
		var ring := Vector3(sin(angle), 0.0, cos(angle)) * 2.6
		var spot := Steer.muster(global_position, ring, Config.ENEMY_RADIUS + 1.1)
		spot.y = 0.4
		var body := waves.call(&"spawn_extra", String(pack[index]), spot) as Node
		if fierce:
			_arm(body)
