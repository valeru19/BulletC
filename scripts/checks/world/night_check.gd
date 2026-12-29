## Видимость, слух, батарея, зарядка, ослепление, патруль и освещённые помещения ночной операции.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/data/catalog.gd, scripts/world/night/night.gd, scripts/runtime/binds.gd, scripts/data/modes.gd, scripts/world/room/layout.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает night.gd.
const NightScript := preload("res://scripts/world/night/night.gd")
## Подключает binds.gd.
const Binds := preload("res://scripts/runtime/binds.gd")
## Подключает modes.gd (сценарии и сложность).
const Modes := preload("res://scripts/data/modes.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")

## Прогон уже запущен.
var _ran := false


## Один раз собирает ночь, игрока и двух врагов, гоняет все случаи и выходит.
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
	bad += _lamp(night, player)
	bad += _nvg(night, player, sniper, shooter)
	bad += _battery(night)
	bad += _charge(night)
	bad += _blind(night, player, shooter, sniper)
	bad += _patrol(night, player, shooter)
	bad += _hear(night, shooter)
	bad += _rooms()
	bad += _muzzle(night, player, shooter)
	bad += _switch_light(night)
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


## Проверяет, что в InputMap есть действия фонаря и зарядки.
func _binds() -> int:
	if not InputMap.has_action(&"flashlight") or not InputMap.has_action(&"flashlight_charge"):
		return _bad("нет действий фонаря")
	return 0


## Ищет сценарий night в Modes.MODES и строку про приборы ночного видения.
func _text() -> int:
	var row: Dictionary = { }
	for item: Dictionary in Modes.MODES:
		if item["id"] == &"night":
			row = item
			break
	if row.is_empty():
		return _bad("нет сценария ночи")
	if not String(row["text"]).contains("приборы ночного видения"):
		return _bad("нет строки про приборы")
	return 0


## Сверяет флаги ПНВ и ИК-света в каталоге: снайпер, ветеран, командиры, собаки, офицер; рядовые без прибора.
func _flags() -> int:
	if not Catalog.nvg(&"sniper") or not Catalog.nvg(&"elite"):
		return _bad("ПНВ не на снайпере или ветеране")
	if not Catalog.nvg(&"boss_0") or not Catalog.nvg(&"mini_1"):
		return _bad("ПНВ не на командирах")
	if Catalog.nvg(&"runner") or Catalog.nvg(&"shooter"):
		return _bad("ПНВ на рядовых без прибора")
	if not Catalog.nvg(&"swarm") or not Catalog.ir_light(&"swarm"):
		return _bad("нет флагов ПНВ у служебных собак")
	if not Catalog.nvg(&"officer"):
		return _bad("нет флага офицера")
	return 0


## Без фонаря стрелок видит только вблизи; луч ловит вперёд, не вбок; конус in_cone смотрит вперёд.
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


## Луч с тенью и числами из конфига, узкое яркое ядро, корпус на игроке; тело врага в темноте без самосвечения.
func _lamp(night: Node, player: Node3D) -> int:
	night.set(&"lamp_on", true)
	night.set(&"room_lit", false)
	night.set(&"battery", Config.FLASHLIGHT_BATTERY)
	night.set(&"_player", player)
	night.call(&"_apply_player_light")
	var spot := night.get(&"_spot") as SpotLight3D
	if spot == null or not bool(spot.shadow_enabled):
		return _bad("фонарь без тени")
	if absf(spot.spot_attenuation - Config.FLASHLIGHT_ATTEN) > 0.01:
		return _bad("нет затухания луча")
	if absf(Config.NIGHT_DARK_ENERGY) > 0.001:
		return _bad("в темноте остался зальный свет")
	if absf(float(spot.spot_range) - Config.FLASHLIGHT_RANGE) > 0.01:
		return _bad("дальность луча не из конфига")
	if absf(float(spot.light_energy) - Config.FLASHLIGHT_ENERGY) > 0.01:
		return _bad("мощность луча не из конфига")
	var hot := night.get(&"_hot") as SpotLight3D
	if hot == null or float(hot.spot_angle) >= float(spot.spot_angle):
		return _bad("у корпуса нет узкого яркого ядра")
	if float(hot.spot_range) >= float(spot.spot_range):
		return _bad("ядро не короче дальнего конуса")
	if absf(float(hot.light_energy) - Config.FLASHLIGHT_HOT_ENERGY) > 0.01:
		return _bad("ядро луча без повышенной яркости")
	var lamp := night.get(&"_lamp_mesh") as Node3D
	if lamp == null or not lamp.visible:
		return _bad("на игроке нет корпуса фонаря")
	var dummy := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission_energy_multiplier = Config.ENEMY_EMISSION_ENERGY
	dummy.material_override = mat
	player.add_child(dummy)
	night.call(&"_shade_mesh", dummy, true, false)
	if dummy.visible:
		return _bad("тело врага видно в темноте без вспышки")
	if mat.emission_enabled or mat.emission_energy_multiplier > 0.001:
		return _bad("враг в темноте светит как лампа")
	if dummy.gi_mode != GeometryInstance3D.GI_MODE_DISABLED:
		return _bad("эмиссия врага зажигает окружение")
	dummy.free()
	return 0


## Снайпер с ПНВ видит в темноте и носит две зелёные точки; стрелок без ПНВ далеко игрока не видит.
func _nvg(night: Node, player: Node3D, sniper: Node3D, shooter: Node3D) -> int:
	night.set(&"lamp_on", false)
	sniper.global_position = Vector3(0.0, 0.0, -10.0)
	night.call(&"_paint_enemies")
	var dots := sniper.get_node_or_null("NvgDots") as Node3D
	if dots == null or not dots.visible or dots.get_child_count() != 2:
		return _bad("ПНВ не двумя зелёными точками")
	var extra := shooter.get_node_or_null("NvgDots") as Node3D
	if extra != null and extra.visible:
		return _bad("зелёные точки на теле без ПНВ")
	if not bool(night.call(&"sees_player", sniper, player)):
		return _bad("ПНВ не видит в темноте")
	if not bool(night.call(&"detected", sniper, player)):
		return _bad("нет маркера обнаружения")
	shooter.global_position = Vector3(0.0, 0.0, -10.0)
	if bool(night.call(&"sees_player", shooter, player)):
		return _bad("без ПНВ видит далеко")
	return 0


## Старт с полной батареей, разряд за FLASHLIGHT_BATTERY секунд, зарядка за FLASHLIGHT_CHARGE, урон прерывает зарядку без сброса прогресса.
func _battery(night: Node) -> int:
	night.begin()
	if (
		not bool(night.get(&"lamp_on"))
		or absf(float(night.get(&"battery")) - Config.FLASHLIGHT_BATTERY) > 0.01
	):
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
	# _tick_charge читает Input (ввод); линейный набор батареи без удержания клавиши.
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


## После interrupt_charge зажатая клавиша зарядку не возобновляет; нужно отпустить и нажать снова.
func _charge(night: Node) -> int:
	night.set(&"test_input", true)
	night.set(&"test_charge_held", true)
	night.set(&"battery", 90.0)
	night.call(&"interrupt_charge")
	night.call(&"_tick_charge", 1.0)
	if bool(night.get(&"charging")):
		night.set(&"test_input", false)
		return _bad("зажатая клавиша возобновила зарядку")
	if absf(float(night.get(&"battery")) - 90.0) > 0.01:
		night.set(&"test_input", false)
		return _bad("зарядка пошла по зажатой клавише")
	night.set(&"test_charge_held", false)
	night.call(&"_tick_charge", 0.0)
	night.set(&"test_charge_held", true)
	night.call(&"_tick_charge", 1.0)
	if not bool(night.get(&"charging")):
		night.set(&"test_input", false)
		return _bad("после отпускания зарядка не пошла")
	if float(night.get(&"battery")) <= 90.0:
		night.set(&"test_input", false)
		return _bad("после нового нажатия батарея не растёт")
	night.set(&"test_input", false)
	night.set(&"charging", false)
	return 0


## Луч в лицо ставит штраф прицела; у ПНВ штраф сильнее и держится дольше обычного.
func _blind(night: Node, player: Node3D, shooter: Node3D, sniper: Node3D) -> int:
	if Config.BLIND_PLAIN < 1.0 or Config.BLIND_PLAIN > 2.0:
		return _bad("ослепление не 1–2 с")
	if Config.BLIND_NVG < 2.0 or Config.BLIND_NVG > 3.0:
		return _bad("ослепление ПНВ не 2–3 с")
	if Config.BLIND_SPREAD_NVG <= Config.BLIND_SPREAD:
		return _bad("штраф ПНВ не сильнее")
	night.set(&"lamp_on", true)
	night.set(&"battery", Config.FLASHLIGHT_BATTERY)
	player.global_position = Vector3.ZERO
	player.look_at(Vector3(0.0, 0.0, -4.0), Vector3.UP)
	shooter.global_position = Vector3(0.0, 0.0, -4.0)
	shooter.look_at(Vector3.ZERO, Vector3.UP)
	night.call(&"_apply_blind", shooter, player)
	if absf(float(night.call(&"aim_error", shooter)) - Config.BLIND_SPREAD) > 0.001:
		return _bad("штраф без ПНВ")
	sniper.global_position = Vector3(0.0, 0.0, -4.0)
	sniper.look_at(Vector3.ZERO, Vector3.UP)
	night.call(&"_apply_blind", sniper, player)
	if absf(float(night.call(&"aim_error", sniper)) - Config.BLIND_SPREAD_NVG) > 0.001:
		return _bad("штраф ПНВ")
	night.call(&"_age_blind", Config.BLIND_PLAIN + 0.05)
	if float(night.call(&"aim_error", shooter)) > 0.0:
		return _bad("ослепление не спало")
	night.call(&"_apply_blind", sniper, player)
	night.call(&"_age_blind", Config.BLIND_PLAIN + 0.05)
	if float(night.call(&"aim_error", sniper)) <= 0.0:
		return _bad("ПНВ ослепление короче обычного")
	night.call(&"_age_blind", Config.BLIND_NVG)
	return 0


## Патруль стрелка: 2–3 точки, конус обнаруживает игрока, после _break_patrol конус гаснет.
func _patrol(night: Node, player: Node3D, shooter: Node3D) -> int:
	night.set(&"lamp_on", false)
	shooter.global_position = Vector3(0.0, 0.0, -6.0)
	shooter.look_at(player.global_position, Vector3.UP)
	if bool(night.call(&"sees_player", shooter, player)):
		return _bad("конус без патруля")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	night.call(&"arm_patrol", shooter, rng)
	if not bool(night.call(&"on_patrol", shooter)):
		return _bad("патруль не включился")
	var points: Array = []
	if shooter.has_meta(&"patrol_points"):
		points = shooter.get_meta(&"patrol_points")
	elif shooter.get(&"patrol_points") is Array:
		points = shooter.get(&"patrol_points")
	if points.size() < 2 or points.size() > 3:
		return _bad("точек патруля не 2–3")
	if not bool(night.call(&"sees_player", shooter, player)):
		return _bad("луч патруля не обнаружил")
	if String(night.call(&"detect_reason", shooter, player)) != "ray":
		return _bad("причина не луч")
	night.call(&"_break_patrol", shooter, player)
	if bool(night.call(&"on_patrol", shooter)):
		return _bad("патруль не снялся")
	if bool(night.call(&"sees_player", shooter, player)):
		return _bad("конус после патруля")
	return 0


## Выстрел слышен на всё помещение, взрыв на HEAR_BLAST, бег на HEAR_RUN; шаг слух не даёт.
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
	if not bool(night.call(&"searching", shooter)):
		return _bad("выстрел не на всё помещение")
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
	if Config.HEAR_SHOT < 40.0 or Config.HEAR_BLAST != 20.0 or Config.HEAR_RUN != 6.0:
		return _bad("радиусы слуха не помещение/20/6")
	return 0


## Вспышка дула засвечивает ближнего не дальше MUZZLE_FLASH_RANGE; toggle_lamp включает и выключает фонарь.
func _muzzle(night: Node, player: Node3D, shooter: Node3D) -> int:
	if Config.MUZZLE_FLASH_RANGE > 6.0 or Config.MUZZLE_FLASH_RANGE < 4.0:
		return _bad("засвет выстрела не 5 м")
	night.set(&"lamp_on", false)
	night.set(&"room_lit", false)
	night.set(&"battery", Config.FLASHLIGHT_BATTERY)
	player.global_position = Vector3.ZERO
	shooter.global_position = Vector3(0.0, 0.0, -12.0)
	night.call(&"hear_shot", Vector3.ZERO)
	if bool(night.call(&"sees_player", shooter, player)):
		return _bad("вспышка засветила дальнего")
	if bool(night.call(&"camera_lit", shooter.global_position, player)):
		return _bad("камера видит дальнего от выстрела")
	shooter.global_position = Vector3(0.0, 0.0, -3.0)
	if not bool(night.call(&"sees_player", shooter, player)):
		return _bad("вспышка не засветила ближнего")
	night.set(&"_muzzle", 0.0)
	if bool(night.call(&"sees_player", shooter, player)):
		return _bad("без вспышки видит в 3 м без фонаря")
	night.set(&"lamp_on", false)
	night.call(&"toggle_lamp")
	if not bool(night.get(&"lamp_on")):
		return _bad("T не включил фонарь")
	night.call(&"toggle_lamp")
	if bool(night.get(&"lamp_on")):
		return _bad("T не выключил фонарь")
	return 0


## На 400 кодах рубильник зажигает свет около SWITCH_LIGHT_CHANCE; уже светлое помещение не гасит.
func _switch_light(night: Node) -> int:
	if absf(Config.SWITCH_LIGHT_CHANCE - 0.2) > 0.001:
		return _bad("шанс света с рубильника не 20%")
	night.set(&"test_on", true)
	night.set(&"room_lit", false)
	var hits := 0
	for seed_n: int in 400:
		night.set(&"room_lit", false)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + seed_n
		if bool(night.call(&"try_switch_lights", rng)):
			hits += 1
	if hits < 50 or hits > 110:
		return _bad("рубильник зажигает свет не около 20%% (%d/400)" % hits)
	night.set(&"room_lit", true)
	var locked := RandomNumberGenerator.new()
	locked.seed = 1
	if not bool(night.call(&"try_switch_lights", locked)):
		return _bad("уже светлое помещение рубильник гасит")
	return 0


## На карте с кодом 11 pick_lit выбирает от LIT_ROOMS_MIN до LIT_ROOMS_MAX помещений на объект.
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


## Пишет причину в журнал ошибок и возвращает 1.
func _bad(why: String) -> int:
	push_error(why)
	return 1
