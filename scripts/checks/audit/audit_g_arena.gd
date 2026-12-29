## Аудит арен: пять кодов, печать клеток символами и сверка шаблонов.
## Проверка, в игру не входит. Читает layout.gd (сборка помещения).
## Док: docs/AUDIT_F_G_H.md; docs/ARCHETYPES.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает arena_stamp.gd.
const Stamp := preload("res://scripts/world/room/arena_stamp.gd")
## Подключает siege.gd.
const Siege := preload("res://scripts/world/siege/siege.gd")


## Строит арены пяти кодов на трёх объектах, печатает сетку и две осады.
func _process(_delta: float) -> bool:
	var seeds: Array[int] = [42, 7, 999999, 1, 12345]
	for seed: int in seeds:
		for biome: int in 3:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed * 3 + biome
			var built: Dictionary = Stamp.make_arena(rng, biome, 8, 2)
			print(
				"AUDIT_ARENA seed=%d biome=%d ok=%s attempts=%d names=%s"
				% [
					seed,
					biome,
					str(built.get("ok", false)),
					int(built.get("attempts", 0)),
					",".join(built.get("names", PackedStringArray())),
				]
			)
			_dump(built, seed, biome)
	var siege := Node.new()
	siege.set_script(Siege)
	root.add_child(siege)
	for seed: int in [42, 7]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var layout: Dictionary = siege.call(&"make_layout", 0, rng)
		print("AUDIT_SIEGE seed=%d keys=%s" % [seed, ",".join(PackedStringArray(layout.keys()))])
	print("AUDIT_ARENA_EXIT 0")
	quit(0)
	return true


## Печатает клетки арены символами: ящик, дерево, колонна, бочка, опасность.
func _dump(built: Dictionary, seed: int, biome: int) -> void:
	var covers: Array = built.get("covers", [])
	var hazards: Array = built.get("hazards", [])
	var cells: Dictionary = { }
	for cover: Variant in covers:
		if not (cover is Dictionary):
			continue
		var x := int(round(float((cover as Dictionary).get("x", 0))))
		var z := int(round(float((cover as Dictionary).get("z", 0))))
		var kind := String((cover as Dictionary).get("kind", "box"))
		var ch := "#"
		if kind == "wood":
			ch = "W"
		elif kind == "column":
			ch = "C"
		elif kind == "barrel":
			ch = "B"
		cells[Vector2i(x, z)] = ch
	for hazard: Variant in hazards:
		if not (hazard is Dictionary):
			continue
		var hx := int((hazard as Dictionary).get("x", 0))
		var hz := int((hazard as Dictionary).get("z", 0))
		cells[Vector2i(hx, hz)] = "H"
	print("AUDIT_GRID seed=%d biome=%d" % [seed, biome])
	for z: int in range(-6, 7):
		var line := ""
		for x: int in range(-6, 7):
			line += str(cells.get(Vector2i(x, z), "."))
		print("AUDIT_GRID %s" % line)
