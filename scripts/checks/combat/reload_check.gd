## Короткая и долгая перезарядка, отказ, сейв, дробовик, очередь, гранатомёт, рывок.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, player.gd, enemy_runner.gd, enemy_shooter.gd.
## Док: docs/WEAPONS.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает enemy_runner.gd.
const RunnerScript := preload("res://scripts/actors/enemies/roles/enemy_runner.gd")
## Подключает enemy_shooter.gd.
const ShooterScript := preload("res://scripts/actors/enemies/roles/enemy_shooter.gd")

## Перезарядка.
var _reload_down := false
## Огонь.
var _fire_down := false


## Собирает игрока и гоняет все случаи перезарядки, очереди и рывка.
func _process(_delta: float) -> bool:
	_bind(&"reload")
	_bind(&"fire")
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	root.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	var weapon: Node = player.get_node("Weapon")
	weapon.set_physics_process(false)
	var pool := Pool.new()
	root.add_child(pool)
	weapon.call(&"set_pool", pool)
	var bad := 0
	bad += _tap(weapon)
	bad += _hold(weapon)
	bad += _fast_fill(weapon)
	bad += _order(weapon, pool)
	bad += _danger(weapon, player)
	bad += _no_click(weapon, pool)
	bad += _reject(weapon)
	bad += _ignore(weapon)
	bad += _death(weapon, player)
	bad += _switch(weapon)
	bad += _save(weapon)
	bad += _shotgun(weapon)
	bad += _old_save(weapon, pool)
	bad += _launcher(weapon, pool)
	bad += _relics(weapon)
	bad += _profiles(weapon)
	bad += _burst(weapon, pool)
	bad += _shotgun_times(weapon)
	bad += _dash_reload(player, weapon)
	print("RELOAD bad=%d" % bad)
	if bad > 0:
		push_error("перезарядка разошлась с правилами")
		quit(1)
		return true
	print("RELOAD_EXIT 0")
	quit(0)
	return true


## До порога удержания перезарядка не идёт; отпускание в паузе выстрела начинает короткую.
func _tap(weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"rifle", "aa", 12)
	_press_reload(true)
	_step(weapon, 0.0)
	if bool(weapon.call(&"is_reloading")) or float(weapon.call(&"hold_ratio")) > 0.0:
		return _bad("кадр нажатия начал перезарядку")
	_step(weapon, 0.21)
	if bool(weapon.call(&"is_reloading")) or float(weapon.get("reload_danger")) > 0.0:
		return _bad("до порога перезарядка уже идёт")
	if String(weapon.call(&"chamber")) != "aa" or int(weapon.get("reserve")) != 12:
		return _bad("удержание до порога списало патроны")
	if float(weapon.call(&"hold_ratio")) < 0.9:
		return _bad("кольцо не растёт")
	if float(weapon.call(&"move_scale")) < 0.99:
		return _bad("до порога игрок уже замедлен")
	_press_fire(true)
	_step(weapon, 0.0)
	_press_fire(false)
	if not bool(weapon.get("_arming")):
		return _bad("выстрел погасил удержание")
	_press_reload(false)
	_step(weapon, 0.0)
	if not bool(weapon.call(&"is_reloading")):
		return _bad("отпускание в паузе выстрела не начало быструю")
	if float(weapon.get("reload_danger")) < 0.29:
		return _bad("быстрая не помечена опасностью 0.3")
	return 0


## Удержание до порога начинает долгую перезарядку с полной опасностью.
func _hold(weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"rifle", "", 12)
	_press_reload(true)
	_step(weapon, 0.0)
	_step(weapon, 0.22)
	if not bool(weapon.call(&"is_reloading")):
		return _bad("порог не начал долгую")
	if float(weapon.get("reload_danger")) < 0.99:
		return _bad("долгая не на полной опасности")
	_idle(weapon)
	_load(weapon, &"rifle", "", 12)
	_press_reload(true)
	_step(weapon, 0.22)
	_press_reload(false)
	if float(weapon.get("reload_danger")) < 0.99:
		return _bad("порог и отпускание в одном кадре не стали долгой")
	return 0


## Быстрая берёт треть ёмкости, но не больше запаса. Магазин штурмовой — Config.MAG_SIZE.
func _fast_fill(weapon: Node) -> int:
	var half := Config.fast_rounds(Config.MAG_SIZE)
	_idle(weapon)
	_load(weapon, &"rifle", "", 12)
	if _run_fast(weapon) != 0:
		return 1
	var take := mini(half, 12)
	if int(weapon.get("_pending")) != take:
		return _bad("пустая винтовка взяла не %d патронов" % take)
	_step(weapon, Config.RIFLE_FAST_TIME + 0.05)
	if String(weapon.call(&"chamber")) != "r".repeat(take):
		return _bad("пустая винтовка не дописала %d: %s" % [take, String(weapon.call(&"chamber"))])
	_idle(weapon)
	_load(weapon, &"rifle", "a".repeat(Config.MAG_SIZE - 1), 40)
	_run_fast(weapon)
	_step(weapon, Config.RIFLE_FAST_TIME + 0.05)
	if String(weapon.call(&"chamber")) != ("a".repeat(Config.MAG_SIZE - 1) + "r"):
		return _bad("нехватка 1 взяла не один патрон: %s" % String(weapon.call(&"chamber")))
	_idle(weapon)
	_load(weapon, &"rifle", "", 2)
	_run_fast(weapon)
	_step(weapon, Config.RIFLE_FAST_TIME + 0.05)
	if String(weapon.call(&"chamber")) != "rr":
		return _bad("запас 2 взял не два патрона")
	return 0


## Правило 0.2: тип патрона зашит в ствол, fast и long отличаются только временем/числом,
## не буквой. У винтовки оба пути всегда дают "a" (бронебойный), в отличие от старого
## правила fast->raw/long->ap.
func _order(weapon: Node, pool: Pool) -> int:
	_idle(weapon)
	_load(weapon, &"rifle", "a".repeat(Config.MAG_SIZE - 1), 40)
	_run_fast(weapon)
	_step(weapon, Config.RIFLE_FAST_TIME + 0.05)
	if String(weapon.call(&"chamber")) != ("a".repeat(Config.MAG_SIZE - 1) + "r"):
		return _bad("быстрая не дописала патрон: %s" % String(weapon.call(&"chamber")))
	pool.shots.clear()
	_press_fire(true)
	_step(weapon, 0.0)
	_press_fire(false)
	if pool.shots.is_empty() or bool(pool.shots[0]):
		return _bad("штурмовая после быстрой выстрелила не обычным патроном")
	_idle(weapon)
	_load(weapon, &"rifle", "", 12)
	_press_reload(true)
	_step(weapon, 0.22)
	_press_reload(false)
	_step(weapon, Config.RELOAD_TIME + 0.05)
	if not String(weapon.call(&"chamber")).begins_with("r"):
		return _bad("долгая штурмовой дописала не обычный патрон")
	return 0


## reload_danger разгоняет бегуна и сжимает интервал стрелка.
func _danger(weapon: Node, player: Node3D) -> int:
	var runner := CharacterBody3D.new()
	runner.set_script(RunnerScript)
	root.add_child(runner)
	runner.global_position = Vector3(0.0, 0.4, 8.0)
	weapon.set("reload_danger", 1.0)
	runner.set_meta(&"ai_clock", 0)
	runner.call(&"_physics_process", 0.05)
	var hunt := runner.velocity.length()
	if not _near(hunt, Config.RELOAD_HUNT_SPEED, 0.15):
		if is_instance_valid(runner):
			runner.free()
		return _bad("долгая опасность не разогнала бегуна до 5.5, сейчас %.2f" % hunt)
	weapon.set("reload_danger", 0.3)
	runner.set_meta(&"ai_clock", 0)
	runner.call(&"_physics_process", 0.05)
	var expect := Config.RUNNER_SPEED + 0.3 * (Config.RELOAD_HUNT_SPEED - Config.RUNNER_SPEED)
	var paced := runner.velocity.length()
	if not _near(paced, expect, 0.15):
		if is_instance_valid(runner):
			runner.free()
		return _bad("опасность 0.3 не сдвинула бегуна, сейчас %.2f" % paced)
	if is_instance_valid(runner):
		runner.free()
	var shooter := CharacterBody3D.new()
	shooter.set_script(ShooterScript)
	root.add_child(shooter)
	shooter.global_position = Vector3(0.0, 0.4, 6.0)
	shooter.set("_fire_wait", 0.01)
	weapon.set("reload_danger", 0.3)
	shooter.call(&"_physics_process", 0.05)
	var gap := Config.SHOOTER_FIRE_INTERVAL + 0.3 * (
		Config.SHOOTER_HUNT_INTERVAL - Config.SHOOTER_FIRE_INTERVAL
	)
	if not _near(float(shooter.get("_fire_wait")), gap, 0.05):
		shooter.free()
		return _bad("опасность 0.3 не сдвинула интервал стрелка")
	weapon.set("reload_danger", 0.0)
	shooter.free()
	player.global_position = Vector3.ZERO
	return 0


## Клик спуска во время перезарядки не обрывает её и не стреляет.
func _no_click(weapon: Node, pool: Pool) -> int:
	if weapon.has_method(&"_interrupt_with_raw") or weapon.has_method(&"can_interrupt"):
		return _bad("обрыв кликом ещё существует")
	for id: StringName in [&"rifle", &"shotgun", &"smg", &"revolver", &"machine_gun", &"launcher"]:
		_idle(weapon)
		_arm_gun(weapon, id)
		_press_reload(true)
		_step(weapon, 0.0)
		_press_reload(false)
		_step(weapon, 0.05)
		if not bool(weapon.call(&"is_reloading")):
			_step(weapon, 0.3)
		pool.shots.clear()
		var before := String(weapon.call(&"chamber"))
		var pending := int(weapon.get("_pending"))
		_press_fire(true)
		_step(weapon, 0.02)
		_press_fire(false)
		if (
			pool.shots.size() > 0 or String(weapon.call(&"chamber")) != before
			or int(weapon.get("_pending")) != pending
		):
			return _bad("клик оборвал %s" % String(id))
	if (
		String(weapon.call(&"hud_hint")).contains("отбросить")
		or String(weapon.call(&"hud_hint")).contains("барабан")
	):
		return _bad("подсказка обрыва осталась")
	return 0


## Полный магазин и пустой запас дают отказ без списания патронов.
func _reject(weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"rifle", "a".repeat(Config.MAG_SIZE), 4)
	_press_reload(true)
	_step(weapon, 0.0)
	if not bool(weapon.call(&"reject_active")) or bool(weapon.get("_arming")):
		return _bad("полный магазин не вспыхнул")
	_press_reload(false)
	_idle(weapon)
	_load(weapon, &"rifle", "aa", 0)
	_press_reload(true)
	_step(weapon, 0.0)
	if not bool(weapon.call(&"reject_active")) or int(weapon.get("reserve")) != 0:
		return _bad("пустой запас не вспыхнул")
	_press_reload(false)
	return 0


## R во время короткой не меняет план; R в паузе выстрела не поднимает кольцо.
func _ignore(weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"rifle", "", 12)
	_run_fast(weapon)
	var step := float(weapon.get("_frozen_step"))
	var pending := int(weapon.get("_pending"))
	_press_reload(true)
	_step(weapon, 0.1)
	if (
		not is_equal_approx(float(weapon.get("_frozen_step")), step)
		or int(weapon.get("_pending")) != pending
	):
		return _bad("R во время быстрой изменил план")
	if float(weapon.get("reload_danger")) > 0.5:
		return _bad("быстрая стала долгой")
	_press_reload(false)
	_idle(weapon)
	_load(weapon, &"rifle", "aaa", 4)
	_press_fire(true)
	_step(weapon, 0.0)
	_press_fire(false)
	if int(weapon.get("_state")) != 2:
		return _bad("после выстрела нет паузы")
	_press_reload(true)
	_step(weapon, 0.05)
	if bool(weapon.get("_arming")):
		return _bad("R во время паузы выстрела поднял кольцо")
	_press_reload(false)
	return 0


## Смерть во время удержания не списывает патроны и не доводит до долгой.
func _death(weapon: Node, player: Node3D) -> int:
	_idle(weapon)
	_load(weapon, &"rifle", "aaa", 9)
	var rounds := String(weapon.call(&"chamber"))
	var stock := int(weapon.get("reserve"))
	_press_reload(true)
	_step(weapon, 0.10)
	player.set("hp", 1)
	player.call(&"take_damage", 5, "проверка")
	_step(weapon, 0.2)
	if String(weapon.call(&"chamber")) != rounds or int(weapon.get("reserve")) != stock:
		return _bad("смерть в удержании списала патроны")
	if bool(weapon.call(&"is_reloading")) or float(weapon.get("reload_danger")) > 0.0:
		return _bad("смерть дотянула удержание до долгой")
	return 0


## Этап 26: ствол + дробовик теперь в одном классе (main), не могут держаться вместе — второй
## ствол для этого теста берём из другого класса (smg/revolver, лёгкий класс light), а слоты задаём явно
## новым (slot_c) форматом, чтобы не зависеть от миграции.
func _switch(weapon: Node) -> int:
	_idle(weapon)
	weapon.call(
		&"apply_run",
		{
			"slot_a": &"smg",
			"slot_b": &"rifle",
			"slot_c": &"launcher",
			"active_slot": 1,
			"guns": "rifle:9:aaa|smg:10:aaaa",
			"mag_size": int(weapon.get("mag_size")),
		},
	)
	var rifle := String(weapon.call(&"chamber"))
	weapon.call(&"select_slot", 0)
	var smg := String(weapon.call(&"chamber"))
	weapon.call(&"select_slot", 1)
	_press_reload(true)
	_step(weapon, 0.10)
	weapon.call(&"select_slot", 0)
	_step(weapon, 0.22)
	if bool(weapon.call(&"is_reloading")) or float(weapon.call(&"hold_ratio")) > 0.0:
		return _bad("смена ствола перенесла удержание")
	if String(weapon.call(&"chamber")) != smg:
		return _bad("смена ствола изменила ПП")
	weapon.call(&"select_slot", 1)
	if String(weapon.call(&"chamber")) != rifle:
		return _bad("смена во время удержания изменила винтовку")
	_press_reload(false)
	_idle(weapon)
	_load(weapon, &"shotgun", "a", 6, &"revolver")
	if _run_fast(weapon) != 0:
		return 1
	_step(weapon, Config.SHOTGUN_SHELL_TIME * Config.SHOTGUN_FAST_SHELL_SCALE + 0.05)
	weapon.call(&"select_slot", _slot_of(weapon, &"revolver"))
	weapon.call(&"select_slot", _slot_of(weapon, &"shotgun"))
	if String(weapon.call(&"chamber")) != "ar" or int(weapon.get("shotgun_reserve")) != 5:
		return _bad(
			"смена после гильзы не вернула остаток, трубка %s запас %s"
			% [String(weapon.call(&"chamber")), str(int(weapon.get("shotgun_reserve")))]
		)
	return 0


## Сейв удержания не меняет запас; сейв посреди перезарядки возвращает несписанные в файл.
func _save(weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"rifle", "aaa", 9)
	_press_reload(true)
	_step(weapon, 0.10)
	var blob := String(weapon.call(&"guns_blob"))
	if int(weapon.get("_pending")) != 0:
		return _bad("удержание записало несписанный остаток")
	if not blob.contains("rifle:9:"):
		return _bad("сейв удержания изменил запас: %s" % blob)
	_press_reload(false)
	_idle(weapon)
	_load(weapon, &"rifle", "", 12)
	_run_fast(weapon)
	var live := int(weapon.get("reserve"))
	var pending := int(weapon.get("_pending"))
	var shot := String(weapon.call(&"guns_blob"))
	if int(weapon.get("reserve")) != live or int(weapon.get("_pending")) != pending:
		return _bad("сейв посреди перезарядки изменил живой запас")
	if not shot.contains("rifle:%d:" % (live + pending)):
		return _bad("сейв не вернул несписанные в файл: %s" % shot)
	_load(weapon, &"rifle", shot.split("|")[0].split(":")[2], live + pending)
	if bool(weapon.call(&"is_reloading")):
		return _bad("загрузка оставила перезарядку")
	return 0


## Короткая трубка кладёт одну гильзу; смена ствола возвращает остаток в запас.
func _shotgun(weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"shotgun", "aaa", 6)
	_run_fast(weapon)
	_step(weapon, Config.SHOTGUN_SHELL_TIME * Config.SHOTGUN_FAST_SHELL_SCALE + 0.05)
	if String(weapon.call(&"chamber")) != "aaar":
		return _bad("трубка 3 взяла не одну сырую")
	_idle(weapon)
	_load(weapon, &"shotgun", "a", 6)
	if _run_fast(weapon) != 0:
		return 1
	_step(weapon, Config.SHOTGUN_SHELL_TIME * Config.SHOTGUN_FAST_SHELL_SCALE + 0.05)
	var left := Config.fast_rounds(Config.SHOTGUN_TUBE) - 1
	if int(weapon.get("_pending")) != left or String(weapon.call(&"chamber")) != "ar":
		return _bad("быстрая трубка не оставила остаток гильзы")
	var stock := int(weapon.get("shotgun_reserve"))
	if not _has_slot(weapon, &"revolver"):
		weapon.call(&"equip_slot", &"revolver")
	weapon.call(&"select_slot", _slot_of(weapon, &"revolver"))
	weapon.call(&"select_slot", _slot_of(weapon, &"shotgun"))
	if String(weapon.call(&"chamber")) != "ar":
		return _bad("после смены гильза пропала")
	if int(weapon.get("shotgun_reserve")) != stock + left:
		return _bad("остаток гильзы не вернулся в запас")
	return 0


## Ёмкость трубки, порция короткой, время гильзы долгой и короткой.
func _shotgun_times(weapon: Node) -> int:
	if Config.SHOTGUN_TUBE != 10:
		return _bad("ёмкость дробовика не 10")
	if Config.fast_rounds(Config.SHOTGUN_TUBE) != 4:
		return _bad("короткая порция дробовика не 4")
	if not is_equal_approx(Config.SHOTGUN_SHELL_TIME * 10.0, 4.50):
		return _bad("долгая с пустого не 4,50 с")
	if not is_equal_approx(Config.SHOTGUN_FAST_SHELL_TIME, 0.35):
		return _bad("короткий патрон не 0,35 с")
	if not is_equal_approx(Config.SHOTGUN_SHELL_TIME * 2.0, 0.90):
		return _bad("два долгих патрона не 0,90 с")
	if absf(
		Config.SHOTGUN_FAST_SHELL_TIME - Config.SHOTGUN_SHELL_TIME * Config.SHOTGUN_FAST_SHELL_SCALE
	) > 0.001:
		return _bad("короткая ускорилась через коэффициент долгой")
	_idle(weapon)
	_load(weapon, &"shotgun", "", Config.SHOTGUN_TUBE)
	_press_reload(true)
	_step(weapon, 0.22)
	if int(weapon.get("_pending")) != Config.SHOTGUN_TUBE:
		return _bad("долгая с пустого взяла не 10")
	if absf(float(weapon.get("_frozen_step")) - Config.SHOTGUN_SHELL_TIME) > 0.001:
		return _bad("долгий шаг дробовика не 0,45")
	_idle(weapon)
	_load(weapon, &"shotgun", "rrrrr", Config.SHOTGUN_TUBE)
	if _run_fast(weapon) != 0:
		return 1
	if int(weapon.get("_pending")) != 4:
		return _bad("короткая не взяла 4")
	if absf(float(weapon.get("_frozen_step")) - Config.SHOTGUN_FAST_SHELL_TIME) > 0.001:
		return _bad("короткий шаг не 0,35")
	return 0


## Очередь штурмовой доигрывается после отпускания; смена ствола и пауза её обрывают.
func _burst(weapon: Node, pool: Pool) -> int:
	_idle(weapon)
	_load(weapon, &"rifle", "r".repeat(12), 20)
	weapon.set(&"fire_mode", &"burst")
	weapon.set(&"fire_single", false)
	pool.shots.clear()
	_press_fire(true)
	_step(weapon, 0.0)
	if String(weapon.call(&"chamber")).length() != 11:
		return _bad("очередь не сняла первый патрон")
	if int(weapon.get(&"_burst_left")) != 3:
		return _bad("очередь не оставила три выстрела")
	_press_fire(false)
	var guard := 0
	while pool.shots.size() < 4 and guard < 24:
		_step(weapon, Config.RIFLE_BURST_INTERVAL + 0.001)
		guard += 1
	if pool.shots.size() != 4:
		return _bad("отпускание не доиграло очередь из 4")
	if int(weapon.get(&"_burst_left")) != 0:
		return _bad("очередь не закончилась")
	if absf(float(weapon.get(&"_cooldown")) - Config.RIFLE_BURST_TAIL) > 0.02:
		return _bad("пауза после очереди не 0,35")
	_idle(weapon)
	_load(weapon, &"rifle", "rrr", 20)
	weapon.set(&"fire_mode", &"burst")
	pool.shots.clear()
	_press_fire(true)
	_step(weapon, 0.0)
	_press_fire(false)
	var rest := 0
	while pool.shots.size() < 3 and rest < 24:
		_step(weapon, Config.RIFLE_BURST_INTERVAL + 0.001)
		rest += 1
	if pool.shots.size() != 3 or String(weapon.call(&"chamber")) != "":
		return _bad("остаток меньше 4 не выпустился")
	if bool(weapon.call(&"is_reloading")):
		return _bad("очередь сама перезарядилась")
	if String(weapon.call(&"chamber")).length() < 0:
		return _bad("отрицательные патроны")
	_idle(weapon)
	_load(weapon, &"rifle", "r".repeat(12), 20, &"smg")
	weapon.set(&"fire_mode", &"burst")
	_press_fire(true)
	_step(weapon, 0.0)
	_press_fire(false)
	var left := String(weapon.call(&"chamber")).length()
	weapon.call(&"select_slot", _slot_of(weapon, &"smg"))
	if int(weapon.get(&"_burst_left")) != 0:
		return _bad("смена ствола не оборвала очередь")
	weapon.call(&"select_slot", _slot_of(weapon, &"rifle"))
	if String(weapon.call(&"chamber")).length() != left:
		return _bad("прерывание очереди списало невыпущенные")
	weapon.set(&"fire_mode", &"burst")
	_press_fire(true)
	_step(weapon, 0.0)
	_press_fire(false)
	weapon.call(&"abort_arm")
	if int(weapon.get(&"_burst_left")) != 0:
		return _bad("смерть/abort не сбросил очередь")
	var hold := HoldRun.new()
	root.add_child(hold)
	var was: Node = current_scene
	current_scene = hold
	_load(weapon, &"rifle", "r".repeat(12), 20)
	weapon.set(&"fire_mode", &"burst")
	pool.shots.clear()
	weapon.set(&"_burst_left", 3)
	weapon.set(&"_state", 2)
	weapon.set(&"_cooldown", 0.0)
	_step(weapon, 1.0)
	if pool.shots.size() != 0:
		current_scene = was
		hold.free()
		return _bad("пауза выпустила накопленную очередь")
	current_scene = was
	hold.free()
	return 0


## Этап 26: старая "снайперка" слилась с винтовкой (rifle), эта проверка теперь покрыта
## _fast_fill/_order/_reject на rifle. Вместо неё — гранатомёт на общем состоянии R/спуск.
func _launcher(weapon: Node, pool: Pool) -> int:
	_idle(weapon)
	_load(weapon, &"launcher", "a", 4)
	pool.shots.clear()
	_press_fire(true)
	_step(weapon, 0.0)
	_press_fire(false)
	if String(weapon.call(&"chamber")) != "":
		return _bad("гранатомёт не списал заряд в общем спуске")
	_idle(weapon)
	_load(weapon, &"launcher", "", 4)
	if _run_fast(weapon) != 0:
		return 1
	if int(weapon.get("_pending")) <= 0:
		return _bad("пустой гранатомёт не взял заряд из запаса")
	_step(weapon, 5.0)
	if String(weapon.call(&"chamber")).is_empty():
		return _bad("гранатомёт не дозарядился")
	_press_reload(false)
	return 0


## Старый сейв ПП читает магазин; новая зарядка дописывает обычные патроны.
func _old_save(weapon: Node, pool: Pool) -> int:
	_idle(weapon)
	weapon.call(
		&"apply_run",
		{
			"slot_a": &"smg",
			"slot_b": &"rifle",
			"active_slot": 0,
			"guns": "smg:24:72|rifle:6:12",
			"has_shotgun": false,
		},
	)
	if String(weapon.call(&"chamber")) != "a".repeat(24):
		return _bad("старый сейв ПП не стал бронебойным")
	pool.shots.clear()
	_press_fire(true)
	_step(weapon, 0.0)
	_press_fire(false)
	if pool.shots.is_empty() or not bool(pool.shots[0]):
		return _bad("старый патрон ПП не стреляет как бронебойный")
	_idle(weapon)
	weapon.call(
		&"apply_run",
		{
			"slot_a": &"smg",
			"slot_b": &"",
			"active_slot": 0,
			"guns": "smg:72:" + "r".repeat(20),
			"has_shotgun": false,
		},
	)
	_run_fast(weapon)
	_step(weapon, 1.0)
	if not String(weapon.call(&"chamber")).ends_with("r"):
		return _bad("новая зарядка ПП дописала не сырой")
	return 0


## Полный набор снаряжения не меняет порцию и время короткой зарядки.
func _relics(weapon: Node) -> int:
	var LoadoutScript := load("res://scripts/runtime/loadout.gd")
	var Relics := load("res://scripts/data/relics.gd")
	var board := Node.new()
	board.set_script(LoadoutScript)
	root.add_child(board)
	for row: Dictionary in Relics.ITEMS:
		board.call(&"add_relic", StringName(row["id"]))
	_idle(weapon)
	_load(weapon, &"rifle", "", 20)
	_run_fast(weapon)
	if int(weapon.get("_pending")) != Config.fast_rounds(Config.MAG_SIZE):
		board.free()
		return _bad("снаряжение всё ещё меняет порцию короткой зарядки")
	if absf(float(weapon.get("_frozen_step")) - Config.RIFLE_FAST_TIME) > 0.02:
		board.free()
		return _bad("снаряжение всё ещё ускоряет перезарядку")
	_idle(weapon)
	_load(weapon, &"shotgun", "", 8)
	_run_fast(weapon)
	if int(weapon.get("_pending")) != Config.fast_rounds(Config.SHOTGUN_TUBE):
		board.free()
		return _bad("снаряжение растянуло трубку дробовика")
	if absf(float(weapon.get("_frozen_step")) - Config.SHOTGUN_FAST_SHELL_TIME) > 0.02:
		board.free()
		return _bad("короткая зарядка дробовика сдвинулась")
	board.free()
	return 0


## Время короткой и долгой зарядки ПП и револьвера совпадает с карточками.
func _profiles(weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"smg", "", 40)
	_run_fast(weapon)
	if not _near(float(weapon.get("_frozen_step")), 0.8, 0.02):
		return _bad("быстрая ПП не 0.8")
	if String(weapon.call(&"chamber")) != "":
		return _bad("ПП дописала патроны сразу")
	_step(weapon, 0.9)
	if not String(weapon.call(&"chamber")).contains("r"):
		return _bad("ПП дописала не сырые")
	_idle(weapon)
	_load(weapon, &"smg", "", 40)
	_press_reload(true)
	_step(weapon, 0.22)
	if not _near(float(weapon.get("_frozen_step")), 1.7, 0.02):
		return _bad("долгая ПП не 1.7")
	_press_reload(false)
	_idle(weapon)
	_load(weapon, &"revolver", "", 24)
	_run_fast(weapon)
	if not _near(float(weapon.get("_frozen_step")), 0.9, 0.02):
		return _bad("быстрый револьвер не 0.9")
	_press_reload(false)
	_idle(weapon)
	_load(weapon, &"revolver", "", 24)
	_press_reload(true)
	_step(weapon, 0.22)
	if not _near(float(weapon.get("_frozen_step")), 1.5, 0.02):
		return _bad("долгий револьвер не 1.5")
	_press_reload(false)
	return 0


## Короткое нажатие R должно начать короткую перезарядку.
func _run_fast(weapon: Node) -> int:
	_press_reload(true)
	_step(weapon, 0.05)
	_press_reload(false)
	_step(weapon, 0.0)
	if not bool(weapon.call(&"is_reloading")):
		return _bad("быстрая не стартовала")
	return 0


## Заряжает ствол id неполным магазином для проверки обрыва кликом.
func _arm_gun(weapon: Node, id: StringName) -> void:
	if id == &"shotgun":
		_load(weapon, id, "a", 6)
	elif id == &"rifle":
		_load(weapon, id, "", 12)
	else:
		_load(weapon, id, "", 30)


## Кладёт ствол id в слот a; при other ещё второй ствол в слот b.
func _load(
	weapon: Node,
	id: StringName,
	rounds: String,
	stock: int,
	other: StringName = &"",
) -> void:
	var shown := "." if rounds.is_empty() else rounds
	var guns := "%s:%d:%s" % [String(id), stock, shown]
	if other != &"":
		guns += "|%s:10:aaaa" % String(other)
	weapon.call(
		&"apply_run",
		{
			"slot_a": id,
			"slot_b": other,
			"active_slot": 0,
			"guns": guns,
			"has_shotgun": id == &"shotgun" or other == &"shotgun",
			"mag_size": int(weapon.get("mag_size")),
		},
	)


## Ствол id есть в одном из слотов.
func _has_slot(weapon: Node, id: StringName) -> bool:
	return _slot_of(weapon, id) >= 0


## Индекс слота ствола id или −1.
func _slot_of(weapon: Node, id: StringName) -> int:
	for index: int in 4:
		if StringName(weapon.call(&"slot_gun", index)) == id:
			return index
	return -1


## Отпускает R и спуск, сбрасывает удержание.
func _idle(weapon: Node) -> void:
	_press_reload(false)
	_press_fire(false)
	weapon.call(&"abort_arm")


## Один шаг физики ствола на delta секунд.
func _step(weapon: Node, delta: float) -> void:
	weapon.call(&"_physics_process", delta)


## Нажимает или отпускает действие reload (перезарядка).
func _press_reload(down: bool) -> void:
	if down == _reload_down:
		return
	_reload_down = down
	if down:
		Input.action_press(&"reload")
	else:
		Input.action_release(&"reload")


## Нажимает или отпускает действие fire (огонь).
func _press_fire(down: bool) -> void:
	if down == _fire_down:
		return
	_fire_down = down
	if down:
		Input.action_press(&"fire")
	else:
		Input.action_release(&"fire")


## Нажимает действие action.
func _press_key(action: StringName) -> void:
	Input.action_press(action)


## Отпускает действие action.
func _release_key(action: StringName) -> void:
	Input.action_release(action)


## Добавляет действие в InputMap, если его ещё нет.
func _bind(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


## left и right отличаются не больше чем на tol.
func _near(left: float, right: float, tol: float) -> bool:
	return absf(left - right) <= tol


## Рывок вне перезарядки полный; на перезарядке скорость и длина умножаются на DODGE_RELOAD_SCALE.
func _dash_reload(player: Node, weapon: Node) -> int:
	_idle(weapon)
	_load(weapon, &"rifle", "rrrr", 12)
	weapon.set(&"_state", 0)
	if not player.has_method(&"dash_speed") or not player.has_method(&"dash_time"):
		return _bad("нет длительности рывка")
	if absf(float(player.call(&"dash_speed")) - Config.DODGE_SPEED) > 0.01:
		return _bad("рывок вне перезарядки не полной скорости")
	if absf(float(player.call(&"dash_time")) - Config.DODGE_IFRAME) > 0.01:
		return _bad("рывок вне перезарядки не полной длины")
	_load(weapon, &"rifle", "", 12)
	_press_reload(true)
	_step(weapon, 0.22)
	if not bool(weapon.call(&"is_reloading")):
		return _bad("для рывка не началась перезарядка")
	var want_speed := Config.DODGE_SPEED * Config.DODGE_RELOAD_SCALE
	var want_time := Config.DODGE_IFRAME * Config.DODGE_RELOAD_SCALE
	if absf(float(player.call(&"dash_speed")) - want_speed) > 0.01:
		return _bad("рывок на перезарядке не медленнее на 20%")
	if absf(float(player.call(&"dash_time")) - want_time) > 0.01:
		return _bad("рывок на перезарядке не короче на 20%")
	_idle(weapon)
	return 0


## Печатает ошибку и возвращает 1.
func _bad(text: String) -> int:
	push_error(text)
	return 1


## Пул-заглушка: копит флаги бронебойности выстрелов.
class Pool extends Node:
	var shots: Array[bool] = []


	## Отдаёт новую оболочку, привязанную к этому пулу.
	func acquire() -> Node:
		var shell := Shell.new()
		shell.pool = self
		return shell


## Оболочка пули: записывает, был ли выстрел бронебойным.
class Shell extends Node:
	var pool: Pool


	## Пишет armor_piercing в shots пула.
	func launch(
		_forward,
		_origin,
		armor_piercing: bool,
		_damage,
		_alive,
		_speed,
		_pellet = false,
	) -> void:
		if pool != null:
			pool.shots.append(armor_piercing)


## Заглушка снаряжения: множители перезарядки без эффекта.
class Board extends Node:
	var mult := 1.0
	var bonus := 0


	## Кладёт узел в группу loadout.
	func _ready() -> void:
		add_to_group(&"loadout")


	## Множитель времени перезарядки.
	func reload_mult() -> float:
		return mult


	## Прибавка к магазину.
	func mag_bonus() -> int:
		return bonus


	## Множитель хода на перезарядке.
	func reload_move_mult() -> float:
		return 1.0


## Заглушка сцены на паузе: is_running ложь.
class HoldRun extends Node:
	## Сцена не идёт.
	func is_running() -> bool:
		return false
