## Слух ночи: выстрел в HEAR_SHOT, взрыв 20, бег 6. Пишет search, не цель тактики днём.
## День: last_known через tactics.note_player_shot с затуханием, не всем в помещении. Ссылка на ночь — n.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")


func hear_shot(n: Node, place: Vector3) -> void:
	n.muzzle = Config.MUZZLE_FLASH
	var reach: float = Config.HEAR_SHOT
	var weapon := n.get_tree().get_first_node_in_group(&"weapon")
	if weapon != null and weapon.has_method(&"hear_scale"):
		reach *= float(weapon.call(&"hear_scale"))
	hear(n, place, reach)


func hear_blast(n: Node, place: Vector3) -> void:
	hear(n, place, Config.HEAR_BLAST)


func hear_run(n: Node, player: Node3D, running: bool) -> void:
	if not running:
		return
	hear(n, player.global_position, Config.HEAR_RUN)


func hear(n: Node, place: Vector3, radius: float) -> void:
	if not n.active():
		return
	for node in n.get_tree().get_nodes_in_group(&"enemies"):
		var body: Node3D = node as Node3D
		if body == null:
			continue
		if body.global_position.distance_to(place) > radius:
			continue
		n.search[Steer.nid(body)] = { "pos": place, "left": Config.SEARCH_TIME }


func age_search(n: Node, delta: float) -> void:
	var drop: Array[int] = []
	for id: Variant in n.search.keys():
		var row: Dictionary = n.search[id]
		row["left"] = float(row.get("left", 0.0)) - delta
		if float(row["left"]) <= 0.0:
			drop.append(int(id))
		else:
			n.search[id] = row
	for id: int in drop:
		n.search.erase(id)


func hunt_point(n: Node, body: Node3D, player: Node3D) -> Vector3:
	var kind := StringName(str(body.get(&"kind")))
	if Catalog.nvg(kind):
		return player.global_position
	if n.sees_player(body, player):
		var id_see: int = Steer.nid(body)
		n.search[id_see] = { "pos": player.global_position, "left": Config.SEARCH_TIME }
		return player.global_position
	var id: int = Steer.nid(body)
	if not n.search.has(id):
		return body.global_position
	var row: Dictionary = n.search[id]
	var last: Vector3 = row.get("pos", body.global_position)
	if body.global_position.distance_to(last) > 1.6:
		return last
	if row.has("wander"):
		return row["wander"] as Vector3
	var spin := float((id * 17) % 360) * TAU / 360.0
	var wander := last + Vector3(sin(spin), 0.0, cos(spin)) * 3.5
	row["wander"] = wander
	n.search[id] = row
	return wander


func searching(n: Node, body: Node3D) -> bool:
	return n.search.has(Steer.nid(body))


func detect_reason(n: Node, body: Node3D, player: Node3D) -> StringName:
	if not n.active() or body == null or player == null:
		return &""
	if n.room_lit:
		return &"light"
	if Catalog.nvg(n.kind(body)) and n.los(body, player.global_position):
		return &"nvg"
	if n.close(body.global_position, player.global_position) and n.los(body,
		player.global_position):
		return &"distance"
	if n.player_beam_on(player, body.global_position):
		return &"light"
	if n.is_patrol(body) and n.patrol_beam_on(body, player.global_position):
		return &"ray"
	if n.searching(body):
		return &"noise"
	if (
		n.muzzle_lit(player.global_position, body.global_position)
		and n.los(body, player.global_position)
	):
		return &"flash"
	if n.sees_player(body, player):
		return &"light"
	return &""


func detected(n: Node, body: Node3D, player: Node3D) -> bool:
	return n.active() and n.sees_player(body, player)


func sees_player(n: Node, body: Node3D, player: Node3D) -> bool:
	if not n.active() or n.room_lit:
		return true
	if body == null or player == null:
		return false
	if not n.los(body, player.global_position):
		return false
	if Catalog.nvg(n.kind(body)):
		return true
	if n.close(body.global_position, player.global_position):
		return true
	if n.muzzle_lit(player.global_position, body.global_position):
		return true
	if n.player_beam_on(player, body.global_position):
		return true
	if n.patrol_beam_on(body, player.global_position):
		return true
	return false


func may_attack(n: Node, body: Node3D, player: Node3D) -> bool:
	return n.sees_player(body, player)
