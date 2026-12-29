## Шаги приближения камеры: пять значений, зажим, луч мыши, пауза не меняет шаг.
## Проверка, в игру не входит. Читает config.gd, binds.gd, scene_context.gd.
## Док: docs/IMPLEMENTED.md › Навигация; docs/CODE_GUIDE.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает binds.gd.
const Binds := preload("res://scripts/runtime/binds.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Собранная сцена.
var _scene: Node
## Шаг прогона.
var _phase := 0
## Число ошибок.
var _bad := 0
## Пауза.
var _wait := 0


## Ждёт сцену и гоняет шаги зума, луч мыши и паузу.
func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 200:
		push_error("zoom_check не закончился")
		quit(1)
		return true
	if _phase == 0:
		Binds.register()
		_bad += _steps()
		_bad += _binds()
		_bad += _rays()
		var packed: PackedScene = load("res://scenes/main.tscn")
		_scene = packed.instantiate()
		root.add_child(_scene)
		current_scene = _scene
		_phase = 1
		return false
	if _phase == 1:
		var flow := get_first_node_in_group(&"flow")
		if flow == null:
			return false
		flow.call(&"boot")
		_phase = 2
		return false
	if _phase == 2:
		_bad += _pause_live()
		_bad += _cycle()
		_bad += _hold_on_clear()
		print("ZOOM bad=%d" % _bad)
		if _bad > 0:
			push_error("зум камеры не сошёлся")
			quit(1)
			return true
		print("ZOOM_EXIT 0")
		quit(0)
		return true
	return false


## В таблице пять шагов, старт на шаг ближе дальнего, индекс зажат по краям.
func _steps() -> int:
	var bad := 0
	var steps: Array = Config.CAMERA_ZOOM_STEPS
	if steps.size() != 5:
		push_error("шагов зума не 5")
		bad += 1
	if float(steps[steps.size() - 1]) > Config.CAMERA_DISTANCE + 0.01:
		push_error("дальний зум дальше текущего вида")
		bad += 1
	if Config.CAMERA_ZOOM_START != steps.size() - 2:
		push_error("старт зума не на шаг ближе дальнего")
		bad += 1
	if Config.zoom_index(-8) != 0 or Config.zoom_index(99) != steps.size() - 1:
		push_error("выход за границы зума")
		bad += 1
	var start := Config.zoom_distance(Config.CAMERA_ZOOM_START)
	var far := Config.zoom_distance(steps.size() - 1)
	if start >= far:
		push_error("старт не ближе дальнего шага")
		bad += 1
	print(
		"ZOOM steps=%d start=%d dist=%.1f far=%.1f"
		% [steps.size(), Config.CAMERA_ZOOM_START, start, far]
	)
	return bad


## Приближение и отдаление на клавишах плюс и минус, колесо остаётся на патронах.
func _binds() -> int:
	var bad := 0
	if not InputMap.has_action(&"zoom_in") or not InputMap.has_action(&"zoom_out"):
		push_error("нет действий зума")
		return 1
	if not _has_key(&"zoom_in", KEY_EQUAL) or not _has_key(&"zoom_out", KEY_MINUS):
		push_error("нет клавиш плюс и минус")
		bad += 1
	for action: StringName in [&"zoom_in", &"zoom_out"]:
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventMouseButton:
				push_error("зум на колесе мыши")
				bad += 1
	var wheel := false
	if InputMap.has_action(&"wheel_ammo"):
		for event: InputEvent in InputMap.action_get_events(&"wheel_ammo"):
			if event is InputEventMouseButton:
				var mouse := event as InputEventMouseButton
				if (
					mouse.button_index == MOUSE_BUTTON_WHEEL_UP
					or mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN
				):
					wheel = true
	if not wheel:
		push_error("колесо патрона снято")
		bad += 1
	return bad


## Луч из центра экрана на каждом шаге попадает в одну точку пола.
func _rays() -> int:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(vp)
	var camera := Camera3D.new()
	vp.add_child(camera)
	camera.current = true
	var center := Vector2(640, 360)
	var first := _aim(camera, Config.zoom_distance(0), center)
	var bad := 0
	for index: int in Config.CAMERA_ZOOM_STEPS.size():
		var hit := _aim(camera, Config.zoom_distance(index), center)
		if hit.distance_to(first) > 0.05:
			push_error("центр мыши разошёлся на шаге %d" % index)
			bad += 1
	if first.distance_to(Vector3.ZERO) > 0.2:
		push_error("центр экрана не в точке взгляда")
		bad += 1
	var near := _aim(camera, Config.zoom_distance(0), center)
	var far := _aim(camera, Config.zoom_distance(Config.CAMERA_ZOOM_STEPS.size() - 1), center)
	if near.distance_to(far) > 0.05:
		push_error("луч мыши ближний и дальний разошлись")
		bad += 1
	print("ZOOM ray near=%s far=%s" % [str(near), str(far)])
	return bad


## На паузе зум не меняется.
func _pause_live() -> int:
	var world := _scene
	if world == null or SceneContext.current == null or SceneContext.current.host == null:
		push_error("нет мира для зума")
		return 1
	var flow := get_first_node_in_group(&"flow")
	var shell := get_first_node_in_group(&"shell")
	if flow == null:
		push_error("нет flow для зума")
		return 1
	world.call(&"set_playing", true)
	flow.set(&"state", flow.State.ROOM)
	if shell != null and shell.has_method(&"_hide"):
		shell.call(&"_hide")
	var cam = null if SceneContext.current == null else SceneContext.current.rig
	var start := int(cam.zoom_index)
	paused = true
	cam.nudge_zoom(-1, bool(world.call(&"is_running")))
	var paused_i := int(cam.zoom_index)
	paused = false
	if paused_i != start:
		push_error("зум сдвинулся на паузе")
		return 1
	cam.nudge_zoom(-1, bool(world.call(&"is_running")))
	var after := int(cam.zoom_index)
	print("ZOOM pause_hold=%d after=%d start=%d" % [paused_i, after, start])
	if after == start:
		push_error("зум не сдвинулся после паузы")
		return 1
	return 0


## Шаги зума крутятся по кругу без выхода за таблицу.
func _cycle() -> int:
	var world := _scene
	if world == null or SceneContext.current == null or SceneContext.current.host == null:
		push_error("нет мира для цикла зума")
		return 1
	var flow := get_first_node_in_group(&"flow")
	if flow == null:
		push_error("нет flow для цикла зума")
		return 1
	world.call(&"set_playing", true)
	flow.set(&"state", flow.State.ROOM)
	var shell := get_first_node_in_group(&"shell")
	if shell != null and shell.has_method(&"_hide"):
		shell.call(&"_hide")
	paused = false
	var cam = null if SceneContext.current == null else SceneContext.current.rig
	cam.zoom_index = Config.CAMERA_ZOOM_START
	cam.apply_zoom(true)
	var steps: Array = Config.CAMERA_ZOOM_STEPS
	var guard := 0
	var running := bool(world.call(&"is_running"))
	while int(cam.zoom_index) > 0 and guard < 8:
		cam.nudge_zoom(-1, running)
		guard += 1
	if int(cam.zoom_index) != 0:
		push_error("плюс не довёл до ближнего шага")
		return 1
	cam.nudge_zoom(-1, running)
	if int(cam.zoom_index) != 0:
		push_error("ближний зум вышел за массив")
		return 1
	var seen := PackedInt32Array([0])
	guard = 0
	while int(cam.zoom_index) < steps.size() - 1 and guard < 8:
		cam.nudge_zoom(1, running)
		seen.append(int(cam.zoom_index))
		guard += 1
	if seen.size() != steps.size() or int(cam.zoom_index) != steps.size() - 1:
		push_error("минус не прошёл все шаги зума")
		return 1
	cam.nudge_zoom(1, running)
	if int(cam.zoom_index) != steps.size() - 1:
		push_error("дальний зум вышел за массив")
		return 1
	print("ZOOM cycle=%s" % str(seen))
	return 0


## Переход на зачистку зум не сбрасывает.
func _hold_on_clear() -> int:
	var world := _scene
	if world == null or SceneContext.current == null or SceneContext.current.host == null:
		push_error("нет мира для удержания зума")
		return 1
	var flow := get_first_node_in_group(&"flow")
	if flow == null:
		push_error("нет flow для удержания зума")
		return 1
	world.call(&"set_playing", true)
	flow.set(&"state", flow.State.ROOM)
	var shell := get_first_node_in_group(&"shell")
	if shell != null and shell.has_method(&"_hide"):
		shell.call(&"_hide")
	paused = false
	var cam = null if SceneContext.current == null else SceneContext.current.rig
	cam.zoom_index = 0
	cam.apply_zoom(true)
	world.call(&"set_playing", true)
	if int(cam.zoom_index) != 0:
		push_error("зум сбросился при повторном set_playing")
		return 1
	flow.set(&"state", flow.State.CLEARED)
	world.call(&"set_playing", true)
	if int(cam.zoom_index) != 0:
		push_error("зум сбросился после зачистки")
		return 1
	print("ZOOM hold_clear=0")
	return 0


## Точка пола под курсором при этой дистанции камеры.
func _aim(camera: Camera3D, distance: float, mouse: Vector2) -> Vector3:
	camera.global_position = Config.camera_offset_at(distance)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	var origin: Vector3 = camera.project_ray_origin(mouse)
	var ray: Vector3 = camera.project_ray_normal(mouse)
	if absf(ray.y) < Config.AIM_RAY_EPSILON:
		return Vector3(999, 0, 999)
	var flight: float = (Config.AIM_PLANE_Y - origin.y) / ray.y
	return origin + ray * flight


## У действия есть клавиша с этим кодом.
func _has_key(action: StringName, code: Key) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == code:
			return true
	return false
