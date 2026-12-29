## Служебные собаки: погоня, укус, отскок. Своего _process нет.
## enemy_special.gd (особые роли) зовёт tick. Состояния ведёт fsm.gd (помощник явных состояний). extends RefCounted.
## Док: docs/ENEMIES.md

extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает squad.gd (слоты окружения).
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
## Подключает rng_tap.gd (поток случайных чисел).
const RngTap := preload("res://scripts/runtime/rng_tap.gd")
## Подключает fsm.gd (состояния роли).
const Fsm := preload("res://scripts/actors/enemies/core/fsm.gd")

## Разрешённые переходы состояний роя.
const EDGES := {
	&"search": [&"chase", &"bounce"],
	&"chase": [&"bite", &"search", &"bounce"],
	&"bite": [&"bounce"],
	&"bounce": [&"chase", &"search"],
}

## Помощник явных состояний этого роя.
var fsm: RefCounted = Fsm.new()


## Кадр роя: отскок, укус в упоре или погоня к слоту и дуге.
func tick(body: CharacterBody3D, delta: float, player: Node3D) -> void:
	fsm.tick(body, delta)
	var offset: Vector3 = body.flat(player)
	var distance := offset.length()
	if body.bounce > 0.0:
		_go(body, &"bounce")
		body.bounce -= delta
		body.velocity = body.bounce_dir * Steer.pace(body.get_tree(), body.speed, body)
		if body.bounce <= 0.0:
			var side := 1.0 if (Steer.nid(body) % 2) == 0 else -1.0
			Squad.shift_slot(body, side * 0.9)
		return
	if distance <= body.melee_range:
		body.face(offset)
		_go(body, &"bite")
		body.velocity = Vector3.ZERO
		body.wait -= Steer.cool_delta(body, delta)
		if body.wait <= 0.0:
			body.wait = body.melee_cooldown
			try_bite(body, player, offset)
		return
	_go(body, &"chase")
	var dest: Vector3 = Squad.goal(body, player.global_position)
	if Steer.rush_mode(body, player):
		body.face(offset)
		var steered := Steer.move_target(body, dest)
		body.walk(steered)
		return
	body.face(offset)
	if Squad.may_melee(body) or distance <= body.melee_range * 2.2:
		body.walk(player.global_position)
		return
	if distance <= Config.SWARM_SLOT_MAX + 0.4:
		body.walk(dest)
		return
	walk_arc(body, dest)


## Укус и отскок. Тело зовёт обёртку _try_bite, проверки — её же.
func try_bite(body: CharacterBody3D, player: Node3D, offset: Vector3) -> void:
	var already: bool = bool(body.bit_once)
	body.bit_once = true
	## Первый укус всегда. Дальше без randf: иначе каждый повтор крутит счётчик fsm_trace.
	var hit := not already
	if already:
		hit = ((Steer.nid(body) / 3) % 10) < int(round(Config.SWARM_BITE_CHANCE * 10.0))
	if hit:
		player.call(&"take_damage", body.melee_damage, "рой")
	var away := -offset
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.FORWARD
	body.bounce_dir = away.normalized()
	## Каждый отскок бросает длину: эталон fsm_trace считает rr на укус, не один раз на тело.
	body.bounce = RngTap.rr(Config.SWARM_BOUNCE_MIN, Config.SWARM_BOUNCE_MAX) / maxf(
		body.speed, 0.4
	)


## Дуга к цели, чтобы собаки не шли одной ниткой.
func walk_arc(body: CharacterBody3D, dest: Vector3) -> void:
	var to := dest - body.global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 2.0:
		body.walk(dest)
		return
	var sign := 1.0 if (Steer.nid(body) % 2) == 0 else -1.0
	if (Steer.nid(body) % 5) >= 3:
		sign = -sign
	var side := Vector3(-to.z, 0.0, to.x).normalized() * sign * minf(2.2, dist * 0.42)
	body.walk(body.global_position + to * 0.55 + side)


## Меняет явное состояние роя.
func _go(body: CharacterBody3D, next: StringName) -> void:
	fsm.change(body, next)
