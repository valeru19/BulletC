## Каталог снаряжения сохранён, выдача offer_relic пустая, боевые обработчики сняты.
## Проверка, в игру не входит. Зовётся без окна. Читает relics.gd и loadout.gd.
## Док: docs/IMPLEMENTED.md › Прокачка.
extends SceneTree

## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает loadout.gd.
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")


## Сверяет размер каталога, разброс 40 кодов, пустую выдачу и отсутствие боевых методов снаряжения.
func _init() -> void:
	var items := Relics.ITEMS.size()
	var guns := Relics.GUNS.size()
	if items < 20 or guns < 4:
		push_error("каталог короче обещанного")
		quit(1)
		return
	var unique: Dictionary = { }
	for seed: int in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed + 1
		var pool: Array[StringName] = []
		for row: Dictionary in Relics.ITEMS:
			pool.append(StringName(row["id"]))
		if pool.is_empty():
			push_error("пул наград пуст")
			quit(1)
			return
		var pick: StringName = pool[rng.randi() % pool.size()]
		unique[pick] = true
	var board := Node.new()
	board.set_script(LoadoutScript)
	var first := StringName(Relics.ITEMS[0]["id"])
	board.owned.append(first)
	var text := String(board.call(&"preview", first))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var offer: Dictionary = board.call(&"offer_relic", rng)
	print("RELICS items=%d guns=%d seeds=40 unique=%d" % [items, guns, unique.size()])
	if unique.size() < 8 or text == "":
		push_error("награды не расходятся или описание пусто")
		quit(1)
		return
	if not offer.is_empty():
		push_error("снаряжение всё ещё предлагается")
		quit(1)
		return
	if (
		board.has_method(&"tune_damage") or board.has_method(&"pierce_extra")
		or board.has_method(&"on_mag_empty") or board.has_method(&"_sum")
	):
		push_error("боевые обработчики снаряжения ещё в коде")
		quit(1)
		return
	print("RELIC_EXIT 0")
	board.free()
	quit(0)
