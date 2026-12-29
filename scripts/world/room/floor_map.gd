## Карта одного объекта: слои помещений слева направо и путь до командира объекта.
## Зовут layout.gd (вход для кода). extends RefCounted. Сетку комнаты не строит — это arena_stamp.gd.
## Док: docs/IMPLEMENTED.md

extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Тип узла карты: обычная зачистка. Ниже — элита, снабжение, ящик, тайник, медпункт, командиры.
const ROOM_COMBAT := &"combat"

## Тип узла карты: усиленная зачистка.
const ROOM_ELITE := &"elite"

## Тип узла карты: пункт снабжения.
const ROOM_SHOP := &"shop"

## Тип узла карты: ящик снабжения.
const ROOM_CHEST := &"chest"

## Тип узла карты: тайник.
const ROOM_CACHE := &"cache"

## Тип узла карты: медпункт.
const ROOM_REST := &"rest"

## Тип узла карты: командир группы.
const ROOM_MINIBOSS := &"miniboss"

## Тип узла карты: командир объекта.
const ROOM_BOSS := &"boss"

## Сколько помещений в каждом слое объекта. Один из шаблонов выбирается случайно.
const _PATTERNS: Array = [
	[1, 2, 2, 1, 1, 1],
	[1, 2, 1, 2, 1, 1, 1],
	[1, 2, 2, 2, 1, 1, 1],
	[1, 3, 2, 1, 1, 1],
	[1, 2, 3, 2, 1, 1],
]


## Три объекта: на каждом слои помещений слева направо и босс в конце.
static func make_map(rng: RandomNumberGenerator) -> Dictionary:
	var floors: Array = []
	for biome: int in Config.MAP_FLOOR_COUNT:
		floors.append(_floor(rng, biome))
	return { "floors": floors }


## Из первой помещения можно дойти до каждой, и последняя — босс.
static func map_reaches_boss(map: Dictionary) -> bool:
	for floor_row: Dictionary in map["floors"]:
		var nodes: Array = floor_row["nodes"]
		if nodes.is_empty():
			return false
		var seen: Dictionary = { 0: true }
		var queue: Array[int] = [0]
		while not queue.is_empty():
			var current: int = queue.pop_front()
			for nxt: int in nodes[current]["next"]:
				if seen.has(nxt):
					continue
				seen[nxt] = true
				queue.append(nxt)
		if seen.size() != nodes.size():
			return false
		if StringName(nodes.back()["type"]) != ROOM_BOSS:
			return false
		for index: int in nodes.size() - 1:
			if (nodes[index]["next"] as Array).is_empty():
				return false
	return true


## В этой помещении есть бой: обычная, элита, мини-босс или босс.
static func fights(room_type: StringName) -> bool:
	return (
		room_type == ROOM_COMBAT or room_type == ROOM_ELITE
		or room_type == ROOM_MINIBOSS or room_type == ROOM_BOSS
	)


## Подпись помещения.
static func room_title(room_type: StringName, hidden: bool) -> String:
	if hidden:
		return "?"
	match room_type:
		ROOM_COMBAT:
			return "Зачистка"
		ROOM_ELITE:
			return "Усиленная зачистка"
		ROOM_SHOP:
			return "Пункт снабжения"
		ROOM_CHEST:
			return "Ящик снабжения"
		ROOM_CACHE:
			return "Тайник"
		ROOM_REST:
			return "Медпункт"
		ROOM_MINIBOSS:
			return "Командир группы"
		ROOM_BOSS:
			return "Командир объекта"
	return "Помещение"


## Один объект: слои, связи и тип каждой помещения.
static func _floor(rng: RandomNumberGenerator, biome: int) -> Dictionary:
	var pattern: Array = _PATTERNS[rng.randi() % _PATTERNS.size()]
	var nodes: Array = []
	var layers: Array = []
	for layer_index: int in pattern.size():
		var layer: Array[int] = []
		for _slot: int in int(pattern[layer_index]):
			layer.append(nodes.size())
			nodes.append({ "layer": layer_index, "type": ROOM_COMBAT, "next": [], "hidden": false })
		layers.append(layer)
	for layer_index: int in layers.size() - 1:
		var left: Array = layers[layer_index]
		var right: Array = layers[layer_index + 1]
		if right.size() == 1:
			for node_index: int in left:
				nodes[node_index]["next"].append(int(right[0]))
		elif left.size() == 1:
			nodes[int(left[0])]["next"] = right.duplicate()
		else:
			for index: int in left.size():
				var dest: int = mini(index, right.size() - 1)
				nodes[int(left[index])]["next"] = [int(right[dest])]
			for index: int in right.size():
				var parent: int = mini(index, left.size() - 1)
				var nxt: Array = nodes[int(left[parent])]["next"]
				if not nxt.has(int(right[index])):
					nxt.append(int(right[index]))
			if rng.randf() < 0.5 and right.size() >= 2:
				var cross: Array = nodes[int(left[0])]["next"]
				var far := int(right[right.size() - 1])
				if not cross.has(far):
					cross.append(far)
	var last := nodes.size() - 1
	nodes[0]["type"] = ROOM_COMBAT
	nodes[last]["type"] = ROOM_BOSS
	nodes[last - 1]["type"] = ROOM_REST if rng.randf() < 0.5 else ROOM_SHOP
	for index: int in nodes.size():
		if index == 0 or index >= last - 1:
			continue
		var layer: int = int(nodes[index]["layer"])
		nodes[index]["type"] = _roll_type(rng, layer)
		nodes[index]["hidden"] = false
	_mark_hazard_rooms(rng, nodes)
	_ensure_shop(nodes)
	return { "biome": biome, "name": Config.BIOME_NAMES[biome], "nodes": nodes }


## Обычное боевое помещение: Зачистка или Усиленная зачистка.
static func ordinary_fight(room_type: StringName) -> bool:
	return room_type == ROOM_COMBAT or room_type == ROOM_ELITE


## Часть обычных боёв получает флаг опасной зоны, и хотя бы одно на любом пути до командира.
static func _mark_hazard_rooms(rng: RandomNumberGenerator, nodes: Array) -> void:
	var ordinary: Array[int] = []
	for i: int in nodes.size():
		nodes[i]["want_hazard"] = false
		if ordinary_fight(StringName(nodes[i]["type"])):
			ordinary.append(i)
	if ordinary.is_empty():
		return
	var paths := _floor_paths(nodes)
	var marked: Dictionary = { }
	while true:
		var need: Array = []
		for path: Array in paths:
			var covered := false
			for idx: Variant in path:
				if marked.has(int(idx)):
					covered = true
					break
			if not covered:
				need.append(path)
		if need.is_empty():
			break
		var cand: Array[int] = []
		var seen: Dictionary = { }
		for path: Array in need:
			for idx: Variant in path:
				var i := int(idx)
				if ordinary.has(i) and not marked.has(i) and not seen.has(i):
					seen[i] = true
					cand.append(i)
		if cand.is_empty():
			break
		marked[cand[rng.randi() % cand.size()]] = true
	var want := maxi(1, int(round(float(ordinary.size()) * Config.HAZARD_ZONE_SHARE)))
	var left: Array[int] = []
	for i: int in ordinary:
		if not marked.has(i):
			left.append(i)
	while marked.size() < want and not left.is_empty():
		var pick := rng.randi() % left.size()
		marked[left[pick]] = true
		left.remove_at(pick)
	for i: Variant in marked.keys():
		nodes[int(i)]["want_hazard"] = true


## Все простые пути от старта до командира объекта.
static func _floor_paths(nodes: Array) -> Array:
	var last := nodes.size() - 1
	var out: Array = []
	var stack: Array = [[0]]
	while not stack.is_empty():
		var path: Array = stack.pop_back()
		var cur := int(path.back())
		if cur == last:
			out.append(path)
			continue
		for nxt: Variant in nodes[cur]["next"]:
			var i := int(nxt)
			if path.has(i):
				continue
			var copy: Array = path.duplicate()
			copy.append(i)
			stack.append(copy)
	return out


## На объекте должен быть пункт снабжения. Нет — ставится перед командиром объекта.
static func _ensure_shop(nodes: Array) -> void:
	for node: Dictionary in nodes:
		if StringName(node.get("type", &"")) == ROOM_SHOP:
			return
	if nodes.size() < 2:
		return
	nodes[nodes.size() - 2]["type"] = ROOM_SHOP


## Случайный тип помещения. Ближние слои проще, дальние чаще с элитой и тайником.
static func _roll_type(rng: RandomNumberGenerator, layer: int) -> StringName:
	var roll := rng.randi() % 10
	if layer <= 1:
		if roll < 5:
			return ROOM_COMBAT
		if roll < 8:
			return ROOM_CHEST
		return ROOM_ELITE
	if roll < 4:
		return ROOM_COMBAT
	if roll < 7:
		return ROOM_ELITE
	if roll < 8:
		return ROOM_CHEST
	if roll < 9:
		return ROOM_CACHE
	return ROOM_MINIBOSS
