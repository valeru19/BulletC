## Гранатомётчик: бросок, круг падения, отход от своих гранат.
## Вызывает владелец из своего тика. Ссылка на тело — body.
## Док: docs/DESIGN_BIBLE.md › 6. Враги
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
const GrenadeScript := preload("res://scripts/combat/grenade.gd")
const RngTap := preload("res://scripts/runtime/rng_tap.gd")


func run(body: CharacterBody3D, delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	if Squad.bound(body):
		var dest: Vector3 = Squad.goal(body, player.global_position)
		var to_post: Vector3 = dest - body.global_position
		to_post.y = 0.0
		if to_post.length() > 2.2 or not Squad.may_shoot(body):
			var goal: Vector3 = Steer.move_target(body, dest)
			var step: Vector3 = goal - body.global_position
			step.y = 0.0
			if step.length() > Config.AIM_RAY_EPSILON:
				var around: Vector3 = step / step.length()
				body.velocity = Vector3(around.x, 0.0, around.z) * body._pace()
				body._face(around)
			else:
				body.velocity = Vector3.ZERO
			return
	elif distance > Config.SHOOTER_RANGE:
		var chase: Vector3 = Steer.move_target(body, player.global_position)
		var step: Vector3 = chase - body.global_position
		step.y = 0.0
		if step.length() > Config.AIM_RAY_EPSILON:
			var around: Vector3 = step / step.length()
			body.velocity = Vector3(around.x, 0.0, around.z) * body._pace()
			body._face(around)
		return
	if step_off_landing(body):
		return
	body.velocity = Vector3.ZERO
	body._face(direction)
	body._grenade_wait -= Steer.cool_delta(body, delta)
	if body._grenade_wait <= Config.GRENADE_FLOOR_WARN:
		commit_landing(body, player)
		show_fall(body, true)
	if body._grenade_wait > Config.attack_warn(&"grenade_lob"):
		return
	body._telegraph = body._grenade_wait
	if body._grenade_wait > 0.0:
		return
	throw_at(body, body._fall_point if body._fall_ready else player.global_position)
	clear_landing(body)
	body._grenade_wait = Config.GRENADE_INTERVAL


func commit_landing(body: CharacterBody3D, player: Node3D) -> void:
	if body._fall_ready:
		return
	var cover_shot: bool = false
	if body.has_meta(&"cover_shot"):
		cover_shot = body.get_meta(&"cover_shot") == true
	else:
		cover_shot = RngTap.rf() >= Config.GRENADE_PRED_SHARE
	if cover_shot:
		var cover: Node3D = Squad.cover(body)
		if cover == null:
			cover = nearest_cover(body)
		body._fall_point = cover.global_position if cover != null else player.global_position
	else:
		var t: float = maxf(body._grenade_wait, 0.0) + Config.GRENADE_TIME
		body._fall_point = Predict.point(body, player, t, Steer.nid(body))
	body._fall_ready = true


func clear_landing(body: CharacterBody3D) -> void:
	body._fall_ready = false
	show_fall(body, false)


func show_fall(body: CharacterBody3D, show: bool) -> void:
	if body._fall_mark == null:
		return
	body._fall_mark.visible = show
	if show:
		body._fall_mark.global_position = Vector3(body._fall_point.x, 0.04, body._fall_point.z)


func step_off_landing(body: CharacterBody3D) -> bool:
	if not body._fall_ready:
		return false
	var offset: Vector3 = body.global_position - body._fall_point
	offset.y = 0.0
	if offset.length() > Config.BLAST_RADIUS or offset.length_squared() < Config.AIM_RAY_EPSILON:
		return false
	body.velocity = offset.normalized() * body._pace()
	body._face(offset.normalized())
	return true


func throw_at(body: CharacterBody3D, lead: Vector3) -> void:
	var grenade: Node3D = Node3D.new()
	grenade.set_script(GrenadeScript)
	var scene: Node = body.get_tree().current_scene
	if scene == null:
		return
	scene.add_child(grenade)
	grenade.call("launch", body.global_position, lead)
	Squad.told_shot(body)


func avoid_grenade(body: CharacterBody3D) -> bool:
	if body.get_tree().get_node_count_in_group(&"grenades") == 0:
		return false
	var away: Vector3 = Vector3.ZERO
	for node in body.get_tree().get_nodes_in_group(&"grenades"):
		var grenade: Node3D = node as Node3D
		if grenade == null:
			continue
		var offset: Vector3 = body.global_position - grenade.global_position
		offset.y = 0.0
		var far: bool = offset.length() > Config.BLAST_RADIUS
		if far or offset.length_squared() < Config.AIM_RAY_EPSILON:
			continue
		away += offset.normalized()
	if away.length_squared() < Config.AIM_RAY_EPSILON:
		return false
	body.velocity = away.normalized() * body._pace()
	body._face(away.normalized())
	Steer.apart(body)
	if body.has_meta(&"trace_id"):
		Steer.slide(body, true)
	else:
		body.move_and_slide()
	body._lock_y()
	return true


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

