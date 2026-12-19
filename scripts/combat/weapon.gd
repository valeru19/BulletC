## One state machine for every slotted gun, including the launcher (stage 26). The wheel
## picks FMJ, AP, or incendiary. R loads that pick; an empty special falls back to FMJ.
## Tap is the short reload, hold is the long one. The magazine is a string: left is the
## bottom, right is the next shot. Letters: r FMJ, a AP, f incendiary. The launcher has no AP.
## Three slots, any gun in any free one. A full belt asks which gun to replace.
## active_slot in [0,1,2]. A new run starts on the revolver.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие; docs/DESIGN_BIBLE.md › 4. Патроны
extends "res://scripts/combat/weapon_fire.gd"

## Встаёт в группу weapon и готовит пустые слоты нового забега.
func _ready() -> void:
	add_to_group(&"weapon")
	_drop_special_slots()
	mag_size = Config.MAG_SIZE
	reload_time = Config.RELOAD_TIME
	_guns[&"rifle"] = {"rounds": "a".repeat(mag_size), "reserve": Config.START_RESERVE}
	_guns[&"launcher"] = _blank(&"launcher")
	_mirror()

## Крутит выстрел и перезарядку, пока бой идёт и лавка закрыта.
func _physics_process(delta: float) -> void:
	if not _match_running() or _shop_open():
		return
	_draw_left = maxf(_draw_left - delta, 0.0)
	if _draw_left <= 0.0:
		if not Input.is_action_pressed(&"fire"):
			_spool = 0.0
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

## Кладёт дробовик в свободный слот. Если места нет, спрашивает замену.
func equip_shotgun() -> String:
	if carrying(&"shotgun"):
		has_shotgun = true
		_set_stock(&"shotgun", _stock(&"shotgun") + Config.SHOTGUN_START_TUBE)
		var board := get_tree().get_first_node_in_group(&"loadout")
		if board != null:
			board.call(&"note_weapon", &"shotgun")
		return "taken"
	var loaded := mini(Config.SHOTGUN_START_TUBE, Config.SHOTGUN_RESERVE)
	return try_take_gun(&"shotgun", "a".repeat(loaded), Config.SHOTGUN_RESERVE - loaded, 0, 0, 0)

## Переключает на следующий занятый слот.
func toggle_weapon() -> bool:
	for step: int in [1, 2]:
		if select_slot((active_slot + step) % 3):
			return true
	return false

## Возвращает патрон, уже снятый в незаконченную перезарядку.
func _refund_pending() -> void:
	if _pending <= 0:
		return
	var id := active_gun()
	if _frozen_pool == &"ap" or _frozen_pool == &"fire":
		_set_side(id, _frozen_pool, _side(id, _frozen_pool) + _pending)
	else:
		_set_stock(id, _stock(id) + _pending)
		if id == &"rifle":
			_announce_reserve(_pending, &"reload_hold")
	_pending = 0

## Бесплатное улучшение с тумбы. Платное уходит в лавку волн.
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

## Покупает улучшение за скрап, если оно ещё открыто.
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

## Строка цены и смысла улучшения для лавки.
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

## Это улучшение уже куплено до потолка.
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

## Бой идёт, спуск и перезарядка имеют смысл.
func _match_running() -> bool:
	return RunState.is_running(get_tree())

## Лавка между волнами открыта, стрелять нельзя.
func _shop_open() -> bool:
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves == null:
		return false
	return bool(waves.get("shopping"))

## Сколько слотов уже занято стволами.
func _filled_count() -> int:
	var count := 0
	if slot_a != &"":
		count += 1
	if slot_b != &"":
		count += 1
	if slot_c != &"":
		count += 1
	return count

## Первый свободный слот или минус, если пояс полон.
func _free_index() -> int:
	if slot_a == &"":
		return 0
	if slot_b == &"":
		return 1
	if slot_c == &"":
		return 2
	return -1

## В каком слоте лежит этот ствол.
func _index_of(id: StringName) -> int:
	if slot_a == id:
		return 0
	if slot_b == id:
		return 1
	if slot_c == id:
		return 2
	return -1

## Кладёт id ствола в слот.
func _set_slot(index: int, id: StringName) -> void:
	match index:
		0:
			slot_a = id
		1:
			slot_b = id
		2:
			slot_c = id

## Мутатор одного ствола не даёт взять второй.
func _blocked_extra(id: StringName) -> bool:
	if carrying(id):
		return false
	var rules := get_tree().get_first_node_in_group(&"flow")
	if rules == null or not bool(rules.call(&"has_mutator", &"one_gun")):
		return false
	return _filled_count() >= 1

## Делает слот активным и досылает его магазин в руки.
func _focus(index: int) -> void:
	if index < 0 or index == active_slot:
		_transition(State.READY)
		return
	_arming = false
	_arm_time = 0.0
	_refund_pending()
	active_slot = index
	_transition(State.READY)

## Записывает магазин и запас ствола. Пустой запас добирается из карточки.
func _write_gun(id: StringName, rounds: String, stock: int, ap_n: int, fire_n: int) -> void:
	var letters := rounds
	if letters.is_empty() or letters == ".":
		letters = partial_rounds(id)
	var reserve_n := stock if stock >= 0 else partial_stock(id)
	_guns[id] = {"rounds": letters, "reserve": reserve_n, "ap": ap_n, "fire": fire_n}
	if id == &"shotgun":
		has_shotgun = true
	_mirror()

## Складывает подобранные патроны в уже носимый ствол.
func _merge_gun(id: StringName, rounds: String, stock: int, ap_n: int, fire_n: int) -> void:
	var extra := stock if stock > 0 else 0
	if rounds != ".":
		extra += rounds.length()
	if extra > 0:
		_set_stock(id, _stock(id) + extra)
	if ap_n > 0:
		_set_side(id, &"ap", _side(id, &"ap") + ap_n)
	if fire_n > 0:
		_set_side(id, &"fire", _side(id, &"fire") + fire_n)
	if id == &"shotgun":
		has_shotgun = true

## Стирает ствол из пояса вместе с его патронами.
func _erase_gun(id: StringName) -> void:
	if id == &"":
		return
	_guns.erase(id)
	if id == &"shotgun":
		has_shotgun = false
	_mirror()

## Снимок ствола, чтобы уронить его на пол со всем запасом.
func _pack(id: StringName) -> Dictionary:
	return {
		"id": String(id),
		"rounds": _rounds(id),
		"reserve": _stock(id),
		"ap": _side(id, &"ap"),
		"fire": _side(id, &"fire"),
	}

## Роняет упакованный ствол рядом с игроком.
func _drop_pack(pack: Dictionary) -> void:
	if pack.is_empty():
		return
	var scene := get_tree().current_scene
	if scene == null or not scene.has_method(&"spawn_floor_gun"):
		return
	var body := get_parent() as Node3D
	var spot := Vector3(2.2, 0.4, 0.0)
	if body != null:
		spot = body.global_position + Vector3(2.2, 0.0, 0.6)
		spot.y = 0.4
	scene.call(
		&"spawn_floor_gun",
		StringName(String(pack["id"])),
		spot,
		String(pack["rounds"]),
		int(pack["reserve"]),
		int(pack.get("ap", 0)),
		int(pack.get("fire", 0))
	)

## Сколько скрапа даёт продажа этого класса ствола, без патронов.
func _gun_sell(id: StringName) -> int:
	match _class_index(id):
		0:
			return Config.GUN_SELL_LIGHT
		2:
			return Config.GUN_SELL_HEAVY
		_:
			return Config.GUN_SELL_MAIN

## Скрап за патроны этого ствола теми же пачками, что и обмен.
func _ammo_worth(id: StringName) -> int:
	var rounds := _rounds(id).length() + _stock(id)
	var special := _side(id, &"ap") + _side(id, &"fire")
	return int(rounds / Config.AMMO_PER_SCRAP) + int(special / Config.SPECIAL_PER_SCRAP)

## Помечает ствол увиденным для кодекса.
func _note(id: StringName) -> void:
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"note_weapon", id)

## Запоминает ствол, который ждут у ног, пока игрок не выберет слот.
func _remember_offer(id: StringName, rounds: String, stock: int, ap_n: int, fire_n: int, price: int) -> void:
	_offer_id = id
	_offer_rounds = rounds
	_offer_stock = stock
	_offer_ap = ap_n
	_offer_fire = fire_n
	_offer_price = price
	_offer_open = true
	_offer_took = false

## Спрашивает, какой из трёх стволов заменить.
func _show_prompt() -> void:
	_ensure_prompt()
	_prompt_title.text = "Пояс полон. Заменить ствол на %s или оставить его." % Relics.gun_name(_offer_id)
	for child in _prompt_box.get_children():
		_prompt_box.remove_child(child)
		child.free()
	for index: int in 3:
		var id := _slot_id(index)
		var button := Button.new()
		button.text = "Заменить %d: %s" % [index + 1, Relics.gun_name(id)]
		button.pressed.connect(accept_swap.bind(index))
		_prompt_box.add_child(button)
	var cancel := Button.new()
	cancel.text = "Отмена"
	cancel.pressed.connect(decline_gun)
	_prompt_box.add_child(cancel)
	_prompt.visible = true

## Прячет вопрос замены.
func _hide_prompt() -> void:
	if _prompt != null:
		_prompt.visible = false

## Собирает окно вопроса, если его ещё нет.
func _ensure_prompt() -> void:
	if _prompt != null:
		return
	_prompt = CanvasLayer.new()
	_prompt.layer = 30
	add_child(_prompt)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	_prompt.add_child(root)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -220.0
	panel.offset_right = 220.0
	panel.offset_top = -160.0
	panel.offset_bottom = 160.0
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	panel.add_child(column)
	_prompt_title = Label.new()
	_prompt_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_prompt_title)
	_prompt_box = VBoxContainer.new()
	_prompt_box.add_theme_constant_override(&"separation", 8)
	column.add_child(_prompt_box)
	_prompt.visible = false

## Просит лавку обновить кнопки после покупки.
func _ping_shop() -> void:
	var panel := get_tree().get_first_node_in_group(&"offers")
	if panel == null or not bool(panel.get("visible")):
		return
	var source: Node = panel.get("source")
	if source != null and source.has_method(&"refresh_rows"):
		source.call(&"refresh_rows")

## Берёт слот в руки. Незаконченная перезарядка сначала возвращает патрон.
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


## Свободный слот принимает любой ствол. Занятый класс больше не вытесняет соседа.
## Если пояса нет, ствол не берётся: замена только через try_take_gun.

func equip_slot(id: StringName) -> void:
	if id == &"" or id == &"fan":
		return
	if carrying(id):
		var held := active_gun()
		_focus(_index_of(id))
		if active_gun() != held:
			_begin_draw()
		return
	if _blocked_extra(id):
		return
	var index := _free_index()
	if index < 0:
		return
	var previous := active_gun()
	if id == &"shotgun":
		has_shotgun = true
		if not _guns.has(&"shotgun") or (_rounds(&"shotgun").is_empty() and _stock(&"shotgun") <= 0):
			var loaded := mini(Config.SHOTGUN_START_TUBE, Config.SHOTGUN_RESERVE)
			_guns[&"shotgun"] = {"rounds": "a".repeat(loaded), "reserve": Config.SHOTGUN_RESERVE - loaded, "ap": 0, "fire": 0}
			_mirror()
	elif not _guns.has(id):
		_row(id)
	_set_slot(index, id)
	_focus(index)
	if active_gun() != previous:
		_begin_draw()
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"note_weapon", id)

## Очищает слот и уводит руки на другой ствол, если этот был активен.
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

## Новый забег: револьвер в руках, остальные слоты пустые.
func reset_slots() -> void:
	slot_a = &"revolver"
	slot_b = &""
	slot_c = &""
	active_slot = 0
	_guns.clear()
	_pending = 0
	fire_single = false
	_spool = 0.0
	scrap = Config.SCRAP_START
	_guns[&"revolver"] = _blank(&"revolver")
	_mirror()
	_transition(State.READY)


## Режим с выбором стартового ствола кладёт его вместо револьвера, остальные слоты пустые.

func apply_start(id: StringName) -> void:
	if id == &"" or id == &"revolver" or id == &"fan":
		return
	slot_a = &""
	slot_b = &""
	slot_c = &""
	_guns.clear()
	_pending = 0
	var index := _class_index(id)
	match index:
		0:
			slot_a = id
		1:
			slot_b = id
		2:
			slot_c = id
	active_slot = index
	_guns[id] = _blank(id)
	scrap = Config.SCRAP_START
	_mirror()
	_transition(State.READY)

## Этот ствол уже лежит в одном из слотов.
func carrying(id: StringName) -> bool:
	return slot_a == id or slot_b == id or slot_c == id

## Ствол, которого ещё нет на поясе. Пусто, если все уже есть.
func missing_gun() -> StringName:
	var order: Array[StringName] = [&"smg", &"rifle", &"shotgun", &"dmr", &"sniper", &"machine_gun", &"launcher"]
	for id: StringName in order:
		if not carrying(id):
			return id
	return &""

## Половина магазина строкой букв для ствола с пола.
func partial_rounds(id: StringName) -> String:
	var count := maxi(1, int(_cap(id) / 2))
	return _letter(id, false).repeat(count)

## Половина запаса для ствола с пола.
func partial_stock(id: StringName) -> int:
	return maxi(1, int(_fresh_stock(id) / 2))


## Подбор с пола. Пустой слот принимает ствол любого класса и оставляет остальные.
## Полный пояс не забирает пушку: ответ {"full": true}, пока игрок не выберет замену.

func take_floor_gun(id: StringName, rounds: String, stock: int, ap_n: int = 0, fire_n: int = 0) -> Dictionary:
	var answer := try_take_gun(id, rounds, stock, ap_n, fire_n, 0)
	if answer == "wait":
		return {"full": true}
	return {}


## "taken" — ствол уже в поясе. "wait" — три слота заняты, на экране выбор замены.
## "declined" — игрок отказался и ещё не отошёл. "no" — ствол не берём.

func try_take_gun(id: StringName, rounds: String, stock: int, ap_n: int = 0, fire_n: int = 0, price: int = 0) -> String:
	if id == &"" or id == &"fan":
		return "no"
	if _offer_declined:
		return "declined"
	if carrying(id):
		if price > 0 and not spend_reserve(price):
			return "no"
		_merge_gun(id, rounds, stock, ap_n, fire_n)
		_offer_took = true
		return "taken"
	var index := -1 if _blocked_extra(id) else _free_index()
	if index < 0:
		_remember_offer(id, rounds, stock, ap_n, fire_n, price)
		_show_prompt()
		return "wait"
	if price > 0 and not spend_reserve(price):
		return "no"
	var previous := active_gun()
	_write_gun(id, rounds, stock, ap_n, fire_n)
	_set_slot(index, id)
	_focus(index)
	if active_gun() != previous:
		_begin_draw()
	_note(id)
	_offer_took = true
	return "taken"

## У ног лежит ствол, и игрок ещё не выбрал слот.
func offer_waiting() -> bool:
	return _offer_open

## Игрок отказался от ствола у ног.
func offer_declined() -> bool:
	return _offer_declined

## Игрок забрал ствол у ног.
func offer_took() -> bool:
	return _offer_took

## Закрывает предложение ствола без выдачи.
func close_offer() -> void:
	_offer_open = false
	_offer_declined = false
	_offer_took = false
	_hide_prompt()

## Отказ: ствол у ног пропадает.
func decline_gun() -> void:
	_offer_open = false
	_offer_declined = true
	_offer_took = false
	_hide_prompt()


## Замена выбранного слота. Старый ствол возвращается словарём и, если сцена умеет, падает рядом.

func accept_swap(index: int) -> Dictionary:
	if not _offer_open or index < 0 or index > 2:
		return {}
	var old := _slot_id(index)
	if old == &"":
		return {}
	if _offer_price > 0 and not spend_reserve(_offer_price):
		return {}
	var pack := _pack(old)
	_erase_gun(old)
	_set_slot(index, &"")
	var previous := active_gun()
	_write_gun(_offer_id, _offer_rounds, _offer_stock, _offer_ap, _offer_fire)
	_set_slot(index, _offer_id)
	_focus(index)
	if active_gun() != previous:
		_begin_draw()
	_note(_offer_id)
	_offer_open = false
	_offer_took = true
	_offer_declined = false
	_hide_prompt()
	_drop_pack(pack)
	_ping_shop()
	return pack

## Какой ствол лежит в слоте.
func slot_gun(index: int) -> StringName:
	return _slot_id(index)

## Можно ли продать пачку обычных патронов активного ствола.
func sell_quote_ammo() -> int:
	var id := _slot_id(active_slot)
	if id == &"" or _stock(id) < Config.AMMO_PER_SCRAP:
		return 0
	return 1

## Сколько в магазине и в запасе у слота. Пустой слот отдаёт минус.
func slot_rounds(index: int) -> Vector2i:
	var id := _slot_id(index)
	if id == &"":
		return Vector2i(-1, -1)
	return Vector2i(_rounds(id).length(), _stock(id))

## Можно ли продать пачку спецпатронов активного ствола.
func sell_quote_special() -> int:
	var id := _slot_id(active_slot)
	if id == &"":
		return 0
	if _side(id, &"ap") >= Config.SPECIAL_PER_SCRAP or _side(id, &"fire") >= Config.SPECIAL_PER_SCRAP:
		return 1
	return 0

## Сколько скрапа даст продажа слота. Последний ствол продать нельзя.
func quote_slot(index: int) -> int:
	var id := _slot_id(index)
	if id == &"" or _filled_count() <= 1:
		return 0
	return _gun_sell(id) + _ammo_worth(id)

## Продаёт слот и кладёт скрап. Последний ствол не отдаёт.
func sell_slot(index: int) -> int:
	var worth := quote_slot(index)
	if worth <= 0:
		return 0
	var id := _slot_id(index)
	_erase_gun(id)
	clear_slot(index)
	add_scrap(worth)
	return worth

## Меняет пачку обычных патронов активного ствола на скрап.
func sell_bundle() -> int:
	var id := _slot_id(active_slot)
	if id == &"" or _stock(id) < Config.AMMO_PER_SCRAP:
		return 0
	_set_stock(id, _stock(id) - Config.AMMO_PER_SCRAP)
	add_scrap(1)
	return 1

## Меняет пачку спецпатронов активного ствола на скрап.
func sell_special() -> int:
	var id := _slot_id(active_slot)
	if id == &"":
		return 0
	var pool := &"ap"
	if _side(id, &"ap") < Config.SPECIAL_PER_SCRAP:
		pool = &"fire"
	if _side(id, pool) < Config.SPECIAL_PER_SCRAP:
		return 0
	_set_side(id, pool, _side(id, pool) - Config.SPECIAL_PER_SCRAP)
	add_scrap(1)
	return 1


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

## Ставит ствол во второй слот на алтаре или берёт его, если он уже на поясе.
func swap_second(id: StringName) -> bool:
	if id == &"" or not has_second():
		return false
	if carrying(id):
		_focus(_index_of(id))
		return true
	if _free_index() >= 0 and not _blocked_extra(id):
		equip_slot(id)
		return carrying(id)
	var index := 0 if active_slot != 0 else 1
	if _slot_id(index) == &"":
		index = 2
	var old := _slot_id(index)
	if old == &"" or old == id:
		return false
	_erase_gun(old)
	_set_slot(index, &"")
	_write_gun(id, partial_rounds(id), partial_stock(id), 0, 0)
	_set_slot(index, id)
	_focus(index)
	_note(id)
	return true

## Кладёт обычные патроны в запас названного ствола.
func add_gun_ammo(id: StringName, amount: int) -> void:
	if id == &"rifle" or id == &"":
		add_reserve(amount)
		return
	if id == &"shotgun":
		add_shells(amount)
		return
	_set_stock(id, _stock(id) + amount)

## Строка сейва: каждый ствол, его запас и буквы магазина.
func guns_blob() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for id: Variant in _guns.keys():
		var key := StringName(String(id))
		var state: Dictionary = _guns[key]
		var extra := _pending if _state == State.RELOADING and key == active_gun() else 0
		var rounds := String(state.get("rounds", ""))
		var shown := "." if rounds.is_empty() else rounds
		parts.append("%s:%d:%s:%d:%d" % [String(key), int(state.get("reserve", 0)) + extra, shown, int(state.get("ap", 0)), int(state.get("fire", 0))])
	return "|".join(parts)

## Цвет ствола в руках для коробки и вспышки.
func gun_color() -> Color:
	var id := active_gun()
	if id == &"rifle":
		return Config.RIFLE_COLOR
	if id == &"shotgun":
		return Config.SHOTGUN_COLOR
	return Relics.gun(id).get("color", Config.RIFLE_COLOR)

## Размер сетки ствола в руках.
func gun_size() -> Vector3:
	var id := active_gun()
	if id == &"shotgun":
		return Vector3(0.16, 0.12, 0.62)
	if id == &"rifle":
		return Vector3(0.08, 0.08, 0.9)
	return Relics.gun(id).get("size", Vector3(0.08, 0.08, 0.9))

## Имя ствола на панели.
func hud_name() -> String:
	return Relics.gun_name(active_gun())

## Магазин и запас одной строкой.
func hud_ammo() -> String:
	var id := active_gun()
	return "%d / %d" % [_rounds(id).length(), _stock(id)]

## Имена стволов в других слотах.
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

## Подсказка под панелью: перезарядка, удар, граната, слоты, вид патрона.
func hud_hint() -> String:
	if wants_reload_hint():
		return "Нажми R"
	var line := "V — рукопашный удар впереди    G — граната    1/2/3 — слоты    F — сменить    X, клик или колесо — вид патрона, R — зарядить    Пробел — кувырок"
	if active_gun() == &"rifle":
		var mode := "одиночный" if fire_single else "очередь"
		line += "    B — %s" % mode
	return line
## Страховка на миграции: ничего из удалённых механик (веер, старая снайперка) не осталось
## в слоте, и активный слот указывает на реально занятый слот.

func cycle_wheel(step: int = 1) -> void:
	var order: Array[StringName] = [&"fmj", &"ap", &"fire"]
	var index := order.find(wheel)
	if index < 0:
		index = 0
	var shift := 1 if step >= 0 else -1
	wheel = order[posmod(index + shift, order.size())]
	wheel_hint = 2.0

## Ставит вид патрона напрямую: обычные, бронебойные или огонь.
func select_wheel(pool: StringName) -> void:
	if pool != &"fmj" and pool != &"ap" and pool != &"fire":
		return
	wheel = pool
	wheel_hint = 2.0

## Какой вид патрона выбран сейчас.
func wheel_name() -> StringName:
	return wheel

## Кладёт спецпатроны в запас конкретного ствола.
func add_special(id: StringName, pool: StringName, amount: int) -> void:
	if amount <= 0 or not _guns.has(id):
		return
	if pool != &"ap" and pool != &"fire":
		return
	if id == &"launcher" and pool == &"ap":
		return
	_set_side(id, pool, _side(id, pool) + amount)

## Сколько таких спецпатронов у ствола.
func special_stock(id: StringName, pool: StringName) -> int:
	return _side(id, pool)

## Сколько патронов этой буквы влезет в текущий магазин.
func preview_shell(letter: String) -> Vector2i:
	if active_gun() == &"shotgun":
		return _pellet_pack(letter)
	return Vector2i(1, _shot_damage(active_gun(), letter, Relics.slot(active_gun())))


## Слот держит только ствол своего класса. Чужой класс переезжает, если целевой слот пуст.
## Пулемёт из старого основного слота уходит в тяжёлый и не вытесняет уже лежащий гранатомёт.
