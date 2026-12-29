## Архетипы помещений: форма, укрытия, опасности и верёвка.
## Генератор комнаты читает таблицы. Осада архетипы не берёт.
## Док: docs/IMPLEMENTED.md › Арены; docs/ARCHETYPES.md
extends Object

## Числа сетки и старых арен.
const Config := preload("res://scripts/data/config.gd")

## Доля чужого элемента объекта в помещении.
const FOREIGN_WEIGHT: float = 0.25
## Черновик архетипов выключен: в бой идут готовые карточки.
const DRAFT: bool = false

## Роли и имена расстановок G3 (стартовые, калибруются).
const ROLE_HINT: Dictionary = {
	## Приёмная склада: роли боя этой карточки.
	&"wh_dock": [&"firefight", &"melee"],
	## Ряды стеллажей: роли боя этой карточки.
	&"wh_maze": [&"melee", &"ambush"],
	## Офис кладовщика: роли боя этой карточки.
	&"wh_office": [&"ambush", &"rest"],
	## Холодильная камера: роли боя этой карточки.
	&"wh_cold": [&"firefight", &"melee"],
	## Производственная линия: роли боя этой карточки.
	&"sh_line": [&"firefight", &"hazard"],
	## Технический коридор: роли боя этой карточки.
	&"sh_hall": [&"ambush", &"melee"],
	## Пультовая: роли боя этой карточки.
	&"sh_booth": [&"firefight", &"ambush"],
	## Склад инструментов: роли боя этой карточки.
	&"sh_tools": [&"melee", &"firefight"],
	## Погрузочная площадка: роли боя этой карточки.
	&"yd_load": [&"firefight", &"hazard"],
	## Территория под стоянкой: роли боя этой карточки.
	&"yd_park": [&"ambush", &"melee"],
	## Ограждённый участок: роли боя этой карточки.
	&"yd_fence": [&"firefight", &"hazard"],
	## Развалины: роли боя этой карточки.
	&"yd_ruin": [&"ambush", &"melee"],
}

## Имена расстановок укрытий по архетипу.
const LAYOUT_NAMES: Dictionary = {
	## Приёмная склада: имена расстановок укрытий.
	&"wh_dock": [&"line", &"split", &"corner", &"cross"],
	## Ряды стеллажей: имена расстановок укрытий.
	&"wh_maze": [&"split", &"flank", &"line", &"cross"],
	## Офис кладовщика: имена расстановок укрытий.
	&"wh_office": [&"corner", &"flank", &"line"],
	## Холодильная камера: имена расстановок укрытий.
	&"wh_cold": [&"line", &"split", &"cross", &"corner"],
	## Производственная линия: имена расстановок укрытий.
	&"sh_line": [&"line", &"split", &"cross", &"corner"],
	## Технический коридор: имена расстановок укрытий.
	&"sh_hall": [&"flank", &"line", &"split"],
	## Пультовая: имена расстановок укрытий.
	&"sh_booth": [&"corner", &"flank", &"split", &"line"],
	## Склад инструментов: имена расстановок укрытий.
	&"sh_tools": [&"split", &"cross", &"line", &"corner"],
	## Погрузочная площадка: имена расстановок укрытий.
	&"yd_load": [&"line", &"corner", &"split", &"cross"],
	## Территория под стоянкой: имена расстановок укрытий.
	&"yd_park": [&"flank", &"split", &"corner", &"line"],
	## Ограждённый участок: имена расстановок укрытий.
	&"yd_fence": [&"cross", &"line", &"corner", &"split"],
	## Развалины: имена расстановок укрытий.
	&"yd_ruin": [&"flank", &"corner", &"split", &"cross"],
}

## Число комнат и схемы G1 (по умолчанию). Калибруется.
const ROOM_SPEC: Dictionary = {
	## Приёмная склада: число комнат и схемы связей.
	&"wh_dock": { "rooms_min": 3, "rooms_max": 4, "schemes": [&"row", &"L"] },
	## Ряды стеллажей: число комнат и схемы связей.
	&"wh_maze": { "rooms_min": 3, "rooms_max": 4, "schemes": [&"grid_loops", &"L_loop"] },
	## Офис кладовщика: число комнат и схемы связей.
	&"wh_office": { "rooms_min": 3, "rooms_max": 4, "schemes": [&"L", &"T"] },
	## Холодильная камера: число комнат и схемы связей.
	&"wh_cold": { "rooms_min": 3, "rooms_max": 4, "schemes": [&"U", &"center_sides"] },
	## Производственная линия: число комнат и схемы связей.
	&"sh_line": { "rooms_min": 3, "rooms_max": 4, "schemes": [&"row", &"T"] },
	## Технический коридор: число комнат и схемы связей.
	&"sh_hall": { "rooms_min": 3, "rooms_max": 4, "schemes": [&"row", &"Z"] },
	## Пультовая: число комнат и схемы связей.
	&"sh_booth": { "rooms_min": 3, "rooms_max": 4, "schemes": [&"L", &"T"] },
	## Склад инструментов: число комнат и схемы связей.
	&"sh_tools": { "rooms_min": 3, "rooms_max": 4, "schemes": [&"cross", &"center_sides"] },
	## Погрузочная площадка: число комнат и схемы связей.
	&"yd_load": { "rooms_min": 3, "rooms_max": 4, "schemes": [&"cross", &"ring"] },
	## Территория под стоянкой: число комнат и схемы связей.
	&"yd_park": { "rooms_min": 3, "rooms_max": 4, "schemes": [&"U", &"ring"] },
	## Ограждённый участок: число комнат и схемы связей.
	&"yd_fence": { "rooms_min": 3, "rooms_max": 4, "schemes": [&"L", &"U"] },
	## Развалины: число комнат и схемы связей.
	&"yd_ruin": { "rooms_min": 3, "rooms_max": 4, "schemes": [&"irregular_loops", &"ring"] },
}

## Было в коде до G2a: клетка 2 м, малая сетка радиус 6 (пролёт ~26 м), средняя 8 (~34 м).
## Половина стороны старой арены без маски клеток.
const LEGACY_HALF_M: float = Config.ARENA_HALF_EXTENT
## Пролёт малой старой сетки в метрах.
const LEGACY_SMALL_SPAN_M: float = float(Config.ARENA_SIZE_SMALL * 2 + 1) * Config.GRID_STEP
## Пролёт средней старой сетки в метрах.
const LEGACY_MEDIUM_SPAN_M: float = float(Config.ARENA_SIZE_MEDIUM * 2 + 1) * Config.GRID_STEP

## Карточки архетипов: форма, укрытия, опасности, цвет.
const ROWS: Dictionary = {
	## Приёмная склада: прямоугольник, перестрелка и ближний бой, дерево и бочки.
	&"wh_dock": {
		"id": &"wh_dock",
		"title": "Приёмная",
		"biome": 0,
		"draft": false,
		"hard": false,
		"width_m": Vector2(40.5, 58.5),
		"length_m": Vector2(40.5, 58.5),
		"shape": &"rect",
		"zones": 3,
		"covers": [
			{
				"kind": &"wood",
				"size": &"box",
				"zone": &"center",
				"cells": [[-4, 0], [4, 0], [-4, 2], [4, 2]],
			},
			{
				"kind": &"barrel",
				"size": &"barrel",
				"zone": &"perimeter",
				"cells": [[-6, 4], [6, 4]],
			},
		],
		"fixtures": [&"gate"],
		"enemies": { &"runner": 3, &"shooter": 2, &"swarm": 2 },
		"floor_color": Color(0.14, 0.13, 0.11),
		"wall_color": Color(0.22, 0.24, 0.28),
		"border": &"dock",
		"foreign_weight": FOREIGN_WEIGHT,
	},
	## Ряды стеллажей: лабиринт, ближний бой и засада, дерево и стеллаж.
	&"wh_maze": {
		"id": &"wh_maze",
		"title": "Ряды стеллажей",
		"biome": 0,
		"draft": false,
		"hard": true,
		"width_m": Vector2(49.5, 67.5),
		"length_m": Vector2(49.5, 76.5),
		"shape": &"maze",
		"zones": 5,
		"covers": [
			{
				"kind": &"wood",
				"size": &"column",
				"zone": &"center",
				"cells": [[-5, -3], [-5, -1], [-5, 1], [-5, 3]],
			},
			{
				"kind": &"wood",
				"size": &"column",
				"zone": &"center",
				"cells": [[5, -3], [5, -1], [5, 1], [5, 3]],
			},
			{
				"kind": &"barrel",
				"size": &"barrel",
				"zone": &"corner",
				"cells": [[-6, -4], [6, -4]],
			},
		],
		"fixtures": [&"aisle"],
		"enemies": { &"runner": 2, &"swarm": 3, &"charger": 1 },
		"floor_color": Color(0.10, 0.11, 0.13),
		"wall_color": Color(0.16, 0.20, 0.26),
		"border": &"racks",
		"foreign_weight": FOREIGN_WEIGHT,
	},
	## Офис кладовщика: форма Г, засада и передышка, деревянные ящики.
	&"wh_office": {
		"id": &"wh_office",
		"title": "Офис кладовщика",
		"biome": 0,
		"draft": false,
		"hard": true,
		"width_m": Vector2(31.5, 49.5),
		"length_m": Vector2(31.5, 49.5),
		"shape": &"L",
		"zones": 3,
		"covers": [
			{
				"kind": &"wood",
				"size": &"box",
				"zone": &"corner",
				"cells": [[-4, -4], [-4, -2], [-2, -4]],
			},
			{ "kind": &"wood", "size": &"box", "zone": &"perimeter", "cells": [[4, 2], [4, 4]] },
		],
		"fixtures": [&"desk"],
		"enemies": { &"shooter": 3, &"runner": 1 },
		"floor_color": Color(0.16, 0.14, 0.12),
		"wall_color": Color(0.28, 0.22, 0.18),
		"border": &"office",
		"foreign_weight": FOREIGN_WEIGHT,
	},
	## Холодильная камера: прямоугольник, перестрелка, металл и бочки.
	&"wh_cold": {
		"id": &"wh_cold",
		"title": "Холодильная камера",
		"biome": 0,
		"draft": false,
		"hard": true,
		"width_m": Vector2(36.0, 54.0),
		"length_m": Vector2(36.0, 54.0),
		"shape": &"rect",
		"zones": 3,
		"covers": [
			{
				"kind": &"wood",
				"size": &"box",
				"zone": &"perimeter",
				"cells": [[-6, -2], [-6, 2], [6, -2], [6, 2]],
			},
			{ "kind": &"barrel", "size": &"barrel", "zone": &"center", "cells": [[-3, 3], [3, 3]] },
		],
		"fixtures": [&"rack"],
		"enemies": { &"swarm": 2, &"charger": 2, &"shooter": 1 },
		"floor_color": Color(0.12, 0.16, 0.18),
		"wall_color": Color(0.20, 0.28, 0.32),
		"border": &"cold",
		"foreign_weight": FOREIGN_WEIGHT,
	},
	## Производственная линия: проход, перестрелка и опасная зона, металл и станок.
	&"sh_line": {
		"id": &"sh_line",
		"title": "Производственная линия",
		"biome": 1,
		"draft": false,
		"hard": true,
		"width_m": Vector2(49.5, 76.5),
		"length_m": Vector2(36.0, 54.0),
		"shape": &"passage",
		"zones": 5,
		"covers": [
			{
				"kind": &"box",
				"size": &"box",
				"zone": &"center",
				"cells": [[-6, 0], [-4, 0], [4, 0], [6, 0]],
			},
			{ "kind": &"wood", "size": &"box", "zone": &"perimeter", "cells": [[-6, 2], [6, 2]] },
		],
		"fixtures": [&"line"],
		"enemies": { &"shooter": 2, &"heavy": 1, &"shield": 1, &"runner": 2 },
		"floor_color": Color(0.16, 0.12, 0.09),
		"wall_color": Color(0.32, 0.20, 0.12),
		"border": &"line",
		"foreign_weight": FOREIGN_WEIGHT,
	},
	## Технический коридор: узкий проход, засада, мало укрытий.
	&"sh_hall": {
		"id": &"sh_hall",
		"title": "Технический коридор",
		"biome": 1,
		"draft": false,
		"hard": false,
		"width_m": Vector2(13.5, 22.5),
		"length_m": Vector2(45.0, 67.5),
		"shape": &"passage",
		"zones": 4,
		"covers": [
			{
				"kind": &"box",
				"size": &"box",
				"zone": &"perimeter",
				"cells": [[-5, -3], [-5, 3], [5, -3], [5, 3]],
			},
		],
		"fixtures": [&"pipe"],
		"enemies": { &"runner": 2, &"medic": 1, &"saboteur": 1 },
		"floor_color": Color(0.12, 0.10, 0.09),
		"wall_color": Color(0.24, 0.16, 0.12),
		"border": &"hall",
		"foreign_weight": FOREIGN_WEIGHT,
	},
	## Пультовая: форма Г, перестрелка и засада, турель и плита.
	&"sh_booth": {
		"id": &"sh_booth",
		"title": "Пультовая",
		"biome": 1,
		"draft": false,
		"hard": true,
		"width_m": Vector2(31.5, 49.5),
		"length_m": Vector2(31.5, 49.5),
		"shape": &"L",
		"zones": 3,
		"covers": [
			{
				"kind": &"box",
				"size": &"box",
				"zone": &"corner",
				"cells": [[-4, -4], [-4, -2], [-2, -4]],
			},
			{ "kind": &"box", "size": &"box", "zone": &"corner", "cells": [[4, 4], [4, 2], [2,
				4]] },
		],
		"fixtures": [&"niche"],
		"enemies": { &"shooter": 2, &"grenadier": 1, &"shield": 1 },
		"floor_color": Color(0.18, 0.11, 0.10),
		"wall_color": Color(0.36, 0.18, 0.14),
		"border": &"booth",
		"foreign_weight": FOREIGN_WEIGHT,
	},
	## Склад инструментов: прямоугольник, ближний бой, стеллаж и бочки.
	&"sh_tools": {
		"id": &"sh_tools",
		"title": "Склад инструментов",
		"biome": 1,
		"draft": false,
		"hard": true,
		"width_m": Vector2(36.0, 54.0),
		"length_m": Vector2(36.0, 54.0),
		"shape": &"rect",
		"zones": 4,
		"covers": [
			{
				"kind": &"box",
				"size": &"box",
				"zone": &"center",
				"cells": [[-4, -1], [-4, 1], [4, -1], [4, 1]],
			},
			{
				"kind": &"barrel",
				"size": &"barrel",
				"zone": &"perimeter",
				"cells": [[-6, -4], [6, -4]],
			},
		],
		"fixtures": [&"rack"],
		"enemies": { &"runner": 2, &"saboteur": 1, &"heavy": 1 },
		"floor_color": Color(0.13, 0.13, 0.10),
		"wall_color": Color(0.26, 0.22, 0.14),
		"border": &"tools",
		"foreign_weight": FOREIGN_WEIGHT,
	},
	## Погрузочная площадка: прямоугольник, перестрелка, контейнер и машина.
	&"yd_load": {
		"id": &"yd_load",
		"title": "Погрузочная площадка",
		"biome": 2,
		"draft": false,
		"hard": true,
		"width_m": Vector2(54.0, 76.5),
		"length_m": Vector2(54.0, 76.5),
		"shape": &"rect",
		"zones": 4,
		"covers": [
			{
				"kind": &"wood",
				"size": &"box",
				"zone": &"perimeter",
				"cells": [[-6, -4], [6, -4], [-6, 4], [6, 4]],
			},
			{ "kind": &"barrel", "size": &"barrel", "zone": &"center", "cells": [[-3, 0], [3, 0]] },
		],
		"fixtures": [&"gate"],
		"enemies": { &"shooter": 2, &"sniper": 1, &"runner": 2 },
		"floor_color": Color(0.10, 0.11, 0.12),
		"wall_color": Color(0.14, 0.16, 0.18),
		"border": &"open",
		"foreign_weight": FOREIGN_WEIGHT,
	},
	## Территория под стоянкой: прямоугольник, засада, машины как укрытия.
	&"yd_park": {
		"id": &"yd_park",
		"title": "Территория под стоянкой",
		"biome": 2,
		"draft": false,
		"hard": false,
		"width_m": Vector2(45.0, 67.5),
		"length_m": Vector2(45.0, 67.5),
		"shape": &"rect",
		"zones": 4,
		"covers": [
			{
				"kind": &"box",
				"size": &"box",
				"zone": &"perimeter",
				"cells": [[-5, -5], [5, -5], [-5, 5], [5, 5]],
			},
		],
		"fixtures": [&"pillar"],
		"enemies": { &"runner": 2, &"swarm": 1, &"shooter": 2 },
		"floor_color": Color(0.08, 0.09, 0.11),
		"wall_color": Color(0.12, 0.14, 0.20),
		"border": &"park",
		"foreign_weight": FOREIGN_WEIGHT,
	},
	## Ограждённый участок: прямоугольник, перестрелка, бетон и турель.
	&"yd_fence": {
		"id": &"yd_fence",
		"title": "Ограждённый участок",
		"biome": 2,
		"draft": false,
		"hard": true,
		"width_m": Vector2(36.0, 54.0),
		"length_m": Vector2(36.0, 54.0),
		"shape": &"rect",
		"zones": 3,
		"covers": [
			{
				"kind": &"box",
				"size": &"box",
				"zone": &"corner",
				"cells": [[-4, -4], [4, -4], [-4, 4], [4, 4]],
			},
			{
				"kind": &"column",
				"size": &"column",
				"zone": &"perimeter",
				"cells": [[-6, 0], [6, 0]],
			},
		],
		"fixtures": [&"fence"],
		"enemies": { &"shield": 1, &"sapper": 1, &"shooter": 2 },
		"floor_color": Color(0.09, 0.12, 0.10),
		"wall_color": Color(0.18, 0.22, 0.16),
		"border": &"fence",
		"foreign_weight": FOREIGN_WEIGHT,
	},
	## Развалины: лабиринт, засада, бетон, обломки и газовый баллон.
	&"yd_ruin": {
		"id": &"yd_ruin",
		"title": "Развалины",
		"biome": 2,
		"draft": false,
		"hard": true,
		"width_m": Vector2(49.5, 76.5),
		"length_m": Vector2(49.5, 76.5),
		"shape": &"maze",
		"zones": 6,
		"covers": [
			{
				"kind": &"column",
				"size": &"column",
				"zone": &"center",
				"cells": [[-5, -3], [-3, -5], [5, 3], [3, 5]],
			},
			{
				"kind": &"box",
				"size": &"box",
				"zone": &"center",
				"cells": [[-4, 2], [4, -2], [-2, 4], [2, -4]],
			},
			{ "kind": &"barrel", "size": &"barrel", "zone": &"corner", "cells": [[-6, -4], [6,
				4]] },
		],
		"fixtures": [&"rubble"],
		"enemies": { &"summoner": 1, &"grenadier": 1, &"runner": 2, &"sapper": 1 },
		"floor_color": Color(0.11, 0.09, 0.08),
		"wall_color": Color(0.20, 0.16, 0.12),
		"border": &"ruin",
		"foreign_weight": FOREIGN_WEIGHT,
	},
}

## Четыре архетипа каждого объекта: склад, цех, двор.
const BY_BIOME: Array = [
	## Архетипы склада.
	[&"wh_dock", &"wh_maze", &"wh_office", &"wh_cold"],
	## Архетипы цеха.
	[&"sh_line", &"sh_hall", &"sh_booth", &"sh_tools"],
	## Архетипы двора.
	[&"yd_load", &"yd_park", &"yd_fence", &"yd_ruin"],
]

## Особые опасности «Опасной зоны» по архетипу (стартовые, калибруются). Бочки не входят.
const HAZARD_POOLS: Dictionary = {
	## Приёмная: горящая жидкость и газовый баллон.
	&"wh_dock": [&"fire", &"gas"],
	## Ряды стеллажей: плита под напряжением и газовый баллон.
	&"wh_maze": [&"plate", &"gas"],
	## Офис кладовщика: плита под напряжением.
	&"wh_office": [&"plate"],
	## Холодильная камера: плита под напряжением и газовый баллон.
	&"wh_cold": [&"plate", &"gas"],
	## Производственная линия: плита под напряжением и горящая жидкость.
	&"sh_line": [&"plate", &"fire"],
	## Технический коридор: газовый баллон и плита под напряжением.
	&"sh_hall": [&"gas", &"plate"],
	## Пультовая: турель охраны и плита под напряжением.
	&"sh_booth": [&"turret", &"plate"],
	## Склад инструментов: горящая жидкость и газовый баллон.
	&"sh_tools": [&"fire", &"gas"],
	## Погрузочная площадка: горящая жидкость и газовый баллон.
	&"yd_load": [&"fire", &"gas"],
	## Территория под стоянкой: горящая жидкость и газовый баллон.
	&"yd_park": [&"fire", &"gas"],
	## Ограждённый участок: турель охраны и плита под напряжением.
	&"yd_fence": [&"turret", &"plate"],
	## Развалины: падающие обломки и газовый баллон.
	&"yd_ruin": [&"debris", &"gas"],
}

## Укрытия §3. Опасности — HAZARD_POOLS, не этот список.
const PLANS: Dictionary = {
	## План приёмной: дерево в центре, бочки по краю, без верёвки.
	&"wh_dock": {
		"cells": [
			{ "kind": &"wood", "x": -4, "z": 0 },
			{ "kind": &"wood", "x": 4, "z": 0 },
			{ "kind": &"wood", "x": -4, "z": 2 },
			{ "kind": &"box", "x": 4, "z": 2 },
			{ "kind": &"barrel", "x": -6, "z": 4 },
			{ "kind": &"barrel", "x": 6, "z": 4 },
		],
		"hazards": [],
		"rope": false,
		"turret": false,
	},
	## План рядов стеллажей: деревянные колонны, можно спуститься по верёвке.
	&"wh_maze": {
		"cells": [
			{ "kind": &"wood", "x": -4, "z": -3 },
			{ "kind": &"wood", "x": -4, "z": -1 },
			{ "kind": &"wood", "x": -4, "z": 1 },
			{ "kind": &"wood", "x": -4, "z": 3 },
			{ "kind": &"wood", "x": 4, "z": -3 },
			{ "kind": &"wood", "x": 4, "z": -1 },
			{ "kind": &"wood", "x": 4, "z": 1 },
			{ "kind": &"wood", "x": 4, "z": 3 },
			{ "kind": &"box", "x": 4, "z": 4 },
			{ "kind": &"barrel", "x": -4, "z": 4 },
		],
		"hazards": [],
		"rope": true,
		"turret": false,
	},
	## План офиса: дерево в углах, без крыши сборки.
	&"wh_office": {
		"cells": [
			{ "kind": &"wood", "x": -4, "z": -4 },
			{ "kind": &"wood", "x": -4, "z": -2 },
			{ "kind": &"wood", "x": -2, "z": -4 },
			{ "kind": &"box", "x": 4, "z": 4 },
			{ "kind": &"barrel", "x": 6, "z": 4 },
		],
		"hazards": [],
		"rope": false,
		"turret": false,
	},
	## План холодильника: металл по краю, бочки в центре.
	&"wh_cold": {
		"cells": [
			{ "kind": &"wood", "x": -6, "z": 4 },
			{ "kind": &"wood", "x": -4, "z": -4 },
			{ "kind": &"wood", "x": 4, "z": -4 },
			{ "kind": &"box", "x": 6, "z": 4 },
			{ "kind": &"box", "x": -4, "z": 4 },
			{ "kind": &"barrel", "x": 6, "z": -4 },
		],
		"hazards": [],
		"rope": false,
		"turret": false,
	},
	## План линии: контейнеры вдоль прохода.
	&"sh_line": {
		"cells": [
			{ "kind": &"wood", "x": -6, "z": 4 },
			{ "kind": &"wood", "x": 6, "z": 4 },
			{ "kind": &"box", "x": -5, "z": 4 },
			{ "kind": &"box", "x": 3, "z": 4 },
			{ "kind": &"box", "x": 5, "z": 4 },
			{ "kind": &"column", "x": -4, "z": 4 },
		],
		"hazards": [],
		"rope": false,
		"turret": false,
	},
	## План технического коридора: мало контейнеров по краю.
	&"sh_hall": {
		"cells": [
			{ "kind": &"wood", "x": -5, "z": -4 },
			{ "kind": &"box", "x": -5, "z": -3 },
			{ "kind": &"column", "x": -5, "z": 3 },
			{ "kind": &"barrel", "x": -5, "z": 4 },
		],
		"hazards": [],
		"rope": false,
		"turret": false,
	},
	## План пультовой: контейнеры в углах, турель, без крыши сборки.
	&"sh_booth": {
		"cells": [
			{ "kind": &"wood", "x": -4, "z": -4 },
			{ "kind": &"wood", "x": -2, "z": -4 },
			{ "kind": &"box", "x": -4, "z": -2 },
			{ "kind": &"box", "x": 4, "z": 4 },
			{ "kind": &"box", "x": 2, "z": 4 },
			{ "kind": &"barrel", "x": 6, "z": 4 },
		],
		"hazards": [],
		"rope": false,
		"turret": false,
	},
	## План склада инструментов: контейнеры в центре, бочки по краю.
	&"sh_tools": {
		"cells": [
			{ "kind": &"wood", "x": -4, "z": -1 },
			{ "kind": &"wood", "x": 4, "z": -1 },
			{ "kind": &"wood", "x": -6, "z": 4 },
			{ "kind": &"box", "x": 4, "z": 1 },
			{ "kind": &"box", "x": -4, "z": 1 },
			{ "kind": &"barrel", "x": 6, "z": -4 },
		],
		"hazards": [],
		"rope": false,
		"turret": false,
	},
	## План погрузки: контейнеры по краю, бочки в центре.
	&"yd_load": {
		"cells": [
			{ "kind": &"wood", "x": -6, "z": 4 },
			{ "kind": &"box", "x": 6, "z": 4 },
			{ "kind": &"box", "x": -6, "z": -4 },
			{ "kind": &"box", "x": 6, "z": -4 },
			{ "kind": &"column", "x": 4, "z": 0 },
			{ "kind": &"barrel", "x": -6, "z": 3 },
		],
		"hazards": [],
		"rope": true,
		"turret": false,
	},
	## План стоянки: контейнеры по краю, можно спуститься по верёвке.
	&"yd_park": {
		"cells": [
			{ "kind": &"wood", "x": -5, "z": 5 },
			{ "kind": &"box", "x": 5, "z": 5 },
			{ "kind": &"box", "x": -5, "z": -5 },
			{ "kind": &"barrel", "x": 5, "z": -5 },
		],
		"hazards": [],
		"rope": true,
		"turret": false,
	},
	## План ограждения: контейнеры в углах, опоры по краю, турель.
	&"yd_fence": {
		"cells": [
			{ "kind": &"wood", "x": -4, "z": -4 },
			{ "kind": &"box", "x": 4, "z": -4 },
			{ "kind": &"box", "x": -4, "z": 4 },
			{ "kind": &"box", "x": 4, "z": 4 },
			{ "kind": &"column", "x": 4, "z": 3 },
			{ "kind": &"barrel", "x": -6, "z": 4 },
		],
		"hazards": [],
		"rope": false,
		"turret": false,
	},
	## План развалин: опоры и контейнеры, бочки в углах, верёвка.
	&"yd_ruin": {
		"cells": [
			{ "kind": &"wood", "x": -4, "z": -3 },
			{ "kind": &"wood", "x": -4, "z": 3 },
			{ "kind": &"wood", "x": 4, "z": -3 },
			{ "kind": &"wood", "x": 4, "z": 3 },
			{ "kind": &"box", "x": -4, "z": -1 },
			{ "kind": &"box", "x": 4, "z": 1 },
			{ "kind": &"column", "x": -4, "z": 1 },
			{ "kind": &"column", "x": 4, "z": -1 },
			{ "kind": &"column", "x": 4, "z": 4 },
			{ "kind": &"barrel", "x": -6, "z": 4 },
		],
		"hazards": [],
		"rope": true,
		"turret": false,
	},
}


## Карточка архетипа по ключу.
static func row(id: StringName) -> Dictionary:
	return ROWS.get(id, { })


## Четыре ключа архетипов объекта.
static func ids_for(biome: int) -> Array:
	return BY_BIOME[clampi(biome, 0, BY_BIOME.size() - 1)]


## Выбор по потоку карты. Элита и командир — из трёх сложных объекта.
static func pick(biome: int, rng: RandomNumberGenerator, room_type: StringName) -> Dictionary:
	var ids: Array = ids_for(biome)
	var elite := (room_type == &"elite" or room_type == &"boss" or room_type == &"miniboss")
	var pool: Array = []
	for id: StringName in ids:
		var item: Dictionary = ROWS[id]
		if elite and not bool(item.get("hard", false)):
			continue
		pool.append(item)
	if pool.is_empty():
		for id: StringName in ids:
			pool.append(ROWS[id])
	var chosen: Dictionary = pool[rng.randi() % pool.size()]
	return chosen.duplicate(true)


## Карточка расстановки архетипа.
static func plan(id: StringName) -> Dictionary:
	return PLANS.get(id, { })


## Допустимые особые опасности архетипа в «Опасной зоне».
static func hazard_pool(id: StringName) -> Array:
	return HAZARD_POOLS.get(id, [])


## Число и схемы комнат архетипа.
static func room_spec(id: StringName) -> Dictionary:
	return ROOM_SPEC.get(id, { "rooms_min": 3, "rooms_max": 4, "schemes": [&"L", &"T"] })


## Число тел: без множителя площади. ROOM_BODIES 25/50/90 как есть.
static func body_k(_built: Dictionary) -> float:
	return 1.0


## Можно ли спускаться по верёвке в этом архетипе.
static func allows_rope(id: StringName) -> bool:
	return bool(plan(id).get("rope", false))


## Сколько укрытий какого вида в списке.
static func tally(covers: Array) -> Dictionary:
	var counts := { &"wood": 0, &"box": 0, &"column": 0, &"barrel": 0 }
	for cover: Dictionary in covers:
		var kind := StringName(cover.get("kind", &"wood"))
		if counts.has(kind):
			counts[kind] = int(counts[kind]) + 1
	return counts


## Какие виды укрытий можно ставить на объекте. Бетон — цех/двор, элита и командир — любой объект.
static func allowed_kinds(biome: int, room_type: StringName) -> Array[StringName]:
	var kinds: Array[StringName] = [&"wood", &"barrel", &"box"]
	var elite := room_type == &"elite" or room_type == &"boss" or room_type == &"miniboss"
	if biome >= 1 or elite:
		kinds.append(&"column")
	return kinds


## Вид укрытия, который можно оставить на объекте.
static func fit_kind(kind: StringName, biome: int, room_type: StringName) -> StringName:
	var allowed := allowed_kinds(biome, room_type)
	if kind in allowed:
		return kind
	if kind == &"column":
		if biome == 0:
			return &"wood"
		return &"box"
	if kind == &"box":
		return &"wood"
	return allowed[0]


## Чужой элемент: другой объект не ниже по сложности. Двор берёт сложный кусок цеха или склада.
static func pick_foreign(biome: int, rng: RandomNumberGenerator) -> Dictionary:
	var sources: Array[int] = []
	for other: int in Config.MAP_FLOOR_COUNT:
		if other == biome:
			continue
		if other >= biome:
			sources.append(other)
	if sources.is_empty():
		for other: int in Config.MAP_FLOOR_COUNT:
			if other != biome:
				sources.append(other)
	var src_biome: int = sources[rng.randi() % sources.size()]
	var ids: Array = ids_for(src_biome)
	var hard: Array = []
	for id: StringName in ids:
		if bool(ROWS[id].get("hard", false)):
			hard.append(ROWS[id])
	var src: Dictionary = ROWS[ids[0]]
	if not hard.is_empty():
		src = hard[rng.randi() % hard.size()]
	var templates: Array = src.get("covers", [])
	var piece: Dictionary = { }
	if not templates.is_empty():
		piece = templates[rng.randi() % templates.size()]
	return {
		"from": src["id"],
		"from_title": src["title"],
		"biome": src_biome,
		"piece": piece,
		"floor_color": src.get("floor_color", Color.MAGENTA),
	}


## Вешает архетип, материалы и чужой элемент на готовую сетку. Клетки не двигает.
static func apply(
	built: Dictionary,
	biome: int,
	room_type: StringName,
	map_rng: RandomNumberGenerator,
) -> void:
	var rng := map_rng
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.seed = int(built.get("biome", 0)) * 10007 + int(built.get("radius", 6))
	var arch := pick(biome, rng, room_type)
	built["archetype"] = arch["id"]
	built["archetype_title"] = arch["title"]
	built["archetype_draft"] = false
	built["shape"] = arch["shape"]
	built["floor_color"] = arch["floor_color"]
	built["wall_color"] = arch["wall_color"]
	built["border"] = arch["border"]
	built["width_m"] = arch["width_m"]
	built["length_m"] = arch["length_m"]
	built["rope"] = allows_rope(arch["id"])
	built["cover_plan"] = true
	built["mask"] = { }
	built["cores"] = { }
	built["shape_kind"] = &""
	built["span"] = int(built.get("radius", 6))


## Закрытые помещения: крышу сборки не ставить.
static func allows_roof(id: StringName) -> bool:
	return id != &"wh_office" and id != &"sh_booth"


## Сколько позиций плана заменить сборными, чтобы доля была 20–30%.
static func assembled_count(total: int, rng: RandomNumberGenerator) -> int:
	if total <= 0:
		return 0
	var share := rng.randf_range(Config.ASSEMBLED_SHARE_MIN, Config.ASSEMBLED_SHARE_MAX)
	var want := int(round(float(total) * share))
	var best := want
	var best_err := 99.0
	# Ищем число сборных, чтобы доля попала в 20–30% и была ближе к четверти.
	for n: int in range(0, total + 1):
		var ratio := float(n) / float(total)
		var in_band := ratio >= Config.ASSEMBLED_SHARE_MIN and ratio <= Config.ASSEMBLED_SHARE_MAX
		var err := absf(ratio - 0.25)
		if in_band:
			err -= 1.0
		if err < best_err:
			best_err = err
			best = n
	return best


## Роли боя архетипа: перестрелка, ближний бой, засада.
static func role_hint(id: StringName) -> Array:
	return ROLE_HINT.get(id, [&"firefight", &"melee"])


## Имена расстановок укрытий этого архетипа.
static func layout_names(id: StringName) -> Array:
	return LAYOUT_NAMES.get(id, [&"line", &"split", &"corner", &"cross"])


## Помечает 20–30% позиций как сборные. Клетку и материал не меняет.
static func assemble(built: Dictionary, rng: RandomNumberGenerator) -> void:
	var covers: Array = built.get("covers", [])
	var id := StringName(built.get("archetype", &""))
	var pool: Array[int] = []
	for index: int in covers.size():
		var kind := StringName(covers[index].get("kind", &""))
		if kind == &"barrel" or bool(covers[index].get("prop", false)):
			continue
		if kind == &"rack" or kind == &"machine" or kind == &"car":
			continue
		pool.append(index)
	var n := assembled_count(covers.size(), rng)
	n = mini(n, pool.size())
	for i: int in range(pool.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp := pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var types: Array[StringName] = [&"carriage", &"wall"]
	if allows_roof(id):
		types.append(&"roof")
	for k: int in n:
		var slot: Dictionary = covers[pool[k]]
		slot["assembled"] = types[rng.randi() % types.size()]


## Клетки шаблона укрытий для проверки прохода.
static func template_blocked(id: StringName) -> Dictionary:
	var blocked: Dictionary = { }
	for cell: Dictionary in plan(id).get("cells", []):
		blocked[Vector2i(int(cell["x"]), int(cell["z"]))] = StringName(cell["kind"])
	if blocked.is_empty():
		var arch: Dictionary = ROWS.get(id, { })
		for piece: Dictionary in arch.get("covers", []):
			var kind := StringName(piece.get("kind", &"wood"))
			for spot: Array in piece.get("cells", []):
				blocked[Vector2i(int(spot[0]), int(spot[1]))] = kind
	return blocked


## Ставит укрытия таблицы §3 вместо сетки штампа.
static func install_plan(built: Dictionary) -> void:
	var id := StringName(built.get("archetype", &""))
	var cells: Array = plan(id).get("cells", [])
	if cells.is_empty():
		return
	var blocked: Dictionary = { }
	var covers: Array = []
	for cell: Dictionary in cells:
		var key := Vector2i(int(cell["x"]), int(cell["z"]))
		var kind := StringName(cell["kind"])
		blocked[key] = kind
		var row := { "x": key.x, "z": key.y, "kind": kind }
		if kind == &"wood" and StringName(built.get("shape", &"")) == &"maze":
			row["is_column"] = true
		covers.append(row)
	built["blocked"] = blocked
	built["covers"] = covers
	built["cover_plan"] = true
