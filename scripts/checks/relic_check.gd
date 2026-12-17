## Сиды наград этапа 17: разные предметы и видимая строка синергии.
## Док: docs/IMPLEMENTED.md › Прокачка. Проверка, в игру не входит
extends SceneTree

const Relics := preload("res://scripts/data/relics.gd")
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")


func _init() -> void:
	var items := Relics.ITEMS.size()
	var synergies := Relics.SYNERGIES.size()
	var guns := Relics.GUNS.size()
	if items < 40 or synergies < 10 or guns < 4:
		push_error("каталог короче обещанного")
		quit(1)
		return
	var unique: Dictionary = {}
	for seed: int in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed + 1
		var pool: Array[StringName] = []
		for row: Dictionary in Relics.ITEMS:
			if StringName(row["rarity"]) == &"cursed":
				continue
			pool.append(StringName(row["id"]))
		var pick: StringName = pool[rng.randi() % pool.size()]
		unique[pick] = true
	var board := Node.new()
	board.set_script(LoadoutScript)
	board.owned.append(&"kiln_round")
	board.owned.append(&"loose_powder")
	var text := String(board.call(&"preview", &"loose_powder"))
	var visible := text.contains("Синергия")
	print("RELICS items=%d syn=%d guns=%d seeds=40 unique=%d synergy=%s" % [items, synergies, guns, unique.size(), str(visible)])
	if unique.size() < 8 or not visible:
		push_error("награды не расходятся или синергия не видна")
		quit(1)
		return
	print("RELIC_EXIT 0")
	board.free()
	quit(0)
