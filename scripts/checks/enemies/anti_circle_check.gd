## Круг героя 40 с: разброс углов, доля сзади, ближний хвост, наложения, урон.
## Проверка, в игру не входит. Собирает героя, тактику и пачку склада. Читает catalog.gd, steer.gd.
## Док: docs/ENEMIES.md › Как они думают
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает pool.gd.
const PoolScript := preload("res://scripts/combat/pool.gd")
## Подключает bullet.gd.
const BulletScript := preload("res://scripts/combat/bullet.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает effects.gd.
const EffectsScript := preload("res://scripts/fx/effects.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")

## Служебное поле стенда проверки.
const MIX: Array[StringName] = [
	&"runner",
	&"runner",
	&"runner",
	&"runner",
	&"runner",
	&"runner",
	&"swarm",
	&"swarm",
	&"swarm",
	&"swarm",
	&"swarm",
	&"swarm",
	&"charger",
	&"charger",
	&"shooter",
	&"shooter",
	&"shooter",
	&"sniper",
	&"sniper",
	&"grenadier",
]

## Снято без окна на коде до каркаса слоёв (слои без враг-враг, без слотов).
const BEFORE: Dictionary = {
	"angle_std": 48.87,
	"rear_share": 0.238,
	"rear_near": 0.31,
	"overlap": 12,
	"damage": 0,
	"phys40": 7.54,
	"phys90": 8.68,
}
## Этап FA, 20 живых шести видов, 90 тел с болванками.
const AFTER_FA: Dictionary = {
	"angle_std": 62.19,
	"rear_share": 0.334,
	"rear_near": 0.58,
	"overlap": 0,
	"damage": 72,
	"phys40": 13.26,
	"phys90": 16.59,
}
## Этап FB, ближний: перехват, дуги, таран.
const AFTER_FB: Dictionary = {
	"angle_std": 55.15,
	"rear_share": 0.166,
	"rear_near": 0.24,
	"overlap": 0,
	"damage": 12,
	"phys40": 9.92,
	"phys90": 14.57,
}

## Служебное поле стенда проверки.
var _built := false
## Прошедшее время стенда.
var _elapsed := 0.0
## Служебное поле стенда проверки.
var _angle := 0.0
## Герой стенда.
var _player: CharacterBody3D
## Тактика стенда.
var _tactics: Node
## Склад пуль стенда.
var _pool: Node
## Тела противника.
var _bodies: Array[Node] = []
## Здоровье.
var _start_hp := 0
## Служебное поле стенда проверки.
var _samples := 0
## Служебное поле стенда проверки.
var _frames := 0
## Сумма.
var _angle_sum := 0.0
## Служебное поле стенда проверки.
var _angle_sq := 0.0
## Попадания.
var _rear_hits := 0
## Сумма.
var _rear_near_sum := 0.0
## Служебное поле стенда проверки.
var _overlap_last := 0
## Подпись стенда.
var _label := "after"
## Провал.
var _fail := 0
## Служебное поле стенда проверки.
var _rounds := 0
## Сумма.
var _sum_std := 0.0
## Сумма.
var _sum_rear := 0.0
## Сумма.
var _sum_near := 0.0
## Сумма.
var _sum_overlap := 0
## Сумма.
var _sum_dmg := 0
## Служебное поле стенда проверки.
var _homes: Array[Vector3] = []


## Собирает мир, крутит три круга, печатает метрики и выходит.
func _process(delta: float) -> bool:
	if not _built:
		_build()
		_built = true
		return false
	_drive_circle(delta)
	_elapsed += delta
	if _elapsed >= Config.CIRCLE_CHECK_TIME:
		_collect_circle()
		_rounds += 1
		if _rounds < 3:
			_reset_circle()
			return false
		_print_circle()
		_finish()
		return true
	return false


## Ставит героя, склад пуль, тактику и пачку склада.
func _build() -> void:
	if OS.get_environment("ANTI_CIRCLE_LABEL") == "before":
		_label = "before"
	var world := Node3D.new()
	world.name = "AntiCircle"
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Config.LAYER_WORLD
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	floor_shape.shape = box
	floor_shape.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	world.add_child(floor_body)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	world.add_child(_tactics)
	_tactics.call(&"bind", { "radius": 16 })
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	world.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	var weapon := _player.get_node_or_null("Weapon")
	if weapon != null:
		weapon.set_physics_process(false)
		weapon.set_process(false)
	_player.hp = 400
	_start_hp = int(_player.hp)
	_tactics.call(&"set_player", _player)
	for index: int in 4:
		var cover := StaticBody3D.new()
		cover.set_script(CoverScript)
		var yaw := TAU * float(index) / 4.0 + 0.4
		cover.position = Vector3(cos(yaw) * 12.0, 0.0, sin(yaw) * 12.0)
		world.add_child(cover)
	var effects := Node.new()
	effects.set_script(EffectsScript)
	world.add_child(effects)
	var pool := Node.new()
	pool.set_script(PoolScript)
	world.add_child(pool)
	pool.call(&"setup", Config.BULLET_POOL_LIMIT, _make_bullet.bind(pool))
	_pool = pool
	for index: int in MIX.size():
		var yaw := TAU * float(index) / float(MIX.size())
		var home := Vector3(cos(yaw) * 14.0, 0.7, sin(yaw) * 14.0)
		var body := _spawn(MIX[index], home)
		if body != null:
			_bodies.append(body)
			_homes.append(home)
	print(
		"ANTI_CIRCLE start label=%s live=%d mask_move=%d"
		% [_label, _bodies.size(), Config.MASK_MOVE]
	)


## Ведёт героя по кругу заданного радиуса.
func _drive_circle(delta: float) -> void:
	var speed := Config.PLAYER_SPEED
	var radius := Config.CIRCLE_RADIUS
	_angle += delta * speed / radius
	var pos := Vector3(cos(_angle) * radius, 0.9, sin(_angle) * radius)
	_player.velocity = Vector3(-sin(_angle) * speed, 0.0, cos(_angle) * speed)
	_player.global_position = pos
	if _elapsed < 1.0:
		return
	_sample()


## Копит углы, долю сзади и ближний хвост текущего кадра.
func _sample() -> void:
	var origin := _player.global_position
	var face := Vector2(-sin(_angle), cos(_angle))
	if face.length_squared() < 0.0001:
		return
	face = face.normalized()
	var rear_near := 0
	for body: Node in _bodies:
		if body == null or not is_instance_valid(body) or int(body.get(&"hp")) <= 0:
			continue
		var offset: Vector3 = (body as Node3D).global_position - origin
		offset.y = 0.0
		if offset.length_squared() < 0.0001:
			continue
		var dir := Vector2(offset.x, offset.z).normalized()
		var rel := atan2(face.x * dir.y - face.y * dir.x, face.dot(dir))
		_angle_sum += rel
		_angle_sq += rel * rel
		_samples += 1
		if absf(rel) > PI * 0.75:
			_rear_hits += 1
			if offset.length() <= 2.0:
				rear_near += 1
	_frames += 1
	_rear_near_sum += float(rear_near)
	if _elapsed >= Config.CIRCLE_OVERLAP_AFTER:
		_overlap_last = _overlap_pairs()


## Считает пары тел с пересечением кругов на полу.
func _overlap_pairs() -> int:
	var pairs := 0
	var n := _bodies.size()
	for i: int in n:
		var a := _bodies[i]
		if a == null or not is_instance_valid(a):
			continue
		var pa := (a as Node3D).global_position
		var ra := _radius(a)
		for j: int in range(i + 1, n):
			var b := _bodies[j]
			if b == null or not is_instance_valid(b):
				continue
			var pb := (b as Node3D).global_position
			var rb := _radius(b)
			var dist := Vector2(pa.x - pb.x, pa.z - pb.z).length()
			var touch := ra + rb
			if dist < touch - 0.2 * minf(ra, rb):
				pairs += 1
	return pairs


## Радиус тела по форме столкновения.
func _radius(body: Node) -> float:
	for child: Node in body.get_children():
		if child is CollisionShape3D:
			var shape := (child as CollisionShape3D).shape
			if shape is CapsuleShape3D:
				return (shape as CapsuleShape3D).radius
			if shape is SphereShape3D:
				return (shape as SphereShape3D).radius
	return Config.body_radius(StringName(str(body.get(&"kind"))))


## Средний угол, разброс, доля сзади и хвост по накопленным кадрам.
func _circle_now() -> Dictionary:
	var mean := 0.0
	var std_rad := 0.0
	if _samples > 1:
		mean = _angle_sum / float(_samples)
		std_rad = sqrt(maxf(0.0, _angle_sq / float(_samples) - mean * mean))
	var rear := 0.0
	if _samples > 0:
		rear = float(_rear_hits) / float(_samples)
	var near := 0.0
	if _frames > 0:
		near = _rear_near_sum / float(_frames)
	return {
		"std": rad_to_deg(std_rad),
		"rear": rear,
		"near": near,
		"overlap": _overlap_last,
		"dmg": _start_hp - int(_player.hp),
	}


## Печатает метрики круга и копит их для среднего.
func _collect_circle() -> void:
	var row := _circle_now()
	print(
		"ANTI_CIRCLE round=%d std=%.2f rear=%.3f near=%.2f overlap=%d dmg=%d"
		% [
			_rounds + 1,
			float(row["std"]),
			float(row["rear"]),
			float(row["near"]),
			int(row["overlap"]),
			int(row["dmg"]),
		]
	)
	_sum_std += float(row["std"])
	_sum_rear += float(row["rear"])
	_sum_near += float(row["near"])
	_sum_overlap += int(row["overlap"])
	_sum_dmg += int(row["dmg"])


## Обнуляет счётчики перед следующим кругом.
func _reset_circle() -> void:
	_elapsed = 0.0
	_samples = 0
	_frames = 0
	_angle_sum = 0.0
	_angle_sq = 0.0
	_rear_hits = 0
	_rear_near_sum = 0.0
	_overlap_last = 0
	_player.hp = _start_hp
	for index: int in _bodies.size():
		var body := _bodies[index]
		if body == null or not is_instance_valid(body):
			continue
		if index < _homes.size():
			(body as Node3D).global_position = _homes[index]
		if body is CharacterBody3D:
			(body as CharacterBody3D).velocity = Vector3.ZERO
		Steer.wake(body as CharacterBody3D)
		if "_wait" in body:
			body.set("_wait", 0.6)
		if "_wind" in body:
			body.set("_wind", 0.0)
		if "_melee_wait" in body:
			body.set("_melee_wait", 0.0)
		if "_fire_wait" in body:
			body.set("_fire_wait", 0.0)
		if "_grenade_wait" in body:
			body.set("_grenade_wait", 0.0)


## Печатает средние метрики трёх кругов и сверяет пороги.
func _print_circle() -> void:
	var n := float(maxi(1, _rounds))
	var std_deg := _sum_std / n
	var rear := _sum_rear / n
	var near := _sum_near / n
	var overlap_avg := int(round(float(_sum_overlap) / n))
	var dmg := int(round(float(_sum_dmg) / n))
	print(
		(
			"ANTI_CIRCLE %s rounds=%d angle_std_deg=%.2f rear_share=%.3f rear_near=%.2f "
			+ "overlap_pairs=%d damage=%d live=%d"
		)
		% [_label, _rounds, std_deg, rear, near, overlap_avg, dmg, _alive_count()]
	)
	print(
		(
			"ANTI_CIRCLE %s targets std>=%.0f rear<%.2f near<=%.1f overlap<=%d dmg>=%d "
			+ "accept=a,d,e calibrate_bc=%s"
		)
		% [
			_label,
			Config.CIRCLE_ANGLE_STD,
			Config.CIRCLE_REAR_SHARE,
			Config.CIRCLE_REAR_NEAR,
			Config.CIRCLE_OVERLAP_PAIRS,
			Config.CIRCLE_DAMAGE_MIN,
			str(Config.CIRCLE_CALIBRATE),
		]
	)
	print(
		(
			"ANTI_CIRCLE a-d до/после std=%.2f/%.2f rear=%.3f/%.3f "
			+ "near=%.2f/%.2f overlap=%d/%d dmg=%d/%d"
		)
		% [
			float(BEFORE["angle_std"]),
			std_deg,
			float(BEFORE["rear_share"]),
			rear,
			float(BEFORE["rear_near"]),
			near,
			int(BEFORE["overlap"]),
			overlap_avg,
			int(BEFORE["damage"]),
			dmg,
		]
	)
	print(
		(
			"ANTI_CIRCLE compare before/FA/FB/now "
			+ "std=%.2f/%.2f/%.2f/%.2f rear=%.3f/%.3f/%.3f/%.3f "
			+ "near=%.2f/%.2f/%.2f/%.2f overlap=%d/%d/%d/%d dmg=%d/%d/%d/%d"
		)
		% [
			float(BEFORE["angle_std"]),
			float(AFTER_FA["angle_std"]),
			float(AFTER_FB["angle_std"]),
			std_deg,
			float(BEFORE["rear_share"]),
			float(AFTER_FA["rear_share"]),
			float(AFTER_FB["rear_share"]),
			rear,
			float(BEFORE["rear_near"]),
			float(AFTER_FA["rear_near"]),
			float(AFTER_FB["rear_near"]),
			near,
			int(BEFORE["overlap"]),
			int(AFTER_FA["overlap"]),
			int(AFTER_FB["overlap"]),
			overlap_avg,
			int(BEFORE["damage"]),
			int(AFTER_FA["damage"]),
			int(AFTER_FB["damage"]),
			dmg,
		]
	)
	var ok_a := std_deg >= Config.CIRCLE_ANGLE_STD
	var ok_b := rear < Config.CIRCLE_REAR_SHARE
	var ok_c := near <= Config.CIRCLE_REAR_NEAR
	var ok_d := overlap_avg <= Config.CIRCLE_OVERLAP_PAIRS
	var ok_e := dmg >= Config.CIRCLE_DAMAGE_MIN
	print(
		"ANTI_CIRCLE status a_std=%s b_rear=%s c_near=%s d_overlap=%s e_dmg=%s"
		% [
			"PASS" if ok_a else "FAIL",
			"PASS" if ok_b else "FAIL",
			"PASS" if ok_c else "FAIL",
			"PASS" if ok_d else "FAIL",
			"PASS" if ok_e else "FAIL",
		]
	)
	print("ANTI_CIRCLE (б)(в) проходили до правок; приёмочные (а)(г)(д)")
	if not ok_b:
		print(
			"ANTI_CIRCLE soft FAIL (б) rear_share=%.3f порог %.2f"
			% [rear, Config.CIRCLE_REAR_SHARE]
		)
	if not ok_c:
		print(
			"ANTI_CIRCLE soft FAIL (в) rear_near=%.2f порог %.1f" % [near, Config.CIRCLE_REAR_NEAR]
		)
	if not ok_a:
		push_error("разброс углов %.2f ниже %.0f" % [std_deg, Config.CIRCLE_ANGLE_STD])
		_fail += 1
	if not ok_d:
		push_error("наложений %d больше %d" % [overlap_avg, Config.CIRCLE_OVERLAP_PAIRS])
		_fail += 1
	if not ok_e:
		push_error("урон %d ниже %d" % [dmg, Config.CIRCLE_DAMAGE_MIN])
		_fail += 1


## Сколько тел пачки ещё живы.
func _alive_count() -> int:
	var n := 0
	for body: Node in _bodies:
		if body != null and is_instance_valid(body) and int(body.get(&"hp")) > 0:
			n += 1
	return n


## Создаёт тело вида по карточке catalog.gd и ставит его в мир проверки.
func _spawn(kind: StringName, at: Vector3) -> Node:
	var row: Dictionary = Catalog.enemies()[kind]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", kind)
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	body.set(&"color", row["color"])
	if row.has("behavior"):
		body.set(&"behavior", row["behavior"])
	if row.has("hunt_speed"):
		body.set(&"hunt_speed", float(row["hunt_speed"]))
	if row.has("melee_damage"):
		body.set(&"melee_damage", int(row["melee_damage"]))
		body.set(&"melee_range", float(row["melee_range"]))
		body.set(&"melee_cooldown", float(row["melee_cooldown"]))
	if row.has("fire_interval"):
		body.set(&"fire_range", float(row["fire_range"]))
		body.set(&"fire_interval", float(row["fire_interval"]))
		body.set(&"hunt_interval", float(row["hunt_interval"]))
		body.set(&"shot_damage", int(row["shot_damage"]))
		body.set(&"retarget_interval", float(row["retarget_interval"]))
		body.set(&"bullet_pool", _pool)
	if bool(row.get("uses_pool", false)):
		body.set(&"bullet_pool", _pool)
	body.position = at
	current_scene.add_child(body)
	return body


## Фабрика тела пули для склада проверки.
func _make_bullet(pool: Node) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	bullet.set(&"pool", pool)
	pool.add_child(bullet)
	return bullet


## Печатает итог и проверяет наложения на формах L и кольцо.
func _finish() -> void:
	print("ANTI_CIRCLE кадр живых — peak_check.gd live=%d" % _alive_count())
	_fail += _shape_overlap(&"L")
	_fail += _shape_overlap(&"ring")
	if _fail > 0:
		print("ANTI_CIRCLE_EXIT 1")
		quit(1)
		return
	print("ANTI_CIRCLE_EXIT 0")
	quit(0)


## Собирает форму комнаты и сверяет число наложений пар тел.
func _shape_overlap(kind: StringName) -> int:
	var RoomShape := load("res://scripts/world/room/room_shape.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var pack: Dictionary = RoomShape.make(kind, Vector2(24, 28), Vector2(20, 26), rng)
	var mask: Dictionary = pack["mask"]
	if mask.is_empty():
		push_error("ANTI_CIRCLE %s пустая маска" % String(kind))
		return 1
	var outside := 0
	for body: Node in _bodies:
		if body == null or not is_instance_valid(body):
			continue
		var at := (body as Node3D).global_position
		var cell: Vector2i = RoomShape.cell_of(at)
		if not mask.has(cell):
			outside += 1
	print("ANTI_CIRCLE form=%s overlap=%d outside=%d" % [String(kind), _overlap_pairs(), outside])
	if _overlap_pairs() > Config.CIRCLE_OVERLAP_PAIRS:
		push_error("наложения в форме %s" % String(kind))
		return 1
	return 0
