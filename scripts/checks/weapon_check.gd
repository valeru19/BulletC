## Этап 33: восемь стволов, слоты, старт с револьвера, подбор с пола, падение урона.
## Док: docs/DESIGN_BIBLE.md › 5. Оружие. Проверка, в игру не входит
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
	weapon.call(&"reset_slots")
	weapon.call(&"equip_slot", &"smg")
	weapon.call(&"equip_slot", &"rifle")
	if not _carries(weapon, &"revolver") or not _carries(weapon, &"smg") or not _carries(weapon, &"rifle"):
		return _bad("свободный слот не сохранил прежние стволы")
	weapon.call(&"equip_slot", &"shotgun")
	if _carries(weapon, &"shotgun") or not _carries(weapon, &"rifle"):
		return _bad("полный пояс стёр или принял ствол без спроса")
	return 0


func _swap(weapon: Node) -> int:
	weapon.call(&"reset_slots")
	var dropped: Dictionary = weapon.call(&"take_floor_gun", &"rifle", "aaa", 10)
	if not dropped.is_empty():
		return _bad("пустой слот что-то уронил")
	if not _carries(weapon, &"rifle") or not _carries(weapon, &"revolver"):
		return _bad("штурмовая не встала рядом с револьвером")
	if String(weapon.call(&"chamber")) != "aaa":
		return _bad("штурмовая с пола не встала с коротким магазином")
	weapon.call(&"add_special", &"rifle", &"ap", 5)
	dropped = weapon.call(&"take_floor_gun", &"shotgun", "aa", 4)
	if not dropped.is_empty():
		return _bad("свободный слот выложил штурмовую")
	if not _carries(weapon, &"shotgun") or not _carries(weapon, &"rifle") or not _carries(weapon, &"revolver"):
		return _bad("дробовик не лёг в свободный слот рядом со штурмовой")
	dropped = weapon.call(&"take_floor_gun", &"dmr", "rr", 6)
	if not bool(dropped.get("full", false)):
		return _bad("полный пояс молча забрал ствол")
	if not _carries(weapon, &"rifle"):
		return _bad("вопрос о замене уже стёр штурмовую")
	var pack: Dictionary = weapon.call(&"accept_swap", _index(weapon, &"rifle"))
	if String(pack.get("id", "")) != "rifle":
		return _bad("замена не отдала штурмовую")
	if String(pack.get("rounds", "")) != "aaa" or int(pack.get("reserve", 0)) != 10 or int(pack.get("ap", 0)) != 5:
		return _bad("заменённая штурмовая потеряла патроны")
	if _carries(weapon, &"rifle") or not _carries(weapon, &"dmr"):
		return _bad("после замены штурмовая осталась или марксман не встал")
	dropped = weapon.call(&"take_floor_gun", &"sniper", "r", 2)
	if not bool(dropped.get("full", false)):
		return _bad("после отказа пояс снова принял ствол без спроса")
	weapon.call(&"decline_gun")
	if _carries(weapon, &"sniper"):
		return _bad("отмена всё равно взяла снайперскую")
	var before := int(weapon.get(&"scrap"))
	var gained := int(weapon.call(&"sell_slot", _index(weapon, &"shotgun")))
	if gained < Config.GUN_SELL_MAIN or int(weapon.get(&"scrap")) != before + gained:
		return _bad("продажа дробовика не дала скрап")
	if _carries(weapon, &"shotgun"):
		return _bad("проданный дробовик остался в поясе")
	weapon.call(&"select_slot", _index(weapon, &"revolver"))
	var purse := int(weapon.get(&"scrap"))
	if int(weapon.call(&"sell_bundle")) != 1 or int(weapon.get(&"scrap")) != purse + 1:
		return _bad("патроны не обменялись на скрап")
	while _filled(weapon) > 1:
		var victim := 0
		if weapon.get(&"slot_a") == &"" or int(weapon.get(&"active_slot")) == 0:
			victim = 1 if weapon.get(&"slot_b") != &"" else 2
		if int(weapon.call(&"sell_slot", victim)) <= 0:
			return _bad("лишний ствол не продаётся")
	if int(weapon.call(&"sell_slot", _index(weapon, &"revolver"))) != 0:
		return _bad("последний ствол ушёл в продажу")
	return 0


func _carries(weapon: Node, id: StringName) -> bool:
	return weapon.get(&"slot_a") == id or weapon.get(&"slot_b") == id or weapon.get(&"slot_c") == id


func _index(weapon: Node, id: StringName) -> int:
	if weapon.get(&"slot_a") == id:
		return 0
	if weapon.get(&"slot_b") == id:
		return 1
	return 2


func _filled(weapon: Node) -> int:
	var count := 0
	if weapon.get(&"slot_a") != &"":
		count += 1
	if weapon.get(&"slot_b") != &"":
		count += 1
	if weapon.get(&"slot_c") != &"":
		count += 1
	return count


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
	weapon.call(&"reset_slots")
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
