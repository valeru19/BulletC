## Таран: явные состояния chase → wind → dash → rest. Тело зовёт tick, своего _process нет.
## Таймеры те же, что у прежнего _charger. Док: docs/ENEMIES.md › Состояния
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")
const Predict := preload("res://scripts/actors/enemies/core/predict.gd")
const RngTap := preload("res://scripts/runtime/rng_tap.gd")
const Fsm := preload("res://scripts/actors/enemies/core/fsm.gd")

## Таблица: chase→wind (коридор и слот), wind→dash (таймер),
## dash→rest (таймер+RngTap), rest→chase (таймер).
const EDGES := {
	&"chase": [&"wind"],
	&"wind": [&"dash"],
	&"dash": [&"rest"],
	&"rest": [&"chase"],
}

var fsm: RefCounted = Fsm.new()


func tick(body: CharacterBody3D, delta: float, player: Node3D) -> void:
	fsm.tick(body, delta)
	if body.dash <= 0.0 and body.wind <= 0.0 and Steer.try_corridor(body, player, delta):
		return
	var offset: Vector3 = body.flat(player)
	if body.dash > 0.0:
		_go(body, &"dash")
		_dash(body, delta, player)
		return
	if body.wind > 0.0:
		_go(body, &"wind")
		_wind(body, delta)
		return
	if body.rest > 0.0:
		_go(body, &"rest")
		_rest(body, delta, player)
		return
	_go(body, &"chase")
	_chase(body, player, offset)


func _go(body: CharacterBody3D, next: StringName) -> void:
	fsm.change(body, next)


func _dash(body: CharacterBody3D, delta: float, player: Node3D) -> void:
	body.dash -= delta
	body.velocity = body.aim * Config.CHARGER_DASH
	if not body.hurt_player and body.global_position.distance_to(player.global_position) < 1.15:
		body.hurt_player = true
		player.call(&"take_damage", maxi(body.melee_damage, Config.CHARGER_HIT), "рывок")
	if body.dash <= 0.0:
		body.rest = RngTap.rr(Config.CHARGER_REST_MIN, Config.CHARGER_REST_MAX)
		body.show_dash_line(Vector3.ZERO, false)


func _wind(body: CharacterBody3D, delta: float) -> void:
	body.wind -= delta
	body.paint(true)
	body.velocity = Vector3.ZERO
	body.show_dash_line(body.global_position + body.aim * 8.0, true)
	if body.wind <= 0.0:
		body.dash = Config.CHARGER_DASH_TIME
		body.hurt_player = false
		body.paint(false)
		body.show_dash_line(Vector3.ZERO, false)


func _rest(body: CharacterBody3D, delta: float, player: Node3D) -> void:
	body.rest -= delta
	body.show_dash_line(Vector3.ZERO, false)
	var rest_dest: Vector3 = Squad.goal(body, player.global_position)
	var rest_step: Vector3 = Steer.move_target(body, rest_dest) - body.global_position
	rest_step.y = 0.0
	body.velocity = Vector3.ZERO if rest_step.length_squared() < 0.01 else Steer.pace(
		body.get_tree(),
		body.speed,
		body,
	) * 0.55 * rest_step.normalized()


func _chase(body: CharacterBody3D, player: Node3D, offset: Vector3) -> void:
	var predicted: Vector3 = Predict.point(body, player, Config.LEAD_CHARGER, Steer.nid(body))
	var to_pred: Vector3 = predicted - body.global_position
	to_pred.y = 0.0
	body.face(to_pred)
	if not Steer.rush_mode(body, player) and Squad.may_melee(body) and _lane(body, player, offset):
		body.aim = body.dir(to_pred)
		body.wind = Config.attack_warn(&"charger_dash")
		body.velocity = Vector3.ZERO
		body.show_dash_line(predicted, true)
		return
	var dest: Vector3 = Squad.goal(body, predicted)
	if not Steer.rush_mode(body, player) and not _lane(body, player, offset):
		dest = _flank(body, player)
	var step: Vector3 = Steer.move_target(body, dest) - body.global_position
	step.y = 0.0
	if step.length_squared() < 0.01:
		body.velocity = Vector3.ZERO
	else:
		body.velocity = Steer.pace(body.get_tree(), body.speed, body) * step.normalized()


func _lane(body: CharacterBody3D, player: Node3D, offset: Vector3) -> bool:
	if offset.length() < Config.CHARGER_MIN_RANGE or offset.length() > Config.CHARGER_MAX_RANGE:
		return false
	var head: Vector3 = Predict.heading()
	var from_player: Vector3 = body.global_position - player.global_position
	from_player.y = 0.0
	if from_player.length_squared() < 0.01 or head.length_squared() < 0.01:
		return false
	var ang := absf(head.normalized().angle_to(from_player.normalized()))
	if ang > PI:
		ang = TAU - ang
	if ang > PI * 0.5:
		ang = PI - ang
	return ang >= Config.CHARGER_FLANK_MIN and ang <= Config.CHARGER_FLANK_MAX


func _flank(body: CharacterBody3D, player: Node3D) -> Vector3:
	var head: Vector3 = Predict.heading()
	if head.length_squared() < 0.01:
		head = Vector3.FORWARD
	head = head.normalized()
	var side := Vector3(-head.z, 0.0, head.x)
	if Steer.nid(body) % 2 == 1:
		side = -side
	var origin: Vector3 = Predict.point(body, player, Config.LEAD_CHARGER, Steer.nid(body))
	return Steer.inside(origin + side * 6.2 + head * 1.2, Config.body_radius(&"charger") + 0.4)
