## Пачки накладываются по таймеру. Кривая помещения: линейная растёт, пиковая даёт паузы.
## Проверка, в игру не входит. Док: docs/IMPLEMENTED.md › Враги и помещения
## Док: docs/DESIGN_BIBLE.md › 7. Масштаб. Проверка, в игру не входит
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const WavesScript := preload("res://scripts/world/wave_manager.gd")
const Tension := preload("res://scripts/world/tension.gd")
const Layout := preload("res://scripts/world/room/layout.gd")


func _process(_delta: float) -> bool:
	var bad := 0
	bad += _stacked()
	if bad != 0:
		return true
	bad += _twenty_rooms()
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


## 20 помещений: тип совпадает с выбором, линейная плотнее к концу, пики с паузой.
func _twenty_rooms() -> int:
	var linear_n := 0
	var peak_n := 0
	for i: int in 20:
		var seed_n := 40 + i * 17
		var node_n := i % 8
		var layer := i % 6
		var room: StringName = Layout.ROOM_COMBAT
		if i % 7 == 0:
			room = Layout.ROOM_ELITE
		elif i % 7 == 3:
			room = Layout.ROOM_BOSS
		var curve: Dictionary = Tension.pick(seed_n, i % 3, node_n, room, layer, 6)
		var again: Dictionary = Tension.pick(seed_n, i % 3, node_n, room, layer, 6)
		if String(curve.get("kind", "")) != String(again.get("kind", "")):
			push_error("повтор кода сменил кривую помещения %d" % i)
			return 1
		var kind := StringName(String(curve.get("kind", "")))
		if Tension.always_peak(room) and kind != Tension.PEAK:
			push_error("командир или элита не на пиковой кривой")
			return 1
		if kind == Tension.LINEAR:
			linear_n += 1
			if not _linear_grows(curve):
				push_error("линейная кривая не растёт к концу помещения %d" % i)
				return 1
		elif kind == Tension.PEAK:
			peak_n += 1
			if not _peak_has_pause(curve):
				push_error("пиковая кривая без паузы в помещении %d" % i)
				return 1
		else:
			push_error("неизвестный тип кривой")
			return 1
	if linear_n < 1 or peak_n < 1:
		push_error("в 20 помещениях нет обеих кривых: linear=%d peak=%d" % [linear_n, peak_n])
		return 1
	print("PRESSURE rooms=20 linear=%d peak=%d" % [linear_n, peak_n])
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


func _fail(text: String) -> void:
	push_error(text)
	print("PRESSURE_EXIT 1")
	quit(1)
