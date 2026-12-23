## Батарея фонаря и полоса командира.
## Вызывает владелец из своего тика. Ссылка на HUD — аргумент v.
## Док: docs/IMPLEMENTED.md › Оружие
extends RefCounted

const Config := preload("res://scripts/data/config.gd")


## Процент и полоска батареи фонаря только в ночном сценарии.
func paint_battery(v: Node, night: Node, bat: int) -> void:
	var on: bool = night != null and bool(night.call(&"active"))
	if v._battery_label != null:
		v._battery_label.visible = on
		if on:
			v._battery_label.text = "Батарея %d%%" % bat
	if v._battery_bar != null:
		v._battery_bar.visible = on
		if on:
			v._battery_bar.value = clampf(float(bat) / 100.0, 0.0, 1.0)


## Показывает полоску босса, если он на сцене.
func show_boss_bar(v: Node) -> void:
	var alive: Node = boss_node(v)
	if v._boss_label != null:
		v._boss_label.visible = alive != null
	if v._boss_bar != null:
		v._boss_bar.visible = alive != null
	if alive == null:
		return
	var cap: int = maxi(1, int(alive.get(&"_max_hp")))
	v._boss_bar.max_value = cap
	v._boss_bar.value = int(alive.get(&"hp"))
	v._boss_label.text = "%s   %d / %d   фаза %d" % [
		String(alive.get(&"title")),
		int(alive.get(&"hp")),
		cap,
		int(alive.get(&"phase")),
	]


## Тело босса.
func boss_node(v: Node) -> Node:
	if v._boss != null and is_instance_valid(v._boss) and int(v._boss.get(&"hp")) > 0:
		return v._boss
	v._boss = null
	v._boss_scan -= v.get_process_delta_time()
	if v._boss_scan > 0.0:
		return null
	v._boss_scan = 0.5
	for node: Node in v.get_tree().get_nodes_in_group(&"bosses"):
		if int(node.get(&"hp")) > 0:
			v._boss = node
			return v._boss
	return null
