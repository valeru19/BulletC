## Сейв помнит помещение и не пускает на следующее, пока текущее не зачищено.
## Проверка, в игру не входит. Док: docs/IMPLEMENTED.md › Мир и состояния
extends SceneTree

const Flow := preload("res://scripts/runtime/flow.gd")
const UserFiles := preload("res://scripts/runtime/user_files.gd")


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
	print("SAVE bad=%d" % bad)
	if bad > 0:
		push_error("сейв помещения разошёлся")
		quit(1)
		return true
	print("SAVE_EXIT 0")
	quit(0)
	return true


func _first_next(flow: Node) -> int:
	var nodes: Array = flow.call(&"_nodes")
	if nodes.is_empty():
		return -1
	var row: Dictionary = nodes[0]
	var links: Array = row.get("next", [])
	if links.is_empty():
		return -1
	return int(links[0])
