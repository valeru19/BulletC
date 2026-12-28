## Кривая напряжения одного помещения: линейный рост или пики с паузой.
## Не спавнит тела и не считает урон. Выбор от кода операции и узла карты.
## Пики — 40% обычных боевых комнат. Элита и командиры всегда линейные.
## Атрибуты: kind (линейная / пики), progress (доля пути внутри объекта), pause, burst.
## Вложение: читает flow и карту; wave_manager (выпуск групп) держит выбранную кривую на бой.
## Док: docs/IMPLEMENTED.md › Враги и помещения
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Layout := preload("res://scripts/world/room/layout.gd")

const LINEAR := &"linear"
const PEAK := &"peak"


## Линейная кривая без карты: проверки без полного flow.
static func fallback() -> Dictionary:
	return {
		"kind": LINEAR,
		"progress": 0.0,
		"pause": Config.CURVE_PEAK_PAUSE_EARLY,
		"burst": Config.CURVE_PEAK_BURST_MIN,
		"gap0": Config.WAVE_PERIOD,
		"gap1": Config.CURVE_LINEAR_GAP_END,
	}


## Кривая текущего помещения. Повтор кода даёт ту же кривую.
static func from_tree(tree: SceneTree) -> Dictionary:
	if tree == null:
		return fallback()
	var flow := tree.get_first_node_in_group(&"flow")
	if flow == null:
		return fallback()
	var raw_seed: Variant = flow.get(&"seed_value")
	if raw_seed == null:
		return fallback()
	var seed_n := int(raw_seed)
	if seed_n <= 0:
		seed_n = 1
	var floor_n := 0
	var raw_floor: Variant = flow.get(&"floor_index")
	if raw_floor is int or raw_floor is float:
		floor_n = int(raw_floor)
	var node_n := 0
	var raw_node: Variant = flow.get(&"node_id")
	if raw_node is int or raw_node is float:
		node_n = maxi(int(raw_node), 0)
	var room_type: StringName = Layout.ROOM_COMBAT
	var layer := 0
	var layers := 6
	if flow.has_method(&"current_node"):
		var node: Variant = flow.call(&"current_node")
		if node is Dictionary and not (node as Dictionary).is_empty():
			var pack: Dictionary = node
			room_type = StringName(String(pack.get("type", Layout.ROOM_COMBAT)))
			layer = int(pack.get("layer", 0))
	if flow.has_method(&"_nodes"):
		var nodes: Variant = flow.call(&"_nodes")
		if nodes is Array and not (nodes as Array).is_empty():
			var last: Dictionary = (nodes as Array).back()
			layers = int(last.get("layer", layers - 1)) + 1
	return pick(seed_n, floor_n, node_n, room_type, layer, layers)


## Выбор кривой: пики только у обычной боевой комнаты, доля CURVE_PEAK_SHARE от кода.
static func pick(
	seed_n: int,
	floor_n: int,
	node_n: int,
	room_type: StringName,
	layer: int,
	layers: int,
) -> Dictionary:
	var progress := 0.0
	if layers > 1:
		progress = clampf(float(layer) / float(layers - 1), 0.0, 1.0)
	var hashed := _mix(seed_n, floor_n, node_n)
	var peak := false
	if ordinary_combat(room_type):
		peak = float(hashed % 1000) < Config.CURVE_PEAK_SHARE * 1000.0
	var pause := lerpf(Config.CURVE_PEAK_PAUSE_EARLY, Config.CURVE_PEAK_PAUSE_LATE, progress)
	var burst := Config.CURVE_PEAK_BURST_MIN
	if int(hashed / 1000) % 2 == 1:
		burst = Config.CURVE_PEAK_BURST_MAX
	var late := lerpf(1.0, Config.CURVE_LATE_GAP_SCALE, progress)
	return {
		"kind": PEAK if peak else LINEAR,
		"progress": progress,
		"pause": pause,
		"burst": burst,
		"gap0": Config.WAVE_PERIOD * late,
		"gap1": Config.CURVE_LINEAR_GAP_END * late,
		"hash": hashed,
	}


## Элита, командир группы и командир объекта идут линейной кривой, как спокойный бой.
static func elite_or_boss(room_type: StringName) -> bool:
	return (
		room_type == Layout.ROOM_ELITE
		or room_type == Layout.ROOM_MINIBOSS
		or room_type == Layout.ROOM_BOSS
	)


## Обычная боевая комната: здесь может выпасть пиковая кривая.
static func ordinary_combat(room_type: StringName) -> bool:
	return room_type == Layout.ROOM_COMBAT


## Пауза до следующей пачки. Линейная сжимается к концу. Пики: рывок, после натиска — пауза.
static func gap_after(curve: Dictionary, waves_done: int, waves_total: int, in_burst: int) -> float:
	var kind := StringName(String(curve.get("kind", LINEAR)))
	if kind == PEAK:
		var burst := int(curve.get("burst", Config.CURVE_PEAK_BURST_MIN))
		if in_burst >= burst:
			return float(curve.get("pause", Config.CURVE_PEAK_PAUSE_EARLY))
		return Config.CURVE_PEAK_BURST_GAP
	var t := 0.0
	if waves_total > 1:
		t = clampf(float(maxi(waves_done - 1, 0)) / float(waves_total - 1), 0.0, 1.0)
	return lerpf(
		float(curve.get("gap0", Config.WAVE_PERIOD)),
		float(curve.get("gap1", Config.CURVE_LINEAR_GAP_END)),
		t,
	)


## Следующий шаг — пауза пиковой комнаты, а не короткий рывок.
static func pause_next(curve: Dictionary, in_burst: int) -> bool:
	if StringName(String(curve.get("kind", LINEAR))) != PEAK:
		return false
	return in_burst >= int(curve.get("burst", Config.CURVE_PEAK_BURST_MIN))


## Пауза пиковой комнаты: тело стоит и не бьёт.
static func hold(body: Node) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	if not paused(body.get_tree()):
		return false
	var actor := body as CharacterBody3D
	if actor != null:
		actor.velocity = Vector3.ZERO
	return true


## Сейчас пиковая пауза: спавна нет, враги не активны.
static func paused(tree: SceneTree) -> bool:
	if tree == null:
		return false
	var waves := tree.get_first_node_in_group(&"waves")
	if waves == null:
		return false
	return waves.get(&"tension_pause") == true


## Смесь кода, объекта и узла. Потоки карты и врагов не сдвигает.
static func _mix(seed_n: int, floor_n: int, node_n: int) -> int:
	var x := seed_n * 374761393 + floor_n * 668265263 + node_n * 1274126177
	x = int(x ^ (x >> 13)) * 1274126177
	x = int(x ^ (x >> 16))
	return absi(x)
