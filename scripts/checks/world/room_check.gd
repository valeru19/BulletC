## Дымовая проверка: карта, первая стычка, двери после зачистки, переход дальше.
## Проверка, в игру не входит. Зовётся без окна. Читает scenes/main.tscn, scripts/runtime/scene_context.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Служебное поле стенда проверки.
var _frames: int = 0
## Ход операции стенда.
var _flow: Node


## По кадрам ищет старые адреса, грузит сцену, открывает операцию 42, входит в комнату, проверяет бой и двери.
func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 1:
		var leftover := _old_run_calls()
		if leftover > 0:
			quit(1)
			return true
		change_scene_to_file("res://scenes/main.tscn")
		return false
	if current_scene == null:
		return false
	if _flow == null:
		_flow = current_scene.get_node_or_null("Flow")
		return false
	if _frames == 6:
		_flow.call(&"_open_run", 42)
		if not bool(_flow.call(&"change", _flow.State.MAP)):
			push_error("из меню не открылась карта")
			quit(1)
		return false
	if _frames == 8:
		if not bool(_flow.call(&"travel", 0)):
			push_error("с карты не вошли в первую комнату")
			quit(1)
		return false
	if _frames == 20:
		_check_fight()
		return false
	if _frames == 22:
		_check_doors()
		return false
	if _frames > 40:
		push_error("проверка комнаты зависла")
		quit(1)
	return false


## В первой комнате не меньше 4 укрытий, состояние ROOM, бой начался; затем вызывает room_cleared.
func _check_fight() -> void:
	var state := int(_flow.get("state"))
	var covers := get_nodes_in_group(&"covers").size()
	var waves := get_first_node_in_group(&"waves")
	var left := 0 if waves == null else int(waves.call(&"remaining"))
	print("ROOM state=%d covers=%d left=%d" % [state, covers, left])
	if covers < 4:
		push_error("в комнате мало укрытий")
		quit(1)
		return
	if state != int(_flow.State.ROOM):
		push_error("первая комната не боевая")
		quit(1)
		return
	if left <= 0 and get_nodes_in_group(&"enemies").is_empty():
		push_error("бой не начался")
		quit(1)
		return
	var run = null if SceneContext.current == null else SceneContext.current.room_run
	if run != null:
		run.room_cleared()


## После зачистки состояние CLEARED, двери на месте, награда кроме узла 0, первая дверь ведёт дальше.
func _check_doors() -> void:
	var doors := get_nodes_in_group(&"doors")
	print("DOORS %d state=%d" % [doors.size(), int(_flow.get("state"))])
	if int(_flow.get("state")) != int(_flow.State.CLEARED):
		push_error("после зачистки нет выбора пути")
		quit(1)
		return
	if doors.is_empty():
		push_error("двери не появились")
		quit(1)
		return
	var goods := get_nodes_in_group(&"goods").size()
	print("GOODS %d node=%d" % [goods, int(_flow.get(&"node_id"))])
	if int(_flow.get(&"node_id")) != 0 and goods < 1:
		push_error("после боя нет награды")
		quit(1)
		return
	var target := int(doors[0].get("target_id"))
	if not bool(_flow.call(&"travel", target)):
		push_error("дверь не ведёт в следующую комнату")
		quit(1)
		return
	print(
		"NEXT state=%d covers=%d goods=%d" % [
			int(_flow.get("state")),
			get_nodes_in_group(&"covers").size(),
			get_nodes_in_group(&"goods").size(),
		]
	)
	print("ROOM_EXIT 0")
	quit(0)


## Ищет в игровых скриптах старые has_method помещения и возвращает число совпадений.
func _old_run_calls() -> int:
	var needles := PackedStringArray([
		"has_method(&\"enter_room\")",
		"has_method(&\"room_layout\")",
		"has_method(&\"pull_switch\")",
		"has_method(&\"room_cleared\")",
	])
	return _scan_dir("res://scripts", needles)


## Обходит .gd вне папки проверок и считает вхождения игл, каждое совпадение пишет в журнал.
func _scan_dir(path: String, needles: PackedStringArray) -> int:
	var hits := 0
	var dir := DirAccess.open(path)
	if dir == null:
		return 0
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var child := path.path_join(name)
		if dir.current_is_dir():
			if name != "checks":
				hits += _scan_dir(child, needles)
		elif name.ends_with(".gd"):
			var body := FileAccess.get_file_as_string(child)
			for needle: String in needles:
				if body.contains(needle):
					hits += 1
					push_error("старый адрес помещения %s in %s" % [needle, child])
		name = dir.get_next()
	return hits
