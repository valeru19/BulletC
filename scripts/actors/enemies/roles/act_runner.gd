## Бегун: погоня, замах, удар и отход после удара. Своего _process нет.
## enemy_runner.gd (тело бегуна) зовёт tick каждый кадр. Состояния ведёт fsm.gd (помощник явных состояний). extends RefCounted.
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

## Разрешённые переходы состояний бегуна.
const EDGES := {
	&"chase": [&"wind", &"peel"],
	&"wind": [&"peel", &"chase"],
	&"peel": [&"chase", &"wind"],
}

## Помощник явных состояний этого бегуна.
var fsm: RefCounted = Fsm.new()


## Кадр бегуна: транзит, погоня, замах, удар или отход после удара.
func tick(body: CharacterBody3D, delta: float, player: Node3D) -> void:
	fsm.tick(body, delta)
	var danger: float = body.reload_danger()
	var hunting: bool = danger > 0.0
	var player_offset: Vector3 = player.global_position - body.global_position
	player_offset.y = 0.0
	var distance: float = player_offset.length()
	var far: bool = Steer.is_far(body, player)
	var urgent: bool = body.wind > 0.0 or body.peel > 0.0
	if far or (Steer.rush_mode(body, player) and body.wind <= 0.0):
		_go(body, &"chase")
		var dest := Squad.goal(body, player.global_position)
		var steered := Steer.move_target(body, dest)
		var chase := steered - body.global_position
		chase.y = 0.0
		if chase.length() > Config.AIM_RAY_EPSILON:
			var dir := chase / chase.length()
			var rush_pace: float = body.speed + danger * (body.hunt_speed - body.speed)
			if body.intercept and danger <= 0.0:
				rush_pace = body.hunt_speed
			body.velocity = Vector3(dir.x, 0.0, dir.z) * Steer.pace(
				body.get_tree(),
				rush_pace,
				body,
			)
			body.face(dir)
		Steer.finish_move(body, true, far, distance, false)
		Steer.unstick(body)
		Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		return
	if not Steer.think_now(body, urgent):
		Steer.coast_combat(body, delta)
		Steer.finish_move(
			body,
			body.velocity.length_squared() > 0.0004,
			false,
			distance,
			Squad.may_melee(body),
		)
		Steer.unstick(body)
		Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
		return
	var want: float = body.speed + danger * (body.hunt_speed - body.speed)
	if body.intercept and danger <= 0.0:
		want = body.hunt_speed
	var pace: float = Steer.pace(
		body.get_tree(),
		want,
		body,
	)
	if body.peel > 0.0:
		_go(body, &"peel")
		body.peel = maxf(0.0, body.peel - delta)
	var dest := Squad.goal(body, player.global_position)
	if body.wind > 0.0:
		_go(body, &"wind")
		body.wind -= delta
		var lunge := player_offset
		body.velocity = Vector3.ZERO
		if lunge.length() > Config.AIM_RAY_EPSILON:
			var lunge_dir := lunge / lunge.length()
			body.velocity = Vector3(lunge_dir.x, 0.0, lunge_dir.z) * pace * 1.45
			body.face(lunge_dir)
		if body.wind <= 0.0 and distance <= body.melee_range * 1.35:
			var before: int = int(player.get("hp"))
			player.call("take_damage", body.melee_damage, "бегун")
			if int(player.get("hp")) != before:
				body.emit_hit(&"player", &"runner_melee", player.global_position, body.melee_damage)
			body.melee_wait = body.melee_cooldown
			body.peel = Config.RUNNER_PEEL_TIME
			var side := 1.0 if (Steer.nid(body) % 2) == 0 else -1.0
			Squad.shift_slot(body, side * Config.RUNNER_SHIFT_ANGLE)
	elif (
		not Squad.may_melee(body)
		or (distance > body.melee_range and distance > Config.AIM_RAY_EPSILON)
	):
		_go(body, &"chase")
		var goal := Steer.move_target(body, dest)
		var step := goal - body.global_position
		step.y = 0.0
		if step.length() > Config.AIM_RAY_EPSILON:
			var direction := step / step.length()
			body.velocity = Vector3(direction.x, 0.0, direction.z) * pace
			body.face(direction)
		else:
			body.velocity = Vector3.ZERO
	else:
		_go(body, &"chase")
		body.velocity = Vector3.ZERO
		body.melee_wait -= Steer.cool_delta(body, delta)
		if body.melee_wait <= 0.0:
			body.wind = Config.attack_warn(&"runner_dash")
			body.cue(float(Config.TELEGRAPHS[&"runner_dash"]["hz"]))
	Steer.finish_move(
		body,
		body.velocity.length_squared() > 0.0004 or body.wind > 0.0,
		false,
		distance,
		Squad.may_melee(body),
	)
	Steer.unstick(body)
	Steer.keep_height(body, Config.ENEMY_HEIGHT * 0.5 + Config.PLAYER_FLOOR_CLEARANCE)
	body.paint(hunting or body.wind > 0.0, false)


## Меняет явное состояние бегуна.
func _go(body: CharacterBody3D, next: StringName) -> void:
	fsm.change(body, next)
