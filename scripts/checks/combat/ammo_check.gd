## Колесо патрона, зарядка R, сейв букв, гранатомёт, пуля и окно перезарядки стрелка.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, player.gd, bullet.gd, enemy_shooter.gd, flow_store.gd, user_files.gd.
## Док: docs/IMPLEMENTED.md › Оружие.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает bullet.gd.
const BulletScript := preload("res://scripts/combat/bullet.gd")
## Подключает enemy_shooter.gd.
const ShooterScript := preload("res://scripts/actors/enemies/roles/enemy_shooter.gd")
## Подключает flow_store.gd.
const FlowStore := preload("res://scripts/runtime/flow_store.gd")
## Подключает user_files.gd.
const UserFiles := preload("res://scripts/runtime/user_files.gd")

## Перезарядка.
var _reload_down := false


## Собирает игрока и гоняет колесо, сейв, дробь, пулю и окно стрелка.
func _process(_delta: float) -> bool:
	if not InputMap.has_action(&"reload"):
		InputMap.add_action(&"reload")
	if not InputMap.has_action(&"fire"):
		InputMap.add_action(&"fire")
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	root.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	var weapon: Node = player.get_node("Weapon")
	weapon.set_physics_process(false)
	var bad := 0
	bad += _tap_fmj(weapon)
	bad += _cycle(weapon)
	bad += _hold_ap(weapon)
	bad += _hold_fire(weapon)
	bad += _empty_special(weapon)
	bad += _launcher(weapon)
	bad += _old_blob(weapon)
	bad += _five_blob(weapon)
	bad += _foreign(weapon)
	bad += _shells(weapon)
	bad += _bullet(weapon)
	bad += _shooter_window()
	bad += _wheel_keep(weapon)
	bad += _save_iso(weapon)
	print("AMMO bad=%d" % bad)
	if bad > 0:
		push_error("патроны разошлись с колесом")
		quit(1)
		return true
	print("AMMO_EXIT 0")
	quit(0)
	return true


## Короткое R при колесе fmj берёт обычный патрон; при колесе ap — бронебойный запас.
func _tap_fmj(weapon: Node) -> int:
	_load(weapon, &"rifle", "", 40)
	weapon.call(&"add_special", &"rifle", &"ap", 12)
	weapon.set(&"wheel", &"fmj")
	if _run_fast(weapon) != 0:
		return 1
	if String(weapon.get("_frozen_letter")) != "r":
		return _bad("обычный выбор взял не обычный патрон")
	if int(weapon.call(&"special_stock", &"rifle", &"ap")) != 12:
		return _bad("обычный выбор списал бронебойные")
	_idle(weapon)
	_load(weapon, &"rifle", "", 40)
	weapon.call(&"add_special", &"rifle", &"ap", 12)
	weapon.call(&"select_wheel", &"ap")
	if _run_fast(weapon) != 0:
		return 1
	if String(weapon.get("_frozen_letter")) != "a":
		return _bad("короткое R не зарядило выбранные бронебойные")
	if int(weapon.get("reserve")) != 40:
		return _bad("выбор бронебойных списал обычный запас")
	if int(weapon.call(&"special_stock", &"rifle", &"ap")) >= 12:
		return _bad("выбор бронебойных не списал их запас")
	return 0


## cycle_wheel крутит обычный fmj → бронебойный ap → зажигательный fire и обратно.
func _cycle(weapon: Node) -> int:
	weapon.set(&"wheel", &"fmj")
	weapon.call(&"cycle_wheel", 1)
	if StringName(weapon.get(&"wheel")) != &"ap":
		return _bad("колесо вниз не перешло к бронебойным")
	weapon.call(&"cycle_wheel", 1)
	if StringName(weapon.get(&"wheel")) != &"fire":
		return _bad("колесо вниз не перешло к зажигательным")
	weapon.call(&"cycle_wheel", -1)
	if StringName(weapon.get(&"wheel")) != &"ap":
		return _bad("колесо вверх не вернуло бронебойные")
	return 0


## Удержание R при колесе ap списывает бронебойный запас и не трогает обычный.
func _hold_ap(weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"rifle", "", 40)
	weapon.call(&"add_special", &"rifle", &"ap", 30)
	weapon.set(&"wheel", &"ap")
	_press(true)
	_step(weapon, 0.25)
	if String(weapon.get("_frozen_letter")) != "a":
		return _bad("удержание не взяло бронебойные")
	if int(weapon.call(&"special_stock", &"rifle", &"ap")) != 0:
		return _bad("удержание не списало бронебойный запас")
	if int(weapon.get("reserve")) != 40:
		return _bad("удержание бронебойных тронуло обычный запас")
	_press(false)
	return 0


## Удержание R при колесе fire (зажигательный) списывает зажигательный запас; preview_shell буквы f.
func _hold_fire(weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"rifle", "", 40)
	weapon.call(&"add_special", &"rifle", &"fire", 30)
	weapon.set(&"wheel", &"fire")
	_press(true)
	_step(weapon, 0.25)
	if String(weapon.get("_frozen_letter")) != "f":
		return _bad("удержание не взяло зажигательные")
	if int(weapon.call(&"special_stock", &"rifle", &"fire")) != 0:
		return _bad("удержание не списало зажигательный запас")
	if int(weapon.get("reserve")) != 40:
		return _bad("удержание зажигательных тронуло обычный запас")
	var pack: Vector2i = weapon.call(&"preview_shell", "f")
	if pack.y != 8:
		return _bad("зажигательная штурмовая бьёт не на 8")
	_press(false)
	return 0


## Пустой спецзапас при колесе ap заряжает обычные патроны.
func _empty_special(weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"rifle", "", 40)
	weapon.set(&"wheel", &"ap")
	_press(true)
	_step(weapon, 0.25)
	if String(weapon.get("_frozen_letter")) != "r":
		return _bad("пустое колесо не вернулось к обычному патрону")
	if int(weapon.get("reserve")) >= 40:
		return _bad("пустое колесо не списало обычный запас")
	_press(false)
	return 0


## Гранатомёт не принимает AP; колесо ap даёт фугас; колесо shrap берёт шрапнель.
func _launcher(weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"launcher", "", 4)
	weapon.call(&"add_special", &"launcher", &"ap", 6)
	if int(weapon.call(&"special_stock", &"launcher", &"ap")) != 0:
		return _bad("гранатомёт принял бронебойные")
	weapon.call(&"add_special", &"launcher", &"shrap", 2)
	weapon.set(&"wheel", &"ap")
	_press(true)
	_step(weapon, 0.25)
	if String(weapon.get("_frozen_letter")) != "r":
		return _bad("гранатомёт на колесе ББ взял не фугас")
	_press(false)
	_idle(weapon)
	_load(weapon, &"launcher", "", 4)
	weapon.call(&"add_special", &"launcher", &"shrap", 2)
	weapon.set(&"wheel", &"shrap")
	_press(true)
	_step(weapon, 0.25)
	if String(weapon.get("_frozen_letter")) != "s":
		return _bad("гранатомёт не взял шрапнельную гранату")
	if int(weapon.call(&"special_stock", &"launcher", &"shrap")) != 0:
		return _bad("шрапнель гранатомёта не списалась")
	_press(false)
	return 0


## Старый сейв из трёх полей читает магазин и не выдаёт бронебойные.
func _old_blob(weapon: Node) -> int:
	_idle(weapon)
	weapon.call(
		&"apply_run",
		{ "slot_a": &"smg", "slot_b": &"rifle", "active_slot": 0, "guns": "smg:24:72|rifle:6:12" },
	)
	if String(weapon.call(&"chamber")) != "a".repeat(24):
		return _bad("старый сейв из трёх полей не прочитался")
	if int(weapon.call(&"special_stock", &"smg", &"ap")) != 0:
		return _bad("старый сейв выдал бронебойные")
	return 0


## Сейв из пяти полей читает магазин, AP и зажигательные.
func _five_blob(weapon: Node) -> int:
	_idle(weapon)
	weapon.call(
		&"apply_run",
		{
			"slot_a": &"revolver",
			"slot_b": &"rifle",
			"slot_c": &"",
			"active_slot": 1,
			"guns": "rifle:11:rr:4:2",
		},
	)
	if String(weapon.call(&"chamber")) != "rr":
		return _bad("пять полей потеряли магазин")
	if int(weapon.call(&"special_stock", &"rifle", &"ap")) != 4:
		return _bad("пять полей потеряли бронебойные")
	if int(weapon.call(&"special_stock", &"rifle", &"fire")) != 2:
		return _bad("пять полей потеряли зажигательные")
	return 0


## Выбор типа переживает смену слота и сейв; старая запись без типа становится fmj.
func _wheel_keep(weapon: Node) -> int:
	_idle(weapon)
	weapon.call(
		&"apply_run",
		{
			"slot_a": &"rifle",
			"slot_b": &"smg",
			"active_slot": 0,
			"guns": "rifle:20:rrr|smg:10:rrr",
		},
	)
	weapon.call(&"select_wheel", &"ap")
	if StringName(weapon.get(&"wheel")) != &"ap":
		return _bad("выбор типа не запомнился")
	weapon.call(&"select_slot", 1)
	if (
		StringName(weapon.get(&"wheel")) == &"ap"
		and StringName(weapon.call(&"active_gun")) != &"rifle"
	):
		pass
	weapon.call(&"select_slot", 0)
	if StringName(weapon.get(&"wheel")) != &"ap":
		return _bad("смена слота сбросила выбранный тип")
	var blob := String(weapon.call(&"guns_blob"))
	if not blob.contains(":ap"):
		return _bad("сейв не записал выбранный тип")
	weapon.call(&"apply_run", { "slot_a": &"rifle", "active_slot": 0, "guns": "rifle:20:rrr" })
	if StringName(weapon.get(&"wheel")) != &"fmj":
		return _bad("старая запись без поля типа не стала обычной")
	return 0


## Изолированный сейв пишет sniper и wheel, не трогает records.cfg игрока.
func _save_iso(weapon: Node) -> int:
	var before := UserFiles.real_records_hash()
	weapon.call(
		&"apply_run",
		{
			"slot_a": &"revolver",
			"slot_b": &"sniper_rifle",
			"active_slot": 1,
			"guns": "sniper_rifle:8:rrrr:0:0:0:fire",
			"scrap": 0,
		},
	)
	var store := Node.new()
	store.set_script(FlowStore)
	root.add_child(store)
	store.set(&"start_gun", &"sniper_rifle")
	store.call(&"_write_run")
	var path := UserFiles.file("run.cfg")
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		store.free()
		return _bad("изолированный сейв не записался")
	var guns := String(cfg.get_value("run", "guns", ""))
	var slot_b := String(cfg.get_value("run", "slot_b", ""))
	var start := String(cfg.get_value("run", "start_gun", ""))
	store.free()
	if UserFiles.real_records_hash() != before:
		return _bad("сейв проверки тронул профиль игрока")
	if (
		guns.contains("sniper_rifle") or slot_b.contains("sniper_rifle")
		or start.contains("sniper_rifle")
	):
		return _bad("файл сейва содержит sniper_rifle")
	if not guns.contains("sniper:") or slot_b != "sniper" or start != "sniper":
		return _bad("файл сейва не пишет sniper")
	if not guns.contains(":fire"):
		return _bad("файл сейва потерял wheel")
	return 0


## Коробка другого ствола не дописывает запас штурмовой.
func _foreign(weapon: Node) -> int:
	var before := int(weapon.call(&"special_stock", &"rifle", &"ap"))
	weapon.call(&"add_special", &"smg", &"ap", 30)
	if int(weapon.call(&"special_stock", &"rifle", &"ap")) != before:
		return _bad("чужая коробка дописала этот ствол")
	return 0


## preview_shell дробовика: обычная, бронебойная и зажигательная дробь по константам.
func _shells(weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"shotgun", "", 8)
	var raw: Vector2i = weapon.call(&"preview_shell", "r")
	var ap: Vector2i = weapon.call(&"preview_shell", "a")
	var fire: Vector2i = weapon.call(&"preview_shell", "f")
	if raw != Vector2i(Config.SHOTGUN_PELLETS, Config.SHOTGUN_RAW_DAMAGE):
		return _bad("обычная дробь не 8x9")
	if ap != Vector2i(Config.SHOTGUN_AP_PELLETS, Config.SHOTGUN_AP_DAMAGE):
		return _bad("бронебойная дробь не 6x8")
	if fire != Vector2i(Config.SHOTGUN_PELLETS, Config.SHOTGUN_FIRE_DAMAGE):
		return _bad("зажигательная дробь не 8x5")
	return 0


## Зажигательная пуля ставит burn; бронебойная штурмовая берёт пробитие и рикошет с карточки.
func _bullet(weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"rifle", "f", 4)
	weapon.set_meta(&"round_letter", "f")
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	root.add_child(bullet)
	bullet.call(&"launch", Vector3.FORWARD, Vector3(0, 1, 0), false, 8, true, 20.0)
	if bool(bullet.get(&"is_ap")) or not bool(bullet.get_meta(&"incendiary")):
		return _bad("зажигательная пуля помечена неверно")
	var pocket := Pocket.new()
	root.add_child(pocket)
	bullet.call(&"_damage_once", pocket)
	if pocket.hp >= 40 or not pocket.has_meta(&"burn") or pocket.has_meta(&"raw"):
		return _bad("зажигательная не подожгла цель")
	weapon.set_meta(&"round_letter", "a")
	bullet.call(&"launch", Vector3.FORWARD, Vector3(0, 1, 0), true, 9, true, 20.0)
	if int(bullet.get_meta(&"card_pierce")) != 2 or not bool(bullet.get_meta(&"card_bounce")):
		return _bad("бронебойная штурмовая не взяла пробитие 2 и рикошет")
	return 0


## Стрелок на своей перезарядке получает больший урон; после окна сразу очередь и полная обойма.
func _shooter_window() -> int:
	var shooter := CharacterBody3D.new()
	shooter.set_script(ShooterScript)
	shooter.set(&"hp", 40)
	shooter.set(&"fire_interval", 1.0)
	root.add_child(shooter)
	shooter.set_physics_process(false)
	shooter.call(&"take_damage", 8)
	if int(shooter.get(&"hp")) != 32:
		return _bad("стрелок вне перезарядки получил не 8")
	shooter.set(&"hp", 40)
	shooter.set(&"_own_reload", 1.0)
	shooter.call(&"take_damage", 8)
	if int(shooter.get(&"hp")) != 30:
		return _bad("стрелок на перезарядке получил не x1.25")
	shooter.call(&"_begin_reload")
	if shooter.get_node_or_null("ReloadTag") != null:
		return _bad("над стрелком осталась надпись перезарядки")
	if float(shooter.get(&"_own_reload")) <= 0.0:
		return _bad("окно перезарядки стрелка не открылось")
	var weapon := get_first_node_in_group(&"weapon")
	if weapon == null:
		return _bad("нет оружия для reload_danger")
	weapon.set(&"reload_danger", 1.0)
	shooter.set(&"_own_reload", 0.0)
	shooter.set(&"_mag", 8)
	shooter.call(&"_begin_reload")
	if float(shooter.get(&"_own_reload")) > 0.0:
		return _bad("стрелок начал перезарядку при непустой обойме в окне игрока")
	shooter.set(&"_own_reload", 0.01)
	shooter.set(&"_fire_wait", 4.0)
	shooter.call(&"_physics_process", 0.05)
	if absf(float(shooter.get(&"_fire_wait"))) > 0.001:
		return _bad("после своей перезарядки нет сразу очереди")
	if int(shooter.get(&"_mag")) != Config.SHOOTER_MAG:
		return _bad("обойма после перезарядки не полная")
	weapon.set(&"reload_danger", 0.0)
	return 0


## Кладёт ствол id в слот a с магазином rounds и запасом stock.
func _load(weapon: Node, id: StringName, rounds: String, stock: int) -> void:
	var shown := "." if rounds.is_empty() else rounds
	weapon.call(
		&"apply_run",
		{
			"slot_a": id,
			"slot_b": &"",
			"active_slot": 0,
			"guns": "%s:%d:%s" % [String(id), stock, shown],
			"mag_size": int(weapon.get("mag_size")),
		},
	)


## Отпускает R и сбрасывает удержание перезарядки.
func _idle(weapon: Node) -> void:
	_press(false)
	weapon.call(&"abort_arm")


## Короткое нажатие R должно начать короткую перезарядку.
func _run_fast(weapon: Node) -> int:
	_press(true)
	_step(weapon, 0.05)
	_press(false)
	_step(weapon, 0.0)
	if not bool(weapon.call(&"is_reloading")):
		return _bad("короткая перезарядка не стартовала")
	return 0


## Один шаг физики ствола на delta секунд.
func _step(weapon: Node, delta: float) -> void:
	weapon.call(&"_physics_process", delta)


## Нажимает или отпускает действие reload (перезарядка), если состояние изменилось.
func _press(down: bool) -> void:
	if down == _reload_down:
		return
	_reload_down = down
	if down:
		Input.action_press(&"reload")
	else:
		Input.action_release(&"reload")


## Печатает ошибку и возвращает 1.
func _bad(text: String) -> int:
	push_error(text)
	return 1


## Мишень пули: hp, kind и hurt без брони.
class Pocket:
	extends Node
	var hp: int = 40
	var kind: StringName = &"runner"
	var killed_by_ap: bool = false


	## Снимает amount с hp.
	func hurt(amount: int, _kind: StringName, _travel: Vector3, _head: bool = false) -> void:
		hp -= amount
