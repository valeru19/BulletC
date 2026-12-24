## Прозрачность камеры: пороги 70%/85%, alpha 0,1, FADE_MAX, без влияния на урон.
## Док: docs/IMPLEMENTED.md › Арены. Проверка, в игру не входит
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const FadeScript := preload("res://scripts/world/cover/cover_fade.gd")
const EffectsScript := preload("res://scripts/fx/effects.gd")
const CoverKit := preload("res://scripts/world/cover/cover_kit.gd")

var _phase := 0
var _world: Node3D
var _fade: Node
var _fx: Node
var _cam: Camera3D
var _player: CharacterBody3D
var _bad := 0


class Probe extends CharacterBody3D:
	var taken: int = 0
	var hp: int = 100


	func take_damage(amount: int, _src: String = "") -> void:
		taken += amount
		hp -= amount


	func hurt(amount: int, _kind: StringName, _dir: Vector3) -> void:
		taken += amount
		hp -= amount


func _process(_delta: float) -> bool:
	if _phase == 0:
		_world = Node3D.new()
		root.add_child(_world)
		_fx = Node.new()
		_fx.set_script(EffectsScript)
		_world.add_child(_fx)
		_fade = Node.new()
		_fade.set_script(FadeScript)
		_world.add_child(_fade)
		_cam = Camera3D.new()
		_world.add_child(_cam)
		_cam.add_to_group(&"camera")
		_player = Probe.new()
		_player.collision_layer = Config.LAYER_PLAYER
		_player.collision_mask = 0
		_player.add_to_group(&"player")
		_player.position = Vector3(0.0, 0.8, 0.0)
		var cap := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.35
		cap.shape = sph
		_player.add_child(cap)
		_world.add_child(_player)
		_aim_cam()
		_phase = 1
		return false
	if _phase == 1:
		_bad += _blocked()
		_bad += _edge()
		_bad += _roof()
		_bad += _wall()
		_bad += _capital()
		_bad += _cap()
		_bad += _combat()
		_bad += _night()
		print("FADE bad=%d" % _bad)
		if _bad != 0:
			quit(1)
			return true
		print("FADE_EXIT 0")
		quit(0)
		return true
	return true


func _aim_cam() -> void:
	_cam.global_position = _player.global_position + Config.camera_offset_at(Config.CAMERA_DISTANCE)
	_cam.look_at(_player.global_position, Vector3.UP)


func _mid() -> Vector3:
	return (_cam.global_position + _player.global_position) * 0.5


func _blocked() -> int:
	_aim_cam()
	var cover := _box(_mid(), Vector3(6.0, 6.0, 2.4), Config.LAYER_COVER, &"covers")
	_fade.call(&"scan_now")
	var on := bool(cover.get_meta(&"fade_on", false))
	var a := float(cover.get_meta(&"fade_alpha", 1.0))
	print("FADE blocked on=%s a=%.2f" % [str(on), a])
	if not on:
		return _fail("ящик за игроком не прозрачен")
	if absf(a - Config.FADE_ALPHA) > 0.02:
		return _fail("alpha не 0,1: %.2f" % a)
	cover.free()
	return 0


func _edge() -> int:
	_aim_cam()
	var side := _mid() + Vector3(8.0, 0.0, 0.0)
	var cover := _box(side, Vector3(1.2, 1.4, 1.2), Config.LAYER_COVER, &"covers")
	_fade.call(&"scan_now")
	var on := bool(cover.get_meta(&"fade_on", false))
	print("FADE edge on=%s" % str(on))
	if on:
		return _fail("край ящика сделал прозрачность")
	cover.free()
	return 0


func _roof() -> int:
	CoverKit.place(_world, Vector3(0.0, 0.0, 0.0), { "material_id": &"wood" }, &"roof")
	_player.position = Vector3(0.0, 0.8, 0.0)
	_aim_cam()
	_fade.call(&"scan_now")
	var roof: Node = CoverKit.roof_over(self, _player.global_position)
	if roof == null:
		return _fail("крыша не стоит")
	var on := bool(roof.get_meta(&"fade_on", false))
	print("FADE roof on=%s" % str(on))
	if not on:
		return _fail("крыша над игроком не прозрачна")
	_clear_covers()
	_player.position = Vector3(0.0, 0.8, 0.0)
	_aim_cam()
	return 0


func _wall() -> int:
	_aim_cam()
	var wall := _box(_mid(), Vector3(8.0, 8.0, 0.6), Config.LAYER_WORLD, &"arena_shell")
	_fade.call(&"scan_now")
	var on := bool(wall.get_meta(&"fade_on", false))
	print("FADE wall on=%s" % str(on))
	if not on:
		return _fail("стена >85% не прозрачна")
	wall.free()
	var slim := _box(
		_mid() + Vector3(7.0, 0.0, 0.0),
		Vector3(1.0, 2.0, 0.4),
		Config.LAYER_WORLD,
		&"arena_shell",
	)
	_fade.call(&"scan_now")
	var slim_on := bool(slim.get_meta(&"fade_on", false))
	if slim_on:
		return _fail("узкая стена стала прозрачной")
	slim.free()
	return 0


func _capital() -> int:
	_aim_cam()
	var wall := _box(
		_mid(),
		Vector3(8.0, Config.PARTITION_HEIGHT, 0.28),
		Config.LAYER_WORLD,
		&"arena_shell",
	)
	wall.set_meta(&"partition", true)
	_fade.call(&"scan_now")
	var on := bool(wall.get_meta(&"fade_on", false))
	var a := float(wall.get_meta(&"fade_alpha", 1.0))
	print("FADE capital on=%s a=%.2f" % [str(on), a])
	if not on:
		wall.free()
		return _fail("капитальная перегородка не прозрачна")
	if absf(a - Config.FADE_ALPHA) > 0.02:
		wall.free()
		return _fail("капитальная перегородка alpha не 0,1: %.2f" % a)
	wall.free()
	return 0


func _cap() -> int:
	var boxes: Array[Node] = []
	_aim_cam()
	var mid := _mid()
	for i: int in 10:
		boxes.append(
			_box(
				mid + Vector3(0.0, 0.0, float(i) * 0.15),
				Vector3(4.0, 4.0, 0.25),
				Config.LAYER_COVER,
				&"covers",
			)
		)
	_fade.call(&"scan_now")
	var n: int = (_fade.get("fading") as Array).size()
	print("FADE cap=%d" % n)
	if n > Config.FADE_MAX:
		return _fail("прозрачных больше FADE_MAX: %d" % n)
	_clear_covers()
	return 0


func _combat() -> int:
	_player.position = Vector3(12.0, 0.8, 12.0)
	var cover := _box(Vector3(0.0, 0.7, 2.0), Vector3(1.6, 1.4, 1.6), Config.LAYER_COVER, &"covers")
	_fade.call(&"scan_now")
	var probe := Probe.new()
	probe.collision_layer = Config.LAYER_ENEMY
	probe.collision_mask = 0
	probe.add_to_group(&"enemies")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.35
	shape.shape = sphere
	probe.add_child(shape)
	probe.position = Vector3(0.0, 0.7, 4.0)
	_world.add_child(probe)
	_fx.call(&"explode_tuned", Vector3(0.0, 0.7, 0.0), _fx, 5.0, 90, Config.PLAYER_GRENADE_COVER)
	var hit: int = probe.taken
	print("FADE blast=%d" % hit)
	if hit <= 0:
		return _fail("прозрачность сняла защиту взрыва")
	probe.free()
	cover.free()
	_player.position = Vector3(0.0, 0.8, 0.0)
	return 0


func _night() -> int:
	_aim_cam()
	var cover := _box(_mid(), Vector3(6.0, 6.0, 2.4), Config.LAYER_COVER, &"covers")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.1, 0.1, 1.0)
	mat.emission_energy_multiplier = 0.0
	(cover.get_child(1) as MeshInstance3D).material_override = mat
	_fade.call(&"scan_now")
	var on := bool(cover.get_meta(&"fade_on", false))
	var emit := mat.emission_energy_multiplier
	print("FADE night on=%s emit=%.2f" % [str(on), emit])
	if not on:
		return _fail("ночь сняла прозрачность")
	if emit != 0.0:
		return _fail("прозрачность зажгла тёмный объект")
	cover.free()
	return 0


func _box(at: Vector3, size: Vector3, layer: int, group: StringName) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = at
	body.add_to_group(group)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(shape_node)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.5, 0.5, 1.0)
	mesh.material_override = mat
	body.add_child(mesh)
	_world.add_child(body)
	return body


func _clear_covers() -> void:
	for node in get_nodes_in_group(&"covers"):
		if is_instance_valid(node):
			node.free()


func _fail(text: String) -> int:
	push_error(text)
	return 1
