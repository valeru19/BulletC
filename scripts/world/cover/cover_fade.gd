## Делает ящик и кусок стены прозрачными, если они закрывают камеру от героя. Только вид.
## Узел CoverFade на главной сцене. Попадания, взгляд противника и ночь не меняет.
## Док: docs/IMPLEMENTED.md
extends Node

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает scene_context.gd (ссылки текущей сцены).
const SceneContext := preload("res://scripts/runtime/scene_context.gd")

## Тела, которые сейчас в списке на прозрачность.
var fading: Array[Node] = []

## Накопитель до следующего прохода лучей.
var _clock: float = 0.0
## Тела, которые в этом проходе нужно сделать прозрачными.
var _want: Dictionary = { }
## Текущая доля прозрачности тела от нуля до единицы.
var _blend: Dictionary = { }


## Встаёт в группу cover_fade.
func _ready() -> void:
	add_to_group(&"cover_fade")


## По частоте FADE_HZ ищет заслоны, каждый кадр двигает прозрачность.
func _process(delta: float) -> void:
	_clock += delta
	var step := 1.0 / maxf(1.0, Config.FADE_HZ)
	if _clock >= step:
		_clock = 0.0
		_scan()
	_lerp(delta)


## Принудительный проход для проверок.
func scan_now() -> void:
	_scan()
	_lerp(Config.FADE_TIME)


## Пускает лучи от камеры к точкам героя и выбирает тела, которые закрывают большую долю лучей.
func _scan() -> void:
	_want.clear()
	var tree := get_tree()
	if tree == null:
		return
	var camera := tree.get_first_node_in_group(&"camera") as Camera3D
	if camera == null and SceneContext.current != null:
		camera = SceneContext.current.camera
	var player := tree.get_first_node_in_group(&"player") as Node3D
	if camera == null or player == null:
		return
	var world := tree.root.get_world_3d()
	if world == null:
		return
	var space := world.direct_space_state
	var from := camera.global_position
	var points := _points(player)
	var cover_hits := 0
	var wall_hits := 0
	var cover_bodies: Dictionary = { }
	var wall_bodies: Dictionary = { }
	for to: Vector3 in points:
		var ray := PhysicsRayQueryParameters3D.create(from, to)
		ray.collision_mask = Config.LAYER_COVER | Config.LAYER_WORLD
		ray.collide_with_bodies = true
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			continue
		var body := hit.get("collider") as CollisionObject3D
		if body == null or not _fadable(body):
			continue
		if (body.collision_layer & Config.LAYER_COVER) != 0:
			cover_hits += 1
			cover_bodies[body] = from.distance_squared_to(body.global_position)
		elif (body.collision_layer & Config.LAYER_WORLD) != 0:
			wall_hits += 1
			wall_bodies[body] = from.distance_squared_to(body.global_position)
	var n := float(points.size())
	if n <= 0.0:
		return
	if float(cover_hits) / n > Config.FADE_COVER_SHARE:
		_pick(cover_bodies)
	if float(wall_hits) / n > Config.FADE_WALL_SHARE:
		_pick(wall_bodies)


## Берёт ближайшие к камере тела, пока не кончится лимит FADE_MAX.
func _pick(bodies: Dictionary) -> void:
	var rows: Array = []
	for body: Variant in bodies.keys():
		rows.append({"body": body, "d": float(bodies[body])})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["d"]) < float(b["d"])
	)
	var left := Config.FADE_MAX - _want.size()
	for row: Dictionary in rows:
		if left <= 0:
			break
		var body: Node = row["body"]
		if _want.has(body):
			continue
		_want[body] = true
		left -= 1


## Восемь точек вокруг героя: голова, корпус, ноги и четыре стороны.
func _points(player: Node3D) -> Array[Vector3]:
	var at := player.global_position
	var h := Config.PLAYER_HEIGHT * 0.5
	return [
		at + Vector3(0.0, h * 0.85, 0.0),
		at + Vector3(0.0, h * 0.35, 0.0),
		at + Vector3(0.0, 0.0, 0.0),
		at + Vector3(0.0, -h * 0.75, 0.0),
		at + Vector3(0.22, h * 0.35, 0.0),
		at + Vector3(-0.22, h * 0.35, 0.0),
		at + Vector3(0.0, h * 0.35, 0.22),
		at + Vector3(0.0, h * 0.35, -0.22),
	]


## Тело можно сделать прозрачным: укрытие кроме низкого, стена, турель. Двери и опасности нет.
func _fadable(body: CollisionObject3D) -> bool:
	if body.is_in_group(&"doors") or body.is_in_group(&"hazards"):
		return false
	if body.is_in_group(&"enemies") or body.is_in_group(&"player"):
		return false
	if body.is_in_group(&"pickups"):
		return false
	if body.is_in_group(&"covers"):
		return not _is_low_cover_body(body)
	if body.is_in_group(&"fixtures"):
		return true
	if body.is_in_group(&"arena_shell") or body.is_in_group(&"siege_shell"):
		return true
	return (body.collision_layer & Config.LAYER_WORLD) != 0 and body.scale.y > 0.4


## Низкое укрытие: метод is_low_cover или высота коллайдера не выше LOW_COVER_HEIGHT.
func _is_low_cover_body(body: CollisionObject3D) -> bool:
	if body.has_method(&"is_low_cover"):
		return bool(body.call(&"is_low_cover"))
	for child in body.get_children():
		if not (child is CollisionShape3D):
			continue
		var shape := (child as CollisionShape3D).shape
		if shape is BoxShape3D:
			return (shape as BoxShape3D).size.y <= Config.LOW_COVER_HEIGHT + 0.05
		if shape is CylinderShape3D:
			return (shape as CylinderShape3D).height <= Config.LOW_COVER_HEIGHT + 0.05
	return false


## Плавно ведёт прозрачность к цели и возвращает непрозрачность тем, кого больше не закрывают.
func _lerp(delta: float) -> void:
	var speed := 1.0 / maxf(0.05, Config.FADE_TIME)
	var seen: Dictionary = { }
	for body: Variant in _want.keys():
		if body == null or not is_instance_valid(body):
			continue
		seen[body] = true
		var t := float(_blend.get(body, 0.0))
		t = minf(1.0, t + delta * speed)
		_blend[body] = t
		_paint(body as Node, t)
	var drop: Array = []
	for body: Variant in _blend.keys():
		if seen.has(body):
			continue
		if body == null or not is_instance_valid(body):
			drop.append(body)
			continue
		var t := float(_blend[body]) - delta * speed
		if t <= 0.0:
			_paint(body as Node, 0.0)
			drop.append(body)
		else:
			_blend[body] = t
			_paint(body as Node, t)
	for body: Variant in drop:
		_blend.erase(body)
	fading.clear()
	for body: Variant in _want.keys():
		if body != null and is_instance_valid(body):
			fading.append(body as Node)


## Ставит альфу сеток тела и метки fade_alpha, fade_on.
func _paint(body: Node, t: float) -> void:
	var alpha := lerpf(1.0, Config.FADE_ALPHA, clampf(t, 0.0, 1.0))
	for child in body.get_children():
		if not (child is MeshInstance3D):
			continue
		var mesh := child as MeshInstance3D
		var mat := mesh.material_override as StandardMaterial3D
		if mat == null:
			continue
		mat.transparency = StandardMaterial3D.TRANSPARENCY_ALPHA
		var color := mat.albedo_color
		color.a = alpha
		mat.albedo_color = color
	body.set_meta(&"fade_alpha", alpha)
	body.set_meta(&"fade_on", t > 0.5)
