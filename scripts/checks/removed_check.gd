## Следы удалённых функций: иглы в скриптах, карта без event, тайник, лавка, досье, upgrades.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/, docs/, layout.gd, room_fill.gd, weapon.gd, loadout.gd, flow.gd, codex.gd.
## Док: docs/BACKLOG.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает floor_map.gd.
const FloorMap := preload("res://scripts/world/room/floor_map.gd")
## Подключает room_fill.gd.
const RoomFill := preload("res://scripts/world/room/room_fill.gd")
## Подключает weapon.gd (ствол в руках).
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")
## Подключает loadout.gd.
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")
## Подключает flow.gd.
const Flow := preload("res://scripts/runtime/flow.gd")
## Подключает user_files.gd.
const UserFiles := preload("res://scripts/runtime/user_files.gd")
## Подключает codex.gd.
const CodexScreen := preload("res://scripts/ui/screens/codex.gd")

## Подстроки удалённых функций, которые не должны встречаться в скриптах и документах.
const NEEDLES: PackedStringArray = [
	"synerg",
	"curse",
	"mine",
	"turret_gadget",
	"sell",
	"belt",
	"conveyor",
	"_arm_event",
	"EVENT_",
	"blackout",
	"LOCKS",
	"codex.cfg",
	"panel_corner",
	"sim_check",
]


## Запускает все проверки следов и выходит с кодом по числу ошибок.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _scan()
	bad += _items()
	bad += _maps()
	bad += _cache()
	bad += _shop()
	bad += _codex()
	bad += _upgrades()
	bad += _gadget_grenade()
	print("REMOVED bad=%d" % bad)
	if bad > 0:
		push_error("следы удалённых функций остались")
		quit(1)
		return true
	print("REMOVED_EXIT 0")
	quit(0)
	return true


## Обходит scripts/ и docs/ в поисках NEEDLES.
func _scan() -> int:
	var hits := 0
	hits += _walk("res://scripts")
	hits += _walk("res://docs")
	return hits


## Рекурсивно обходит папку и проверяет файлы через _file.
func _walk(root: String) -> int:
	var dir := DirAccess.open(root)
	if dir == null:
		push_error("нет папки %s" % root)
		return 1
	var bad := 0
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name == "." or name == "..":
			name = dir.get_next()
			continue
		var child := root.path_join(name)
		if dir.current_is_dir():
			bad += _walk(child)
		else:
			bad += _file(child)
		name = dir.get_next()
	dir.list_dir_end()
	return bad


## Ищет NEEDLES в одном файле; пропускает эту проверку, BACKLOG, DEBATES и AUDIT_*.
func _file(path: String) -> int:
	var base := path.get_file()
	if base == "removed_check.gd" or base == "BACKLOG.md" or base == "DEBATES.md":
		return 0
	if base.begins_with("AUDIT_"):
		return 0
	if not (
		path.ends_with(".gd") or path.ends_with(".md")
		or path.ends_with(".cfg") or path.ends_with(".tscn")
	):
		return 0
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		return 0
	var bad := 0
	for needle: String in NEEDLES:
		if text.find(needle) >= 0:
			push_error("%s содержит %s" % [path, needle])
			bad += 1
	if path.ends_with("floor_map.gd") or path.ends_with("layout.gd"):
		if (
			text.find("ROOM_EVENT") >= 0 or text.find("\"event\"") >= 0
			or text.find("&\"event\"") >= 0
		):
			push_error("%s ещё знает комнату event" % path)
			bad += 1
	return bad


## Каталог снаряжения Relics.ITEMS держит от 20 до 25 записей.
func _items() -> int:
	var count := Relics.ITEMS.size()
	if count < 20 or count > 25:
		push_error("снаряжения %d, нужно 20–25" % count)
		return 1
	return 0


## 1000 карт: путь до босса, MAP_FLOOR_COUNT этажей, нет комнаты event.
func _maps() -> int:
	var bad := 0
	for seed_index: int in 1000:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_index + 1
		var map: Dictionary = Layout.make_map(rng)
		if not Layout.map_reaches_boss(map):
			push_error("карта сида %d не доходит до босса" % seed_index)
			bad += 1
			continue
		var floors: Array = map.get("floors", [])
		if floors.size() != Config.MAP_FLOOR_COUNT:
			push_error("сид %d дал %d этажей" % [seed_index, floors.size()])
			bad += 1
		for floor_row: Dictionary in floors:
			for node: Dictionary in floor_row.get("nodes", []):
				if StringName(node.get("type", &"")) == &"event":
					push_error("сид %d построил комнату event" % seed_index)
					bad += 1
	return mini(bad, 8)


## Тайник срабатывает один раз и даёт хотя бы один результат.
func _cache() -> int:
	var host := Node.new()
	root.add_child(host)
	var flow := _FlowStub.new()
	host.add_child(flow)
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	host.add_child(weapon)
	weapon.set_physics_process(false)
	weapon.call(&"reset_slots")
	var board := Node.new()
	board.set_script(LoadoutScript)
	host.add_child(board)
	var player := _PlayerStub.new()
	host.add_child(player)
	var fill := RoomFill.new()
	fill.host = host
	var offer := { "id": &"cache", "amount": 0, "price": 0, "text": "cache" }
	var first := bool(fill.apply_offer(offer))
	var second := bool(fill.apply_offer(offer))
	var ap := int(weapon.call(&"special_stock", &"revolver", &"ap"))
	var fire := int(weapon.call(&"special_stock", &"revolver", &"fire"))
	var gadget := StringName(String(board.get(&"gadget")))
	var relics: Array = board.get(&"owned")
	var healed := int(player.hp) > 80
	var kits := int(board.get(&"kits"))
	var got := ap + fire > 0 or gadget != &"" or not relics.is_empty() or healed or kits > 0
	host.free()
	if not first or second or not got:
		push_error("тайник не один результат или повторяется")
		return 1
	return 0


## Пункт снабжения даёт 3–20 рядов только из разрешённых id, без продажи и прокачки.
func _shop() -> int:
	var host := Node.new()
	root.add_child(host)
	host.add_child(_FlowStub.new())
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	host.add_child(weapon)
	weapon.set_physics_process(false)
	weapon.call(&"reset_slots")
	var board := Node.new()
	board.set_script(LoadoutScript)
	host.add_child(board)
	var fill := RoomFill.new()
	fill.host = host
	var loot := RandomNumberGenerator.new()
	loot.seed = 7
	var rows: Array = fill.call(&"_merchant_rows", loot)
	host.free()
	if rows.size() < 3 or rows.size() > 20:
		push_error("пункт снабжения даёт %d рядов" % rows.size())
		return 1
	var allowed: Dictionary = {
		&"ammo": true,
		&"heal": true,
		&"kit": true,
		&"noop": true,
		&"shell": true,
		&"shotgun": true,
		&"armor": true,
		&"armor_heavy": true,
		&"stim": true,
		&"attachment": true,
	}
	for row: Dictionary in rows:
		var id := StringName(row.get("id", &""))
		if not allowed.has(id):
			push_error("лавка ещё продаёт %s" % String(id))
			return 1
		var blob := String(row.get("text", "")).to_lower()
		if blob.find("улучшение") >= 0 or blob.find("сдать") >= 0 or blob.find("продать") >= 0:
			push_error("лавка пишет про улучшение или продажу")
			return 1
	return 0


## Досье открыто: нет замков, нет карточек снаряжения, стволы на месте.
func _codex() -> int:
	var text := FileAccess.get_file_as_string("res://scripts/ui/screens/codex.gd")
	if text.find("KITS") >= 0 or text.find("LOCKS") >= 0 or text.find("Условие") >= 0:
		push_error("досье всё ещё закрывает записи")
		return 1
	var screen := CodexScreen.new()
	var items: Array = screen.call(&"_items")
	var guns: Array = screen.call(&"_guns")
	screen.free()
	if not items.is_empty():
		push_error("досье показывает неактивный каталог снаряжения")
		return 1
	if guns.size() != Relics.GUNS.size() + 1:
		push_error("досье скрывает карточки оружия")
		return 1
	return 0


## Чтение сейва даёт пустой upgrades и отбрасывает старые поля; оружие принимает пустой словарь.
func _upgrades() -> int:
	var path := UserFiles.file("run.cfg")
	var cfg := ConfigFile.new()
	cfg.set_value("run", "seed", 11)
	cfg.set_value("run", "upgrades", { })
	cfg.set_value("run", "curse_legacy", 1)
	cfg.set_value("run", "unknown_field", "x")
	cfg.save(path)
	var snap: Dictionary = Flow.take_run()
	var failed := 0
	if (
		not snap.has("upgrades") or not (snap["upgrades"] is Dictionary)
		or not (snap["upgrades"] as Dictionary).is_empty()
	):
		push_error("upgrades не пустой словарь после чтения")
		failed = 1
	if snap.has("curse_legacy") or snap.has("unknown_field"):
		push_error("старое поле попало в снимок")
		failed = 1
	if int(snap.get("seed", 0)) != 11:
		push_error("сейв с лишними полями не прочитался")
		failed = 1
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	root.add_child(weapon)
	weapon.set_physics_process(false)
	weapon.call(&"reset_slots")
	weapon.set("upgrades", { "ghost": 1 })
	var packed: Variant = weapon.get("upgrades")
	if not (packed is Dictionary) or int((packed as Dictionary).get("ghost", 0)) != 1:
		push_error("upgrades не читается в состоянии оружия")
		failed = 1
	weapon.set("upgrades", { })
	if (
		not (weapon.get("upgrades") is Dictionary)
		or not (weapon.get("upgrades") as Dictionary).is_empty()
	):
		push_error("пустое upgrades нельзя записать")
		failed = 1
	weapon.free()
	return failed


## Слот расходника не принимает гранату и аптечку; ручная граната и чужой взрыв держат цифры.
func _gadget_grenade() -> int:
	var board := Node.new()
	board.set_script(LoadoutScript)
	root.add_child(board)
	board.call(&"set_gadget", &"grenade")
	if StringName(board.get(&"gadget")) != &"":
		board.free()
		push_error("слот расходника принял гранату")
		return 1
	board.call(&"import_state", { "relics": "", "gadget": "grenade", "kit": true, "plates": 0 })
	if StringName(board.get(&"gadget")) != &"":
		board.free()
		push_error("старый сейв с gadget=grenade не очистился")
		return 1
	var packed: Dictionary = board.call(&"export_state")
	if String(packed.get("gadget", "x")) != "":
		board.free()
		push_error("сейв пишет удалённую гаджет-гранату")
		return 1
	board.call(&"set_gadget", &"medkit")
	if StringName(board.get(&"gadget")) == &"medkit":
		board.free()
		push_error("аптечка снова в слоте Q")
		return 1
	if int(board.get(&"kits")) < 1:
		board.free()
		push_error("аптечка не легла в запас")
		return 1
	board.free()
	var loadout_src := FileAccess.get_file_as_string("res://scripts/runtime/loadout.gd")
	if loadout_src.contains("GrenadeScript") or loadout_src.contains("explode"):
		push_error("loadout снова бросает гранату")
		return 1
	var fill_src := FileAccess.get_file_as_string("res://scripts/world/room/room_fill.gd")
	if fill_src.contains("&\"grenade\"") or fill_src.contains("\"grenade\""):
		push_error("выдача расходника всё ещё даёт гранату")
		return 1
	if (
		Config.START_GRENADES != 2 or Config.PLAYER_GRENADE_DAMAGE != 90
		or Config.BLAST_PLAYER_DAMAGE != 18
	):
		push_error("ручная граната или чужой взрыв сменили цифры")
		return 1
	return 0


## Заглушка flow для тайника и лавки: группа flow, отметка награды, цена без множителя.
class _FlowStub extends Node:
	var taken := false


	## Кладёт узел в группу flow.
	func _ready() -> void:
		add_to_group(&"flow")


	## Возвращает, забрана ли награда.
	func reward_taken() -> bool:
		return taken


	## Помечает награду забранной.
	func mark_reward() -> void:
		taken = true


	## Возвращает цену без изменения.
	func priced(base: int) -> int:
		return base


## Заглушка игрока для тайника: группа player, лечение без потолка.
class _PlayerStub extends Node:
	var hp := 80


	## Кладёт узел в группу player.
	func _ready() -> void:
		add_to_group(&"player")


	## Добавляет amount к hp.
	func heal(amount: int) -> void:
		hp += amount


	## Пустой зажим здоровья: тайник только проверяет факт лечения.
	func clamp_to_max() -> void:
		pass
