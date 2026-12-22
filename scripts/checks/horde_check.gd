## Комната третьего этажа — 90 тел пачками, не одной толпой. Жетоны этажа — 8 и 7.
## Потолок живых двора, все 90 всё равно выходят. Док: docs/DESIGN_BIBLE.md › 7. Масштаб.
## Проверка, в игру не входит. Путеводитель: docs/CODE_GUIDE.md.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Director := preload("res://scripts/world/director.gd")
const Layout := preload("res://scripts/world/layout.gd")
const WavesScript := preload("res://scripts/world/wave_manager.gd")


func _process(_delta: float) -> bool:
	var bad := 0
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
	if int(Config.ROOM_LIVE_CAP[0]) != 0:
		push_error("склад живых должен быть без потолка")
		bad += 1
	if int(Config.ROOM_LIVE_CAP[1]) != 40:
		push_error("цех живых не 40")
		bad += 1
	if int(Config.ROOM_LIVE_CAP[2]) < Config.ROOM_LIVE_CAP_YARD_MIN:
		push_error("двор живых ниже %d" % Config.ROOM_LIVE_CAP_YARD_MIN)
		bad += 1
	if Config.room_live_cap(0, &"normal") != 0:
		push_error("склад room_live_cap не 0")
		bad += 1
	if Config.room_live_cap(1, &"normal") != 40:
		push_error("цех room_live_cap не 40")
		bad += 1
	if Config.room_live_cap(2, &"normal") < Config.ROOM_LIVE_CAP_YARD_MIN:
		push_error("двор room_live_cap не 50")
		bad += 1
	if Config.room_live_cap(0, &"hard") != 0:
		push_error("повышенная склад не сняла потолок")
		bad += 1
	if Config.room_live_cap(1, &"hard") != 0:
		push_error("повышенная цех не сняла потолок")
		bad += 1
	if Config.room_live_cap(2, &"hard") != 0:
		push_error("повышенная двор не сняла потолок")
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
		var hold_hard := difficulty == &"hard" and peak < 60 and not draining
		if live > 0 and not hold_hard and ((cap > 0 and live >= cap) or draining):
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
	if difficulty == &"hard" and peak < 60:
		push_error("повышенный двор peak %d ниже 60" % peak)
		return 1
	if not cleared:
		push_error("двор %s не завершился штатно" % String(difficulty))
		return 1
	return 0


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


	func _init() -> void:
		add_to_group(&"flow")


	func hp_mult_for(_kind: String) -> float:
		return 1.0
