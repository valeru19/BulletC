## Обвесы: каталог, слоты, множители, пары, лавка, ящик, сейв и падение ствола.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, relics.gd, attachments.gd, weapon_attachments.gd, weapon.gd, room_fill.gd, loadout.gd.
## Док: docs/WEAPONS.md › Обвесы.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает attachments.gd (каталог обвесов).
const Catalog := preload("res://scripts/data/attachments.gd")
## Подключает weapon_attachments.gd.
const Attach := preload("res://scripts/combat/weapons/weapon_attachments.gd")
## Подключает weapon.gd (ствол в руках).
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")
## Подключает room_fill.gd.
const RoomFill := preload("res://scripts/world/room/room_fill.gd")
## Подключает loadout.gd.
const LoadoutScript := preload("res://scripts/runtime/loadout.gd")


## Гоняет каталог, слоты, эффекты, пары, лавку с ящиком и сейв с падением.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _catalog()
	bad += _slots()
	bad += _effects()
	bad += _pairs()
	bad += _shop_crate()
	bad += _save_drop()
	print("ATTACH bad=%d" % bad)
	if bad > 0:
		push_error("обвесы разошлись с таблицей")
		quit(1)
		return true
	print("ATTACH_EXIT 0")
	quit(0)
	return true


## Создаёт штурмовую без физики и со сброшенными слотами.
func _gun() -> Node:
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	root.add_child(weapon)
	weapon.set_physics_process(false)
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	return weapon


## Цены и семь id каталога.
func _catalog() -> int:
	if Catalog.IDS.size() != 7:
		return _bad("в каталоге не 7 обвесов")
	if Catalog.price(&"optic") != 10 or Catalog.price(&"suppressor") != 11:
		return _bad("цена оптики или глушителя")
	if Catalog.price(&"laser") != 9 or Catalog.price(&"fast_reload") != 9:
		return _bad("цена лазера или быстрой перезарядки")
	if Catalog.price(&"collimator") != 8 or Catalog.price(&"lightweight") != 8:
		return _bad("цена коллиматора или облегчённой")
	if Catalog.price(&"ext_mag") != 10:
		return _bad("цена расширенной обоймы")
	return 0


## Три слота, без дублей, старт пустой, снять нельзя.
func _slots() -> int:
	var weapon := _gun()
	if not (weapon.get(&"attachments") as Array).is_empty():
		weapon.free()
		return _bad("старт уже с обвесами")
	if String(weapon.call(&"hud_name")).contains("["):
		weapon.free()
		return _bad("пустой ствол показал метки")
	if not bool(weapon.call(&"install_attachment", &"optic")):
		weapon.free()
		return _bad("оптика не встала")
	if bool(weapon.call(&"install_attachment", &"optic")):
		weapon.free()
		return _bad("дубль оптики прошёл")
	if not bool(weapon.call(&"install_attachment", &"laser")):
		weapon.free()
		return _bad("лазер не встал")
	if not bool(weapon.call(&"install_attachment", &"collimator")):
		weapon.free()
		return _bad("коллиматор не встал")
	if bool(weapon.call(&"install_attachment", &"suppressor")):
		weapon.free()
		return _bad("четвёртый обвес встал")
	if not weapon.has_method(&"install_attachment"):
		weapon.free()
		return _bad("нет установки обвеса")
	if weapon.has_method(&"remove_attachment") or weapon.has_method(&"unequip_attachment"):
		weapon.free()
		return _bad("обвес можно снять")
	var hud := String(weapon.call(&"hud_name"))
	if not hud.contains("Оптика") or not hud.contains("Лазер"):
		weapon.free()
		return _bad("HUD без меток обвесов")
	weapon.free()
	return 0


## Ёмкость, темп, перезарядка, разброс, отдача, ход, урон.
func _effects() -> int:
	var weapon := _gun()
	var base_cap: int = int(weapon.call(&"cap", &"rifle"))
	var base_reload: float = float(Relics.slot(&"rifle").get("long", 1.0))
	var base_spread: float = float(Relics.feel(&"rifle").get("spread_max", 0.08))
	var base_recoil: float = float(Relics.feel(&"rifle").get("recoil", 0.045))
	var base_walk: float = float(Relics.feel(&"rifle").get("walk", 1.0))
	var base_turn: float = float(Relics.feel(&"rifle").get("turn", 14.0))
	var base_dmg: int = int(weapon.call(&"shot_damage", &"rifle", "r", Relics.slot(&"rifle")))
	if absf(Attach.tempo_mult(weapon, &"rifle") - 1.0) > 0.0001:
		weapon.free()
		return _bad("темп без обвесов не 1")
	weapon.call(&"install_attachment", &"ext_mag")
	var want_cap := maxi(base_cap + 1, int(round(float(base_cap) * 1.4)))
	if int(weapon.call(&"cap", &"rifle")) != want_cap:
		weapon.free()
		return _bad("ёмкость расширенной обоймы")
	if absf(Attach.spread_mult(weapon, &"rifle") - 1.10) > 0.0001:
		weapon.free()
		return _bad("разброс расширенной обоймы")
	if absf(float(weapon.call(&"walk_scale")) - base_walk * 0.95) > 0.0001:
		weapon.free()
		return _bad("ход расширенной обоймы")
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	weapon.call(&"install_attachment", &"fast_reload")
	if absf(Attach.reload_mult(weapon, &"rifle") - 0.80) > 0.0001:
		weapon.free()
		return _bad("время быстрой перезарядки")
	if absf(Attach.spread_mult(weapon, &"rifle") - 1.10) > 0.0001:
		weapon.free()
		return _bad("разброс быстрой перезарядки")
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	weapon.call(&"install_attachment", &"lightweight")
	if absf(float(weapon.call(&"walk_scale")) - base_walk * 1.10) > 0.0001:
		weapon.free()
		return _bad("ход облегчённой")
	if absf(Attach.recoil_mult(weapon, &"rifle") - 0.90) > 0.0001:
		weapon.free()
		return _bad("отдача облегчённой")
	var light_dmg: int = int(weapon.call(&"shot_damage", &"rifle", "r", Relics.slot(&"rifle")))
	if light_dmg != maxi(1, int(round(float(base_dmg) * 0.95))):
		weapon.free()
		return _bad("урон облегчённой")
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	weapon.call(&"install_attachment", &"optic")
	if absf(Attach.spread_mult(weapon, &"rifle") - 0.85) > 0.0001:
		weapon.free()
		return _bad("разброс оптики")
	if absf(Attach.falloff_start(weapon, &"rifle", 5.0) - 5.5) > 0.0001:
		weapon.free()
		return _bad("падение урона оптики")
	weapon.call(&"install_attachment", &"laser")
	if absf(Attach.spread_mult(weapon, &"rifle") - 0.85 * 0.80) > 0.0001:
		weapon.free()
		return _bad("разброс оптики и лазера не перемножился")
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	weapon.call(&"install_attachment", &"collimator")
	if absf(Attach.spread_mult(weapon, &"rifle") - 0.88) > 0.0001:
		weapon.free()
		return _bad("разброс коллиматора")
	if absf(float(weapon.call(&"turn_rate")) - base_turn * 1.10) > 0.0001:
		weapon.free()
		return _bad("поворот коллиматора")
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	weapon.call(&"install_attachment", &"suppressor")
	if absf(float(weapon.call(&"hear_scale")) - 0.60) > 0.0001:
		weapon.free()
		return _bad("слух глушителя")
	var quiet: int = int(weapon.call(&"shot_damage", &"rifle", "r", Relics.slot(&"rifle")))
	if quiet != maxi(1, int(round(float(base_dmg) * 0.90))):
		weapon.free()
		return _bad("урон глушителя")
	if absf(Attach.tempo_mult(weapon, &"rifle") - 1.0) > 0.0001:
		weapon.free()
		return _bad("обвес сдвинул темп")
	if absf(base_reload) < 0.0 or absf(base_spread) < 0.0 or absf(base_recoil) < 0.0:
		weapon.free()
		return _bad("база FEEL пустая")
	weapon.free()
	return 0


## Три пары: включение и отсутствие при неполной паре.
func _pairs() -> int:
	var weapon := _gun()
	weapon.call(&"install_attachment", &"optic")
	weapon.set(&"after_reload", true)
	if absf(Attach.first_shot_spread_mult(weapon, &"rifle") - 1.0) > 0.0001:
		weapon.free()
		return _bad("Меткий сработал без лазера")
	weapon.call(&"install_attachment", &"laser")
	weapon.set(&"after_reload", true)
	if absf(Attach.first_shot_spread_mult(weapon, &"rifle") - 0.70) > 0.0001:
		weapon.free()
		return _bad("Меткий не дал −30% первого выстрела")
	weapon.set(&"after_reload", false)
	if absf(Attach.first_shot_spread_mult(weapon, &"rifle") - 1.0) > 0.0001:
		weapon.free()
		return _bad("Меткий остался после первого выстрела")
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	weapon.call(&"install_attachment", &"suppressor")
	var base_dmg: int = int(Relics.slot(&"rifle").get("damage", 1))
	var quiet: int = int(weapon.call(&"shot_damage", &"rifle", "r", Relics.slot(&"rifle")))
	if quiet != maxi(1, int(round(float(base_dmg) * 0.90))):
		weapon.free()
		return _bad("штраф глушителя без пары")
	weapon.call(&"install_attachment", &"ext_mag")
	var drum: int = int(weapon.call(&"shot_damage", &"rifle", "r", Relics.slot(&"rifle")))
	if drum != base_dmg:
		weapon.free()
		return _bad("Тихий барабан не вернул урон")
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	var walk0: float = float(weapon.call(&"walk_scale"))
	weapon.call(&"install_attachment", &"lightweight")
	if absf(float(weapon.call(&"walk_scale")) - walk0 * 1.10) > 0.0001:
		weapon.free()
		return _bad("ход облегчённой без коллиматора")
	weapon.call(&"install_attachment", &"collimator")
	if absf(float(weapon.call(&"walk_scale")) - walk0 * 1.15) > 0.0001:
		weapon.free()
		return _bad("Лёгкая точка не поставила ход +15%")
	if absf(Attach.move_spread_mult(weapon, &"rifle") - 0.88 * 0.80) > 0.0001:
		weapon.free()
		return _bad("Лёгкая точка не срезала разброс на ходу")
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	weapon.call(&"install_attachment", &"fast_reload")
	weapon.call(&"install_attachment", &"optic")
	weapon.set(&"after_reload", true)
	if absf(Attach.first_shot_spread_mult(weapon, &"rifle") - 1.0) > 0.0001:
		weapon.free()
		return _bad("быстрая перезарядка дала чужую синергию")
	weapon.free()
	return 0


## Покупка в пункте снабжения и обвес из ящика.
func _shop_crate() -> int:
	var world := Node3D.new()
	root.add_child(world)
	var fill := RoomFill.new()
	fill.setup(world)
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	world.add_child(weapon)
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	weapon.set(&"scrap", 40)
	var board := Node.new()
	board.set_script(LoadoutScript)
	world.add_child(board)
	var shop: Array = fill.call(&"_merchant_rows", RandomNumberGenerator.new())
	var offer: Dictionary = { }
	for row: Dictionary in shop:
		if StringName(row.get("id", &"")) == &"attachment" and StringName(row.get("att", &"")) == &"optic":
			offer = row
			break
	if offer.is_empty():
		world.free()
		return _bad("пункт снабжения без оптики")
	if int(offer.get("price", 0)) != 10:
		world.free()
		return _bad("оптика в пункте снабжения не за 10")
	if not String(offer.get("text", "")).contains("Обвесов нет"):
		world.free()
		return _bad("пункт снабжения не показал список обвесов")
	if not bool(fill.call(&"apply_offer", offer)):
		world.free()
		return _bad("покупка оптики не прошла")
	if not (weapon.call(&"gun_attachments", &"rifle") as Array).has(&"optic"):
		world.free()
		return _bad("купленная оптика не на стволе")
	weapon.call(&"install_attachment", &"laser")
	weapon.call(&"install_attachment", &"collimator")
	var shop_full: Array = fill.call(&"_merchant_rows", RandomNumberGenerator.new())
	for row_full: Dictionary in shop_full:
		if StringName(row_full.get("id", &"")) == &"attachment":
			world.free()
			return _bad("полный ствол всё ещё видит обвесы в продаже")
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var crate: Array = fill.call(&"_reward_rows", rng)
	var got := false
	for row_c: Dictionary in crate:
		if StringName(row_c.get("id", &"")) == &"stim":
			world.free()
			return _bad("в ящике снова первитин")
		if StringName(row_c.get("id", &"")) == &"attachment":
			got = true
			if not String(row_c.get("text", "")).contains("Обвес"):
				world.free()
				return _bad("ящик не показал список обвесов")
			if not bool(fill.call(&"apply_offer", row_c)):
				world.free()
				return _bad("ящик не отдал обвес")
	if not got:
		world.free()
		return _bad("ящик не дал обвес")
	weapon.call(&"install_attachment", &"laser")
	weapon.call(&"install_attachment", &"collimator")
	if (weapon.call(&"gun_attachments", &"rifle") as Array).size() < 3:
		weapon.call(&"install_attachment", &"suppressor")
	var crate_full: Array = fill.call(&"_reward_rows", rng)
	var ammo_fallback := false
	for row_f: Dictionary in crate_full:
		if StringName(row_f.get("id", &"")) == &"attachment":
			world.free()
			return _bad("полный ствол снова получил обвес из ящика")
		if StringName(row_f.get("id", &"")) == &"ammo" and int(row_f.get("amount", 0)) == Config.REWARD_KIT_AMMO:
			ammo_fallback = true
	if not ammo_fallback:
		world.free()
		return _bad("полный ствол не получил патроны вместо обвеса")
	world.free()
	return 0


## Сейв, старая запись, падение на пол, потеря ствола.
func _save_drop() -> int:
	var weapon := _gun()
	weapon.call(&"install_attachment", &"optic")
	weapon.call(&"install_attachment", &"laser")
	var blob := String(weapon.call(&"guns_blob"))
	if not blob.contains("optic,laser") and not blob.contains("laser,optic"):
		weapon.free()
		return _bad("сейв не записал обвесы")
	weapon.call(&"reset_slots")
	weapon.call(
		&"apply_run",
		{
			"slot_a": &"rifle",
			"active_slot": 0,
			"guns": blob,
			"scrap": 0,
		},
	)
	var loaded: Array = weapon.call(&"gun_attachments", &"rifle")
	if not loaded.has(&"optic") or not loaded.has(&"laser"):
		weapon.free()
		return _bad("загрузка потеряла обвесы")
	weapon.call(&"reset_slots")
	weapon.call(
		&"apply_run",
		{
			"slot_a": &"rifle",
			"active_slot": 0,
			"guns": "rifle:20:rrr:0:0:0:fmj",
			"scrap": 0,
		},
	)
	if not (weapon.call(&"gun_attachments", &"rifle") as Array).is_empty():
		weapon.free()
		return _bad("старый сейв без поля не стал пустым")
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	weapon.call(&"install_attachment", &"suppressor")
	var pack: Dictionary = weapon.call(&"_pack", &"rifle")
	var packed: Array = pack.get("attachments", [])
	if packed.is_empty() or not packed.has(&"suppressor"):
		weapon.free()
		return _bad("падение не взяло обвес ствола")
	weapon.call(&"_erase_gun", &"rifle")
	weapon.set(&"slot_b", &"")
	weapon.set(&"active_slot", 0)
	if weapon.call(&"gun_attachments", &"rifle").size() != 0:
		weapon.free()
		return _bad("потерянный ствол оставил обвесы")
	weapon.call(&"try_take_gun", &"rifle", "rrr", 20, 0, 0, 0, 0, packed)
	if not (weapon.call(&"gun_attachments", &"rifle") as Array).has(&"suppressor"):
		weapon.free()
		return _bad("подбор с пола сбросил обвес")
	weapon.free()
	return 0


## Печатает ошибку и возвращает 1.
func _bad(text: String) -> int:
	push_error(text)
	return 1
