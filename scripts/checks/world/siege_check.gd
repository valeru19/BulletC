## Геометрия трёх помещений осады, двери 3/3/2, ящики, финальная волна, следование из другого помещения.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/config.gd, scripts/data/catalog.gd, scripts/world/tactics/director.gd, scripts/world/siege/siege.gd, scripts/data/modes.gd, scripts/runtime/binds.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает director.gd.
const Director := preload("res://scripts/world/tactics/director.gd")
## Подключает siege.gd.
const SiegeScript := preload("res://scripts/world/siege/siege.gd")
## Подключает modes.gd (сценарии и сложность).
const Modes := preload("res://scripts/data/modes.gd")
## Подключает binds.gd.
const Binds := preload("res://scripts/runtime/binds.gd")

## Прогон уже запущен.
var _ran := false


## Один раз регистрирует клавиши, поднимает siege и гоняет все случаи.
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	Binds.register()
	var siege := Node.new()
	siege.set_script(SiegeScript)
	root.add_child(siege)
	siege.set(&"test_on", true)
	siege.set_process(false)
	var bad := 0
	bad += _numbers()
	bad += _layout(siege)
	bad += _codes(siege)
	bad += _waves()
	bad += _crates()
	bad += _follow(siege)
	bad += _flags()
	print("SIEGE bad=%d" % bad)
	siege.free()
	if bad > 0:
		push_error("осада разошлась с правилами")
		quit(1)
		return true
	print("SIEGE_EXIT 0")
	quit(0)
	return true


## Сверяет константы осады: первая пауза, интервал, число волн, следование, потолок, эвакуация, добыча ящика.
func _numbers() -> int:
	if Config.SIEGE_FIRST_DELAY != 20.0:
		return _bad("первая пауза не 20 с")
	if Config.SIEGE_WAVE_MIN != 40.0 or Config.SIEGE_WAVE_MAX != 60.0:
		return _bad("интервал групп не 40–60")
	if Config.SIEGE_WAVES != 12 or Config.SIEGE_WAVES_HARD != 16:
		return _bad("волн не 12 и 16")
	if Config.SIEGE_FOLLOW_MIN != 3.0 or Config.SIEGE_FOLLOW_MAX != 5.0:
		return _bad("следование не 3–5 с")
	if Config.SIEGE_ALIVE_CAP != 90:
		return _bad("потолок живых не 90")
	if Config.SIEGE_FINAL_TIMEOUT != 180.0:
		return _bad("тайм-аут эвакуации не 180")
	if Config.SIEGE_LOOT_MIN != 3.0 or Config.SIEGE_LOOT_MAX != 5.0:
		return _bad("лут ящика не 3–5 с")
	return 0


## Раскладка кода 7: без опасностей, 8 точек появления 3/3/2, три помещения по оси X, стены и двери, проход не уже SIEGE_PASS.
func _layout(siege: Node) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var layout: Dictionary = siege.call(&"make_layout", 1, rng)
	if not (layout.get("hazards", []) as Array).is_empty():
		return _bad("в осаде есть опасности")
	var spawns: Array = layout.get("spawns", [])
	if spawns.size() != 8:
		return _bad("точек спавна не 8")
	var rooms := { 0: 0, 1: 0, 2: 0 }
	for row: Dictionary in spawns:
		rooms[int(row["room"])] = int(rooms[int(row["room"])]) + 1
	if int(rooms[0]) != 3 or int(rooms[1]) != 3 or int(rooms[2]) != 2:
		return _bad("спавн не 3/3/2")
	if siege.call(&"room_at", Vector3(-12, 0, 0)) != 0:
		return _bad("стартовое помещение не слева")
	if siege.call(&"room_at", Vector3(0, 0, 0)) != 1:
		return _bad("промежуточное не центр")
	if siege.call(&"room_at", Vector3(12, 0, 0)) != 2:
		return _bad("последнее не справа")
	var walls: Array = layout.get("walls", [])
	if walls.size() < 8:
		return _bad("нет перегородок комплекса")
	var doors: Array = layout.get("doors", [])
	if doors.size() != 8:
		return _bad("дверей спавна не 8")
	if Config.SIEGE_PASS < 3.0:
		return _bad("проход уже 3 м")
	return 0


## Коды 42, 7 и 999999 повторяют раскладку и дают разные отпечатки.
func _codes(siege: Node) -> int:
	var codes: Array = [42, 7, 999999]
	var hashes: Dictionary = { }
	var bad := 0
	for code: int in codes:
		var a := _build(siege, code)
		var b := _build(siege, code)
		if String(a["hash"]) != String(b["hash"]):
			bad += _bad("код %d не воспроизводится" % code)
		bad += int(a["bad"])
		hashes[String(a["hash"])] = code
		print(
			"SIEGE_LAYOUT code=%d covers=%d hash=%s"
			% [code, int(a["covers"]), String(a["hash"]).substr(0, 48)]
		)
	print("SIEGE_LAYOUT unique=%d of %d" % [hashes.size(), codes.size()])
	if hashes.size() != codes.size():
		bad += _bad("раскладки кодов совпали")
	return bad


## Собирает раскладку кода, считает нарушения и отпечаток укрытий, появления и стен.
func _build(siege: Node, code: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = code
	var layout: Dictionary = siege.call(&"make_layout", 1, rng)
	var pack := _invariants(siege, layout)
	pack["hash"] = _hash(layout)
	pack["covers"] = (layout.get("covers", []) as Array).size()
	return pack


## Число укрытий, появление 3/3/2 не на укрытии и в своём помещении, укрытия не в стенах.
func _invariants(siege: Node, layout: Dictionary) -> Dictionary:
	var bad := 0
	var covers: Array = layout.get("covers", [])
	if covers.size() < 17 or covers.size() > 21:
		bad += _bad("укрытий %d, ждут около 19" % covers.size())
	var spawns: Array = layout.get("spawns", [])
	var rooms := { 0: 0, 1: 0, 2: 0 }
	var taken: Dictionary = { }
	for row: Dictionary in covers:
		taken[Vector2i(int(row["x"]), int(row["z"]))] = true
	for row: Dictionary in spawns:
		var room_n := int(row.get("room", -1))
		if rooms.has(room_n):
			rooms[room_n] = int(rooms[room_n]) + 1
		var gx := int(row["x"])
		var gz := int(row["z"])
		if taken.has(Vector2i(gx, gz)):
			bad += _bad("спавн на укрытии")
		var world := Vector3(float(gx) * Config.GRID_STEP, 0.0, float(gz) * Config.GRID_STEP)
		if int(siege.call(&"room_at", world)) != room_n:
			bad += _bad("спавн не в своём помещении")
	if int(rooms[0]) != 3 or int(rooms[1]) != 3 or int(rooms[2]) != 2:
		bad += _bad("спавн не 3/3/2")
	var blocked: Dictionary = layout.get("blocked", { })
	for row: Dictionary in covers:
		var cell := Vector2i(int(row["x"]), int(row["z"]))
		if blocked.has(cell):
			bad += _bad("укрытие в стене")
		if not _cover_clear(row, layout.get("walls", [])):
			bad += _bad("укрытие пересекает стену")
	if Config.SIEGE_PASS < 3.0:
		bad += _bad("проход уже 3 м")
	return { "bad": bad }


## Прямоугольник укрытия не пересекает ни одну стену раскладки.
func _cover_clear(cover: Dictionary, walls: Array) -> bool:
	var step := Config.GRID_STEP
	var cx := float(cover["x"]) * step
	var cz := float(cover["z"]) * step
	var half := step * 0.4
	var cover_rect := Rect2(cx - half, cz - half, half * 2.0, half * 2.0)
	for wall: Dictionary in walls:
		var pos: Vector3 = wall["pos"]
		var size: Vector3 = wall["size"]
		var rect := Rect2(pos.x - size.x * 0.5, pos.z - size.z * 0.5, size.x, size.z)
		if cover_rect.intersects(rect):
			return false
	return true


## Строка из вида и клетки укрытий, клеток появления и позиций стен.
func _hash(layout: Dictionary) -> String:
	var bits: PackedStringArray = PackedStringArray()
	for row: Dictionary in layout.get("covers", []):
		bits.append("c:%s:%d:%d" % [String(row.get("kind", "")), int(row["x"]), int(row["z"])])
	for row: Dictionary in layout.get("spawns", []):
		bits.append("s:%d:%d:%d" % [int(row["x"]), int(row["z"]), int(row.get("room", 0))])
	for wall: Dictionary in layout.get("walls", []):
		var pos: Vector3 = wall["pos"]
		bits.append("w:%.2f:%.2f" % [pos.x, pos.z])
	return "|".join(bits)


## Финальная группа осады: без командира, в пределах потолка вида, с ветераном, офицером, тремя боевиками, двумя таранами и тремя собаками; первая группа не пустая.
func _waves() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var last: Array = Director.plan_siege(12, 12, rng)
	var counts: Dictionary = {}
	for raw: Variant in last:
		var id := String(raw).split("@")[0]
		counts[id] = int(counts.get(id, 0)) + 1
		if id.begins_with("boss") or id.begins_with("mini"):
			return _bad("в финале командир")
		var cap := int(Config.ENEMY_CAP.get(StringName(id), 99))
		if int(counts[id]) > cap:
			return _bad("финал бьёт cap %s" % id)
	if int(counts.get("elite", 0)) < 1 or int(counts.get("officer", 0)) != 1:
		return _bad("финал без ветерана или офицера")
	if int(counts.get("runner", 0)) != 3:
		return _bad("финал без трёх боевиков")
	if int(counts.get("charger", 0)) != 2:
		return _bad("финал без двух таранов")
	if int(counts.get("swarm", 0)) != 3:
		return _bad("финал без трёх собак")
	var early: Array = Director.plan_siege(1, 12, rng)
	if early.is_empty():
		return _bad("пустая первая группа")
	return 0


## Ящики после волн 4 и 8, на 16 волнах ещё после 12; после последней волны ящика нет; трети волн — склад и двор.
func _crates() -> int:
	var n: PackedInt32Array = SiegeScript.crate_waves(12)
	if n.size() != 2 or n[0] != 4 or n[1] != 8:
		return _bad("ящики не после 4 и 8")
	var h: PackedInt32Array = SiegeScript.crate_waves(16)
	if h.size() != 3 or h[2] != 12:
		return _bad("повышенная без ящика 12")
	if SiegeScript.crate_waves(12).has(12):
		return _bad("ящик после последней волны")
	if SiegeScript.third(1, 12) != 0 or SiegeScript.third(12, 12) != 2:
		return _bad("трети волн не склад/двор")
	return 0


## Пауза следования держит тела; враг в помещении игрока не замирает, враг в другом помещении задержан; пустая арена пускает появление.
func _follow(siege: Node) -> int:
	siege.set(&"room", 0)
	siege.set(&"follow_left", 4.0)
	if not bool(siege.call(&"holding")):
		return _bad("пауза следования не держит")
	siege.set(&"follow_left", 0.0)
	if bool(siege.call(&"holding")):
		return _bad("после паузы все ещё стоят")
	var here := Node3D.new()
	var other := Node3D.new()
	root.add_child(here)
	root.add_child(other)
	here.add_to_group(&"enemies")
	other.add_to_group(&"enemies")
	here.global_position = Vector3(0.0, 0.9, 0.0)
	other.global_position = Vector3(-16.0, 0.9, 0.0)
	siege.set(&"room", 0)
	siege.call(&"_track_room")
	var player := Node3D.new()
	player.add_to_group(&"player")
	root.add_child(player)
	player.global_position = Vector3(0.0, 0.9, 0.0)
	siege.call(&"_track_room")
	if bool(siege.call(&"held", here)):
		here.free()
		other.free()
		player.free()
		return _bad("враг в помещении игрока замер")
	if not bool(siege.call(&"held", other)):
		here.free()
		other.free()
		player.free()
		return _bad("враг в другом помещении не задержан")
	here.free()
	other.free()
	player.free()
	if not bool(siege.call(&"can_spawn")):
		return _bad("потолок пустой арены")
	if Config.SIEGE_ALIVE_CAP < 90:
		return _bad("потолок ниже 90")
	return 0


## В каталоге есть офицер, в тексте осады есть «эвакуации», действие фонаря остаётся в InputMap.
func _flags() -> int:
	if not Catalog.enemies().has(&"officer"):
		return _bad("нет офицера")
	if String(Modes.mode_text(&"siege")).find("эвакуации") < 0:
		return _bad("нет текста осады")
	if not InputMap.has_action(&"flashlight"):
		return _bad("фонарь пропал из карты")
	return 0


## Пишет причину в журнал ошибок и возвращает 1.
func _bad(why: String) -> int:
	push_error(why)
	return 1
