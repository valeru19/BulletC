## Выстрел, перезарядка и буквы обоймы. Слоты — в weapon.gd.
## Числа стволов берёт из relics.gd / config.gd. Гранататомёт без бронебойных.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие; docs/DESIGN_BIBLE.md › 4. Патроны
extends Node

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const Relics := preload("res://scripts/data/relics.gd")
const GrenadeScript := preload("res://scripts/world/grenade.gd")

## Автомат ствола: готов, перезарядка, пауза между выстрелами.
enum State { READY, RELOADING, COOLDOWN }

## Патронов в обойме активного ствола. Зеркало для сейва.
var mag: int = 0
## Запас активного ствола. Зеркало для сейва.
var reserve: int = 0
## Средства. Тратятся в пункте снабжения и у снабженца.
var scrap: int = 0
var mag_size: int = 0
var reload_time: float = 0.0
## Задел на будущую прокачку. Сейчас пустой словарь, только пишется и читается.
var upgrades: Dictionary = {}

var _state: State = State.READY
var _reload_elapsed: float = 0.0
var _cooldown: float = 0.0
var _pending: int = 0
var _pool: Node = null
var has_shotgun: bool = false
var shotgun_reserve: int = 0
var tube: int = 0
var spread: float = 0.0
var pierce_bonus: int = 0
var ricochet_bonus: int = 0
## Слот 1.
var slot_a: StringName = &""
## Слот 2.
var slot_b: StringName = &""
## Слот 3.
var slot_c: StringName = &""
## Слот 4.
var slot_d: StringName = &""
## Какой слот в руках: 0..3.
var active_slot: int = 0
var _offer_id: StringName = &""
var _offer_rounds: String = ""
var _offer_stock: int = 0
var _offer_ap: int = 0
var _offer_fire: int = 0
var _offer_shrap: int = 0
var _offer_price: int = 0
var _offer_open: bool = false
var _offer_declined: bool = false
var _offer_took: bool = false
var _prompt: CanvasLayer
var _prompt_box: VBoxContainer
var _prompt_title: Label
var _guns: Dictionary = {}
var _arming: bool = false
var _arm_time: float = 0.0
## Насколько опасна текущая перезарядка для тактики врагов.
var reload_danger: float = 0.0
var _move_mult: float = 1.0
var _frozen_letter: String = "r"
var _frozen_pool: StringName = &"fmj"
## Выбранный вид патрона: обычные, бронебойные или огонь.
var wheel: StringName = &"fmj"
var wheel_hint: float = 0.0
## Режим штурмовой: auto, burst, single. fire_single — совместимость HUD/проверок.
var fire_mode: StringName = &"auto"
var fire_single: bool = false
var _burst_left: int = 0
var _burst_reset: bool = false
var _spool: float = 0.0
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

## Идёт перезарядка, не пауза между выстрелами.
func is_reloading() -> bool:
	return _state == State.RELOADING

## Насколько долго уже держат R. От этого зависит короткая или полная зарядка.
func hold_ratio() -> float:
	if not _arming or Config.RELOAD_HOLD_THRESHOLD <= 0.0:
		return 0.0
	return clampf(_arm_time / Config.RELOAD_HOLD_THRESHOLD, 0.0, 1.0)

## Спуск отвергнут: пусто, перезарядка или курсор на интерфейсе.
func reject_active() -> bool:
	return _reject > 0.0

## Ствол ещё достают после смены.
func drawing() -> bool:
	return _draw_left > 0.0

## Насколько разброс раздут относительно своего потолка.
func spread_ratio() -> float:
	var cap := _spread_cap()
	if cap <= 0.001:
		return 0.0
	return clampf(spread / cap, 0.0, 1.0)

## Как быстро корпус доворачивается за прицелом у этого ствола.
func turn_rate() -> float:
	return float(Relics.feel(active_gun()).get("turn", 14.0))

## Множитель шага от веса ствола.
func walk_scale() -> float:
	return float(Relics.feel(active_gun()).get("walk", 1.0))

## Насколько отдачу ещё не выбрали в сторону.
func recoil_yaw() -> float:
	return _recoil_yaw

## Множитель шага на перезарядке.
func move_scale() -> float:
	if _state != State.RELOADING:
		return 1.0
	var scaled: float = minf(_move_mult, 1.0)
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		scaled *= float(board.call(&"reload_move_mult"))
	return scaled

## Буква патрона, который вылетит следующим.
func chamber() -> String:
	return _rounds(active_gun())

## Строка обоймы для клеток на панели.
func mag_markup() -> String:
	var id := active_gun()
	var text := _rounds(id)
	var gap := maxi(0, _cap(id) - text.length())
	return text + ".".repeat(gap)

## Доля уже прошедшей перезарядки.
func reload_ratio() -> float:
	if _state != State.RELOADING or _frozen_step <= 0.0:
		return 0.0
	return clampf(_reload_elapsed / _frozen_step, 0.0, 1.0)

## Магазин не полон и запас есть: панель может просить R.
func wants_reload_hint() -> bool:
	var id := active_gun()
	return _state == State.READY and not _arming and _rounds(id).length() < _cap(id) and _stock(id) > 0

## Бросает начатую перезарядку и возвращает снятый патрон.
func abort_arm() -> void:
	_arming = false
	_arm_time = 0.0
	_stop_burst()
	_reload_was = Input.is_action_pressed(&"reload")
	_fire_was = Input.is_action_pressed(&"fire")


## Останавливает очередь штурмовой. Невыпущенные патроны не списываются.
func _stop_burst() -> void:
	_burst_left = 0
	_burst_reset = false

## Куда сдавать выпущенные пули.
func set_pool(pool: Node) -> void:
	_pool = pool

## Тратит Средства. Не хватает — покупка не проходит.
func spend_reserve(amount: int) -> bool:
	if scrap < amount:
		return false
	scrap -= amount
	_announce_reserve(-amount, &"shop")
	_popup(-amount)
	return true

## Кладёт Средства и показывает прибавку.
func add_scrap(amount: int) -> void:
	if amount == 0:
		return
	scrap = maxi(0, scrap + amount)
	if amount > 0:
		_popup(amount)

## Кладёт обычные патроны в запас штурмовой.
func add_reserve(amount: int) -> void:
	_set_stock(&"rifle", _stock(&"rifle") + amount)
	_announce_reserve(amount, &"kill")
	_popup(amount)

## Кладёт патроны в запас дробовика.
func add_shells(amount: int) -> void:
	_set_stock(&"shotgun", _stock(&"shotgun") + amount)
	_popup(amount)


## Сейв: slot_a..slot_d. Три слота читаются как четыре, четвёртый пустой.
## fan вычёркивается. Слоты без классов: ствол остаётся в своей ячейке.

func apply_run(data: Dictionary) -> void:
	reload_time = Config.RELOAD_TIME
	mag_size = Config.MAG_SIZE
	upgrades = {}
	if data.has("upgrades") and data["upgrades"] is Dictionary:
		upgrades = (data["upgrades"] as Dictionary).duplicate(true)
	mag = int(data.get("mag", mag_size))
	reserve = int(data.get("reserve", 0))
	pierce_bonus = 0
	ricochet_bonus = 0
	if data.has("scrap"):
		scrap = int(data.get("scrap", 0))
	else:
		scrap = Config.SCRAP_START
	has_shotgun = bool(data.get("has_shotgun", false))
	tube = int(data.get("tube", 0))
	shotgun_reserve = int(data.get("shotgun_reserve", 0))
	_guns.clear()
	var guns_text := _migrate_blob(String(data.get("guns", "")))
	slot_a = &""
	slot_b = &""
	slot_c = &""
	slot_d = &""
	if data.has("slot_a"):
		slot_a = _migrate_id(StringName(String(data.get("slot_a", ""))))
		slot_b = _migrate_id(StringName(String(data.get("slot_b", ""))))
		slot_c = _migrate_id(StringName(String(data.get("slot_c", ""))))
		slot_d = _migrate_id(StringName(String(data.get("slot_d", ""))))
		active_slot = int(data.get("active_slot", 0))
		_read_blob(guns_text)
	elif has_shotgun:
		slot_a = &"revolver"
		slot_b = &"shotgun"
		active_slot = 1
	if has_shotgun and not _guns.has(&"shotgun"):
		_guns[&"shotgun"] = {"rounds": "a".repeat(maxi(0, tube)), "reserve": shotgun_reserve, "ap": 0, "fire": 0, "shrap": 0}
	_drop_special_slots()
	_mirror()
	_sync_wheel()
	_read_fire_mode(data)
	_stop_burst()
	_transition(State.READY)
	_draw_left = 0.0
	_ready_left = 0.0
	_need_ready = false
	_queued_shot = false

## Старый сейв: веер вычёркивается. `sniper:` — снайперская игрока, не штурмовая.
func _migrate_blob(text: String) -> String:
	var kept: PackedStringArray = []
	for piece: String in text.split("|", false):
		if piece.begins_with("fan:"):
			continue
		if piece.begins_with("sniper:") and not piece.begins_with("sniper_rifle:"):
			piece = "sniper_rifle:" + piece.substr("sniper:".length())
		kept.append(piece)
	return "|".join(kept)

## Старый id ствола: веер вычёркивается. `sniper` читается как снайперская игрока.
func _migrate_id(id: StringName) -> StringName:
	if id == &"fan":
		return &""
	return Relics.live_id(id)


## Режим штурмовой из сейва. Старая запись без поля — автоматический.
func _read_fire_mode(data: Dictionary) -> void:
	var packed := StringName(String(data.get("fire_mode", "auto")))
	if packed != &"single" and packed != &"burst":
		packed = &"auto"
	fire_mode = packed
	fire_single = fire_mode == &"single"


## Класс ствола больше не назначает слот. Оставлено для старых вызовов.
func _class_index(_id: StringName) -> int:
	return 0

## Меняет состояние автомата: готов, перезарядка, пауза.
func _transition(next: State) -> void:
	var previous := _state
	_state = next
	match _state:
		State.READY:
			_reload_elapsed = 0.0
			_cooldown = 0.0
			_pending = 0
			reload_danger = 0.0
			_move_mult = 1.0
			if _burst_reset:
				spread = 0.0
				_burst_reset = false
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

## Следит за удержанием R и решает, короткая это зарядка или полная.
func _tick_arm(delta: float, allow_press: bool = true) -> void:
	var down := Input.is_action_pressed(&"reload")
	var pressed := down and not _reload_was
	var released := not down and _reload_was
	_reload_was = down
	if allow_press and not _arming and pressed:
		if _take_count(active_gun(), false) <= 0:
			_deny()
		var id := active_gun()
		if _take_count(id, false) <= 0 and _take_count(id, true) <= 0:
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

## Начинает перезарядку выбранным видом. Пустой спецзапас берёт обычные.
func _commit(held_long: bool) -> void:
	var id := active_gun()
	var long_mode := held_long or _cap(id) <= 1
	var pool := _feed_pool(id, long_mode)
	var count := _take_count(id, long_mode)
	_arming = false
	_arm_time = 0.0
	if count <= 0:
		_deny()
		return
	_stop_burst()
	if pool == &"fmj":
		_set_stock(id, _stock(id) - count)
		if id == &"rifle":
			_announce_reserve(-count, &"reload_hold")
	else:
		_set_side(id, pool, _side(id, pool) - count)
	_pending = count
	_frozen_pool = pool
	_frozen_letter = _mark(pool)
	_frozen_step = _step_time(id, long_mode)
	reload_danger = Config.RELOAD_LONG_DANGER if long_mode else Config.RELOAD_FAST_DANGER
	_move_mult = Config.RELOAD_LONG_MOVE_MULT if long_mode else Config.RELOAD_FAST_MOVE_MULT
	_transition(State.RELOADING)
	reload_danger = Config.RELOAD_LONG_DANGER if long_mode else Config.RELOAD_FAST_DANGER

## Кладёт в обойма одну порцию патронов текущего шага перезарядки.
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

## Курсор над панелью, спуск не стреляет.
func _pointer_on_hud() -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	var node: Node = hovered
	while node != null:
		if node.has_meta(&"hud_press"):
			return true
		node = node.get_parent()
	return false

## Спуск зажат и это не клик по интерфейсу.
func _trigger_down() -> bool:
	var down := Input.is_action_pressed(&"fire")
	if down and _pointer_on_hud():
		_fire_was = true
		return false
	var pressed := down and not _fire_was
	_fire_was = down
	_fire_edge = pressed
	if active_gun() == &"rifle":
		if fire_mode == &"single" or fire_single:
			return pressed
		return down
	var prof := Relics.slot(active_gun())
	if bool(prof.get("hold", false)):
		return down
	return pressed

## Выстрел из ствола в руках: одна пуля, очередь или дробь.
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
	var letter := text.substr(text.length() - 1, 1)
	set_meta(&"round_letter", letter)
	set_meta(&"lob_fire", letter == "f")
	set_meta(&"lob_shrap", letter == "s")
	var ap := letter == "a"
	var fired := false
	if id == &"shotgun":
		fired = _fire_pellets(letter)
	elif id == &"launcher":
		fired = _fire_grenade()
	else:
		var yaw := 0.0
		if id == &"smg" or id == &"machine_gun":
			yaw = randf_range(-Config.SMG_YAW, Config.SMG_YAW)
		yaw += randf_range(-spread, spread)
		var prof := Relics.slot(id)
		var damage := _shot_damage(id, letter, prof)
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
	if id == &"rifle" and fire_mode == &"burst":
		if _burst_left <= 0:
			_burst_left = mini(Config.RIFLE_BURST_COUNT, text.length())
		_burst_left -= 1
		if _burst_left > 0:
			_arm_cooldown(float(Relics.slot(id).get("burst_interval", Config.RIFLE_BURST_INTERVAL)))
		else:
			_burst_reset = true
			_arm_cooldown(float(Relics.slot(id).get("burst_tail", Config.RIFLE_BURST_TAIL)))
		return
	var gap := shot_gap()
	if id == &"machine_gun":
		_spool += gap
	_arm_cooldown(gap)

## Берёт пулю из пула и пускает её с этим уроном и смещением.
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

## Пауза до следующего выстрела этого ствола.
func shot_gap() -> float:
	var id := active_gun()
	var prof := Relics.slot(id)
	if id == &"rifle":
		if fire_mode == &"single" or fire_single:
			return float(prof.get("single", Config.RIFLE_SINGLE_INTERVAL))
		if fire_mode == &"burst":
			if _burst_left > 0:
				return float(prof.get("burst_interval", Config.RIFLE_BURST_INTERVAL))
			return float(prof.get("burst_tail", Config.RIFLE_BURST_TAIL))
		return float(prof.get("interval", Config.FIRE_INTERVAL))
	if id == &"machine_gun":
		var warm := float(prof.get("spool", 0.4))
		if _spool < warm:
			return float(prof.get("spool_interval", 0.14))
		return float(prof.get("interval", 0.09))
	return float(prof.get("interval", Config.FIRE_INTERVAL))

## У штурмовой крутит три режима. Не сбрасывает паузу следующего выстрела.
func toggle_fire_mode() -> void:
	if active_gun() != &"rifle":
		return
	if fire_mode == &"auto":
		fire_mode = &"burst"
	elif fire_mode == &"burst":
		fire_mode = &"single"
	else:
		fire_mode = &"auto"
	fire_single = fire_mode == &"single"
	_burst_left = 0

## Веер дроби одним спуском.
func _fire_pellets(letter: String) -> bool:
	var pack := _pellet_pack(letter)
	var count := pack.x
	var pellet_damage := pack.y
	var fired := false
	for index: int in count:
		var along: float = 0.5 if count <= 1 else float(index) / float(count - 1)
		var yaw: float = lerpf(-Config.SHOTGUN_SPREAD, Config.SHOTGUN_SPREAD, along)
		if _spawn_bullet(letter == "a", pellet_damage, yaw, not fired, true):
			fired = true
	return fired

## Сводит разброс, пока не стреляют.
func _recover_spread(delta: float) -> void:
	var row := Relics.feel(active_gun())
	var body := get_parent() as CharacterBody3D
	var moving := body != null and Vector2(body.velocity.x, body.velocity.z).length() > 0.2
	if moving:
		spread = minf(_spread_cap(), spread + float(row.get("spread_move", 0.0)) * delta)
	else:
		spread = maxf(0.0, spread - float(row.get("spread_recover", Config.SPREAD_RECOVER)) * delta)

## Потолок разброса этого ствола.
func _spread_cap() -> float:
	var cap := float(Relics.feel(active_gun()).get("spread_max", Config.SPREAD_MAX))
	return maxf(cap, 0.001)

## Начинает доставание ствола после смены слота.
func _begin_draw() -> void:
	var row := Relics.feel(active_gun())
	_draw_left = float(row.get("draw", 0.0))
	_ready_left = 0.0
	_need_ready = float(row.get("ready", 0.0)) > 0.0
	_queued_shot = false
	_low_sent = false

## Один раз сообщает, что обойма почти пуст.
func _warn_low() -> void:
	if _low_sent:
		return
	_low_sent = true
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"low_mag")

## Сухой щелчок: стрелять нечем.
func _dry() -> void:
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"dry")

## Отказ спуска с короткой вспышкой.
func _deny() -> void:
	_reject = Config.REJECT_FLASH_TIME
	var sound := get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"dry")

## Отдача и тряска камеры под этот ствол.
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

## Толчок ствола назад в момент выстрела.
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

## Сообщает шине, что выстрел ушёл.
func _emit_shot(is_ap: bool, place: Vector3, direction: Vector3) -> void:
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"shot_fired", is_ap, place, direction)

## Сообщает интерфейсу, что запас патронов изменился.
func _announce_reserve(delta: int, reason: StringName) -> void:
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"reserve_changed", delta, reserve, reason)

## Просит панель показать прибавку патронов.
func _popup(amount: int) -> void:
	if amount == 0:
		return
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.call("popup_reserve", amount)

## Id ствола в слоте. Пустой слот — пустое имя.
func _slot_id(index: int) -> StringName:
	match index:
		0:
			return slot_a
		1:
			return slot_b
		2:
			return slot_c
		3:
			return slot_d
	return &""

## Id ствола, который сейчас в руках.
func active_gun() -> StringName:
	var id := _slot_id(active_slot)
	if id == &"":
		return &"revolver"
	return id

## Убирает веер. Пустой пояс получает револьвер в слоте 1.
func _drop_special_slots() -> void:
	for index: int in 4:
		if _slot_id(index) == &"fan":
			_write_slot(index, &"")
	if slot_a == &"" and slot_b == &"" and slot_c == &"" and slot_d == &"":
		slot_a = &"revolver"
		if not _guns.has(&"revolver"):
			_guns[&"revolver"] = _blank(&"revolver")
	if active_slot < 0 or active_slot > 3 or _slot_id(active_slot) == &"":
		active_slot = 0
		for index: int in 4:
			if _slot_id(index) != &"":
				active_slot = index
				break

## Пишет id в слот по номеру.
func _write_slot(index: int, id: StringName) -> void:
	match index:
		0:
			slot_a = id
		1:
			slot_b = id
		2:
			slot_c = id
		3:
			slot_d = id

## Сколько патронов влезает в обойма ствола в руках.
func active_cap() -> int:
	var id := active_gun()
	if id == &"":
		return maxi(1, mag_size)
	return maxi(1, _cap(id))

## Ёмкость обоймы штурмовой с купленными ступенями.
func mag_cap() -> int:
	var bonus := 0
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		bonus = int(board.call(&"mag_bonus"))
	return mag_size + bonus

## Длительность с учётом купленной скорости перезарядки.
func _paced(duration: float) -> float:
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board == null:
		return duration
	return duration * float(board.call(&"reload_mult"))

## Сообщает, что обойма пуст.
func _tell_empty() -> void:
	var board := get_tree().get_first_node_in_group(&"loadout")
	var shooter := get_parent() as Node3D
	if board != null and shooter != null:
		board.call(&"on_mag_empty", shooter.global_position)

## Запись ствола в словаре: буквы обоймы и запас.
func _row(id: StringName) -> Dictionary:
	if not _guns.has(id):
		_guns[id] = _blank(id)
	return _guns[id]

## Пустая запись нового ствола по его карточке.
func _blank(id: StringName) -> Dictionary:
	return {"rounds": "r".repeat(_fresh_count(id)), "reserve": _fresh_stock(id), "ap": 0, "fire": 0, "shrap": 0, "wheel": "fmj"}


## Берёт выбранный тип из записи активного ствола.
func _sync_wheel() -> void:
	var packed := StringName(String(_row(active_gun()).get("wheel", "fmj")))
	wheel = _wheel_id(packed)

## Сколько патронов новый ствол получает в обойма.
func _fresh_count(id: StringName) -> int:
	if id == &"rifle":
		return mag_cap()
	if id == &"shotgun":
		return Config.SHOTGUN_START_TUBE
	return int(Relics.gun(id).get("mag", 1))

## Сколько патронов новый ствол получает в запас.
func _fresh_stock(id: StringName) -> int:
	if id == &"rifle":
		return Config.START_RESERVE
	if id == &"shotgun":
		return Config.SHOTGUN_RESERVE - Config.SHOTGUN_START_TUBE
	return int(Relics.gun(id).get("reserve", 0))

## Буквы обоймы этого ствола. Левый край — дно, правый — следующий выстрел.
func _rounds(id: StringName) -> String:
	return String(_row(id).get("rounds", ""))

## Запас этого ствола вне обоймы.
func _stock(id: StringName) -> int:
	return int(_row(id).get("reserve", 0))

## Переписывает буквы обоймы.
func _set_rounds(id: StringName, text: String) -> void:
	var row := _row(id)
	row["rounds"] = text
	row["mag"] = text.length()
	_guns[id] = row
	_mirror()

## Переписывает запас и не даёт ему уйти ниже нуля.
func _set_stock(id: StringName, amount: int) -> void:
	var row := _row(id)
	row["reserve"] = amount
	_guns[id] = row
	_mirror()

## Копирует активный ствол в старые поля mag и reserve, их ещё читает сейв.
func _mirror() -> void:
	if _guns.has(&"rifle"):
		var rifle: Dictionary = _guns[&"rifle"]
		mag = String(rifle.get("rounds", "")).length()
		reserve = int(rifle.get("reserve", 0))
	else:
		mag = 0
		reserve = 0
	if _guns.has(&"shotgun"):
		var shells: Dictionary = _guns[&"shotgun"]
		tube = String(shells.get("rounds", "")).length()
		shotgun_reserve = int(shells.get("reserve", 0))
	else:
		tube = 0
		shotgun_reserve = 0

## Ёмкость обоймы конкретного ствола, не обязательно того, что в руках.
func _cap(id: StringName) -> int:
	if id == &"rifle":
		return mag_cap()
	if id == &"shotgun":
		return Config.SHOTGUN_TUBE
	if id == &"smg":
		return int(Relics.gun(&"smg").get("mag", 24)) + mag_cap() - mag_size
	return int(Relics.gun(id).get("mag", 1))

## Сколько патронов забрать из запаса: треть на коротком R, весь обойма на длинном.
func _take_count(id: StringName, long_mode: bool) -> int:
	var room := _cap(id) - _rounds(id).length()
	var pool := _feed_pool(id, long_mode)
	var stock := _stock(id) if pool == &"fmj" else _side(id, pool)
	if room <= 0 or stock <= 0:
		return 0
	if long_mode or _cap(id) <= 1:
		return mini(room, stock)
	var listed := int(Relics.slot(id).get("fast_count", 0))
	var ceiling := listed if listed > 0 else Config.fast_rounds(_cap(id))
	return mini(ceiling, mini(room, stock))

## Из какого запаса кормить обойма. Пустой спецзапас падает на обычные.
func _feed_pool(id: StringName, _long_mode: bool) -> StringName:
	if id == &"launcher":
		if wheel == &"shrap" and _side(id, &"shrap") > 0:
			return &"shrap"
		return &"fmj"
	if wheel == &"fire" and _side(id, &"fire") > 0:
		return &"fire"
	if wheel == &"ap" and _side(id, &"ap") > 0:
		return &"ap"
	return &"fmj"

## Буква вида патрона: r обычный, a бронебойный, f огонь, s шрапнель.
func _mark(pool: StringName) -> String:
	if pool == &"ap":
		return "a"
	if pool == &"fire":
		return "f"
	if pool == &"shrap":
		return "s"
	return "r"

## Какую букву класть в обойма на этом шаге перезарядки.
func _letter(id: StringName, long_mode: bool) -> String:
	return _mark(_feed_pool(id, long_mode))

## Сколько спецпатронов этого вида у ствола.
func _side(id: StringName, pool: StringName) -> int:
	var key := "ap"
	if pool == &"fire":
		key = "fire"
	elif pool == &"shrap":
		key = "shrap"
	return int(_row(id).get(key, 0))

## Пишет число спецпатронов этого вида.
func _set_side(id: StringName, pool: StringName, amount: int) -> void:
	var row := _row(id)
	var key := "ap"
	if pool == &"fire":
		key = "fire"
	elif pool == &"shrap":
		key = "shrap"
	row[key] = maxi(0, amount)
	_guns[id] = row

## Длительность одного шага перезарядки.
func _step_time(id: StringName, long_mode: bool) -> float:
	var prof := Relics.slot(id)
	var duration := float(prof.get("long", 1.0)) if long_mode or _cap(id) <= 1 else float(prof.get("fast", 1.0))
	return _paced(duration)

## Урон одной пули этого ствола и этой буквы.
func _shot_damage(id: StringName, letter: String, prof: Dictionary) -> int:
	if letter == "a":
		return int(prof.get("ap_damage", prof.get("damage", 1)))
	if letter == "f":
		return int(prof.get("fire_damage", prof.get("damage", 1)))
	if id == &"rifle":
		return int(prof.get("damage", Config.AP_DAMAGE))
	return int(prof.get("damage", 1))

## Сколько дробин и какой урон у одной для этой буквы.
func _pellet_pack(letter: String) -> Vector2i:
	if letter == "a":
		return Vector2i(Config.SHOTGUN_AP_PELLETS, Config.SHOTGUN_AP_DAMAGE)
	if letter == "f":
		return Vector2i(Config.SHOTGUN_PELLETS, Config.SHOTGUN_FIRE_DAMAGE)
	return Vector2i(Config.SHOTGUN_PELLETS, Config.SHOTGUN_RAW_DAMAGE)

## Читает строку сейва стволов в словарь.
func _read_blob(blob: String) -> void:
	for piece: String in blob.split("|", false):
		var bits := piece.split(":")
		if bits.size() < 3:
			continue
		var id := StringName(bits[0])
		var ap := 0
		var fire := 0
		if bits.size() >= 5 and _digits(bits[3]) and _digits(bits[4]):
			ap = int(bits[3])
			fire = int(bits[4])
		var shrap := 0
		if bits.size() >= 6 and _digits(bits[5]):
			shrap = int(bits[5])
		id = Relics.live_id(id)
		var chosen := &"fmj"
		if bits.size() >= 7:
			chosen = _wheel_id(StringName(bits[6]))
		if bits.size() == 3 and _digits(bits[2]) and _digits(bits[1]):
			_guns[id] = {"rounds": "a".repeat(maxi(0, int(bits[1]))), "reserve": int(bits[2]), "ap": 0, "fire": 0, "shrap": 0, "wheel": String(chosen)}
			continue
		var letters := _letters(bits[2])
		if letters.is_empty() and bits[2] != "." and _digits(bits[1]) and _digits(bits[2]):
			_guns[id] = {"rounds": "a".repeat(maxi(0, int(bits[1]))), "reserve": int(bits[2]), "ap": ap, "fire": fire, "shrap": shrap, "wheel": String(chosen)}
			continue
		_guns[id] = {"rounds": letters, "reserve": int(bits[1]) if _digits(bits[1]) else 0, "ap": ap, "fire": fire, "shrap": shrap, "wheel": String(chosen)}


## Идентификатор типа из сейва. Номер позиции колеса не хранится.
func _wheel_id(value: StringName) -> StringName:
	if value == &"ap" or value == &"fire" or value == &"shrap":
		return value
	return &"fmj"

## В куске сейва только цифры.
func _digits(text: String) -> bool:
	if text.is_empty():
		return false
	for index: int in text.length():
		var code := text.unicode_at(index)
		if code < 48 or code > 57:
			return false
	return true

## Оставляет в обойме только буквы r, a и f.
func _letters(text: String) -> String:
	if text == ".":
		return ""
	var out := ""
	for index: int in text.length():
		var ch := text.substr(index, 1)
		if ch == "a" or ch == "r" or ch == "f" or ch == "s":
			out += ch
	return out

## Ставит паузу между выстрелами.
func _arm_cooldown(interval: float) -> void:
	_state = State.COOLDOWN
	_cooldown = interval
	_reload_elapsed = 0.0
	_pending = 0

## Собирает одну пулю и отдаёт её в полёт.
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

## Выстрел гранатомёта: дуга до точки, не прямая пуля.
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
	var damage := int(prof.get("damage", 12))
	var radius := float(prof.get("radius", 4.8))
	var cover := int(prof.get("cover", 5))
	var shrap := bool(get_meta(&"lob_shrap", false))
	if shrap:
		damage = int(round(float(damage) * Config.SHRAPNEL_DAMAGE_MULT))
		radius *= Config.SHRAPNEL_RADIUS_MULT
		cover = int(round(float(cover) * Config.SHRAPNEL_COVER_MULT))
	if tuned:
		shell.call(&"launch", origin, aim, damage, radius, cover)
	else:
		shell.call(&"launch", origin, aim)
	shell.set(&"incendiary", bool(get_meta(&"lob_fire", false)))
	if not tuned:
		return
	var speaker := get_tree().get_first_node_in_group(&"sound")
	if speaker != null:
		speaker.call(&"shot", &"launcher")
	var lob_dir := aim - from
	lob_dir.y = 0.0
	_punch(&"launcher", lob_dir)

## Куда гранатомёт кладёт снаряд.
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

## Обрезает запас потолком, если он задан.
func clamp_reserve(limit: int) -> void:
	for id: StringName in _guns:
		var row: Dictionary = _guns[id]
		row["reserve"] = mini(int(row.get("reserve", 0)), limit)
		_guns[id] = row
	_mirror()
