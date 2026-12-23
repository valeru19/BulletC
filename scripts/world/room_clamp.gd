## Зажим точки и камеры по маске пола. Пустая маска — квадрат ARENA_HALF_EXTENT.
## Тряску камеры не трогает.
## Док: docs/IMPLEMENTED.md › Арены
extends Object

const Config := preload("res://scripts/data/config.gd")
const RoomShape := preload("res://scripts/world/room_shape.gd")


## Тело внутри пола помещения.
static func inside(layout: Dictionary, at: Vector3, pad: float) -> Vector3:
	var mask: Dictionary = layout.get("mask", { })
	if mask.is_empty():
		var h := Config.ARENA_HALF_EXTENT - pad
		return Vector3(clampf(at.x, -h, h), at.y, clampf(at.z, -h, h))
	return RoomShape.nearest_floor(mask, at, pad)


## Камера не уезжает далеко за AABB маски. look не двигает.
static func camera(layout: Dictionary, cam: Vector3, look: Vector3) -> Vector3:
	var mask: Dictionary = layout.get("mask", { })
	if mask.is_empty():
		return cam
	var box := RoomShape.aabb_m(mask)
	var pad := 8.0
	cam.x = clampf(cam.x, box.position.x - pad, box.end.x + pad)
	cam.z = clampf(cam.z, box.position.y - pad, box.end.y + pad)
	var _look := look
	return cam
