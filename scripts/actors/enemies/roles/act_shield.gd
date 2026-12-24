## Щит: очередь 3×6, щит опущен на замахе/очереди/1 с/перезарядке 2,5 с, разброс 0,06.
## Вызывает владелец из своего тика. Ссылка на тело — body.
## Док: docs/DESIGN_BIBLE.md › 6. Враги
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")


func run(body: CharacterBody3D, delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	body._note_seen(player, direction)
	if distance <= body.melee_range and Squad.may_melee(body) and body._gun_left <= 0:
		body.shield_raised = false
		body._act_melee(delta, player, direction, distance)
		return
	if body._gun_reload > 0.0:
		body.shield_raised = false
		body._gun_reload -= Steer.cool_delta(body, delta)
		body.velocity = Vector3.ZERO
		if body._gun_reload <= 0.0:
			body.shield_raised = true
		return
	if body._hang > 0.0:
		body.shield_raised = false
		body._hang -= delta
		body.velocity = Vector3.ZERO
		body._face(direction)
		if body._hang <= 0.0:
			body._gun_reload = Config.SHIELD_RELOAD
		return
	if body._gun_left > 0:
		body.shield_raised = false
		body._gun_gap -= delta
		body.velocity = direction * Config.SHIELD_SPEED
		body._face(direction)
		if body._gun_gap <= 0.0:
			body._gun_shot(Config.SHIELD_DAMAGE, 0.06)
			body._gun_left -= 1
			body._gun_gap = Config.SHIELD_GAP
			if body._gun_left <= 0:
				body._hang = Config.SHIELD_HANG
		return
	if body._telegraph > 0.0:
		body.shield_raised = false
		body._telegraph -= delta
		body.velocity = Vector3.ZERO
		body._face(direction)
		if body._telegraph <= 0.0:
			body._gun_left = Config.SHIELD_BURST
			body._gun_gap = 0.0
		return
	body.shield_raised = true
	body._walk_post(player)
	if distance > 2.4 and Squad.may_shoot(body) and Steer.sees(body, player.global_position):
		body._gun_wait_ready(delta, &"shield_burst")


func melee(body: CharacterBody3D, delta: float, player: Node, direction: Vector3, distance: float) -> void:
	var dest: Vector3 = Squad.goal(body, player.global_position)
	var reach: float = body.melee_range
	if body._telegraph > 0.0:
		body._telegraph -= delta
		body.velocity = Vector3.ZERO
		body._face(direction)
		if body._telegraph <= 0.0 and distance <= reach:
			player.call("take_damage", body.melee_damage, String(body.kind))
			body._melee_wait = body.melee_cooldown
		return
	if distance > reach or not Squad.may_melee(body):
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
	body.velocity = Vector3.ZERO
	body._face(direction)
	body._melee_wait -= Steer.cool_delta(body, delta)
	if body._melee_wait <= 0.0:
		body._telegraph = Config.attack_warn(body._attack_key())
		body._cue(float(Config.TELEGRAPHS[body._attack_key()]["hz"]))
