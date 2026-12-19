## Шаги зума камеры: границы массива и луч мыши в мир.
## Док: docs/IMPLEMENTED.md › Навигация. Проверка, в игру не входит
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Binds := preload("res://scripts/boot/binds.gd")

var _ran := false


func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	Binds.register()
	var bad := 0
	bad += _steps()
	bad += _binds()
	bad += _rays()
	print("ZOOM bad=%d" % bad)
	if bad > 0:
		push_error("зум камеры не сошёлся")
		quit(1)
		return true
	print("ZOOM_EXIT 0")
	quit(0)
	return true


## Массив шагов и зажим индекса.
func _steps() -> int:
	var bad := 0
	var steps: Array = Config.CAMERA_ZOOM_STEPS
	if steps.size() < 3:
		push_error("мало шагов зума")
		bad += 1
	if float(steps[steps.size() - 1]) > Config.CAMERA_DISTANCE + 0.01:
		push_error("дальний зум дальше текущего вида")
		bad += 1
	if Config.CAMERA_ZOOM_START < 0 or Config.CAMERA_ZOOM_START >= steps.size() - 1:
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
	return bad


## Клавиши зума, колесо остаётся на патроне.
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
				if mouse.button_index == MOUSE_BUTTON_WHEEL_UP or mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					wheel = true
	if not wheel:
		push_error("колесо патрона снято")
		bad += 1
	return bad


## Луч из центра экрана на пол совпадает на ближнем и дальнем шаге.
func _rays() -> int:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(vp)
	var camera := Camera3D.new()
	vp.add_child(camera)
	camera.current = true
	var mouse := Vector2(640, 360)
	var near_hit := _aim(camera, Config.zoom_distance(0), mouse)
	var far_hit := _aim(camera, Config.zoom_distance(Config.CAMERA_ZOOM_STEPS.size() - 1), mouse)
	var bad := 0
	if near_hit.distance_to(far_hit) > 0.05:
		push_error("прицел центра не совпадает на шагах зума")
		bad += 1
	if near_hit.distance_to(Vector3.ZERO) > 0.2:
		push_error("центр экрана не в точке взгляда")
		bad += 1
	return bad


## Ставит камеру на дистанцию и бьёт лучом в плоскость пола.
func _aim(camera: Camera3D, distance: float, mouse: Vector2) -> Vector3:
	camera.global_position = Config.camera_offset_at(distance)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	var origin: Vector3 = camera.project_ray_origin(mouse)
	var ray: Vector3 = camera.project_ray_normal(mouse)
	if absf(ray.y) < Config.AIM_RAY_EPSILON:
		return Vector3(999, 0, 999)
	var flight: float = (Config.AIM_PLANE_Y - origin.y) / ray.y
	return origin + ray * flight


## Действие содержит физическую клавишу.
func _has_key(action: StringName, code: Key) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == code:
			return true
	return false
