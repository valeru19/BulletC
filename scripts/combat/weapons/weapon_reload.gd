## Перезарядка: короткое и долгое нажатие R, выбор запаса, возврат недоложенных патронов.
## extends RefCounted. Не узел. Зовут weapon_fire.gd (выстрел и перезарядка); аргумент w — тот же узел Weapon.
## Док: docs/DESIGN_BIBLE.md › 4. Патроны; docs/WEAPONS.md › Перезарядка (R)
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает weapon_attachments.gd.
const Attach := preload("res://scripts/combat/weapons/weapon_attachments.gd")


## Идёт перезарядка, не пауза между выстрелами.
func is_reloading(w: Node) -> bool:
	return w.state == w.State.RELOADING


## Насколько долго уже держат R относительно порога удержания. От этого зависит короткая или полная зарядка.
func hold_ratio(w: Node) -> float:
	if not w.arming or Config.RELOAD_HOLD_THRESHOLD <= 0.0:
		return 0.0
	return clampf(w.arm_time / Config.RELOAD_HOLD_THRESHOLD, 0.0, 1.0)


## Доля уже прошедшего шага перезарядки.
func reload_ratio(w: Node) -> float:
	if w.state != w.State.RELOADING or w.frozen_step <= 0.0:
		return 0.0
	return clampf(w.reload_elapsed / w.frozen_step, 0.0, 1.0)


## Магазин не полон и запас есть: панель может просить R.
func wants_reload_hint(w: Node) -> bool:
	var id: StringName = w.active_gun()
	return (
		w.state == w.State.READY
		and not w.arming
		and w.rounds(id).length() < w.cap(id)
		and w.stock(id) > 0
	)


## Множитель шага на перезарядке. Вне перезарядки шаг полный.
func move_scale(w: Node) -> float:
	if w.state != w.State.RELOADING:
		return 1.0
	return minf(w.move_mult, 1.0)


## Бросает начатое удержание R и запоминает, какие клавиши сейчас зажаты.
func abort_arm(w: Node) -> void:
	w.arming = false
	w.arm_time = 0.0
	w.stop_burst()
	w.reload_was = Input.is_action_pressed(&"reload")
	w.fire_was = Input.is_action_pressed(&"fire")


## Возвращает патроны, уже снятые в незаконченную перезарядку.
func refund_pending(w: Node) -> void:
	if w.pending <= 0:
		return
	var id: StringName = w.active_gun()
	if w.frozen_pool == &"ap" or w.frozen_pool == &"fire":
		w.set_side(id, w.frozen_pool, w.side(id, w.frozen_pool) + w.pending)
	else:
		w.set_stock(id, w.stock(id) + w.pending)
		if id == &"rifle":
			w.announce_reserve(w.pending, &"reload_hold")
	w.pending = 0


## Следит за удержанием R и решает, короткая это зарядка или полная.
func tick_arm(w: Node, delta: float, allow_press: bool = true) -> void:
	var down: bool = Input.is_action_pressed(&"reload")
	var pressed: bool = down and not w.reload_was
	var released: bool = not down and w.reload_was
	w.reload_was = down
	if allow_press and not w.arming and pressed:
		if take_count(w, w.active_gun(), false) <= 0:
			w.deny()
		var id: StringName = w.active_gun()
		if take_count(w, id, false) <= 0 and take_count(w, id, true) <= 0:
			return
		w.arming = true
		w.arm_time = 0.0
	if not w.arming:
		return
	w.arm_time += delta
	if w.arm_time >= Config.RELOAD_HOLD_THRESHOLD:
		commit(w, true)
	elif released:
		commit(w, false)


## Начинает перезарядку выбранным видом. Пустой спецзапас берёт обычные. Снимает патроны из запаса.
func commit(w: Node, held_long: bool) -> void:
	var id: StringName = w.active_gun()
	var long_mode: bool = held_long or w.cap(id) <= 1
	var pool: StringName = feed_pool(w, id, long_mode)
	var count: int = take_count(w, id, long_mode)
	w.arming = false
	w.arm_time = 0.0
	if count <= 0:
		w.deny()
		return
	w.stop_burst()
	if pool == &"fmj":
		w.set_stock(id, w.stock(id) - count)
		if id == &"rifle":
			w.announce_reserve(-count, &"reload_hold")
	else:
		w.set_side(id, pool, w.side(id, pool) - count)
	w.pending = count
	w.frozen_pool = pool
	w.frozen_letter = mark(pool)
	w.frozen_step = step_time(w, id, long_mode)
	w.reload_danger = Config.RELOAD_LONG_DANGER if long_mode else Config.RELOAD_FAST_DANGER
	w.move_mult = Config.RELOAD_LONG_MOVE_MULT if long_mode else Config.RELOAD_FAST_MOVE_MULT
	w.transition(w.State.RELOADING)
	w.reload_danger = Config.RELOAD_LONG_DANGER if long_mode else Config.RELOAD_FAST_DANGER


## Кладёт в обойму одну порцию патронов текущего шага. Поштучная подача кладёт одну букву.
func feed_step(w: Node) -> void:
	var id: StringName = w.active_gun()
	var prof := Relics.slot(id)
	if StringName(prof.get("feed", &"batch")) == &"shell":
		w.set_rounds(id, w.rounds(id) + w.frozen_letter)
		w.low_sent = false
		w.pending -= 1
		w.reload_elapsed = 0.0
		var speaker: Node = w.get_tree().get_first_node_in_group(&"sound")
		if speaker != null and speaker.has_method(&"reload_shell"):
			speaker.call(&"reload_shell")
		if w.pending <= 0:
			w.set("after_reload", true)
			w.transition(w.State.READY)
		return
	w.set_rounds(id, w.rounds(id) + w.frozen_letter.repeat(w.pending))
	w.low_sent = false
	w.pending = 0
	w.set("after_reload", true)
	w.transition(w.State.READY)


## Сколько патронов забрать из запаса: порция короткого R или всё свободное место на длинном.
func take_count(w: Node, id: StringName, long_mode: bool) -> int:
	var room: int = w.cap(id) - w.rounds(id).length()
	var pool: StringName = feed_pool(w, id, long_mode)
	var stock: int = w.stock(id) if pool == &"fmj" else w.side(id, pool)
	if room <= 0 or stock <= 0:
		return 0
	if long_mode or w.cap(id) <= 1:
		return mini(room, stock)
	var listed: int = int(Relics.slot(id).get("fast_count", 0))
	var ceiling: int = listed if listed > 0 else Config.fast_rounds(w.cap(id))
	return mini(ceiling, mini(room, stock))


## Из какого запаса кормить обойму. Пустой спецзапас падает на обычные.
func feed_pool(w: Node, id: StringName, _long_mode: bool) -> StringName:
	if id == &"launcher":
		if w.wheel == &"shrap" and w.side(id, &"shrap") > 0:
			return &"shrap"
		return &"fmj"
	if w.wheel == &"fire" and w.side(id, &"fire") > 0:
		return &"fire"
	if w.wheel == &"ap" and w.side(id, &"ap") > 0:
		return &"ap"
	return &"fmj"


## Буква вида патрона: r обычный, a бронебойный, f огонь, s шрапнель.
func mark(pool: StringName) -> String:
	if pool == &"ap":
		return "a"
	if pool == &"fire":
		return "f"
	if pool == &"shrap":
		return "s"
	return "r"


## Какую букву класть в обойму на этом шаге перезарядки.
func letter(w: Node, id: StringName, long_mode: bool) -> String:
	return mark(feed_pool(w, id, long_mode))


## Длительность одного шага перезарядки с учётом стимулятора и обвесов.
func step_time(w: Node, id: StringName, long_mode: bool) -> float:
	var prof := Relics.slot(id)
	var duration: float = float(prof.get("long", 1.0)) if long_mode or w.cap(id) <= 1 else float(
		prof.get("fast", 1.0)
	)
	return w.paced(duration * Attach.reload_mult(w, id))
