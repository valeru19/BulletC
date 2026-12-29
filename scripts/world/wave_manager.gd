## Выпускает группы противника по таймеру в помещение. Состав пачки не выбирает.
## Узел сцены в группе waves. Состав даёт director.gd, ритм пауз — tension.gd, двери — spawn_doors.gd.
## Док: docs/IMPLEMENTED.md
extends Node

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает run_state.gd (состояние операции).
const RunState := preload("res://scripts/runtime/run_state.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает enemy_factory.gd.
const EnemyFactory := preload("res://scripts/actors/enemies/core/enemy_factory.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает spawn_entry.gd (вход тела через дверь).
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")
## Подключает spawn_doors.gd.
const SpawnDoors := preload("res://scripts/world/spawn_doors.gd")
## Подключает room_zones.gd.
const RoomZones := preload("res://scripts/world/room/room_zones.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")
## Подключает tension.gd (напряжение помещения).
const Tension := preload("res://scripts/world/tension.gd")

## Номер пачки.
var wave: int = 1

## Очередь видов, которые ещё не поставлены в помещение.
var _queue: Array[String] = []
## Счётчик живых тел этой стычки, уменьшается в enemy_died.
var _alive: int = 0
## Пауза до следующего тела из очереди.
var _spawn_wait: float = 0.0
## Склад пуль, который тела врагов получают при появлении.
var _pool: Node = null
## Поток событий операции. Берётся из flow.streams.event.
var _rng := RandomNumberGenerator.new()
## Спавн включён: идёт стычка помещения или осада.
var _armed: bool = false
## Стычка одного помещения по плану пачек, не осада.
var _room_mode: bool = false
## Точки появления текущего помещения.
var _points: Array[Vector3] = []
## Курсор обхода точек, если игрока нет.
var _point_cursor: int = 0
## Оставшиеся пачки плана, ещё не поставленные в очередь.
var _pending_waves: Array = []
## Накопленная пауза до следующей пачки.
var _wave_gap: float = 0.0
## Сколько тел ещё можно пометить курьером особой коробки.
var _couriers: int = 0
## Таймер возврата тел внутрь стен.
var _leash: float = 0.0
## Идёт осада: пачки выпускает узел siege, помещение само не закрывается.
var _siege: bool = false
## Раскладка помещения разрешает спуск по верёвке.
var _allow_rope: bool = false
## Выбор двери противника для очередного тела.
var _door_pick := SpawnDoors.new()
## Кривая этого помещения: linear (ровная) или peak (пик). Пишется в снимок боя.
var curve: Dictionary = { }
## Пиковая пауза: появления нет, враги стоят.
var tension_pause: bool = false
## Остаток пиковой паузы в секундах.
var _pause_left: float = 0.0
## Сколько пачек уже вышло в текущем натиске пиковой кривой.
var _in_burst: int = 0
## Сколько пачек плана уже выпущено.
var _waves_done: int = 0
## Сколько пачек было в плане на старте стычки.
var _waves_total: int = 0


## Встаёт в группу waves, чтобы сцена находила выпуск групп.
func _ready() -> void:
	add_to_group(&"waves")


## Принимает план пачек и точки появления на этот бой.
func fight_waves(plan: Array, points: Array) -> void:
	_armed = true
	_room_mode = true
	_points.clear()
	for point: Vector3 in points:
		_points.append(point)
	_point_cursor = 0
	_pending_waves = plan.duplicate(true)
	_queue.clear()
	var rules := get_tree().get_first_node_in_group(&"flow")
	if rules != null:
		var streams: Object = rules.get(&"streams")
		if streams != null:
			_rng = streams.get(&"event")
	_couriers = 1
	_leash = 0.0
	_alive = 0
	_wave_gap = 0.0
	_allow_rope = _layout_allows_rope()
	_door_pick.reset_wave()
	_arm_curve(Tension.from_tree(get_tree()))
	_begin_room_wave()


## Выпускает первую пачку помещения.
func _begin_room_wave() -> void:
	if _pending_waves.is_empty():
		return
	var kinds: Array = _pending_waves.pop_front()
	var fresh: Array[String] = []
	for kind: Variant in kinds:
		fresh.append(String(kind))
	for kind: String in fresh:
		_queue.append(kind)
	if _spawn_wait <= 0.0:
		_spawn_wait = 0.35
	_wave_gap = 0.0
	_waves_done += 1
	_in_burst += 1
	_door_pick.reset_wave()


## Осада: пачки выпускает узел siege, помещение само не закрывается.
func fight_siege() -> void:
	_armed = true
	_room_mode = false
	_siege = true
	_allow_rope = false
	_queue.clear()
	_pending_waves.clear()
	_alive = get_tree().get_nodes_in_group(&"enemies").size()
	_wave_gap = 0.0
	_leash = 0.0
	_clear_pause()


## Помещение с потолком: часть тел спускается по верёвке.
func _layout_allows_rope() -> bool:
	var run = null if SceneContext.current == null else SceneContext.current.room_run
	if run == null:
		return _allow_rope
	var layout: Dictionary = run.room_layout()
	return bool(layout.get("rope", false))


## Гасит появление. Живые остаются, новая пачка не выходит.
func stop_fight() -> void:
	_armed = false
	_room_mode = false
	_siege = false
	_allow_rope = false
	_queue.clear()
	_pending_waves.clear()
	_wave_gap = 0.0
	_clear_pause()


## Добавляет тела сверху плана, так босс зовёт свиту.
func reinforce() -> void:
	_restore_covers()


## Читает из сейва номер волны. Старые уровни укрытий и бочек игнорируются.
func apply_run(_snap: Dictionary) -> void:
	_restore_covers()


## Снимок живого боя: очередь, оставшиеся пачки, тела.
func export_fight() -> Dictionary:
	if not _armed or not _room_mode:
		return { }
	var bodies: Array = []
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var body := node as Node3D
		if body == null or int(body.get(&"hp")) <= 0:
			continue
		var kind := String(body.get(&"kind"))
		var marks: Array = body.get(&"affixes") if body.get(&"affixes") is Array else []
		if not marks.is_empty():
			var bits: PackedStringArray = PackedStringArray()
			for mark: Variant in marks:
				bits.append(String(mark))
			kind = "%s@%s" % [kind, "+".join(bits)]
		bodies.append(
			{
				"k": kind,
				"x": body.global_position.x,
				"z": body.global_position.z,
				"y": body.global_position.y,
				"r": body.rotation.y,
				"hp": int(body.get(&"hp")),
				"c": 1 if body.has_meta(&"courier") and body.get_meta(&"courier") == true else 0,
			}
		)
	return {
		"w": wave,
		"q": _queue.duplicate(),
		"p": _pending_waves.duplicate(true),
		"sw": _spawn_wait,
		"wg": _wave_gap,
		"pc": _point_cursor,
		"cr": _couriers,
		"e": bodies,
		"cv": String(curve.get("kind", Tension.LINEAR)),
		"cp": float(curve.get("progress", 0.0)),
		"cu": float(curve.get("pause", Config.CURVE_PEAK_PAUSE_EARLY)),
		"cb": int(curve.get("burst", Config.CURVE_PEAK_BURST_MIN)),
		"g0": float(curve.get("gap0", Config.WAVE_PERIOD)),
		"g1": float(curve.get("gap1", Config.CURVE_LINEAR_GAP_END)),
		"tp": 1 if tension_pause else 0,
		"pl": _pause_left,
		"ib": _in_burst,
		"wd": _waves_done,
		"wt": _waves_total,
	}


## Поднимает бой из снимка вместо нового плана.
func restore_fight(data: Dictionary, points: Array) -> void:
	_armed = true
	_room_mode = true
	_siege = false
	_allow_rope = _layout_allows_rope()
	_points.clear()
	for point: Vector3 in points:
		_points.append(point)
	var rules := get_tree().get_first_node_in_group(&"flow")
	if rules != null:
		var streams: Object = rules.get(&"streams")
		if streams != null:
			_rng = streams.get(&"event")
	wave = int(data.get("w", 1))
	_queue.clear()
	for kind: Variant in data.get("q", []):
		_queue.append(String(kind))
	_pending_waves = (data.get("p", []) as Array).duplicate(true)
	_spawn_wait = float(data.get("sw", 0.35))
	_wave_gap = float(data.get("wg", 0.0))
	_point_cursor = int(data.get("pc", 0))
	_couriers = int(data.get("cr", 0))
	_alive = 0
	_leash = 0.0
	if data.has("cv"):
		_arm_curve(
			{
				"kind": StringName(String(data.get("cv", Tension.LINEAR))),
				"progress": float(data.get("cp", 0.0)),
				"pause": float(data.get("cu", Config.CURVE_PEAK_PAUSE_EARLY)),
				"burst": int(data.get("cb", Config.CURVE_PEAK_BURST_MIN)),
				"gap0": float(data.get("g0", Config.WAVE_PERIOD)),
				"gap1": float(data.get("g1", Config.CURVE_LINEAR_GAP_END)),
			}
		)
		_in_burst = int(data.get("ib", 0))
		_waves_done = int(data.get("wd", 0))
		_waves_total = int(data.get("wt", _waves_total))
		tension_pause = int(data.get("tp", 0)) == 1
		_pause_left = float(data.get("pl", 0.0))
	else:
		_arm_curve(Tension.from_tree(get_tree()))
	for row: Variant in data.get("e", []):
		if not (row is Dictionary):
			continue
		var pack: Dictionary = row
		var body := _spawn(String(pack.get("k", "")), Vector3(
			float(pack.get("x", 0.0)),
			float(pack.get("y", 0.9)),
			float(pack.get("z", 0.0)),
		), true)
		if body == null:
			continue
		body.global_position = Vector3(
			float(pack.get("x", 0.0)),
			float(pack.get("y", 0.9)),
			float(pack.get("z", 0.0)),
		)
		body.set(&"hp", int(pack.get("hp", body.get(&"hp"))))
		body.rotation.y = float(pack.get("r", 0.0))
		if int(pack.get("c", 0)) == 1:
			body.set_meta(&"courier", true)


## По таймеру выпускает следующую пачку, даже если прошлая жива, и возвращает тех, кто за стеной.
func _physics_process(delta: float) -> void:
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy != null:
			SpawnEntry.tick(enemy, delta)
	if not _armed or not _match_running():
		return
	_leash += delta
	if _leash >= 0.5:
		_leash = 0.0
		_corral()
	if tension_pause:
		_pause_left -= delta
		if _pause_left <= 0.0:
			tension_pause = false
			_pause_left = 0.0
			_in_burst = 0
			if not _pending_waves.is_empty() and _queue.is_empty():
				_begin_room_wave()
		return
	if not _queue.is_empty():
		_spawn_wait -= delta
		if _spawn_wait <= 0.0 and can_spawn_live():
			var kind := _queue[0]
			var via_rope := (
				not _siege
				and _allow_rope
				and SpawnEntry.can_rope(kind)
				and _rng.randf() < Config.ROPE_SPAWN_SHARE
			)
			var spot: Variant = null
			var ready := true
			if not via_rope:
				var player := get_tree().get_first_node_in_group(&"player") as Node3D
				var camera := get_viewport().get_camera_3d() if get_viewport() != null else null
				var pick: Dictionary = _door_pick.try_spawn(delta, get_tree(), player, camera)
				ready = bool(pick.get("ok", false))
				if ready and not bool(pick.get("no_doors", false)) and pick.get("pos") is Vector3:
					spot = pick.get("pos")
			if ready:
				_queue.pop_front()
				_spawn(kind, spot)
				_spawn_wait = Config.SPAWN_INTERVAL
	if _alive > 0 and get_tree().get_nodes_in_group(&"enemies").is_empty():
		_alive = 0
	if _siege:
		return
	if _room_mode:
		if not _pending_waves.is_empty():
			if can_spawn_live() and _queue.is_empty():
				_wave_gap += delta
				if Tension.pause_next(curve, _in_burst):
					_start_pause()
				elif _wave_gap >= Tension.gap_after(curve, _waves_done, _waves_total, _in_burst):
					_begin_room_wave()
			return
		if not _queue.is_empty() or _alive > 0:
			return
		_armed = false
		_room_mode = false
		_clear_pause()
		var hud := get_tree().get_first_node_in_group(&"hud")
		if hud != null:
			hud.call("show_event", "")
		var run = null if SceneContext.current == null else SceneContext.current.room_run
		if run != null:
			run.room_cleared()
		return


## Возвращает прочность укрытиям по материалу каталога.
func _restore_covers() -> void:
	for node in get_tree().get_nodes_in_group(&"covers"):
		var material := StringName(String(node.get("material_id")))
		node.call("restore", Catalog.cover_hp(material))


## Сколько врагов этой помещения ещё живы.
func remaining() -> int:
	return _alive + _queue.size()


## Один враг умер. Комната кончается, когда план исчерпан и живых нет.
func enemy_died() -> void:
	_alive -= 1
	if _alive < 0:
		_alive = 0


## Куда враги сдают свои пули.
func set_pool(pool: Node) -> void:
	_pool = pool


## Телепортирует врага внутрь стен и обнуляет его скорость.
func _corral() -> void:
	var pad := Config.ENEMY_RADIUS + 1.1
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var body := node as Node3D
		if body == null or not is_instance_valid(body):
			continue
		var held := Steer.inside(body.global_position, pad)
		if held.distance_squared_to(body.global_position) <= 0.01:
			continue
		body.global_position = held
		var actor := body as CharacterBody3D
		if actor != null:
			actor.velocity = Vector3.ZERO


## Есть место под ещё одно живое тело. Осада считает свой потолок отдельно.
func can_spawn_live() -> bool:
	var cap := _room_live_cap()
	if cap <= 0:
		return true
	return _count_live() < cap


## Ставит одно дополнительное тело в точку.
func spawn_extra(kind: String, at: Vector3) -> Node:
	if not can_spawn_live():
		return null
	return _spawn(kind, at)


## Отладка F7: пачка сверх потолка, по одному телу.
func debug_force_spawn(kind: String, at: Vector3) -> Node:
	return _spawn(kind, at)


## Потолок живых тел помещения. В осаде ноль: потолок считает узел siege.
func _room_live_cap() -> int:
	if _siege:
		return 0
	var floor := 0
	var difficulty := &"normal"
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow != null:
		floor = int(flow.get(&"floor_index"))
		difficulty = StringName(String(flow.get(&"difficulty")))
	return Config.room_live_cap(floor, difficulty)


## Считает живых врагов в группе enemies.
func _count_live() -> int:
	var n := 0
	var tree := get_tree()
	if tree == null:
		return _alive
	for node in tree.get_nodes_in_group(&"enemies"):
		if node == null or not is_instance_valid(node):
			continue
		if int(node.get(&"hp")) <= 0:
			continue
		n += 1
	return n


## Создаёт врага и сразу ставит его внутрь арены.
func _spawn(kind: String, at: Variant = null, pin: bool = false) -> Node:
	var spec: Dictionary = EnemyFactory.parse_spec(kind)
	var base: StringName = spec["id"]
	var body: CharacterBody3D = EnemyFactory.create_body(base)
	if body == null:
		return null
	var flow := get_tree().get_first_node_in_group(&"flow")
	var hp_scale := 1.0
	if flow != null:
		hp_scale = float(flow.call(&"hp_mult_for", String(base)))
	EnemyFactory.init_body(
		body,
		base,
		{"hp_scale": hp_scale, "affixes": spec["affixes"], "bullet_pool": _pool},
	)
	var pad := Config.body_radius(base) + 1.1
	var spot := _edge_position()
	if at is Vector3:
		spot = at
	elif _room_mode and not _points.is_empty():
		spot = _pick_spawn_point()
	if not pin:
		spot = _spread_spawn(spot, Config.body_radius(base))
		var hero := get_tree().get_first_node_in_group(&"player") as Node3D
		if hero != null:
			var need := Config.body_radius(base) + Config.PLAYER_RADIUS + 0.15
			var dx := spot.x - hero.global_position.x
			var dz := spot.z - hero.global_position.z
			if Vector2(dx, dz).length() < need:
				var yaw := atan2(dz, dx)
				spot.x = hero.global_position.x + cos(yaw) * need
				spot.z = hero.global_position.z + sin(yaw) * need
				spot = Steer.inside(spot, pad)
	var parent := get_parent()
	if parent == null:
		body.free()
		return null
	parent.add_child(body)
	body.global_position = Steer.inside(spot, pad)
	if not pin:
		_begin_entry(body, String(base), body.global_position)
	var night := get_tree().get_first_node_in_group(&"night")
	if night != null and night.has_method(&"arm_patrol") and not pin:
		night.call(&"arm_patrol", body)
	if not pin:
		_mark_courier(body, String(base))
	if _pool != null:
		# Считаются раньше пуль, чтобы убийство в этом кадре ещё не открыло обойма.
		parent.move_child(body, _pool.get_index())
	_alive += 1
	return body


## Помечает врага, с которого может упасть особая коробка.
func _mark_courier(body: Node, base: String) -> void:
	if _couriers <= 0 or not _room_mode:
		return
	if base.begins_with("boss") or base.begins_with("mini") or base == "swarm":
		return
	_couriers -= 1
	body.set_meta(&"courier", true)


## Точка появления в полосе пути от игрока, иначе ближайшая к игроку.
func _pick_spawn_point() -> Vector3:
	if _points.is_empty():
		return _edge_position()
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		var fallback: Vector3 = _points[_point_cursor % _points.size()]
		_point_cursor += 1
		return fallback
	var layout: Dictionary = { }
	var run = null if SceneContext.current == null else SceneContext.current.room_run
	if run != null:
		layout = run.room_layout()
	var pc := Vector2i(
		int(round(player.global_position.x / Config.GRID_STEP)),
		int(round(player.global_position.z / Config.GRID_STEP)),
	)
	var band: Array[Vector3] = []
	var nearest: Vector3 = _points[0]
	var nearest_d := 1.0e12
	for point: Vector3 in _points:
		var cell := Vector2i(
			int(round(point.x / Config.GRID_STEP)),
			int(round(point.z / Config.GRID_STEP)),
		)
		var d := RoomZones.path_m(layout, pc, cell)
		if d < 0.0:
			d = player.global_position.distance_to(point)
		if d < nearest_d:
			nearest_d = d
			nearest = point
		if d >= 12.0 and d <= 30.0:
			band.append(point)
	if not band.is_empty():
		return band[_rng.randi() % band.size()]
	return nearest


## Сдвигает точку, пока тела не пересекаются на диаметр.
func _spread_spawn(spot: Vector3, radius: float) -> Vector3:
	var tree := get_tree()
	if tree == null:
		return spot
	var need := radius * 2.0
	var held := spot
	for attempt: int in 12:
		var hit := false
		for node: Node in tree.get_nodes_in_group(&"enemies"):
			if node == null or not is_instance_valid(node) or not (node is Node3D):
				continue
			var other := node as Node3D
			var his := Config.body_radius(StringName(str(other.get(&"kind"))))
			var dx := held.x - other.global_position.x
			var dz := held.z - other.global_position.z
			var gap := Vector2(dx, dz).length()
			if gap < need + his:
				hit = true
				var yaw := TAU * float(attempt) / 12.0 + float(attempt) * 0.37
				held += Vector3(cos(yaw), 0.0, sin(yaw)) * (need + 0.15)
				held = Steer.inside(held, radius + 1.1)
				break
		if not hit:
			return held
	return held


## Точка у края помещения для фланга.
func _edge_position() -> Vector3:
	var height: float = Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	var doors: Array = []
	var run = null if SceneContext.current == null else SceneContext.current.room_run
	if run != null:
		doors = run.room_layout().get("enemy_doors", [])
	if not doors.is_empty():
		var row: Dictionary = doors[randi() % doors.size()]
		var at := Vector3(
			float(row.get("x", 0)) * Config.GRID_STEP,
			height,
			float(row.get("z", 0)) * Config.GRID_STEP,
		)
		return Steer.inside(at, Config.ENEMY_RADIUS + 1.1)
	var limit: float = Config.ARENA_HALF_EXTENT - Config.SPAWN_EDGE_INSET
	var fallback := Vector3(limit, height, 0.0)
	for _attempt: int in Config.SPAWN_ATTEMPTS:
		var along: float = randf_range(-limit, limit)
		var pos := fallback
		match randi() % Config.ARENA_SIDE_COUNT:
			0:
				pos = Vector3(along, height, -limit)
			1:
				pos = Vector3(along, height, limit)
			2:
				pos = Vector3(-limit, height, along)
			_:
				pos = Vector3(limit, height, along)
		var far := player == null
		if not far:
			far = player.global_position.distance_to(pos) >= Config.SPAWN_MIN_PLAYER_DISTANCE
		if far:
			return pos
	return fallback


## Дверь, верёвка или выход из-за укрытия. Способ выбирает создатель тел, мета — фабрика.
func _begin_entry(body: Node3D, base: String, spot: Vector3) -> void:
	var via := &"door"
	if (
		not _siege
		and _allow_rope
		and SpawnEntry.can_rope(base)
		and _rng.randf() < Config.ROPE_SPAWN_SHARE
	):
		var span := _rng.randf_range(Config.ROPE_TIME_MIN, Config.ROPE_TIME_MAX)
		EnemyFactory.apply_entry(body, {"entry": &"rope", "rope_span": span, "spawn_to": spot})
		return
	var hid := _hide_behind(spot)
	via = &"cover" if hid.distance_to(spot) > 0.4 else via
	EnemyFactory.apply_entry(body, {"entry": via, "hide_at": hid})


## Ставит тело сбоку ближайшего ящика, не на открытом месте.
func _hide_behind(spot: Vector3) -> Vector3:
	var best := spot
	var score := 4.0
	for node in get_tree().get_nodes_in_group(&"covers"):
		var cover := node as Node3D
		if cover == null:
			continue
		var d := cover.global_position.distance_to(spot)
		if d < score:
			score = d
			var away := cover.global_position - Vector3.ZERO
			away.y = 0.0
			if away.length_squared() < 0.01:
				away = Vector3.RIGHT
			best = cover.global_position + away.normalized() * 1.1
			best.y = spot.y
	return Steer.inside(best, 1.2)


## Ставит кривую помещения и счётчики натиска.
func _arm_curve(picked: Dictionary) -> void:
	curve = picked.duplicate(true)
	_waves_total = _pending_waves.size()
	_waves_done = 0
	_in_burst = 0
	_clear_pause()


## Пиковая пауза: появления нет, тела стоят, пока не кончится таймер.
func _start_pause() -> void:
	tension_pause = true
	_pause_left = float(curve.get("pause", Config.CURVE_PEAK_PAUSE_EARLY))
	_wave_gap = 0.0


## Снимает паузу при конце боя или новой стычке.
func _clear_pause() -> void:
	tension_pause = false
	_pause_left = 0.0


## Бой идёт, появление имеет смысл.
func _match_running() -> bool:
	return RunState.is_running(get_tree())
