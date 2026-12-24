## Служебные собаки: поиск, укус, отскок. Тело зовёт tick, своего _process нет.
## Док: docs/ENEMIES.md › Состояния
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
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
	var seen: bool = Steer.sees(body, player.global_position)
	if seen and distance <= Config.SWARM_NOTICE:
		body.face(offset)
		if distance <= body.melee_range and Squad.may_melee(body):
			_go(body, &"bite")
			body.velocity = Vector3.ZERO
			body.wait -= Steer.cool_delta(body, delta)
			if body.wait <= 0.0:
				body.wait = body.melee_cooldown
				try_bite(body, player, offset)
			return
		_go(body, &"chase")
		var dest: Vector3 = Squad.goal(
			body,
			Predict.point(body, player, Config.LEAD_SWARM, Steer.nid(body)),
		)
		walk_arc(body, dest)
		return
	_go(body, &"search")
	body.search_left -= delta
	if body.search_left <= 0.0:
		body.search_left = RngTap.rr(0.45, 1.05)
		var bearing := atan2(offset.x, offset.z)
		var fan := 1.15 if distance > Config.SWARM_NOTICE else 0.55
		var self_bias := float(Steer.nid(body) % 5) - 2.0
		body.search_yaw = bearing + RngTap.rr(-fan, fan) + self_bias * 0.22
	var heading := Vector3(sin(body.search_yaw), 0.0, cos(body.search_yaw))
	body.face(heading)
	walk_arc(body, body.global_position + heading * 3.5)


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
	if dist < 0.55:
		body.walk(dest)
		return
	var sign := 1.0 if (Steer.nid(body) % 2) == 0 else -1.0
	if (Steer.nid(body) % 5) >= 3:
		sign = -sign
	var side := Vector3(-to.z, 0.0, to.x).normalized() * sign * minf(2.2, dist * 0.42)
	body.walk(body.global_position + to * 0.55 + side)


func _go(body: CharacterBody3D, next: StringName) -> void:
	fsm.change(body, next)
