## Подрывник: шаг к укрытию или игроку, замах, затем взрыв. Смерть в замахе взрыв не запускает, потому что кадр больше не идёт.
## enemy_profile.gd (общий каркас ролей) зовёт run из своего кадра. Длительность замаха — config.gd. extends RefCounted.
## Док: docs/ENEMIES.md

extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает squad.gd (слоты окружения).
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")


## Кадр подрывника: шаг к цели, замах на месте, взрыв когда замах кончился.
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


## Взрыв на месте тела и смерть. Повторно не взрывается.
func explode(body: CharacterBody3D) -> void:
	if body.exploded:
		return
	body.exploded = true
	var effects: Node = body.get_tree().get_first_node_in_group(&"effects")
	if effects != null:
		body.set_meta(&"blast_kind", &"grenade")
		effects.call("explode", body.global_position, body)
	body.die()


## Ближайшее укрытие в радиусе поиска.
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
