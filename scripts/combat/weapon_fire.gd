## Выстрел, перезарядка и буквы обоймы. Слоты — в weapon.gd.
## Числа стволов берёт из relics.gd / config.gd. Гранататомёт без бронебойных.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие; docs/DESIGN_BIBLE.md › 4. Патроны
extends Node

const Config := preload("res://scripts/data/config.gd")
const RunState := preload("res://scripts/runtime/run_state.gd")
const Relics := preload("res://scripts/data/relics.gd")
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
const WeaponReload := preload("res://scripts/combat/weapon_reload.gd")
const WeaponBurst := preload("res://scripts/combat/weapon_burst.gd")
const WeaponSave := preload("res://scripts/combat/weapon_save.gd")
const WeaponShot := preload("res://scripts/combat/weapon_shot.gd")

## Автомат ствола: готов, перезарядка, пауза между выстрелами.
enum State {
	READY,
	RELOADING,
	COOLDOWN,
}

## Патронов в обойме активного ствола. Зеркало для сейва.
var mag: int = 0
## Запас активного ствола. Зеркало для сейва.
var reserve: int = 0
## Средства. Тратятся в пункте снабжения и у снабженца.
var scrap: int = 0
var mag_size: int = 0
var reload_time: float = 0.0
## Задел на будущую прокачку. Сейчас пустой словарь, только пишется и читается.
var upgrades: Dictionary = { }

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
var _guns: Dictionary = { }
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
var _reload_mod := WeaponReload.new()
var _burst_mod := WeaponBurst.new()
var _save_mod := WeaponSave.new()
var _shot_mod := WeaponShot.new()


## Идёт перезарядка, не пауза между выстрелами.
func is_reloading() -> bool:
	return _reload_mod.is_reloading(self)


## Насколько долго уже держат R. От этого зависит короткая или полная зарядка.
func hold_ratio() -> float:
	return _reload_mod.hold_ratio(self)


## Спуск отвергнут: пусто, перезарядка или курсор на интерфейсе.
func reject_active() -> bool:
	return _shot_mod.reject_active(self)


## Ствол ещё достают после смены.
func drawing() -> bool:
	return _shot_mod.drawing(self)


## Насколько разброс раздут относительно своего потолка.
func spread_ratio() -> float:
	return _shot_mod.spread_ratio(self)


## Как быстро корпус доворачивается за прицелом у этого ствола.
func turn_rate() -> float:
	return _shot_mod.turn_rate(self)


## Множитель шага от веса ствола.
func walk_scale() -> float:
	return _shot_mod.walk_scale(self)


## Насколько отдачу ещё не выбрали в сторону.
func recoil_yaw() -> float:
	return _shot_mod.recoil_yaw(self)


## Множитель шага на перезарядке.
func move_scale() -> float:
	return _reload_mod.move_scale(self)


## Буква патрона, который вылетит следующим.
func chamber() -> String:
	return _shot_mod.chamber(self)


## Строка обоймы для клеток на панели.
func mag_markup() -> String:
	return _shot_mod.mag_markup(self)


## Доля уже прошедшей перезарядки.
func reload_ratio() -> float:
	return _reload_mod.reload_ratio(self)


## Магазин не полон и запас есть: панель может просить R.
func wants_reload_hint() -> bool:
	return _reload_mod.wants_reload_hint(self)


## Бросает начатую перезарядку и возвращает снятый патрон.
func abort_arm() -> void:
	_reload_mod.abort_arm(self)


## Останавливает очередь штурмовой. Невыпущенные патроны не списываются.
func _stop_burst() -> void:
	_burst_mod.stop_burst(self)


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
	_save_mod.apply_run(self, data)


## Старый сейв: веер вычёркивается. `sniper:` — снайперская игрока, не штурмовая.
func _migrate_blob(text: String) -> String:
	return _save_mod.migrate_blob(text)


## Старый id ствола: веер вычёркивается. `sniper` читается как снайперская игрока.
func _migrate_id(id: StringName) -> StringName:
	return _save_mod.migrate_id(id)


## Режим штурмовой из сейва. Старая запись без поля — автоматический.
func _read_fire_mode(data: Dictionary) -> void:
	_save_mod.read_fire_mode(self, data)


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
			var keep_arm := (
				_arming and previous == State.COOLDOWN and Input.is_action_pressed(&"reload")
			)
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
	_reload_mod.tick_arm(self, delta, allow_press)


## Начинает перезарядку выбранным видом. Пустой спецзапас берёт обычные.
func _commit(held_long: bool) -> void:
	_reload_mod.commit(self, held_long)


## Кладёт в обойма одну порцию патронов текущего шага перезарядки.
func _feed_step() -> void:
	_reload_mod.feed_step(self)


## Курсор над панелью, спуск не стреляет.
func _pointer_on_hud() -> bool:
	return _shot_mod.pointer_on_hud(self)


## Спуск зажат и это не клик по интерфейсу.
func _trigger_down() -> bool:
	return _shot_mod.trigger_down(self)


## Выстрел из ствола в руках: одна пуля, очередь или дробь.
func _fire_active() -> void:
	_burst_mod.fire_active(self)


## Берёт пулю из пула и пускает её с этим уроном и смещением.
func _spawn_bullet(
	is_ap: bool,
	damage: int,
	yaw_bias: float = 0.0,
	announce: bool = true,
	pellet: bool = false,
) -> bool:
	return _shot_mod.spawn_bullet(self, is_ap, damage, yaw_bias, announce, pellet)

## Этап 26: гранатомёт стреляет через общий спуск/R, как любой другой ствол в слоте.


func _fire_grenade() -> bool:
	return _burst_mod.fire_grenade(self)


## Пауза до следующего выстрела этого ствола.
func shot_gap() -> float:
	return _burst_mod.shot_gap(self)


## У штурмовой крутит три режима. Не сбрасывает паузу следующего выстрела.
func toggle_fire_mode() -> void:
	_burst_mod.toggle_fire_mode(self)


## Веер дроби одним спуском.
func _fire_pellets(letter: String) -> bool:
	return _burst_mod.fire_pellets(self, letter)


## Сводит разброс, пока не стреляют.
func _recover_spread(delta: float) -> void:
	_shot_mod.recover_spread(self, delta)


## Потолок разброса этого ствола.
func _spread_cap() -> float:
	return _shot_mod.spread_cap(self)


## Начинает доставание ствола после смены слота.
func _begin_draw() -> void:
	_shot_mod.begin_draw(self)


## Один раз сообщает, что обойма почти пуст.
func _warn_low() -> void:
	_shot_mod.warn_low(self)


## Сухой щелчок: стрелять нечем.
func _dry() -> void:
	_shot_mod.dry(self)


## Отказ спуска с короткой вспышкой.
func _deny() -> void:
	_shot_mod.deny(self)


## Отдача и тряска камеры под этот ствол.
func _apply_feel(id: StringName) -> void:
	_shot_mod.apply_feel(self, id)


## Толчок ствола назад в момент выстрела.
func _punch(id: StringName, direction: Vector3) -> void:
	_shot_mod.punch(self, id, direction)


## Сообщает шине, что выстрел ушёл.
func _emit_shot(is_ap: bool, place: Vector3, direction: Vector3) -> void:
	_shot_mod.emit_shot(self, is_ap, place, direction)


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


## Ёмкость обоймы штурмовой.
func mag_cap() -> int:
	return mag_size


## Длительность шага перезарядки.
func _paced(duration: float) -> float:
	return duration


## Запись ствола в словаре: буквы обоймы и запас.
func _row(id: StringName) -> Dictionary:
	if not _guns.has(id):
		_guns[id] = _blank(id)
	return _guns[id]


## Пустая запись нового ствола по его карточке.
func _blank(id: StringName) -> Dictionary:
	return {
		"rounds": "r".repeat(_fresh_count(id)),
		"reserve": _fresh_stock(id),
		"ap": 0,
		"fire": 0,
		"shrap": 0,
		"wheel": "fmj",
	}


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
		return Config.SHOTGUN_RESERVE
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
	return _reload_mod.take_count(self, id, long_mode)


## Из какого запаса кормить обойма. Пустой спецзапас падает на обычные.
func _feed_pool(id: StringName, long_mode: bool) -> StringName:
	return _reload_mod.feed_pool(self, id, long_mode)


## Буква вида патрона: r обычный, a бронебойный, f огонь, s шрапнель.
func _mark(pool: StringName) -> String:
	return _reload_mod.mark(pool)


## Какую букву класть в обойма на этом шаге перезарядки.
func _letter(id: StringName, long_mode: bool) -> String:
	return _reload_mod.letter(self, id, long_mode)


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
	return _reload_mod.step_time(self, id, long_mode)


## Урон одной пули этого ствола и этой буквы.
func _shot_damage(id: StringName, letter: String, prof: Dictionary) -> int:
	return _shot_mod.shot_damage(id, letter, prof)


## Сколько дробин и какой урон у одной для этой буквы.
func _pellet_pack(letter: String) -> Vector2i:
	return _burst_mod.pellet_pack(letter)


## Читает строку сейва стволов в словарь.
func _read_blob(blob: String) -> void:
	_save_mod.read_blob(self, blob)


## Идентификатор типа из сейва. Номер позиции колеса не хранится.
func _wheel_id(value: StringName) -> StringName:
	return _save_mod.wheel_id(value)


## В куске сейва только цифры.
func _digits(text: String) -> bool:
	return _save_mod.digits(text)


## Оставляет в обойме только буквы r, a и f.
func _letters(text: String) -> String:
	return _save_mod.letters_only(text)


## Ставит паузу между выстрелами.
func _arm_cooldown(interval: float) -> void:
	_state = State.COOLDOWN
	_cooldown = interval
	_reload_elapsed = 0.0
	_pending = 0


## Собирает одну пулю и отдаёт её в полёт.
func _launch(
	damage: int,
	armor_piercing: bool,
	yaw_bias: float,
	bullet_speed: float,
	announce: bool,
) -> bool:
	return _shot_mod.launch(self, damage, armor_piercing, yaw_bias, bullet_speed, announce)


## Выстрел гранатомёта: дуга до точки, не прямая пуля.
func _lob(at_feet: bool, tuned: bool = false) -> void:
	_burst_mod.lob(self, at_feet, tuned)


## Куда гранатомёт кладёт снаряд.
func _lob_aim(shooter: Node3D, from: Vector3, reach: float) -> Vector3:
	return _burst_mod.lob_aim(shooter, from, reach)


## Обрезает запас потолком, если он задан.
func clamp_reserve(limit: int) -> void:
	for id: StringName in _guns:
		var row: Dictionary = _guns[id]
		row["reserve"] = mini(int(row.get("reserve", 0)), limit)
		_guns[id] = row
	_mirror()


func _rig() -> Variant:
	if SceneContext.current == null:
		return null
	return SceneContext.current.rig
