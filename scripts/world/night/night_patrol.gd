## Патруль стрелка без ПНВ: точки, шаг, срыв после обнаружения, лампа конуса.
## Не узел. Зовёт night.gd. Ссылка на night.gd — n. Стенд с меткой trace_id шагает иначе.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")


## Тело сейчас на патруле.
func on_patrol(n: Node, body: Node) -> bool:
	return is_patrol(n, body)


## Ночной шаг: патруль, срыв при шуме или взгляде, иначе поиск. Ложь — обычный ИИ.
func tick_night(n: Node, body: CharacterBody3D, player: Node3D, pace: float) -> bool:
	if not n.active() or n.room_lit:
		return false
	if is_patrol(n, body):
		if n.searching(body) or n.sees_player(body, player):
			break_patrol(n, body, player)
			## Сразу бой: конус патруля гаснет, tick_lost в том же кадре уводит на wander.
			return false
		walk_patrol(n, body)
		return true
	## Уже видел — очередь с поста, не hunt на last_known, пока ночь не сбросит night_alert.
	if flag(body, &"night_alert"):
		return false
	return n.tick_lost(body, player, pace)


## Тело не видит героя и идёт к hunt_point. Ложь — ночь выключена или герой виден.
func tick_lost(n: Node, body: CharacterBody3D, player: Node3D, pace: float) -> bool:
	if not n.active() or n.room_lit:
		return false
	if n.sees_player(body, player):
		return false
	var dest: Vector3 = n.hunt_point(body, player)
	var step: Vector3 = dest - body.global_position
	step.y = 0.0
	if step.length() > Config.AIM_RAY_EPSILON:
		var direction: Vector3 = step / step.length()
		body.velocity = Vector3(direction.x, 0.0, direction.z) * pace
		var aim: Vector3 = body.global_position + direction
		aim.y = body.global_position.y
		if body.global_position.distance_squared_to(aim) >= Config.AIM_RAY_EPSILON:
			body.look_at(aim, Vector3.UP)
	else:
		body.velocity = Vector3.ZERO
	_step(body)
	return true


## Ставит стрелку без ПНВ точки патруля по маске комнаты или по арене.
func arm_patrol(n: Node, body: Node3D, rng: RandomNumberGenerator = null) -> void:
	if not n.active() or n.room_lit or body == null:
		return
	if n.kind(body) != &"shooter" or Catalog.nvg(n.kind(body)):
		return
	if flag(body, &"night_alert"):
		return
	var roll: RandomNumberGenerator = rng
	if roll == null:
		var flow: Node = n.get_tree().get_first_node_in_group(&"flow")
		if flow != null and flow.get(&"streams") != null:
			roll = flow.get(&"streams").get(&"enemy")
	if roll == null:
		roll = RandomNumberGenerator.new()
		roll.seed = 1
	var count: int = roll.randi_range(Config.PATROL_POINTS_MIN, Config.PATROL_POINTS_MAX)
	var pad: float = Config.ENEMY_RADIUS + 1.4
	var height: float = body.global_position.y
	var points: Array = []
	var mask: Dictionary = { }
	if SceneContext.current != null and SceneContext.current.room_run != null:
		mask = SceneContext.current.room_run.room_layout().get("mask", { })
	for _i: int in count:
		if not mask.is_empty():
			var keys: Array = mask.keys()
			var cell: Vector2i = keys[roll.randi() % keys.size()]
			points.append(
				Vector3(float(cell.x) * Config.GRID_STEP, height, float(cell.y) * Config.GRID_STEP)
			)
		else:
			var limit: float = Config.ARENA_HALF_EXTENT - pad
			points.append(
				Vector3(roll.randf_range(-limit, limit), height, roll.randf_range(-limit, limit))
			)
	set_flag(body, &"patrol", true)
	body.set(&"patrol_points", points)
	body.set_meta(&"patrol_points", points)
	body.set(&"patrol_i", 0)
	body.set_meta(&"patrol_i", 0)


## Ведёт стрелка к текущей точке патруля и переключает следующую у цели.
func walk_patrol(_n: Node, body: CharacterBody3D) -> void:
	var points: Array = []
	if body.get(&"patrol_points") is Array:
		points = body.get(&"patrol_points")
	elif body.has_meta(&"patrol_points"):
		points = body.get_meta(&"patrol_points")
	if points.is_empty():
		body.velocity = Vector3.ZERO
		_step(body)
		return
	var index: int = int(body.get(&"patrol_i")) if body.get(&"patrol_i") != null else 0
	if body.has_meta(&"patrol_i"):
		index = int(body.get_meta(&"patrol_i"))
	index = index % points.size()
	var dest: Vector3 = points[index]
	var step: Vector3 = dest - body.global_position
	step.y = 0.0
	if step.length() < 0.45:
		index = (index + 1) % points.size()
		body.set(&"patrol_i", index)
		body.set_meta(&"patrol_i", index)
		dest = points[index]
		step = dest - body.global_position
		step.y = 0.0
	if step.length() > Config.AIM_RAY_EPSILON:
		var direction: Vector3 = step / step.length()
		body.velocity = Vector3(direction.x, 0.0, direction.z) * Config.PATROL_SPEED
		var aim: Vector3 = body.global_position + direction
		aim.y = body.global_position.y
		if body.global_position.distance_squared_to(aim) >= Config.AIM_RAY_EPSILON:
			body.look_at(aim, Vector3.UP)
	else:
		body.velocity = Vector3.ZERO
	_step(body)


## Срывает патруль: тело в тревоге и ищет последнюю точку героя.
func break_patrol(n: Node, body: Node, player: Node3D) -> void:
	set_flag(body, &"patrol", false)
	set_flag(body, &"night_alert", true)
	if player == null:
		return
	var id: int = Steer.nid(body)
	if not n.search.has(id):
		n.search[id] = { "pos": player.global_position, "left": Config.SEARCH_TIME }


## Стрелок без ПНВ с флагом patrol.
func is_patrol(n: Node, body: Node) -> bool:
	if body == null or n.kind(body) != &"shooter":
		return false
	if Catalog.nvg(n.kind(body)):
		return false
	return flag(body, &"patrol")


## Вешает конус лампы на стрелка и показывает его только на патруле в темноте.
func patrol_light(n: Node, body: Node3D) -> void:
	if n.kind(body) != &"shooter":
		return
	var lamp: SpotLight3D = body.get_node_or_null("PatrolLamp") as SpotLight3D
	if lamp == null:
		lamp = SpotLight3D.new()
		lamp.name = "PatrolLamp"
		lamp.spot_range = Config.PATROL_RANGE
		lamp.spot_angle = rad_to_deg(Config.PATROL_HALF)
		lamp.light_energy = 1.6
		lamp.shadow_enabled = true
		lamp.shadow_bias = 0.04
		lamp.spot_attenuation = Config.FLASHLIGHT_ATTEN
		lamp.position = Vector3(0.0, 0.35, -0.2)
		body.add_child(lamp)
	lamp.visible = n.active() and not n.room_lit and is_patrol(n, body)


## Читает флаг с поля тела или из меты.
func flag(body: Node, key: StringName) -> bool:
	if body.get(key) == true:
		return true
	return body.has_meta(key) and body.get_meta(key) == true


## Пишет флаг в мету и в поле тела, если поле есть.
func set_flag(body: Node, key: StringName, on: bool) -> void:
	body.set_meta(key, on)
	if body.get(key) != null:
		body.set(key, on)


## Стенд: кинематический шаг. Игра: move_and_slide и выталкивание из ящика.
func _step(body: CharacterBody3D) -> void:
	if body.has_meta(&"trace_id"):
		Steer.slide(body, true)
		Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		return
	body.move_and_slide()
	Steer.unstick(body)
	Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
