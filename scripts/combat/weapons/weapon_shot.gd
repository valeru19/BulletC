## Один выстрел: спуск, отдача, буквы обоймы, запас патронов и Средства.
## extends RefCounted. Не узел. Зовут weapon_fire.gd (выстрел и перезарядка); аргумент w — тот же узел Weapon.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие
extends RefCounted

## Подключает config.gd (числа игры).
const Cfg := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает weapon_attachments.gd.
const Attach := preload("res://scripts/combat/weapons/weapon_attachments.gd")


## Спуск отвергнут: ещё горит вспышка отказа.
func reject_active(w: Node) -> bool:
	return float(w.get("_reject")) > 0.0


## Ствол ещё достают после смены слота.
func drawing(w: Node) -> bool:
	return float(w.get("_draw_left")) > 0.0


## Насколько разброс раздут относительно своего потолка.
func spread_ratio(w: Node) -> float:
	var limit: float = spread_cap(w)
	if limit <= 0.001:
		return 0.0
	return clampf(w.spread / limit, 0.0, 1.0)


## Как быстро корпус доворачивается за прицелом у этого ствола.
func turn_rate(w: Node) -> float:
	var id: StringName = w.active_gun()
	return float(Relics.feel(id).get("turn", 14.0)) * Attach.turn_mult(w, id)


## Множитель шага от веса ствола и обвесов.
func walk_scale(w: Node) -> float:
	var id: StringName = w.active_gun()
	return float(Relics.feel(id).get("walk", 1.0)) * Attach.walk_mult(w, id)


## Насколько отдачу ещё не выбрали в сторону.
func recoil_yaw(w: Node) -> float:
	return float(w.get("_recoil_yaw"))


## Строка букв обоймы ствола в руках. Правый край — следующий выстрел.
func chamber(w: Node) -> String:
	return rounds(w, w.active_gun())


## Строка обоймы для клеток на панели: буквы и точки пустых мест.
func mag_markup(w: Node) -> String:
	var id: StringName = w.active_gun()
	var text: String = rounds(w, id)
	var gap: int = maxi(0, cap(w, id) - text.length())
	return text + ".".repeat(gap)


## Курсор над панелью или открыт вопрос замены ствола, пункт снабжения: спуск не стреляет.
func pointer_on_hud(w: Node) -> bool:
	if bool(w.call(&"offer_waiting")):
		return true
	var offers := w.get_tree().get_first_node_in_group(&"offers")
	if offers != null and bool(offers.visible):
		return true
	var hovered: Control = w.get_viewport().gui_get_hovered_control()
	var node: Node = hovered
	while node != null:
		if node.has_meta(&"hud_press"):
			return true
		node = node.get_parent()
	return false


## Спуск зажат и это не клик по интерфейсу. Штурмовая в одиночном режиме и стволы без hold ждут новое нажатие.
func trigger_down(w: Node) -> bool:
	var down: bool = Input.is_action_pressed(&"fire")
	if down and pointer_on_hud(w):
		w.set("_fire_was", true)
		return false
	var pressed: bool = down and not bool(w.get("_fire_was"))
	w.set("_fire_was", down)
	w.set("_fire_edge", pressed)
	if w.active_gun() == &"rifle":
		if w.fire_mode == &"single" or w.fire_single:
			return pressed
		return down
	var prof: Dictionary = Relics.slot(w.active_gun())
	if bool(prof.get("hold", false)):
		return down
	return pressed


## Берёт пулю из склада и пускает её с этим уроном и смещением. Конус берёт из разброса.
func spawn_bullet(
	w: Node,
	is_ap: bool,
	damage: int,
	yaw_bias: float = 0.0,
	announce: bool = true,
	pellet: bool = false,
) -> bool:
	var shooter: Node3D = w.get_parent() as Node3D
	if shooter == null:
		return false
	var forward: Vector3 = -shooter.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < Cfg.AIM_RAY_EPSILON:
		return false
	forward = forward.normalized()
	var cone: float = _shot_cone(w)
	var yaw: float = yaw_bias + randf_range(-cone, cone)
	forward = forward.rotated(Vector3.UP, yaw)
	var origin: Vector3 = shooter.global_position + forward * Cfg.MUZZLE_DISTANCE
	origin.y = Cfg.BULLET_HEIGHT
	var pool: Node = w.get("_pool") as Node
	if pool == null:
		return false
	var bullet: Node = pool.call("acquire") as Node
	if bullet == null:
		return false
	bullet.call("launch", forward, origin, is_ap, damage, true, -1.0, pellet)
	if announce:
		emit_shot(w, is_ap, origin, forward)
	w.set("after_reload", false)
	return true


## Собирает одну пулю и отдаёт её в полёт. Смещение уже посчитано вызывающим.
func launch(
	w: Node,
	damage: int,
	armor_piercing: bool,
	yaw_bias: float,
	bullet_speed: float,
	announce: bool,
) -> bool:
	var shooter: Node3D = w.get_parent() as Node3D
	var pool: Node = w.get("_pool") as Node
	if shooter == null or pool == null:
		return false
	var forward: Vector3 = -shooter.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < Cfg.AIM_RAY_EPSILON:
		return false
	forward = forward.normalized().rotated(Vector3.UP, yaw_bias)
	var origin: Vector3 = shooter.global_position + forward * Cfg.MUZZLE_DISTANCE
	origin.y = Cfg.BULLET_HEIGHT
	var bullet: Node = pool.call(&"acquire") as Node
	if bullet == null:
		return false
	bullet.call(&"launch", forward, origin, armor_piercing, damage, true, bullet_speed)
	w.set_meta(&"scoring_gun", w.active_gun())
	if announce:
		emit_shot(w, armor_piercing, origin, forward)
	return true


## Урон одной пули этого ствола и этой буквы. Числа в relics.gd и config.gd.
func shot_damage(id: StringName, letter: String, prof: Dictionary) -> int:
	if letter == "a":
		return int(prof.get("ap_damage", prof.get("damage", 1)))
	if letter == "f":
		return int(prof.get("fire_damage", prof.get("damage", 1)))
	if id == &"rifle":
		return int(prof.get("damage", Cfg.AP_DAMAGE))
	return int(prof.get("damage", 1))


## На ходу разброс растёт, в покое сводится. Потолок задаёт spread_cap (потолок разброса).
func recover_spread(w: Node, delta: float) -> void:
	var feel: Dictionary = Relics.feel(w.active_gun())
	var body: CharacterBody3D = w.get_parent() as CharacterBody3D
	var moving: bool = body != null and Vector2(body.velocity.x, body.velocity.z).length() > 0.2
	if moving:
		var grow: float = float(feel.get("spread_move", 0.0)) * Attach.move_spread_mult(w, w.active_gun())
		w.spread = minf(spread_cap(w), w.spread + grow * delta)
	else:
		var recover: float = float(feel.get("spread_recover", Cfg.SPREAD_RECOVER))
		w.spread = maxf(0.0, w.spread - recover * delta)


## Потолок разброса этого ствола с множителем обвесов.
func spread_cap(w: Node) -> float:
	var id: StringName = w.active_gun()
	var limit: float = float(Relics.feel(id).get("spread_max", Cfg.SPREAD_MAX))
	return maxf(limit * Attach.spread_mult(w, id), 0.001)


## Конус текущего выстрела: накопленный разброс и синергия первого выстрела после перезарядки.
func _shot_cone(w: Node) -> float:
	return float(w.spread) * Attach.first_shot_spread_mult(w, w.active_gun())


## Начинает доставание ствола после смены слота. Время доставания в relics.gd.
func begin_draw(w: Node) -> void:
	var feel: Dictionary = Relics.feel(w.active_gun())
	w.set("_draw_left", float(feel.get("draw", 0.0)))
	w.set("_ready_left", 0.0)
	w.set("_need_ready", float(feel.get("ready", 0.0)) > 0.0)
	w.set("_queued_shot", false)
	w.set("_low_sent", false)


## Один раз сообщает звуком, что обойма почти пуста.
func warn_low(w: Node) -> void:
	if bool(w.get("_low_sent")):
		return
	w.set("_low_sent", true)
	var sound: Node = w.get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"low_mag")


## Сухой щелчок: стрелять нечем.
func dry(w: Node) -> void:
	var sound: Node = w.get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"dry")


## Отказ спуска с короткой вспышкой и сухим щелчком.
func deny(w: Node) -> void:
	w.set("_reject", Cfg.REJECT_FLASH_TIME)
	var sound: Node = w.get_tree().get_first_node_in_group(&"sound")
	if sound != null:
		sound.call(&"dry")


## Отдача и тряска камеры под этот ствол. Разброс растёт на шаг карточки.
func apply_feel(w: Node, id: StringName) -> void:
	var feel: Dictionary = Relics.feel(id)
	var step: float = float(feel.get("spread_step", 0.0)) * Attach.spread_mult(w, id)
	if step > 0.0:
		w.spread = minf(spread_cap(w), w.spread + step)
	var yaw: float = float(w.get("_recoil_yaw")) + float(feel.get("recoil", 0.0)) * Attach.recoil_mult(w, id)
	w.set("_recoil_yaw", minf(yaw, Cfg.RECOIL_CAP))
	var body: Node = w.get_parent() as Node
	if body != null and body.has_method(&"kick_gun"):
		body.call(&"kick_gun", float(feel.get("kick", 0.0)), float(feel.get("kick_time", 0.08)))
	if rounds(w, id).length() > 2:
		w.set("_low_sent", false)


## Толчок ствола назад, тряска камеры и вспышка у дула в момент выстрела.
func punch(w: Node, id: StringName, direction: Vector3) -> void:
	var feel: Dictionary = Relics.feel(id)
	var flat: Vector3 = direction
	flat.y = 0.0
	if flat.length_squared() < 0.0001:
		flat = Vector3.FORWARD
	else:
		flat = flat.normalized()
	var yaw: float = float(w.get("_recoil_yaw")) + float(feel.get("recoil", 0.0))
	w.set("_recoil_yaw", minf(yaw, Cfg.RECOIL_CAP))
	var body: Node = w.get_parent() as Node
	if body != null and body.has_method(&"kick_gun"):
		body.call(&"kick_gun", float(feel.get("kick", 0.0)), float(feel.get("kick_time", 0.08)))
	var cam: Variant = w.call("_rig")
	if cam != null:
		cam.add_shake(float(feel.get("shake", 0.0)))
		cam.add_kick(-flat, float(feel.get("cam", 0.0)))
	var effects: Node = w.get_tree().get_first_node_in_group(&"effects")
	if effects != null and effects.has_method(&"flash_muzzle") and body is Node3D:
		var place: Vector3 = (body as Node3D).global_position
		effects.call(&"flash_muzzle", place, Color(1.0, 0.86, 0.45))


## Сообщает шине, что выстрел ушёл.
func emit_shot(w: Node, is_ap: bool, place: Vector3, direction: Vector3) -> void:
	var bus: Node = w.get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"shot_fired", is_ap, place, direction)


## Запись ствола в словаре: буквы обоймы и запас. Нет записи — создаёт пустую.
func row(w: Node, id: StringName) -> Dictionary:
	var guns: Dictionary = w.get("_guns")
	if not guns.has(id):
		guns[id] = blank(w, id)
	return guns[id]


## Пустая запись нового ствола по его карточке: полная обойма обычными и стартовый запас.
func blank(w: Node, id: StringName) -> Dictionary:
	return {
		"rounds": "r".repeat(fresh_count(w, id)),
		"reserve": fresh_stock(w, id),
		"ap": 0,
		"fire": 0,
		"shrap": 0,
		"wheel": "fmj",
		"attachments": [],
	}


## Берёт выбранный тип патрона из записи активного ствола.
func sync_wheel(w: Node) -> void:
	var packed: StringName = StringName(String(row(w, w.active_gun()).get("wheel", "fmj")))
	w.wheel = w.call("_wheel_id", packed)


## Сколько патронов новый ствол получает в обойму.
func fresh_count(w: Node, id: StringName) -> int:
	if id == &"rifle":
		return w.mag_cap()
	if id == &"shotgun":
		return Cfg.SHOTGUN_START_TUBE
	return int(Relics.gun(id).get("mag", 1))


## Сколько патронов новый ствол получает в запас.
func fresh_stock(_w: Node, id: StringName) -> int:
	if id == &"rifle":
		return Cfg.START_RESERVE
	if id == &"shotgun":
		return Cfg.SHOTGUN_RESERVE
	return int(Relics.gun(id).get("reserve", 0))


## Буквы обоймы этого ствола. Левый край — дно, правый — следующий выстрел.
func rounds(w: Node, id: StringName) -> String:
	return String(row(w, id).get("rounds", ""))


## Запас этого ствола вне обоймы.
func stock(w: Node, id: StringName) -> int:
	return int(row(w, id).get("reserve", 0))


## Переписывает буквы обоймы и обновляет зеркало сейва.
func set_rounds(w: Node, id: StringName, text: String) -> void:
	var rec: Dictionary = row(w, id)
	rec["rounds"] = text
	rec["mag"] = text.length()
	var guns: Dictionary = w.get("_guns")
	guns[id] = rec
	mirror(w)


## Переписывает запас. Нижнюю границу здесь не режет: её держат вызывающие.
func set_stock(w: Node, id: StringName, amount: int) -> void:
	var rec: Dictionary = row(w, id)
	rec["reserve"] = amount
	var guns: Dictionary = w.get("_guns")
	guns[id] = rec
	mirror(w)


## Копирует штурмовую и дробовик в старые поля mag, reserve, tube, shotgun_reserve. Их ещё читает сейв.
func mirror(w: Node) -> void:
	var guns: Dictionary = w.get("_guns")
	if guns.has(&"rifle"):
		var rifle: Dictionary = guns[&"rifle"]
		w.mag = String(rifle.get("rounds", "")).length()
		w.reserve = int(rifle.get("reserve", 0))
	else:
		w.mag = 0
		w.reserve = 0
	if guns.has(&"shotgun"):
		var shells: Dictionary = guns[&"shotgun"]
		w.tube = String(shells.get("rounds", "")).length()
		w.shotgun_reserve = int(shells.get("reserve", 0))
	else:
		w.tube = 0
		w.shotgun_reserve = 0
	Attach.sync_active(w)


## Ёмкость обоймы конкретного ствола с обвесами, не обязательно того, что в руках.
func cap(w: Node, id: StringName) -> int:
	var base: int = 1
	if id == &"rifle":
		base = w.mag_size
	elif id == &"shotgun":
		base = Cfg.SHOTGUN_TUBE
	elif id == &"smg":
		base = int(Relics.gun(&"smg").get("mag", 24))
	else:
		base = int(Relics.gun(id).get("mag", 1))
	return Attach.mag_of(w, id, base)


## Сколько спецпатронов этого вида у ствола.
func side(w: Node, id: StringName, pool: StringName) -> int:
	var key: String = "ap"
	if pool == &"fire":
		key = "fire"
	elif pool == &"shrap":
		key = "shrap"
	return int(row(w, id).get(key, 0))


## Тратит Средства. Не хватает — покупка не проходит.
func spend_reserve(w: Node, amount: int) -> bool:
	if w.scrap < amount:
		return false
	w.scrap -= amount
	announce_reserve(w, -amount, &"shop")
	popup(w, -amount)
	return true


## Кладёт Средства и показывает прибавку.
func add_scrap(w: Node, amount: int) -> void:
	if amount == 0:
		return
	w.scrap = maxi(0, w.scrap + amount)
	if amount > 0:
		popup(w, amount)


## Кладёт обычные патроны в запас штурмовой. Излишек сверх потолка отсекается.
func add_reserve(w: Node, amount: int, ignore_cap: bool = false) -> void:
	var next := stock(w, &"rifle") + amount
	if not ignore_cap:
		next = mini(next, Cfg.STOCK_FMJ_CAP)
	var gained := next - stock(w, &"rifle")
	set_stock(w, &"rifle", next)
	announce_reserve(w, gained, &"kill")
	popup(w, gained)


## Кладёт патроны в запас дробовика. Излишек сверх потолка отсекается.
func add_shells(w: Node, amount: int, ignore_cap: bool = false) -> void:
	var next := stock(w, &"shotgun") + amount
	if not ignore_cap:
		next = mini(next, Cfg.STOCK_FMJ_CAP)
	var gained := next - stock(w, &"shotgun")
	set_stock(w, &"shotgun", next)
	popup(w, gained)


## Сообщает интерфейсу, что запас патронов изменился.
func announce_reserve(w: Node, delta: int, reason: StringName) -> void:
	var bus: Node = w.get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.emit_signal(&"reserve_changed", delta, w.reserve, reason)


## Просит панель показать прибавку патронов или Средств.
func popup(w: Node, amount: int) -> void:
	if amount == 0:
		return
	var hud: Node = w.get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.call("popup_reserve", amount)


## Обрезает запас каждого ствола заданным потолком.
func clamp_reserve(w: Node, limit: int) -> void:
	var guns: Dictionary = w.get("_guns")
	for id: StringName in guns:
		var rec: Dictionary = guns[id]
		rec["reserve"] = mini(int(rec.get("reserve", 0)), limit)
		guns[id] = rec
	mirror(w)


## Пишет число спецпатронов этого вида, не ниже нуля.
func set_side(w: Node, id: StringName, pool: StringName, amount: int) -> void:
	var rec: Dictionary = row(w, id)
	var key: String = "ap"
	if pool == &"fire":
		key = "fire"
	elif pool == &"shrap":
		key = "shrap"
	rec[key] = maxi(0, amount)
