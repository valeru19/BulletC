## Расстановка укрытий: 3–4 раскладки на архетип, потолки большой/малой/коридора, проход, роли, тупики, повтор кода.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/archetypes.gd, scripts/world/room/layout.gd, scripts/data/config.gd, scripts/world/cover/cover_stamp.gd.
## Док: docs/ARCHETYPES.md
extends SceneTree

## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает cover_stamp.gd.
const CoverStamp := preload("res://scripts/world/cover/cover_stamp.gd")

## Служебное поле стенда проверки.
const HALL := &"hall"


## Печатает раскладки архетипов, на 1000 кодах × 3 объекта меряет укрытия и требует нулевые нарушения.
func _init() -> void:
	var bad := 0
	for id: StringName in Archetypes.BY_BIOME[0] + Archetypes.BY_BIOME[1] + Archetypes.BY_BIOME[2]:
		var names: Array = Archetypes.layout_names(id)
		if names.size() < 3 or names.size() > 4:
			bad += _fail("%s расстановок %d" % [String(id), names.size()])
		print("COVER_LAYOUT %s layouts=%s roles=%s" % [String(id), str(names), str(Archetypes.role_hint(id))])
	var tall: Dictionary = {
		"large": [0, 0, 0],
		"small": [0, 0, 0],
		HALL: [0, 0, 0],
	}
	var trim_n := 0
	var room_n := 0
	var stub_yes := 0
	var stub_n := 0
	var mismatch := 0
	var aisle_bad := 0
	var role_bad := 0
	var rest_bad := 0
	var hz_bad := 0
	var door_bad := 0
	var gear_bad := 0
	var extra_hz := 0
	for biome: int in 3:
		for code: int in 1000:
			var rng := RandomNumberGenerator.new()
			rng.seed = code * 17 + biome * 1009 + 3
			var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = code * 17 + biome * 1009 + 3
			var copy: Dictionary = Layout.make_arena(rng2, biome, Config.ARENA_SIZE_SMALL, 2)
			if _sig(built) != _sig(copy):
				mismatch += 1
			var row := _measure(built, tall)
			trim_n += int(row["trim"])
			room_n += int(row["rooms"])
			stub_yes += int(row["stub_yes"])
			stub_n += int(row["stub_n"])
			aisle_bad += int(row["aisle"])
			role_bad += int(row["roles"])
			rest_bad += int(row["rest"])
			hz_bad += int(row["hazard"])
			door_bad += int(row["doors"])
			gear_bad += int(row["gear"])
			extra_hz += int(row["extra_hz"])
	print(
		(
			"COVER_LAYOUT tall large=%s small=%s hall=%s trim=%.3f stub=%.3f "
			+ "mismatch=%d aisle=%d roles=%d rest=%d hazard=%d doors=%d gear=%d extra_hz=%d"
		)
		% [
			str(tall["large"]),
			str(tall["small"]),
			str(tall[HALL]),
			float(trim_n) / float(maxi(1, room_n)),
			float(stub_yes) / float(maxi(1, stub_n)),
			mismatch,
			aisle_bad,
			role_bad,
			rest_bad,
			hz_bad,
			door_bad,
			gear_bad,
			extra_hz,
		]
	)
	if mismatch != 0:
		bad += _fail("код не повторяется")
	if aisle_bad != 0:
		bad += _fail("проход закрыт")
	if int((tall["large"] as Array)[2]) > Config.COVER_LARGE_N.y:
		bad += _fail("большая больше 7")
	if int((tall["small"] as Array)[2]) > Config.COVER_SMALL_N.y:
		bad += _fail("малая больше 4")
	if int((tall[HALL] as Array)[2]) > Config.COVER_HALL_N.y:
		bad += _fail("коридор не пуст")
	if role_bad != 0:
		bad += _fail("роли")
	if rest_bad != 0:
		bad += _fail("передышка")
	if hz_bad != 0:
		bad += _fail("нет опасной зоны")
	if door_bad != 0:
		bad += _fail("дверь закрыта")
	if gear_bad != 0:
		bad += _fail("выдали снаряжение")
	if extra_hz != 0:
		bad += _fail("лишние опасности")
	var stub_ratio := float(stub_yes) / float(maxi(1, stub_n))
	if stub_n > 0 and (stub_ratio < 0.35 or stub_ratio > 0.65):
		bad += _fail("тупики не около 50%%")
	print("COVER_LAYOUT bad=%d" % bad)
	if bad != 0:
		quit(1)
		return
	print("COVER_LAYOUT_EXIT 0")
	quit(0)


## Считает укрытия по комнатам и коридорам, тупики, роли, двери, добычу тупиков и единицы опасностей.
func _measure(built: Dictionary, tall: Dictionary) -> Dictionary:
	var out := {
		"trim": int(built.get("cover_trim", 0)),
		"rooms": (built.get("rooms", []) as Array).size() + (built.get("corridors", []) as Array).size(),
		"stub_yes": (built.get("stub_loot", []) as Array).size(),
		"stub_n": 0,
		"aisle": 0,
		"roles": 0,
		"rest": 0,
		"hazard": 0,
		"doors": 0,
		"gear": 0,
		"extra_hz": 0,
	}
	var blocked: Dictionary = built.get("blocked", { })
	var mask: Dictionary = built.get("mask", { })
	var mouths := _mouths(built)
	if not CoverStamp.aisle_ok(mask, blocked, mouths):
		out["aisle"] = 1
	for room: Dictionary in built.get("rooms", []):
		var n := _count_in(built, room)
		var key := StringName(room.get("kind", &"small"))
		_acc(tall, key, n)
	for hall: Dictionary in built.get("corridors", []):
		var n := _count_hall(built, hall)
		_acc(tall, HALL, n)
		if n > Config.COVER_HALL_N.y:
			out["aisle"] = 1
	var deg: Dictionary = { }
	for room: Dictionary in built.get("rooms", []):
		deg[int(room["id"])] = 0
	for hall: Dictionary in built.get("corridors", []):
		var a := int(hall.get("a", -1))
		var b := int(hall.get("b", -1))
		if deg.has(a):
			deg[a] = int(deg[a]) + 1
		if deg.has(b):
			deg[b] = int(deg[b]) + 1
	for rid: Variant in deg.keys():
		if int(deg[rid]) == 1:
			out["stub_n"] = int(out["stub_n"]) + 1
	var roles: Dictionary = built.get("room_roles", { })
	var rest_n := 0
	var has_hz := false
	for rid: Variant in roles.keys():
		var pair: Array = roles[rid]
		if pair.size() < 2 or pair[0] == pair[1]:
			out["roles"] = 1
		if pair.has(&"rest"):
			rest_n += 1
		if pair.has(&"hazard"):
			has_hz = true
	if rest_n > 1:
		out["rest"] = 1
	var want_hz := bool(built.get("want_hazard", false))
	if want_hz != has_hz:
		out["hazard"] = 1
	for door: Dictionary in (
		built.get("player_doors", [])
		+ built.get("enemy_doors", [])
		+ ([built.get("entry_door", { })] if not (built.get("entry_door", { }) as Dictionary).is_empty() else [])
	):
		if blocked.has(Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))):
			out["doors"] = 1
	for spawn: Dictionary in built.get("spawns", []):
		if blocked.has(Vector2i(int(spawn.get("x", 0)), int(spawn.get("z", 0)))):
			out["doors"] = 1
	for row: Dictionary in built.get("stub_loot", []):
		var kind := StringName(row.get("kind", &""))
		if kind != &"ammo" and kind != &"box" and kind != &"cache" and kind != &"kit":
			out["gear"] = 1
	var units := _hazard_units(built)
	var want_hz2 := bool(built.get("want_hazard", false))
	if want_hz2:
		if units < 1 or units > 2:
			out["extra_hz"] = 1
	elif units != 0:
		out["extra_hz"] = 1
	return out


## Копит сумму, число комнат и максимум укрытий для ключа large, small или hall.
func _acc(tall: Dictionary, key: StringName, n: int) -> void:
	var row: Array = tall.get(key, [0, 0, 0])
	row[0] = int(row[0]) + n
	row[1] = int(row[1]) + 1
	row[2] = maxi(int(row[2]), n)
	tall[key] = row


## Число укрытий в прямоугольнике комнаты без бочек.
func _count_in(built: Dictionary, room: Dictionary) -> int:
	var n := 0
	for cover: Dictionary in built.get("covers", []):
		if StringName(cover.get("kind", &"")) == &"barrel":
			continue
		var cell := Vector2i(int(cover["x"]), int(cover["z"]))
		if (
			cell.x >= int(room["x"])
			and cell.x < int(room["x"]) + int(room["w"])
			and cell.y >= int(room["z"])
			and cell.y < int(room["z"]) + int(room["h"])
		):
			n += 1
	return n


## Число укрытий на клетках коридора без бочек.
func _count_hall(built: Dictionary, hall: Dictionary) -> int:
	var cells: Dictionary = hall.get("cells", { })
	var n := 0
	for cover: Dictionary in built.get("covers", []):
		if StringName(cover.get("kind", &"")) == &"barrel":
			continue
		if cells.has(Vector2i(int(cover["x"]), int(cover["z"]))):
			n += 1
	return n


## Клетки коридоров и дверей для проверки прохода.
func _mouths(built: Dictionary) -> Dictionary:
	var out: Dictionary = { }
	for hall: Dictionary in built.get("corridors", []):
		for cell: Vector2i in (hall.get("cells", { }) as Dictionary).keys():
			out[cell] = true
	for door: Dictionary in (
		built.get("player_doors", [])
		+ built.get("enemy_doors", [])
		+ ([built.get("entry_door", { })] if not (built.get("entry_door", { }) as Dictionary).is_empty() else [])
	):
		out[Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))] = true
	return out


## Отпечаток архетипа, раскладок, клеток укрытий и добычи тупиков.
func _sig(built: Dictionary) -> String:
	var s := "%s|%s|" % [String(built.get("archetype", &"")), str(built.get("cover_layouts", { }))]
	for cover: Dictionary in built.get("covers", []):
		s += "%d,%d,%s,%s;" % [
			int(cover.get("x", 0)),
			int(cover.get("z", 0)),
			StringName(cover.get("kind", &"")),
			StringName(cover.get("assembled", &"")),
		]
	s += str(built.get("stub_loot", []))
	return s


## Единицы опасности: не-debris поштучно, debris группой, турель отдельно.
func _hazard_units(built: Dictionary) -> int:
	var n := 0
	var debris := 0
	for row: Dictionary in built.get("hazards", []):
		if StringName(row.get("kind", &"")) == &"debris":
			debris += 1
		else:
			n += 1
	if debris > 0:
		n += 1
	if not (built.get("turret", { }) as Dictionary).is_empty():
		n += 1
	return n


## Пишет причину в журнал ошибок и возвращает 1.
func _fail(text: String) -> int:
	push_error(text)
	return 1
