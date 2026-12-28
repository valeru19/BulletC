## Сущность: ствол в руках героя (узел Weapon). Четыре слота, без классов оружия.
## Наследует weapon_fire.gd (выстрел и перезарядка) — снаружи один узел, огонь у родителя.
## Колесо / X — тип патрона. Короткое R — треть обоймы, удержание — вся.
## Обойма — строка букв: слева дно, справа следующий выстрел (r обычный, a бронебой, f огонь).
## Обвесы: три слота на ствол, список в записи ствола; поле attachments — зеркало рук.
## Новая операция: револьвер в слоте 1. Подбор и покупка — тоже здесь, не в HUD.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие; docs/DESIGN_BIBLE.md › 4. Патроны; docs/WEAPONS.md › Обвесы
extends "res://scripts/combat/weapons/weapon_fire.gd"

const Text := preload("res://scripts/data/text_ru.gd")
const Attach := preload("res://scripts/combat/weapons/weapon_attachments.gd")

## Обвесы ствола в руках. Зеркало записи слота, не второй каталог.
var attachments: Array[StringName] = []
## Первый выстрел после перезарядки: синергия «Меткий».
var after_reload: bool = false


## Встаёт в группу weapon и готовит слоты: револьвер в слоте 1.
func _ready() -> void:
	add_to_group(&"weapon")
	mag_size = Config.MAG_SIZE
	reload_time = Config.RELOAD_TIME
	reset_slots()


## Крутит выстрел и перезарядку, пока бой идёт.
func _physics_process(delta: float) -> void:
	if _offer_open:
		_tick_offer_keys()
	if not _match_running():
		return
	var healing := false
	var host := get_parent()
	if host != null and host.has_method(&"healing"):
		healing = bool(host.call(&"healing"))
	if host != null and host.has_method(&"vaulting"):
		healing = healing or bool(host.call(&"vaulting"))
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
			if not healing:
				_reload_elapsed += delta
				var speaker := get_tree().get_first_node_in_group(&"sound")
				if speaker != null and speaker.has_method(&"reload_tick") and _frozen_step > 0.0:
					speaker.call(&"reload_tick", _reload_elapsed / _frozen_step)
				if _reload_elapsed >= _frozen_step:
					_feed_step()
		State.COOLDOWN:
			_cooldown -= delta
			if healing:
				pass
			elif _arming:
				_tick_arm(delta, false)
			else:
				_reload_was = Input.is_action_pressed(&"reload")
			if _state == State.COOLDOWN and _cooldown <= 0.0:
				_transition(State.READY)
		State.READY:
			_tick_arm(delta, not healing)
			if healing:
				pass
			elif _state == State.READY:
				var want := _trigger_down()
				if _queued_shot and _draw_left <= 0.0 and _ready_left <= 0.0:
					want = true
				if _burst_left > 0:
					want = true
				if want:
					var night := get_tree().get_first_node_in_group(&"night")
					if night != null and not bool(night.call(&"can_shoot")):
						if _fire_edge:
							_deny()
					else:
						_fire_active()


## Кладёт дробовик в свободный слот. Если места нет, спрашивает замену.
## Слоты и смена ствола
func equip_shotgun() -> String:
	if carrying(&"shotgun"):
		has_shotgun = true
		_set_stock(&"shotgun", _stock(&"shotgun") + Config.SHOTGUN_START_TUBE)
		return "taken"
	var loaded := mini(Config.SHOTGUN_START_TUBE, Config.SHOTGUN_RESERVE)
	return try_take_gun(&"shotgun", "r".repeat(loaded), Config.SHOTGUN_RESERVE, 0, 0, 0)


## Переключает на следующий занятый слот.
func toggle_weapon() -> bool:
	for step: int in 4:
		if select_slot((active_slot + step) % 4):
			return true
	return false


## Возвращает патрон, уже снятый в незаконченную перезарядку.
func _refund_pending() -> void:
	_reload_mod.refund_pending(self)


## Бой идёт, спуск и перезарядка имеют смысл.
func _match_running() -> bool:
	return RunState.is_running(get_tree())


## Сколько слотов уже занято стволами.
func _filled_count() -> int:
	var count := 0
	for index: int in 4:
		if _slot_id(index) != &"":
			count += 1
	return count


## Первый свободный слот или минус, если пояс полон.
func _free_index() -> int:
	for index: int in 4:
		if _slot_id(index) == &"":
			return index
	return -1


## В каком слоте лежит этот ствол.
func _index_of(id: StringName) -> int:
	for index: int in 4:
		if _slot_id(index) == id:
			return index
	return -1


## Кладёт id ствола в слот.
func _set_slot(index: int, id: StringName) -> void:
	_write_slot(index, id)


## Делает слот активным и досылает его обойма в руки.
func _focus(index: int) -> void:
	if index < 0 or index == active_slot:
		_transition(State.READY)
		return
	_arming = false
	_arm_time = 0.0
	_refund_pending()
	active_slot = index
	_sync_wheel()
	_transition(State.READY)


## Записывает обойма и запас ствола. Пустой запас добирается из карточки.
func _write_gun(
	id: StringName,
	rounds: String,
	stock: int,
	ap_n: int,
	fire_n: int,
	shrap_n: int = 0,
) -> void:
	var letters := rounds
	if letters.is_empty() or letters == ".":
		letters = partial_rounds(id)
	var reserve_n := stock if stock >= 0 else partial_stock(id)
	var chosen := String(_row(id).get("wheel", "fmj")) if _guns.has(id) else "fmj"
	var kept: Array = []
	if _guns.has(id):
		kept = (_guns[id] as Dictionary).get("attachments", [])
	_guns[id] = {
		"rounds": letters,
		"reserve": reserve_n,
		"ap": ap_n,
		"fire": fire_n,
		"shrap": shrap_n,
		"wheel": chosen,
		"attachments": kept,
	}
	if id == &"shotgun":
		has_shotgun = true
	_mirror()


## Складывает подобранные патроны в уже носимый ствол.
func _merge_gun(
	id: StringName,
	rounds: String,
	stock: int,
	ap_n: int,
	fire_n: int,
	shrap_n: int = 0,
) -> void:
	var extra := stock if stock > 0 else 0
	if rounds != ".":
		extra += rounds.length()
	if extra > 0:
		_set_stock(id, mini(Config.STOCK_FMJ_CAP, _stock(id) + extra))
	if ap_n > 0:
		_set_side(id, &"ap", mini(Config.special_cap(id, &"ap"), _side(id, &"ap") + ap_n))
	if fire_n > 0:
		_set_side(id, &"fire", mini(Config.special_cap(id, &"fire"), _side(id, &"fire") + fire_n))
	if shrap_n > 0:
		_set_side(id, &"shrap", mini(Config.special_cap(id, &"shrap"), _side(id, &"shrap") + shrap_n))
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
		"shrap": _side(id, &"shrap"),
		"wheel": String(_row(id).get("wheel", "fmj")),
		"attachments": Attach.list_of(self, id),
	}


## Роняет упакованный ствол рядом с игроком.
func _drop_pack(pack: Dictionary) -> void:
	if pack.is_empty():
		return
	var bag = null if SceneContext.current == null else SceneContext.current.loot
	if bag == null:
		return
	var body := get_parent() as Node3D
	var spot := Vector3(2.2, 0.4, 0.0)
	if body != null:
		spot = body.global_position + Vector3(2.2, 0.0, 0.6)
		spot.y = 0.4
	bag.spawn_floor_gun(
		StringName(String(pack["id"])),
		spot,
		String(pack["rounds"]),
		int(pack["reserve"]),
		int(pack.get("ap", 0)),
		int(pack.get("fire", 0)),
		int(pack.get("shrap", 0)),
		pack.get("attachments", []),
	)


## Запоминает ствол, который ждут у ног, пока игрок не выберет слот.
func _remember_offer(
	id: StringName,
	rounds: String,
	stock: int,
	ap_n: int,
	fire_n: int,
	price: int,
	shrap_n: int = 0,
	atts: Variant = [],
) -> void:
	_offer_id = id
	_offer_rounds = rounds
	_offer_stock = stock
	_offer_ap = ap_n
	_offer_fire = fire_n
	_offer_shrap = shrap_n
	_offer_atts = atts
	_offer_price = price
	_offer_open = true
	_offer_took = false


## Спрашивает, какой слот заменить.
func _show_prompt() -> void:
	_ensure_prompt()
	_prompt_title.text = "Заменить слот 1/2/3/4"
	for child in _prompt_box.get_children():
		_prompt_box.remove_child(child)
		child.free()
	for index: int in 4:
		var id := _slot_id(index)
		var button := Button.new()
		button.text = "Заменить слот %d: %s" % [
			index + 1,
			Relics.gun_name(id) if id != &"" else "пусто",
		]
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
	root.set_meta(&"hud_press", true)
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


## Просит пункт снабжения обновить кнопки после покупки.
func _ping_shop() -> void:
	var panel := get_tree().get_first_node_in_group(&"offers")
	if panel == null or not bool(panel.get("visible")):
		return
	var source: Node = panel.get("source")
	if source != null and source.has_method(&"refresh_rows"):
		source.call(&"refresh_rows")


## Клавиши 1–4 и Esc в диалоге замены.
func _tick_offer_keys() -> void:
	if Input.is_action_just_pressed(&"pause"):
		decline_gun()
		return
	for index: int in 4:
		var action := StringName("slot_%d" % (index + 1))
		if InputMap.has_action(action) and Input.is_action_just_pressed(action):
			accept_swap(index)
			return


## Берёт слот в руки. Незаконченная перезарядка сначала возвращает патрон.
## Выбор слота и подбор
func select_slot(index: int) -> bool:
	if index < 0 or index > 3:
		return false
	var id := _slot_id(index)
	if id == &"" or index == active_slot:
		return false
	var keep_cooldown: bool = _state == State.COOLDOWN
	var cooldown_left: float = _cooldown
	_arming = false
	_arm_time = 0.0
	_stop_burst()
	_refund_pending()
	active_slot = index
	_sync_wheel()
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
	id = Relics.live_id(id)
	if id == &"" or id == &"fan":
		return
	if carrying(id):
		var held := active_gun()
		_focus(_index_of(id))
		if active_gun() != held:
			_begin_draw()
		return
	var index := _free_index()
	if index < 0:
		return
	var previous := active_gun()
	if id == &"shotgun":
		has_shotgun = true
		var dry := _rounds(&"shotgun").is_empty() and _stock(&"shotgun") <= 0
		if not _guns.has(&"shotgun") or dry:
			_guns[&"shotgun"] = _blank(&"shotgun")
			_mirror()
	elif not _guns.has(id):
		_row(id)
	_set_slot(index, id)
	_focus(index)
	if active_gun() != previous:
		_begin_draw()


## Очищает слот и уводит руки на другой ствол, если этот был активен.
func clear_slot(index: int) -> void:
	_write_slot(index, &"")
	if active_slot == index:
		active_slot = 0
		for slot: int in 4:
			if _slot_id(slot) != &"":
				active_slot = slot
				break


## Новая операция: револьвер в руках, остальные слоты пустые.
func reset_slots() -> void:
	slot_a = &"revolver"
	slot_b = &""
	slot_c = &""
	slot_d = &""
	active_slot = 0
	_guns.clear()
	_pending = 0
	fire_mode = &"auto"
	fire_single = false
	_stop_burst()
	_spool = 0.0
	scrap = Config.SCRAP_START
	wheel = &"fmj"
	has_shotgun = false
	after_reload = false
	_guns[&"revolver"] = _blank(&"revolver")
	_mirror()
	_transition(State.READY)

## Второй ствол старта в слот 2. Слот 1 остаётся револьвером.


func apply_start(id: StringName) -> void:
	reset_slots()
	id = Relics.live_id(id)
	if id == &"" or id == &"revolver" or id == &"fan":
		return
	_guns[id] = _blank(id)
	slot_b = id
	active_slot = 1
	if id == &"shotgun":
		has_shotgun = true
	_mirror()
	_transition(State.READY)


## Этот ствол уже лежит в одном из слотов.
func carrying(id: StringName) -> bool:
	return _index_of(Relics.live_id(id)) >= 0


## Ствол, которого ещё нет на поясе. Пусто, если все уже есть.
func missing_gun() -> StringName:
	var order: Array[StringName] = [
		&"shotgun",
		&"rifle",
		&"smg",
		&"dmr",
		&"machine_gun",
		&"sniper_rifle",
		&"launcher",
	]
	for id: StringName in order:
		if not carrying(id):
			return id
	return &""


## Половина обоймы строкой букв для ствола с пола.
func partial_rounds(id: StringName) -> String:
	var count := maxi(1, int(_cap(id) / 2))
	return "r".repeat(count)


## Половина запаса для ствола с пола.
func partial_stock(id: StringName) -> int:
	return maxi(1, int(_fresh_stock(id) / 2))


## Полная обойма обычными патронами.
func full_rounds(id: StringName) -> String:
	return "r".repeat(maxi(1, _cap(id)))


## Полный запас ствола.
func full_stock(id: StringName) -> int:
	return maxi(1, _fresh_stock(id))

## Подбор с пола. Пустой слот принимает ствол любого класса и оставляет остальные.
## Полный пояс не забирает пушку: ответ {"full": true}, пока игрок не выберет замену.


func take_floor_gun(
	id: StringName,
	rounds: String,
	stock: int,
	ap_n: int = 0,
	fire_n: int = 0,
	shrap_n: int = 0,
	atts: Variant = [],
) -> Dictionary:
	var answer := try_take_gun(id, rounds, stock, ap_n, fire_n, 0, shrap_n, atts)
	if answer == "wait":
		return { "full": true }
	return { }

## "taken" — ствол уже в поясе. "wait" — четыре слота заняты, на экране выбор замены.
## "declined" — игрок отказался и ещё не отошёл. "no" — ствол не берём.


func try_take_gun(
	id: StringName,
	rounds: String,
	stock: int,
	ap_n: int = 0,
	fire_n: int = 0,
	price: int = 0,
	shrap_n: int = 0,
	atts: Variant = [],
) -> String:
	id = Relics.live_id(id)
	if id == &"" or id == &"fan":
		return "no"
	if _offer_declined:
		return "declined"
	if carrying(id):
		if price > 0 and not spend_reserve(price):
			return "no"
		_merge_gun(id, rounds, stock, ap_n, fire_n, shrap_n)
		_offer_took = true
		return "taken"
	var index := _free_index()
	if index < 0:
		_remember_offer(id, rounds, stock, ap_n, fire_n, price, shrap_n, atts)
		_show_prompt()
		return "wait"
	if price > 0 and not spend_reserve(price):
		return "no"
	var previous := active_gun()
	_write_gun(id, rounds, stock, ap_n, fire_n, shrap_n)
	_put_atts(id, atts)
	_set_slot(index, id)
	_focus(index)
	if active_gun() != previous:
		_begin_draw()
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
	if not _offer_open or index < 0 or index > 3:
		return { }
	var old := _slot_id(index)
	if old == &"":
		return { }
	if _offer_price > 0 and not spend_reserve(_offer_price):
		return { }
	var pack := _pack(old)
	_erase_gun(old)
	_set_slot(index, &"")
	var previous := active_gun()
	_write_gun(_offer_id, _offer_rounds, _offer_stock, _offer_ap, _offer_fire, _offer_shrap)
	_put_atts(_offer_id, _offer_atts)
	_set_slot(index, _offer_id)
	_focus(index)
	if active_gun() != previous:
		_begin_draw()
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


## Сколько в обойме и в запасе у слота. Пустой слот отдаёт минус.
func slot_rounds(index: int) -> Vector2i:
	var id := _slot_id(index)
	if id == &"":
		return Vector2i(-1, -1)
	return Vector2i(_rounds(id).length(), _stock(id))


## Кладёт обычные патроны в запас названного ствола.
func add_gun_ammo(id: StringName, amount: int, ignore_cap: bool = false) -> void:
	if id == &"rifle" or id == &"":
		add_reserve(amount, ignore_cap)
		return
	if id == &"shotgun":
		add_shells(amount, ignore_cap)
		return
	var next := _stock(id) + amount
	if not ignore_cap:
		next = mini(next, Config.STOCK_FMJ_CAP)
	_set_stock(id, next)


## Строка сейва: каждый ствол, его запас и буквы обоймы.
func guns_blob() -> String:
	return _save_mod.guns_blob(self)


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


## Имя ствола на панели. Пустые обвесы меток не дают.
func hud_name() -> String:
	return Text.gun_hud(active_gun()) + Attach.hud_marks(attachments)


## Ставит обвес на ствол в руках. Снять нельзя, дубль нельзя.
func install_attachment(att: StringName) -> bool:
	var ok := Attach.install(self, att)
	if ok:
		_mirror()
	return ok


## Можно ли купить или взять этот обвес на ствол в руках.
func can_install_attachment(att: StringName) -> bool:
	return Attach.can_install(self, att)


## Обвесы названного ствола.
func gun_attachments(id: StringName) -> Array[StringName]:
	return Attach.list_of(self, id)


## Множитель слуха выстрела ствола в руках.
func hear_scale() -> float:
	return Attach.hear_mult(self, active_gun())


## Кладёт список обвесов в запись ствола.
func _put_atts(id: StringName, raw: Variant) -> void:
	var packed: Array[StringName] = []
	if raw is Array:
		for item: Variant in raw:
			var key := StringName(String(item))
			if not packed.has(key):
				packed.append(key)
	elif raw is String:
		packed = Attach.parse_field(String(raw))
	Attach.store(self, id, packed)


## Магазин и запас одной строкой.
func hud_ammo() -> String:
	var id := active_gun()
	return "%d / %d" % [_rounds(id).length(), _stock(id)]


## Имена стволов в других слотах.
func hud_other() -> String:
	var labels := ["1", "2", "3", "4"]
	var parts: PackedStringArray = PackedStringArray()
	for index: int in 4:
		if index == active_slot:
			continue
		var id := _slot_id(index)
		if id == &"":
			continue
		parts.append("%s — %s" % [labels[index], Relics.gun_name(id)])
	return "    ".join(parts)


## Подсказка под панелью: перезарядка, удар, граната, слоты, вид патрона.
func hud_hint() -> String:
	var line := "%s    %s    %s    %s" % [
		Text.action_line(&"melee", "Рукопашный удар"),
		Text.action_line(&"throw", "Ручная граната"),
		Text.action_line(&"dodge", "Уклонение"),
		Text.action_line(&"reload", "Перезарядить"),
	]
	if active_gun() == &"rifle":
		line += "    %s — %s" % [Text.key_name(&"fire_mode"), Text.rifle_mode_name(fire_mode)]
	return line
## Страховка на миграции: ничего из удалённых механик (веер, старая снайперка) не осталось
## в слоте, и активный слот указывает на реально занятый слот.


## Колесо патронов
func cycle_wheel(step: int = 1) -> void:
	var order: Array[StringName] = [&"fmj", &"ap", &"fire"]
	if active_gun() == &"launcher":
		order = [&"fmj", &"shrap"]
	var index := order.find(wheel)
	if index < 0:
		index = 0
	var shift := 1 if step >= 0 else -1
	wheel = order[posmod(index + shift, order.size())]
	wheel_hint = 2.0
	var row := _row(active_gun())
	row["wheel"] = String(wheel)


## Ставит вид патрона напрямую: обычные, бронебойные или огонь.
func select_wheel(pool: StringName) -> void:
	if pool != &"fmj" and pool != &"ap" and pool != &"fire" and pool != &"shrap":
		return
	wheel = pool
	wheel_hint = 2.0
	var row := _row(active_gun())
	row["wheel"] = String(wheel)


## Какой вид патрона выбран сейчас.
func wheel_name() -> StringName:
	return wheel


## Кладёт спецпатроны в запас конкретного ствола.
## ignore_cap — ящик зачистки, потолок не режет.
func add_special(id: StringName, pool: StringName, amount: int, ignore_cap: bool = false) -> void:
	if amount <= 0 or not _guns.has(id):
		return
	if pool != &"ap" and pool != &"fire" and pool != &"shrap":
		return
	if id == &"launcher" and pool == &"ap":
		return
	if id != &"launcher" and pool == &"shrap":
		return
	var next := _side(id, pool) + amount
	if not ignore_cap:
		next = mini(next, Config.special_cap(id, pool))
	_set_side(id, pool, next)


## Сколько таких спецпатронов у ствола.
func special_stock(id: StringName, pool: StringName) -> int:
	return _side(id, pool)


## Сколько патронов этой буквы влезет в текущий обойма.
func preview_shell(letter: String) -> Vector2i:
	if active_gun() == &"shotgun":
		return _pellet_pack(letter)
	return Vector2i(1, _shot_damage(active_gun(), letter, Relics.slot(active_gun())))
