## Двери на контуре пола, появление через дверь и верёвку, выбор двери группы, лампа предупреждения.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/archetypes.gd, scripts/world/room/layout.gd, scripts/data/config.gd, scripts/world/spawn_entry.gd, scripts/world/wave_manager.gd, scripts/world/room/door.gd, scripts/world/spawn_doors.gd, scripts/world/cover/cover.gd.
## Док: docs/IMPLEMENTED.md
extends SceneTree

## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает spawn_entry.gd (вход тела через дверь).
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")
## Подключает wave_manager.gd.
const WaveScript := preload("res://scripts/world/wave_manager.gd")
## Подключает door.gd.
const DoorScript := preload("res://scripts/world/room/door.gd")
## Подключает spawn_doors.gd.
const SpawnDoors := preload("res://scripts/world/spawn_doors.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")

## Шаг прогона.
var _phase := 0
## Собранный мир.
var _world: Node3D
## Волны стенда.
var _waves: Node
## Число ошибок.
var _bad := 0
## Счётчик.
var _rope_n := 0
## Дверь стенда счётчик.
var _door_n := 0


## Кадр 0 собирает мир и wave_manager; кадр 1 проверяет раскладку, живой появление и выбор двери.
func _process(_delta: float) -> bool:
	if _phase == 0:
		_world = Node3D.new()
		root.add_child(_world)
		_waves = Node.new()
		_waves.set_script(WaveScript)
		_world.add_child(_waves)
		_phase = 1
		return false
	if _phase == 1:
		_bad += _data()
		_bad += _live()
		_bad += _pick()
		print("DOOR_SPAWN rope=%d door=%d bad=%d" % [_rope_n, _door_n, _bad])
		if _bad != 0:
			quit(1)
			return true
		print("DOOR_SPAWN_EXIT 0")
		quit(0)
		return true
	return true


## Двери игрока, противника и вход на контуре маски; появление близко ко входу; на десяти кодах склада двери меняют место.
func _data() -> int:
	var bad := 0
	var marks: Dictionary = { }
	for biome: int in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7 + biome
		var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
		var radius := int(built.get("radius", 6))
		var mask: Dictionary = built.get("mask", { })
		# Было: край квадрата radius (радиус). Стало: контур пола комнаты. Причина: G1.
		for door: Dictionary in built.get("player_doors", []):
			if not _on_edge(door, radius, mask):
				bad += _fail("дверь игрока не в стене")
			if not door.has("wall"):
				bad += _fail("у двери игрока нет стены")
		for door: Dictionary in built.get("enemy_doors", []):
			if not _on_edge(door, radius, mask):
				bad += _fail("дверь противника не в стене")
		if (built.get("player_doors", []) as Array).is_empty():
			bad += _fail("нет двери игрока")
		if (built.get("enemy_doors", []) as Array).is_empty():
			bad += _fail("нет двери противника")
		var entry: Dictionary = built.get("entry_door", { })
		if entry.is_empty():
			bad += _fail("нет входной двери")
		elif not _on_edge(entry, radius, mask):
			bad += _fail("вход не в стене")
		else:
			var px := int(built.get("player", { }).get("x", 0))
			var pz := int(built.get("player", { }).get("z", 0))
			var ex := int(entry.get("x", 0))
			var ez := int(entry.get("z", 0))
			if absi(px - ex) + absi(pz - ez) > 8:
				bad += _fail("спавн далеко от входа")
			for exit_door: Dictionary in built.get("player_doors", []):
				if int(exit_door.get("x", 0)) == ex and int(exit_door.get("z", 0)) == ez:
					bad += _fail("вход совпал с выходом")
				if int(exit_door.get("x", 0)) == px and int(exit_door.get("z", 0)) == pz:
					bad += _fail("спавн на выходе")
	for seed: int in [1, 2, 3, 7, 11, 42, 99, 128, 256, 512]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var built: Dictionary = Layout.make_arena(rng, 0, Config.ARENA_SIZE_SMALL, 1)
		var doors: Array = built.get("player_doors", [])
		if doors.is_empty():
			bad += _fail("нет двери игрока на сиде")
			continue
		var row: Dictionary = doors[0]
		var mark := "%s:%d:%d" % [
			String(row.get("wall", &"")),
			int(row.get("x", 0)),
			int(row.get("z", 0)),
		]
		marks[mark] = true
	if marks.size() < 3:
		bad += _fail("двери не меняют место")
	return bad


## Клетка двери на маске и сосед по стороне wall вне пола; без маски — край квадрата radius (радиус).
func _on_edge(door: Dictionary, radius: int, mask: Dictionary = { }) -> bool:
	var x := int(door.get("x", 0))
	var z := int(door.get("z", 0))
	if not mask.is_empty():
		var cell := Vector2i(x, z)
		if not mask.has(cell):
			return false
		match StringName(door.get("wall", &"n")):
			&"s":
				return not mask.has(cell + Vector2i(0, 1))
			&"e":
				return not mask.has(cell + Vector2i(1, 0))
			&"w":
				return not mask.has(cell + Vector2i(-1, 0))
			_:
				return not mask.has(cell + Vector2i(0, -1))
	return absi(x) >= radius or absi(z) >= radius


## Выход игрока зажигается, вход нет; появление боевика, доля верёвки около 25%, тяжёлый и щит без верёвки.
func _live() -> int:
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", &"metal")
	cover.position = Vector3(2.0, 0.0, 0.0)
	_world.add_child(cover)
	var door := Node3D.new()
	door.set_script(DoorScript)
	door.set(&"role", &"player")
	_world.add_child(door)
	door.call(&"light_up")
	if not bool(door.get(&"lit")):
		return _fail("дверь игрока не зажглась")
	var entry_door := Node3D.new()
	entry_door.set_script(DoorScript)
	entry_door.set(&"role", &"entry")
	_world.add_child(entry_door)
	entry_door.call(&"light_up")
	if bool(entry_door.get(&"lit")):
		return _fail("вход зажёгся как выход")
	var enemy := Node3D.new()
	door.set(&"role", &"enemy")
	_waves.set("_armed", true)
	_waves.set("_room_mode", true)
	_waves.set("_allow_rope", true)
	_waves.set("_rng", RandomNumberGenerator.new())
	(_waves.get("_rng") as RandomNumberGenerator).seed = 1
	var body: Node = _waves.call(&"debug_force_spawn", "runner", Vector3(0.0, 0.9, -3.0))
	if body == null:
		return _fail("спавн не создал тело")
	var via := StringName(body.get_meta(&"spawn_via", &""))
	if via == &"rope":
		_rope_n += 1
		if not SpawnEntry.locked(body):
			return _fail("верёвка без неуязвимости")
	else:
		_door_n += 1
	var share := 0
	var rope := 0
	for _i: int in 40:
		var extra: Node = _waves.call(&"debug_force_spawn", "runner", Vector3(4.0, 0.9, -3.0))
		if extra == null:
			continue
		share += 1
		if StringName(extra.get_meta(&"spawn_via", &"")) == &"rope":
			rope += 1
		extra.free()
	print("DOOR_SPAWN sample rope=%d / %d via=%s" % [rope, share, String(via)])
	var ratio := 0.0 if share == 0 else float(rope) / float(share)
	if ratio < 0.15 or ratio > 0.35:
		return _fail("доля верёвки %.2f вне 25±10 п.п." % ratio)
	if SpawnEntry.can_rope("heavy") or SpawnEntry.can_rope("shield"):
		return _fail("тяжёлый на верёвке")
	if not SpawnEntry.can_rope("runner"):
		return _fail("боевик без верёвки")
	body.free()
	return 0


## paper_pick берёт две комнаты, не ближе 8 м, лампу сзади, свободный проём, ждёт 5 с, затем дальнюю; лампа видна без затенения.
func _pick() -> int:
	var a := { "id": 1, "pos": Vector3(0, 0, 20), "zone": 1, "occupied": false }
	var b := { "id": 2, "pos": Vector3(16, 0, 20), "zone": 2, "occupied": false }
	var near := { "id": 3, "pos": Vector3(0, 0, 2), "zone": 3, "occupied": false }
	var player := Vector3.ZERO
	var look := Vector3(0, 0, 1)
	var two: Dictionary = SpawnDoors.paper_pick([a, b], player, look, 0.0)
	if not bool(two.get("ok", false)) or int(two.get("zones", 0)) < 2:
		return _fail("группа не берёт две комнаты")
	var close: Dictionary = SpawnDoors.paper_pick([near, a], player, look, 0.0)
	if int(close.get("id", -1)) == 3:
		return _fail("дверь ближе 8 м взяли")
	var back := Vector3(0, 0, -1)
	var warn: Dictionary = SpawnDoors.paper_pick([a], player, back, 0.0)
	if not bool(warn.get("warn", false)):
		return _fail("дверь сзади без предупреждения")
	var front: Dictionary = SpawnDoors.paper_pick([a], player, look, 0.0)
	if bool(front.get("warn", false)):
		return _fail("дверь спереди с предупреждением")
	var busy := { "id": 5, "pos": Vector3(4, 0, 16), "zone": 2, "occupied": true }
	var free := SpawnDoors.paper_pick([busy, a], player, look, 0.0)
	if int(free.get("id", -1)) != 1:
		return _fail("очередь не взяла свободный проём")
	var stuck := SpawnDoors.paper_pick([busy], player, look, 1.0)
	if bool(stuck.get("ok", false)):
		return _fail("занятый проём выпустил тело")
	var mouth := { "id": 4, "pos": Vector3(0, 0, 12), "zone": 1, "player_in": true }
	var skip: Dictionary = SpawnDoors.paper_pick([mouth, a], player, look, 0.0)
	if int(skip.get("id", -1)) == 4:
		return _fail("игрок в проёме не отсек дверь")
	var none: Dictionary = SpawnDoors.paper_pick([near], player, look, 1.0)
	if bool(none.get("ok", false)):
		return _fail("ждали доступных дверей, но сразу вышли")
	var late: Dictionary = SpawnDoors.paper_pick([near], player, look, 5.0)
	if not bool(late.get("ok", false)) or not bool(late.get("fallback", false)):
		return _fail("после 5 с не взяли дальнюю")
	var lamp := Node3D.new()
	lamp.set_script(DoorScript)
	lamp.set(&"role", &"enemy")
	_world.add_child(lamp)
	lamp.call(&"begin_warn", 1.5)
	var mesh: MeshInstance3D = null
	for child in lamp.get_children():
		if child is MeshInstance3D and child.has_meta(&"night_keep"):
			mesh = child as MeshInstance3D
	if mesh == null or not mesh.visible:
		return _fail("лампа предупреждения не видна")
	if mesh.material_override == null:
		return _fail("у лампы нет материала")
	var mat := mesh.material_override as StandardMaterial3D
	if mat == null or mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
		return _fail("лампа гасится в темноте")
	lamp.free()
	return 0


## Пишет причину в журнал ошибок и возвращает 1.
func _fail(text: String) -> int:
	push_error(text)
	return 1
