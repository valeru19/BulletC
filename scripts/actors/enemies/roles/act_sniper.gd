## Снайпер: пост, лазер, фиксация, выстрел, перезарядка. Тело зовёт tick, своего _process нет.
## Порядок ветвей как у прежнего _sniper. Док: docs/ENEMIES.md › Состояния
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
const Fsm := preload("res://scripts/actors/enemies/core/fsm.gd")

const EDGES := {
	&"post": [&"hunt", &"wait", &"laser"],
	&"hunt": [&"wait", &"laser", &"post"],
	&"wait": [&"reload", &"laser", &"hunt"],
	&"reload": [&"wait", &"hunt"],
	&"laser": [&"lock"],
	&"lock": [&"wait"],
}

var fsm: RefCounted = Fsm.new()


func tick(body: CharacterBody3D, delta: float, player: Node3D) -> void:
	fsm.tick(body, delta)
	if Squad.bound(body) and body._wind <= 0.0:
		_go(body, &"post")
		if _walk_post(body, player):
			return
	var offset: Vector3 = body._flat(player)
	var distance := offset.length()
	if body._wind > 0.0:
		if body._wind > Config.SNIPER_LOCK:
			_go(body, &"laser")
		else:
			_go(body, &"lock")
		_aim(body, delta, player, offset)
		return
	body._face(offset)
	if distance > Config.SNIPER_RANGE or not Steer.sees(body, player.global_position):
		_go(body, &"hunt")
		_hunt(body, player)
		return
	if body._sniper_reload > 0.0:
		_go(body, &"reload")
		body._sniper_reload -= delta
		body._sidestep(player)
		return
	_go(body, &"wait")
	body._wait -= Steer.cool_delta(body, delta)
	if body._wait > 0.0:
		body._sidestep(player)
		return
	if body._sniper_mag <= 0:
		body._sniper_mag = Config.SNIPER_MAG
		body._sniper_reload = Config.SNIPER_RELOAD
		body._sidestep(player)
		return
	body._sniper_mag -= 1
	body._wait = 2.2
	body._aim = body._dir(offset)
	body._lock_hold = false
	body._wind = Config.attack_warn(&"sniper_laser")
	body._show_laser(player.global_position, true, false)
	body.velocity = Vector3.ZERO


func _go(body: CharacterBody3D, next: StringName) -> void:
	fsm.change(body, next)


func _walk_post(body: CharacterBody3D, player: Node3D) -> bool:
	var dest: Vector3 = Squad.goal(body, player.global_position)
	var to_post: Vector3 = dest - body.global_position
	to_post.y = 0.0
	if not Steer.sees(body, player.global_position):
		var open: Vector3 = Steer.move_target(body, player.global_position) - body.global_position
		open.y = 0.0
		if open.length_squared() > 0.01:
			body.velocity = Steer.pace(body.get_tree(), body.speed, body) * open.normalized()
			body._face(open)
		else:
			body.velocity = Vector3.ZERO
		return true
	if to_post.length() > 1.2 or not Squad.may_shoot(body):
		if to_post.length() > 0.2:
			var steered: Vector3 = Steer.move_target(body, dest) - body.global_position
			steered.y = 0.0
			if steered.length_squared() > 0.01:
				body.velocity = Steer.pace(body.get_tree(), body.speed, body) * steered.normalized()
				body._face(steered)
			else:
				body.velocity = Vector3.ZERO
		else:
			body.velocity = Vector3.ZERO
		return true
	return false


func _aim(body: CharacterBody3D, delta: float, player: Node3D, offset: Vector3) -> void:
	body._wind -= delta
	if body._wind > Config.SNIPER_LOCK:
		body._lock_hold = false
		body._lock_at = player.global_position
		body._face(offset)
		body._show_laser(body._lock_at, true, false)
	else:
		if not body._lock_hold:
			body._lock_hold = true
			var muzzle: Vector3 = body.global_position
			muzzle.y = Config.BULLET_HEIGHT
			body._lock_at = Predict.intercept(
				body,
				muzzle,
				Config.SNIPER_BULLET_SPEED,
				Config.SNIPER_LOCK + 0.55,
				player,
				Steer.nid(body),
			)
		var lock_off: Vector3 = body._lock_at - body.global_position
		lock_off.y = 0.0
		if lock_off.length_squared() > 0.01:
			body._face(lock_off)
		body._show_laser(body._lock_at, true, true)
	if body._wind <= 0.0:
		body._show_laser(body._lock_at, false, false)
		body._fire(body._dir(body._lock_at - body.global_position))
		body._lock_hold = false
	body.velocity = Vector3.ZERO


func _hunt(body: CharacterBody3D, player: Node3D) -> void:
	var post: Vector3 = Squad.goal(body, player.global_position)
	var step: Vector3 = Steer.move_target(body, post) - body.global_position
	step.y = 0.0
	if step.length_squared() > 0.01:
		body.velocity = Steer.pace(body.get_tree(), body.speed, body) * step.normalized()
		body._face(step)
	else:
		body._sidestep(player)
