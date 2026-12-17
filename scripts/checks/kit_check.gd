## Выбор стартового набора не должен удалять кнопку внутри её сигнала.
## Док: docs/IMPLEMENTED.md › Навигация. Проверка, в игру не входит
extends SceneTree

var _step: int = 0


func _init() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene


func _process(_delta: float) -> bool:
	_step += 1
	var flow: Node = get_first_node_in_group(&"flow")
	var shell: Node = get_first_node_in_group(&"shell")
	var board: Node = get_first_node_in_group(&"loadout")
	if flow == null or shell == null or board == null:
		push_error("сцена не собралась")
		quit(1)
		return true
	if _step == 1:
		flow.set(&"pending_seed", 4)
		flow.call(&"boot")
		return false
	if _step == 2:
		shell.call(&"_pick_kit", 0)
		return false
	var chosen := bool(board.get(&"kit_chosen"))
	print("KIT chosen=%s" % chosen)
	current_scene.free()
	if not chosen:
		quit(1)
		return true
	print("KIT_EXIT 0")
	quit(0)
	return true
