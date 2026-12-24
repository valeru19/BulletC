## Пачки накладываются по таймеру. Тело первой группы ещё живо, когда выходит следующая.
## Проверка, в игру не входит. Док: docs/IMPLEMENTED.md › Враги и помещения
## Док: docs/DESIGN_BIBLE.md › 7. Масштаб. Проверка, в игру не входит
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const WavesScript := preload("res://scripts/world/wave_manager.gd")


func _process(_delta: float) -> bool:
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
		return true
	waves.call(&"_physics_process", Config.WAVE_PERIOD)
	var pending_after := int(waves.get("_pending_waves").size())
	var queued := int(waves.get("_queue").size())
	var alive := int(waves.get("_alive"))
	if pending_after != 0 or queued < 1 or alive < 1:
		_fail(
			"вторая волна не легла на живых: очередь %d живые %d хвост %d"
			% [queued, alive, pending_after]
		)
		return true
	print("PRESSURE stacked alive=%d queued=%d" % [alive, queued])
	print("PRESSURE_EXIT 0")
	for node in get_nodes_in_group(&"enemies"):
		node.free()
	waves.free()
	quit(0)
	return true


func _fail(text: String) -> void:
	push_error(text)
	print("PRESSURE_EXIT 1")
	quit(1)
