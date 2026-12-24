## Ветеран: очереди 3×8, сдвиг 3–5 м, пауза 2,0 с, шанс приклада 0,25, разброс 0,028.
## Вызывает владелец из своего тика. Ссылка на тело — body.
## Док: docs/DESIGN_BIBLE.md › 6. Враги
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
const Squad := preload("res://scripts/actors/enemies/core/squad.gd")


func run(body: CharacterBody3D, delta: float, player: Node3D, direction: Vector3, distance: float) -> void:
	body._note_seen(player, direction)
	if distance < Config.ELITE_CLOSE and body._gun_left <= 0 and body._telegraph <= 0.0:
		if Squad.may_melee(body) and randf() < Config.ELITE_BASH_CHANCE:
			body._act_melee(delta, player, direction, distance)
			return
		body._walk_post(player)
		return
	if body._gun_reload > 0.0:
		body._gun_reload -= Steer.cool_delta(body, delta)
		body._sidestep_post(player)
		return
	if body._gun_left > 0:
		body._gun_gap -= delta
		body.velocity = Vector3.ZERO
		body._face(direction)
		if body._gun_gap <= 0.0:
			body._gun_shot(Config.ELITE_DAMAGE, Config.ELITE_SPREAD)
			body._gun_left -= 1
			body._gun_gap = Config.ELITE_GAP
			if body._gun_left <= 0:
				body._gun_reload = Config.ELITE_WAIT
				Squad.told_shot(body)
		return
	if body._telegraph > 0.0:
		body._telegraph -= delta
		body.velocity = Vector3.ZERO
		body._face(direction)
		if body._telegraph <= 0.0:
			body._gun_left = Config.ELITE_BURST
			body._gun_gap = 0.0
		return
	if not body._at_post(player, 2.0) or not Squad.may_shoot(body):
		body._walk_post(player)
		return
	body.velocity = Vector3.ZERO
	body._face(direction)
	body._gun_wait_ready(delta, &"elite_burst")
