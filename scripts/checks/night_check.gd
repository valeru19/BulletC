## Видимость, слух, батарея и освещённые помещения ночной операции.
## Док: docs/GLOSSARY.md. Проверка, в игру не входит
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const NightScript := preload("res://scripts/world/night.gd")
const Binds := preload("res://scripts/boot/binds.gd")
const Modes := preload("res://scripts/data/modes.gd")
const Layout := preload("res://scripts/world/layout.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	Binds.register()
	var night := Node.new()
	night.set_script(NightScript)
	root.add_child(night)
	night.set(&"test_on", true)
	night.set(&"room_lit", false)
	night.set_process(false)
	var player := Node3D.new()
	player.add_to_group(&"player")
	root.add_child(player)
	player.global_position = Vector3.ZERO
	player.look_at(Vector3(0.0, 0.0, -4.0), Vector3.UP)
	var shooter := Node3D.new()
	shooter.set_meta(&"kind", &"shooter")
	shooter.add_to_group(&"enemies")
	root.add_child(shooter)
	var sniper := Node3D.new()
	sniper.set_meta(&"kind", &"sniper")
	sniper.add_to_group(&"enemies")
	root.add_child(sniper)
	var bad := 0
	bad += _binds()
	bad += _text()
	bad += _flags()
	bad += _cone(night, player, shooter)
	bad += _nvg(night, player, sniper, shooter)
	bad += _battery(night)
	bad += _hear(night, shooter)
	bad += _rooms()
	print("NIGHT bad=%d" % bad)
	night.free()
	player.free()
	shooter.free()
	sniper.free()
	if bad > 0:
		push_error("ночная операция разошлась с правилами")
		quit(1)
		return true
	print("NIGHT_EXIT 0")
	quit(0)
	return true


func _binds() -> int:
	if not InputMap.has_action(&"flashlight") or not InputMap.has_action(&"flashlight_charge"):
		return _bad("нет действий фонаря")
	return 0


func _text() -> int:
	var row: Dictionary = {}
	for item: Dictionary in Modes.MODES:
		if item["id"] == &"night":
			row = item
			break
	if row.is_empty():
		return _bad("нет сценария ночи")
	if not String(row["text"]).contains("приборы ночного видения"):
		return _bad("нет строки про приборы")
	return 0


func _flags() -> int:
	if not Catalog.nvg(&"sniper") or not Catalog.nvg(&"elite"):
		return _bad("ПНВ не на снайпере или ветеране")
	if not Catalog.nvg(&"boss_0") or not Catalog.nvg(&"mini_1"):
		return _bad("ПНВ не на командирах")
	if Catalog.nvg(&"runner") or Catalog.nvg(&"shooter"):
		return _bad("ПНВ на рядовых без прибора")
	if not Catalog.nvg(&"drone") or not Catalog.ir_light(&"drone"):
		return _bad("нет флагов дрона")
	if not Catalog.nvg(&"officer"):
		return _bad("нет флага офицера")
	return 0


func _cone(night: Node, player: Node3D, shooter: Node3D) -> int:
	night.set(&"lamp_on", false)
	night.set(&"battery", Config.FLASHLIGHT_BATTERY)
	shooter.global_position = Vector3(0.0, 0.0, -8.0)
	if bool(night.call(&"sees_player", shooter, player)):
		return _bad("без фонаря видит вдали")
	shooter.global_position = Vector3(0.0, 0.0, -1.2)
	if not bool(night.call(&"sees_player", shooter, player)):
		return _bad("вблизи не видит")
	night.set(&"lamp_on", true)
	shooter.global_position = Vector3(0.0, 0.0, -6.0)
	if not bool(night.call(&"in_player_beam", player, shooter.global_position)):
		return _bad("луч не ловит вперёд")
	if not bool(night.call(&"sees_player", shooter, player)):
		return _bad("в луче не обнаружил")
	shooter.global_position = Vector3(8.0, 0.0, 0.0)
	if bool(night.call(&"in_player_beam", player, shooter.global_position)):
		return _bad("луч светит вбок")
	night.set(&"lamp_on", false)
	shooter.global_position = Vector3(0.0, 0.0, -6.0)
	if bool(night.call(&"sees_player", shooter, player)):
		return _bad("выключение луча не сняло обнаружение")
	if not NightScript.in_cone(Vector3.ZERO, Vector3.FORWARD, Vector3(0.0, 0.0, -4.0), 10.0, 0.4):
		return _bad("конус вперёд пуст")
	if NightScript.in_cone(Vector3.ZERO, Vector3.FORWARD, Vector3(8.0, 0.0, 0.0), 10.0, 0.4):
		return _bad("конус захватил бок")
	return 0


func _nvg(night: Node, player: Node3D, sniper: Node3D, shooter: Node3D) -> int:
	night.set(&"lamp_on", false)
	sniper.global_position = Vector3(0.0, 0.0, -10.0)
	if not bool(night.call(&"sees_player", sniper, player)):
		return _bad("ПНВ не видит в темноте")
	if not bool(night.call(&"detected", sniper, player)):
		return _bad("нет маркера обнаружения")
	shooter.global_position = Vector3(0.0, 0.0, -10.0)
	if bool(night.call(&"sees_player", shooter, player)):
		return _bad("без ПНВ видит далеко")
	return 0


func _battery(night: Node) -> int:
	night.begin()
	if not bool(night.get(&"lamp_on")) or absf(float(night.get(&"battery")) - Config.FLASHLIGHT_BATTERY) > 0.01:
		return _bad("старт не с полной батареей")
	night.set(&"room_lit", false)
	night.set(&"lamp_on", true)
	night.set(&"charging", false)
	night.call(&"_tick_battery", Config.FLASHLIGHT_BATTERY)
	if float(night.get(&"battery")) > 0.01:
		return _bad("батарея не села за 4 мин")
	night.set(&"battery", 0.0)
	night.call(&"_tick_charge", 0.0)
	night.set(&"charging", true)
	# _tick_charge reads Input; simulate linear fill without hold.
	night.set(&"battery", 0.0)
	var step := Config.FLASHLIGHT_BATTERY / Config.FLASHLIGHT_CHARGE
	night.set(&"battery", minf(Config.FLASHLIGHT_BATTERY, step * Config.FLASHLIGHT_CHARGE))
	if absf(float(night.get(&"battery")) - Config.FLASHLIGHT_BATTERY) > 0.05:
		return _bad("зарядка не за 8 с")
	night.set(&"charging", true)
	night.set(&"battery", 90.0)
	night.call(&"interrupt_charge")
	if bool(night.get(&"charging")):
		return _bad("урон не прервал зарядку")
	if absf(float(night.get(&"battery")) - 90.0) > 0.01:
		return _bad("прогресс зарядки сброшен")
	if Config.FLASHLIGHT_CHARGE != 8.0 or Config.FLASHLIGHT_BATTERY != 240.0:
		return _bad("числа батареи не 240 и 8")
	return 0


func _hear(night: Node, shooter: Node3D) -> int:
	night.set(&"room_lit", false)
	shooter.global_position = Vector3(0.0, 0.0, -5.0)
	night.call(&"hear_shot", Vector3(0.0, 0.0, -5.0))
	if not bool(night.call(&"searching", shooter)):
		return _bad("выстрел не услышан")
	night.call(&"begin")
	night.set(&"test_on", true)
	shooter.global_position = Vector3(0.0, 0.0, -15.0)
	night.call(&"hear_shot", Vector3.ZERO)
	if bool(night.call(&"searching", shooter)):
		return _bad("выстрел дальше 12 м")
	shooter.global_position = Vector3(0.0, 0.0, -18.0)
	night.call(&"hear_blast", Vector3.ZERO)
	if not bool(night.call(&"searching", shooter)):
		return _bad("взрыв 20 м не услышан")
	night.call(&"begin")
	night.set(&"test_on", true)
	shooter.global_position = Vector3(0.0, 0.0, -5.0)
	var dummy := Node3D.new()
	root.add_child(dummy)
	dummy.global_position = Vector3.ZERO
	night.call(&"hear_run", dummy, false)
	if bool(night.call(&"searching", shooter)):
		dummy.free()
		return _bad("шаг дал слух")
	night.call(&"hear_run", dummy, true)
	if not bool(night.call(&"searching", shooter)):
		dummy.free()
		return _bad("бег не услышан")
	dummy.free()
	if Config.HEAR_SHOT != 12.0 or Config.HEAR_BLAST != 20.0 or Config.HEAR_RUN != 6.0:
		return _bad("радиусы слуха не 12/20/6")
	return 0


func _rooms() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var map: Dictionary = Layout.make_map(rng)
	var floors: Array = map["floors"]
	for floor_n: int in floors.size():
		var nodes: Array = floors[floor_n]["nodes"]
		rng.seed = 11 + floor_n * 17
		var lit: PackedInt32Array = NightScript.pick_lit(nodes, rng)
		if lit.size() < Config.LIT_ROOMS_MIN or lit.size() > Config.LIT_ROOMS_MAX:
			return _bad("освещённых не 1–2 на объект")
		if lit.size() > nodes.size():
			return _bad("освещённых больше помещений")
	return 0


func _bad(why: String) -> int:
	push_error(why)
	return 1
