## Опасности по архетипу: таблица, урон, баллон, обломки, рубильник.
## Док: docs/IMPLEMENTED.md › Арены. Проверка, в игру не входит
extends SceneTree

const Archetypes := preload("res://scripts/data/archetypes.gd")
const Config := preload("res://scripts/data/config.gd")
const HazardScript := preload("res://scripts/world/hazards/hazard.gd")
const FixtureScript := preload("res://scripts/world/hazards/fixture.gd")
const CoverScript := preload("res://scripts/world/cover/cover.gd")
const EffectsScript := preload("res://scripts/fx/effects.gd")

var _phase := 0
var _world: Node3D
var _fx: Node
var _bad := 0


class Probe extends CharacterBody3D:
	var taken: int = 0
	var hp: int = 100


	func take_damage(amount: int, _src: String = "") -> void:
		taken += amount
		hp -= amount


func _process(_delta: float) -> bool:
	if _phase == 0:
		_world = Node3D.new()
		root.add_child(_world)
		_fx = Node.new()
		_fx.set_script(EffectsScript)
		_world.add_child(_fx)
		_phase = 1
		return false
	if _phase == 1:
		_bad += _table()
		_bad += _hits()
		_bad += _gas()
		_bad += _switch()
		print("HAZARD_SPAWN bad=%d" % _bad)
		if _bad != 0:
			quit(1)
			return true
		print("HAZARD_SPAWN_EXIT 0")
		quit(0)
		return true
	return true


func _table() -> int:
	var expect := {
		&"wh_dock": [&"fire", &"gas"],
		&"wh_maze": [&"plate", &"gas"],
		&"wh_office": [&"plate"],
		&"sh_line": [&"plate", &"fire"],
		&"sh_hall": [&"gas", &"plate"],
		&"sh_booth": [&"turret", &"plate"],
		&"sh_tools": [&"fire", &"gas"],
		&"yd_fence": [&"turret", &"plate"],
		&"yd_ruin": [&"debris", &"gas"],
	}
	for id: StringName in expect.keys():
		var got: Array = Archetypes.hazard_pool(id)
		if str(got) != str(expect[id]):
			return _fail("%s опасности %s" % [String(id), str(got)])
	if Config.HAZARD_PLATE_DAMAGE != 8 or Config.HAZARD_DEBRIS_DAMAGE != 20:
		return _fail("урон опасностей не по таблице")
	if Config.HAZARD_GAS_DAMAGE != 60 or Config.TURRET_DAMAGE != 6:
		return _fail("баллон или турель не по таблице")
	if absf(Config.HAZARD_PLATE_OFF - 1.7) > 0.01 or absf(Config.TURRET_CAPTURE - 15.0) > 0.01:
		return _fail("цикл плиты или перехват не по таблице")
	print("HAZARD_SPAWN table ok")
	return 0


func _hits() -> int:
	var plate := _hazard(&"plate", Vector3.ZERO)
	var player := _probe(Config.LAYER_PLAYER, true)
	var enemy := _probe(Config.LAYER_ENEMY, false)
	player.global_position = Vector3(0.0, 0.9, 0.0)
	enemy.global_position = Vector3(0.0, 0.9, 0.0)
	plate.set(&"_clock", Config.HAZARD_PLATE_OFF + Config.HAZARD_PLATE_WARN + 0.2)
	plate.set(&"_on_tick", 1.0)
	plate.call(&"_plate", 0.0)
	print("HAZARD_SPAWN plate player=%d enemy=%d" % [player.taken, enemy.taken])
	if player.taken != enemy.taken or player.taken != Config.HAZARD_PLATE_DAMAGE:
		plate.free()
		player.free()
		enemy.free()
		return _fail("плита бьёт не одинаково")
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", &"wood")
	cover.set(&"hp", 90)
	cover.set(&"_max_hp", 90)
	_world.add_child(cover)
	cover.global_position = Vector3(0.0, 0.7, 0.0)
	cover.add_to_group(&"covers")
	plate.call(&"_hurt", 8, "плита")
	var hp := int(cover.get(&"hp"))
	plate.free()
	player.free()
	enemy.free()
	cover.free()
	if hp < 90:
		return _fail("плита бьёт укрытие")
	return 0


func _gas() -> int:
	var a := _hazard(&"gas", Vector3.ZERO)
	var b := _hazard(&"gas", Vector3(1.5, 0.0, 0.0))
	a.call(&"take_damage", 1)
	var gone := not is_instance_valid(a) or a.is_queued_for_deletion()
	print(
		"HAZARD_SPAWN gas gone=%s chain=%s"
		% [str(gone), str(not is_instance_valid(b) or b.is_queued_for_deletion())]
	)
	if not gone:
		return _fail("баллон не взорвался от попадания")
	if is_instance_valid(b) and not b.is_queued_for_deletion():
		b.free()
	return 0


func _switch() -> int:
	var turret := StaticBody3D.new()
	turret.set_script(FixtureScript)
	turret.set(&"mode", &"turret")
	_world.add_child(turret)
	var sw := StaticBody3D.new()
	sw.set_script(FixtureScript)
	sw.set(&"mode", &"switch")
	_world.add_child(sw)
	turret.call(&"capture")
	if StringName(turret.get(&"_phase")) != &"captured":
		turret.free()
		sw.free()
		return _fail("рубильник не перехватывает турель")
	turret.free()
	sw.free()
	return 0


func _hazard(kind: StringName, at: Vector3) -> Node:
	var body := StaticBody3D.new()
	body.set_script(HazardScript)
	body.set(&"kind", kind)
	_world.add_child(body)
	body.global_position = at
	return body


func _probe(layer: int, as_player: bool) -> Probe:
	var probe := Probe.new()
	probe.collision_layer = layer
	probe.collision_mask = 0
	if as_player:
		probe.add_to_group(&"player")
	else:
		probe.add_to_group(&"enemies")
	_world.add_child(probe)
	return probe


func _fail(text: String) -> int:
	push_error(text)
	return 1
