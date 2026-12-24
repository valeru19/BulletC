## Составы волн: потолок типов, связки и босс отдельной волной.
## Док: docs/DESIGN_BIBLE.md › 7. Масштаб. Проверка, в игру не входит
## Путеводитель: docs/CODE_GUIDE.md.
extends SceneTree

const Director := preload("res://scripts/world/tactics/director.gd")
const Config := preload("res://scripts/data/config.gd")

const ROOMS: Array[StringName] = [&"combat", &"elite", &"miniboss", &"boss"]


func _init() -> void:
	var seeds := 36
	var bad := 0
	var waves := 0
	for seed: int in seeds:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed + 1
		for floor_index: int in 3:
			for room: StringName in ROOMS:
				var plan: Array = Director.plan(room, floor_index, rng)
				if plan.is_empty():
					bad += 1
					continue
				if room == &"boss":
					var last: Array = plan[plan.size() - 1]
					if (
						plan.size() != 2 or last.size() != 1
						or String(last[0]) != "boss_%d" % floor_index
					):
						bad += 1
				if room == &"miniboss" and not String(plan[0][0]).begins_with("mini_"):
					bad += 1
				if room == &"combat" or room == &"elite":
					if not _room_size(plan, floor_index):
						bad += 1
				for wave: Variant in plan:
					waves += 1
					if not _ok(wave, floor_index):
						bad += 1
	var lonely: Array = Director._repair(["sniper", "heavy"], 0)
	var contact := false
	for raw: Variant in lonely:
		if String(raw).split("@")[0] in Config.CONTACT_KINDS:
			contact = true
	print("DIRECTOR sniper_heavy=%s contact=%s" % [str(lonely), str(contact)])
	if not contact:
		push_error("пачка снайпер+тяжёлый без контактного")
		bad += 1
	print("DIRECTOR seeds=%d waves=%d bad=%d" % [seeds, waves, bad])
	if bad > 0:
		push_error("директор нарушил состав")
		quit(1)
		return
	print("DIRECTOR_EXIT 0")
	quit(0)


## Stage 26, 1.4: combat and elite rooms hit the floor body target, and no single
## wave is thick enough to put the whole room on screen at once.
func _room_size(plan: Array, floor_index: int) -> bool:
	var floor := posmod(floor_index, Config.MAP_FLOOR_COUNT)
	var target := int(Config.ROOM_BODIES[mini(floor, Config.ROOM_BODIES.size() - 1)])
	var bodies := 0
	for wave: Variant in plan:
		var pack := wave as Array
		if pack.size() > Config.THREAT_BASE + 4:
			return false
		bodies += pack.size()
	return bodies >= target and bodies <= target + Config.THREAT_BASE + 2


func _ok(wave: Variant, floor_index: int) -> bool:
	var counts: Dictionary = { }
	var melee := false
	for raw: Variant in wave:
		var id := StringName(String(raw).split("@")[0])
		counts[id] = int(counts.get(id, 0)) + 1
		if String(id) in Config.CONTACT_KINDS:
			melee = true
		var cap := int(Config.ENEMY_CAP.get(id, 8))
		if (
			int(counts[id]) > cap and not String(id).begins_with("boss")
			and not String(id).begins_with("mini")
		):
			return false
	if counts.has(&"sapper") and counts.has(&"saboteur"):
		return false
	if counts.has(&"medic") and counts.size() == 1:
		return false
	if counts.has(&"sniper") and not melee:
		return false
	var type_cap := Config.WAVE_TYPES_LATE if floor_index >= 2 else Config.WAVE_TYPES_EARLY
	if (
		counts.size() > type_cap and not counts.has(&"boss_0")
		and not counts.has(&"boss_1") and not counts.has(&"boss_2")
	):
		if not counts.has(&"mini_0") and not counts.has(&"mini_1") and not counts.has(&"mini_2"):
			return false
	return true
