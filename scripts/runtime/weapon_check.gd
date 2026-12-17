## Этап 33: восемь стволов, слоты, старт с револьвера, подбор с пола, падение урона.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Relics := preload("res://scripts/data/relics.gd")
const Harm := preload("res://scripts/combat/harm.gd")
const WeaponScript := preload("res://scripts/combat/weapon.gd")


func _process(_delta: float) -> bool:
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	root.add_child(weapon)
	weapon.set_physics_process(false)
	var bad := 0
	bad += _start(weapon)
	bad += _cards()
	bad += _slots(weapon)
	bad += _swap(weapon)
	bad += _old(weapon)
	bad += _cadence(weapon)
	print("WEAPON bad=%d" % bad)
	weapon.free()
	if bad > 0:
		push_error("стволы разошлись с карточками")
		quit(1)
		return true
	print("WEAPON_EXIT 0")
	quit(0)
	return true


func _start(weapon: Node) -> int:
	weapon.call(&"reset_slots")
	if weapon.get("slot_a") != &"revolver" or weapon.get("slot_b") != &"" or weapon.get("slot_c") != &"":
		return _bad("старт не револьвер в лёгком слоте")
	if int(weapon.get("active_slot")) != 0:
		return _bad("старт не в лёгком слоте")
	if String(weapon.call(&"chamber")).length() != 6:
		return _bad("барабан револьвера не 6")
	if int(weapon.call(&"partial_stock", &"revolver")) < 1:
		return _bad("у револьвера нет запаса")
	return 0


func _cards() -> int:
	var rows: Array[Dictionary] = [
		{"id": &"revolver", "damage": 18, "interval": 0.40, "mag": 6, "falloff_end": 22.0, "falloff_min": 0.5},
		{"id": &"smg", "damage": 6, "interval": 0.08, "mag": 30, "falloff_end": 14.0, "falloff_min": 0.35},
		{"id": &"rifle", "damage": 11, "interval": 0.12, "mag": Config.MAG_SIZE, "falloff_end": 40.0, "falloff_min": 0.6},
		{"id": &"shotgun", "damage": Config.SHOTGUN_AP_DAMAGE, "interval": 0.75, "mag": Config.SHOTGUN_TUBE, "falloff_end": 10.0, "falloff_min": 0.15},
		{"id": &"dmr", "damage": 38, "interval": 0.38, "mag": 10, "falloff_end": 70.0, "falloff_min": 0.8},
		{"id": &"sniper", "damage": 120, "interval": 1.4, "mag": 4, "falloff_end": 80.0, "falloff_min": 0.85},
		{"id": &"machine_gun", "damage": 9, "interval": 0.09, "mag": 100, "falloff_end": 35.0, "falloff_min": 0.55},
		{"id": &"launcher", "damage": 90, "interval": 0.6, "mag": 2, "falloff_end": 0.0, "falloff_min": 1.0},
	]
	for row: Dictionary in rows:
		var id := StringName(row["id"])
		var prof := Relics.slot(id)
		if int(prof.get("damage", 0)) != int(row["damage"]):
			return _bad("урон %s не %d" % [id, int(row["damage"])])
		if not is_equal_approx(float(prof.get("interval", 0.0)), float(row["interval"])):
			return _bad("интервал %s не карточка" % id)
		var mag := int(Relics.gun(id).get("mag", 0))
		if id == &"rifle":
			mag = Config.MAG_SIZE
		if id == &"shotgun":
			mag = Config.SHOTGUN_TUBE
		if mag != int(row["mag"]):
			return _bad("магазин %s не %d" % [id, int(row["mag"])])
		if id == &"launcher":
			continue
		var far := Harm.falloff(float(row["falloff_end"]) + 5.0, float(prof.get("falloff_start", 0.0)), float(prof.get("falloff_end", 1.0)), float(prof.get("falloff_min", 1.0)))
		var near := Harm.falloff(0.0, float(prof.get("falloff_start", 0.0)), float(prof.get("falloff_end", 1.0)), float(prof.get("falloff_min", 1.0)))
		if not is_equal_approx(near, 1.0):
			return _bad("в упор %s теряет урон" % id)
		if absf(far - float(row["falloff_min"])) > 0.001:
			return _bad("на дальней дистанции %s не на минимуме" % id)
	if not bool(Relics.slot(&"dmr").get("head", false)) or not bool(Relics.slot(&"sniper").get("head", false)):
		return _bad("голова не отмечена у марксмана или снайперской")
	if float(Relics.feel(&"sniper").get("ready", 0.0)) < 0.14:
		return _bad("снайперская не ждёт прицеливания")
	if float(Relics.feel(&"machine_gun").get("walk", 1.0)) > 0.79:
		return _bad("пулемёт идёт быстрее 0.78")
	if Config.SHOTGUN_PELLETS != 8 or Config.SHOTGUN_AP_PELLETS != 6:
		return _bad("веер дробовика не 8 и не 6 бронебойных")
	if absf(Config.SHOTGUN_SPREAD - 0.13) > 0.001:
		return _bad("веер дробовика не ±0.13")
	return 0


func _slots(weapon: Node) -> int:
	var light: Array[StringName] = [&"revolver", &"smg"]
	var main: Array[StringName] = [&"rifle", &"shotgun", &"dmr", &"sniper"]
	var heavy: Array[StringName] = [&"machine_gun", &"launcher"]
	for id: StringName in light:
		weapon.call(&"equip_slot", id)
		if weapon.get("slot_a") != id:
			return _bad("%s не в лёгком слоте" % id)
	for id: StringName in main:
		weapon.call(&"equip_slot", id)
		if weapon.get("slot_b") != id:
			return _bad("%s не в основном слоте" % id)
	for id: StringName in heavy:
		weapon.call(&"equip_slot", id)
		if weapon.get("slot_c") != id:
			return _bad("%s не в тяжёлом слоте" % id)
	return 0


func _swap(weapon: Node) -> int:
	weapon.call(&"reset_slots")
	var dropped: Dictionary = weapon.call(&"take_floor_gun", &"rifle", "aaa", 10)
	if not dropped.is_empty():
		return _bad("пустой основной слот что-то уронил")
	if weapon.get("slot_b") != &"rifle" or String(weapon.call(&"chamber")) != "aaa":
		return _bad("штурмовая с пола не встала с коротким магазином")
	dropped = weapon.call(&"take_floor_gun", &"shotgun", "aa", 4)
	if String(dropped.get("id", "")) != "rifle":
		return _bad("дробовик не выложил штурмовую")
	if String(dropped.get("rounds", "")) != "aaa" or int(dropped.get("reserve", 0)) != 10:
		return _bad("выложенная штурмовая потеряла патроны")
	if weapon.get("slot_a") != &"revolver":
		return _bad("подбор основного ствола задел револьвер")
	return 0


func _old(weapon: Node) -> int:
	weapon.call(&"apply_run", {
		"slot_a": &"",
		"slot_b": &"machine_gun",
		"slot_c": &"launcher",
		"active_slot": 1,
		"guns": "machine_gun:20:rr|launcher:4:aa",
		"scrap": 3,
	})
	if weapon.get("slot_c") != &"launcher":
		return _bad("старый гранатомёт вытеснен пулемётом")
	if weapon.get("slot_b") == &"machine_gun":
		return _bad("пулемёт остался в основном слоте")
	weapon.call(&"apply_run", {
		"slot_a": &"revolver",
		"slot_b": &"rifle",
		"slot_c": &"",
		"active_slot": 1,
		"guns": "rifle:12:aaa|revolver:6:rrrrrr",
		"scrap": 4,
	})
	if weapon.get("slot_b") != &"rifle" or StringName(weapon.call(&"active_gun")) != &"rifle":
		return _bad("старый сейв винтовки не читается как штурмовая")
	return 0


func _cadence(weapon: Node) -> int:
	weapon.call(&"equip_slot", &"rifle")
	weapon.set("fire_single", false)
	if not is_equal_approx(float(weapon.call(&"shot_gap")), 0.12):
		return _bad("очередь штурмовой не 0.12")
	weapon.call(&"toggle_fire_mode")
	if not is_equal_approx(float(weapon.call(&"shot_gap")), Config.RIFLE_SINGLE_INTERVAL):
		return _bad("одиночный режим не 0.30")
	weapon.call(&"equip_slot", &"machine_gun")
	weapon.set("_spool", 0.0)
	if not is_equal_approx(float(weapon.call(&"shot_gap")), 0.14):
		return _bad("пулемёт не начинает с 0.14")
	weapon.set("_spool", 0.5)
	if not is_equal_approx(float(weapon.call(&"shot_gap")), 0.09):
		return _bad("пулемёт после раскрутки не 0.09")
	return 0


func _bad(text: String) -> int:
	push_error(text)
	return 1
