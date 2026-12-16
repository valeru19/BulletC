## Бюджет угрозы. Ранние волны не шире трёх типов, у каждого вида свой потолок.
## Снайпер не остаётся без ближнего боя, медик не выходит один.
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Layout := preload("res://scripts/world/layout.gd")
const Affix := preload("res://scripts/actors/affix.gd")
const Biomes := preload("res://scripts/data/biomes.gd")


static func plan(room_type: StringName, floor_index: int, rng: RandomNumberGenerator) -> Array:
	var floor := posmod(floor_index, Config.MAP_FLOOR_COUNT)
	var depth := mini(maxi(floor_index, 0), Config.THREAT_DEPTH_CAP)
	var pool := _pool(room_type, floor)
	if room_type == Layout.ROOM_BOSS:
		var escort := _repair(_fill(Config.THREAT_BASE, pool, floor, room_type, rng), floor)
		return [escort, ["boss_%d" % floor]]
	if room_type == Layout.ROOM_MINIBOSS:
		var packed := _repair(_fill(Config.THREAT_BASE, pool, floor, room_type, rng), floor)
		return [_repair(_with_face(packed, "mini_%d" % floor), floor)]
	var budget := Config.THREAT_BASE + depth * Config.THREAT_PER_FLOOR
	var count := 1
	if room_type == Layout.ROOM_ELITE:
		budget += Config.THREAT_ELITE
		count = 2
	elif floor > 0 and rng.randf() < Config.THREAT_EXTRA_WAVE:
		count = 2
	var share := maxi(3, int(float(budget) / float(count)))
	var waves: Array = []
	for _wave: int in count:
		waves.append(_repair(_fill(share, pool, floor, room_type, rng), floor))
	return waves


static func _pool(room_type: StringName, floor_index: int) -> Array[StringName]:
	var pool: Array[StringName] = Biomes.enemies(floor_index)
	if room_type == Layout.ROOM_ELITE or room_type == Layout.ROOM_BOSS or room_type == Layout.ROOM_MINIBOSS:
		pool.append(&"elite")
	return pool


static func _fill(budget: int, pool: Array[StringName], floor_index: int, room: StringName, rng: RandomNumberGenerator) -> Array:
	var kinds: Array = []
	var spent := 0
	var used: Dictionary = {}
	var counts: Dictionary = {}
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


static func _weight(kind: StringName, floor_index: int) -> int:
	if floor_index == 0 and (kind == &"swarm" or kind == &"charger"):
		return 3
	if floor_index == 1 and (kind == &"medic" or kind == &"saboteur"):
		return 3
	if floor_index >= 2 and (kind == &"sniper" or kind == &"summoner"):
		return 3
	return 1


static func _tag(kind: StringName, floor_index: int, room: StringName, rng: RandomNumberGenerator) -> String:
	var marks := Affix.roll(rng, kind, floor_index, room)
	if marks.is_empty():
		return String(kind)
	return "%s@%s" % [String(kind), "+".join(marks)]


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
		if String(id) in ["runner", "charger", "swarm", "heavy", "shield", "elite", "sapper"]:
			melee = true
	var lonely := names.has("sniper") or names.has("summoner") or (names.size() == 1 and names.has("medic"))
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


static func _with_face(kinds: Array, face: String) -> Array:
	var wave: Array = [face]
	var types: Dictionary = {StringName(face): true}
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
