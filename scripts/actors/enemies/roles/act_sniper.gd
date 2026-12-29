## Снайпер: пост, лазер, фиксация точки, выстрел, перезарядка. Своего _process нет.
## enemy_special.gd (особые роли) зовёт tick. Состояния ведёт fsm.gd (помощник явных состояний). extends RefCounted.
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
## Подключает fsm.gd (состояния роли).
const Fsm := preload("res://scripts/actors/enemies/core/fsm.gd")

## Разрешённые переходы состояний снайпера.
const EDGES := {
	&"post": [&"hunt", &"wait", &"laser"],
	&"hunt": [&"wait", &"laser", &"post"],
	&"wait": [&"reload", &"laser", &"hunt"],
	&"reload": [&"wait", &"hunt"],
	&"laser": [&"lock"],
	&"lock": [&"wait"],
}

## Помощник явных состояний этого снайпера.
var fsm: RefCounted = Fsm.new()


## Кадр снайпера: коридор, пост, лазер, охота, перезарядка или начало замаха.
func tick(body: CharacterBody3D, delta: float, player: Node3D) -> void:
	fsm.tick(body, delta)
	if Steer.chase_hall(body, player):
		return
	if Squad.bound(body) and body.wind <= 0.0:
		_go(body, &"post")
		if _walk_post(body, player):
			return
	var offset: Vector3 = body.flat(player)
	var distance := offset.length()
	if body.wind > 0.0:
		if body.wind > Config.SNIPER_LOCK:
			_go(body, &"laser")
		else:
			_go(body, &"lock")
		_aim(body, delta, player, offset)
		return
	body.face(offset)
	if distance > Config.SNIPER_RANGE or not Steer.sees(body, player.global_position):
		_go(body, &"hunt")
		_hunt(body, player)
		return
	if body.sniper_reload > 0.0:
		_go(body, &"reload")
		body.sniper_reload -= delta
		body.sidestep(player)
		return
	_go(body, &"wait")
	body.wait -= Steer.cool_delta(body, delta)
	if body.wait > 0.0:
		body.sidestep(player)
		return
	if body.sniper_mag <= 0:
		body.sniper_mag = Config.SNIPER_MAG
		body.sniper_reload = Config.SNIPER_RELOAD
		body.sidestep(player)
		return
	body.sniper_mag -= 1
	body.wait = 2.2
	body.aim = body.dir(offset)
	body.lock_hold = false
	body.wind = Config.attack_warn(&"sniper_laser")
	body.show_laser(player.global_position, true, false)
	body.velocity = Vector3.ZERO


## Меняет явное состояние снайпера. Пока горит замах, уходит только в лазер или фиксацию.
func _go(body: CharacterBody3D, next: StringName) -> void:
	if next == fsm.id:
		return
	if body.wind > 0.0 and next != &"laser" and next != &"lock":
		return
	fsm.change(body, next)


## Шаг к посту, пока нет взгляда, нет жетона или тело ещё не на точке. да — кадр закрыт.
func _walk_post(body: CharacterBody3D, player: Node3D) -> bool:
	var dest: Vector3 = Squad.goal(body, player.global_position)
	var to_post: Vector3 = dest - body.global_position
	to_post.y = 0.0
	if not Steer.sees(body, player.global_position):
		var open: Vector3 = Steer.move_target(body, dest) - body.global_position
		open.y = 0.0
		if open.length_squared() > 0.01:
			body.velocity = Steer.pace(body.get_tree(), body.speed, body) * open.normalized()
			body.face(open)
		else:
			body.velocity = Vector3.ZERO
		return true
	if to_post.length() > 1.2 or not Squad.may_shoot(body):
		if to_post.length() > 0.2:
			var steered: Vector3 = Steer.move_target(body, dest) - body.global_position
			steered.y = 0.0
			if steered.length_squared() > 0.01:
				body.velocity = Steer.pace(body.get_tree(), body.speed, body) * steered.normalized()
				body.face(steered)
			else:
				body.velocity = Vector3.ZERO
		else:
			body.velocity = Vector3.ZERO
		return true
	return false


## Лазер следит за игроком, затем фиксирует предсказанную точку и стреляет.
func _aim(body: CharacterBody3D, delta: float, player: Node3D, offset: Vector3) -> void:
	body.wind -= delta
	if body.wind > Config.SNIPER_LOCK:
		body.lock_hold = false
		body.lock_at = player.global_position
		body.face(offset)
		body.show_laser(body.lock_at, true, false)
	else:
		if not body.lock_hold:
			body.lock_hold = true
			var muzzle: Vector3 = body.global_position
			muzzle.y = Config.BULLET_HEIGHT
			body.lock_at = Predict.intercept(
				body,
				muzzle,
				Config.SNIPER_BULLET_SPEED,
				Config.SNIPER_LOCK + 0.55,
				player,
				Steer.nid(body),
			)
		var lock_off: Vector3 = body.lock_at - body.global_position
		lock_off.y = 0.0
		if lock_off.length_squared() > 0.01:
			body.face(lock_off)
		body.show_laser(body.lock_at, true, true)
	if body.wind <= 0.0:
		body.show_laser(body.lock_at, false, false)
		body.fire(body.dir(body.lock_at - body.global_position))
		body.lock_hold = false
	body.velocity = Vector3.ZERO


## Идёт к посту, если игрок далеко или взгляда нет.
func _hunt(body: CharacterBody3D, player: Node3D) -> void:
	var post: Vector3 = Squad.goal(body, player.global_position)
	var step: Vector3 = Steer.move_target(body, post) - body.global_position
	step.y = 0.0
	if step.length_squared() > 0.01:
		body.velocity = Steer.pace(body.get_tree(), body.speed, body) * step.normalized()
		body.face(step)
	else:
		body.sidestep(player)
