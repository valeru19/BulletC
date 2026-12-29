## Стрелок: перезарядка, пост, линия, очередь. Транзит — к посту. Своего _process нет.
## enemy_shooter.gd (тело стрелка) зовёт tick каждый кадр. Состояния ведёт fsm.gd (помощник явных состояний). extends RefCounted.
## Док: docs/ENEMIES.md

extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает squad.gd (слоты окружения).
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
## Подключает fsm.gd (состояния роли).
const Fsm := preload("res://scripts/actors/enemies/core/fsm.gd")

## Разрешённые переходы состояний стрелка.
const EDGES := {
	&"reload": [&"post", &"hunt", &"aim"],
	&"post": [&"line", &"reload"],
	&"line": [&"post", &"reload"],
	&"retreat": [&"hunt", &"aim"],
	&"hunt": [&"aim", &"reload"],
	&"aim": [&"reload", &"hunt"],
}

## Помощник явных состояний этого стрелка.
var fsm: RefCounted = Fsm.new()


## Кадр стрелка: коридор, перезарядка, оглушение, пост или прицел без тактики.
func tick(body: CharacterBody3D, delta: float, player: Node3D) -> void:
	fsm.tick(body, delta)
	if Steer.chase_hall(body, player):
		_go(body, &"hunt")
		body.line = 0.0
		if body.aim_line != null:
			body.aim_line.visible = false
		return
	if body.own_reload > 0.0:
		_go(body, &"reload")
		body.own_reload -= delta
		body.velocity = Vector3.ZERO
		Steer.finish_move(body, false, false, 99.0, false)
		Steer.unstick(body)
		Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		if body.own_reload <= 0.0:
			body.mag = Config.SHOOTER_MAG
			if body.reload_danger() > 0.0:
				body.fire_wait = 0.0
		return
	if body.stagger > 0.0:
		body.stagger -= delta
		body.velocity = body.knock
		body.knock = body.knock.move_toward(Vector3.ZERO, Config.RAW_KNOCK_DECAY * delta)
		Steer.finish_move(body, true, false, 0.0, false)
		Steer.unstick(body)
		Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		body.paint(false, true)
		return
	var danger: float = body.reload_danger()
	var hunting: bool = danger > 0.0
	var shot_gap: float = body.fire_interval + danger * (body.hunt_interval - body.fire_interval)
	var dist_sq := body.global_position.distance_squared_to(player.global_position)
	var far := dist_sq > Config.LOD_FAR * Config.LOD_FAR
	if far:
		_go(body, &"hunt")
		var dest := Squad.goal(body, player.global_position)
		var steered := Steer.move_target(body, dest)
		var pull: Vector3 = steered - body.global_position
		pull.y = 0.0
		if pull.length() > Config.AIM_RAY_EPSILON:
			body.velocity = pull.normalized() * Steer.pace(body.get_tree(), body.speed, body)
			body.face(pull.normalized())
		Steer.finish_move(body, true, far, sqrt(dist_sq), false)
		Steer.unstick(body)
		Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		return
	if (
		Steer.rush_mode(body, player)
		and not Steer.fight_space(body, player)
		and body.line <= 0.0
		and Squad.bound(body)
	):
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
		return
	if not Steer.think_now(body, body.fire_wait <= 0.05):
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
		body.paint(hunting, false)
		return
	var offset: Vector3 = player.global_position - body.global_position
	offset.y = 0.0
	var distance: float = offset.length()
	var direction: Vector3 = Vector3.FORWARD
	if distance > Config.AIM_RAY_EPSILON:
		direction = offset / distance
	var seen := Steer.sees(body, player.global_position)
	if distance > body.fire_range or body.retreat > 0.0 or not seen:
		if body.retreat > 0.0:
			_go(body, &"retreat")
			body.retreat -= delta
			body.fire_wait = maxf(0.0, body.fire_wait - delta)
			body.velocity = Vector3(-direction.x, 0.0, -direction.z) * Steer.pace(
				body.get_tree(),
				body.speed,
				body,
			)
			body.face(direction)
		else:
			_go(body, &"hunt")
			var dest := Squad.goal(body, player.global_position)
			var goal := Steer.move_target(body, dest)
			var step := goal - body.global_position
			step.y = 0.0
			if step.length() > Config.AIM_RAY_EPSILON:
				var step_dir := step / step.length()
				body.velocity = Vector3(step_dir.x, 0.0, step_dir.z) * Steer.pace(
					body.get_tree(),
					body.speed,
					body,
				)
				body.face(step_dir)
			else:
				body.velocity = Vector3.ZERO
			if not seen:
				var chip: float = shot_gap
				body.fire_wait -= Steer.cool_delta(body, delta)
				if body.fire_wait <= 0.0:
					body.fire_wait = chip
					var cover: Node3D = body.cover_hiding_player(player)
					if cover != null:
						var at_cover: Vector3 = cover.global_position - body.global_position
						at_cover.y = 0.0
						if at_cover.length() > Config.AIM_RAY_EPSILON:
							body.shoot(at_cover.normalized())
	else:
		_go(body, &"aim")
		body.velocity = Vector3.ZERO
		body.aim_wait -= delta
		if body.aim_wait <= 0.0:
			body.aim_wait = body.retarget_interval
			body.aim_point = body.pick_aim_point(player)
		var aim_offset: Vector3 = body.aim_point - body.global_position
		aim_offset.y = 0.0
		var aim_direction: Vector3 = direction
		if aim_offset.length_squared() > Config.AIM_RAY_EPSILON:
			aim_direction = aim_offset.normalized()
		body.face(aim_direction)
		var interval: float = shot_gap
		body.fire_wait -= Steer.cool_delta(body, delta)
		if body.fire_wait <= 0.0:
			body.fire_wait = interval
			body.shoot(aim_direction)
	Steer.finish_move(
		body,
		body.velocity.length_squared() > 0.0004,
		false,
		distance,
		Squad.may_shoot(body),
	)
	Steer.unstick(body)
	Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
	body.paint(hunting, false)


## Бой на посту: шаг к точке тактики, линия перед очередью, два выстрела.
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
	if body.retreat > 0.0:
		_go(body, &"retreat")
		body.retreat -= delta
		body.fire_wait = maxf(0.0, body.fire_wait - delta)
		body.velocity = Vector3(-direction.x, 0.0, -direction.z) * pace
		body.face(direction)
		return
	var at_post := to_post.length() <= 1.15
	body.set_meta(&"post_rest", at_post and body.line > 0.0)
	if body.line <= 0.0 and (not at_post or not Squad.may_shoot(body)):
		_go(body, &"post")
		var steered := Steer.move_target(body, dest)
		var step := steered - body.global_position
		step.y = 0.0
		if step.length() > Config.AIM_RAY_EPSILON:
			var step_dir := step / step.length()
			body.velocity = Vector3(step_dir.x, 0.0, step_dir.z) * pace
			body.face(step_dir)
		else:
			body.velocity = Vector3.ZERO
		return
	body.velocity = Vector3.ZERO
	if body.line > 0.0:
		_go(body, &"line")
		var locked: Vector3 = body.aim_dir(direction)
		body.face(locked)
		body.line -= delta
		if body.aim_line != null:
			body.aim_line.visible = true
		if body.line <= 0.0:
			if body.aim_line != null:
				body.aim_line.visible = false
			body.shoot(locked)
			body.shoot(locked)
			body.fire_wait = shot_gap
		return
	_go(body, &"post")
	body.fire_wait -= Steer.cool_delta(body, delta)
	if body.fire_wait <= 0.0:
		body.lock_aim(player)
		body.line = Config.attack_warn(&"shooter_burst")
		body.cue(float(Config.TELEGRAPHS[&"shooter_burst"]["hz"]))
		body.face(body.aim_dir(direction))


## Меняет явное состояние стрелка. Пока горит линия, уходит только в линию или перезарядку.
func _go(body: CharacterBody3D, next: StringName) -> void:
	if next == fsm.id:
		return
	if body.line > 0.0 and next != &"line" and next != &"reload":
		return
	fsm.change(body, next)
