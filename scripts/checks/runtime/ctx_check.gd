## Контекст сцены: поля заполнены, сброс, повторная загрузка, заглушка, старые адреса.
## Проверка, в игру не входит. Читает scene_context.gd и ctx_stub.gd.
## Док: docs/CODE_GUIDE.md; scripts/checks/README.md
extends SceneTree

## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
## Подключает ctx_stub.gd.
const CtxStub := preload("res://scripts/checks/runtime/ctx_stub.gd")

## Шаг прогона.
var _phase := 0
## Хозяин стенда.
var _host: Node
## Пауза.
var _wait := 0


## Ждёт сцену, сверяет поля контекста, заглушку и старые адреса.
func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 800:
		push_error("ctx_check не закончился phase=%d scene=%s" % [_phase, str(current_scene)])
		quit(1)
		return true
	if _phase == 0:
		var leftover := _old_calls()
		print("CTX leftover=%d" % leftover)
		if leftover > 0:
			print("CTX bad=%d" % leftover)
			print("CTX_EXIT 1")
			quit(1)
			return true
		change_scene_to_file("res://scenes/main.tscn")
		_phase = 1
		return false
	if _phase == 1:
		if current_scene == null:
			return false
		if not _fields_filled():
			print("CTX bad=1")
			print("CTX_EXIT 1")
			quit(1)
			return true
		_host = SceneContext.current.host
		_host.queue_free()
		_phase = 2
		return false
	if _phase == 2:
		if SceneContext.current != null:
			push_error("после queue_free current жив")
			print("CTX bad=1")
			print("CTX_EXIT 1")
			quit(1)
			return true
		change_scene_to_file("res://scenes/main.tscn")
		_phase = 3
		return false
	if _phase == 3:
		if current_scene == null:
			return false
		if SceneContext.current == null or SceneContext.current.host == null:
			push_error("повторная сцена без контекста")
			print("CTX bad=1")
			print("CTX_EXIT 1")
			quit(1)
			return true
		if SceneContext.current.host == _host:
			push_error("повторная сцена держит старый host")
			print("CTX bad=1")
			print("CTX_EXIT 1")
			quit(1)
			return true
		if not _fields_filled():
			print("CTX bad=1")
			print("CTX_EXIT 1")
			quit(1)
			return true
		if not _stub_ok():
			print("CTX bad=1")
			print("CTX_EXIT 1")
			quit(1)
			return true
		print("CTX bad=0")
		print("CTX_EXIT 0")
		quit(0)
		return true
	return false


## У SceneContext.current заполнены хозяин, герой, волны, тактика и остальные поля списка.
func _fields_filled() -> bool:
	var ctx: RefCounted = SceneContext.current
	if ctx == null:
		push_error("SceneContext.current пуст")
		return false
	var names := PackedStringArray([
		"host", "rig", "walls", "portals", "loot", "room_run", "fill", "debug",
		"flow", "waves", "tactics", "player", "effects", "hud", "bus", "camera",
	])
	for name: String in names:
		if ctx.get(name) == null:
			push_error("поле контекста пусто: %s" % name)
			return false
	return true


## Заглушка кладёт current и склад добычи, затем сбрасывает current.
func _stub_ok() -> bool:
	var previous: RefCounted = SceneContext.current
	var host := Node3D.new()
	var ctx := CtxStub.with_loot(host)
	if SceneContext.current == null or ctx.loot == null or ctx.host != host:
		push_error("заглушка контекста не собралась")
		host.free()
		SceneContext.current = previous
		return false
	CtxStub.clear()
	if SceneContext.current != null:
		push_error("заглушка не сбросила current")
		host.free()
		SceneContext.current = previous
		return false
	SceneContext.current = previous
	host.free()
	return true


## Ищет в scripts/ старые вызовы clamp_inside, apply_offer и scene.get вне папки проверок.
func _old_calls() -> int:
	var needles := PackedStringArray([
		"has_method(&\"clamp_inside\")",
		"has_method(\"clamp_inside\")",
		"has_method(&\"apply_offer\")",
		"get_node(\"/root/",
		"scene.get(\"rig\")",
		"scene.get(\"walls\")",
		"scene.get(\"portals\")",
		"scene.get(\"loot\")",
		"scene.get(\"room_run\")",
		"scene.get(\"fill\")",
		"scene.get(\"debug\")",
		"host.get(\"room_run\")",
		"host.get(\"fill\")",
		"host.get(\"debug\")",
		"host.get(\"portals\")",
		"world.get(\"rig\")",
	])
	return _scan_dir("res://scripts", needles)


## Считает вхождения строк в файлах .gd каталога.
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
					push_error("старый адрес контекста %s in %s" % [needle, child])
		name = dir.get_next()
	return hits
