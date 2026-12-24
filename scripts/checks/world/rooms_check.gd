## Комнаты G1: схемы, размеры, коридоры, просвет, двери, повтор кода. 1000×3.
## Проверка, в игру не входит. Док: docs/ARCHETYPES.md
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Archetypes := preload("res://scripts/data/archetypes.gd")
const Layout := preload("res://scripts/world/room/layout.gd")
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
const RoomGraph := preload("res://scripts/world/room/room_graph.gd")


func _init() -> void:
	var bad := 0
	var why: Dictionary = { }
	var per: Dictionary = { }
	var examples: Dictionary = { }
	for biome: int in 3:
		for code: int in 1000:
			var rng := RandomNumberGenerator.new()
			rng.seed = code * 17 + biome * 1009 + 3
			var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = code * 17 + biome * 1009 + 3
			var copy: Dictionary = Layout.make_arena(rng2, biome, Config.ARENA_SIZE_SMALL, 2)
			if _sig(built) != _sig(copy):
				bad += _fail("%d/%d повтор" % [biome, code], why)
			bad += _row(built, biome, code, why)
			var id := StringName(built.get("archetype", &""))
			var scheme := StringName(built.get("scheme", &""))
			var pack: Dictionary = per.get(id, _empty_pack())
			pack["n"] = int(pack["n"]) + 1
			pack["rooms"] = int(pack["rooms"]) + (built.get("rooms", []) as Array).size()
			pack["halls"] = int(pack["halls"]) + (built.get("corridors", []) as Array).size()
			pack["covers"] = int(pack["covers"]) + (built.get("covers", []) as Array).size()
			pack["enemy"] = int(pack["enemy"]) + (built.get("enemy_doors", []) as Array).size()
			var clear := 0.0
			for hall: Dictionary in built.get("corridors", []):
				clear += float(hall.get("clear_m", 0.0))
			pack["clear"] = float(pack["clear"]) + clear
			per[id] = pack
			var seen: Dictionary = examples.get(id, { })
			if not seen.has(scheme):
				seen[scheme] = code
				examples[id] = seen
	for id: StringName in Archetypes.BY_BIOME[0] + Archetypes.BY_BIOME[1] + Archetypes.BY_BIOME[2]:
		var spec: Dictionary = Archetypes.room_spec(id)
		var pack: Dictionary = per.get(id, _empty_pack())
		var n := maxi(1, int(pack["n"]))
		print(
			(
				"ROOMS %s n=%d rooms_avg=%.2f halls_avg=%.2f covers_avg=%.1f "
				+ "enemy_avg=%.1f clear_sum=%.1f schemes=%s"
			)
			% [
				String(id),
				n,
				float(int(pack["rooms"])) / float(n),
				float(int(pack["halls"])) / float(n),
				float(int(pack["covers"])) / float(n),
				float(int(pack["enemy"])) / float(n),
				float(pack["clear"]) / float(n),
				str(spec.get("schemes", [])),
			]
		)
		for scheme: StringName in spec.get("schemes", []):
			var got: Dictionary = examples.get(id, { })
			if not got.has(scheme):
				bad += _fail("%s нет схемы %s" % [String(id), String(scheme)], why)
			else:
				print("ROOMS example %s %s code=%d" % [String(id), String(scheme), int(got[scheme])])
	print("ROOMS bad=%d" % bad)
	for key: String in why.keys():
		print("ROOMS why %s %d" % [key, int(why[key])])
	if bad != 0:
		push_error("комнаты разошлись с таблицей")
		quit(1)
		return
	print("ROOMS_EXIT 0")
	quit(0)


func _empty_pack() -> Dictionary:
	return { "n": 0, "rooms": 0, "halls": 0, "covers": 0, "enemy": 0, "clear": 0.0 }


func _row(built: Dictionary, biome: int, code: int, why: Dictionary) -> int:
	var id := StringName(built.get("archetype", &""))
	var spec: Dictionary = Archetypes.room_spec(id)
	var rooms: Array = built.get("rooms", [])
	if rooms.size() < int(spec["rooms_min"]) or rooms.size() > int(spec["rooms_max"]):
		return _fail("комнат", why)
	var schemes: Array = spec.get("schemes", [])
	if not schemes.has(StringName(built.get("scheme", &""))):
		return _fail("схема", why)
	if not (built.get("partitions", []) as Array).is_empty():
		return _fail("перегородки", why)
	if not RoomShape.connected(built.get("mask", { })):
		return _fail("связность", why)
	var large := 0
	for room: Dictionary in rooms:
		var w := float(int(room["w"])) * Config.GRID_STEP
		var h := float(int(room["h"])) * Config.GRID_STEP
		var kind := StringName(room.get("kind", &""))
		if kind == &"large":
			large += 1
			if not _side_ok(w, Config.ROOM_LARGE_M) or not _side_ok(h, Config.ROOM_LARGE_M):
				return _fail("большая", why)
		else:
			if not _side_ok(w, Config.ROOM_SMALL_M) or not _side_ok(h, Config.ROOM_SMALL_M):
				return _fail("малая", why)
	if large < 1 or large > 2:
		return _fail("больших", why)
	var tech := id == &"sh_hall"
	for hall: Dictionary in built.get("corridors", []):
		var clear := float(hall.get("clear_m", 0.0))
		var want := Config.HALL_CLEAR_M if tech else Config.CORRIDOR_CLEAR_M
		if absf(clear - want) > 0.01:
			return _fail("просвет", why)
		if bool(hall.get("tech", false)) != tech:
			return _fail("вид", why)
		var ncells: int = (hall.get("cells", { }) as Dictionary).size()
		var cw := Config.CORRIDOR_TECH_CELLS if tech else Config.CORRIDOR_WIDE_CELLS
		var length := float(ncells / maxi(1, cw)) * Config.GRID_STEP
		var ok_short := length + 0.01 >= Config.CORRIDOR_LEN_M.x and length - 0.01 <= Config.CORRIDOR_LEN_M.y
		var ok_long := length + 0.01 >= Config.CORRIDOR_LONG_M.x and length - 0.01 <= Config.CORRIDOR_LONG_M.y
		if not ok_short and not ok_long:
			return _fail("длина", why)
	var entry: Dictionary = built.get("entry_door", { })
	if entry.is_empty() or (built.get("player_doors", []) as Array).is_empty():
		return _fail("вход", why)
	var enemy: Array = built.get("enemy_doors", [])
	if enemy.size() < 2:
		return _fail("враг", why)
	var start := _in(built, entry)
	var enemy_rooms: Dictionary = { }
	var start_i := int(built.get("start_room", 0))
	for door: Dictionary in enemy:
		if RoomGraph.straight_open(built.get("mask", { }), _in(built, door), start):
			return _fail("прямая", why)
		var di := _room_of(built, Vector2i(int(door.get("x", 0)), int(door.get("z", 0))))
		if di == start_i:
			return _fail("враг_старт", why)
		enemy_rooms[di] = true
	if enemy_rooms.size() < 2:
		return _fail("враг_комнат", why)
	if int(built.get("layout_ver", 0)) != Config.LAYOUT_VER:
		return _fail("ver", why)
	return 0


func _side_ok(meters: float, pool: Array[float]) -> bool:
	for v: float in pool:
		if is_equal_approx(meters, v):
			return true
	return false


func _in(built: Dictionary, door: Dictionary) -> Vector2i:
	return RoomGraph.door_inward(door)


func _room_of(built: Dictionary, cell: Vector2i) -> int:
	var zone_of: Dictionary = built.get("zone_of", { })
	return int(zone_of.get(cell, -1))


func _sig(built: Dictionary) -> String:
	return "%s|%s|%d|%d" % [
		String(built.get("archetype", &"")),
		String(built.get("scheme", &"")),
		(built.get("rooms", []) as Array).size(),
		(built.get("mask", { }) as Dictionary).size(),
	]


func _fail(why: String, tally: Dictionary = { }) -> int:
	tally[why] = int(tally.get(why, 0)) + 1
	if int(tally[why]) <= 3:
		push_error(why)
	return 1
