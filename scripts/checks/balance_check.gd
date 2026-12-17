## Модель забега: игрок стоит и стреляет из винтовки, враги идут прямо.
## Это не физика кадра. Ловит дыру в патронах, потолок угрозы и первую комнату, которая убивает на месте.
## Док: docs/BALANCE.md › Одна комната. Проверка, в игру не входит
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const Director := preload("res://scripts/world/director.gd")
const Layout := preload("res://scripts/world/layout.gd")
const StreamsScript := preload("res://scripts/runtime/streams.gd")

const SEEDS: int = 36
const STEP: float = 0.05


func _init() -> void:
	var bad := 0
	var rooms := 0
	var deaths := {0: 0, 1: 0, 2: 0}
	var dry := 0
	var hurt_sum := {0: 0, 1: 0, 2: 0}
	var hurt_max := {0: 0, 1: 0, 2: 0}
	var combat_max := 0
	for index: int in SEEDS:
		var streams := StreamsScript.new()
		streams.open(4000 + index * 13)
		var map: Dictionary = Layout.make_map(streams.map)
		for floor_index: int in 3:
			var nodes: Array = map["floors"][floor_index]["nodes"]
			var node := 0
			var guard := 0
			while guard < 16:
				guard += 1
				var row: Dictionary = nodes[node]
				var room := StringName(str(row["type"]))
				if Layout.fights(room):
					rooms += 1
					if _threat_over(room, floor_index, streams.enemy):
						bad += 1
					var outcome: Dictionary = _fight(Director.plan(room, floor_index, streams.enemy), streams.event)
					var hurt := int(outcome["hurt"])
					hurt_sum[floor_index] = int(hurt_sum[floor_index]) + hurt
					hurt_max[floor_index] = maxi(int(hurt_max[floor_index]), hurt)
					if room == Layout.ROOM_COMBAT:
						combat_max = maxi(combat_max, hurt if floor_index == 0 else combat_max)
					if bool(outcome["dead"]):
						deaths[floor_index] = int(deaths[floor_index]) + 1
						if floor_index == 0 and room == Layout.ROOM_COMBAT:
							bad += 1
							push_error("обычная комната склада убивает стоячего стрелка, урон %d" % hurt)
					if bool(outcome["dry"]):
						dry += 1
						if floor_index == 0:
							bad += 1
							push_error("на складе кончились патроны, враги ещё живы")
				var nxt: Array = row["next"]
				if nxt.is_empty():
					break
				node = int(nxt[0])
	print("BALANCE rooms=%d dry=%d deaths=%s max=%s" % [rooms, dry, str(deaths), str(hurt_max)])
	print("BALANCE mean %d / %d / %d combat0=%d" % [
		_mean(hurt_sum, 0), _mean(hurt_sum, 1), _mean(hurt_sum, 2), combat_max,
	])
	if bad > 0:
		push_error("баланс или бюджет угрозы разъехались")
		quit(1)
		return
	print("BALANCE_EXIT 0")
	quit(0)


func _mean(sums: Dictionary, floor_index: int) -> int:
	return int(float(sums[floor_index]) / float(SEEDS))


func _threat_over(room: StringName, floor_index: int, rng: RandomNumberGenerator) -> bool:
	var plan: Array = Director.plan(room, floor_index, rng)
	if plan.is_empty():
		push_error("пустой план %s этаж %d" % [room, floor_index])
		return true
	if room == Layout.ROOM_BOSS or room == Layout.ROOM_MINIBOSS:
		return false
	var floor := posmod(floor_index, Config.MAP_FLOOR_COUNT)
	var target := int(Config.ROOM_BODIES[mini(floor, Config.ROOM_BODIES.size() - 1)])
	var bodies := 0
	for wave: Variant in plan:
		var spent := 0
		for raw: Variant in wave:
			var id := String(raw).split("@")[0]
			spent += int(Config.ENEMY_THREAT.get(StringName(id), 1))
		bodies += (wave as Array).size()
		if spent > Config.THREAT_BASE + 2:
			push_error("волна %d толще бюджета %d, %s этаж %d" % [spent, Config.THREAT_BASE, room, floor_index])
			return true
	if bodies < target:
		push_error("комната %s этаж %d набрала %d тел, цель %d" % [room, floor_index, bodies, target])
		return true
	return false


func _fight(plan: Array, event_rng: RandomNumberGenerator) -> Dictionary:
	var waves: Array = plan.duplicate(true)
	var queue: Array = []
	if not waves.is_empty():
		queue = waves.pop_front()
	var alive: Array = []
	var spawn_wait := 0.35
	var gap := 0.0
	var event_wait := Config.EVENT_WARN_TIME
	var event_name := _event_name(event_rng)
	# Local belt, not the live magazine. The floor-0 gate is "a standing shooter
	# survives the warehouse", and a reload every magazine would measure the pause.
	var mag := 15
	var reserve := Config.START_RESERVE
	var reload := 0.0
	var shot_cd := 0.0
	var hurt := 0
	var time := 0.0
	var dry := false
	while time < 80.0 and hurt < Config.PLAYER_MAX_HP:
		time += STEP
		if event_wait > 0.0:
			event_wait -= STEP
			if event_wait <= 0.0:
				_spawn_event(alive, event_name)
		if not queue.is_empty():
			spawn_wait -= STEP
			if spawn_wait <= 0.0:
				alive.append(_make(String(queue.pop_front()), 8.0))
				spawn_wait = Config.SPAWN_INTERVAL
		if not waves.is_empty():
			gap += STEP
			if gap >= Config.WAVE_PERIOD:
				gap = 0.0
				var next: Array = waves.pop_front()
				for kind: Variant in next:
					queue.append(kind)
		elif queue.is_empty() and alive.is_empty():
			break
		hurt += _advance(alive, STEP, reload > 0.0, Config.PLAYER_SPEED * (Config.RELOAD_LONG_MOVE_MULT if reload > 0.0 else 1.0))
		_bury(alive)
		if reload > 0.0:
			reload -= STEP
			if reload <= 0.0:
				var take := mini(Config.MAG_SIZE, reserve)
				mag = take
				reserve -= take
		elif shot_cd > 0.0:
			shot_cd -= STEP
		elif mag > 0 and not alive.is_empty():
			var index := _pick(alive)
			var body: Dictionary = alive[index]
			body["hp"] = int(body["hp"]) - Config.AP_DAMAGE
			mag -= 1
			shot_cd = Config.FIRE_INTERVAL
			if int(body["hp"]) <= 0:
				reserve += Config.ammo_mean(StringName(String(body["id"])))
				alive.remove_at(index)
			if mag <= 0 and reserve > 0:
				reload = Config.RELOAD_TIME
		elif mag <= 0 and reserve <= 0 and not alive.is_empty():
			dry = true
			break
	return {
		"hurt": hurt,
		"dead": hurt >= Config.PLAYER_MAX_HP,
		"dry": dry or (time >= 80.0 and not alive.is_empty() and mag <= 0 and reserve <= 0),
	}


func _event_name(rng: RandomNumberGenerator) -> String:
	var table: PackedStringArray = PackedStringArray(["supply", "breach", "flank", "cache"])
	return table[rng.randi() % table.size()]


func _spawn_event(alive: Array, event_name: String) -> void:
	if event_name == "breach":
		alive.append(_make("runner", 7.6))
		alive.append(_make("runner", 7.6))
	elif event_name == "flank":
		alive.append(_make("runner", 7.6))
		alive.append(_make("shooter", 7.6))
	elif event_name == "cache":
		alive.append(_make("charger", 7.6))


func _advance(alive: Array, delta: float, reloading: bool, player_speed: float) -> int:
	var hurt := 0
	var spawned: Array = []
	for body: Dictionary in alive:
		var id := String(body["id"])
		var speed := float(body["speed"])
		if id == "runner" and reloading:
			speed = Config.RELOAD_HUNT_SPEED
		if id == "charger":
			hurt += _charger(body, delta, player_speed)
		elif id == "summoner":
			body["timer"] = float(body["timer"]) - delta
			if float(body["timer"]) <= 0.0:
				body["timer"] = Config.SUMMON_INTERVAL
				spawned.append(_make("swarm", 6.0))
			_close(body, speed, player_speed, delta)
		elif id == "medic":
			body["timer"] = float(body["timer"]) - delta
			if float(body["timer"]) <= 0.0:
				body["timer"] = Config.MEDIC_INTERVAL
				_heal(alive)
			_close(body, speed, player_speed, delta)
		else:
			if speed > 0.0:
				_close(body, speed, player_speed, delta)
			if int(body["shot"]) > 0 and float(body["dist"]) <= float(body["shot_range"]):
				body["shot_wait"] = float(body["shot_wait"]) - delta
				if float(body["shot_wait"]) <= 0.0:
					hurt += int(body["shot"])
					var gap := float(body["shot_cd"])
					if reloading and id == "shooter":
						gap = Config.SHOOTER_HUNT_INTERVAL
					body["shot_wait"] = gap
			if float(body["dist"]) <= float(body["range"]) and int(body["melee"]) > 0:
				body["wait"] = float(body["wait"]) - delta
				if float(body["wait"]) <= 0.0:
					hurt += int(body["melee"])
					body["wait"] = float(body["cd"])
					if bool(body["once"]):
						body["hp"] = 0
	for extra: Dictionary in spawned:
		alive.append(extra)
	return hurt


func _charger(body: Dictionary, delta: float, player_speed: float) -> int:
	var phase := String(body["phase"])
	if phase == "walk":
		var rel := Config.CHARGER_SPEED - player_speed
		body["dist"] = clampf(float(body["dist"]) - rel * delta, 0.4, 11.0)
		if float(body["dist"]) <= 7.0 and rel > 0.0:
			body["phase"] = "wind"
			body["timer"] = Config.CHARGER_WIND
		return 0
	if phase == "wind":
		body["timer"] = float(body["timer"]) - delta
		if float(body["timer"]) <= 0.0:
			body["phase"] = "dash"
			body["timer"] = 0.38
		return 0
	body["dist"] = float(body["dist"]) - (Config.CHARGER_DASH - player_speed) * delta
	body["timer"] = float(body["timer"]) - delta
	var hurt := 0
	if float(body["dist"]) < 1.15 and not bool(body["once"]):
		body["once"] = true
		hurt = Config.CHARGER_HIT
	if float(body["timer"]) <= 0.0:
		body["phase"] = "walk"
	return hurt


func _close(body: Dictionary, speed: float, player_speed: float, delta: float) -> void:
	var gap := float(body["dist"]) - (speed - player_speed) * delta
	body["dist"] = clampf(gap, float(body["range"]), 11.0)


func _heal(alive: Array) -> void:
	var best: Dictionary = {}
	var missing := 0
	for body: Dictionary in alive:
		var hole := int(body["max_hp"]) - int(body["hp"])
		if hole > missing:
			missing = hole
			best = body
	if missing > 0:
		best["hp"] = int(best["hp"]) + Config.MEDIC_HEAL


func _bury(alive: Array) -> void:
	var kept: Array = []
	for body: Dictionary in alive:
		if int(body["hp"]) > 0:
			kept.append(body)
	alive.clear()
	for body: Dictionary in kept:
		alive.append(body)


func _pick(alive: Array) -> int:
	var best := 0
	var best_soon := 999.0
	for index: int in alive.size():
		var soon := _soon(alive[index])
		if soon < best_soon:
			best_soon = soon
			best = index
	return best


func _soon(body: Dictionary) -> float:
	var id := String(body["id"])
	if id == "charger":
		return maxf(0.0, float(body["dist"]) - 7.0) / Config.CHARGER_SPEED + Config.CHARGER_WIND
	if id == "summoner" or id == "medic":
		return maxf(0.05, float(body["timer"]))
	if int(body["shot"]) > 0:
		return maxf(0.05, float(body["shot_wait"]))
	if int(body["melee"]) > 0 and float(body["speed"]) > Config.PLAYER_SPEED:
		return maxf(0.0, float(body["dist"]) - float(body["range"])) / (float(body["speed"]) - Config.PLAYER_SPEED)
	return 40.0


func _make(raw: String, dist: float) -> Dictionary:
	var id := raw.split("@")[0]
	if id.begins_with("boss"):
		return _boss(id, dist, Config.BOSS_HP)
	if id.begins_with("mini"):
		return _boss(id, dist, Config.MINI_HP)
	var row: Dictionary = Catalog.ENEMIES.get(StringName(id), {})
	var body := {
		"id": id,
		"hp": int(row.get("hp", 2)),
		"max_hp": int(row.get("hp", 2)),
		"dist": dist,
		"speed": float(row.get("speed", 2.0)),
		"melee": int(row.get("melee_damage", 0)),
		"range": float(row.get("melee_range", 1.3)),
		"cd": float(row.get("melee_cooldown", 1.0)),
		"wait": 0.6 if id == "swarm" else 0.0,
		"shot": 0,
		"shot_wait": 999.0,
		"shot_cd": 999.0,
		"shot_range": 99.0,
		"phase": "walk",
		"timer": 0.6,
		"once": false,
	}
	if id == "shooter":
		body["shot"] = Config.SHOOTER_DAMAGE
		body["shot_cd"] = Config.SHOOTER_FIRE_INTERVAL
		body["shot_wait"] = Config.SHOOTER_FIRE_INTERVAL
		body["shot_range"] = Config.SHOOTER_RANGE
		body["melee"] = 0
		body["speed"] = 0.0
	elif id == "sniper":
		body["shot"] = Config.SNIPER_DAMAGE
		body["shot_wait"] = 0.6 + Config.SNIPER_LASER
		body["shot_cd"] = 2.2 + Config.SNIPER_LASER
		body["shot_range"] = Config.SNIPER_RANGE
		body["melee"] = 0
		body["speed"] = 0.0
	elif id == "grenadier":
		body["shot"] = Config.BLAST_PLAYER_DAMAGE
		body["shot_wait"] = Config.GRENADE_INTERVAL
		body["shot_cd"] = Config.GRENADE_INTERVAL
		body["shot_range"] = Config.SHOOTER_RANGE
		body["melee"] = 0
		body["speed"] = 0.0
	elif id == "sapper":
		body["melee"] = Config.BLAST_PLAYER_DAMAGE
		body["range"] = Config.SAPPER_BLAST_RANGE
		body["once"] = true
		body["cd"] = 99.0
	elif id == "heavy" or id == "shield" or id == "elite":
		body["wait"] = Config.TELEGRAPH_TIME
	return body


func _boss(id: String, dist: float, hp: int) -> Dictionary:
	return {
		"id": id,
		"hp": hp,
		"max_hp": hp,
		"dist": dist,
		"speed": Config.BOSS_SPEED,
		"melee": Config.BOSS_MELEE,
		"range": 1.6,
		"cd": 1.6,
		"wait": Config.BOSS_WIND_MELEE,
		"shot": Config.BOSS_SHOT,
		"shot_wait": 2.0,
		"shot_cd": 3.0,
		"shot_range": 12.0,
		"phase": "walk",
		"timer": 1.0,
		"once": false,
	}
