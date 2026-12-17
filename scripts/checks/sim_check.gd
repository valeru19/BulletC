## Короткий бот по карте и директору. Это не физика кадра, а модель урона.
## Печатает, на каких этажах и в каких комнатах он умирает, и какие предметы были в победах.
## Док: docs/AUDIT_COMBAT.md › 7. Замеры. Проверка, в игру не входит
extends SceneTree

const Layout := preload("res://scripts/world/layout.gd")
const Director := preload("res://scripts/world/director.gd")
const Relics := preload("res://scripts/data/relics.gd")
const StreamsScript := preload("res://scripts/runtime/streams.gd")

const RUNS: int = 24


func _init() -> void:
	var floor_deaths: Dictionary = {0: 0, 1: 0, 2: 0}
	var room_deaths: Dictionary = {}
	var win_relics: Dictionary = {}
	var wins := 0
	for index: int in RUNS:
		var streams := StreamsScript.new()
		streams.open(1000 + index * 17)
		var outcome: Dictionary = _run(streams)
		if bool(outcome["win"]):
			wins += 1
			for relic: String in outcome["relics"]:
				win_relics[relic] = int(win_relics.get(relic, 0)) + 1
		else:
			var floor := int(outcome["floor"])
			floor_deaths[floor] = int(floor_deaths.get(floor, 0)) + 1
			var room := String(outcome["room"])
			room_deaths[room] = int(room_deaths.get(room, 0)) + 1
	print("SIM runs=%d wins=%d" % [RUNS, wins])
	print("DEATHS floors %s" % str(floor_deaths))
	print("DEATHS rooms %s" % str(room_deaths))
	print("WIN_RELICS %s" % str(win_relics))
	print("SIM_EXIT 0")
	quit(0)


func _run(streams: RefCounted) -> Dictionary:
	var map: Dictionary = Layout.make_map(streams.map)
	var hp := 100
	var relics: PackedStringArray = PackedStringArray()
	for floor_index: int in 3:
		var nodes: Array = map["floors"][floor_index]["nodes"]
		var node := 0
		var guard := 0
		while guard < 16:
			guard += 1
			var row: Dictionary = nodes[node]
			var room := String(row["type"])
			if Layout.fights(StringName(room)):
				var plan: Array = Director.plan(StringName(room), floor_index, streams.enemy)
				hp -= _bite(plan, floor_index, streams.enemy)
				if hp <= 0:
					return {"win": false, "floor": floor_index, "room": room, "relics": relics}
			elif room == "rest":
				hp = mini(100, hp + 25)
			elif room == "chest" or room == "altar":
				var pick := _relic(streams.loot, relics)
				if pick != "":
					relics.append(pick)
			var nxt: Array = row["next"]
			if nxt.is_empty():
				break
			node = int(nxt[0])
	return {"win": true, "floor": 2, "room": "boss", "relics": relics}


func _bite(plan: Array, floor_index: int, rng: RandomNumberGenerator) -> int:
	var bite := 0
	for wave: Variant in plan:
		for raw: Variant in wave:
			var id := String(raw).split("@")[0]
			if id.begins_with("boss_") or id.begins_with("mini_") or id == "sniper" or id == "shooter" or id == "grenadier":
				bite += 8
			elif id == "swarm":
				bite += 3
			else:
				bite += 5
	var scale := 0.28 + float(floor_index) * 0.12
	return int(float(bite) * scale * rng.randf_range(0.55, 1.25))


func _relic(rng: RandomNumberGenerator, owned: PackedStringArray) -> String:
	var pool: PackedStringArray = PackedStringArray()
	for row: Dictionary in Relics.ITEMS:
		var id := String(row["id"])
		if id == "magnesium" or owned.has(id):
			continue
		pool.append(id)
	if pool.is_empty():
		return ""
	return pool[rng.randi() % pool.size()]
