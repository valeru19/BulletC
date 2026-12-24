## Двери в стенах, спавн через дверь и верёвку, экранирование.
## Док: docs/IMPLEMENTED.md › Арены. Проверка, в игру не входит
extends SceneTree

const Archetypes := preload("res://scripts/data/archetypes.gd")
const Layout := preload("res://scripts/world/room/layout.gd")
const Config := preload("res://scripts/data/config.gd")
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")
const WaveScript := preload("res://scripts/world/wave_manager.gd")
const DoorScript := preload("res://scripts/world/room/door.gd")
const CoverScript := preload("res://scripts/world/cover/cover.gd")

var _phase := 0
var _world: Node3D
var _waves: Node
var _bad := 0
var _rope_n := 0
var _door_n := 0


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
		print("DOOR_SPAWN rope=%d door=%d bad=%d" % [_rope_n, _door_n, _bad])
		if _bad != 0:
			quit(1)
			return true
		print("DOOR_SPAWN_EXIT 0")
		quit(0)
		return true
	return true


func _data() -> int:
	var bad := 0
	var marks: Dictionary = { }
	for biome: int in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7 + biome
		var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
		var radius := int(built.get("radius", 6))
		var mask: Dictionary = built.get("mask", { })
		# Было: край квадрата radius. Стало: контур пола комнаты. Причина: G1.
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


func _fail(text: String) -> int:
	push_error(text)
	return 1
