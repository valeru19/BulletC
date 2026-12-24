## Слух (выстрел 12 / взрыв 20 / бег 6), обнаружение, коды причины.
## Вызывает владелец из своего тика. Ссылка на ночь — n.
## Док: docs/IMPLEMENTED.md › Мир и состояния
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")


func hear_shot(n: Node, place: Vector3) -> void:
	n._muzzle = Config.MUZZLE_FLASH
	hear(n, place, Config.HEAR_SHOT)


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
		n._search[Steer.nid(body)] = { "pos": place, "left": Config.SEARCH_TIME }


func age_search(n: Node, delta: float) -> void:
	var drop: Array[int] = []
	for id: Variant in n._search.keys():
		var row: Dictionary = n._search[id]
		row["left"] = float(row.get("left", 0.0)) - delta
		if float(row["left"]) <= 0.0:
			drop.append(int(id))
		else:
			n._search[id] = row
	for id: int in drop:
		n._search.erase(id)


func hunt_point(n: Node, body: Node3D, player: Node3D) -> Vector3:
	if n.sees_player(body, player):
		return player.global_position
	var id: int = Steer.nid(body)
	if n._search.has(id):
		return (n._search[id] as Dictionary).get("pos", body.global_position)
	return body.global_position


func searching(n: Node, body: Node3D) -> bool:
	return n._search.has(Steer.nid(body))


func detect_reason(n: Node, body: Node3D, player: Node3D) -> StringName:
	if not n.active() or body == null or player == null:
		return &""
	if n.room_lit:
		return &"light"
	if Catalog.nvg(n._kind(body)) and n._los(body, player.global_position):
		return &"nvg"
	if n._close(body.global_position, player.global_position) and n._los(body, player.global_position):
		return &"distance"
	if n._player_beam_on(player, body.global_position):
		return &"light"
	if n._is_patrol(body) and n._patrol_beam_on(body, player.global_position):
		return &"ray"
	if n.searching(body):
		return &"noise"
	if n._muzzle_lit(player.global_position, body.global_position) and n._los(
		body, player.global_position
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
	if not n._los(body, player.global_position):
		return false
	if Catalog.nvg(n._kind(body)):
		return true
	if n._close(body.global_position, player.global_position):
		return true
	if n._muzzle_lit(player.global_position, body.global_position):
		return true
	if n._player_beam_on(player, body.global_position):
		return true
	if n._patrol_beam_on(body, player.global_position):
		return true
	return false


func may_attack(n: Node, body: Node3D, player: Node3D) -> bool:
	return n.sees_player(body, player)
