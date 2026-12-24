## Защита от взрыва укрытиями: слои ×0,5, стена 0, сломанный ящик всё равно режет.
## Док: docs/IMPLEMENTED.md › Арены. Проверка, в игру не входит
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const CoverScript := preload("res://scripts/world/cover/cover.gd")
const EffectsScript := preload("res://scripts/fx/effects.gd")

var _phase := 0
var _fx: Node
var _world: Node3D
var _bad := 0


class Probe extends CharacterBody3D:
	var taken: int = 0
	var hp: int = 100


	func take_damage(amount: int, _src: String = "") -> void:
		taken += amount
		hp -= amount


	func hurt(amount: int, _kind: StringName, _dir: Vector3) -> void:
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
		_bad += _open_vs_one()
		_bad += _two_layers()
		_bad += _wall_zero()
		_bad += _broken_still_shields()
		_bad += _cover_takes_90()
		_bad += _player_matches_enemy()
		_bad += _self_half()
		print("BLAST_COVER capped=%s" % str(_fx.get("blast_ray_capped")))
		print("BLAST_COVER bad=%d" % _bad)
		if _bad != 0:
			quit(1)
			return true
		print("BLAST_COVER_EXIT 0")
		quit(0)
		return true
	return true


func _open_vs_one() -> int:
	var open_hit := _blast_at([], Vector3(0.0, 0.7, 4.0), false)
	var one_hit := _blast_at([Vector3(0.0, 0.7, 2.0)], Vector3(0.0, 0.7, 4.0), false)
	print("BLAST_COVER open=%d one=%d" % [open_hit, one_hit])
	if open_hit <= 0:
		return _fail("открытый взрыв не нанёс урон")
	if one_hit != int(round(float(open_hit) * 0.5)):
		return _fail("один ящик не дал половину: %d vs %d" % [one_hit, open_hit])
	return 0


func _two_layers() -> int:
	var open_hit := _blast_at([], Vector3(0.0, 0.7, 5.0), false)
	var two_hit := _blast_at(
		[Vector3(0.0, 0.7, 1.8), Vector3(0.0, 0.7, 3.4)],
		Vector3(0.0, 0.7, 5.0),
		false,
	)
	print("BLAST_COVER two=%d open=%d" % [two_hit, open_hit])
	if two_hit != int(round(float(open_hit) * 0.25)):
		return _fail("два ящика не дали четверть: %d vs %d" % [two_hit, open_hit])
	return 0


func _wall_zero() -> int:
	var wall := StaticBody3D.new()
	wall.collision_layer = Config.LAYER_WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 0.4)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(0.0, 1.5, 2.0)
	_world.add_child(wall)
	var hit := _blast_at([], Vector3(0.0, 0.7, 4.0), false)
	wall.free()
	print("BLAST_COVER wall=%d" % hit)
	if hit != 0:
		return _fail("стена помещения не гасит взрыв")
	return 0


func _broken_still_shields() -> int:
	var cover := _cover_at(Vector3(0.0, 0.7, 2.0), Config.WOOD_HP, &"wood")
	var probe := _probe_at(Vector3(0.0, 0.7, 4.0), false)
	_fx.call(
		&"explode_tuned",
		Vector3(0.0, 0.7, 0.0),
		_fx,
		5.0,
		Config.PLAYER_GRENADE_DAMAGE,
		Config.PLAYER_GRENADE_COVER,
	)
	var hit: int = probe.taken
	var gone := (
		not is_instance_valid(cover) or cover.is_queued_for_deletion() or int(cover.get(&"hp")) <= 0
	)
	print("BLAST_COVER broken_shield=%d gone=%s" % [hit, str(gone)])
	probe.free()
	if is_instance_valid(cover):
		cover.free()
	if not gone:
		return _fail("ящик не сломался от 90")
	if hit <= 0:
		return _fail("сломанный ящик не защитил")
	return 0


func _cover_takes_90() -> int:
	var cover := _cover_at(Vector3(0.0, 0.7, 2.0), Config.METAL_HP, &"metal")
	_fx.call(
		&"explode_tuned",
		Vector3(0.0, 0.7, 0.0),
		_fx,
		5.0,
		Config.PLAYER_GRENADE_DAMAGE,
		Config.PLAYER_GRENADE_COVER,
	)
	var hp := -1
	if is_instance_valid(cover) and not cover.is_queued_for_deletion():
		hp = int(cover.get(&"hp"))
	print("BLAST_COVER cover_hp=%d" % hp)
	if is_instance_valid(cover):
		cover.free()
	if hp != Config.METAL_HP - Config.PLAYER_GRENADE_COVER:
		return _fail("укрытие не получило 90")
	return 0


func _player_matches_enemy() -> int:
	var target := Vector3(0.0, 0.7, 4.0)
	var covers: Array[Vector3] = [Vector3(0.0, 0.7, 2.0)]
	var enemy_open := _blast_at([], target, false)
	var enemy_hid := _blast_at(covers, target, false)
	var player_open := _blast_at([], target, true)
	var player_hid := _blast_at(covers, target, true)
	print(
		"BLAST_COVER enemy_open=%d enemy_hid=%d player_open=%d player_hid=%d"
		% [enemy_open, enemy_hid, player_open, player_hid]
	)
	if enemy_open <= 0 or player_open <= 0:
		return _fail("нет открытого урона для сравнения защиты")
	if (
		enemy_hid != int(round(float(enemy_open) * 0.5))
		or player_hid != int(round(float(player_open) * 0.5))
	):
		return _fail("множитель защиты игрока и врага разный")
	return 0


func _self_half() -> int:
	_cover_at(Vector3(0.0, 0.7, 2.0), Config.METAL_HP, &"metal")
	var probe := _probe_at(Vector3(0.0, 0.7, 4.0), true)
	_fx.call(
		&"explode_tuned",
		Vector3(0.0, 0.7, 0.0),
		_fx,
		5.0,
		Config.PLAYER_GRENADE_DAMAGE,
		Config.PLAYER_GRENADE_COVER,
	)
	var hit: int = probe.taken
	print("BLAST_COVER self=%d" % hit)
	_clear_covers()
	probe.free()
	if hit != 20:
		return _fail("самоурон за ящиком не 20, а %d" % hit)
	return 0


func _blast_at(spots: Array, target: Vector3, as_player: bool) -> int:
	var covers: Array[Node] = []
	for spot: Vector3 in spots:
		covers.append(_cover_at(spot, Config.METAL_HP, &"metal"))
	var probe := _probe_at(target, as_player)
	_fx.call(
		&"explode_tuned",
		Vector3(0.0, 0.7, 0.0),
		_fx,
		5.0,
		Config.PLAYER_GRENADE_DAMAGE,
		Config.PLAYER_GRENADE_COVER,
	)
	var hit: int = probe.taken
	probe.free()
	for cover: Node in covers:
		if is_instance_valid(cover):
			cover.free()
	return hit


func _probe_at(place: Vector3, as_player: bool) -> Probe:
	var probe := Probe.new()
	probe.collision_layer = Config.LAYER_PLAYER if as_player else Config.LAYER_ENEMY
	probe.collision_mask = 0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.35
	shape.shape = sphere
	probe.add_child(shape)
	if as_player:
		probe.add_to_group(&"player")
	else:
		probe.add_to_group(&"enemies")
	probe.position = place
	_world.add_child(probe)
	return probe


func _cover_at(place: Vector3, hp: int, material: StringName) -> Node:
	var cover := StaticBody3D.new()
	cover.set_script(CoverScript)
	cover.set(&"material_id", material)
	cover.set(&"hp", hp)
	cover.set(&"_max_hp", hp)
	cover.set(&"is_column", false)
	cover.position = Vector3(place.x, 0.0, place.z)
	_world.add_child(cover)
	return cover


func _clear_covers() -> void:
	for node in get_nodes_in_group(&"covers"):
		if is_instance_valid(node):
			node.free()


func _fail(text: String) -> int:
	push_error(text)
	return 1
