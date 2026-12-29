## Камера сцены: сборка Camera3D, слежение за героем, сдвиг к прицелу, зум, тряска и хит-стоп.
## Не узел дерева: поле SceneContext.rig. Тик зовёт main.gd, своего _process нет.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Главная сцена, на неё кладётся Camera3D.
var host: Node3D
## Текущая камера боя или меню.
var camera: Camera3D
## Тело героя, за которым камера следует в бою.
var player: Node3D
## Смещение камеры относительно точки взгляда, зависит от зума.
var offset: Vector3 = Vector3.ZERO
## Ступень зума в таблице Config.
var zoom_index: int = Config.CAMERA_ZOOM_START
## Множитель тряски из настроек. Ноль глушит тряску и толчок.
var shake_scale: float = 1.0
## Текущая амплитуда случайной тряски в плоскости пола.
var shake: float = 0.0
## Направленный толчок камеры, гаснет быстрее тряски.
var push: Vector3 = Vector3.ZERO
## Метка времени, до которой действует хит-стоп.
var hit_stop_until: int = 0
## Метка времени, до которой действует замедление после хит-стопа.
var slow_until: int = 0
## Длительность последнего хит-стопа в секундах.
var stop_left: float = 0.0
## Метка времени, до которой держится усиленное свечение.
var glow_until: int = 0
## Сдвиг к прицелу в XZ. В паузе и окнах не меняется.
var lead: Vector3 = Vector3.ZERO


## Запоминает главную сцену, на которую потом вешается камера.
func setup(p_host: Node3D) -> void:
	host = p_host


## Привязывает уже созданные камеру и тело героя.
func bind(p_camera: Camera3D, p_player: Node3D) -> void:
	camera = p_camera
	player = p_player


## Камера сверху под углом. Узел кладётся на сцену, ссылка — в ctx.camera (камера сцены).
func build_camera() -> Camera3D:
	var camera_node := Camera3D.new()
	camera_node.current = true
	zoom_index = Config.CAMERA_ZOOM_START
	offset = Config.camera_offset_at(Config.zoom_distance(zoom_index))
	camera_node.position = Config.PLAYER_SPAWN + offset
	host.add_child(camera_node)
	camera_node.add_to_group(&"camera")
	camera_node.look_at(Config.PLAYER_SPAWN, Vector3.UP)
	camera = camera_node
	var bag := SceneContext.current
	if bag != null:
		bag.camera = camera_node
	return camera_node


## Камера за игроком в бою, облёт меню. Тряска и хит-стоп.
func tick(delta: float, running: bool) -> void:
	if camera == null or player == null:
		return
	if not running:
		var angle := float(Time.get_ticks_msec()) * 0.001 * Config.MENU_ORBIT_SPEED
		var radius := Config.CAMERA_DISTANCE * 0.55
		var orbit := Vector3(sin(angle) * radius, offset.y, cos(angle) * radius)
		camera.global_position = orbit
		camera.look_at(Vector3.ZERO, Vector3.UP)
		return
	var siege := host.get_tree().get_first_node_in_group(&"siege")
	if siege != null and bool(siege.call(&"active")):
		lead = Vector3.ZERO
	elif not _lead_frozen():
		_update_lead(delta)
	var look := player.global_position + lead
	var target: Vector3 = look + offset
	var blend: float = 1.0 - exp(-Config.CAMERA_FOLLOW_SPEED * delta)
	var now := Time.get_ticks_msec()
	if now >= hit_stop_until:
		if now < slow_until:
			Engine.time_scale = Config.BOSS_SLOW_SCALE
		else:
			Engine.time_scale = 1.0
	var environment: Environment = null
	var glow_base := 0.0
	var glow_bag := SceneContext.current
	if glow_bag != null:
		environment = glow_bag.world_environment as Environment
		glow_base = glow_bag.glow_base
	if environment != null and glow_until > 0 and Time.get_ticks_msec() >= glow_until:
		environment.glow_enabled = true
		environment.fog_enabled = false
		environment.glow_intensity = glow_base
		glow_until = 0
	var kick := Vector3.ZERO
	if shake > 0.0:
		kick = Vector3(randf_range(-shake, shake), 0.0, randf_range(-shake, shake))
		shake = move_toward(shake, 0.0, Config.SHAKE_DECAY * delta)
	push = push.move_toward(Vector3.ZERO, Config.SHAKE_DECAY * 3.0 * delta)
	var cam_at := camera.global_position.lerp(target + kick + push, blend)
	cam_at = clamp_camera(cam_at, look)
	camera.global_position = cam_at
	camera.look_at(look, Vector3.UP)
	_keep_player_in_frame(look)


## Поднимает амплитуду тряски, если новое значение больше текущего.
func add_shake(amount: float) -> void:
	shake = maxf(shake, amount * shake_scale)


## Толчок камеры в плоскости пола по направлению выстрела или удара.
func add_kick(direction: Vector3, amount: float) -> void:
	if shake_scale <= 0.0 or amount <= 0.0:
		return
	var flat := direction
	flat.y = 0.0
	if flat.length_squared() < 0.0001:
		return
	push = flat.normalized() * amount * shake_scale


## Длина текущего направленного толчка камеры.
func kick_length() -> float:
	return push.length()


## Длительность последнего хит-стопа.
func stop_seconds() -> float:
	return stop_left


## Кратко усиливает свечение окружения, туман на это время выключает.
func bump_glow() -> void:
	var environment: Environment = null
	var glow_base := 0.0
	var glow_bag := SceneContext.current
	if glow_bag != null:
		environment = glow_bag.world_environment as Environment
		glow_base = glow_bag.glow_base
	if environment == null or glow_base <= 0.0:
		return
	environment.fog_enabled = false
	environment.glow_intensity = glow_base * 1.8
	glow_until = Time.get_ticks_msec() + 180


## Останавливает время на короткий срок, если хит-стоп ещё не идёт.
func hit_stop(seconds: float = Config.HIT_STOP_TIME) -> void:
	if Time.get_ticks_msec() < hit_stop_until:
		return
	seconds = clampf(seconds, 0.0, Config.HIT_STOP_CAP)
	stop_left = seconds
	Engine.time_scale = Config.HIT_STOP_SCALE
	hit_stop_until = Time.get_ticks_msec() + int(seconds * 1000.0)


## Замедляет время после хит-стопа. Если хит-стоп ещё идёт, масштаб не трогает.
func micro_slow() -> void:
	var now := Time.get_ticks_msec()
	var start := maxi(now, hit_stop_until)
	slow_until = start + int(Config.BOSS_SLOW_TIME * 1000.0)
	if now < hit_stop_until:
		return
	Engine.time_scale = Config.BOSS_SLOW_SCALE


## Зум разрешён только в бою помещения, без паузы и без видимой сцены оболочки.
func zoom_allowed(running: bool) -> bool:
	if not running:
		return false
	if host.get_tree().paused:
		return false
	var flow := host.get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return false
	var state := int(flow.get(&"state"))
	if state != flow.State.ROOM and state != flow.State.CLEARED:
		return false
	var shell := host.get_tree().get_first_node_in_group(&"shell")
	if shell != null:
		var stage: Control = shell.get(&"_stage") as Control
		if stage != null and stage.visible:
			return false
	return true


## Сдвигает ступень зума и сразу ставит камеру на новое смещение.
func nudge_zoom(delta: int, running: bool) -> void:
	if not zoom_allowed(running):
		return
	var next := Config.zoom_index(zoom_index + delta)
	if next == zoom_index:
		return
	zoom_index = next
	apply_zoom(true)


## Пересчитывает смещение камеры по текущей ступени зума. snap ставит камеру сразу.
func apply_zoom(snap: bool) -> void:
	offset = Config.camera_offset_at(Config.zoom_distance(zoom_index))
	if not snap or camera == null:
		return
	if player != null and is_instance_valid(player):
		var look := player.global_position + lead
		camera.global_position = look + offset
		camera.look_at(look, Vector3.UP)
	else:
		camera.global_position = Config.PLAYER_SPAWN + offset
		camera.look_at(Config.PLAYER_SPAWN, Vector3.UP)


## Держит камеру в прямоугольнике маски пола с запасом по краям. Без маски не трогает.
func clamp_camera(cam: Vector3, look: Vector3) -> Vector3:
	var layout: Dictionary = { }
	var bag := SceneContext.current
	if bag != null:
		layout = bag.layout
	if layout.is_empty():
		return cam
	var mask: Dictionary = layout.get("mask", { })
	if mask.is_empty():
		return cam
	var box := RoomShape.aabb_m(mask)
	var pad := 8.0
	cam.x = clampf(cam.x, box.position.x - pad, box.end.x + pad)
	cam.z = clampf(cam.z, box.position.y - pad, box.end.y + pad)
	var _look := look
	return cam


## Сдвиг к прицелу заморожен в паузе, осаде, вне боя помещения и при видимой оболочке.
func _lead_frozen() -> bool:
	if host == null:
		return true
	if host.get_tree().paused:
		return true
	var siege := host.get_tree().get_first_node_in_group(&"siege")
	if siege != null and bool(siege.call(&"active")):
		return true
	var flow := host.get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return true
	var state := int(flow.get(&"state"))
	if state != flow.State.ROOM and state != flow.State.CLEARED:
		return true
	var shell := host.get_tree().get_first_node_in_group(&"shell")
	if shell != null:
		var stage: Control = shell.get(&"_stage") as Control
		if stage != null and stage.visible:
			return true
	return false


## Плавно сдвигает точку взгляда к прицелу мыши на полу.
func _update_lead(delta: float) -> void:
	if camera == null or player == null:
		return
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	if size.x < 1.0:
		return
	var mouse: Vector2 = camera.get_viewport().get_mouse_position()
	var center := size * 0.5
	var want := Vector3.ZERO
	var from := mouse - center
	var t := clampf(from.length() / (size.x * 0.5), 0.0, 1.0)
	if t > 0.001:
		var cap := _ground_at(center + Vector2(size.x * Config.CAMERA_LEAD_SHARE, 0.0))
		var mid := _ground_at(center)
		var max_len := Vector3(cap.x - mid.x, 0.0, cap.z - mid.z).length()
		var aim := _ground_at(mouse)
		var dir := Vector3(aim.x - player.global_position.x, 0.0, aim.z - player.global_position.z)
		if dir.length_squared() > 0.0001:
			want = dir.normalized() * max_len * t
	var blend: float = 1.0 - exp(-Config.CAMERA_FOLLOW_SPEED * delta)
	lead = lead.lerp(want, blend)


## Точка пересечения луча камеры с плоскостью прицела. Если луч не пересекает — позиция героя.
func _ground_at(screen: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(screen)
	var ray := camera.project_ray_normal(screen)
	if absf(ray.y) < Config.AIM_RAY_EPSILON:
		return player.global_position
	var flight := (Config.AIM_PLANE_Y - origin.y) / ray.y
	if flight < 0.0:
		return player.global_position
	var hit := origin + ray * flight
	return Vector3(hit.x, 0.0, hit.z)


## Если герой у края кадра или за камерой, уменьшает сдвиг к прицелу и возвращает героя в кадр.
func _keep_player_in_frame(look: Vector3) -> void:
	if camera == null or player == null:
		return
	if camera.is_position_behind(player.global_position):
		lead = Vector3.ZERO
		return
	var size: Vector2 = camera.get_viewport().get_visible_rect().size
	var screen: Vector2 = camera.unproject_position(player.global_position)
	var pad := 24.0
	if screen.x >= pad and screen.y >= pad and screen.x <= size.x - pad and screen.y <= size.y - pad:
		return
	lead *= 0.5
	var nxt := player.global_position + lead
	camera.global_position = clamp_camera(nxt + offset, nxt)
	camera.look_at(nxt, Vector3.UP)
	var _look := look

