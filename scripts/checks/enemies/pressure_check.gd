## Пачки накладываются по таймеру; линейная кривая плотнее к концу, пиковая даёт паузы.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, wave_manager.gd, tension.gd, layout.gd.
## Док: docs/IMPLEMENTED.md › Враги и помещения.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает wave_manager.gd.
const WavesScript := preload("res://scripts/world/wave_manager.gd")
## Подключает tension.gd (напряжение помещения).
const Tension := preload("res://scripts/world/tension.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")


## Сначала наложение пачек, затем 40 кодов кривых; при ошибке выходит с кодом 1.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _stacked()
	if bad != 0:
		return true
	bad += _forty_codes()
	if bad != 0:
		_fail("кривая помещения разошлась")
		return true
	print("PRESSURE_EXIT 0")
	quit(0)
	return true


## Две пачки: вторая ложится на живых после паузы линейной кривой.
func _stacked() -> int:
	var waves := Node.new()
	waves.set_script(WavesScript)
	root.add_child(waves)
	waves.set_physics_process(false)
	waves.call(&"fight_waves", [["runner"], ["runner"]], [Vector3.ZERO])
	waves.call(&"_physics_process", 0.4)
	var before := int(waves.call(&"remaining"))
	var pending_before := int(waves.get("_pending_waves").size())
	if before < 1 or pending_before != 1:
		_fail(
			"первая волна не вышла отдельно, живых %d, в очереди волн %d" % [before, pending_before]
		)
		return 1
	waves.call(&"_physics_process", Config.WAVE_PERIOD)
	var pending_after := int(waves.get("_pending_waves").size())
	var queued := int(waves.get("_queue").size())
	var alive := int(waves.get("_alive"))
	if pending_after != 0 or queued < 1 or alive < 1:
		_fail(
			"вторая волна не легла на живых: очередь %d живые %d хвост %d"
			% [queued, alive, pending_after]
		)
		return 1
	print("PRESSURE stacked alive=%d queued=%d" % [alive, queued])
	for node in get_nodes_in_group(&"enemies"):
		node.free()
	waves.free()
	return 0


## 40 кодов: пики 35–45% обычных боевых комнат. Элита и командиры в счёт не входят.
func _forty_codes() -> int:
	var ordinary := 0
	var peak_n := 0
	var linear_n := 0
	for seed_n: int in range(1, 41):
		for node_n: int in 6:
			var layer := node_n
			var combat: Dictionary = Tension.pick(seed_n, seed_n % 3, node_n, Layout.ROOM_COMBAT, layer, 6)
			var again: Dictionary = Tension.pick(seed_n, seed_n % 3, node_n, Layout.ROOM_COMBAT, layer, 6)
			if String(combat.get("kind", "")) != String(again.get("kind", "")):
				push_error("повтор кода сменил кривую seed=%d node=%d" % [seed_n, node_n])
				return 1
			ordinary += 1
			var kind := StringName(String(combat.get("kind", "")))
			if kind == Tension.LINEAR:
				linear_n += 1
				if not _linear_grows(combat):
					push_error("линейная кривая не растёт seed=%d node=%d" % [seed_n, node_n])
					return 1
			elif kind == Tension.PEAK:
				peak_n += 1
				if not _peak_has_pause(combat):
					push_error("пиковая кривая без паузы seed=%d node=%d" % [seed_n, node_n])
					return 1
			else:
				push_error("неизвестный тип кривой")
				return 1
			for room: StringName in [Layout.ROOM_ELITE, Layout.ROOM_MINIBOSS, Layout.ROOM_BOSS]:
				var special: Dictionary = Tension.pick(seed_n, seed_n % 3, node_n, room, layer, 6)
				if StringName(String(special.get("kind", ""))) != Tension.LINEAR:
					push_error("элита или командир не на линейной кривой")
					return 1
	if ordinary <= 0:
		push_error("нет обычных боевых комнат")
		return 1
	var share := float(peak_n) / float(ordinary)
	print("PRESSURE codes=40 ordinary=%d linear=%d peak=%d share=%.3f" % [ordinary, linear_n, peak_n, share])
	if share < 0.35 or share > 0.45:
		push_error("доля пиков обычных комнат %.3f вне 0,35–0,45" % share)
		return 1
	if linear_n < 1 or peak_n < 1:
		push_error("нет обеих кривых: linear=%d peak=%d" % [linear_n, peak_n])
		return 1
	return 0


## Линейная: последняя пауза короче первой.
func _linear_grows(curve: Dictionary) -> bool:
	var first := Tension.gap_after(curve, 1, 5, 1)
	var last := Tension.gap_after(curve, 5, 5, 5)
	return last < first - 0.05


## Пики: после натиска пауза длиннее рывка.
func _peak_has_pause(curve: Dictionary) -> bool:
	var burst := int(curve.get("burst", 2))
	if not Tension.pause_next(curve, burst):
		return false
	var rush := Tension.gap_after(curve, 1, 6, 1)
	var pause := Tension.gap_after(curve, burst, 6, burst)
	return pause > rush + 0.5


## Печатает ошибку и выходит с кодом 1.
func _fail(text: String) -> void:
	push_error(text)
	print("PRESSURE_EXIT 1")
	quit(1)
