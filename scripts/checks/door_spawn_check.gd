## Двери в стенах, спавн через дверь и верёвку, экранирование.
## Док: docs/IMPLEMENTED.md › Арены. Проверка, в игру не входит
extends SceneTree

const Archetypes := preload("res://scripts/data/archetypes.gd")
const Layout := preload("res://scripts/world/layout.gd")
const Config := preload("res://scripts/data/config.gd")
const SpawnEntry := preload("res://scripts/world/spawn_entry.gd")
const WaveScript := preload("res://scripts/world/wave_manager.gd")
const DoorScript := preload("res://scripts/world/door.gd")
const CoverScript := preload("res://scripts/world/cover.gd")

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
	for biome: int in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7 + biome
		var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
		var radius := int(built.get("radius", 6))
		for door: Dictionary in built.get("player_doors", []):
			if not _on_edge(door, radius):
				bad += _fail("дверь игрока не в стене")
		for door: Dictionary in built.get("enemy_doors", []):
			if not _on_edge(door, radius):
				bad += _fail("дверь противника не в стене")
		if (built.get("player_doors", []) as Array).is_empty():
			bad += _fail("нет двери игрока")
		if (built.get("enemy_doors", []) as Array).is_empty():
			bad += _fail("нет двери противника")
	return bad


func _on_edge(door: Dictionary, radius: int) -> bool:
	var x := int(door.get("x", 0))
	var z := int(door.get("z", 0))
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
