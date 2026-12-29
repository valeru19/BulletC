## Состав группы противника: бюджет угрозы, потолки видов, пары ролей. Тела не создаёт.
## Не узел. Зовёт wave_manager (выпуск групп) и siege.gd. Виды берёт из biomes.gd.
## Док: docs/ENEMIES.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает affix.gd (усиление тела).
const Affix := preload("res://scripts/actors/enemies/core/affix.gd")
## Подключает biomes.gd (карточки объектов).
const Biomes := preload("res://scripts/data/biomes.gd")


## Одна группа осады. Последняя — ветераны и офицер, без командира.
static func plan_siege(wave: int, wave_max: int, rng: RandomNumberGenerator) -> Array:
	if wave >= wave_max:
		return [
			"elite",
			"elite",
			"officer",
			"runner",
			"runner",
			"runner",
			"charger",
			"charger",
			"swarm",
			"swarm",
			"swarm",
		]
	var floor := 0
	if wave * 3 > wave_max:
		floor = 1
	if wave * 3 > wave_max * 2:
		floor = 2
	var pool := _pool(Layout.ROOM_COMBAT, floor)
	if floor >= 1:
		pool.append(&"elite")
	var budget := Config.THREAT_BASE + mini(4, wave / 3)
	return _pair(
		_repair(_fill(budget, pool, floor, Layout.ROOM_COMBAT, rng), floor),
		budget,
		pool,
		floor,
	)


## Список видов на эту помещение: сколько волн и кто в каждой.
static func plan(
	room_type: StringName,
	floor_index: int,
	rng: RandomNumberGenerator,
	body_k: float = 1.0,
) -> Array:
	var floor := posmod(floor_index, Config.MAP_FLOOR_COUNT)
	var pool := _pool(room_type, floor)
	if room_type == Layout.ROOM_BOSS:
		var escort := _pair(
			_repair(_fill(Config.THREAT_BASE, pool, floor, room_type, rng), floor),
			Config.THREAT_BASE,
			pool,
			floor,
		)
		return [escort, ["boss_%d" % floor]]
	if room_type == Layout.ROOM_MINIBOSS:
		var packed := _repair(_fill(Config.THREAT_BASE, pool, floor, room_type, rng), floor)
		var faced := _repair(_with_face(packed, "mini_%d" % floor), floor)
		return [_pair(faced, Config.THREAT_BASE, pool, floor)]
	# Много коротких пачек, пока не наберётся цель тел объекта. Каждая пачка на THREAT_BASE.
	var k := clampf(body_k, 1.0, 2.0)
	var target := int(
		round(float(Config.ROOM_BODIES[mini(floor, Config.ROOM_BODIES.size() - 1)]) * k)
	)
	var waves: Array = []
	var bodies := 0
	var guard := 0
	while bodies < target and guard < target:
		guard += 1
		var wave := _pair(
			_repair(_fill(Config.THREAT_BASE, pool, floor, room_type, rng), floor),
			Config.THREAT_BASE,
			pool,
			floor,
		)
		if wave.is_empty():
			break
		waves.append(wave)
		bodies += wave.size()
	return waves


## Какие виды вообще можно ставить на этом объекте и в этом типе помещения.
static func _pool(room_type: StringName, floor_index: int) -> Array[StringName]:
	var pool: Array[StringName] = Biomes.enemies(floor_index)
	if (
		room_type == Layout.ROOM_ELITE or room_type == Layout.ROOM_BOSS
		or room_type == Layout.ROOM_MINIBOSS
	):
		pool.append(&"elite")
	return pool


## Набирает одну пачку из пула, пока не кончится бюджет тел.
static func _fill(
	budget: int,
	pool: Array[StringName],
	floor_index: int,
	room: StringName,
	rng: RandomNumberGenerator,
) -> Array:
	var kinds: Array = []
	var spent := 0
	var used: Dictionary = { }
	var counts: Dictionary = { }
	var type_cap := Config.WAVE_TYPES_LATE if floor_index >= 2 else Config.WAVE_TYPES_EARLY
	var guard := 0
	while spent < budget and guard < 24:
		guard += 1
		var options: Array[StringName] = []
		for kind: StringName in pool:
			if used.size() >= type_cap and not used.has(kind):
				continue
			if int(counts.get(kind, 0)) >= int(Config.ENEMY_CAP.get(kind, 4)):
				continue
			var cost := int(Config.ENEMY_THREAT.get(kind, 1))
			if kinds.size() > 0 and spent + cost > budget:
				continue
			var weight := _weight(kind, floor_index)
			for _copy: int in weight:
				options.append(kind)
		if options.is_empty():
			break
		var pick: StringName = options[rng.randi() % options.size()]
		var copies := 1
		if pick == &"swarm":
			copies = mini(3, int(Config.ENEMY_CAP[&"swarm"]) - int(counts.get(pick, 0)))
			copies = mini(copies, budget - spent)
			copies = maxi(1, copies)
		for _i: int in copies:
			kinds.append(_tag(pick, floor_index, room, rng))
			counts[pick] = int(counts.get(pick, 0)) + 1
			spent += int(Config.ENEMY_THREAT.get(pick, 1))
			used[pick] = true
			if spent >= budget:
				break
	if kinds.is_empty():
		kinds.append("runner")
	return kinds


## Насколько этот вид желанен в текущей пачке.
static func _weight(kind: StringName, floor_index: int) -> int:
	if floor_index == 0 and (kind == &"swarm" or kind == &"charger"):
		return 3
	if floor_index == 1 and (kind == &"medic" or kind == &"saboteur"):
		return 3
	if floor_index >= 2 and (kind == &"sniper" or kind == &"summoner"):
		return 3
	return 1


## Роль вида для пары: давление, огонь, щит.
static func _tag(
	kind: StringName,
	floor_index: int,
	room: StringName,
	rng: RandomNumberGenerator,
) -> String:
	var marks := Affix.roll(rng, kind, floor_index, room)
	if marks.is_empty():
		return String(kind)
	return "%s@%s" % [String(kind), "+".join(marks)]


## Чинёт пачку, если в ней запрещённая пара или нет лица.
static func _repair(kinds: Array, floor_index: int) -> Array:
	var cap := Config.WAVE_TYPES_LATE if floor_index >= 2 else Config.WAVE_TYPES_EARLY
	var out: Array = []
	var names: Array = []
	var has_sapper := false
	for raw: Variant in kinds:
		if String(raw).split("@")[0] == "sapper":
			has_sapper = true
	for raw: Variant in kinds:
		var text := String(raw)
		var id := text.split("@")[0]
		if id == "saboteur" and has_sapper:
			continue
		if not names.has(id) and names.size() >= cap:
			continue
		if not names.has(id):
			names.append(id)
		out.append(text)
	var melee := false
	for id: Variant in names:
		if _is_contact(String(id)):
			melee = true
	var lonely := (
		names.has("sniper") or names.has("summoner") or (names.size() == 1 and names.has("medic"))
	)
	if lonely and not melee:
		var replaced := false
		for index: int in out.size():
			var id := String(out[index]).split("@")[0]
			if id != "sniper" and not id.begins_with("mini_") and not id.begins_with("boss_"):
				out[index] = "runner"
				replaced = true
				break
		if not replaced and names.size() < cap:
			out.append("runner")
	return out


## Меняет лишнего бегуна на напарника, если в пачке ещё есть бюджет и слот вида.
static func _pair(kinds: Array, budget: int, pool: Array[StringName], floor_index: int) -> Array:
	var out: Array = kinds.duplicate()
	var counts: Dictionary = { }
	var spent := 0
	for raw: Variant in out:
		var id := String(raw).split("@")[0]
		counts[id] = int(counts.get(id, 0)) + 1
		if id.begins_with("boss_") or id.begins_with("mini_"):
			continue
		spent += int(Config.ENEMY_THREAT.get(StringName(id), 1))
	var cap := Config.WAVE_TYPES_LATE if floor_index >= 2 else Config.WAVE_TYPES_EARLY
	if _can_swap(counts, spent, budget, cap, pool, &"shield", &"shooter"):
		spent = _swap_runner(out, counts, spent, &"shield")
	if _can_swap(counts, spent, budget, cap, pool, &"medic", &"heavy"):
		spent = _swap_runner(out, counts, spent, &"medic")
	if (
		_can_swap(counts, spent, budget, cap, pool, &"grenadier", &"runner")
		and _pressure(counts) >= 2
	):
		spent = _swap_runner(out, counts, spent, &"grenadier")
	if _can_swap(counts, spent, budget, cap, pool, &"shooter", &"shield"):
		spent = _swap_runner(out, counts, spent, &"shooter")
	if _can_swap(counts, spent, budget, cap, pool, &"heavy", &"medic"):
		_swap_runner(out, counts, spent, &"heavy")
	return out


## Этого бегуна можно заменить на стрелка, не сломав бюджет.
static func _can_swap(
	counts: Dictionary,
	spent: int,
	budget: int,
	cap: int,
	pool: Array[StringName],
	partner: StringName,
	need: StringName,
) -> bool:
	if not pool.has(partner):
		return false
	var name := String(partner)
	if int(counts.get(name, 0)) > 0 or int(counts.get("runner", 0)) < 1:
		return false
	if int(counts.get(String(need), 0)) < 1:
		return false
	if name == "saboteur" and int(counts.get("sapper", 0)) > 0:
		return false
	if name == "sapper" and int(counts.get("saboteur", 0)) > 0:
		return false
	if counts.size() >= cap:
		return false
	var cost := int(Config.ENEMY_THREAT.get(partner, 1)) - int(
		Config.ENEMY_THREAT.get(&"runner", 1)
	)
	if budget - spent < cost:
		return false
	if int(Config.ENEMY_CAP.get(partner, 4)) < 1:
		return false
	return _melee_after(counts, name) >= 1


## Пачке не хватает ближних.
static func _pressure(counts: Dictionary) -> int:
	return int(counts.get("runner", 0)) + int(counts.get("charger", 0)) + int(
		counts.get("swarm", 0)
	)


## После этой замены ближних ещё достаточно.
static func _melee_after(counts: Dictionary, partner: String) -> int:
	var total := 0
	for id: String in Config.CONTACT_KINDS:
		total += int(counts.get(id, 0))
	total -= 1
	if _is_contact(partner):
		total += 1
	return total


## Вид из CONTACT_KINDS: ближний бой.
static func _is_contact(id: String) -> bool:
	return Config.CONTACT_KINDS.has(id)


## Меняет одного бегуна на стрелка рядом со щитом.
static func _swap_runner(out: Array, counts: Dictionary, spent: int, partner: StringName) -> int:
	var name := String(partner)
	for index: int in out.size():
		var id := String(out[index]).split("@")[0]
		if id != "runner":
			continue
		if id.begins_with("boss_") or id.begins_with("mini_"):
			continue
		out[index] = name
		counts["runner"] = int(counts.get("runner", 0)) - 1
		if int(counts["runner"]) <= 0:
			counts.erase("runner")
		counts[name] = int(counts.get(name, 0)) + 1
		var delta := int(Config.ENEMY_THREAT.get(partner, 1)) - int(
			Config.ENEMY_THREAT.get(&"runner", 1)
		)
		return spent + delta
	return spent


## В пачке есть тот, кто смотрит в игрока, а не только поддержка.
static func _with_face(kinds: Array, face: String) -> Array:
	var wave: Array = [face]
	var types: Dictionary = { StringName(face): true }
	for raw: Variant in kinds:
		var id := StringName(String(raw).split("@")[0])
		if types.has(id):
			if wave.size() < 5:
				wave.append(raw)
			continue
		if types.size() >= Config.WAVE_TYPES_EARLY or wave.size() >= 5:
			continue
		wave.append(raw)
		types[id] = true
	return wave


## Публичные имена для модулей (линтер считает `_` приватным).
## Хранение остаётся в `_поле`.
static func repair(kinds: Array, floor_index: int) -> Array:
	return _repair(kinds, floor_index)
