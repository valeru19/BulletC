## One state machine for every slotted gun. R tap starts a fast reload, hold starts a long one.
## The magazine is a string: left is the bottom, right is the next shot. Fan and launcher stay separate.
extends Node

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const Relics := preload("res://scripts/data/relics.gd")
const GrenadeScript := preload("res://scripts/world/grenade.gd")

enum State { READY, RELOADING, COOLDOWN }

var mag: int = 0
var reserve: int = 0
var mag_size: int = 0
var reload_time: float = 0.0
var reload_level: int = 0
var mag_level: int = 0

var _state: State = State.READY
var _reload_elapsed: float = 0.0
var _cooldown: float = 0.0
var _pending: int = 0
var _pool: Node = null
var using_shotgun: bool = false
var has_shotgun: bool = false
var shotgun_reserve: int = 0
var tube: int = 0
var spread: float = 0.0
var spread_level: int = 0
var pierce_bonus: int = 0
var ricochet_bonus: int = 0
var reload_move_level: int = 0
var slot_a: StringName = &"rifle"
var slot_b: StringName = &""
var active_slot: int = 0
var _guns: Dictionary = {}
var _fan_wait: float = 0.0
var _fan_reload: float = 0.0
var _fan_mesh: MeshInstance3D
var _fan_left: float = 0.0
var _lob_wait: float = 0.0
var _lob_reload: float = 0.0
var _arming: bool = false
var _arm_time: float = 0.0
var reload_danger: float = 0.0
var _move_mult: float = 1.0
var _frozen_letter: String = "a"
var _frozen_step: float = 0.0
var _reject: float = 0.0
var _reload_was: bool = false
var _fire_was: bool = false


func _ready() -> void:
	add_to_group(&"weapon")
	_drop_special_slots()
	mag_size = Config.MAG_SIZE
	reload_time = Config.RELOAD_TIME
	_guns[&"rifle"] = {"rounds": "a".repeat(mag_size), "reserve": Config.START_RESERVE}
	_mirror()


func _exit_tree() -> void:
	if _fan_mesh != null:
		_fan_mesh.queue_free()
		_fan_mesh = null


func _physics_process(delta: float) -> void:
	if not _match_running() or _shop_open():
		return
	_fan_tick(delta)
	_launcher_tick(delta)
	_recover_spread(delta)
	if _reject > 0.0:
		_reject = maxf(0.0, _reject - delta)
	match _state:
		State.RELOADING:
			_reload_elapsed += delta
			if _reload_elapsed >= _frozen_step:
				_feed_step()
		State.COOLDOWN:
			_cooldown -= delta
			if _arming:
				_tick_arm(delta, false)
			else:
				_reload_was = Input.is_action_pressed(&"reload")
			if _state == State.COOLDOWN and _cooldown <= 0.0:
				_transition(State.READY)
		State.READY:
			_tick_arm(delta, true)
			if _state == State.READY and _trigger_down():
				_fire_active()


func is_reloading() -> bool:
	return _state == State.RELOADING


func hold_ratio() -> float:
	if not _arming or Config.RELOAD_HOLD_THRESHOLD <= 0.0:
		return 0.0
	return clampf(_arm_time / Config.RELOAD_HOLD_THRESHOLD, 0.0, 1.0)


func reject_active() -> bool:
	return _reject > 0.0


func move_scale() -> float:
	if _state != State.RELOADING:
		return 1.0
	var bonus: float = float(reload_move_level) * Config.RELOAD_MOVE_STEP
	var scaled: float = minf(_move_mult + bonus, 1.0)
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		scaled *= float(board.call(&"reload_move_mult"))
	return scaled


func chamber() -> String:
	var id := active_gun()
	if _tool(id):
		return ""
	return _rounds(id)


func mag_markup() -> String:
	var id := active_gun()
	if _tool(id):
		return ""
	var text := _rounds(id)
	var gap := maxi(0, _cap(id) - text.length())
	return text + ".".repeat(gap)


func reload_ratio() -> float:
	if _state != State.RELOADING or _frozen_step <= 0.0:
		return 0.0
	return clampf(_reload_elapsed / _frozen_step, 0.0, 1.0)


func wants_reload_hint() -> bool:
	var id := active_gun()
	if _tool(id):
		return false
	return _state == State.READY and not _arming and _rounds(id).length() < _cap(id) and _stock(id) > 0


func abort_arm() -> void:
	_arming = false
	_arm_time = 0.0
	_reload_was = Input.is_action_pressed(&"reload")
	_fire_was = Input.is_action_pressed(&"fire")


func set_pool(pool: Node) -> void:
	_pool = pool


func spend_reserve(amount: int) -> bool:
	if _stock(&"rifle") < amount:
		return false
	_set_stock(&"rifle", _stock(&"rifle") - amount)
	_announce_reserve(-amount, &"shop")
	_popup(-amount)
	return true


func try_buy_faster_reload() -> bool:
	if reload_level >= Config.RELOAD_MAX_LEVEL:
		return false
	if not spend_reserve(_priced(Config.SHOP_RELOAD_COST)):
		return false
	reload_level += 1
	reload_time = Config.RELOAD_TIME * pow(Config.RELOAD_LEVEL_SCALE, reload_level)
	return true


func try_buy_magazine() -> bool:
	if mag_level >= Config.MAG_MAX_LEVEL:
		return false
	if not spend_reserve(_priced(Config.SHOP_MAG_COST)):
		return false
	mag_level += 1
	mag_size = Config.MAG_SIZE + Config.MAG_BONUS * mag_level
	return true


func add_reserve(amount: int) -> void:
	_set_stock(&"rifle", _stock(&"rifle") + amount)
	_announce_reserve(amount, &"kill")
	_popup(amount)


func add_shells(amount: int) -> void:
	_set_stock(&"shotgun", _stock(&"shotgun") + amount)
	_popup(amount)


func apply_run(data: Dictionary) -> void:
	reload_level = int(data.get("reload_level", 0))
	mag_level = int(data.get("mag_level", 0))
	reload_time = Config.RELOAD_TIME * pow(Config.RELOAD_LEVEL_SCALE, reload_level)
	mag_size = Config.MAG_SIZE + Config.MAG_BONUS * mag_level
	mag = int(data.get("mag", mag_size))
	reserve = int(data.get("reserve", 0))
	spread_level = int(data.get("spread_level", 0))
	pierce_bonus = int(data.get("pierce_bonus", 0))
	ricochet_bonus = int(data.get("ricochet_bonus", 0))
	reload_move_level = int(data.get("reload_move_level", 0))
	has_shotgun = bool(data.get("has_shotgun", false))
	using_shotgun = bool(data.get("using_shotgun", false))
	tube = int(data.get("tube", 0))
	shotgun_reserve = int(data.get("shotgun_reserve", 0))
	_guns.clear()
	if data.has("slot_a"):
		slot_a = StringName(String(data.get("slot_a", "rifle")))
		slot_b = StringName(String(data.get("slot_b", "")))
		active_slot = int(data.get("active_slot", 0))
		_read_blob(String(data.get("guns", "")))
	elif has_shotgun:
		slot_a = &"rifle"
		slot_b = &"shotgun"
		active_slot = 1 if using_shotgun else 0
	if not _guns.has(&"rifle"):
		var filled: int = int(data.get("mag", mag_size))
		_guns[&"rifle"] = {"rounds": "a".repeat(maxi(0, filled)), "reserve": int(data.get("reserve", 0))}
	if has_shotgun and not _guns.has(&"shotgun"):
		_guns[&"shotgun"] = {"rounds": "a".repeat(maxi(0, tube)), "reserve": shotgun_reserve}
	_drop_special_slots()
	_mirror()
	_transition(State.READY)


func _transition(next: State) -> void:
	var previous := _state
	_state = next
	match _state:
		State.READY:
			_reload_elapsed = 0.0
			_cooldown = 0.0
			_pending = 0
			reload_danger = 0.0
			var keep_arm := _arming and previous == State.COOLDOWN and Input.is_action_pressed(&"reload")
			if not keep_arm:
				_arming = false
				_arm_time = 0.0
		State.RELOADING:
			_reload_elapsed = 0.0
			var sound := get_tree().get_first_node_in_group(&"sound")
			if sound != null:
				sound.call(&"reload")
		State.COOLDOWN:
			_reload_elapsed = 0.0


func _tick_arm(delta: float, allow_press: bool = true) -> void:
	var down := Input.is_action_pressed(&"reload")
	var pressed := down and not _reload_was
	var released := not down and _reload_was
	_reload_was = down
	if allow_press and not _arming and pressed:
		if _take_count(active_gun(), false) <= 0:
			_reject = Config.REJECT_FLASH_TIME
			return
		_arming = true
		_arm_time = 0.0
	if not _arming:
		return
	_arm_time += delta
	if _arm_time >= Config.RELOAD_HOLD_THRESHOLD:
		_commit(true)
	elif released:
		_commit(false)


func _commit(held_long: bool) -> void:
	var id := active_gun()
	var long_mode := held_long or _cap(id) <= 1
	var count := _take_count(id, long_mode)
	_arming = false
	_arm_time = 0.0
	if count <= 0:
		_reject = Config.REJECT_FLASH_TIME
		return
	_set_stock(id, _stock(id) - count)
	if id == &"rifle":
		_announce_reserve(-count, &"reload_hold")
	_pending = count
	_frozen_letter = _letter(id, long_mode)
	_frozen_step = _step_time(id, long_mode)
	_move_mult = Config.RELOAD_LONG_MOVE_MULT if long_mode else Config.RELOAD_FAST_MOVE_MULT
	reload_danger = Config.RELOAD_LONG_DANGER if long_mode else Config.RELOAD_FAST_DANGER
	_transition(State.RELOADING)
	reload_danger = Config.RELOAD_LONG_DANGER if long_mode else Config.RELOAD_FAST_DANGER


func _feed_step() -> void:
	var id := active_gun()
	var prof := Relics.slot(id)
	if StringName(prof.get("feed", &"batch")) == &"shell":
		_set_rounds(id, _rounds(id) + _frozen_letter)
		_pending -= 1
		_reload_elapsed = 0.0
		if _pending <= 0:
			_transition(State.READY)
		return
	_set_rounds(id, _rounds(id) + _frozen_letter.repeat(_pending))
	_pending = 0
	_transition(State.READY)


func _trigger_down() -> bool:
	var down := Input.is_action_pressed(&"fire")
	var pressed := down and not _fire_was
	_fire_was = down
	var prof := Relics.slot(active_gun())
	if bool(prof.get("hold", false)):
		return down
	return pressed


func _fire_active() -> void:
	var id := active_gun()
	if _tool(id):
		return
	var text := _rounds(id)
	if text.is_empty():
		return
	var ap := text.substr(text.length() - 1, 1) == "a"
	var fired := false
	if id == &"shotgun":
		fired = _fire_pellets(ap)
	else:
		var yaw := 0.0
		if id == &"smg":
			yaw = randf_range(-Config.SMG_YAW, Config.SMG_YAW)
		elif id == &"rifle":
			yaw = randf_range(-spread, spread)
		var prof := Relics.slot(id)
		var damage := _shot_damage(id, ap, prof)
		fired = _launch(damage, ap, yaw, float(prof.get("bullet_speed", Config.BULLET_SPEED)), true)
	if not fired:
		return
	_set_rounds(id, text.substr(0, text.length() - 1))
	if id == &"rifle" or id == &"shotgun":
		spread = minf(_spread_cap(), spread + Config.SPREAD_STEP)
	if _rounds(id).is_empty():
		_tell_empty()
	_arm_cooldown(float(Relics.slot(id).get("interval", Config.FIRE_INTERVAL)))


func _spawn_bullet(is_ap: bool, damage: int, yaw_bias: float = 0.0, announce: bool = true, pellet: bool = false) -> bool:
	var shooter := get_parent() as Node3D
	if shooter == null:
		return false
	var forward: Vector3 = -shooter.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < Config.AIM_RAY_EPSILON:
		return false
	forward = forward.normalized()
	var yaw: float = yaw_bias
	if not using_shotgun:
		yaw += randf_range(-spread, spread)
	forward = forward.rotated(Vector3.UP, yaw)
	var origin := shooter.global_position + forward * Config.MUZZLE_DISTANCE
	origin.y = Config.BULLET_HEIGHT
	if _pool == null:
		return false
	var bullet := _pool.call("acquire") as Node
	if bullet == null:
		return false
	bullet.call("launch", forward, origin, is_ap, damage, true, -1.0, pellet)
	if announce:
		_emit_shot(is_ap, origin, forward)
	if not using_shotgun:
		spread = minf(_spread_cap(), spread + Config.SPREAD_STEP)
	return true


func _fire_pellets(armor_piercing: bool) -> bool:
	var pellet_damage: int = Config.SHOTGUN_AP_DAMAGE if armor_piercing else Config.SHOTGUN_RAW_DAMAGE
	var count: int = Config.SHOTGUN_PELLETS
	var fired := false
	for index: int in count:
		var along: float = 0.5 if count <= 1 else float(index) / float(count - 1)
		var yaw: float = lerpf(-Config.SHOTGUN_SPREAD, Config.SHOTGUN_SPREAD, along)
		if _spawn_bullet(armor_piercing, pellet_damage, yaw, not fired, true):
			fired = true
	return fired


func _recover_spread(delta: float) -> void:
	var floor_spread := 0.0
	var body := get_parent() as CharacterBody3D
	if body != null and Vector2(body.velocity.x, body.velocity.z).length() > 0.2:
		floor_spread = Config.SPREAD_MOVE
	spread = move_toward(spread, floor_spread, Config.SPREAD_RECOVER * delta)


func _spread_cap() -> float:
	return Config.SPREAD_MAX * pow(Config.SPREAD_LEVEL_SCALE, spread_level)


func _emit_shot(is_ap: bool, place: Vector3, direction: Vector3) -> void:
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"shot_fired", is_ap, place, direction)


func equip_shotgun() -> void:
	has_shotgun = true
	if _guns.has(&"shotgun") and (_rounds(&"shotgun").length() > 0 or _stock(&"shotgun") > 0):
		_set_stock(&"shotgun", _stock(&"shotgun") + Config.SHOTGUN_START_TUBE)
		var board := get_tree().get_first_node_in_group(&"loadout")
		if board != null:
			board.call(&"note_weapon", &"shotgun")
		return
	var loaded := mini(Config.SHOTGUN_START_TUBE, Config.SHOTGUN_RESERVE)
	_guns[&"shotgun"] = {"rounds": "a".repeat(loaded), "reserve": Config.SHOTGUN_RESERVE - loaded}
	_mirror()
	if slot_a != &"shotgun" and slot_b != &"shotgun":
		slot_b = &"shotgun"
	var index := 0 if slot_a == &"shotgun" else 1
	if active_slot != index:
		select_slot(index)
	else:
		using_shotgun = true
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"note_weapon", &"shotgun")


func select_weapon(shotgun: bool) -> bool:
	if shotgun == using_shotgun:
		return false
	if shotgun and not has_shotgun:
		return false
	var keep_cooldown: bool = _state == State.COOLDOWN
	var cooldown_left: float = _cooldown
	_refund_pending()
	using_shotgun = shotgun
	if keep_cooldown:
		_state = State.COOLDOWN
		_cooldown = cooldown_left
		_reload_elapsed = 0.0
		_pending = 0
		return true
	_transition(State.READY)
	return true


func toggle_weapon() -> bool:
	return select_slot(1 - active_slot)


func _refund_pending() -> void:
	if _pending <= 0:
		return
	var id := active_gun()
	_set_stock(id, _stock(id) + _pending)
	if id == &"rifle":
		_announce_reserve(_pending, &"reload_hold")
	_pending = 0


func grant_offer(offer_id: StringName) -> bool:
	if offer_closed(offer_id):
		return false
	match offer_id:
		&"reload":
			reload_level += 1
			reload_time = Config.RELOAD_TIME * pow(Config.RELOAD_LEVEL_SCALE, reload_level)
			return true
		&"magazine":
			mag_level += 1
			mag_size = Config.MAG_SIZE + Config.MAG_BONUS * mag_level
			return true
		&"spread":
			spread_level += 1
			return true
		&"pierce":
			pierce_bonus += 1
			return true
		&"ricochet":
			ricochet_bonus += 1
			return true
		&"reload_move":
			reload_move_level += 1
			return true
		&"cover", &"barrel":
			var waves := get_tree().get_first_node_in_group(&"waves")
			if waves == null:
				return false
			return bool(waves.call(&"grant_offer", offer_id))
	return false


func try_buy_offer(offer_id: StringName) -> bool:
	match offer_id:
		&"reload":
			return try_buy_faster_reload()
		&"magazine":
			return try_buy_magazine()
		&"spread":
			if spread_level >= Config.SPREAD_MAX_LEVEL or not spend_reserve(_priced(Config.SHOP_SPREAD_COST)):
				return false
			spread_level += 1
			return true
		&"pierce":
			if pierce_bonus >= Config.PIERCE_MAX_LEVEL or not spend_reserve(_priced(Config.SHOP_PIERCE_COST)):
				return false
			pierce_bonus += 1
			return true
		&"ricochet":
			if ricochet_bonus >= Config.RICOCHET_MAX_LEVEL or not spend_reserve(_priced(Config.SHOP_RICOCHET_COST)):
				return false
			ricochet_bonus += 1
			return true
		&"reload_move":
			if reload_move_level >= Config.RELOAD_MOVE_MAX_LEVEL or not spend_reserve(_priced(Config.SHOP_RELOAD_MOVE_COST)):
				return false
			reload_move_level += 1
			return true
		&"cover", &"barrel":
			var waves := get_tree().get_first_node_in_group(&"waves")
			if waves == null:
				return false
			return bool(waves.call("try_buy_offer", offer_id))
	return false


func describe_offer(offer_id: StringName) -> String:
	match offer_id:
		&"reload":
			return "Быстрее перезарядка — %d" % _priced(Config.SHOP_RELOAD_COST)
		&"cover":
			return "Крепче укрытия — %d" % _priced(Config.SHOP_COVER_COST)
		&"magazine":
			return "Больше магазин — %d" % _priced(Config.SHOP_MAG_COST)
		&"spread":
			return "Ровнее ствол — %d" % _priced(Config.SHOP_SPREAD_COST)
		&"pierce":
			return "Глубже пробитие — %d" % _priced(Config.SHOP_PIERCE_COST)
		&"ricochet":
			return "Ещё рикошет — %d" % _priced(Config.SHOP_RICOCHET_COST)
		&"barrel":
			return "Толще бочки — %d" % _priced(Config.SHOP_BARREL_COST)
		&"reload_move":
			return "Быстрее на перезарядке — %d" % _priced(Config.SHOP_RELOAD_MOVE_COST)
	return ""


func offer_closed(offer_id: StringName) -> bool:
	match offer_id:
		&"reload":
			return reload_level >= Config.RELOAD_MAX_LEVEL
		&"magazine":
			return mag_level >= Config.MAG_MAX_LEVEL
		&"spread":
			return spread_level >= Config.SPREAD_MAX_LEVEL
		&"pierce":
			return pierce_bonus >= Config.PIERCE_MAX_LEVEL
		&"ricochet":
			return ricochet_bonus >= Config.RICOCHET_MAX_LEVEL
		&"reload_move":
			return reload_move_level >= Config.RELOAD_MOVE_MAX_LEVEL
		&"cover", &"barrel":
			var waves := get_tree().get_first_node_in_group(&"waves")
			if waves == null:
				return true
			return bool(waves.call("offer_closed", offer_id))
	return true


func _match_running() -> bool:
	return RunState.is_running(get_tree())


func _announce_reserve(delta: int, reason: StringName) -> void:
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"reserve_changed", delta, reserve, reason)


func _popup(amount: int) -> void:
	if amount == 0:
		return
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.call("popup_reserve", amount)


func _shop_open() -> bool:
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves == null:
		return false
	return bool(waves.get("shopping"))


func active_gun() -> StringName:
	var id := slot_a if active_slot == 0 else slot_b
	if id == &"":
		return &"rifle"
	return id


func select_slot(index: int) -> bool:
	if index != 0 and index != 1:
		return false
	var id := slot_a if index == 0 else slot_b
	if id == &"" or index == active_slot:
		return false
	var keep_cooldown: bool = _state == State.COOLDOWN
	var cooldown_left: float = _cooldown
	_arming = false
	_arm_time = 0.0
	_refund_pending()
	active_slot = index
	using_shotgun = active_gun() == &"shotgun"
	if keep_cooldown:
		_state = State.COOLDOWN
		_cooldown = cooldown_left
		_reload_elapsed = 0.0
		_pending = 0
		return true
	_transition(State.READY)
	return true


func equip_slot(index: int, id: StringName) -> void:
	if id == &"" or id == &"launcher" or id == &"fan":
		return
	var rules := get_tree().get_first_node_in_group(&"flow")
	if index == 1 and rules != null and bool(rules.call(&"has_mutator", &"one_gun")):
		return
	if id == &"shotgun":
		has_shotgun = true
		if not _guns.has(&"shotgun") or (_rounds(&"shotgun").is_empty() and _stock(&"shotgun") <= 0):
			var loaded := mini(Config.SHOTGUN_START_TUBE, Config.SHOTGUN_RESERVE)
			_guns[&"shotgun"] = {"rounds": "a".repeat(loaded), "reserve": Config.SHOTGUN_RESERVE - loaded}
			_mirror()
	elif id != &"rifle":
		_row(id)
	if index == 0:
		slot_a = id
	else:
		slot_b = id
	if active_slot != index:
		_arming = false
		_arm_time = 0.0
		_refund_pending()
		active_slot = index
	using_shotgun = active_gun() == &"shotgun"
	_transition(State.READY)
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"note_weapon", id)


func clear_slot(index: int) -> void:
	if index == 0:
		slot_a = &""
	else:
		slot_b = &""
	if active_slot == index:
		active_slot = 1 if slot_a == &"" and slot_b != &"" else 0
	using_shotgun = active_gun() == &"shotgun"


func reset_slots() -> void:
	slot_a = &"rifle"
	slot_b = &""
	active_slot = 0
	using_shotgun = false
	_guns.clear()
	_pending = 0
	_guns[&"rifle"] = {"rounds": "a".repeat(mag_size), "reserve": Config.START_RESERVE}
	_mirror()
	_transition(State.READY)


func has_second() -> bool:
	return slot_b != &""


func swap_second(id: StringName) -> bool:
	if slot_b == &"":
		return false
	equip_slot(1, id)
	return true


func add_gun_ammo(id: StringName, amount: int) -> void:
	if id == &"rifle" or id == &"":
		add_reserve(amount)
		return
	if id == &"shotgun":
		add_shells(amount)
		return
	if _tool(id):
		var state := _row(id)
		state["reserve"] = int(state.get("reserve", 0)) + amount
		return
	_set_stock(id, _stock(id) + amount)


func guns_blob() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for id: Variant in _guns.keys():
		var key := StringName(String(id))
		var state: Dictionary = _guns[key]
		if _tool(key):
			parts.append("%s:%d:%d" % [String(key), int(state.get("mag", 0)), int(state.get("reserve", 0))])
			continue
		var extra := _pending if _state == State.RELOADING and key == active_gun() else 0
		var rounds := String(state.get("rounds", ""))
		var shown := "." if rounds.is_empty() else rounds
		parts.append("%s:%d:%s" % [String(key), int(state.get("reserve", 0)) + extra, shown])
	return "|".join(parts)


func gun_color() -> Color:
	var id := active_gun()
	if id == &"rifle":
		return Config.RIFLE_COLOR
	if id == &"shotgun":
		return Config.SHOTGUN_COLOR
	return Relics.gun(id).get("color", Config.RIFLE_COLOR)


func gun_size() -> Vector3:
	var id := active_gun()
	if id == &"shotgun":
		return Vector3(0.16, 0.12, 0.62)
	if id == &"rifle":
		return Vector3(0.08, 0.08, 0.9)
	return Relics.gun(id).get("size", Vector3(0.08, 0.08, 0.9))


func hud_name() -> String:
	return Relics.gun_name(active_gun())


func hud_ammo() -> String:
	var id := active_gun()
	if _tool(id):
		var state := _row(id)
		return "%d / %d" % [int(state.get("mag", 0)), int(state.get("reserve", 0))]
	return "%d / %d" % [_rounds(id).length(), _stock(id)]


func hud_other() -> String:
	var other := slot_b if active_slot == 0 else slot_a
	if other == &"":
		return ""
	var label := "2" if active_slot == 0 else "1"
	return "%s — %s" % [label, Relics.gun_name(other)]


func hud_hint() -> String:
	if wants_reload_hint():
		return "Нажми R"
	if slot_b != &"":
		return "1 и 2 — слоты    F — сменить    Пробел — кувырок"
	return "Пробел — кувырок    Q в бою — гаджет"


func _drop_special_slots() -> void:
	if slot_a == &"launcher" or slot_a == &"fan":
		slot_a = &"rifle"
	if slot_b == &"launcher" or slot_b == &"fan":
		slot_b = &""
	if active_slot == 1 and slot_b == &"":
		active_slot = 0


func hud_fan_line() -> String:
	var state := _gun_state(&"fan")
	if _fan_reload > 0.0:
		return "3 — веер заряжается. Им сносят зелёный рой"
	return "3 — веер %d/%d. Конус, сносит зелёный рой" % [int(state.get("mag", 0)), int(state.get("reserve", 0))]


func hud_launcher_line() -> String:
	var state := _gun_state(&"launcher")
	if _lob_reload > 0.0:
		return "4 — гранатомёт заряжается"
	return "4 — гранатомёт %d/%d. Толстые, толпа, ящики" % [int(state.get("mag", 0)), int(state.get("reserve", 0))]


func _fan_tick(delta: float) -> void:
	if _fan_left > 0.0:
		_fan_left = maxf(0.0, _fan_left - delta)
		if _fan_left <= 0.0 and _fan_mesh != null:
			_fan_mesh.queue_free()
			_fan_mesh = null
	var state := _gun_state(&"fan")
	var prof := Relics.gun(&"fan")
	if _fan_wait > 0.0:
		_fan_wait = maxf(0.0, _fan_wait - delta)
	if _fan_reload > 0.0:
		_fan_reload = maxf(0.0, _fan_reload - delta)
		if _fan_reload <= 0.0:
			_fan_fill(state, prof)
		return
	if _fan_wait > 0.0 or not Input.is_action_just_pressed(&"fan"):
		return
	if int(state.get("mag", 0)) <= 0:
		if int(state.get("reserve", 0)) > 0:
			_fan_reload = float(prof.get("reload", 1.0))
		return
	state["mag"] = int(state["mag"]) - 1
	_guns[&"fan"] = state
	_fan_wait = float(prof.get("interval", 0.32))
	_fan_blast(int(prof.get("damage", 1)), float(prof.get("range", 5.5)), float(prof.get("dot", 0.34)))
	if int(state["mag"]) <= 0 and int(state.get("reserve", 0)) > 0:
		_fan_reload = float(prof.get("reload", 1.0))


func _fan_fill(state: Dictionary, prof: Dictionary) -> void:
	var need := int(prof.get("mag", 1)) - int(state.get("mag", 0))
	var take := mini(need, int(state.get("reserve", 0)))
	if take <= 0:
		return
	state["mag"] = int(state.get("mag", 0)) + take
	state["reserve"] = int(state.get("reserve", 0)) - take
	_guns[&"fan"] = state


func _launcher_tick(delta: float) -> void:
	var state := _gun_state(&"launcher")
	var prof := Relics.gun(&"launcher")
	if _lob_wait > 0.0:
		_lob_wait = maxf(0.0, _lob_wait - delta)
	if _lob_reload > 0.0:
		_lob_reload = maxf(0.0, _lob_reload - delta)
		if _lob_reload <= 0.0:
			var need := int(prof.get("mag", 1)) - int(state.get("mag", 0))
			var take := mini(need, int(state.get("reserve", 0)))
			if take > 0:
				state["mag"] = int(state.get("mag", 0)) + take
				state["reserve"] = int(state.get("reserve", 0)) - take
			_guns[&"launcher"] = state
		return
	if _lob_wait > 0.0 or not Input.is_action_just_pressed(&"lob"):
		return
	if int(state.get("mag", 0)) <= 0:
		if int(state.get("reserve", 0)) > 0:
			_lob_reload = float(prof.get("reload", 1.5))
		return
	state["mag"] = int(state["mag"]) - 1
	_guns[&"launcher"] = state
	_lob_wait = float(prof.get("interval", 0.5))
	_lob(false, true)
	if int(state["mag"]) <= 0 and int(state.get("reserve", 0)) > 0:
		_lob_reload = float(prof.get("reload", 1.5))


func _fan_blast(damage: int, reach: float, dot: float) -> void:
	var player := get_parent() as Node3D
	if player == null:
		return
	var aim: Vector3 = player.get(&"_aim_point")
	var dir := aim - player.global_position
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = -player.global_transform.basis.z
		dir.y = 0.0
	if dir.length_squared() < 0.01:
		return
	dir = dir.normalized()
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy == null or not enemy.has_method(&"take_damage"):
			continue
		var to := enemy.global_position - player.global_position
		to.y = 0.0
		var distance := to.length()
		if distance < 0.05 or distance > reach:
			continue
		if dir.dot(to / distance) < dot:
			continue
		if enemy.has_method(&"absorb_hit"):
			enemy.call(&"absorb_hit", damage, dir, 0, false)
		else:
			enemy.call(&"take_damage", damage)
	_fan_show(player.global_position, dir, reach)
	var speaker := get_tree().get_first_node_in_group(&"sound")
	if speaker != null:
		speaker.call(&"shot", &"fan")


func _fan_show(origin: Vector3, dir: Vector3, reach: float) -> void:
	if _fan_mesh != null:
		_fan_mesh.queue_free()
	var mesh_node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(reach * 0.7, 0.12, reach * 0.55)
	mesh_node.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.45, 0.95, 0.35, 0.35)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.emission_enabled = true
	material.emission = Color(0.5, 1.0, 0.4)
	mesh_node.material_override = material
	var scene := get_tree().current_scene
	if scene == null:
		return
	scene.add_child(mesh_node)
	var place := origin + dir * reach * 0.28
	place.y = 0.7
	mesh_node.global_position = place
	mesh_node.look_at(place + dir, Vector3.UP)
	_fan_mesh = mesh_node
	_fan_left = 0.12


func mag_cap() -> int:
	var bonus := 0
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		bonus = int(board.call(&"mag_bonus"))
	return mag_size + bonus


func _paced(duration: float) -> float:
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board == null:
		return duration
	return duration * float(board.call(&"reload_mult"))


func _tell_empty() -> void:
	var board := get_tree().get_first_node_in_group(&"loadout")
	var shooter := get_parent() as Node3D
	if board != null and shooter != null:
		board.call(&"on_mag_empty", shooter.global_position)


func _tool(id: StringName) -> bool:
	return id == &"fan" or id == &"launcher"


func _row(id: StringName) -> Dictionary:
	if not _guns.has(id):
		_guns[id] = _blank(id)
	return _guns[id]


func _gun_state(id: StringName) -> Dictionary:
	return _row(id)


func _blank(id: StringName) -> Dictionary:
	if _tool(id):
		var prof := Relics.gun(id)
		return {"mag": int(prof.get("mag", 1)), "reserve": int(prof.get("reserve", 0))}
	var letter := "r" if StringName(Relics.slot(id).get("kind", &"ap")) == &"raw" else "a"
	return {"rounds": letter.repeat(_fresh_count(id)), "reserve": _fresh_stock(id)}


func _fresh_count(id: StringName) -> int:
	if id == &"rifle":
		return mag_cap()
	if id == &"shotgun":
		return Config.SHOTGUN_START_TUBE
	return int(Relics.gun(id).get("mag", 1))


func _fresh_stock(id: StringName) -> int:
	if id == &"rifle":
		return Config.START_RESERVE
	if id == &"shotgun":
		return Config.SHOTGUN_RESERVE - Config.SHOTGUN_START_TUBE
	return int(Relics.gun(id).get("reserve", 0))


func _rounds(id: StringName) -> String:
	return String(_row(id).get("rounds", ""))


func _stock(id: StringName) -> int:
	return int(_row(id).get("reserve", 0))


func _set_rounds(id: StringName, text: String) -> void:
	var row := _row(id)
	row["rounds"] = text
	row["mag"] = text.length()
	_guns[id] = row
	_mirror()


func _set_stock(id: StringName, amount: int) -> void:
	var row := _row(id)
	row["reserve"] = amount
	_guns[id] = row
	_mirror()


func _mirror() -> void:
	var rifle := _row(&"rifle")
	mag = String(rifle.get("rounds", "")).length()
	reserve = int(rifle.get("reserve", 0))
	if _guns.has(&"shotgun"):
		var shells: Dictionary = _guns[&"shotgun"]
		tube = String(shells.get("rounds", "")).length()
		shotgun_reserve = int(shells.get("reserve", 0))
	using_shotgun = active_gun() == &"shotgun"


func _cap(id: StringName) -> int:
	if id == &"rifle":
		return mag_cap()
	if id == &"shotgun":
		return Config.SHOTGUN_TUBE
	if id == &"smg":
		return int(Relics.gun(&"smg").get("mag", 24)) + mag_cap() - mag_size
	return int(Relics.gun(id).get("mag", 1))


func _take_count(id: StringName, long_mode: bool) -> int:
	var room := _cap(id) - _rounds(id).length()
	var stock := _stock(id)
	if room <= 0 or stock <= 0:
		return 0
	if long_mode or _cap(id) <= 1:
		return mini(room, stock)
	var ceiling := int(ceil(float(_cap(id)) * Config.RELOAD_FAST_FRACTION))
	return mini(ceiling, mini(room, stock))


func _letter(id: StringName, long_mode: bool) -> String:
	var kind := StringName(Relics.slot(id).get("kind", &"ap"))
	if kind == &"raw":
		return "r"
	if kind == &"ap":
		return "a"
	return "a" if long_mode else "r"


func _step_time(id: StringName, long_mode: bool) -> float:
	var prof := Relics.slot(id)
	var duration := float(prof.get("long", 1.0)) if long_mode or _cap(id) <= 1 else float(prof.get("fast", 1.0))
	if id == &"rifle":
		duration *= pow(Config.RELOAD_LEVEL_SCALE, reload_level)
	return _paced(duration)


func _shot_damage(id: StringName, ap: bool, prof: Dictionary) -> int:
	if id == &"rifle":
		return Config.AP_DAMAGE if ap else Config.RAW_DAMAGE
	return int(prof.get("damage", 1))


func _read_blob(blob: String) -> void:
	for piece: String in blob.split("|", false):
		var bits := piece.split(":")
		if bits.size() != 3:
			continue
		var id := StringName(bits[0])
		if _tool(id):
			if _digits(bits[1]) and _digits(bits[2]):
				_guns[id] = {"mag": int(bits[1]), "reserve": int(bits[2])}
			continue
		if _digits(bits[2]) and _digits(bits[1]):
			_guns[id] = {"rounds": "a".repeat(maxi(0, int(bits[1]))), "reserve": int(bits[2])}
			continue
		var letters := _letters(bits[2])
		if letters.is_empty() and bits[2] != "." and _digits(bits[1]) and _digits(bits[2]):
			_guns[id] = {"rounds": "a".repeat(maxi(0, int(bits[1]))), "reserve": int(bits[2])}
			continue
		_guns[id] = {"rounds": letters, "reserve": int(bits[1]) if _digits(bits[1]) else 0}


func _digits(text: String) -> bool:
	if text.is_empty():
		return false
	for index: int in text.length():
		var code := text.unicode_at(index)
		if code < 48 or code > 57:
			return false
	return true


func _letters(text: String) -> String:
	if text == ".":
		return ""
	var out := ""
	for index: int in text.length():
		var ch := text.substr(index, 1)
		if ch == "a" or ch == "r":
			out += ch
	return out


func _arm_cooldown(interval: float) -> void:
	_state = State.COOLDOWN
	_cooldown = interval
	_reload_elapsed = 0.0
	_pending = 0


func _launch(damage: int, armor_piercing: bool, yaw_bias: float, bullet_speed: float, announce: bool) -> bool:
	var shooter := get_parent() as Node3D
	if shooter == null or _pool == null:
		return false
	var forward: Vector3 = -shooter.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < Config.AIM_RAY_EPSILON:
		return false
	forward = forward.normalized().rotated(Vector3.UP, yaw_bias)
	var origin := shooter.global_position + forward * Config.MUZZLE_DISTANCE
	origin.y = Config.BULLET_HEIGHT
	var bullet := _pool.call(&"acquire") as Node
	if bullet == null:
		return false
	bullet.call(&"launch", forward, origin, armor_piercing, damage, true, bullet_speed)
	if announce:
		_emit_shot(armor_piercing, origin, forward)
	return true


func _lob(at_feet: bool, tuned: bool = false) -> void:
	var shooter := get_parent() as Node3D
	if shooter == null or get_tree().current_scene == null:
		return
	var from := shooter.global_position
	var prof := Relics.gun(&"launcher")
	var aim := from
	if not at_feet:
		aim = _lob_aim(shooter, from, float(prof.get("range", 12.0))) if tuned else from + (-shooter.global_transform.basis.z) * 11.0
	var shell := Node3D.new()
	shell.set_script(GrenadeScript)
	get_tree().current_scene.add_child(shell)
	var origin := from + Vector3(0.0, 1.1, 0.0)
	if tuned:
		shell.call(&"launch", origin, aim, int(prof.get("damage", 12)), float(prof.get("radius", 4.8)), int(prof.get("cover", 5)))
	else:
		shell.call(&"launch", origin, aim)
	if not tuned:
		return
	var speaker := get_tree().get_first_node_in_group(&"sound")
	if speaker != null:
		speaker.call(&"shot", &"launcher")


func _lob_aim(shooter: Node3D, from: Vector3, reach: float) -> Vector3:
	var point: Vector3 = shooter.get(&"_aim_point")
	var flat := point - from
	flat.y = 0.0
	if flat.length() > reach:
		flat = flat.normalized() * reach
	if flat.length_squared() < 0.16:
		var forward := -shooter.global_transform.basis.z
		forward.y = 0.0
		if forward.length_squared() < 0.01:
			forward = Vector3.FORWARD
		flat = forward.normalized() * minf(reach, 6.0)
	var aim := from + flat
	aim.y = 0.2
	return aim


func clamp_reserve(limit: int) -> void:
	for id: StringName in _guns:
		if id == &"fan" or id == &"launcher":
			continue
		var row: Dictionary = _guns[id]
		row["reserve"] = mini(int(row.get("reserve", 0)), limit)
		_guns[id] = row
	_mirror()


func _priced(base: int) -> int:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return base
	return int(flow.call(&"priced", base))
