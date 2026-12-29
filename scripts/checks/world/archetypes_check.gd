## Архетипы помещений: поля карточки, четыре на объект, шаблон, 1000 кодов, доля чужого элемента.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/data/archetypes.gd, scripts/world/room/layout.gd, scripts/runtime/streams.gd.
## Док: docs/ARCHETYPES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает streams.gd.
const Streams := preload("res://scripts/runtime/streams.gd")


## Гоняет поля, цвета, шаблоны и 1000 кодов, печатает ARCHETYPES bad.
func _init() -> void:
	var bad := 0
	bad += _fields()
	bad += _visual()
	bad += _templates()
	bad += _seeds()
	print("ARCHETYPES bad=%d" % bad)
	if bad != 0:
		quit(1)
	else:
		print("ARCHETYPES_EXIT 0")
		quit(0)


## Три объекта, по 4 архетипа, обязательные поля карточки, план укрытий, не меньше трёх сложных на объект.
func _fields() -> int:
	var bad := 0
	if Archetypes.BY_BIOME.size() != 3:
		return _fail("не три объекта")
	for biome: int in 3:
		var ids: Array = Archetypes.ids_for(biome)
		if ids.size() != 4:
			bad += _fail("у объекта %d не 4 архетипа" % biome)
		var hard := 0
		for id: StringName in ids:
			var row: Dictionary = Archetypes.row(id)
			hard += 1 if bool(row.get("hard", false)) else 0
			for key: String in [
				"id",
				"title",
				"biome",
				"draft",
				"width_m",
				"length_m",
				"shape",
				"covers",
				"fixtures",
				"enemies",
				"floor_color",
				"wall_color",
				"border",
				"foreign_weight",
			]:
				if not row.has(key):
					bad += _fail("%s нет поля %s" % [String(id), key])
			if int(row.get("biome", -1)) != biome:
				bad += _fail("%s чужой объект" % String(id))
			if not Archetypes.plan(id).has("cells"):
				bad += _fail("%s нет плана укрытий" % String(id))
			if (row.get("covers", []) as Array).is_empty():
				bad += _fail("%s нет укрытий" % String(id))
		if hard < 3:
			bad += _fail("у объекта %d меньше трёх сложных" % biome)
	print("ARCHETYPES fields ok")
	return bad


## У двух архетипов одного объекта не совпадают сразу цвет пола и цвет стен.
func _visual() -> int:
	var bad := 0
	for biome: int in 3:
		var ids: Array = Archetypes.ids_for(biome)
		for i: int in ids.size():
			for j: int in range(i + 1, ids.size()):
				var a: Dictionary = Archetypes.row(ids[i])
				var b: Dictionary = Archetypes.row(ids[j])
				var floor_same: bool = (a["floor_color"] as Color).is_equal_approx(b["floor_color"])
				var wall_same: bool = (a["wall_color"] as Color).is_equal_approx(b["wall_color"])
				if floor_same and wall_same:
					bad += _fail(
						"якоря %s и %s совпали" % [String(ids[i]), String(ids[j])]
					)
	print("ARCHETYPES visual ok")
	return bad


## Шаблон архетипа не закрывает двери квадрата ARENA_SIZE_MEDIUM и оставляет связный проход.
func _templates() -> int:
	var bad := 0
	var radius := Config.ARENA_SIZE_MEDIUM
	for biome: int in 3:
		for id: StringName in Archetypes.ids_for(biome):
			var blocked: Dictionary = Archetypes.template_blocked(id)
			if _blocks_door(blocked, radius):
				bad += _fail("%s закрыл дверь" % String(id))
			if not _reachable(blocked, radius):
				bad += _fail("%s недостижим" % String(id))
	print("ARCHETYPES templates ok")
	return bad


## 1000 кодов: арены валидны, код повторяется, доля foreign в 0,22–0,28.
func _seeds() -> int:
	# Было: одна маска формы. Стало: граф комнат, ok по новой маске. Причина: G1.
	var total := 0
	var fail := 0
	var foreign := 0
	var mismatch := 0
	var first_printed := false
	for code: int in 1000:
		var again := _build_code(code)
		var copy := _build_code(code)
		if again["sig"] != copy["sig"]:
			mismatch += 1
		total += int(again["rooms"])
		fail += int(again["fail"])
		foreign += int(again["foreign"])
		if not first_printed and int(again["fail"]) > 0:
			print("ARCHETYPES first_fail %s" % str(again.get("first", "")))
			first_printed = true
	var share := 0.0 if total == 0 else float(foreign) / float(total)
	print(
		"ARCHETYPES rooms=%d fail=%d foreign=%d share=%.3f mismatch=%d"
		% [total, fail, foreign, share, mismatch]
	)
	print(
		"ARCHETYPES legacy small=%.1f medium=%.1f half=%.1f"
		% [
			Archetypes.LEGACY_SMALL_SPAN_M,
			Archetypes.LEGACY_MEDIUM_SPAN_M,
			Archetypes.LEGACY_HALF_M,
		]
	)
	if fail != 0:
		return _fail("невалидные помещения")
	if mismatch != 0:
		return _fail("код не повторяется")
	if share < 0.22 or share > 0.28:
		return _fail("доля чужих %.3f вне 25±3 п.п." % share)
	return 0


## Три боевые арены кода: ok, двери свободны, флаг foreign, отпечаток укрытий.
func _build_code(code: int) -> Dictionary:
	var streams: RefCounted = Streams.new()
	streams.open(code)
	Layout.make_map(streams.map)
	var rooms := 0
	var fail := 0
	var foreign := 0
	var sig := ""
	var first := ""
	for biome: int in 3:
		var built: Dictionary = Layout.make_arena(
			streams.arena,
			biome,
			Config.ARENA_SIZE_SMALL,
			2,
			Layout.ROOM_COMBAT,
			streams.map,
		)
		rooms += 1
		var blocked := _door_blocked(built)
		if not bool(built.get("ok", false)) or blocked:
			fail += 1
			if first == "":
				first = "why=%s door=%s arch=%s" % [
					str(built.get("why", "")),
					str(blocked),
					String(built.get("archetype", "")),
				]
		if bool(built.get("foreign", false)):
			foreign += 1
		sig += "%s:%s;" % [String(built.get("archetype", "")), _cover_sig(built)]
	return { "rooms": rooms, "fail": fail, "foreign": foreign, "sig": sig, "first": first }


## Клетки и виды укрытий через запятую.
func _cover_sig(built: Dictionary) -> String:
	var bits: PackedStringArray = PackedStringArray()
	for cover: Dictionary in built.get("covers", []):
		bits.append("%d:%d:%s" % [int(cover["x"]), int(cover["z"]), String(cover.get("kind", ""))])
	return ",".join(bits)


## Клетка двери игрока или противника в blocked.
func _door_blocked(built: Dictionary) -> bool:
	var blocked: Dictionary = built.get("blocked", { })
	for door: Dictionary in built.get("player_doors", []) + built.get("enemy_doors", []):
		if blocked.has(Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))):
			return true
	return false


## На краях квадрата ±radius в полосе шириной 5 клеток есть закрытые клетки blocked.
func _blocks_door(blocked: Dictionary, radius: int) -> bool:
	for z: int in [-radius, radius]:
		for x: int in range(-2, 3):
			if blocked.has(Vector2i(x, z)):
				return true
	for x: int in [-radius, radius]:
		for z: int in range(-2, 3):
			if blocked.has(Vector2i(x, z)):
				return true
	return false


## Обход от клетки у южной двери достигает всех свободных клеток квадрата.
func _reachable(blocked: Dictionary, radius: int) -> bool:
	var start := Vector2i(0, radius - 1)
	if blocked.has(start):
		return false
	var seen: Dictionary = { }
	var queue: Array[Vector2i] = [start]
	seen[start] = true
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt := cell + step
			if absi(nxt.x) > radius or absi(nxt.y) > radius:
				continue
			if blocked.has(nxt) or seen.has(nxt):
				continue
			seen[nxt] = true
			queue.append(nxt)
	var open := 0
	for z: int in range(-radius, radius + 1):
		for x: int in range(-radius, radius + 1):
			if not blocked.has(Vector2i(x, z)):
				open += 1
	return seen.size() == open


## Пишет причину в журнал ошибок и возвращает 1.
func _fail(text: String) -> int:
	push_error(text)
	return 1
