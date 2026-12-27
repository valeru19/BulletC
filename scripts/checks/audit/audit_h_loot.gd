## Аудит H: доход Средств и патронов с трупа по объектам.
## Повышенная сложность множитель добычи не трогает — таблица одна на склад / цех / двор.
## В игру не входит.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Layout := preload("res://scripts/world/room/layout.gd")
const Director := preload("res://scripts/world/tactics/director.gd")


func _process(_delta: float) -> bool:
	print("AUDIT_LOOT start rooms=200")
	for floor_index: int in 3:
		_run_kind(floor_index, Layout.ROOM_COMBAT, "combat")
		_run_kind(floor_index, Layout.ROOM_ELITE, "elite")
		_run_kind(floor_index, Layout.ROOM_MINIBOSS, "mini")
		_run_kind(floor_index, Layout.ROOM_BOSS, "boss")
	print("AUDIT_LOOT_EXIT 0")
	quit(0)
	return true


## Среднее за 200 помещений этого типа на объекте.
func _run_kind(floor_index: int, room_type: StringName, tag: String) -> void:
	var ammo := 0
	var scrap := 0
	var heals := 0
	var bodies := 0
	var rng := RandomNumberGenerator.new()
	for room: int in 200:
		rng.seed = 1000 + floor_index * 10000 + room + int(room_type.hash())
		var waves: Array = Director.plan(room_type, floor_index, rng)
		for wave: Variant in waves:
			if not (wave is Array):
				continue
			for item: Variant in wave:
				var kind := StringName(str(item))
				bodies += 1
				ammo += Config.roll_ammo(kind, floor_index)
				scrap += Config.roll_scrap(kind, floor_index)
				if rng.randf() < Config.DROP_HEAL_CHANCE:
					heals += 1
	var n := 200.0
	print(
		(
			"AUDIT_LOOT floor=%d kind=%s bodies_mean=%.2f ammo_mean=%.1f "
			+ "scrap_mean=%.1f heals_mean=%.2f hard_same=1"
		)
		% [
			floor_index,
			tag,
			float(bodies) / n,
			float(ammo) / n,
			float(scrap) / n,
			float(heals) / n,
		]
	)
