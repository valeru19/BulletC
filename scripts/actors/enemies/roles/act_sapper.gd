## Поведение подрывника, не отдельное тело. Капсула — enemy_profile.gd.
## Короткий телеграф, затем взрыв на себе. Смерть во время замаха взрыв отменяет.
## Хозяин — body. Вызывает профиль каждый кадр.
## Док: docs/DESIGN_BIBLE.md › 6. Враги; docs/ENEMIES.md
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")


func run(
	body: CharacterBody3D,
	delta: float,
	player: Node3D,
	_direction: Vector3,
	distance: float,
) -> void:
	var cover: Node3D = null
	var goal: Vector3 = player.global_position
	if Squad.bound(body):
		cover = Squad.cover(body)
		goal = Squad.goal(body, cover.global_position if cover != null else player.global_position)
	else:
		cover = nearest_cover(body)
		if cover != null and body.global_position.distance_to(cover.global_position) < distance:
			goal = cover.global_position
	var steered: Vector3 = Steer.move_target(body, goal)
	var to_goal: Vector3 = steered - body.global_position
	to_goal.y = 0.0
	if to_goal.length() > Config.SAPPER_BLAST_RANGE:
		body.armed = false
		body.telegraph = 0.0
		body.velocity = to_goal.normalized() * body.pace()
		body.face(to_goal.normalized())
		return
	body.velocity = Vector3.ZERO
	if not body.armed:
		body.armed = true
		body.telegraph = Config.attack_warn(&"sapper_blast")
		body.cue(float(Config.TELEGRAPHS[&"sapper_blast"]["hz"]))
	body.telegraph -= delta
	if body.telegraph > 0.0:
		return
	explode(body)


func explode(body: CharacterBody3D) -> void:
	if body.exploded:
		return
	body.exploded = true
	var effects: Node = body.get_tree().get_first_node_in_group(&"effects")
	if effects != null:
		effects.call("explode", body.global_position, body)
	body.die()


func nearest_cover(body: CharacterBody3D) -> Node3D:
	var best: Node3D = null
	var best_distance: float = 8.0
	for node in body.get_tree().get_nodes_in_group(&"covers"):
		var cover: Node3D = node as Node3D
		if cover == null:
			continue
		var distance: float = body.global_position.distance_to(cover.global_position)
		if distance < best_distance:
			best = cover
			best_distance = distance
	return best
