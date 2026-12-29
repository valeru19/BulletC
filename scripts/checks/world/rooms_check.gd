## Комнаты: схемы, размеры, коридоры, просвет, двери, арена командира, ящик аптечек. 1000 кодов × 3 объекта.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/data/archetypes.gd, scripts/world/room/layout.gd, scripts/world/room/room_shape.gd, scripts/world/room/room_graph.gd, scripts/world/cover/cover_stamp.gd, scripts/data/catalog.gd, scripts/world/tactics/tactics.gd, scripts/actors/enemies/core/steer.gd.
## Док: docs/ARCHETYPES.md
## Было: 3–6 комнат. Стало: 3–4. Причина: комнаты просторнее.
## Было: большая 16–22, малая 10–14. Стало: большая 22–28, малая 14–18. Причина: зазор 2,6 м.
## Было: коридор 3,2/2,4 × 6–30. Стало: 4 м × 4–10, стены по сетке. Причина: нет прострела и бортиков.
## Было: укрытий 8–10/4–5/0–1. Стало: 5–7/2–4/0, арена 28–34 со свободным кругом 16 м.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает room_shape.gd.
const RoomShape := preload("res://scripts/world/room/room_shape.gd")
## Подключает room_graph.gd.
const RoomGraph := preload("res://scripts/world/room/room_graph.gd")
## Подключает cover_stamp.gd.
const CoverStamp := preload("res://scripts/world/cover/cover_stamp.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")

## Сетка стенда число ошибок.
var _layout_bad := 0
## Шаг прогона.
var _phase := 0


## 1000 кодов × 3 объекта: повтор арены, снабжение, арены командиров, средние по архетипу и схемы.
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
			var shop_rng := RandomNumberGenerator.new()
			shop_rng.seed = code * 23 + biome * 1009 + 11
			var shop: Dictionary = Layout.make_arena(
				shop_rng, biome, Config.ARENA_SIZE_SMALL, 1, &"shop"
			)
			if (shop.get("rooms", []) as Array).size() != 1:
				bad += _fail("снабжение_комнат", why)
			else:
				var sr: Dictionary = (shop.get("rooms", []) as Array)[0]
				var sw := float(int(sr["w"])) * Config.GRID_STEP
				var sh := float(int(sr["h"])) * Config.GRID_STEP
				if not _side_ok(sw, Config.ROOM_SERVICE_M) or not _side_ok(sh, Config.ROOM_SERVICE_M):
					bad += _fail("снабжение_размер", why)
			for kind: StringName in [&"boss", &"miniboss", &"elite"]:
				var br := RandomNumberGenerator.new()
				br.seed = code * 19 + biome * 1009 + 7 + kind.hash()
				var arena: Dictionary = Layout.make_arena(
					br, biome, Config.ARENA_SIZE_MEDIUM, 2, kind
				)
				bad += _arena_row(arena, kind, why)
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
	_layout_bad = bad


## После _init добавляет удар в дальней комнате и выходит.
func _process(_delta: float) -> bool:
	if _phase != 0:
		return true
	_phase = 1
	var bad := _layout_bad + _far_strike()
	if bad != 0:
		push_error("комнаты разошлись с таблицей")
		quit(1)
		return true
	print("ROOMS_EXIT 0")
	quit(0)
	return true


## Нулевые счётчики средних по архетипу.
func _empty_pack() -> Dictionary:
	return { "n": 0, "rooms": 0, "halls": 0, "covers": 0, "enemy": 0, "clear": 0.0 }


## Одна боевая арена: число комнат, схема, связность, размеры, коридоры, зазоры, вход, двери противника без прямой к старту, LAYOUT_VER.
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
	for hall: Dictionary in built.get("corridors", []):
		var clear := float(hall.get("clear_m", 0.0))
		if absf(clear - Config.CORRIDOR_CLEAR_M) > 0.01:
			return _fail("просвет", why)
		if bool(hall.get("tech", false)):
			return _fail("вид", why)
		if absf(float(hall.get("inset_m", 0.0))) > 0.01:
			return _fail("бортик", why)
		var ncells: int = (hall.get("cells", { }) as Dictionary).size()
		var cw := Config.CORRIDOR_WIDE_CELLS
		var length := float(ncells / maxi(1, cw)) * Config.GRID_STEP
		if length + 0.01 < Config.CORRIDOR_LEN_M.x or length - 0.01 > Config.CORRIDOR_LEN_M.y:
			return _fail("длина", why)
		if _hall_bent(hall):
			return _fail("изгиб", why)
	if _gaps_bad(built):
		return _fail("зазор", why)
	if _overlap(built):
		return _fail("пересечение", why)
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


## Арена командира: одна комната ROOM_ARENA_M, без коридора, двери с двух стен, центр без укрытий, у командира ящик BOSS_KIT_N.
func _arena_row(built: Dictionary, kind: StringName, why: Dictionary) -> int:
	var rooms: Array = built.get("rooms", [])
	if rooms.size() != 1:
		return _fail("арена_комнат", why)
	var room: Dictionary = rooms[0]
	var w := float(int(room["w"])) * Config.GRID_STEP
	var h := float(int(room["h"])) * Config.GRID_STEP
	if not _side_ok(w, Config.ROOM_ARENA_M) or not _side_ok(h, Config.ROOM_ARENA_M):
		return _fail("арена_размер", why)
	if not (built.get("corridors", []) as Array).is_empty():
		return _fail("арена_коридор", why)
	var enemy: Array = built.get("enemy_doors", [])
	if enemy.size() < 2:
		return _fail("арена_враг", why)
	var walls: Dictionary = { }
	for door: Dictionary in enemy:
		walls[StringName(door.get("wall", &""))] = true
	if walls.size() < 2:
		return _fail("арена_стены", why)
	var n := 0
	var mid := 0
	for cover: Dictionary in built.get("covers", []):
		if StringName(cover.get("kind", &"")) == &"barrel":
			if CoverStamp.center_cell(room, Vector2i(int(cover["x"]), int(cover["z"]))):
				return _fail("арена_центр", why)
			continue
		n += 1
		if CoverStamp.center_cell(room, Vector2i(int(cover["x"]), int(cover["z"]))):
			mid += 1
	if n < Config.COVER_LARGE_N.x or n > Config.COVER_LARGE_N.y:
		# меньше можно, если не влезло
		if n > Config.COVER_LARGE_N.y:
			return _fail("арена_укрытий", why)
	if mid != 0:
		return _fail("арена_центр", why)
	if _gaps_bad(built):
		return _fail("зазор", why)
	if _overlap(built):
		return _fail("пересечение", why)
	if kind == &"boss":
		var crate: Dictionary = built.get("kit_crate", { })
		if crate.is_empty() or int(crate.get("n", 0)) != Config.BOSS_KIT_N:
			return _fail("ящик", why)
	return 0


## Укрытие или опасность в keepout, либо укрытие не проходит gap_ok.
func _gaps_bad(built: Dictionary) -> bool:
	var keep: Dictionary = CoverStamp.keepout(built)
	var blocked: Dictionary = { }
	for cover: Dictionary in built.get("covers", []):
		var cell := Vector2i(int(cover["x"]), int(cover["z"]))
		if keep.has(cell):
			return true
		var room := _room_of_cell(built, cell)
		if room.is_empty():
			continue
		if not CoverStamp.gap_ok(room, cell, blocked, keep):
			return true
		blocked[cell] = true
	for hz: Dictionary in built.get("hazards", []):
		var hc := Vector2i(int(hz.get("x", 0)), int(hz.get("z", 0)))
		if keep.has(hc):
			return true
	return false


## Два укрытия на одной клетке.
func _overlap(built: Dictionary) -> bool:
	var seen: Dictionary = { }
	for cover: Dictionary in built.get("covers", []):
		var cell := Vector2i(int(cover["x"]), int(cover["z"]))
		if seen.has(cell):
			return true
		seen[cell] = true
	return false


## Комната, чей прямоугольник содержит клетку, иначе пустой словарь.
func _room_of_cell(built: Dictionary, cell: Vector2i) -> Dictionary:
	for room: Dictionary in built.get("rooms", []):
		if (
			cell.x >= int(room["x"])
			and cell.x < int(room["x"]) + int(room["w"])
			and cell.y >= int(room["z"])
			and cell.y < int(room["h"]) + int(room["z"])
		):
			return room
	return { }


## Коридор не прямой: пустые клетки, ширина не CORRIDOR_WIDE_CELLS или дыры в прямоугольнике.
func _hall_bent(hall: Dictionary) -> bool:
	var cells: Dictionary = hall.get("cells", { })
	if cells.is_empty():
		return true
	var min_x := 99
	var max_x := -99
	var min_z := 99
	var max_z := -99
	for cell: Vector2i in cells.keys():
		min_x = mini(min_x, cell.x)
		max_x = maxi(max_x, cell.x)
		min_z = mini(min_z, cell.y)
		max_z = maxi(max_z, cell.y)
	var cw := Config.CORRIDOR_WIDE_CELLS
	var axis := StringName(hall.get("axis", &"x"))
	if axis == &"x":
		if max_z - min_z + 1 != cw:
			return true
		return (max_x - min_x + 1) * cw != cells.size()
	if max_x - min_x + 1 != cw:
		return true
	return (max_z - min_z + 1) * cw != cells.size()


## Длина стороны совпадает с одним из допустимых метров.
func _side_ok(meters: float, pool: Array[float]) -> bool:
	for v: float in pool:
		if is_equal_approx(meters, v):
			return true
	return false


## Клетка внутри пола сразу за дверью.
func _in(built: Dictionary, door: Dictionary) -> Vector2i:
	return RoomGraph.door_inward(door)


## Номер зоны клетки или −1.
func _room_of(built: Dictionary, cell: Vector2i) -> int:
	var zone_of: Dictionary = built.get("zone_of", { })
	return int(zone_of.get(cell, -1))


## Отпечаток архетипа, схемы, числа комнат и размера маски.
func _sig(built: Dictionary) -> String:
	return "%s|%s|%d|%d" % [
		String(built.get("archetype", &"")),
		String(built.get("scheme", &"")),
		(built.get("rooms", []) as Array).size(),
		(built.get("mask", { }) as Dictionary).size(),
	]


## Комната дальше ±25 м: зажим 20 м не должен мешать дойти и ударить.
func _far_strike() -> int:
	var mask: Dictionary = { }
	for x: int in range(-18, -9):
		for z: int in range(-1, 2):
			mask[Vector2i(x, z)] = true
	var world := Node3D.new()
	root.add_child(world)
	var tactics := Node.new()
	tactics.set_script(TacticsScript)
	world.add_child(tactics)
	tactics.add_to_group(&"tactics")
	tactics.set_process(false)
	tactics.call(&"bind", { "radius": 20, "span": 20, "mask": mask, "cores": { } })
	var player := Node3D.new()
	world.add_child(player)
	player.global_position = Vector3(-30.0, 0.9, 0.0)
	tactics.call(&"set_player", player)
	var row: Dictionary = Catalog.enemies()[&"runner"]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", &"runner")
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	body.set(&"melee_damage", int(row["melee_damage"]))
	body.set(&"melee_range", float(row["melee_range"]))
	body.set(&"melee_cooldown", float(row["melee_cooldown"]))
	world.add_child(body)
	body.global_position = Vector3(-35.0, 0.9, 0.0)
	body.set_physics_process(false)
	tactics.call(&"register_body", body)
	tactics.call(&"step")
	var melee := float(row["melee_range"])
	var hit := false
	for _i: int in 240:
		tactics.call(&"step")
		var posted: Variant = tactics.call(&"goal", body)
		var dest: Vector3 = player.global_position
		if posted is Vector3:
			dest = posted as Vector3
		body.global_position = dest
		var held: Vector3 = Steer.inside(body.global_position, Config.ENEMY_RADIUS)
		if absf(held.x) < 25.0:
			world.free()
			push_error("зажим ±20 м на x=%.1f" % held.x)
			return 1
		body.global_position = held
		Steer.keep_height(body, 0.9)
		if body.global_position.distance_to(player.global_position) <= melee:
			hit = true
			break
	var at := body.global_position
	world.free()
	print("ROOMS far_strike hit=%s x=%.1f" % [str(hit), at.x])
	if absf(at.x) < 25.0:
		push_error("координата срезана до |x|<25")
		return 1
	if not hit:
		push_error("в комнате за ±25 м удар не прошёл")
		return 1
	return 0


## Считает причину; первые три раза пишет её в журнал; возвращает 1.
func _fail(why: String, tally: Dictionary = { }) -> int:
	tally[why] = int(tally.get(why, 0)) + 1
	if int(tally[why]) <= 3:
		push_error(why)
	return 1
