## Щит: очередь с поста, щит опущен на замахе, очереди, паузе после очереди и перезарядке.
## enemy_profile.gd (общий каркас ролей) зовёт run из своего кадра. Числа очереди и щита — config.gd. extends RefCounted.
## Док: docs/ENEMIES.md

extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает squad.gd (слоты окружения).
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")


## Кадр щита: удар в упор, перезарядка, очередь, замах или шаг к посту.
func run(
	body: CharacterBody3D,
	delta: float,
	player: Node3D,
	direction: Vector3,
	distance: float,
) -> void:
	body.note_seen(player, direction)
	if distance <= body.melee_range and Squad.may_melee(body) and body.gun_left <= 0:
		body.shield_raised = false
		body.act_melee(delta, player, direction, distance)
		return
	if body.gun_reload > 0.0:
		body.shield_raised = false
		body.gun_reload -= Steer.cool_delta(body, delta)
		body.velocity = Vector3.ZERO
		if body.gun_reload <= 0.0:
			body.shield_raised = true
		return
	if body.hang > 0.0:
		body.shield_raised = false
		body.hang -= delta
		body.velocity = Vector3.ZERO
		body.face(direction)
		if body.hang <= 0.0:
			body.gun_reload = Config.SHIELD_RELOAD
		return
	if body.gun_left > 0:
		body.shield_raised = false
		body.gun_gap -= delta
		body.velocity = direction * Config.SHIELD_SPEED
		body.face(direction)
		if body.gun_gap <= 0.0:
			body.gun_shot(Config.SHIELD_DAMAGE, 0.06)
			body.gun_left -= 1
			body.gun_gap = Config.SHIELD_GAP
			if body.gun_left <= 0:
				body.hang = Config.SHIELD_HANG
		return
	if body.telegraph > 0.0:
		body.shield_raised = false
		body.telegraph -= delta
		body.velocity = Vector3.ZERO
		body.face(direction)
		if body.telegraph <= 0.0:
			body.gun_left = Config.SHIELD_BURST
			body.gun_gap = 0.0
		return
	body.shield_raised = true
	body.walk_post(player)
	if distance > 2.4 and Squad.may_shoot(body) and Steer.sees(body, player.global_position):
		body.gun_wait_ready(delta, &"shield_burst")


## Удар в упор: шаг к цели, замах, затем урон, если игрок ещё в радиусе.
func melee(
	body: CharacterBody3D,
	delta: float,
	player: Node,
	direction: Vector3,
	distance: float,
) -> void:
	var dest: Vector3 = Squad.goal(body, player.global_position)
	var reach: float = body.melee_range
	if body.telegraph > 0.0:
		body.telegraph -= delta
		body.velocity = Vector3.ZERO
		body.face(direction)
		if body.telegraph <= 0.0 and distance <= reach:
			player.call("take_damage", body.melee_damage, String(body.kind))
			body.melee_wait = body.melee_cooldown
		return
	if distance > reach or not Squad.may_melee(body):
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
	body.face(direction)
	body.melee_wait -= Steer.cool_delta(body, delta)
	if body.melee_wait <= 0.0:
		body.telegraph = Config.attack_warn(body.attack_key())
		body.cue(float(Config.TELEGRAPHS[body.attack_key()]["hz"]))
