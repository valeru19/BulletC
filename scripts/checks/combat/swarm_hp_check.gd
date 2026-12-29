## Собаки: SWARM_HP без множителей объекта и сложности; два попадания ПП на 1 / 5 / 10 м.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, relics.gd, harm.gd, flow.gd, catalog.gd.
## Док: docs/ENEMIES.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает harm.gd (расчёт урона).
const Harm := preload("res://scripts/combat/harm.gd")
## Подключает flow.gd.
const Flow := preload("res://scripts/runtime/flow.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")


## Сверяет здоровье собак, множитель hp_mult_for и урон ПП на трёх дистанциях.
func _init() -> void:
	var bad := 0
	if Config.SWARM_HP != 10:
		push_error("SWARM_HP не 10")
		bad += 1
	if int(Catalog.enemies()[&"swarm"].get("hp", 0)) != 10:
		push_error("карточка swarm не 10")
		bad += 1
	var flow := Node.new()
	flow.set_script(Flow)
	root.add_child(flow)
	for floor_i: int in 3:
		flow.set(&"floor_index", floor_i)
		flow.set(&"difficulty", &"normal")
		if not is_equal_approx(float(flow.call(&"hp_mult_for", "swarm")), 1.0):
			push_error("swarm на объекте %d получил множитель" % floor_i)
			bad += 1
		flow.set(&"difficulty", &"hard")
		if not is_equal_approx(float(flow.call(&"hp_mult_for", "swarm")), 1.0):
			push_error("swarm на повышенной объекта %d получил множитель" % floor_i)
			bad += 1
	var hits: PackedInt32Array = PackedInt32Array()
	for d: float in [1.0, 5.0, 10.0]:
		var one := _smg(d)
		hits.append(one)
		print("SWARM_SMG dist=%.0f hit=%d two=%d hp=%d" % [d, one, one * 2, Config.SWARM_HP])
		if one * 2 < Config.SWARM_HP:
			push_error("два попадания ПП на %.0f м не убивают собаку (%d)" % [d, one])
			bad += 1
	print("SWARM_HP hits=%s bad=%d" % [str(hits), bad])
	if bad > 0:
		quit(1)
		return
	print("SWARM_HP_EXIT 0")
	quit(0)


## Урон одного попадания ПП на distance с падением Harm.falloff.
func _smg(distance: float) -> int:
	var prof: Dictionary = Relics.slot(&"smg")
	var amount := int(prof.get("damage", 6))
	var start := float(prof.get("falloff_start", 5.0))
	var end_at := float(prof.get("falloff_end", 20.0))
	var floor_mult := float(prof.get("falloff_min", 0.45))
	var scaled := float(amount) * Harm.falloff(distance, start, end_at, floor_mult)
	return maxi(1, int(round(scaled)))
