## Служебные собаки: поиск, укус, отскок. Тело зовёт tick, своего _process нет.
## Док: docs/ENEMIES.md › Состояния
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
const RngTap := preload("res://scripts/runtime/rng_tap.gd")
const Fsm := preload("res://scripts/actors/enemies/core/fsm.gd")

const EDGES := {
	&"search": [&"chase", &"bounce"],
	&"chase": [&"bite", &"search", &"bounce"],
	&"bite": [&"bounce"],
	&"bounce": [&"chase", &"search"],
}

var fsm: RefCounted = Fsm.new()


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
	var reach: float = float(body.melee_range)
	if Squad.may_melee(body):
		reach = maxf(reach, Config.SWARM_SLOT_MAX + 0.4)
	if distance <= reach:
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
	if (not already) or RngTap.rf() < Config.SWARM_BITE_CHANCE:
		player.call(&"take_damage", body.melee_damage, "рой")
	var away := -offset
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.FORWARD
	body.bounce_dir = away.normalized()
	var span := RngTap.rr(Config.SWARM_BOUNCE_MIN, Config.SWARM_BOUNCE_MAX)
	body.bounce = span / maxf(body.speed, 0.4)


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


func _go(body: CharacterBody3D, next: StringName) -> void:
	fsm.change(body, next)
