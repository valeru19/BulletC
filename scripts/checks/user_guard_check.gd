## Проверки не меняют результаты игрока. Пишут во временную папку.
## Док: docs/IMPLEMENTED.md › Мир и состояния. Проверка, в игру не входит
## Путеводитель: docs/CODE_GUIDE.md.
extends SceneTree

const UserFiles := preload("res://scripts/runtime/user_files.gd")
const FlowStore := preload("res://scripts/runtime/flow_store.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var before := UserFiles.real_records_hash()
	var store := Node.new()
	store.set_script(FlowStore)
	root.add_child(store)
	store.set(&"mode", &"operation")
	store.set(&"difficulty", &"normal")
	store.set(&"kills", 3)
	store.set(&"victory", true)
	store.set(&"seed_value", 42)
	store.call(&"_write_record")
	store.call(&"_write_run")
	var after := UserFiles.real_records_hash()
	var bad := 0
	if after != before:
		push_error("проверка изменила records.cfg игрока")
		bad += 1
	if not FileAccess.file_exists(UserFiles.file("run.cfg")):
		push_error("сейв проверки не ушёл во временную папку")
		bad += 1
	if UserFiles.file("records.cfg") == "user://records.cfg":
		push_error("проверка пишет в профиль")
		bad += 1
	print("USER_GUARD before=%s after=%s temp=%s" % [before, after, UserFiles.folder()])
	print("USER_GUARD bad=%d" % bad)
	store.free()
	if bad != 0:
		quit(1)
		return true
	print("USER_GUARD_EXIT 0")
	quit(0)
	return true
