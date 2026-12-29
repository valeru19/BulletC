## Восемь стартов, четыре слота, множитель счёта, чтение старого сейва с тремя слотами.
## Проверка, в игру не входит. Читает relics.gd, weapon.gd, flow_store.gd.
## Док: docs/GLOSSARY.md; docs/CODE_GUIDE.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает weapon.gd (ствол в руках).
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")
## Подключает flow_store.gd.
const FlowStore := preload("res://scripts/runtime/flow_store.gd")
## Подключает loadout.gd.
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")

## Прогон уже запущен.
var _ran := false


## Один раз сверяет старты, слоты и множитель счёта.
func _process(_delta: float) -> bool:
	if _ran:
		return true
	_ran = true
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	weapon.add_to_group(&"weapon")
	root.add_child(weapon)
	weapon.set_physics_process(false)
	var player := DummyPlayer.new()
	player.add_to_group(&"player")
	root.add_child(player)
	var flow := DummyFlow.new()
	flow.add_to_group(&"flow")
	root.add_child(flow)
	var board := Node.new()
	board.set_script(LoadoutScript)
	root.add_child(board)
	var bad := 0
	bad += _table()
	bad += _eight(weapon, player, board)
	bad += _fourth(weapon)
	bad += _dup(weapon)
	bad += _swap(weapon)
	bad += _old(weapon)
	bad += _score()
	print("START bad=%d" % bad)
	weapon.free()
	player.free()
	flow.free()
	board.free()
	if bad > 0:
		push_error("старт операции разошёлся с таблицей")
		quit(1)
		return true
	print("START_EXIT 0")
	quit(0)
	return true


## В каталоге восемь стартов, первый без второго ствола.
func _table() -> int:
	if Relics.KITS.size() != 8:
		return _bad("стартов не 8")
	if String(Relics.KITS[0].get("name", "")) != "Без второго оружия":
		return _bad("первый старт не без второго")
	if StringName(Relics.KITS[6].get("weapon", &"")) != &"machine_gun":
		return _bad("пулемёт не в старте 7")
	if StringName(Relics.KITS[7].get("weapon", &"")) != &"launcher":
		return _bad("гранатомёт не в старте 8")
	if Config.SCRAP_START != 0 or Config.START_GRENADES != 2:
		return _bad("старт средств или гранат не 0 и 2")
	return 0


## Каждый старт кладёт револьвер и второй ствол, полные обоймы, 2 гранаты, 0 средств.
func _eight(weapon: Node, player: Node, board: Node) -> int:
	var order: Array[StringName] = [
		&"",
		&"smg",
		&"rifle",
		&"shotgun",
		&"dmr",
		&"sniper_rifle",
		&"machine_gun",
		&"launcher",
	]
	for index: int in Relics.KITS.size():
		board.call(&"apply_kit", index)
		var second := order[index]
		if weapon.get("slot_a") != &"revolver":
			return _bad("слот 1 старта %d не револьвер" % index)
		if weapon.get("slot_b") != second:
			return _bad("слот 2 старта %d не таблица" % index)
		if weapon.get("slot_c") != &"" or weapon.get("slot_d") != &"":
			return _bad("слоты 3/4 старта %d заняты" % index)
		var held := StringName(weapon.call(&"active_gun"))
		if second == &"" and held != &"revolver":
			return _bad("в руках не револьвер")
		if second != &"" and held != second:
			return _bad("в руках не второй ствол старта %d" % index)
		if int(player.get("grenades")) != Config.START_GRENADES:
			return _bad("гранат на старте не 2")
		if int(weapon.get("scrap")) != 0:
			return _bad("средства на старте не 0")
		if not board.get("owned").is_empty():
			return _bad("снаряжение на старте не пусто")
		var ids: Array[StringName] = [&"revolver"]
		if second != &"":
			ids.append(second)
		for id: StringName in ids:
			var mag := String(weapon.call(&"chamber") if held == id else "")
			if held != id:
				mag = _mag(weapon, id)
			if mag.length() != _cap(id):
				return _bad("ствол %s не полный" % id)
			if _stock(weapon, id) != Relics.reserve_start(id):
				return _bad("запас %s не reserve_start" % id)
			if int(weapon.call(&"special_stock", id, &"ap")) != 0:
				return _bad("AP у %s не 0" % id)
			if int(weapon.call(&"special_stock", id, &"fire")) != 0:
				return _bad("зажигательные у %s не 0" % id)
			if int(weapon.call(&"special_stock", id, &"shrap")) != 0:
				return _bad("шрапнель у %s не 0" % id)
	return 0


## Четвёртый слот принимает ствол.
func _fourth(weapon: Node) -> int:
	weapon.call(&"reset_slots")
	weapon.call(&"equip_slot", &"smg")
	weapon.call(&"equip_slot", &"rifle")
	weapon.call(&"equip_slot", &"shotgun")
	if weapon.get("slot_d") != &"shotgun":
		return _bad("четвёртый слот не принял дробовик")
	return 0


## Повтор того же ствола отдаёт патроны и слот не занимает.
func _dup(weapon: Node) -> int:
	weapon.call(&"apply_start", &"smg")
	var before := _stock(weapon, &"smg")
	var answer := String(weapon.call(&"try_take_gun", &"smg", "rrr", 10, 0, 0, 0, 0))
	if answer != "taken":
		return _bad("дубликат не отдал патроны")
	if weapon.get("slot_c") != &"":
		return _bad("дубликат занял слот")
	if _stock(weapon, &"smg") != before + 13:
		return _bad("дубликат не сложил патроны")
	return 0


## Четыре занятых слота спрашивают замену; согласие ставит новый ствол во второй слот.
func _swap(weapon: Node) -> int:
	weapon.call(&"reset_slots")
	weapon.call(&"equip_slot", &"smg")
	weapon.call(&"equip_slot", &"rifle")
	weapon.call(&"equip_slot", &"shotgun")
	var wait := String(weapon.call(&"try_take_gun", &"dmr", "rr", 6))
	if wait != "wait":
		return _bad("четыре занятых не спросили замену")
	var pack: Dictionary = weapon.call(&"accept_swap", 1)
	if String(pack.get("id", "")) != "smg":
		return _bad("замена не отдала слот 2")
	if not (weapon.get("slot_b") == &"dmr"):
		return _bad("новый ствол не встал в слот 2")
	return 0


## Сейв с тремя слотами читается, четвёртый слот пустой.
func _old(weapon: Node) -> int:
	weapon.call(
		&"apply_run",
		{
			"slot_a": &"revolver",
			"slot_b": &"smg",
			"slot_c": &"rifle",
			"active_slot": 1,
			"guns": "revolver:6:rrrrrr|smg:20:rrrr|rifle:12:aaa",
			"scrap": 0,
		},
	)
	if weapon.get("slot_d") != &"":
		return _bad("сейв из трёх слотов не дал пустой четвёртый")
	if weapon.get("slot_b") != &"smg" or weapon.get("slot_c") != &"rifle":
		return _bad("три слота потерялись при чтении")
	return 0


## Старт без второго ствола умножает итог на START_REVOLVER_SCORE_MULT.
func _score() -> int:
	var flow := Node.new()
	flow.set_script(FlowStore)
	root.add_child(flow)
	flow.set("kills", 1)
	flow.set("floor_index", 0)
	flow.set("victory", false)
	flow.set("start_solo", false)
	flow.set("score_elapsed", Config.TIME_BONUS_SPAN)
	var base := int(flow.call(&"compute_score"))
	if base != Config.SCORE_KILL:
		flow.free()
		return _bad("базовый счёт не убийства")
	flow.set("start_solo", true)
	var solo := int(flow.call(&"compute_score"))
	var want := int(round(float(base) * Config.START_REVOLVER_SCORE_MULT))
	flow.free()
	if solo != want:
		return _bad("множитель ×1,25 не к итогу")
	return 0


## Строка обоймы ствола из записи слотов.
func _mag(weapon: Node, id: StringName) -> String:
	var blob := String(weapon.call(&"guns_blob"))
	var keys: Array[String] = [String(id), String(Relics.save_id(id)), String(Relics.live_id(id))]
	for piece: String in blob.split("|", false):
		for key: String in keys:
			if piece.begins_with(key + ":"):
				var bits := piece.split(":")
				if bits.size() >= 3:
					return bits[2]
	return ""


## Запас патронов ствола.
func _stock(weapon: Node, id: StringName) -> int:
	var pack: Vector2i = weapon.call(&"slot_rounds", _idx(weapon, id))
	return pack.y


## Номер слота этого ствола.
func _idx(weapon: Node, id: StringName) -> int:
	for index: int in 4:
		if StringName(weapon.call(&"slot_gun", index)) == id:
			return index
	return 0


## Ёмкость обоймы ствола.
func _cap(id: StringName) -> int:
	if id == &"rifle":
		return Config.MAG_SIZE
	if id == &"shotgun":
		return Config.SHOTGUN_START_TUBE
	return int(Relics.gun(id).get("mag", 0))


## Пишет ошибку проверки и увеличивает счётчик сбоев.
func _bad(text: String) -> int:
	push_error(text)
	return 1


class DummyPlayer extends Node:
	var grenades: int = 0


class DummyFlow extends Node:
	var start_gun: StringName = &""
