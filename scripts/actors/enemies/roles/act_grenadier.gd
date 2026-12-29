## Гранатомётчик: бросок, круг падения, отход от своих гранат. Своего _process нет.
## enemy_profile.gd (общий каркас ролей) зовёт run. Состояния ведёт fsm.gd (помощник явных состояний). extends RefCounted.
## Док: docs/ENEMIES.md

extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает squad.gd (слоты окружения).
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
## Подключает predict.gd (упреждение хода игрока).
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
## Подключает grenade.gd (граната).
const GrenadeScript := preload("res://scripts/combat/grenade.gd")
## Подключает rng_tap.gd (поток случайных чисел).
const RngTap := preload("res://scripts/runtime/rng_tap.gd")
## Подключает fsm.gd (состояния роли).
const Fsm := preload("res://scripts/actors/enemies/core/fsm.gd")

## Разрешённые переходы состояний гранатомётчика.
const EDGES := {
	&"post": [&"wait", &"chase"],
	&"chase": [&"wait", &"post"],
	&"step_off": [&"wait"],
	&"wait": [&"telegraph", &"step_off"],
	&"telegraph": [&"wait"],
}

## Помощник явных состояний этого гранатомётчика.
var fsm: RefCounted = Fsm.new()


## Кадр гранатомётчика: пост, погоня, отход от точки падения, ожидание, замах, бросок.
func run(
	body: CharacterBody3D,
	delta: float,
	player: Node3D,
	direction: Vector3,
	distance: float,
) -> void:
	fsm.tick(body, delta)
	var in_band := (
		distance >= Config.GRENADE_POST_MIN - 1.5 and distance <= Config.GRENADE_POST_MAX + 1.5
	)
	var can_lob := Squad.may_shoot(body) and Steer.sees(body, player.global_position) and in_band
	if Squad.bound(body) and not can_lob:
		var dest: Vector3 = Squad.goal(body, player.global_position)
		var to_post: Vector3 = dest - body.global_position
		to_post.y = 0.0
		if to_post.length() > 0.4 or not in_band:
			_go(body, &"post")
			var goal: Vector3 = Steer.move_target(body, dest)
			var step: Vector3 = goal - body.global_position
			step.y = 0.0
			if step.length() > Config.AIM_RAY_EPSILON:
				var around: Vector3 = step / step.length()
				body.velocity = Vector3(around.x, 0.0, around.z) * body.pace()
				body.face(around)
			else:
				body.velocity = Vector3.ZERO
			return
		body.velocity = Vector3.ZERO
		return
	elif (not Squad.bound(body)) and distance > Config.GRENADE_POST_MAX:
		_go(body, &"chase")
		var chase: Vector3 = Steer.move_target(body, player.global_position)
		var step: Vector3 = chase - body.global_position
		step.y = 0.0
		if step.length() > Config.AIM_RAY_EPSILON:
			var around: Vector3 = step / step.length()
			body.velocity = Vector3(around.x, 0.0, around.z) * body.pace()
			body.face(around)
		return
	if step_off_landing(body):
		_go(body, &"step_off")
		return
	body.velocity = Vector3.ZERO
	body.face(direction)
	body.grenade_wait -= Steer.cool_delta(body, delta)
	if body.grenade_wait <= Config.GRENADE_FLOOR_WARN:
		commit_landing(body, player)
		show_fall(body, true)
	if body.grenade_wait > Config.attack_warn(&"grenade_lob"):
		_go(body, &"wait")
		return
	body.telegraph = body.grenade_wait
	if body.grenade_wait > 0.0:
		_go(body, &"telegraph")
		return
	_go(body, &"wait")
	throw_at(body, body.fall_point if body.fall_ready else player.global_position)
	clear_landing(body)
	body.grenade_wait = Config.GRENADE_INTERVAL


## Меняет явное состояние гранатомётчика.
func _go(body: CharacterBody3D, next: StringName) -> void:
	fsm.change(body, next)


## Фиксирует точку падения: укрытие или предсказанная точка игрока.
func commit_landing(body: CharacterBody3D, player: Node3D) -> void:
	if body.fall_ready:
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
		body.fall_point = cover.global_position if cover != null else player.global_position
	else:
		var t: float = maxf(body.grenade_wait, 0.0) + Config.GRENADE_TIME
		body.fall_point = Predict.point(body, player, t, Steer.nid(body))
	body.fall_ready = true


## Снимает фиксацию точки падения и гасит круг на полу.
func clear_landing(body: CharacterBody3D) -> void:
	body.fall_ready = false
	show_fall(body, false)


## Показывает или гасит круг падения в зафиксированной точке.
func show_fall(body: CharacterBody3D, show: bool) -> void:
	if body.fall_mark == null:
		return
	body.fall_mark.visible = show
	if show:
		body.fall_mark.global_position = Vector3(body.fall_point.x, 0.04, body.fall_point.z)


## Отходит от своей точки падения, если стоит в радиусе взрыва.
func step_off_landing(body: CharacterBody3D) -> bool:
	if not body.fall_ready:
		return false
	var offset: Vector3 = body.global_position - body.fall_point
	offset.y = 0.0
	if offset.length() > Config.BLAST_RADIUS or offset.length_squared() < Config.AIM_RAY_EPSILON:
		return false
	body.velocity = offset.normalized() * body.pace()
	body.face(offset.normalized())
	return true


## Создаёт гранату и бросает её в выбранную точку.
func throw_at(body: CharacterBody3D, lead: Vector3) -> void:
	var grenade: Node3D = Node3D.new()
	grenade.set_script(GrenadeScript)
	var scene: Node = body.get_tree().current_scene
	if scene == null:
		return
	scene.add_child(grenade)
	grenade.call("launch", body.global_position, lead)
	grenade.set_meta(&"blast_kind", &"grenade")
	Squad.told_shot(body)
	var sound := body.get_tree().get_first_node_in_group(&"sound")
	if sound != null and sound.has_method(&"enemy_shot"):
		sound.call(&"enemy_shot", &"grenadier", body.global_position)


## Отходит от лежащих гранат в радиусе взрыва. да — этот кадр уже закрыт.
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
	body.velocity = away.normalized() * body.pace()
	body.face(away.normalized())
	Steer.apart(body)
	if body.has_meta(&"trace_id"):
		Steer.slide(body, true)
	else:
		body.move_and_slide()
	body.lock_y()
	return true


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
