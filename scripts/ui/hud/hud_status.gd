## Батарея фонаря и полоса командира.
## Вызывает hud.gd из своего кадра. Ссылка на панели боя — аргумент v.
## Док: docs/IMPLEMENTED.md › Оружие
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")


## Процент и полоска батареи фонаря только в ночном сценарии.
func paint_battery(v: Node, night: Node, bat: int) -> void:
	var on: bool = night != null and bool(night.call(&"active"))
	if v.battery_label != null:
		v.battery_label.visible = on
		if on:
			v.battery_label.text = "Батарея %d%%" % bat
	if v.battery_bar != null:
		v.battery_bar.visible = on
		if on:
			v.battery_bar.value = clampf(float(bat) / 100.0, 0.0, 1.0)


## Показывает полоску босса, если он на сцене.
func show_boss_bar(v: Node) -> void:
	var alive: Node = boss_node(v)
	if v.boss_label != null:
		v.boss_label.visible = alive != null
	if v.boss_bar != null:
		v.boss_bar.visible = alive != null
	if alive == null:
		return
	var cap: int = maxi(1, int(alive.get(&"_max_hp")))
	v.boss_bar.max_value = cap
	v.boss_bar.value = int(alive.get(&"hp"))
	v.boss_label.text = "%s   %d / %d   фаза %d" % [
		String(alive.get(&"title")),
		int(alive.get(&"hp")),
		cap,
		int(alive.get(&"phase")),
	]


## Тело босса.
func boss_node(v: Node) -> Node:
	if v.boss != null and is_instance_valid(v.boss) and int(v.boss.get(&"hp")) > 0:
		return v.boss
	v.boss = null
	v.boss_scan -= v.get_process_delta_time()
	if v.boss_scan > 0.0:
		return null
	v.boss_scan = 0.5
	for node: Node in v.get_tree().get_nodes_in_group(&"bosses"):
		if int(node.get(&"hp")) > 0:
			v.boss = node
			return v.boss
	return null
