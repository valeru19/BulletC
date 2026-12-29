## Режимы штурмовой, веер дроби и дуга гранатомёта.
## extends RefCounted. Не узел. Зовут weapon_fire.gd (выстрел и перезарядка); аргумент w — тот же узел Weapon. Создаёт grenade.gd.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает grenade.gd (граната).
const GrenadeScript := preload("res://scripts/combat/grenade.gd")
## Подключает weapon_attachments.gd.
const Attach := preload("res://scripts/combat/weapons/weapon_attachments.gd")


## Останавливает очередь штурмовой. Невыпущенные патроны не списываются.
func stop_burst(w: Node) -> void:
	w.burst_left = 0
	w.burst_reset = false


## У штурмовой крутит три режима. Не сбрасывает паузу следующего выстрела.
func toggle_fire_mode(w: Node) -> void:
	if w.active_gun() != &"rifle":
		return
	if w.fire_mode == &"auto":
		w.fire_mode = &"burst"
	elif w.fire_mode == &"burst":
		w.fire_mode = &"single"
	else:
		w.fire_mode = &"auto"
	w.fire_single = w.fire_mode == &"single"
	w.burst_left = 0


## Пауза до следующего выстрела этого ствола. У пулемёта пауза длиннее, пока лента не раскрутилась.
func shot_gap(w: Node) -> float:
	var id: StringName = w.active_gun()
	var prof: Dictionary = Relics.slot(id)
	if id == &"rifle":
		if w.fire_mode == &"single" or w.fire_single:
			return float(prof.get("single", Config.RIFLE_SINGLE_INTERVAL))
		if w.fire_mode == &"burst":
			if w.burst_left > 0:
				return float(prof.get("burst_interval", Config.RIFLE_BURST_INTERVAL))
			return float(prof.get("burst_tail", Config.RIFLE_BURST_TAIL))
		return float(prof.get("interval", Config.FIRE_INTERVAL))
	if id == &"machine_gun":
		var warm: float = float(prof.get("spool", 0.4))
		if w.spool < warm:
			return float(prof.get("spool_interval", 0.14))
		return float(prof.get("interval", 0.09))
	return float(prof.get("interval", Config.FIRE_INTERVAL))


## Выстрел из ствола в руках: одна пуля, очередь, дробь или граната. Списывает правую букву обоймы.
func fire_active(w: Node) -> void:
	var id: StringName = w.active_gun()
	if w.draw_left > 0.0:
		return
	if w.need_ready:
		var wait: float = float(Relics.feel(id).get("ready", 0.0))
		w.need_ready = false
		if wait > 0.0:
			w.ready_left = wait
			w.queued_shot = true
			return
	if w.ready_left > 0.0:
		w.queued_shot = true
		return
	w.queued_shot = false
	var text: String = w.rounds(id)
	if text.is_empty():
		if w.fire_edge:
			w.deny()
		return
	var letter: String = text.substr(text.length() - 1, 1)
	w.set_meta(&"round_letter", letter)
	w.set_meta(&"lob_fire", letter == "f")
	w.set_meta(&"lob_shrap", letter == "s")
	var ap: bool = letter == "a"
	var fired: bool = false
	if id == &"shotgun":
		fired = fire_pellets(w, letter)
	elif id == &"launcher":
		fired = fire_grenade(w)
	else:
		var yaw: float = 0.0
		if id == &"smg" or id == &"machine_gun":
			yaw = randf_range(-Config.SMG_YAW, Config.SMG_YAW)
		var cone: float = float(w.spread) * Attach.first_shot_spread_mult(w, id)
		yaw += randf_range(-cone, cone)
		var prof: Dictionary = Relics.slot(id)
		var damage: int = w.shot_damage(id, letter, prof)
		fired = w.launch(
			damage,
			ap,
			yaw,
			float(prof.get("bullet_speed", Config.BULLET_SPEED)),
			true,
		)
	if not fired:
		return
	w.set("after_reload", false)
	w.set_rounds(id, text.substr(0, text.length() - 1))
	if id != &"launcher":
		w.apply_feel(id)
	if text.length() <= 2:
		w.warn_low()
	if id == &"rifle" and w.fire_mode == &"burst":
		if w.burst_left <= 0:
			w.burst_left = mini(Config.RIFLE_BURST_COUNT, text.length())
		w.burst_left -= 1
		if w.burst_left > 0:
			w.arm_cooldown(
				float(Relics.slot(id).get("burst_interval", Config.RIFLE_BURST_INTERVAL))
			)
		else:
			w.burst_reset = true
			w.arm_cooldown(float(Relics.slot(id).get("burst_tail", Config.RIFLE_BURST_TAIL)))
		return
	var gap: float = shot_gap(w)
	if id == &"machine_gun":
		w.spool += gap
	w.arm_cooldown(gap)


## Веер дроби одним спуском. Число дробин и урон одной берёт pellet_pack (пачка дроби).
func fire_pellets(w: Node, letter: String) -> bool:
	var pack: Vector2i = pellet_pack(letter)
	var count: int = pack.x
	var pellet_damage: int = Attach.scaled_damage(w, w.active_gun(), pack.y)
	var fan: float = Config.SHOTGUN_SPREAD * Attach.spread_mult(w, w.active_gun())
	fan *= Attach.first_shot_spread_mult(w, w.active_gun())
	var fired: bool = false
	for index: int in count:
		var along: float = 0.5 if count <= 1 else float(index) / float(count - 1)
		var yaw: float = lerpf(-fan, fan, along)
		if w.spawn_bullet(letter == "a", pellet_damage, yaw, not fired, true):
			fired = true
	return fired


## Сколько дробин и какой урон у одной для этой буквы. Числа в config.gd.
func pellet_pack(letter: String) -> Vector2i:
	if letter == "a":
		return Vector2i(Config.SHOTGUN_AP_PELLETS, Config.SHOTGUN_AP_DAMAGE)
	if letter == "f":
		return Vector2i(Config.SHOTGUN_PELLETS, Config.SHOTGUN_FIRE_DAMAGE)
	return Vector2i(Config.SHOTGUN_PELLETS, Config.SHOTGUN_RAW_DAMAGE)


## Выстрел гранатомёта через общий спуск: ставит ствол для подсчёта и пускает дугу.
func fire_grenade(w: Node) -> bool:
	w.set_meta(&"scoring_gun", &"launcher")
	lob(w, false, true)
	return true


## Выстрел гранатомёта: дуга до точки, не прямая пуля. Шрапнель меняет урон, радиус и урон укрытию.
func lob(w: Node, at_feet: bool, tuned: bool = false) -> void:
	var shooter: Node3D = w.get_parent() as Node3D
	if shooter == null or w.get_tree().current_scene == null:
		return
	var from: Vector3 = shooter.global_position
	var prof: Dictionary = Relics.gun(&"launcher")
	var aim: Vector3 = from
	if not at_feet:
		aim = (
			lob_aim(shooter, from, float(prof.get("range", 12.0)))
			if tuned
			else from + (-shooter.global_transform.basis.z) * 11.0
		)
	var shell := Node3D.new()
	shell.set_script(GrenadeScript)
	w.get_tree().current_scene.add_child(shell)
	shell.set_meta(&"from_player", true)
	shell.set_meta(&"from_launcher", true)
	var origin: Vector3 = from + Vector3(0.0, 1.1, 0.0)
	var damage: int = Attach.scaled_damage(w, &"launcher", int(prof.get("damage", 12)))
	var radius: float = float(prof.get("radius", 4.8))
	var cover: int = int(prof.get("cover", 5))
	var shrap: bool = bool(w.get_meta(&"lob_shrap", false))
	shell.set_meta(&"lob_shrap", shrap)
	shell.set_meta(&"blast_kind", &"shrap" if shrap else &"he")
	if shrap:
		damage = int(round(float(damage) * Config.SHRAPNEL_DAMAGE_MULT))
		radius *= Config.SHRAPNEL_RADIUS_MULT
		cover = int(round(float(cover) * Config.SHRAPNEL_COVER_MULT))
	if tuned:
		shell.call(&"launch", origin, aim, damage, radius, cover)
	else:
		shell.call(&"launch", origin, aim)
	shell.set(&"incendiary", bool(w.get_meta(&"lob_fire", false)))
	if not tuned:
		return
	var speaker: Node = w.get_tree().get_first_node_in_group(&"sound")
	if speaker != null:
		speaker.call(&"shot", &"launcher")
	var lob_dir: Vector3 = aim - from
	lob_dir.y = 0.0
	w.punch(&"launcher", lob_dir)


## Куда гранатомёт кладёт снаряд: точка прицела, обрезанная дальностью карточки.
func lob_aim(shooter: Node3D, from: Vector3, reach: float) -> Vector3:
	var point: Vector3 = shooter.get(&"_aim_point")
	var flat: Vector3 = point - from
	flat.y = 0.0
	if flat.length() > reach:
		flat = flat.normalized() * reach
	if flat.length_squared() < 0.16:
		var forward: Vector3 = -shooter.global_transform.basis.z
		forward.y = 0.0
		if forward.length_squared() < 0.01:
			forward = Vector3.FORWARD
		flat = forward.normalized() * minf(reach, 6.0)
	var aim: Vector3 = from + flat
	aim.y = 0.2
	return aim
