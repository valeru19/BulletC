## Ящики и эвакуация осады.
## Вызывает владелец из своего тика. Ссылка на осаду — s.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const CrateScript := preload("res://scripts/world/siege/siege_crate.gd")
const SceneContext := preload("res://scripts/runtime/scene_context.gd")


func maybe_crate(s: Node, index: int) -> void:
	if index >= s.wave_max:
		return
	if not s.crate_waves(s.wave_max).has(index):
		return
	spawn_crate(s, s.room_center(s.room), &"wave", index)


func place_static_crates(s: Node) -> void:
	if not s._static_mid:
		spawn_crate(s, s.room_center(1), &"mid", 0)
		s._static_mid = true
	if not s._static_last:
		spawn_crate(s, s.room_center(2), &"last", 0)
		s._static_last = true


func spawn_crate(s: Node, place: Vector3, kind: StringName, wave_n: int) -> void:
	var crate: Node3D = Node3D.new()
	crate.set_script(CrateScript)
	crate.set(&"crate_kind", kind)
	crate.set(&"wave_n", wave_n)
	var band: int = 2
	if kind == &"wave":
		band = s.third(maxi(1, wave_n), s.wave_max)
	elif kind == &"mid":
		band = 1
	crate.set(&"third", band)
	s.get_parent().add_child(crate)
	crate.global_position = Vector3(place.x, 0.4, place.z)


func loot_roll(s: Node) -> float:
	return s._loot.randf()


func loot_index(s: Node, count: int) -> int:
	if count <= 0:
		return 0
	return s._loot.randi() % count


func near_crate(s: Node, body: Node3D) -> Node3D:
	var best: Node3D = null
	var best_d: float = 4.0
	for node in s.get_tree().get_nodes_in_group(&"siege_crates"):
		var crate: Node3D = node as Node3D
		if crate == null:
			continue
		var d: float = body.global_position.distance_to(crate.global_position)
		if d < best_d:
			best_d = d
			best = crate
	return best


func drop_loot(place: Vector3) -> void:
	var bag = null if SceneContext.current == null else SceneContext.current.loot
	if bag != null:
		bag.spawn_pickup(&"ammo", place, 8, 0.0)


func tick_actor(s: Node, body: CharacterBody3D, pace: float) -> bool:
	if not s.active() or int(body.get(&"hp")) <= 0:
		return false
	if s.held(body):
		body.velocity = Vector3.ZERO
		body.move_and_slide()
		return true
	var crate: Node3D = near_crate(s, body)
	if crate == null:
		return false
	var offset: Vector3 = crate.global_position - body.global_position
	offset.y = 0.0
	if offset.length() > 1.4:
		body.velocity = offset.normalized() * pace
		body.move_and_slide()
		return true
	if s._looter == 0:
		s._looter = body.get_instance_id()
		s._loot_left = s._loot.randf_range(Config.SIEGE_LOOT_MIN, Config.SIEGE_LOOT_MAX)
	if s._looter != body.get_instance_id():
		return false
	body.velocity = Vector3.ZERO
	body.move_and_slide()
	if s._loot_left > 0.0:
		return true
	s._looter = 0
	body.set_meta(&"siege_loot", true)
	return false


func evacuate(s: Node) -> void:
	if s._done:
		return
	s._done = true
	var flow: Node = s.get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return
	flow.set(&"victory", true)
	flow.set(&"reason", "Операция выполнена")
	flow.call(&"change", flow.State.RUN_END)
