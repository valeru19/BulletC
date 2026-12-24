## Стрелок: перезарядка, пост, линия, очередь. Тело зовёт tick, своего _process нет.
## Ветви те же, что были в _physics_process. Док: docs/ENEMIES.md › Состояния
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
const Fsm := preload("res://scripts/actors/enemies/core/fsm.gd")

const EDGES := {
	&"reload": [&"post", &"hunt", &"aim"],
	&"post": [&"line", &"reload"],
	&"line": [&"post", &"reload"],
	&"retreat": [&"hunt", &"aim"],
	&"hunt": [&"aim", &"reload"],
	&"aim": [&"reload", &"hunt"],
}

var fsm: RefCounted = Fsm.new()


func tick(body: CharacterBody3D, delta: float, player: Node3D) -> void:
	fsm.tick(body, delta)
	if body._own_reload > 0.0:
		_go(body, &"reload")
		body._own_reload -= delta
		body.velocity = Vector3.ZERO
		Steer.finish_move(body, false, false, 99.0, false)
		Steer.unstick(body)
		Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		if body._own_reload <= 0.0:
			body._mag = Config.SHOOTER_MAG
			if body._reload_danger() > 0.0:
				body._fire_wait = 0.0
		return
	if body._stagger > 0.0:
		body._stagger -= delta
		body.velocity = body._knock
		body._knock = body._knock.move_toward(Vector3.ZERO, Config.RAW_KNOCK_DECAY * delta)
		Steer.finish_move(body, true, false, 0.0, false)
		Steer.unstick(body)
		Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		body._paint(false, true)
		return
	var danger: float = body._reload_danger()
	var hunting: bool = danger > 0.0
	var shot_gap: float = body.fire_interval + danger * (body.hunt_interval - body.fire_interval)
	var dist_sq := body.global_position.distance_squared_to(player.global_position)
	var far := dist_sq > Config.LOD_FAR * Config.LOD_FAR
	if far:
		var pull: Vector3 = player.global_position - body.global_position
		pull.y = 0.0
		if pull.length() > Config.AIM_RAY_EPSILON:
			body.velocity = pull.normalized() * Steer.pace(body.get_tree(), body.speed, body)
		Steer.finish_move(body, true, true, sqrt(dist_sq), false)
		Steer.unstick(body)
		Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		return
	if not Steer.think_now(body, body._fire_wait <= 0.05):
		Steer.coast_combat(body, delta)
		Steer.finish_move(
			body,
			body.velocity.length_squared() > 0.0004,
			false,
			sqrt(dist_sq),
			Squad.may_shoot(body),
		)
		Steer.unstick(body)
		Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		return
	if Squad.bound(body):
		posted(body, delta, player, shot_gap)
		Steer.finish_move(
			body,
			body.velocity.length_squared() > 0.0004,
			false,
			sqrt(dist_sq),
			Squad.may_shoot(body),
		)
		Steer.unstick(body)
		Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		body._paint(hunting, false)
		return
	var offset: Vector3 = player.global_position - body.global_position
	offset.y = 0.0
	var distance: float = offset.length()
	var direction: Vector3 = Vector3.FORWARD
	if distance > Config.AIM_RAY_EPSILON:
		direction = offset / distance
	var seen := Steer.sees(body, player.global_position)
	if distance > body.fire_range or body._retreat > 0.0 or not seen:
		if body._retreat > 0.0:
			_go(body, &"retreat")
			body._retreat -= delta
			body._fire_wait = maxf(0.0, body._fire_wait - delta)
			body.velocity = Vector3(-direction.x, 0.0, -direction.z) * Steer.pace(body.get_tree(), body.speed, body)
			body._face(direction)
		else:
			_go(body, &"hunt")
			var dest := Squad.goal(body, player.global_position)
			var goal := Steer.move_target(body, dest)
			var step := goal - body.global_position
			step.y = 0.0
			if step.length() > Config.AIM_RAY_EPSILON:
				var step_dir := step / step.length()
				body.velocity = Vector3(step_dir.x, 0.0, step_dir.z) * Steer.pace(body.get_tree(), body.speed, body)
				body._face(step_dir)
			else:
				body.velocity = Vector3.ZERO
			if not seen:
				var chip: float = shot_gap
				body._fire_wait -= Steer.cool_delta(body, delta)
				if body._fire_wait <= 0.0:
					body._fire_wait = chip
					var cover: Node3D = body._cover_hiding_player(player)
					if cover != null:
						var at_cover: Vector3 = cover.global_position - body.global_position
						at_cover.y = 0.0
						if at_cover.length() > Config.AIM_RAY_EPSILON:
							body._shoot(at_cover.normalized())
	else:
		_go(body, &"aim")
		body.velocity = Vector3.ZERO
		body._aim_wait -= delta
		if body._aim_wait <= 0.0:
			body._aim_wait = body.retarget_interval
			body._aim_point = body._pick_aim_point(player)
		var aim_offset: Vector3 = body._aim_point - body.global_position
		aim_offset.y = 0.0
		var aim_direction: Vector3 = direction
		if aim_offset.length_squared() > Config.AIM_RAY_EPSILON:
			aim_direction = aim_offset.normalized()
		body._face(aim_direction)
		var interval: float = shot_gap
		body._fire_wait -= Steer.cool_delta(body, delta)
		if body._fire_wait <= 0.0:
			body._fire_wait = interval
			body._shoot(aim_direction)
	Steer.finish_move(
		body,
		body.velocity.length_squared() > 0.0004,
		false,
		distance,
		Squad.may_shoot(body),
	)
	Steer.unstick(body)
	Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
	body._paint(hunting, false)


func posted(body: CharacterBody3D, delta: float, player: Node3D, shot_gap: float) -> void:
	var dest := Squad.goal(body, player.global_position)
	var to_post := dest - body.global_position
	to_post.y = 0.0
	var offset := player.global_position - body.global_position
	offset.y = 0.0
	var direction := Vector3.FORWARD
	if offset.length() > Config.AIM_RAY_EPSILON:
		direction = offset / offset.length()
	var pace := Steer.pace(body.get_tree(), body.speed, body)
	if body._retreat > 0.0:
		_go(body, &"retreat")
		body._retreat -= delta
		body._fire_wait = maxf(0.0, body._fire_wait - delta)
		body.velocity = Vector3(-direction.x, 0.0, -direction.z) * pace
		body._face(direction)
		return
	var at_post := to_post.length() <= 1.15
	if body._line <= 0.0 and (not at_post or not Squad.may_shoot(body)):
		_go(body, &"post")
		var steered := Steer.move_target(body, dest)
		var step := steered - body.global_position
		step.y = 0.0
		if step.length() > Config.AIM_RAY_EPSILON:
			var step_dir := step / step.length()
			body.velocity = Vector3(step_dir.x, 0.0, step_dir.z) * pace
			body._face(step_dir)
		else:
			body.velocity = Vector3.ZERO
		return
	body.velocity = Vector3.ZERO
	if body._line > 0.0:
		_go(body, &"line")
		var locked: Vector3 = body._aim_dir(direction)
		body._face(locked)
		body._line -= delta
		if body._aim_line != null:
			body._aim_line.visible = true
		if body._line <= 0.0:
			if body._aim_line != null:
				body._aim_line.visible = false
			body._shoot(locked)
			body._shoot(locked)
			body._fire_wait = shot_gap
		return
	_go(body, &"post")
	body._fire_wait -= Steer.cool_delta(body, delta)
	if body._fire_wait <= 0.0:
		body._lock_aim(player)
		body._line = Config.attack_warn(&"shooter_burst")
		body._cue(float(Config.TELEGRAPHS[&"shooter_burst"]["hz"]))
		body._face(body._aim_dir(direction))


func _go(body: CharacterBody3D, next: StringName) -> void:
	fsm.change(body, next)
