## Укрытия архетипа: таблица §3, центр/периметр, лабиринт и линия.
## Док: docs/IMPLEMENTED.md › Арены. Проверка, в игру не входит
extends SceneTree

const Archetypes := preload("res://scripts/data/archetypes.gd")
const Layout := preload("res://scripts/world/room/layout.gd")
const Config := preload("res://scripts/data/config.gd")

const WANT: Dictionary = {
	&"wh_dock": { &"wood": 3, &"box": 1, &"column": 0, &"barrel": 2 },
	&"wh_maze": { &"wood": 8, &"box": 1, &"column": 0, &"barrel": 1 },
	&"wh_office": { &"wood": 3, &"box": 1, &"column": 0, &"barrel": 1 },
	&"wh_cold": { &"wood": 3, &"box": 2, &"column": 0, &"barrel": 1 },
	&"sh_line": { &"wood": 2, &"box": 3, &"column": 1, &"barrel": 0 },
	&"sh_hall": { &"wood": 1, &"box": 1, &"column": 1, &"barrel": 1 },
	&"sh_booth": { &"wood": 2, &"box": 3, &"column": 0, &"barrel": 1 },
	&"sh_tools": { &"wood": 3, &"box": 2, &"column": 0, &"barrel": 1 },
	&"yd_load": { &"wood": 1, &"box": 3, &"column": 1, &"barrel": 1 },
	&"yd_park": { &"wood": 1, &"box": 2, &"column": 0, &"barrel": 1 },
	&"yd_fence": { &"wood": 1, &"box": 3, &"column": 1, &"barrel": 1 },
	&"yd_ruin": { &"wood": 4, &"box": 2, &"column": 3, &"barrel": 1 },
}


func _init() -> void:
	var bad := 0
	for biome: int in 3:
		for id: StringName in Archetypes.ids_for(biome):
			var rng := RandomNumberGenerator.new()
			rng.seed = 42 + biome * 17
			var built: Dictionary = Layout.make_arena(rng, biome, Config.ARENA_SIZE_SMALL, 2)
			built["archetype"] = id
			Archetypes.install_plan(built)
			bad += _row(id, built)
	print("COVER_LAYOUT bad=%d" % bad)
	if bad != 0:
		quit(1)
	else:
		print("COVER_LAYOUT_EXIT 0")
		quit(0)


func _row(id: StringName, built: Dictionary) -> int:
	# Было: штамп сетки. Стало: install_plan на маске комнат. Причина: G1 не трогает таблицу §3.
	var got: Dictionary = Archetypes.tally(built.get("covers", []))
	var want: Dictionary = WANT[id]
	var total := 0
	var want_total := 0
	for kind: StringName in [&"wood", &"box", &"column", &"barrel"]:
		total += int(got.get(kind, 0))
		want_total += int(want.get(kind, 0))
		if int(got.get(kind, 0)) != int(want.get(kind, 0)):
			return _fail(
				"%s %s %d != %d"
				% [String(id), String(kind), int(got.get(kind, 0)), int(want[kind])]
			)
	if total != want_total:
		return _fail("%s всего %d" % [String(id), total])
	var shape := StringName(Archetypes.row(id).get("shape", &"rect"))
	if shape == &"maze" and not _along_aisle(built):
		return _fail("%s укрытие не вдоль прохода" % String(id))
	if shape == &"passage" and not _along_wall(built):
		return _fail("%s линия не вдоль стены" % String(id))
	print("COVER_LAYOUT %s total=%d" % [String(id), total])
	return 0


func _along_aisle(built: Dictionary) -> bool:
	var xs: Dictionary = { }
	for cover: Dictionary in built.get("covers", []):
		var x := int(cover["x"])
		xs[x] = int(xs.get(x, 0)) + 1
	for cover: Dictionary in built.get("covers", []):
		if StringName(cover.get("kind", &"")) == &"barrel":
			continue
		if int(xs.get(int(cover["x"]), 0)) < 2 and not _along_wall(built):
			return false
	return true


func _along_wall(built: Dictionary) -> bool:
	var zs: Dictionary = { }
	var xs: Dictionary = { }
	for cover: Dictionary in built.get("covers", []):
		zs[int(cover["z"])] = true
		xs[int(cover["x"])] = true
	return zs.size() == 1 or xs.size() == 1


func _fail(text: String) -> int:
	push_error(text)
	return 1
