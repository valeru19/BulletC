## Сейв помнит помещение и не пускает на следующее, пока текущее не зачищено.
## Проверка, в игру не входит. Читает flow.gd, wave_manager.gd, user_files.gd.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends SceneTree

## Подключает flow.gd.
const Flow := preload("res://scripts/runtime/flow.gd")
## Подключает user_files.gd.
const UserFiles := preload("res://scripts/runtime/user_files.gd")
## Подключает wave_manager.gd.
const WaveScript := preload("res://scripts/world/wave_manager.gd")


## Открывает операцию, пишет сейв, сверяет помещение и выход.
func _process(_delta: float) -> bool:
	var flow := Flow.new()
	root.add_child(flow)
	flow.call(&"_open_run", 11)
	flow.set(&"node_id", 0)
	flow.call(&"_mark", 0)
	var bad := 0
	if bool(flow.call(&"can_travel", 1)):
		push_error("следующее открыто, пока текущее не зачищено")
		bad += 1
	if not bool(flow.call(&"can_travel", 0)):
		push_error("незачищенное текущее нельзя войти снова")
		bad += 1
	flow.set(&"state", Flow.State.ROOM)
	flow.call(&"on_room_cleared")
	if bool(flow.call(&"can_travel", 0)):
		push_error("зачищенное текущее снова открывает бой")
		bad += 1
	var nxt := _first_next(flow)
	if nxt >= 0 and not bool(flow.call(&"can_travel", nxt)):
		push_error("после зачистки сосед закрыт")
		bad += 1
	flow.set(&"state", Flow.State.PAUSED)
	flow.set(&"_resume_state", Flow.State.ROOM)
	if String(flow.call(&"save_place")) != "room":
		push_error("пауза в бою не пишет place=room")
		bad += 1
	flow.set(&"_resume_state", Flow.State.MAP)
	if String(flow.call(&"save_place")) != "map":
		push_error("пауза на карте не пишет place=map")
		bad += 1
	flow.call(&"_write_run")
	var path := UserFiles.file("run.cfg")
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK or String(cfg.get_value("run", "place", "")) != "map":
		push_error("run.cfg без place")
		bad += 1
	var snap: Dictionary = Flow.take_run()
	if String(snap.get("place", "")) != "map" or int(snap.get("node", -2)) != 0:
		push_error("take_run потерял место")
		bad += 1
	var fight_raw: Variant = snap.get("fight", null)
	if fight_raw is Dictionary:
		push_error("сейв с карты читает fight как словарь")
		bad += 1
	bad += _fight_roundtrip()
	bad += _old_layout()
	print("SAVE bad=%d" % bad)
	if bad > 0:
		push_error("сейв помещения разошёлся")
		quit(1)
		return true
	print("SAVE_EXIT 0")
	quit(0)
	return true


## Сейв старой сетки не поднимает тела: помещение с входа.
func _old_layout() -> int:
	# Было: любая запись боя поднимает тела. Стало: lv≠LAYOUT_VER даёт пустой набор — помещение с входа.
	# Причина: новая геометрия, старый сейв не восстанавливает клетки.
	var flow := Flow.new()
	root.add_child(flow)
	flow.set("_fight_restore", { "w": 1, "lv": 1, "e": [{"k": "runner"}] })
	var pack: Dictionary = flow.call(&"take_fight")
	flow.queue_free()
	if not pack.is_empty():
		return _bad("старый layout_ver поднял геометрию")
	return 0


## Запись и чтение боя возвращают те же тела.
func _fight_roundtrip() -> int:
	var waves := Node.new()
	waves.set_script(WaveScript)
	root.add_child(waves)
	waves.set_physics_process(false)
	var src := {
		"w": 2,
		"q": ["runner", "shooter"],
		"p": [["elite"]],
		"sw": 0.4,
		"wg": 1.5,
		"pc": 1,
		"cr": 0,
		"e": [
			{"k": "runner", "x": 2.0, "z": -3.0, "y": 0.9, "r": 0.5, "hp": 7, "c": 0},
		],
		"px": 1.5,
		"pz": -2.0,
		"py": 0.9,
		"pr": 0.25,
	}
	waves.call(&"restore_fight", src, [])
	var out: Dictionary = waves.call(&"export_fight")
	waves.queue_free()
	if int(out.get("w", 0)) != 2:
		return _bad("номер пачки не поднялся")
	var queue: Array = out.get("q", [])
	if queue.size() != 2 or String(queue[0]) != "runner":
		return _bad("очередь спавна потеряна")
	var pending: Array = out.get("p", [])
	if pending.size() != 1:
		return _bad("оставшаяся пачка потеряна")
	var bodies: Array = out.get("e", [])
	if bodies.size() != 1:
		return _bad("тело боя не поднялось")
	var row: Dictionary = bodies[0]
	if String(row.get("k", "")) != "runner" or int(row.get("hp", 0)) != 7:
		return _bad("вид или здоровье тела не те")
	var text := JSON.stringify(src)
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary) or int((parsed as Dictionary).get("w", 0)) != 2:
		return _bad("fight JSON не читается")
	var with_fog := src.duplicate(true)
	with_fog["fog"] = [0, -1]
	var fog_txt := JSON.stringify(with_fog)
	var fog_parsed: Variant = JSON.parse_string(fog_txt)
	if not (fog_parsed is Dictionary) or not (fog_parsed as Dictionary).has("fog"):
		return _bad("fog в fight JSON потерян")
	var old := src.duplicate(true)
	old.erase("fog")
	if JSON.parse_string(JSON.stringify(old)) == null:
		return _bad("старый fight без fog не читается")
	return 0


## Пишет ошибку проверки и увеличивает счётчик сбоев.
func _bad(why: String) -> int:
	push_error(why)
	return 1


## Индекс первого перехода с текущего узла карты.
func _first_next(flow: Node) -> int:
	var nodes: Array = flow.call(&"_nodes")
	if nodes.is_empty():
		return -1
	var row: Dictionary = nodes[0]
	var links: Array = row.get("next", [])
	if links.is_empty():
		return -1
	return int(links[0])
