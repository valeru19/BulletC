## One state machine for every slotted gun, including the launcher (stage 26). R tap starts
## a fast reload, hold starts a long one. The magazine is a string: left is the bottom, right
## is the next shot. Ammo type is fixed per gun (kind field), not by reload method (rule 0.2),
## except the shotgun which keeps its own pellet-type-by-reload-method rule unchanged.
## Three class slots: slot_a = light (revolver/smg), slot_b = main (rifle/shotgun/machine_gun),
## slot_c = heavy (launcher). active_slot in [0,1,2].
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
var has_shotgun: bool = false
var shotgun_reserve: int = 0
var tube: int = 0
var spread: float = 0.0
var spread_level: int = 0
var pierce_bonus: int = 0
var ricochet_bonus: int = 0
var reload_move_level: int = 0
var slot_a: StringName = &""
var slot_b: StringName = &"rifle"
var slot_c: StringName = &"launcher"
var active_slot: int = 1
var _guns: Dictionary = {}
var _arming: bool = false
var _arm_time: float = 0.0
var reload_danger: float = 0.0
var _move_mult: float = 1.0
var _frozen_letter: String = "a"
var _frozen_step: float = 0.0
var _reject: float = 0.0
var _reload_was: bool = false
var _fire_was: bool = false
var _fire_edge: bool = false
var _draw_left: float = 0.0
var _ready_left: float = 0.0
var _need_ready: bool = false
var _queued_shot: bool = false
var _recoil_yaw: float = 0.0
var _low_sent: bool = false


func _ready() -> void:
	add_to_group(&"weapon")
	_drop_special_slots()
	mag_size = Config.MAG_SIZE
	reload_time = Config.RELOAD_TIME
	_guns[&"rifle"] = {"rounds": "a".repeat(mag_size), "reserve": Config.START_RESERVE}
	_guns[&"launcher"] = _blank(&"launcher")
	_mirror()


func _physics_process(delta: float) -> void:
	if not _match_running() or _shop_open():
		return
	_draw_left = maxf(_draw_left - delta, 0.0)
	if _draw_left <= 0.0:
		_ready_left = maxf(_ready_left - delta, 0.0)
	_recoil_yaw = move_toward(_recoil_yaw, 0.0, Config.RECOIL_DECAY * delta)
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
			if _state == State.READY:
				var want := _trigger_down()
				if _queued_shot and _draw_left <= 0.0 and _ready_left <= 0.0:
					want = true
				if want:
					_fire_active()


func is_reloading() -> bool:
	return _state == State.RELOADING


func hold_ratio() -> float:
	if not _arming or Config.RELOAD_HOLD_THRESHOLD <= 0.0:
		return 0.0
	return clampf(_arm_time / Config.RELOAD_HOLD_THRESHOLD, 0.0, 1.0)


func reject_active() -> bool:
	return _reject > 0.0


func drawing() -> bool:
	return _draw_left > 0.0


func spread_ratio() -> float:
	var cap := _spread_cap()
	if cap <= 0.001:
		return 0.0
	return clampf(spread / cap, 0.0, 1.0)


func turn_rate() -> float:
	return float(Relics.feel(active_gun()).get("turn", 14.0))


func walk_scale() -> float:
	return float(Relics.feel(active_gun()).get("walk", 1.0))


func recoil_yaw() -> float:
	return _recoil_yaw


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
	return _rounds(active_gun())


func mag_markup() -> String:
	var id := active_gun()
	var text := _rounds(id)
	var gap := maxi(0, _cap(id) - text.length())
	return text + ".".repeat(gap)


func reload_ratio() -> float:
	if _state != State.RELOADING or _frozen_step <= 0.0:
		return 0.0
	return clampf(_reload_elapsed / _frozen_step, 0.0, 1.0)


func wants_reload_hint() -> bool:
	var id := active_gun()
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


## Этап 26: формат сейва с "slot_c" — новый (3 класс-слота, slot_a/b/c уже проставлены по
## классу). Формат со "slot_a"/"slot_b" без "slot_c" — старый (любой ствол в любом слоте,
## active_slot 0/1) и мигрируется по классу ствола. "sniper" переименовывается в "rifle",
## "fan" выбрасывается из строки магазина — оба относятся к удалённым механикам этапа 26.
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
	tube = int(data.get("tube", 0))
	shotgun_reserve = int(data.get("shotgun_reserve", 0))
	_guns.clear()
	var guns_text := _migrate_blob(String(data.get("guns", "")))
	if data.has("slot_c"):
		slot_a = StringName(String(data.get("slot_a", "")))
		slot_b = StringName(String(data.get("slot_b", "rifle")))
		slot_c = StringName(String(data.get("slot_c", "launcher")))
		active_slot = int(data.get("active_slot", 1))
		_read_blob(guns_text)
	elif data.has("slot_a"):
		var old_a := _migrate_id(StringName(String(data.get("slot_a", "rifle"))))
		var old_b := _migrate_id(StringName(String(data.get("slot_b", ""))))
		var old_active: int = int(data.get("active_slot", 0))
		var old_active_id := old_a if old_active == 0 else old_b
		slot_a = &""
		slot_b = &""
		slot_c = &""
		_place(old_a)
		_place(old_b)
		active_slot = _class_index(old_active_id) if old_active_id != &"" else 1
		_read_blob(guns_text)
	elif has_shotgun:
		slot_a = &""
		slot_b = &"shotgun"
		slot_c = &"launcher"
		active_slot = 1
	if not _guns.has(&"rifle"):
		var filled: int = int(data.get("mag", mag_size))
		_guns[&"rifle"] = {"rounds": "a".repeat(maxi(0, filled)), "reserve": int(data.get("reserve", 0))}
	if has_shotgun and not _guns.has(&"shotgun"):
		_guns[&"shotgun"] = {"rounds": "a".repeat(maxi(0, tube)), "reserve": shotgun_reserve}
	if (slot_a == &"launcher" or slot_b == &"launcher" or slot_c == &"launcher") and not _guns.has(&"launcher"):
		_guns[&"launcher"] = _blank(&"launcher")
	_drop_special_slots()
	_mirror()
	_transition(State.READY)
	_draw_left = 0.0
	_ready_left = 0.0
	_need_ready = false
	_queued_shot = false


func _migrate_blob(text: String) -> String:
	var fixed := text.replace("sniper:", "rifle:")
	var kept: PackedStringArray = []
	for piece: String in fixed.split("|", false):
		if not piece.begins_with("fan:"):
			kept.append(piece)
	return "|".join(kept)


func _migrate_id(id: StringName) -> StringName:
	if id == &"sniper":
		return &"rifle"
	if id == &"fan":
		return &""
	return id


func _place(id: StringName) -> void:
	if id == &"" or id == &"fan":
		return
	match _class_index(id):
		0:
			slot_a = id
		1:
			slot_b = id
		2:
			slot_c = id


## Класс ствола: 0 лёгкое (револьвер/ПП), 1 основное (винтовка/дробовик/пулемёт), 2 тяжёлое (гранатомёт).
func _class_index(id: StringName) -> int:
	match id:
		&"revolver", &"smg":
			return 0
		&"launcher":
			return 2
	return 1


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
				sound.call(&"reload_staged", reload_danger >= 0.9)
		State.COOLDOWN:
			_reload_elapsed = 0.0


func _tick_arm(delta: float, allow_press: bool = true) -> void:
	var down := Input.is_action_pressed(&"reload")
	var pressed := down and not _reload_was
	var released := not down and _reload_was
	_reload_was = down
	if allow_press and not _arming and pressed:
		if _take_count(active_gun(), false) <= 0:
			_deny()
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
		_deny()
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
		_low_sent = false
		_pending -= 1
		_reload_elapsed = 0.0
		if _pending <= 0:
			_transition(State.READY)
		return
	_set_rounds(id, _rounds(id) + _frozen_letter.repeat(_pending))
	_low_sent = false
	_pending = 0
	_transition(State.READY)


func _trigger_down() -> bool:
	var down := Input.is_action_pressed(&"fire")
	var pressed := down and not _fire_was
	_fire_was = down
	_fire_edge = pressed
	var prof := Relics.slot(active_gun())
	if bool(prof.get("hold", false)):
		return down
	return pressed


func _fire_active() -> void:
	var id := active_gun()
	if _draw_left > 0.0:
		return
	if _need_ready:
		var wait := float(Relics.feel(id).get("ready", 0.0))
		_need_ready = false
		if wait > 0.0:
			_ready_left = wait
			_queued_shot = true
			return
	if _ready_left > 0.0:
		_queued_shot = true
		return
	_queued_shot = false
	var text := _rounds(id)
	if text.is_empty():
		if _fire_edge:
			_deny()
		return
	var ap := text.substr(text.length() - 1, 1) == "a"
	var fired := false
	if id == &"shotgun":
		fired = _fire_pellets(ap)
	elif id == &"launcher":
		fired = _fire_grenade()
	else:
		var yaw := 0.0
		if id == &"smg" or id == &"machine_gun":
			yaw = randf_range(-Config.SMG_YAW, Config.SMG_YAW)
		yaw += randf_range(-spread, spread)
		var prof := Relics.slot(id)
		var damage := _shot_damage(id, ap, prof)
		fired = _launch(damage, ap, yaw, float(prof.get("bullet_speed", Config.BULLET_SPEED)), true)
	if not fired:
		return
	_set_rounds(id, text.substr(0, text.length() - 1))
	if id != &"launcher":
		_apply_feel(id)
	if text.length() <= 2:
		_warn_low()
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
	var yaw: float = yaw_bias + randf_range(-spread, spread)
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
	return true


## Этап 26: гранатомёт стреляет через общий спуск/R, как любой другой ствол в слоте.
func _fire_grenade() -> bool:
	set_meta(&"scoring_gun", &"launcher")
	_lob(false, true)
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
	var row := Relics.feel(active_gun())
	var body := get_parent() as CharacterBody3D
	var moving := body != null and Vector2(body.velocity.x, body.velocity.z).length() > 0.2
	if moving:
		spread = minf(_spread_cap(), spread + float(row.get("spread_move", 0.0)) * delta)
	else:
		spread = maxf(0.0, spread - float(row.get("spread_recover", Config.SPREAD_RECOVER)) * delta)


func _spread_cap() -> float:
	var cap := float(Relics.feel(active_gun()).get("spread_max", Config.SPREAD_MAX))
	if active_gun() == &"rifle":
		cap *= pow(Config.SPREAD_LEVEL_SCALE, spread_level)
	return maxf(cap, 0.001)


func _begin_draw() -> void:
	var row := Relics.feel(active_gun())
	_draw_left = float(row.get("draw", 0.0))
	_ready_left = 0.0
	_need_ready = float(row.get("ready", 0.0)) > 0.0
	_queued_shot = false
	_low_sent = false


func _warn_low() -> void:
	if _low_sent:
		return
	_low_sent = true
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"low_mag")


func _dry() -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"dry")


func _deny() -> void:
	_reject = Config.REJECT_FLASH_TIME
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"dry")


func _apply_feel(id: StringName) -> void:
	var row := Relics.feel(id)
	var step := float(row.get("spread_step", 0.0))
	if step > 0.0:
		spread = minf(_spread_cap(), spread + step)
	_recoil_yaw = minf(_recoil_yaw + float(row.get("recoil", 0.0)), Config.RECOIL_CAP)
	var body := get_parent() as Node
	if body != null and body.has_method(&"kick_gun"):
		body.call(&"kick_gun", float(row.get("kick", 0.0)), float(row.get("kick_time", 0.08)))
	if _rounds(id).length() > 2:
		_low_sent = false


func _punch(id: StringName, direction: Vector3) -> void:
	var row := Relics.feel(id)
	var flat := direction
	flat.y = 0.0
	if flat.length_squared() < 0.0001:
		flat = Vector3.FORWARD
	else:
		flat = flat.normalized()
	_recoil_yaw = minf(_recoil_yaw + float(row.get("recoil", 0.0)), Config.RECOIL_CAP)
	var body := get_parent() as Node
	if body != null and body.has_method(&"kick_gun"):
		body.call(&"kick_gun", float(row.get("kick", 0.0)), float(row.get("kick_time", 0.08)))
	var scene := get_tree().current_scene
	if scene == null:
		return
	if scene.has_method(&"add_shake"):
		scene.call(&"add_shake", float(row.get("shake", 0.0)))
	if scene.has_method(&"add_kick"):
		scene.call(&"add_kick", -flat, float(row.get("cam", 0.0)))
	var effects := get_tree().get_first_node_in_group(&"effects")
	if effects != null and effects.has_method(&"flash_muzzle") and body is Node3D:
		var place := (body as Node3D).global_position
		effects.call(&"flash_muzzle", place, Color(1.0, 0.86, 0.45))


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
	equip_slot(&"shotgun")
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"note_weapon", &"shotgun")


func toggle_weapon() -> bool:
	for step: int in [1, 2]:
		if select_slot((active_slot + step) % 3):
			return true
	return false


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


func _slot_id(index: int) -> StringName:
	match index:
		0:
			return slot_a
		1:
			return slot_b
		2:
			return slot_c
	return &""


func active_gun() -> StringName:
	var id := _slot_id(active_slot)
	if id == &"":
		return &"rifle"
	return id


func select_slot(index: int) -> bool:
	if index < 0 or index > 2:
		return false
	var id := _slot_id(index)
	if id == &"" or index == active_slot:
		return false
	var keep_cooldown: bool = _state == State.COOLDOWN
	var cooldown_left: float = _cooldown
	_arming = false
	_arm_time = 0.0
	_refund_pending()
	active_slot = index
	if keep_cooldown:
		_state = State.COOLDOWN
		_cooldown = cooldown_left
		_reload_elapsed = 0.0
		_pending = 0
		_begin_draw()
		return true
	_transition(State.READY)
	_begin_draw()
	return true


## Единая точка экипировки: слот выбирается по классу ствола (_class_index), не по явному
## индексу — так подбор, алтарь и награды не могут положить ствол не в тот слот.
func equip_slot(id: StringName) -> void:
	if id == &"" or id == &"fan":
		return
	var index := _class_index(id)
	var previous := active_gun()
	var rules := get_tree().get_first_node_in_group(&"flow")
	if index != 1 and rules != null and bool(rules.call(&"has_mutator", &"one_gun")):
		return
	if id == &"shotgun":
		has_shotgun = true
		if not _guns.has(&"shotgun") or (_rounds(&"shotgun").is_empty() and _stock(&"shotgun") <= 0):
			var loaded := mini(Config.SHOTGUN_START_TUBE, Config.SHOTGUN_RESERVE)
			_guns[&"shotgun"] = {"rounds": "a".repeat(loaded), "reserve": Config.SHOTGUN_RESERVE - loaded}
			_mirror()
	elif id != &"rifle":
		_row(id)
	match index:
		0:
			slot_a = id
		1:
			slot_b = id
		2:
			slot_c = id
	if active_slot != index:
		_arming = false
		_arm_time = 0.0
		_refund_pending()
		active_slot = index
	_transition(State.READY)
	if active_gun() != previous:
		_begin_draw()
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"note_weapon", id)


func clear_slot(index: int) -> void:
	match index:
		0:
			slot_a = &""
		1:
			slot_b = &""
		2:
			slot_c = &""
	if active_slot == index:
		active_slot = 1 if slot_b != &"" else (0 if slot_a != &"" else 2)


func reset_slots() -> void:
	slot_a = &""
	slot_b = &"rifle"
	slot_c = &"launcher"
	active_slot = 1
	_guns.clear()
	_pending = 0
	_guns[&"rifle"] = {"rounds": "a".repeat(mag_size), "reserve": Config.START_RESERVE}
	_guns[&"launcher"] = _blank(&"launcher")
	_mirror()
	_transition(State.READY)


## Этап 26, поставка 2: обобщённый подбор-замена с земли ещё не заведён. Пока "отдать второй
## ствол" на алтаре означает заменить тот слот, в который новый ствол и так встанет по классу.
func has_second() -> bool:
	var count := 0
	if slot_a != &"":
		count += 1
	if slot_b != &"":
		count += 1
	if slot_c != &"":
		count += 1
	return count > 1


func swap_second(id: StringName) -> bool:
	if id == &"" or not has_second():
		return false
	equip_slot(id)
	return true


func add_gun_ammo(id: StringName, amount: int) -> void:
	if id == &"rifle" or id == &"":
		add_reserve(amount)
		return
	if id == &"shotgun":
		add_shells(amount)
		return
	_set_stock(id, _stock(id) + amount)


func guns_blob() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for id: Variant in _guns.keys():
		var key := StringName(String(id))
		var state: Dictionary = _guns[key]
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
	return "%d / %d" % [_rounds(id).length(), _stock(id)]


func hud_other() -> String:
	var labels := ["1", "2", "3"]
	var parts: PackedStringArray = PackedStringArray()
	for index: int in [0, 1, 2]:
		if index == active_slot:
			continue
		var id := _slot_id(index)
		if id == &"":
			continue
		parts.append("%s — %s" % [labels[index], Relics.gun_name(id)])
	return "    ".join(parts)


func hud_hint() -> String:
	if wants_reload_hint():
		return "Нажми R"
	return "1/2/3 — слоты    F — сменить    Пробел — кувырок    Q в бою — гаджет"


## Страховка на миграции: ничего из удалённых механик (веер, старая снайперка) не осталось
## в слоте, и активный слот указывает на реально занятый слот.
func _drop_special_slots() -> void:
	if slot_a == &"fan" or slot_a == &"sniper" or slot_a == &"launcher" or _class_index(slot_a) != 0:
		if slot_a != &"":
			slot_a = &""
	if slot_b == &"fan":
		slot_b = &""
	if slot_b == &"sniper":
		slot_b = &"rifle"
	if slot_c == &"fan" or slot_c == &"sniper" or (slot_c != &"" and slot_c != &"launcher"):
		slot_c = &""
	if slot_a == &"" and slot_b == &"" and slot_c == &"":
		slot_b = &"rifle"
	if active_slot < 0 or active_slot > 2 or _slot_id(active_slot) == &"":
		active_slot = 1 if slot_b != &"" else (0 if slot_a != &"" else 2)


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


func _row(id: StringName) -> Dictionary:
	if not _guns.has(id):
		_guns[id] = _blank(id)
	return _guns[id]


func _blank(id: StringName) -> Dictionary:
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
	set_meta(&"scoring_gun", active_gun())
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
	var lob_dir := aim - from
	lob_dir.y = 0.0
	_punch(&"launcher", lob_dir)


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
		var row: Dictionary = _guns[id]
		row["reserve"] = mini(int(row.get("reserve", 0)), limit)
		_guns[id] = row
	_mirror()


func _priced(base: int) -> int:
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return base
	return int(flow.call(&"priced", base))
