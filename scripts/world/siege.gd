## Осада: три помещения в ряд, волны по таймеру, эвакуация.
## Фонарь не активен. Командиров объекта нет. Гарнизонов нет.
## Раскладка укрытий и дверей 3/3/2 — поток арены кода операции. Раздел B: пауза групп 40–60 с.
## Связан с: director.gd (состав), siege_crate.gd, main.gd (сборка оболочки).
## Док: docs/GLOSSARY.md; docs/IMPLEMENTED.md › Мир и состояния
extends Node

const Config := preload("res://scripts/data/config.gd")
const Director := preload("res://scripts/world/director.gd")
const CrateScript := preload("res://scripts/world/siege_crate.gd")
const DoorScript := preload("res://scripts/world/siege_door.gd")
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Проверка без flow.
var test_on: bool = false
var wave: int = 0
var wave_max: int = Config.SIEGE_WAVES
var next_in: float = Config.SIEGE_FIRST_DELAY
var follow_left: float = 0.0
var room: int = 0
var final_left: float = -1.0
var biome: int = 0
var _layout: Dictionary = { }
var _spawns: Array = []
var _wave_left: Dictionary = { }
var _wait: Array = []
var _looter: int = 0
var _loot_left: float = 0.0
var _rng := RandomNumberGenerator.new()
var _loot := RandomNumberGenerator.new()
var _hold: Dictionary = { }
var _started: bool = false
var _done: bool = false
var _static_mid: bool = false
var _static_last: bool = false
## Сдвиг прохода по Z, метры. Пишет make_layout из того же потока.
var _pass_shift: float = 0.0


## Группа siege.
func _ready() -> void:
	add_to_group(&"siege")
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.connect(&"enemy_killed", _on_killed)


## Сценарий осады.
func active() -> bool:
	if test_on:
		return true
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return false
	return StringName(flow.get(&"mode")) == &"siege"


## Сколько волн: 12 или 16.
func waves_for(difficulty: StringName) -> int:
	return Config.SIEGE_WAVES_HARD if difficulty == &"hard" else Config.SIEGE_WAVES


## Волны, после которых ящик: 4 и 8, на повышенной ещё 12.
static func crate_waves(wave_max: int) -> PackedInt32Array:
	var out := PackedInt32Array([4, 8])
	if wave_max >= Config.SIEGE_WAVES_HARD:
		out.append(12)
	return out


## Треть волн: 0 склад, 1 цех, 2 двор.
static func third(wave: int, wave_max: int) -> int:
	var cap := maxi(1, wave_max)
	if wave * 3 <= cap:
		return 0
	if wave * 3 <= cap * 2:
		return 1
	return 2


## Сетка трёх помещений. Укрытия, проход и спавн 3/3/2 — из переданного потока.
func make_layout(biome_id: int, rng: RandomNumberGenerator) -> Dictionary:
	biome = biome_id
	_rng = rng
	_pass_shift = float(rng.randi_range(-1, 1)) * Config.GRID_STEP
	var taken: Dictionary = { Vector2i(-8, 0): true }
	_spawns = _stamp_spawns(rng, taken)
	var covers: Array = []
	_stamp_start(covers, rng, taken)
	_stamp_mid(covers, rng, taken)
	_stamp_last(covers, rng, taken)
	var blocked: Dictionary = { }
	_block_wall(blocked, -4)
	_block_wall(blocked, 4)
	_layout = {
		"biome": biome_id,
		"radius": Config.SIEGE_GRID_SPAN,
		"span": Config.SIEGE_GRID_SPAN,
		"covers": covers,
		"hazards": [],
		"doors": _spawns.duplicate(true),
		"spawns": _spawns,
		"player": { "x": -8, "z": 0 },
		"blocked": blocked,
		"walls": _wall_boxes(),
	}
	return _layout


## Двери спавна на внешних стенах: 3 / 3 / 2.
func _stamp_spawns(rng: RandomNumberGenerator, taken: Dictionary) -> Array:
	var rows: Array = []
	for z: int in _pick_ints([-3, -2, -1, 0, 1, 2, 3], 3, rng):
		rows.append({ "x": -12, "z": z, "room": 0 })
		taken[Vector2i(-12, z)] = true
	var mid_z := -4 if rng.randi_range(0, 1) == 0 else 4
	for x: int in _pick_ints([-2, -1, 0, 1, 2], 3, rng):
		rows.append({ "x": x, "z": mid_z, "room": 1 })
		taken[Vector2i(x, mid_z)] = true
	for z: int in _pick_ints([-3, -2, -1, 0, 1, 2, 3], 2, rng):
		rows.append({ "x": 12, "z": z, "room": 2 })
		taken[Vector2i(12, z)] = true
	return rows


## Стартовое: 8 ящиков и 2 колонны.
func _stamp_start(covers: Array, rng: RandomNumberGenerator, taken: Dictionary) -> void:
	var cells: Array = _pick_cells(-11, -7, -3, 3, 10, rng, taken)
	_emit_covers(covers, cells, 8, false)


## Промежуточное: 5 ящиков и колонна, та же прочность каталога.
func _stamp_mid(covers: Array, rng: RandomNumberGenerator, taken: Dictionary) -> void:
	var cells: Array = _pick_cells(-2, 2, -3, 3, 6, rng, taken)
	_emit_covers(covers, cells, 5, false)


## Последнее: 2 ящика и колонна.
func _stamp_last(covers: Array, rng: RandomNumberGenerator, taken: Dictionary) -> void:
	var cells: Array = _pick_cells(7, 11, -3, 3, 3, rng, taken)
	_emit_covers(covers, cells, 2, false)


## Ящики, затем колонны. Прочность из каталога, без удвоения в среднем помещении.
func _emit_covers(covers: Array, cells: Array, boxes: int, _mid: bool) -> void:
	for index: int in cells.size():
		var cell: Vector2i = cells[index]
		var row: Dictionary = {
			"kind": &"box" if index < boxes else &"column",
			"x": cell.x,
			"z": cell.y,
		}
		covers.append(row)


## Клетки перегородки, кроме прохода ширины SIEGE_PASS со сдвигом _pass_shift.
func _block_wall(blocked: Dictionary, grid_x: int) -> void:
	var half := int(round(Config.SIEGE_HALF_Z / Config.GRID_STEP))
	var half_open := Config.SIEGE_PASS * 0.5
	for z in range(-half, half + 1):
		var zm := float(z) * Config.GRID_STEP
		if absf(zm - _pass_shift) <= half_open:
			continue
		blocked[Vector2i(grid_x, z)] = "W"


## Ящики стен: контур и перегородки. Проход той же ширины, сдвиг по потоку.
func _wall_boxes() -> Array:
	var t := Config.WALL_THICKNESS
	var h := Config.WALL_HEIGHT
	var hx := Config.SIEGE_HALF_X
	var hz := Config.SIEGE_HALF_Z
	var opening := Config.SIEGE_PASS
	var lift := h * 0.5
	var along_x := hx * 2.0 + t
	var side := hz * 2.0
	var half_open := opening * 0.5
	var south := clampf(_pass_shift - half_open + hz, t, side - t)
	var north := clampf(hz - (_pass_shift + half_open), t, side - t)
	var south_z := -hz + south * 0.5
	var north_z := hz - north * 0.5
	return [
		{ "size": Vector3(along_x, h, t), "pos": Vector3(0.0, lift, -hz - t * 0.5) },
		{ "size": Vector3(along_x, h, t), "pos": Vector3(0.0, lift, hz + t * 0.5) },
		{ "size": Vector3(t, h, side), "pos": Vector3(-hx - t * 0.5, lift, 0.0) },
		{ "size": Vector3(t, h, side), "pos": Vector3(hx + t * 0.5, lift, 0.0) },
		{ "size": Vector3(t, h, south), "pos": Vector3(-8.0, lift, south_z) },
		{ "size": Vector3(t, h, north), "pos": Vector3(-8.0, lift, north_z) },
		{ "size": Vector3(t, h, south), "pos": Vector3(8.0, lift, south_z) },
		{ "size": Vector3(t, h, north), "pos": Vector3(8.0, lift, north_z) },
	]


## Берёт count клеток из прямоугольника, без занятых.
func _pick_cells(
	x0: int,
	x1: int,
	z0: int,
	z1: int,
	count: int,
	rng: RandomNumberGenerator,
	taken: Dictionary,
) -> Array:
	var pool: Array = []
	for x: int in range(x0, x1 + 1):
		for z: int in range(z0, z1 + 1):
			var cell := Vector2i(x, z)
			if taken.has(cell):
				continue
			pool.append(cell)
	_shuffle(pool, rng)
	var out: Array = []
	var want := mini(count, pool.size())
	for index: int in want:
		var cell: Vector2i = pool[index]
		taken[cell] = true
		out.append(cell)
	return out


## n различных значений из списка.
func _pick_ints(pool: Array, count: int, rng: RandomNumberGenerator) -> Array:
	var copy: Array = pool.duplicate()
	_shuffle(copy, rng)
	var out: Array = []
	var want := mini(count, copy.size())
	for index: int in want:
		out.append(int(copy[index]))
	return out


## Перемешивает массив потоком кода.
func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for index: int in range(items.size() - 1, 0, -1):
		var slot := rng.randi_range(0, index)
		var hold: Variant = items[index]
		items[index] = items[slot]
		items[slot] = hold


## Старт боя осады.
func begin() -> void:
	if not active():
		return
	var flow := get_tree().get_first_node_in_group(&"flow")
	wave = 0
	wave_max = Config.SIEGE_WAVES
	if flow != null:
		wave_max = waves_for(StringName(flow.get(&"difficulty")))
		if flow.get("streams") != null:
			_rng = flow.get("streams").get("event")
			_loot = flow.get("streams").get("loot")
	next_in = Config.SIEGE_FIRST_DELAY
	follow_left = 0.0
	_hold.clear()
	final_left = -1.0
	_wave_left.clear()
	_wait.clear()
	_started = true
	_done = false
	_static_mid = false
	_static_last = false
	room = 0
	_place_static_crates()
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call(&"fight_siege")


## Точки спавна помещения, где сейчас игрок.
func spawn_points() -> Array:
	var points: Array = []
	for row: Dictionary in _spawns:
		if int(row.get("room", 0)) != room:
			continue
		points.append(
			Vector3(float(row["x"]) * Config.GRID_STEP, 0.9, float(row["z"]) * Config.GRID_STEP)
		)
	return points


## Живых на поле.
func alive_count() -> int:
	return get_tree().get_nodes_in_group(&"enemies").size()


## Можно выпустить ещё одно тело. Свой потолок 90, не ROOM_LIVE_CAP операции.
func can_spawn() -> bool:
	return alive_count() < Config.SIEGE_ALIVE_CAP


## Кто-то ещё задержан после смены помещения.
func holding() -> bool:
	return follow_left > 0.0 or not _hold.is_empty()


## Это тело в другом помещении и ещё стоит.
func held(body: Node) -> bool:
	if body == null:
		return false
	return float(_hold.get(body.get_instance_id(), 0.0)) > 0.0


## Центр помещения.
func room_center(index: int) -> Vector3:
	var x := -16.0
	if index == 1:
		x = 0.0
	elif index == 2:
		x = 16.0
	return Vector3(x, 0.9, 0.0)


## Помещение по координате: перегородки на ±8 м.
func room_at(place: Vector3) -> int:
	if place.x < -8.0:
		return 0
	if place.x < 8.0:
		return 1
	return 2


## В текущем помещении нет противника.
func room_clear() -> bool:
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var body := node as Node3D
		if body != null and room_at(body.global_position) == room:
			return false
	return true


## Можно чинить: нет врагов в помещении, укрытие не уничтожено.
func can_repair() -> bool:
	return active() and room_clear()


## Кадр: таймер волн, следование, очередь сверх потолка.
func _process(delta: float) -> void:
	if not active() or not _started or _done:
		return
	if not _match_running():
		return
	_track_room()
	follow_left = maxf(0.0, follow_left - delta)
	_age_hold(delta)
	if _loot_left > 0.0:
		_loot_left -= delta
	next_in -= delta
	if next_in <= 0.0 and wave < wave_max:
		_release_wave()
	_flush_wait()
	if final_left >= 0.0:
		final_left -= delta
		if final_left <= 0.0:
			_evacuate()
			return
	if wave >= wave_max and _wait.is_empty() and alive_count() == 0:
		_evacuate()


## Игрок сменил помещение: задерживаются только враги в другом помещении.
func _track_room() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var now := room_at(player.global_position)
	if now == room:
		return
	room = now
	var delay := _rng.randf_range(Config.SIEGE_FOLLOW_MIN, Config.SIEGE_FOLLOW_MAX)
	follow_left = delay
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var body := node as Node3D
		if body == null:
			continue
		if room_at(body.global_position) == room:
			continue
		_hold[body.get_instance_id()] = delay


## Снимает задержку следования по телам.
func _age_hold(delta: float) -> void:
	var drop: Array[int] = []
	for id: Variant in _hold.keys():
		var left := float(_hold[id]) - delta
		if left <= 0.0:
			drop.append(int(id))
		else:
			_hold[id] = left
	for id: int in drop:
		_hold.erase(id)


## Следующая группа: состав из director, очередь сверх потолка живых.
func _release_wave() -> void:
	wave += 1
	var gap := _rng.randf_range(Config.SIEGE_WAVE_MIN, Config.SIEGE_WAVE_MAX)
	next_in = gap if wave < wave_max else 9999.0
	var pack: Array = Director.plan_siege(wave, wave_max, _rng)
	_wave_left[wave] = pack.size()
	if wave >= wave_max:
		final_left = Config.SIEGE_FINAL_TIMEOUT
	for kind: Variant in pack:
		_wait.append({ "kind": String(kind), "wave": wave })
	_flush_wait()
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.set(&"wave", wave)
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.call(&"show_event", "Волна %d из %d" % [wave, wave_max])


## Выпускает очередь в двери текущего помещения, пока живых меньше потолка.
func _flush_wait() -> void:
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves == null:
		return
	var points := spawn_points()
	if points.is_empty():
		return
	var cursor := 0
	while not _wait.is_empty() and can_spawn():
		var row: Dictionary = _wait.pop_front()
		var spot: Vector3 = points[cursor % points.size()]
		cursor += 1
		var body: Node = waves.call(&"spawn_extra", String(row["kind"]), spot)
		if body != null:
			body.set_meta(&"siege_wave", int(row["wave"]))
		else:
			_count_missed(int(row["wave"]))


## Спавн не вышел: группу всё равно считаем, иначе эвакуация зависает.
func _count_missed(index: int) -> void:
	if not _wave_left.has(index):
		return
	_wave_left[index] = int(_wave_left[index]) - 1
	if int(_wave_left[index]) <= 0:
		_wave_left.erase(index)
		if _group_gone(index):
			_maybe_crate(index)


## Сигнал убийства: ящик после группы и Средства.
func _on_killed(_kind: StringName, place: Vector3, _ap: bool) -> void:
	if not active():
		return
	var body: Node = null
	var best := 1.2
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if int(node.get(&"hp")) > 0:
			continue
		var actor := node as Node3D
		if actor == null:
			continue
		var d := actor.global_position.distance_to(place)
		if d < best:
			best = d
			body = node
	if body == null:
		return
	note_death(body, place)


## Смерть: ящик после группы, Средства, эвакуация.
func note_death(body: Node, place: Vector3) -> void:
	if not active():
		return
	_pay_scrap(body)
	if body.has_meta(&"siege_loot"):
		drop_loot(place)
	var index := int(body.get_meta(&"siege_wave", 0))
	if _wave_left.has(index):
		_wave_left[index] = int(_wave_left[index]) - 1
		if int(_wave_left[index]) <= 0:
			_wave_left.erase(index)
			if _group_gone(index):
				_maybe_crate(index)
	if wave >= wave_max and _wave_left.is_empty() and alive_count() <= 1:
		_evacuate()


## Средства с трупа из потока добычи. Вилка ветерана отдельная.
func _pay_scrap(body: Node) -> void:
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon == null:
		return
	var kind := String(body.get(&"kind"))
	var low := Config.SIEGE_SCRAP_MIN
	var high := Config.SIEGE_SCRAP_MAX
	if kind == "elite" or kind == "officer":
		low = Config.SIEGE_ELITE_SCRAP_MIN
		high = Config.SIEGE_ELITE_SCRAP_MAX
	weapon.call(&"add_scrap", _loot.randi_range(low, high))


## Ящик после волн 4 и 8, на повышенной ещё 12. Не после последней группы.
func _maybe_crate(index: int) -> void:
	if index >= wave_max:
		return
	if not crate_waves(wave_max).has(index):
		return
	_spawn_crate(room_center(room), &"wave", index)


## Ящик в цехе и особый во дворе ставятся при старте, не после волн.
func _place_static_crates() -> void:
	if not _static_mid:
		_spawn_crate(room_center(1), &"mid", 0)
		_static_mid = true
	if not _static_last:
		_spawn_crate(room_center(2), &"last", 0)
		_static_last = true


## Ставит ящик. Содержимое крутит поток loot, не randf.
func _spawn_crate(place: Vector3, kind: StringName, wave_n: int) -> void:
	var crate := Node3D.new()
	crate.set_script(CrateScript)
	crate.set(&"crate_kind", kind)
	crate.set(&"wave_n", wave_n)
	var band := 2
	if kind == &"wave":
		band = third(maxi(1, wave_n), wave_max)
	elif kind == &"mid":
		band = 1
	crate.set(&"third", band)
	get_parent().add_child(crate)
	crate.global_position = Vector3(place.x, 0.4, place.z)


## Бросок из потока добычи.
func loot_roll() -> float:
	return _loot.randf()


## Целое из потока добычи.
func loot_index(count: int) -> int:
	if count <= 0:
		return 0
	return _loot.randi() % count


## Группа уничтожена, в том числе тела в очереди потолка.
func _group_gone(index: int) -> bool:
	if int(_wave_left.get(index, 0)) > 0:
		return false
	for row: Dictionary in _wait:
		if int(row.get("wave", 0)) == index:
			return false
	return true


## Стены, проходы и маркеры дверей спавна. Сцену не перезагружает.
func build_shell(host: Node) -> void:
	if host == null:
		return
	for box: Dictionary in _layout.get("walls", []):
		var body := StaticBody3D.new()
		body.add_to_group(&"siege_shell")
		body.collision_layer = Config.LAYER_WORLD
		body.collision_mask = 0
		var size: Vector3 = box["size"]
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_node.shape = shape
		body.add_child(shape_node)
		var mesh_node := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = size
		mesh_node.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = Config.WALL_COLOR
		mesh_node.material_override = material
		body.add_child(mesh_node)
		host.add_child(body)
		body.global_position = box["pos"]
	var floor_body := StaticBody3D.new()
	floor_body.add_to_group(&"siege_shell")
	floor_body.collision_layer = Config.LAYER_WORLD
	var floor_size := Vector3(
		Config.SIEGE_HALF_X * 2.0 + 2.0,
		Config.FLOOR_THICKNESS,
		Config.SIEGE_HALF_Z * 2.0 + 2.0,
	)
	var fshape := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = floor_size
	fshape.shape = fbox
	floor_body.add_child(fshape)
	host.add_child(floor_body)
	floor_body.global_position = Vector3(0.0, -Config.FLOOR_THICKNESS * 0.5, 0.0)
	for row: Dictionary in _spawns:
		var door := Node3D.new()
		door.set_script(DoorScript)
		door.set(&"room", int(row["room"]))
		host.add_child(door)
		door.global_position = Vector3(
			float(row["x"]) * Config.GRID_STEP,
			0.0,
			float(row["z"]) * Config.GRID_STEP,
		)


## Удержание у ящика: не стреляет, уязвим. Задержка следования — только чужое помещение.
func tick_actor(body: CharacterBody3D, _player: Node3D, pace: float) -> bool:
	if not active() or int(body.get(&"hp")) <= 0:
		return false
	if held(body):
		body.velocity = Vector3.ZERO
		body.move_and_slide()
		return true
	var crate := _near_crate(body)
	if crate == null:
		return false
	var offset := crate.global_position - body.global_position
	offset.y = 0.0
	if offset.length() > 1.4:
		body.velocity = offset.normalized() * pace
		body.move_and_slide()
		return true
	if _looter == 0:
		_looter = body.get_instance_id()
		_loot_left = _loot.randf_range(Config.SIEGE_LOOT_MIN, Config.SIEGE_LOOT_MAX)
	if _looter != body.get_instance_id():
		return false
	body.velocity = Vector3.ZERO
	body.move_and_slide()
	if _loot_left > 0.0:
		return true
	_looter = 0
	body.set_meta(&"siege_loot", true)
	return false


## Ближний ящик для мародёрства.
func _near_crate(body: Node3D) -> Node3D:
	var best: Node3D = null
	var best_d := 4.0
	for node in get_tree().get_nodes_in_group(&"siege_crates"):
		var crate := node as Node3D
		if crate == null:
			continue
		var d := body.global_position.distance_to(crate.global_position)
		if d < best_d:
			best_d = d
			best = crate
	return best


## Предмет с ящика при смерти мародёра.
func drop_loot(place: Vector3) -> void:
	var bag = null if SceneContext.current == null else SceneContext.current.loot
	if bag == null:
		var scene := get_tree().current_scene
		bag = null if scene == null else scene.get("loot")
	if bag != null:
		bag.spawn_pickup(&"ammo", place, 8, 0.0)


## Операция выполнена: эвакуация после последней группы или по таймеру.
func _evacuate() -> void:
	if _done:
		return
	_done = true
	var flow := get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	flow.set(&"victory", true)
	flow.set(&"reason", "Операция выполнена")
	flow.call(&"change", flow.State.RUN_END)


## Бой идёт: сцена в помещении, не пауза меню.
func _match_running() -> bool:
	var scene := get_tree().current_scene
	return scene != null and bool(scene.call(&"is_running"))
