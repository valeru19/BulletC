## Повтор кода операции: карта, свет ночи, раскладка осады, шесть потоков; стартовый ствол генерацию не сдвигает.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/runtime/streams.gd, scripts/world/room/layout.gd, scripts/world/night/night.gd, scripts/world/siege/siege.gd, scripts/data/relics.gd, scripts/runtime/loadout.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает streams.gd.
const Streams := preload("res://scripts/runtime/streams.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает night.gd.
const NightScript := preload("res://scripts/world/night/night.gd")
## Подключает siege.gd.
const SiegeScript := preload("res://scripts/world/siege/siege.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает loadout.gd.
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")

## Служебное поле стенда проверки.
var _codes: Array = [42, 7, 999999]
## Служебное поле стенда проверки.
var _modes: Array = ["operation", "night", "siege"]

## Прогон уже запущен.
var _ran := false


## Один раз сравнивает снимки кодов 42, 7, 999999 по трём сценариям и отдельно ствол smg против пустого старта.
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var bad := 0
	for code: int in _codes:
		for mode: String in _modes:
			bad += _pair(code, StringName(mode))
		bad += _kit_independent(code)
	print(
		(
			"SEED compared=map_nodes,reach,lit,siege_zones,"
			+ "stream_seeds,arena_sample,enemy_sample,loot_after_map"
		)
	)
	print("SEED bad=%d" % bad)
	if bad != 0:
		quit(1)
		return true
	print("SEED_EXIT 0")
	quit(0)
	return true


## Два снимка одного кода и сценария должны совпасть.
func _pair(code: int, mode: StringName) -> int:
	var a := _snap(code, mode, &"")
	var b := _snap(code, mode, &"")
	return _diff(code, mode, a, b, "replay")


## Снимок операции без второго ствола совпадает со снимком со стволом smg.
func _kit_independent(code: int) -> int:
	var empty := _snap(code, &"operation", &"")
	var smg := _snap(code, &"operation", &"smg")
	return _diff(code, &"operation", empty, smg, "kit")


## Открывает потоки кода, строит карту, при ночи — освещённые помещения, при осаде — отпечаток раскладки, затем читает броски потоков.
func _snap(code: int, mode: StringName, gun: StringName) -> Dictionary:
	var streams: RefCounted = Streams.new()
	streams.open(code)
	var map: Dictionary = Layout.make_map(streams.map)
	var lit: Array = []
	if mode == &"night":
		for floor_row: Dictionary in map.get("floors", []):
			var nodes: Array = floor_row.get("nodes", [])
			var picked: PackedInt32Array = NightScript.pick_lit(nodes, streams.map)
			lit.append(_ints(picked))
	var siege_hash := ""
	if mode == &"siege":
		var siege := Node.new()
		siege.set_script(SiegeScript)
		root.add_child(siege)
		var biome := 0
		var floors: Array = map.get("floors", [])
		if not floors.is_empty():
			biome = int(floors[0].get("biome", 0))
		var layout: Dictionary = siege.call(&"make_layout", biome, streams.arena)
		siege_hash = _siege_key(layout)
		siege.free()
	if gun != &"":
		var board := Node.new()
		board.set_script(LoadoutScript)
		root.add_child(board)
		board.call(&"prepare_kits", streams.loot)
		board.free()
	var loot_roll := int(streams.loot.randi())
	return {
		"map": _map_key(map),
		"reach": Layout.map_reaches_boss(map),
		"lit": str(lit),
		"siege": siege_hash,
		"seeds": _stream_seeds(streams),
		"arena": streams.arena.randi(),
		"enemy": streams.enemy.randi(),
		"event": streams.event.randi(),
		"cosmetic": streams.cosmetic.randi(),
		"loot": loot_roll,
		"kit": String(Relics.KITS[0].get("weapon", &"")) if gun == &"" else String(gun),
	}


## Сравнивает поля двух снимков и печатает SEED_OK; расхождение пишет в журнал.
func _diff(code: int, mode: StringName, a: Dictionary, b: Dictionary, tag: String) -> int:
	var bad := 0
	for key: String in [
		"map",
		"reach",
		"lit",
		"siege",
		"seeds",
		"arena",
		"enemy",
		"event",
		"cosmetic",
		"loot",
	]:
		if str(a[key]) != str(b[key]):
			push_error("%s code=%d mode=%s field=%s" % [tag, code, String(mode), key])
			bad += 1
	print(
		"SEED_OK code=%d mode=%s tag=%s map=%s lit=%s siege=%s"
		% [
			code,
			String(mode),
			tag,
			String(a["map"]).substr(0, 24),
			String(a["lit"]),
			String(a["siege"]).substr(0, 16),
		]
	)
	return bad


## Строка карты: число объектов, число помещений, тип и связи каждого узла.
func _map_key(map: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var floors: Array = map.get("floors", [])
	parts.append("floors=%d" % floors.size())
	for floor_row: Dictionary in floors:
		var nodes: Array = floor_row.get("nodes", [])
		parts.append("n=%d" % nodes.size())
		for node: Dictionary in nodes:
			var nxt: Array = node.get("next", [])
			parts.append("%s:%s" % [String(node.get("type", "")), ",".join(_to_s(nxt))])
	return "|".join(parts)


## Отпечаток осады: укрытия, появление и позиции стен.
func _siege_key(layout: Dictionary) -> String:
	var bits: PackedStringArray = PackedStringArray()
	for row: Dictionary in layout.get("covers", []):
		bits.append("c:%s:%d:%d" % [String(row.get("kind", "")), int(row["x"]), int(row["z"])])
	for row: Dictionary in layout.get("spawns", []):
		bits.append("s:%d:%d:%d" % [int(row["x"]), int(row["z"]), int(row.get("room", 0))])
	for wall: Dictionary in layout.get("walls", []):
		var pos: Vector3 = wall["pos"]
		bits.append("w:%.2f:%.2f" % [pos.x, pos.z])
	return "|".join(bits)


## Сиды шести генераторов через запятую.
func _stream_seeds(streams: RefCounted) -> String:
	return "%d,%d,%d,%d,%d,%d" % [
		int(streams.map.seed),
		int(streams.arena.seed),
		int(streams.enemy.seed),
		int(streams.loot.seed),
		int(streams.event.seed),
		int(streams.cosmetic.seed),
	]


## Числа массива через запятую.
func _ints(values: PackedInt32Array) -> String:
	var bits: PackedStringArray = PackedStringArray()
	for n: int in values:
		bits.append(str(n))
	return ",".join(bits)


## Целые значения массива как строки.
func _to_s(values: Array) -> PackedStringArray:
	var bits: PackedStringArray = PackedStringArray()
	for n: Variant in values:
		bits.append(str(int(n)))
	return bits
