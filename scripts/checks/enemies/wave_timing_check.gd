## Ритм пачек: линейная кривая плотнее к концу, пиковая идёт рывками с паузой.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, tension.gd, layout.gd, wave_manager.gd.
## Док: docs/IMPLEMENTED.md › Враги и помещения.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает tension.gd (напряжение помещения).
const Tension := preload("res://scripts/world/tension.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает wave_manager.gd.
const WavesScript := preload("res://scripts/world/wave_manager.gd")


## Гоняет линейную кривую, пиковые рывки и живую паузу менеджера волн.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _linear_denser()
	bad += _peak_bursts()
	bad += _live_peak_pause()
	print("WAVE_TIMING bad=%d" % bad)
	if bad != 0:
		push_error("ритм пачек разошёлся")
		print("WAVE_TIMING_EXIT 1")
		quit(1)
		return true
	print("WAVE_TIMING_EXIT 0")
	quit(0)
	return true


## Линейная: интервал от 8,0 до 5,0 с, без пауз пиковой кривой.
func _linear_denser() -> int:
	var curve: Dictionary = Tension.fallback()
	for seed_n: int in range(1, 41):
		var picked: Dictionary = Tension.pick(seed_n, 0, 1, Layout.ROOM_COMBAT, 0, 6)
		if StringName(String(picked.get("kind", ""))) == Tension.LINEAR:
			curve = picked
			break
	if StringName(String(curve.get("kind", ""))) != Tension.LINEAR:
		push_error("нет линейной кривой обычной комнаты")
		return 1
	var elite: Dictionary = Tension.pick(3, 0, 2, Layout.ROOM_ELITE, 0, 6)
	if StringName(String(elite.get("kind", ""))) != Tension.LINEAR:
		push_error("элита не линейная")
		return 1
	var gaps: Array[float] = []
	for done: int in range(1, 6):
		if Tension.pause_next(curve, done):
			push_error("линейная кривая дала паузу пиков")
			return 1
		gaps.append(Tension.gap_after(curve, done, 5, done))
	for i: int in range(1, gaps.size()):
		if gaps[i] > gaps[i - 1] + 0.001:
			push_error("линейная пауза выросла: %.2f после %.2f" % [gaps[i], gaps[i - 1]])
			return 1
	if absf(gaps[0] - Config.WAVE_PERIOD) > 0.05:
		push_error("линейный старт не 8,0 с: %.2f" % gaps[0])
		return 1
	if absf(gaps[gaps.size() - 1] - Config.CURVE_LINEAR_GAP_END) > 0.05:
		push_error("линейный конец не 5,0 с: %.2f" % gaps[gaps.size() - 1])
		return 1
	print("WAVE_TIMING linear gaps=%s" % str(gaps))
	return 0


## Пики: 2–3 коротких рывка, затем пауза длиннее рывка.
func _peak_bursts() -> int:
	var curve: Dictionary = { }
	for seed_n: int in range(1, 41):
		var picked: Dictionary = Tension.pick(seed_n, 0, 2, Layout.ROOM_COMBAT, 0, 6)
		if StringName(String(picked.get("kind", ""))) == Tension.PEAK:
			curve = picked
			break
	if curve.is_empty() or StringName(String(curve.get("kind", ""))) != Tension.PEAK:
		push_error("нет пиковой кривой обычной комнаты")
		return 1
	var burst := int(curve.get("burst", 0))
	if burst < Config.CURVE_PEAK_BURST_MIN or burst > Config.CURVE_PEAK_BURST_MAX:
		push_error("натиск не 2–3 пачки: %d" % burst)
		return 1
	var rush := Tension.gap_after(curve, 1, 8, 1)
	var pause := Tension.gap_after(curve, burst, 8, burst)
	if rush > Config.CURVE_PEAK_BURST_GAP + 0.01:
		push_error("рывок пиков длиннее короткой паузы")
		return 1
	if pause <= rush + 0.5:
		push_error("пауза пиков не длиннее рывка")
		return 1
	print("WAVE_TIMING peak burst=%d rush=%.2f pause=%.2f" % [burst, rush, pause])
	return 0


## Живой менеджер: после натиска встаёт пауза, появления нет.
func _live_peak_pause() -> int:
	var waves := Node.new()
	waves.set_script(WavesScript)
	root.add_child(waves)
	waves.set_physics_process(false)
	var plan: Array = [["runner"], ["runner"], ["runner"], ["runner"], ["runner"]]
	waves.call(&"fight_waves", plan, [Vector3.ZERO])
	waves.set(
		"curve",
		{
			"kind": Tension.PEAK,
			"progress": 0.0,
			"pause": 4.0,
			"burst": 2,
			"gap0": Config.WAVE_PERIOD,
			"gap1": Config.CURVE_LINEAR_GAP_END,
		},
	)
	waves.set("_in_burst", 1)
	waves.call(&"_physics_process", 0.4)
	waves.call(&"_physics_process", Config.CURVE_PEAK_BURST_GAP)
	waves.call(&"_physics_process", 0.6)
	var pending_mid := int(waves.get("_pending_waves").size())
	if pending_mid != 3:
		_free_waves(waves)
		push_error("вторая пачка пиков не вышла, хвост %d" % pending_mid)
		return 1
	waves.call(&"_physics_process", 0.05)
	if waves.get("tension_pause") != true:
		_free_waves(waves)
		push_error("после натиска нет паузы")
		return 1
	var pending_pause := int(waves.get("_pending_waves").size())
	waves.call(&"_physics_process", 1.0)
	if int(waves.get("_pending_waves").size()) != pending_pause:
		_free_waves(waves)
		push_error("во время паузы вышла пачка")
		return 1
	print("WAVE_TIMING live pause pending=%d" % pending_pause)
	_free_waves(waves)
	return 0


## Удаляет тела группы enemies и узел менеджера волн.
func _free_waves(waves: Node) -> void:
	for node in get_nodes_in_group(&"enemies"):
		node.free()
	waves.free()
