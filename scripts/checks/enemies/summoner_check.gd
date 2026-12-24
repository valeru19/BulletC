## Радист: 1,5 с, через дверь, отмена смертью, cap боевиков, fallback.
## Проверка, в игру не входит.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")
const DoorScript := preload("res://scripts/world/room/door.gd")


func _process(_delta: float) -> bool:
	var bad := 0
	if not is_equal_approx(Config.attack_warn(&"summon_portal"), 1.5):
		push_error("подготовка радиста не 1,5 с")
		bad += 1
	var player := _player(Vector3(0.0, 0.9, 4.0))
	var door := Node3D.new()
	door.set_script(DoorScript)
	door.set(&"role", &"enemy")
	root.add_child(door)
	door.global_position = Vector3(16.0, 0.0, 0.0)
	var radio := _radio(Vector3.ZERO)
	var at: Vector3 = radio.call(&"_summon_at")
	if at.distance_to(door.global_position) > 3.0:
		push_error("метка не у двери")
		bad += 1
	radio.call(&"_open_portal", at)
	if float(radio.get(&"_portal_left")) < 1.4:
		push_error("нет подготовки 1,5 с")
		bad += 1
	radio.call(&"_die")
	if not get_nodes_in_group(&"enemies").is_empty() and radio.is_queued_for_deletion():
		pass
	var spawned := 0
	for node in get_nodes_in_group(&"enemies"):
		if String(node.get(&"kind")) == "runner":
			spawned += 1
	if spawned > 0:
		push_error("смерть в подготовке всё равно призвала")
		bad += 1
	door.free()
	var world := Node3D.new()
	world.set_script(DummyArena)
	root.add_child(world)
	current_scene = world
	var siege := Node.new()
	siege.set_script(DummySiege)
	siege.add_to_group(&"siege")
	root.add_child(siege)
	var radio2 := _radio(Vector3(1.0, 0.7, 0.0))
	var fallback: Vector3 = radio2.call(&"_summon_at")
	var mark := Vector3(8.0, 0.0, 0.0)
	print("SUMMON siege_fallback=%s spawned=%d bad=%d" % [str(fallback), spawned, bad])
	if fallback.distance_to(mark) > 1.5:
		push_error("осада без двери не взяла точку спавна")
		bad += 1
	player.free()
	if bad > 0:
		quit(1)
		return true
	print("SUMMONER_EXIT 0")
	quit(0)
	return true


func _radio(at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[&"summoner"]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", &"summoner")
	body.set(&"behavior", &"summoner")
	body.set(&"hp", 45)
	body.set(&"speed", 2.0)
	body.set(&"color", row["color"])
	root.add_child(body)
	body.global_position = at
	body.set_physics_process(false)
	return body


func _player(at: Vector3) -> CharacterBody3D:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.add_to_group(&"player")
	root.add_child(player)
	player.global_position = at
	player.set_physics_process(false)
	return player


class DummySiege extends Node:
	func active() -> bool:
		return true


class DummyArena extends Node3D:
	func _spawn_points() -> Array:
		return [Vector3(8.0, 0.0, 0.0)]
