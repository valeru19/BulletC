## Восемь стволов: старт, карточки, слоты, подбор, сейв, режимы штурмовой, старый id sniper.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, relics.gd, harm.gd, weapon.gd.
## Док: docs/WEAPONS.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает harm.gd (расчёт урона).
const Harm := preload("res://scripts/combat/harm.gd")
## Подключает weapon.gd (ствол в руках).
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")


## Собирает ствол и гоняет старт, карточки, слоты, замену, сейв, темп и дробовик.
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
	bad += _legacy_sniper(weapon)
	bad += _shotgun_fmj(weapon)
	bad += _swap_four(weapon)
	print("WEAPON bad=%d" % bad)
	weapon.free()
	if bad > 0:
		push_error("стволы разошлись с карточками")
		quit(1)
		return true
	print("WEAPON_EXIT 0")
	quit(0)
	return true


## После reset_slots в первом слоте револьвер, барабан и запас не пустые.
func _start(weapon: Node) -> int:
	weapon.call(&"reset_slots")
	if (
		weapon.get("slot_a") != &"revolver" or weapon.get("slot_b") != &""
		or weapon.get("slot_c") != &"" or weapon.get("slot_d") != &""
	):
		return _bad("старт не револьвер в первом слоте")
	if int(weapon.get("active_slot")) != 0:
		return _bad("старт не в первом слоте")
	if String(weapon.call(&"chamber")).length() != 8:
		return _bad("барабан револьвера не 8")
	if int(weapon.call(&"partial_stock", &"revolver")) < 1:
		return _bad("у револьвера нет запаса")
	return 0


## Карточки восьми стволов: урон, интервал, магазин, падение, голова, дробовик, гранатомёт, укрытия.
func _cards() -> int:
	var rows: Array[Dictionary] = [
		{
			"id": &"revolver",
			"damage": 22,
			"interval": 0.40,
			"mag": 8,
			"falloff_end": 22.0,
			"falloff_min": 0.5,
		},
		{
			"id": &"smg",
			"damage": 6,
			"interval": 0.08,
			"mag": 30,
			"falloff_end": 20.0,
			"falloff_min": 0.45,
		},
		{
			"id": &"rifle",
			"damage": 11,
			"interval": 0.12,
			"mag": Config.MAG_SIZE,
			"falloff_end": 40.0,
			"falloff_min": 0.6,
		},
		{
			"id": &"shotgun",
			"damage": Config.SHOTGUN_AP_DAMAGE,
			"interval": 0.375,
			"mag": Config.SHOTGUN_TUBE,
			"falloff_end": 10.0,
			"falloff_min": 0.15,
		},
		{
			"id": &"dmr",
			"damage": 38,
			"interval": 0.38,
			"mag": 10,
			"falloff_end": 70.0,
			"falloff_min": 0.8,
		},
		{
			"id": &"sniper",
			"damage": 120,
			"interval": 1.4,
			"mag": 4,
			"falloff_end": 80.0,
			"falloff_min": 0.85,
		},
		{
			"id": &"machine_gun",
			"damage": 10,
			"interval": 0.09,
			"mag": 100,
			"falloff_end": 35.0,
			"falloff_min": 0.55,
		},
		{
			"id": &"launcher",
			"damage": 90,
			"interval": 0.6,
			"mag": 2,
			"falloff_end": 0.0,
			"falloff_min": 1.0,
		},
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
		var far := Harm.falloff(
			float(row["falloff_end"]) + 5.0,
			float(prof.get("falloff_start", 0.0)),
			float(prof.get("falloff_end", 1.0)),
			float(prof.get("falloff_min", 1.0)),
		)
		var near := Harm.falloff(
			0.0,
			float(prof.get("falloff_start", 0.0)),
			float(prof.get("falloff_end", 1.0)),
			float(prof.get("falloff_min", 1.0)),
		)
		if not is_equal_approx(near, 1.0):
			return _bad("в упор %s теряет урон" % id)
		if absf(far - float(row["falloff_min"])) > 0.001:
			return _bad("на дальней дистанции %s не на минимуме" % id)
	if (
		not bool(Relics.slot(&"dmr").get("head", false))
		or not bool(Relics.slot(&"sniper").get("head", false))
	):
		return _bad("голова не отмечена у марксмана или снайперской")
	if float(Relics.feel(&"sniper").get("ready", 0.0)) < 0.14:
		return _bad("снайперская не ждёт прицеливания")
	if float(Relics.feel(&"machine_gun").get("walk", 1.0)) > 0.79:
		return _bad("пулемёт идёт быстрее 0.78")
	if (
		Config.SHOTGUN_PELLETS != 8 or Config.SHOTGUN_AP_PELLETS != 6
		or Config.SHOTGUN_RAW_DAMAGE != 9
	):
		return _bad("веер дробовика не 8×9 и не 6 бронебойных")
	if absf(Config.SHOTGUN_SPREAD - 0.13) > 0.001:
		return _bad("веер дробовика не ±0.13")
	if not is_equal_approx(float(Relics.slot(&"smg").get("falloff_start", 0.0)), 5.0):
		return _bad("падение ПП не с 5 м")
	if (
		not is_equal_approx(float(Relics.slot(&"dmr").get("close_range", 0.0)), 10.0)
		or not is_equal_approx(float(Relics.slot(&"dmr").get("close_mult", 1.0)), 0.7)
	):
		return _bad("штраф DMR ближе 10 м не ×0,7")
	if not is_equal_approx(float(Relics.feel(&"sniper").get("spread_move", 0.0)), 0.05):
		return _bad("снайперская не быстрее портит точность на ходу")
	if not is_equal_approx(float(Relics.feel(&"sniper").get("draw", 0.0)), 0.5):
		return _bad("доставание снайперской не 0,50 с")
	if (
		int(Relics.gun(&"launcher").get("damage", 0)) != 90
		or not is_equal_approx(float(Relics.gun(&"launcher").get("radius", 0.0)), 4.0)
	):
		return _bad("фугас гранатомёта не 90 / 4 м")
	if int(round(90.0 * Config.SHRAPNEL_DAMAGE_MULT)) != 77:
		return _bad("шрапнель не 77")
	if not is_equal_approx(4.0 * Config.SHRAPNEL_RADIUS_MULT, 5.0):
		return _bad("радиус шрапнели не 5 м")
	if Config.PLAYER_MELEE != 30 or Config.PLAYER_GRENADE_DAMAGE != 90:
		return _bad("удар или ручная граната не 30/90")
	if Config.BARREL_PLAYER_DAMAGE != 40 or Config.BLAST_PLAYER_DAMAGE != 18:
		return _bad("бочка или вражеский взрыв сменили урон игроку")
	if Relics.live_id(&"sniper") != &"sniper_rifle":
		return _bad("старый id снайперской игрока не читается")
	if Relics.save_id(&"sniper_rifle") != &"sniper":
		return _bad("в сейв снайперская пишется не как sniper")
	if Config.WOOD_HP != 90 or Config.METAL_HP != 180 or Config.COVER_HP != 360:
		return _bad("шкала укрытий не 90/180/360")
	if Config.COVER_SMASH != 180 or Config.BLAST_COVER_DAMAGE != 90:
		return _bad("удар по укрытию или взрыв укрытия не 180/90")
	return 0


## Четыре слота принимают стволы; пятый при полном поясе не встаёт и не стирает штурмовую.
func _slots(weapon: Node) -> int:
	weapon.call(&"reset_slots")
	weapon.call(&"equip_slot", &"smg")
	weapon.call(&"equip_slot", &"rifle")
	weapon.call(&"equip_slot", &"shotgun")
	if (
		not _carries(weapon, &"revolver") or not _carries(weapon, &"smg")
		or not _carries(weapon, &"rifle") or not _carries(weapon, &"shotgun")
	):
		return _bad("четвёртый слот не принял ствол")
	weapon.call(&"equip_slot", &"dmr")
	if _carries(weapon, &"dmr") or not _carries(weapon, &"rifle"):
		return _bad("полный пояс стёр или принял ствол без спроса")
	return 0


## Подбор с пола в свободный слот; при полном поясе спрашивает замену или отмену.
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
	if (
		not _carries(weapon, &"shotgun") or not _carries(weapon, &"rifle")
		or not _carries(weapon, &"revolver")
	):
		return _bad("дробовик не лёг в свободный слот рядом со штурмовой")
	dropped = weapon.call(&"take_floor_gun", &"dmr", "rr", 6)
	if dropped.get("full", false):
		return _bad("четвёртый слот не принял марксмана")
	dropped = weapon.call(&"take_floor_gun", &"sniper", "r", 2)
	if not bool(dropped.get("full", false)):
		return _bad("полный пояс молча забрал ствол")
	if not _carries(weapon, &"rifle"):
		return _bad("вопрос о замене уже стёр штурмовую")
	var pack: Dictionary = weapon.call(&"accept_swap", _index(weapon, &"rifle"))
	if String(pack.get("id", "")) != "rifle":
		return _bad("замена не отдала штурмовую")
	if (
		String(pack.get("rounds", "")) != "aaa"
		or int(pack.get("reserve", 0)) != 10 or int(pack.get("ap", 0)) != 5
	):
		return _bad("заменённая штурмовая потеряла патроны")
	if _carries(weapon, &"rifle") or not _carries(weapon, &"sniper_rifle"):
		return _bad("после замены штурмовая осталась или снайперская не встала")
	dropped = weapon.call(&"take_floor_gun", &"machine_gun", "r", 2)
	if not bool(dropped.get("full", false)):
		return _bad("после отказа пояс снова принял ствол без спроса")
	weapon.call(&"decline_gun")
	if _carries(weapon, &"machine_gun"):
		return _bad("отмена всё равно взяла пулемёт")
	return 0


## Ствол id (через live_id) лежит в одном из четырёх слотов.
func _carries(weapon: Node, id: StringName) -> bool:
	var live := Relics.live_id(id)
	return (
		weapon.get(&"slot_a") == live or weapon.get(&"slot_b") == live
		or weapon.get(&"slot_c") == live or weapon.get(&"slot_d") == live
	)


## Индекс слота ствола id: 0–2 или 3.
func _index(weapon: Node, id: StringName) -> int:
	if weapon.get(&"slot_a") == id:
		return 0
	if weapon.get(&"slot_b") == id:
		return 1
	if weapon.get(&"slot_c") == id:
		return 2
	return 3


## Старый сейв из трёх слотов читается как четыре; винтовка читается как штурмовая.
func _old(weapon: Node) -> int:
	weapon.call(
		&"apply_run",
		{
			"slot_a": &"",
			"slot_b": &"machine_gun",
			"slot_c": &"launcher",
			"active_slot": 1,
			"guns": "machine_gun:20:rr|launcher:4:aa",
			"scrap": 3,
		},
	)
	if weapon.get("slot_b") != &"machine_gun" or weapon.get("slot_c") != &"launcher":
		return _bad("три слота не читаются как четыре")
	if weapon.get("slot_d") != &"":
		return _bad("четвёртый слот старого сейва не пуст")
	weapon.call(
		&"apply_run",
		{
			"slot_a": &"revolver",
			"slot_b": &"rifle",
			"slot_c": &"",
			"active_slot": 1,
			"guns": "rifle:12:aaa|revolver:6:rrrrrr",
			"scrap": 4,
		},
	)
	if weapon.get("slot_b") != &"rifle" or StringName(weapon.call(&"active_gun")) != &"rifle":
		return _bad("старый сейв винтовки не читается как штурмовая")
	if weapon.get("slot_d") != &"":
		return _bad("четвёртый слот появился из трёх")
	return 0


## Три режима штурмовой и раскрутка пулемёта меняют shot_gap.
func _cadence(weapon: Node) -> int:
	weapon.call(&"reset_slots")
	weapon.call(&"equip_slot", &"rifle")
	weapon.set("fire_mode", &"auto")
	weapon.set("fire_single", false)
	if not is_equal_approx(float(weapon.call(&"shot_gap")), 0.12):
		return _bad("автомат штурмовой не 0.12")
	weapon.call(&"toggle_fire_mode")
	if StringName(weapon.get("fire_mode")) != &"burst":
		return _bad("после B не очередь по 4")
	weapon.call(&"toggle_fire_mode")
	if not is_equal_approx(float(weapon.call(&"shot_gap")), Config.RIFLE_SINGLE_INTERVAL):
		return _bad("одиночный режим не 0.30")
	weapon.call(&"toggle_fire_mode")
	if StringName(weapon.get("fire_mode")) != &"auto":
		return _bad("режимов штурмовой не три")
	weapon.call(&"equip_slot", &"machine_gun")
	weapon.set("_spool", 0.0)
	if not is_equal_approx(float(weapon.call(&"shot_gap")), 0.14):
		return _bad("пулемёт не начинает с 0.14")
	weapon.set("_spool", 0.5)
	if not is_equal_approx(float(weapon.call(&"shot_gap")), 0.09):
		return _bad("пулемёт после раскрутки не 0.09")
	return 0


## Сейв sniper и sniper_rifle читается как sniper_rifle; в файл пишется sniper.
func _legacy_sniper(weapon: Node) -> int:
	weapon.call(
		&"apply_run",
		{
			"slot_a": &"revolver",
			"slot_b": &"sniper",
			"active_slot": 1,
			"guns": "sniper:8:rrrr",
			"scrap": 0,
		},
	)
	if StringName(weapon.call(&"active_gun")) != &"sniper_rifle":
		return _bad("сейв sniper не стал снайперской игрока")
	if String(weapon.call(&"chamber")) != "rrrr":
		return _bad("обойма старой снайперской потерялась")
	var blob := String(weapon.call(&"guns_blob"))
	if blob.contains("sniper_rifle"):
		return _bad("сейв пишет sniper_rifle вместо sniper")
	if not blob.contains("sniper:"):
		return _bad("сейв не пишет sniper")
	weapon.call(
		&"apply_run",
		{
			"slot_a": &"revolver",
			"slot_b": &"sniper_rifle",
			"active_slot": 1,
			"guns": "sniper_rifle:8:rrrr:0:0:0:ap",
			"scrap": 0,
		},
	)
	if StringName(weapon.call(&"active_gun")) != &"sniper_rifle":
		return _bad("сейв sniper_rifle не читается")
	if StringName(weapon.get(&"wheel")) != &"ap":
		return _bad("колесо старой записи sniper_rifle потерялось")
	return 0


## Старт дробовика — обычные патроны; находка с пола тоже обычные, не AP.
func _shotgun_fmj(weapon: Node) -> int:
	weapon.call(&"close_offer")
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"shotgun")
	if String(weapon.call(&"chamber")) != "r".repeat(Config.SHOTGUN_START_TUBE):
		return _bad("старт дробовика не 10 обычных")
	var pack: Vector2i = weapon.call(&"slot_rounds", 1)
	if pack.y != Config.SHOTGUN_RESERVE:
		return _bad("запас старта дробовика не 36")
	if Relics.reserve_start(&"shotgun") != Config.SHOTGUN_RESERVE:
		return _bad("reserve_start дробовика не 36")
	weapon.call(&"reset_slots")
	weapon.call(&"take_floor_gun", &"shotgun", ".", -1)
	var idx := _index(weapon, &"shotgun")
	var loaded: Vector2i = weapon.call(&"slot_rounds", idx)
	var letters := ""
	if idx >= 0:
		var guns := String(weapon.call(&"guns_blob"))
		for piece: String in guns.split("|", false):
			if piece.begins_with("shotgun:"):
				var bits := piece.split(":")
				if bits.size() >= 3:
					letters = bits[2]
	if letters.contains("a"):
		return _bad("находка дробовика получила AP вместо обычных")
	if letters != "r".repeat(5) or loaded.x != 5:
		return _bad("находка дробовика не 5 обычных")
	return 0


## При четырёх слотах окно замены показывает четыре кнопки; accept_swap ставит ствол в слот 4.
func _swap_four(weapon: Node) -> int:
	weapon.call(&"close_offer")
	weapon.call(&"reset_slots")
	weapon.call(&"equip_slot", &"smg")
	weapon.call(&"equip_slot", &"rifle")
	weapon.call(&"equip_slot", &"shotgun")
	if String(weapon.call(&"try_take_gun", &"dmr", "rr", 6)) != "wait":
		return _bad("четыре слота не спросили замену")
	weapon.call(&"_show_prompt")
	var box: Node = weapon.get(&"_prompt_box")
	var swaps := 0
	if box != null:
		for child in box.get_children():
			if child is Button and String(child.text).begins_with("Заменить"):
				swaps += 1
	if swaps != 4:
		return _bad("окно замены не из 4 слотов")
	var pack: Dictionary = weapon.call(&"accept_swap", 3)
	if String(pack.get("id", "")) != "shotgun":
		return _bad("замена не предложила четвёртый слот")
	if weapon.get(&"slot_d") != &"dmr":
		return _bad("новый ствол не встал в слот 4")
	return 0


## Печатает ошибку и возвращает 1.
func _bad(text: String) -> int:
	push_error(text)
	return 1
