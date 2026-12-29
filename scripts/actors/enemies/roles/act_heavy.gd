## Тяжёлый: очередь с поста, отход если игрок близко, медленный поворот ствола.
## enemy_profile.gd (общий каркас ролей) зовёт run из своего кадра. Числа очереди и поста — config.gd. extends RefCounted.
## Док: docs/ENEMIES.md

extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает squad.gd (слоты окружения).
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")


## Кадр тяжёлого: отход вблизи, перезарядка, очередь, замах или шаг к посту.
func run(
	body: CharacterBody3D,
	delta: float,
	player: Node3D,
	direction: Vector3,
	distance: float,
) -> void:
	body.note_seen(player, direction)
	if distance < Config.HEAVY_CLOSE:
		body.gun_left = 0
		body.telegraph = 0.0
		body.walk_post(player)
		return
	if body.gun_reload > 0.0:
		body.gun_reload -= Steer.cool_delta(body, delta)
		body.velocity = Vector3.ZERO
		body.face(body.aim_dir)
		return
	if body.gun_left > 0:
		body.turn_slow(delta)
		body.gun_gap -= delta
		body.velocity = Vector3.ZERO
		if body.gun_gap <= 0.0:
			body.gun_shot(Config.HEAVY_DAMAGE, Config.HEAVY_SPREAD)
			body.gun_left -= 1
			body.gun_gap = Config.HEAVY_GAP
			if body.gun_left <= 0:
				body.gun_reload = Config.HEAVY_RELOAD
		return
	if body.telegraph > 0.0:
		body.telegraph -= delta
		body.velocity = Vector3.ZERO
		body.face(direction)
		if body.telegraph <= 0.0:
			body.gun_left = Config.HEAVY_BURST
			body.gun_gap = 0.0
		return
	if not body.at_post(player, 2.2) or not Squad.may_shoot(body):
		body.walk_post(player)
		return
	body.velocity = Vector3.ZERO
	body.face(direction)
	body.aim_dir = direction
	gun_wait_ready(body, delta, &"heavy_burst")


## Начинает замах очереди и звук предупреждения.
func gun_wait_ready(body: CharacterBody3D, _delta: float, attack: StringName) -> void:
	body.aim_dir = body.aim_dir if body.aim_dir.length_squared() > 0.01 else Vector3.FORWARD
	body.telegraph = Config.attack_warn(attack)
	body.cue(float(Config.TELEGRAPHS[attack]["hz"]))


## Запоминает, видит ли тело игрока, и последнюю увиденную точку.
func note_seen(body: CharacterBody3D, player: Node3D, direction: Vector3) -> void:
	body.saw = Steer.sees(body, player.global_position)
	if body.saw:
		body.last_seen = player.global_position
		body.aim_dir = direction
	elif body.last_seen.length_squared() < 0.01:
		body.last_seen = player.global_position


## Поворачивает ствол к цели с ограничением скорости поворота из config.gd.
func turn_slow(body: CharacterBody3D, delta: float) -> void:
	var want: Vector3 = body.aim_dir
	if not body.saw:
		var to_last: Vector3 = body.last_seen - body.global_position
		to_last.y = 0.0
		if to_last.length_squared() > 0.01:
			want = to_last.normalized()
	var now: Vector3 = -body.global_transform.basis.z
	now.y = 0.0
	if now.length_squared() < 0.01:
		now = Vector3.FORWARD
	else:
		now = now.normalized()
	var yaw: float = now.signed_angle_to(want, Vector3.UP)
	var step: float = clampf(yaw, -Config.HEAVY_TURN * delta, Config.HEAVY_TURN * delta)
	body.aim_dir = now.rotated(Vector3.UP, step)
	body.face(body.aim_dir)


## Идёт к посту, который выдала тактика.
func walk_post(body: CharacterBody3D, player: Node3D) -> void:
	var dest: Vector3 = Squad.goal(body, player.global_position)
	var goal: Vector3 = Steer.move_target(body, dest)
	var step: Vector3 = goal - body.global_position
	step.y = 0.0
	if step.length() > Config.AIM_RAY_EPSILON:
		var around: Vector3 = step / step.length()
		body.velocity = Vector3(around.x, 0.0, around.z) * body.pace()
		body.face(around)
	else:
		body.velocity = Vector3.ZERO


## Сдвигается в сторону от поста на время перезарядки ветерана.
func sidestep_post(body: CharacterBody3D, player: Node3D) -> void:
	var dest: Vector3 = Squad.goal(body, player.global_position)
	var span: float = randf_range(Config.ELITE_REPOST_MIN, Config.ELITE_REPOST_MAX)
	var right: Vector3 = body.aim_dir.cross(Vector3.UP)
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var side: Vector3 = dest + right * span
	var step: Vector3 = Steer.move_target(body, side) - body.global_position
	step.y = 0.0
	if step.length_squared() < 0.01:
		body.velocity = Vector3.ZERO
	else:
		body.velocity = body.pace() * 1.35 * step.normalized()


## Тело на посту тактики или достаточно далеко от игрока, если тактики нет.
func at_post(body: CharacterBody3D, player: Node3D, slack: float) -> bool:
	if not Squad.bound(body):
		var dist: float = body.global_position.distance_to(player.global_position)
		var hold: float = Config.SHOOTER_POST_MIN
		if body.behavior == &"elite" or body.behavior == &"officer":
			hold = Config.ELITE_POST_MIN
		elif body.behavior == &"heavy":
			hold = Config.HEAVY_POST_MIN
		return dist >= hold - slack
	return body.global_position.distance_to(Squad.goal(body, player.global_position)) <= slack


## Один выстрел очереди с разбросом. Без видимости целится в последнюю точку игрока.
func gun_shot(body: CharacterBody3D, harm: int, spread: float) -> void:
	var forward: Vector3 = body.aim_dir
	if not body.saw:
		var to_last: Vector3 = body.last_seen - body.global_position
		to_last.y = 0.0
		if to_last.length_squared() > 0.01:
			forward = to_last.normalized()
	if forward.length_squared() < Config.AIM_RAY_EPSILON:
		return
	forward = forward.rotated(Vector3.UP, randf_range(-spread, spread))
	if body.bullet_pool == null:
		return
	if not bool(body.bullet_pool.call(&"try_enemy_slot")):
		return
	var bullet: Node = body.bullet_pool.call(&"acquire") as Node
	if bullet == null:
		return
	var origin: Vector3 = body.global_position + forward * Config.MUZZLE_DISTANCE
	origin.y = Config.BULLET_HEIGHT
	bullet.call(&"launch", forward, origin, false, harm, false, Config.ENEMY_BULLET_SPEED)
	var speaker: Node = body.get_tree().get_first_node_in_group(&"sound")
	if speaker != null and speaker.has_method(&"enemy_shot"):
		var role := StringName(str(body.get("behavior")))
		if role != &"heavy" and role != &"elite" and role != &"officer":
			role = &"shooter"
		speaker.call(&"enemy_shot", role, origin)
	var night: Node = body.get_tree().get_first_node_in_group(&"night")
	if night != null:
		night.call(&"mark_flash", body)
	if body.behavior != &"officer":
		Squad.told_shot(body)
