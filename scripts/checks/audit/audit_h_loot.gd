## Аудит H: 200 зачисток без игрока — Director.plan + roll_ammo + scrap + heal 8%.
## В игру не входит.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Layout := preload("res://scripts/world/room/layout.gd")
const Director := preload("res://scripts/world/tactics/director.gd")


func _process(_delta: float) -> bool:
	print("AUDIT_LOOT start rooms=200")
	for floor_index: int in 3:
		_run_floor(floor_index)
	print("AUDIT_LOOT_EXIT 0")
	quit(0)
	return true


func _run_floor(floor_index: int) -> void:
	var ammo := 0
	var scrap := 0
	var heals := 0
	var bodies := 0
	var counts: Dictionary = { }
	var rng := RandomNumberGenerator.new()
	for room: int in 200:
		rng.seed = 1000 + floor_index * 10000 + room
		var waves: Array = Director.plan(Layout.ROOM_COMBAT, floor_index, rng)
		for wave: Variant in waves:
			if not (wave is Array):
				continue
			for item: Variant in wave:
				var kind := StringName(str(item))
				bodies += 1
				counts[kind] = int(counts.get(kind, 0)) + 1
				ammo += Config.roll_ammo(kind)
				scrap += Config.SCRAP_PER_KILL
				if rng.randf() < Config.DROP_HEAL_CHANCE:
					heals += 1
	var n := 200.0
	print(
		"AUDIT_LOOT floor=%d bodies_mean=%.2f ammo_mean=%.1f scrap_mean=%.1f heals_mean=%.2f"
		% [floor_index, float(bodies) / n, float(ammo) / n, float(scrap) / n, float(heals) / n]
	)
	var parts: PackedStringArray = PackedStringArray()
	for key: Variant in counts.keys():
		parts.append("%s=%.2f" % [str(key), float(counts[key]) / n])
	print("AUDIT_LOOT floor=%d mix %s" % [floor_index, " ".join(parts)])
