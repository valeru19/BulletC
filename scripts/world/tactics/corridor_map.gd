## Данные коридоров помещения: ось, полосы, точки входа. Считается один раз при bind.
## Своего `_process` нет. Укрытий в коридоре нет — после слома ящика не пересчитывается.
## Док: docs/ENEMIES.md
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const RoomShape := preload("res://scripts/world/room/room_shape.gd")

var halls: Array = []
var _cell_of: Dictionary = {}


## Берёт `corridors` и `rooms` из layout штампа.
func build(layout: Dictionary) -> void:
	halls.clear()
	_cell_of.clear()
	var rooms: Array = layout.get("rooms", [])
	var rows: Array = layout.get("corridors", [])
	for i: int in rows.size():
		var raw: Dictionary = rows[i]
		var hall := _one(raw, rooms)
		hall["id"] = i
		halls.append(hall)
		for cell: Vector2i in (hall.get("cells", { }) as Dictionary).keys():
			_cell_of[cell] = i


func empty() -> bool:
	return halls.is_empty()


func hall_at(at: Vector3) -> int:
	var cell := RoomShape.cell_of(at)
	return int(_cell_of.get(cell, -1))


func hall(i: int) -> Dictionary:
	if i < 0 or i >= halls.size():
		return { }
	return halls[i]


## Продвижение вдоль оси: 0 у первого рта, length у второго. Может быть < 0 / > length у входов.
func progress(hall: Dictionary, at: Vector3) -> float:
	var poly: PackedVector3Array = hall.get("poly", PackedVector3Array())
	var acc: PackedFloat32Array = hall.get("acc", PackedFloat32Array())
	if poly.size() < 2 or acc.size() != poly.size():
		return 0.0
	var best := 1.0e9
	var along := 0.0
	for i: int in poly.size() - 1:
		var a: Vector3 = poly[i]
		var b: Vector3 = poly[i + 1]
		var ab := b - a
		ab.y = 0.0
		var span := ab.length()
		if span < 0.001:
			continue
		var t := clampf((at - a).dot(ab) / (span * span), 0.0, 1.0)
		var hit := a + ab * t
		var d := Vector3(at.x - hit.x, 0.0, at.z - hit.z).length_squared()
		if d < best:
			best = d
			along = acc[i] + span * t
	return along


func point_at(hall: Dictionary, s: float) -> Vector3:
	var poly: PackedVector3Array = hall.get("poly", PackedVector3Array())
	var acc: PackedFloat32Array = hall.get("acc", PackedFloat32Array())
	var length := float(hall.get("length", 0.0))
	if poly.size() < 2:
		return Vector3.ZERO
	if s <= 0.0:
		var axis: Vector3 = hall.get("axis_dir", Vector3.RIGHT)
		return poly[0] + axis * s
	if s >= length:
		var axis2: Vector3 = hall.get("axis_dir", Vector3.RIGHT)
		return poly[poly.size() - 1] + axis2 * (s - length)
	for i: int in poly.size() - 1:
		if s <= acc[i + 1] or i == poly.size() - 2:
			var span := acc[i + 1] - acc[i]
			var t := 0.0 if span < 0.001 else (s - acc[i]) / span
			return poly[i].lerp(poly[i + 1], t)
	return poly[poly.size() - 1]


func lane_point(hall: Dictionary, s: float, lane: int) -> Vector3:
	var at := point_at(hall, s)
	var right: Vector3 = hall.get("right", Vector3.FORWARD)
	return at + right * float(lane) * Config.CORRIDOR_LANE_OFFSET


func lanes_of(hall: Dictionary) -> int:
	return int(hall.get("lanes", 1))


func axis_dir(hall: Dictionary) -> Vector3:
	return hall.get("axis_dir", Vector3.RIGHT) as Vector3


func right_of(hall: Dictionary) -> Vector3:
	return hall.get("right", Vector3.FORWARD) as Vector3


func entry(hall: Dictionary, end: int) -> Vector3:
	if end <= 0:
		return hall.get("entry_a", Vector3.ZERO) as Vector3
	return hall.get("entry_b", Vector3.ZERO) as Vector3


## Ближайшая точка входа в пределах 2,4 м (ожидание в комнате, не в проёме).
func near_entry(at: Vector3) -> Vector2i:
	var best := Vector2i(-1, 0)
	var best_d := 2.4
	for i: int in halls.size():
		var hall: Dictionary = halls[i]
		for end: int in 2:
			var pt := entry(hall, end)
			var d := Vector3(at.x - pt.x, 0.0, at.z - pt.z).length()
			if d < best_d:
				best_d = d
				best = Vector2i(i, end)
	return best


func _one(raw: Dictionary, rooms: Array) -> Dictionary:
	var cells: Dictionary = raw.get("cells", { })
	var axis := StringName(raw.get("axis", &"x"))
	var keys: Array = cells.keys()
	var along: Dictionary = { }
	for cell: Vector2i in keys:
		var key := cell.x if axis == &"x" else cell.y
		if not along.has(key):
			along[key] = []
		(along[key] as Array).append(cell)
	var order: Array = along.keys()
	order.sort()
	var poly: PackedVector3Array = PackedVector3Array()
	for key: Variant in order:
		var group: Array = along[key]
		var sx := 0
		var sz := 0
		for cell: Vector2i in group:
			sx += cell.x
			sz += cell.y
		var n := maxi(1, group.size())
		poly.append(RoomShape.world_cell(Vector2i(sx / n, sz / n), 0.9))
	if poly.size() >= 3:
		var sm := PackedVector3Array()
		sm.append(poly[0])
		for i: int in range(1, poly.size() - 1):
			sm.append((poly[i - 1] + poly[i] + poly[i + 1]) / 3.0)
		sm.append(poly[poly.size() - 1])
		poly = sm
	var acc := PackedFloat32Array()
	acc.resize(poly.size())
	var length := 0.0
	acc[0] = 0.0
	for i: int in range(1, poly.size()):
		var d := Vector3(poly[i].x - poly[i - 1].x, 0.0, poly[i].z - poly[i - 1].z).length()
		length += d
		acc[i] = length
	var axis_dir := Vector3.RIGHT
	if poly.size() >= 2:
		axis_dir = Vector3(poly[poly.size() - 1].x - poly[0].x, 0.0, poly[poly.size() - 1].z - poly[0].z)
		axis_dir.y = 0.0
		if axis_dir.length_squared() < 0.0001:
			axis_dir = Vector3.RIGHT if axis == &"x" else Vector3.FORWARD
		else:
			axis_dir = axis_dir.normalized()
	var right := Vector3(axis_dir.z, 0.0, -axis_dir.x)
	var clear_m := float(raw.get("clear_m", Config.CORRIDOR_CLEAR_M))
	var lanes := 2 if clear_m + 0.001 >= Config.CORRIDOR_LANE_MIN_M else 1
	var mouth_a := poly[0] if poly.size() > 0 else Vector3.ZERO
	var mouth_b := poly[poly.size() - 1] if poly.size() > 0 else Vector3.ZERO
	var entry_a := _entry(raw, rooms, mouth_a, -axis_dir, right, clear_m)
	var entry_b := _entry(raw, rooms, mouth_b, axis_dir, right, clear_m)
	return {
		"cells": cells,
		"axis": axis,
		"poly": poly,
		"acc": acc,
		"length": length,
		"axis_dir": axis_dir,
		"right": right,
		"lanes": lanes,
		"clear_m": clear_m,
		"mouth_a": mouth_a,
		"mouth_b": mouth_b,
		"entry_a": entry_a,
		"entry_b": entry_b,
		"a": int(raw.get("a", 0)),
		"b": int(raw.get("b", 0)),
	}


func _entry(
	raw: Dictionary,
	rooms: Array,
	mouth: Vector3,
	into: Vector3,
	right: Vector3,
	clear_m: float,
) -> Vector3:
	var dir := into
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		dir = Vector3.RIGHT
	else:
		dir = dir.normalized()
	var pt := mouth + dir * Config.CORRIDOR_ENTRY_M
	var room := _room_of(raw, rooms, mouth + dir * 0.4)
	if not room.is_empty():
		var cx := (float(room["x"]) + float(room["w"]) * 0.5) * Config.GRID_STEP
		var cz := (float(room["z"]) + float(room["h"]) * 0.5) * Config.GRID_STEP
		var toward := Vector3(cx - mouth.x, 0.0, cz - mouth.z)
		if toward.dot(dir) < 0.0:
			dir = -dir
		pt = mouth + dir * Config.CORRIDOR_ENTRY_M
	var half := clear_m * 0.5 - Config.CORRIDOR_JAMB_M
	if half < 0.05:
		half = 0.05
	var lat := (pt - mouth).dot(right)
	lat = clampf(lat, -half, half)
	var along := (pt - mouth).dot(dir)
	along = maxf(along, Config.CORRIDOR_ENTRY_M)
	return mouth + dir * along + right * lat


func _room_of(raw: Dictionary, rooms: Array, at: Vector3) -> Dictionary:
	var cell := RoomShape.cell_of(at)
	for room: Dictionary in rooms:
		var x0 := int(room["x"])
		var z0 := int(room["z"])
		var x1 := x0 + int(room["w"])
		var z1 := z0 + int(room["h"])
		if cell.x >= x0 and cell.x < x1 and cell.y >= z0 and cell.y < z1:
			return room
	var aid := int(raw.get("a", -1))
	var bid := int(raw.get("b", -1))
	for room: Dictionary in rooms:
		var id := int(room.get("id", -99))
		if id == aid or id == bid:
			var cx := (float(room["x"]) + float(room["w"]) * 0.5) * Config.GRID_STEP
			var cz := (float(room["z"]) + float(room["h"]) * 0.5) * Config.GRID_STEP
			if Vector3(at.x - cx, 0.0, at.z - cz).length() < 18.0:
				return room
	return { }
