## Карта этажа: слои комнат слева направо и тип каждой комнаты.
## Док: docs/IMPLEMENTED.md › Мир и состояния

extends RefCounted

const Config := preload("res://scripts/data/config.gd")

const ROOM_COMBAT := &"combat"

const ROOM_ELITE := &"elite"

const ROOM_SHOP := &"shop"

const ROOM_CHEST := &"chest"

const ROOM_ALTAR := &"altar"

const ROOM_EVENT := &"event"

const ROOM_REST := &"rest"

const ROOM_MINIBOSS := &"miniboss"

const ROOM_BOSS := &"boss"

const _PATTERNS: Array = [
	[1, 2, 2, 1, 1, 1],
	[1, 2, 1, 2, 1, 1, 1],
	[1, 2, 2, 2, 1, 1, 1],
	[1, 3, 2, 1, 1, 1],
	[1, 2, 3, 2, 1, 1],
]

## Три этажа: на каждом слои комнат слева направо и босс в конце.
static func make_map(rng: RandomNumberGenerator) -> Dictionary:
	var floors: Array = []
	for biome: int in Config.MAP_FLOOR_COUNT:
		floors.append(_floor(rng, biome))
	return {"floors": floors}

## Из первой комнаты можно дойти до каждой, и последняя — босс.
static func map_reaches_boss(map: Dictionary) -> bool:
	for floor_row: Dictionary in map["floors"]:
		var nodes: Array = floor_row["nodes"]
		if nodes.is_empty():
			return false
		var seen: Dictionary = {0: true}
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

## В этой комнате есть бой: обычная, элита, мини-босс или босс.
static func fights(room_type: StringName) -> bool:
	return (
		room_type == ROOM_COMBAT
		or room_type == ROOM_ELITE
		or room_type == ROOM_MINIBOSS
		or room_type == ROOM_BOSS
	)

## Подпись комнаты. Скрытое событие показывает вопрос.
static func room_title(room_type: StringName, hidden: bool) -> String:
	if hidden:
		return "?"
	match room_type:
		ROOM_COMBAT:
			return "Бой"
		ROOM_ELITE:
			return "Элита"
		ROOM_SHOP:
			return "Лавка"
		ROOM_CHEST:
			return "Сундук"
		ROOM_ALTAR:
			return "Алтарь"
		ROOM_EVENT:
			return "Событие"
		ROOM_REST:
			return "Привал"
		ROOM_MINIBOSS:
			return "Мини-босс"
		ROOM_BOSS:
			return "Босс"
	return "Комната"

## Один этаж: слои, связи и тип каждой комнаты.
static func _floor(rng: RandomNumberGenerator, biome: int) -> Dictionary:
	var pattern: Array = _PATTERNS[rng.randi() % _PATTERNS.size()]
	var nodes: Array = []
	var layers: Array = []
	for layer_index: int in pattern.size():
		var layer: Array[int] = []
		for _slot: int in int(pattern[layer_index]):
			layer.append(nodes.size())
			nodes.append({
				"layer": layer_index,
				"type": ROOM_COMBAT,
				"next": [],
				"hidden": false,
			})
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
		nodes[index]["hidden"] = nodes[index]["type"] == ROOM_EVENT
	return {
		"biome": biome,
		"name": Config.BIOME_NAMES[biome],
		"nodes": nodes,
	}

## В бесконечном режиме последняя комната этажа снова боевая, кроме каждого третьего.
static func open_endless(map: Dictionary) -> void:
	var floors: Array = map.get("floors", [])
	for index: int in floors.size():
		if posmod(index, Config.MAP_FLOOR_COUNT) == 2:
			continue
		var nodes: Array = floors[index]["nodes"]
		if nodes.is_empty():
			continue
		nodes[nodes.size() - 1]["type"] = ROOM_COMBAT

## Добавляет ещё один этаж в бесконечном режиме.
static func grow(map: Dictionary, rng: RandomNumberGenerator, floor_index: int) -> void:
	var biome := posmod(floor_index, Config.MAP_FLOOR_COUNT)
	var floor := _floor(rng, biome)
	if posmod(floor_index, Config.MAP_FLOOR_COUNT) != 2:
		var nodes: Array = floor["nodes"]
		if not nodes.is_empty():
			nodes[nodes.size() - 1]["type"] = ROOM_COMBAT
	(map["floors"] as Array).append(floor)

## Случайный тип комнаты. Ближние слои проще, дальние чаще с элитой и алтарём.
static func _roll_type(rng: RandomNumberGenerator, layer: int) -> StringName:
	var roll := rng.randi() % 10
	if layer <= 1:
		if roll < 4:
			return ROOM_COMBAT
		if roll < 6:
			return ROOM_CHEST
		if roll < 8:
			return ROOM_EVENT
		return ROOM_ELITE
	if roll < 3:
		return ROOM_COMBAT
	if roll < 5:
		return ROOM_ELITE
	if roll < 6:
		return ROOM_CHEST
	if roll < 7:
		return ROOM_ALTAR
	if roll < 9:
		return ROOM_EVENT
	return ROOM_MINIBOSS
