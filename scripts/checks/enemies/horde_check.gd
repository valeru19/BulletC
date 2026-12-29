## Третий объект: 90 тел пачками, не одной толпой. Жетоны — 8 ближних и 7 дальних.
## Проверка, в игру не входит. Читает director.gd, wave_manager.gd, layout.gd.
## Док: docs/DESIGN_BIBLE.md › 7. Масштаб; docs/CODE_GUIDE.md
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает director.gd.
const Director := preload("res://scripts/world/tactics/director.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает wave_manager.gd.
const WavesScript := preload("res://scripts/world/wave_manager.gd")


## Сверяет план третьего объекта: 90 тел пачками, жетоны, старые отладочные вызовы.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _old_debug_calls()
	var rng := RandomNumberGenerator.new()
	rng.seed = 35
	var plan: Array = Director.plan(Layout.ROOM_COMBAT, 2, rng)
	var bodies := 0
	var thick := 0
	for wave: Variant in plan:
		var pack := wave as Array
		bodies += pack.size()
		thick = maxi(thick, pack.size())
	if bodies < int(Config.ROOM_BODIES[2]):
		push_error("этаж 3 собрал %d тел, нужно %d" % [bodies, int(Config.ROOM_BODIES[2])])
		bad += 1
	if thick > Config.THREAT_BASE + 4:
		push_error("пачка толще бюджета: %d" % thick)
		bad += 1
	if not is_equal_approx(Config.WAVE_PERIOD, 8.0):
		push_error("пачка не каждые 8 с")
		bad += 1
	if int(Config.ROOM_LIVE_CAP[0]) != 30:
		push_error("склад живых должен быть 30")
		bad += 1
	if int(Config.ROOM_LIVE_CAP[1]) != 40:
		push_error("цех живых не 40")
		bad += 1
	if int(Config.ROOM_LIVE_CAP[2]) < Config.ROOM_LIVE_CAP_YARD_MIN:
		push_error("двор живых ниже %d" % Config.ROOM_LIVE_CAP_YARD_MIN)
		bad += 1
	if Config.room_live_cap(0, &"normal") != 30:
		push_error("склад room_live_cap не 30")
		bad += 1
	if Config.room_live_cap(1, &"normal") != 40:
		push_error("цех room_live_cap не 40")
		bad += 1
	if Config.room_live_cap(2, &"normal") < Config.ROOM_LIVE_CAP_YARD_MIN:
		push_error("двор room_live_cap не 50")
		bad += 1
	if Config.room_live_cap(0, &"hard") != 30:
		push_error("повышенная склад не 30")
		bad += 1
	if Config.room_live_cap(1, &"hard") != 40:
		push_error("повышенная цех не 40")
		bad += 1
	if Config.room_live_cap(2, &"hard") != 50:
		push_error("повышенная двор не 50")
		bad += 1
	if Config.SIEGE_ALIVE_CAP != 90:
		push_error("осада сменила свой потолок 90")
		bad += 1
	if int(Config.MELEE_TOKENS[2]) != 8 or int(Config.SHOT_TOKENS[2]) != 7:
		push_error("жетоны этажа 3 не 8 и 7")
		bad += 1
	bad += _sim_yard(plan, &"normal")
	bad += _sim_yard(plan, &"hard")
	print("HORDE bodies=%d thick=%d bad=%d" % [bodies, thick, bad])
	if bad > 0:
		push_error("масштаб комнаты разошёлся")
		quit(1)
		return true
	print("HORDE_EXIT 0")
	quit(0)
	return true


## Двор: обычная — не выше потолка; повышенная — 60+ живых без ожидания пачки.
func _sim_yard(plan: Array, difficulty: StringName) -> int:
	var flow := FlowStub.new()
	flow.floor_index = 2
	flow.difficulty = difficulty
	root.add_child(flow)
	var waves := Node.new()
	waves.set_script(WavesScript)
	root.add_child(waves)
	waves.set_physics_process(false)
	waves.call(&"fight_waves", plan.duplicate(true), [Vector3.ZERO])
	var cap := Config.room_live_cap(2, difficulty)
	var peak := 0
	var spawned := 0
	var steps := 0
	var cleared := false
	while steps < 8000:
		steps += 1
		waves.call(&"_physics_process", 0.2)
		var live := 0
		var bodies: Array = get_nodes_in_group(&"enemies")
		for node: Node in bodies:
			if node != null and is_instance_valid(node) and int(node.get(&"hp")) > 0:
				live += 1
		peak = maxi(peak, live)
		if cap > 0 and live > cap:
			push_error("двор %s живых %d выше потолка %d" % [String(difficulty), live, cap])
			_free_sim(waves, flow)
			return 1
		var draining := (
			int(waves.get(&"_pending_waves").size()) == 0
			and int(waves.get(&"_queue").size()) == 0
		)
		if live > 0 and ((cap > 0 and live >= cap) or draining):
			var victim: Node = null
			for node: Node in bodies:
				if node != null and is_instance_valid(node) and int(node.get(&"hp")) > 0:
					victim = node
					break
			if victim != null:
				spawned += 1
				victim.set(&"hp", 0)
				victim.free()
				waves.call(&"enemy_died")
		if draining and live <= 1 and int(waves.get(&"_queue").size()) == 0:
			if live == 0:
				cleared = true
				break
	var left := get_nodes_in_group(&"enemies").size()
	var pending := int(waves.get(&"_pending_waves").size())
	var queued := int(waves.get(&"_queue").size())
	print(
		(
			"HORDE_LIVE difficulty=%s peak=%d cap=%d spawned=%d pending=%d queued=%d "
			+ "left=%d cleared=%s"
		)
		% [String(difficulty), peak, cap, spawned, pending, queued, left, str(cleared)]
	)
	var want := 0
	for wave: Variant in plan:
		want += (wave as Array).size()
	_free_sim(waves, flow)
	if spawned < want:
		push_error("двор %s выпустил %d из %d" % [String(difficulty), spawned, want])
		return 1
	if difficulty == &"normal" and peak > cap and cap > 0:
		push_error("обычный двор peak %d выше %d" % [peak, cap])
		return 1
	if difficulty == &"hard" and cap > 0 and peak > cap:
		push_error("повышенный двор peak %d выше %d" % [peak, cap])
		return 1
	if not cleared:
		push_error("двор %s не завершился штатно" % String(difficulty))
		return 1
	return 0


## Ищет в scripts/ старые отладочные вызовы вне папки проверок.
func _old_debug_calls() -> int:
	var needles := PackedStringArray([
		"has_method(&\"_start_stress\")",
		"has_method(&\"_debug_text\")",
		"has_method(&\"_drain_stress\")",
		"has_method(&\"_preview_arena\")",
	])
	var hits := _scan_dir("res://scripts", needles)
	if hits > 0:
		push_error("старый адрес отладки: %d" % hits)
		return 1
	return 0


## Считает вхождения строк в файлах .gd каталога.
func _scan_dir(path: String, needles: PackedStringArray) -> int:
	var hits := 0
	var dir := DirAccess.open(path)
	if dir == null:
		return 0
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var child := path.path_join(name)
		if dir.current_is_dir():
			if name != "checks":
				hits += _scan_dir(child, needles)
		elif name.ends_with(".gd"):
			var body := FileAccess.get_file_as_string(child)
			for needle: String in needles:
				if body.contains(needle):
					hits += 1
		name = dir.get_next()
	return hits


## Снимает тела, волны и поток после прогона.
func _free_sim(waves: Node, flow: Node) -> void:
	for node in get_nodes_in_group(&"enemies"):
		node.free()
	if waves != null:
		waves.free()
	if flow != null:
		flow.free()


class FlowStub extends Node:
	var floor_index: int = 2
	var difficulty: StringName = &"normal"


	## Кладёт заглушку потока в группу flow.
	func _init() -> void:
		add_to_group(&"flow")


	## Множитель здоровья заглушки всегда 1.
	func hp_mult_for(_kind: String) -> float:
		return 1.0
