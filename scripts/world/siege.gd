## Осада: три помещения без перезагрузки, волны по таймеру, эвакуация.
## Фонарь не активен. Командиров объекта нет. Гарнизонов нет.
## Док: docs/GLOSSARY.md; docs/IMPLEMENTED.md › Мир и состояния
extends Node

const Config := preload("res://scripts/data/config.gd")
const Director := preload("res://scripts/world/director.gd")
const CrateScript := preload("res://scripts/world/siege_crate.gd")
const Relics := preload("res://scripts/data/relics.gd")
const PickupScript := preload("res://scripts/world/pickup.gd")

## Проверка без flow.
var test_on: bool = false
var wave: int = 0
var wave_max: int = Config.SIEGE_WAVES
var next_in: float = Config.SIEGE_FIRST_DELAY
var follow_left: float = 0.0
var room: int = 0
var final_left: float = -1.0
var biome: int = 0
var _layout: Dictionary = {}
var _spawns: Array = []
var _wave_left: Dictionary = {}
var _wait: Array = []
var _looter: int = 0
var _loot_left: float = 0.0
var _rng := RandomNumberGenerator.new()
var _started: bool = false
var _done: bool = false
var _static_mid: bool = false
var _static_last: bool = false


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


## Сетка трёх помещений и точек в дверях.
func make_layout(biome_id: int, rng: RandomNumberGenerator) -> Dictionary:
	biome = biome_id
	_rng = rng
	var covers: Array = []
	_stamp(covers, -6, 0)
	_stamp(covers, 0, 1)
	_stamp(covers, 6, 2)
	_spawns = [
		{"x": -8, "z": -4, "room": 0},
		{"x": -8, "z": 0, "room": 0},
		{"x": -8, "z": 4, "room": 0},
		{"x": -2, "z": -5, "room": 1},
		{"x": 0, "z": -5, "room": 1},
		{"x": 2, "z": -5, "room": 1},
		{"x": 8, "z": -3, "room": 2},
		{"x": 8, "z": 3, "room": 2},
	]
	_layout = {
		"biome": biome_id,
		"radius": Config.ARENA_SIZE_MEDIUM,
		"covers": covers,
		"hazards": [],
		"doors": [],
		"spawns": _spawns,
		"player": {"x": -6, "z": 0},
		"blocked": {},
	}
	return _layout


## Укрытия одной зоны. Опасностей нет.
func _stamp(covers: Array, origin_x: int, _zone: int) -> void:
	for cell: Array in [[-2, -2], [2, -2], [-2, 2], [2, 2], [0, 0]]:
		covers.append({"kind": &"box", "x": origin_x + int(cell[0]), "z": int(cell[1])})
	covers.append({"kind": &"column", "x": origin_x, "z": -3})
	covers.append({"kind": &"column", "x": origin_x, "z": 3})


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
	next_in = Config.SIEGE_FIRST_DELAY
	follow_left = 0.0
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


## Точки спавна комнаты, где сейчас игрок.
func spawn_points() -> Array:
	var points: Array = []
	for row: Dictionary in _spawns:
		if int(row.get("room", 0)) != room:
			continue
		points.append(Vector3(float(row["x"]) * Config.GRID_STEP, 0.9, float(row["z"]) * Config.GRID_STEP))
	return points


## Живых на поле.
func alive_count() -> int:
	return get_tree().get_nodes_in_group(&"enemies").size()


## Можно выпустить ещё одно тело.
func can_spawn() -> bool:
	return alive_count() < Config.SIEGE_ALIVE_CAP


## Пауза следования 3–5 с, без гарнизона.
func holding() -> bool:
	return follow_left > 0.0


## Центр помещения.
func room_center(index: int) -> Vector3:
	var x := -12.0
	if index == 1:
		x = 0.0
	elif index == 2:
		x = 12.0
	return Vector3(x, 0.9, 0.0)


## Помещение по координате.
func room_at(place: Vector3) -> int:
	if place.x < -6.0:
		return 0
	if place.x < 6.0:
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
	if wave >= wave_max and _wave_left.is_empty() and _wait.is_empty() and alive_count() == 0:
		_evacuate()


## Игрок сменил помещение — все идут следом после паузы.
func _track_room() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var now := room_at(player.global_position)
	if now == room:
		return
	room = now
	follow_left = _rng.randf_range(Config.SIEGE_FOLLOW_MIN, Config.SIEGE_FOLLOW_MAX)


func _release_wave() -> void:
	wave += 1
	var gap := _rng.randf_range(Config.SIEGE_WAVE_MIN, Config.SIEGE_WAVE_MAX)
	next_in = gap if wave < wave_max else 9999.0
	var pack: Array = Director.plan_siege(wave, wave_max, _rng)
	_wave_left[wave] = pack.size()
	if wave >= wave_max:
		final_left = Config.SIEGE_FINAL_TIMEOUT
	for kind: Variant in pack:
		_wait.append({"kind": String(kind), "wave": wave})
	_flush_wait()
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.set(&"wave", wave)
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud != null:
		hud.call(&"show_event", "Волна %d из %d" % [wave, wave_max])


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
			_maybe_crate(index)
	if wave >= wave_max and _wave_left.is_empty() and alive_count() <= 1:
		_evacuate()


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
	weapon.call(&"add_scrap", _rng.randi_range(low, high))


func _maybe_crate(index: int) -> void:
	if index >= wave_max:
		return
	if not crate_waves(wave_max).has(index):
		return
	_spawn_crate(room_center(room), &"wave", index)


func _place_static_crates() -> void:
	if not _static_mid:
		_spawn_crate(room_center(1), &"mid", 0)
		_static_mid = true
	if not _static_last:
		_spawn_crate(room_center(2), &"last", 0)
		_static_last = true


func _spawn_crate(place: Vector3, kind: StringName, wave_n: int) -> void:
	var crate := Node3D.new()
	crate.set_script(CrateScript)
	crate.set(&"crate_kind", kind)
	crate.set(&"wave_n", wave_n)
	crate.set(&"third", third(maxi(1, wave_n), wave_max) if kind == &"wave" else (1 if kind == &"mid" else 2))
	get_parent().add_child(crate)
	crate.global_position = Vector3(place.x, 0.4, place.z)


## Удержание у ящика: не стреляет, уязвим.
func tick_actor(body: CharacterBody3D, _player: Node3D, pace: float) -> bool:
	if not active() or int(body.get(&"hp")) <= 0:
		return false
	if holding():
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
		_loot_left = _rng.randf_range(Config.SIEGE_LOOT_MIN, Config.SIEGE_LOOT_MAX)
	if _looter != body.get_instance_id():
		return false
	body.velocity = Vector3.ZERO
	body.move_and_slide()
	if _loot_left > 0.0:
		return true
	_looter = 0
	body.set_meta(&"siege_loot", true)
	return false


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
	var scene := get_tree().current_scene
	if scene != null:
		scene.call(&"spawn_pickup", &"ammo", place, 8, 0.0)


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


func _match_running() -> bool:
	var scene := get_tree().current_scene
	return scene != null and bool(scene.call(&"is_running"))
