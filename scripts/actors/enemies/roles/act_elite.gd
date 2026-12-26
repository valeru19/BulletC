## Ветеран: очереди 3×8, сдвиг 3–5 м, пауза 2,0 с, шанс приклада 0,25, разброс 0,028.
## Вызывает владелец из своего тика. Ссылка на тело — body.
## Док: docs/DESIGN_BIBLE.md › 6. Враги
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")


func run(
	body: CharacterBody3D,
	delta: float,
	player: Node3D,
	direction: Vector3,
	distance: float,
) -> void:
	body.note_seen(player, direction)
	if Steer.chase_hall(body, player):
		body.telegraph = 0.0
		body.gun_left = 0
		return
	if distance < Config.ELITE_CLOSE and body.gun_left <= 0 and body.telegraph <= 0.0:
		if Squad.may_melee(body) and randf() < Config.ELITE_BASH_CHANCE:
			body.act_melee(delta, player, direction, distance)
			return
		body.walk_post(player)
		return
	if body.gun_reload > 0.0:
		body.gun_reload -= Steer.cool_delta(body, delta)
		body.sidestep_post(player)
		return
	if body.gun_left > 0:
		body.gun_gap -= delta
		body.velocity = Vector3.ZERO
		body.face(direction)
		if body.gun_gap <= 0.0:
			body.gun_shot(Config.ELITE_DAMAGE, Config.ELITE_SPREAD)
			body.gun_left -= 1
			body.gun_gap = Config.ELITE_GAP
			if body.gun_left <= 0:
				body.gun_reload = Config.ELITE_WAIT
				Squad.told_shot(body)
		return
	if body.telegraph > 0.0:
		body.telegraph -= delta
		body.velocity = Vector3.ZERO
		body.face(direction)
		if body.telegraph <= 0.0:
			body.gun_left = Config.ELITE_BURST
			body.gun_gap = 0.0
		return
	if not body.at_post(player, 2.0) or not Squad.may_shoot(body):
		body.walk_post(player)
		return
	body.velocity = Vector3.ZERO
	body.face(direction)
	body.gun_wait_ready(delta, &"elite_burst")
