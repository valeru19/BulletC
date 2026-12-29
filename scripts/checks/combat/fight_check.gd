## Щит, пластина тяжёлого, высота роя, турель, голова, самоурон, огонь и командиры.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, harm.gd, enemy_profile.gd, enemy_special.gd, fixture.gd, player.gd, bullet.gd, relics.gd, boss.gd.
## Док: docs/DESIGN_BIBLE.md › 6. Враги.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает harm.gd (расчёт урона).
const Harm := preload("res://scripts/combat/harm.gd")
## Подключает enemy_profile.gd.
const Profile := preload("res://scripts/actors/enemies/roles/enemy_profile.gd")
## Подключает enemy_special.gd.
const Special := preload("res://scripts/actors/enemies/roles/enemy_special.gd")
## Подключает fixture.gd.
const Fixture := preload("res://scripts/world/hazards/fixture.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")
## Подключает bullet.gd.
const BulletScript := preload("res://scripts/combat/bullet.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")
## Подключает boss.gd.
const Boss := preload("res://scripts/actors/boss.gd")


## Гоняет щит, тяжёлого, рой, турель, голову, взрывы, огонь и командиров.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _shield()
	bad += _heavy()
	bad += _swarm_height()
	bad += _turret()
	bad += _head_hit()
	bad += _self_blast()
	bad += _ignite_block()
	bad += _burn_kill()
	bad += _real_commanders()
	for child in root.get_children():
		child.free()
	print("FIGHT bad=%d" % bad)
	if bad > 0:
		push_error("бой разошёлся с правилами")
		quit(1)
		return true
	print("FIGHT_EXIT 0")
	quit(0)
	return true


## Поворачивает тело к +Z и возвращает направление взгляда.
func _aim(body: Node3D) -> Vector3:
	body.look_at(body.global_position + Vector3(0.0, 0.0, 4.0), Vector3.UP)
	return -body.global_transform.basis.z


## Удар в лицо щита ест пул; сбоку и в спину урон идёт в здоровье.
func _shield() -> int:
	var face := _body(Profile, &"shield", Config.SHIELD_HP)
	var facing := _aim(face)
	face.call(&"absorb_hit", Config.AP_DAMAGE, -facing, 0, true)
	if int(face.get(&"hp")) != Config.SHIELD_HP:
		push_error("щит пропустил удар в лицо в тело")
		return 1
	if int(face.get(&"shield_hp")) != Config.SHIELD_POOL - Config.AP_DAMAGE:
		push_error("щит не забрал удар в пул, осталось %d" % int(face.get(&"shield_hp")))
		return 1
	var flank := _body(Profile, &"shield", Config.SHIELD_HP)
	var side_facing := _aim(flank)
	flank.call(&"absorb_hit", Config.AP_DAMAGE, side_facing.cross(Vector3.UP).normalized(), 0, true)
	if int(flank.get(&"hp")) != Config.SHIELD_HP - Config.AP_DAMAGE:
		push_error("сбоку щит держит удар")
		return 1
	var rear := _body(Profile, &"shield", Config.SHIELD_HP)
	var back_facing := _aim(rear)
	rear.call(&"absorb_hit", Config.AP_DAMAGE, back_facing, 0, true)
	if int(rear.get(&"hp")) != Config.SHIELD_HP - Config.AP_DAMAGE:
		push_error("в спину щит не пускает урон")
		return 1
	return 0


## Пластина груди тяжёлого, FMJ и AP в спину, аффиксы plate и raw.
func _heavy() -> int:
	var heavy := _body(Profile, &"heavy", Config.HEAVY_HP)
	var facing := _aim(heavy)
	heavy.call(&"absorb_hit", Config.AP_DAMAGE, -facing, 0, false)
	var armored := maxi(
		1,
		int(round(float(Config.AP_DAMAGE) * Harm.resist(Config.HEAVY_ARMOR, &"fmj"))),
	)
	var plate_left := Config.HEAVY_PLATE_FRONT - maxi(
		1,
		int(round(float(armored) * Config.PLATE_FMJ)),
	)
	if int(heavy.get(&"hp")) != Config.HEAVY_HP or int(heavy.get(&"plate_front")) != plate_left:
		push_error(
			"пластина груди не приняла FMJ, hp=%d plate=%d"
			% [int(heavy.get(&"hp")), int(heavy.get(&"plate_front"))]
		)
		return 1
	heavy.call(&"absorb_hit", Config.AP_DAMAGE, facing, 0, false)
	var fmj := int(round(float(Config.AP_DAMAGE) * (1.0 - Config.HEAVY_ARMOR)))
	if int(heavy.get(&"hp")) != Config.HEAVY_HP - fmj:
		push_error("FMJ в спину снял %d, ждали %d" % [Config.HEAVY_HP - int(heavy.get(&"hp")), fmj])
		return 1
	heavy.call(&"absorb_hit", Config.AP_DAMAGE, facing, 0, true)
	var ap := int(
		round(float(Config.AP_DAMAGE) * (1.0 - Config.HEAVY_ARMOR * (1.0 - Config.AP_ARMOR_IGNORE)))
	)
	if int(heavy.get(&"hp")) != Config.HEAVY_HP - fmj - ap:
		push_error("AP в спину снял не %d" % ap)
		return 1
	var plated := _body(Profile, &"heavy", 10, [&"plate"])
	plated.call(&"take_damage", 4)
	if int(plated.get(&"hp")) != 10:
		push_error("пластина не съела первый удар")
		return 1
	plated.call(&"take_damage", 4)
	if int(plated.get(&"hp")) != 6:
		push_error("вторая пуля после пластины не прошла")
		return 1
	var raw := _body(Profile, &"heavy", 10, [&"raw"])
	raw.set_meta(&"hit_raw", true)
	raw.call(&"take_damage", 4)
	if int(raw.get(&"hp")) != 9:
		push_error("аффикс сырой обнулил или не срезал урон, hp=%d" % int(raw.get(&"hp")))
		return 1
	return 0


## Живая стойка SWARM_STAND, шар на высоте пули. y=0 только в старом стенде.
func _swarm_height() -> int:
	var swarm := _body(Special, &"swarm", Config.SWARM_HP)
	swarm.call(&"_lock_y")
	var top := -1.0
	var bottom := 99.0
	for child in swarm.get_children():
		if not child is CollisionShape3D:
			continue
		var shape_node := child as CollisionShape3D
		var center := swarm.global_position.y + shape_node.position.y
		var capsule := shape_node.shape as CapsuleShape3D
		if capsule != null:
			top = center + capsule.height * 0.5
			bottom = center - capsule.height * 0.5
			continue
		var ball := shape_node.shape as SphereShape3D
		if ball != null:
			top = center + ball.radius
			bottom = center - ball.radius
			print(
				"SWARM live_stand=%.2f ball_center=%.2f bullet=%.2f"
				% [swarm.global_position.y, center, Config.BULLET_HEIGHT]
			)
			if absf(center - Config.BULLET_HEIGHT) > 0.05:
				push_error("шар роя не на высоте пули")
				return 1
	if bottom > Config.BULLET_HEIGHT or top < Config.BULLET_HEIGHT:
		push_error(
			"рой не пересекает высоту пули %.2f, стойка %.2f..%.2f"
			% [Config.BULLET_HEIGHT, bottom, top]
		)
		return 1
	return 0


## Враждебная турель не целится во врага; после capture целится; после calm молчит.
func _turret() -> int:
	var turret := StaticBody3D.new()
	turret.set_script(Fixture)
	turret.set(&"mode", &"turret")
	root.add_child(turret)
	turret.set_physics_process(false)
	turret.global_position = Vector3(0.0, 0.0, -6.0)
	var bait := _body(Special, &"swarm", 3)
	bait.global_position = Vector3(0.0, Config.SWARM_STAND, -2.0)
	turret.set(&"_clock", 2.0)
	turret.call(&"_physics_process", 0.0)
	if bool(turret.get(&"_aiming")):
		push_error("враждебная турель целится во врага")
		return 1
	turret.call(&"capture")
	turret.set(&"_clock", 2.0)
	turret.call(&"_physics_process", 0.0)
	if not bool(turret.get(&"_aiming")):
		push_error("перехваченная турель не взяла врага")
		return 1
	turret.call(&"calm")
	turret.set(&"_clock", 5.0)
	turret.call(&"_physics_process", 0.0)
	if bool(turret.get(&"_aiming")) or bool(turret.get(&"_aim_player")):
		push_error("после выключения турель снова целится")
		return 1
	return 0


## Верх капсулы — голова для DMR и снайперской, не для револьвера; урон DMR с множителем головы.
func _head_hit() -> int:
	var body := _body(Profile, &"runner", 200)
	body.global_position = Vector3.ZERO
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	root.add_child(bullet)
	bullet.set(&"from_player", true)
	bullet.set(&"_gun", &"dmr")
	bullet.set(&"damage", int(Relics.slot(&"dmr").get("damage", 38)))
	bullet.global_position = Vector3(0.0, Config.ENEMY_HEIGHT * 0.35, 0.0)
	bullet.set_meta(&"born", Vector3(0.0, Config.ENEMY_HEIGHT * 0.35, 15.0))
	if not bool(bullet.call(&"_is_head", body)):
		bullet.free()
		return _fail("верх капсулы DMR не голова")
	bullet.set(&"_gun", &"sniper_rifle")
	if not bool(bullet.call(&"_is_head", body)):
		bullet.free()
		return _fail("верх капсулы снайперской не голова")
	bullet.set(&"_gun", &"revolver")
	if bool(bullet.call(&"_is_head", body)):
		bullet.free()
		return _fail("револьвер получил множитель головы")
	bullet.set(&"_gun", &"dmr")
	var before := int(body.get(&"hp"))
	bullet.call(&"_damage_once", body)
	var lost := before - int(body.get(&"hp"))
	var want := maxi(1, int(round(float(Relics.slot(&"dmr").get("damage", 38)) * 1.5)))
	bullet.free()
	if lost != want:
		return _fail("попадание в голову DMR сняло %d, ждали %d" % [lost, want])
	return 0


## Свой взрыв снимает урон без множителей flow; чужой взрыв проходит множитель.
func _self_blast() -> int:
	var flow := Node.new()
	flow.set_script(DummyFlow)
	flow.add_to_group(&"flow")
	root.add_child(flow)
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.add_to_group(&"player")
	root.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	player.set(&"hp", 100)
	player.call(&"take_damage", 40, "свой взрыв")
	if int(player.get(&"hp")) != 60:
		flow.free()
		return _fail("свой взрыв не 40 без множителей, hp=%d" % int(player.get(&"hp")))
	player.set(&"hp", 100)
	player.call(&"take_damage", 18, "взрыв")
	if int(player.get(&"hp")) != 64:
		flow.free()
		return _fail("вражеский взрыв не прошёл множитель, hp=%d" % int(player.get(&"hp")))
	flow.free()
	return 0


## Зажигательная не проходит щит и пластину в здоровье, но ставит burn; тик огня снимает здоровье.
func _ignite_block() -> int:
	var face := _body(Profile, &"shield", Config.SHIELD_HP)
	var facing := _aim(face)
	var bullet := _fire_round(face, -facing)
	if int(face.get(&"hp")) != Config.SHIELD_HP:
		bullet.free()
		return _fail("щит пропустил зажигательную в тело")
	if float(face.get_meta(&"burn", 0.0)) <= 0.0:
		bullet.free()
		return _fail("щит не загорелся от зажигательной")
	Harm.burn_tick(face, 1.0)
	if int(face.get(&"hp")) >= Config.SHIELD_HP:
		bullet.free()
		return _fail("тик огня не снял HP сквозь щит")
	bullet.free()
	var heavy := _body(Profile, &"heavy", Config.HEAVY_HP)
	_aim(heavy)
	var shot := _fire_round(heavy, -_aim(heavy))
	if int(heavy.get(&"hp")) != Config.HEAVY_HP:
		shot.free()
		return _fail("пластина тяжёлого пропустила зажигательную в HP")
	if float(heavy.get_meta(&"burn", 0.0)) <= 0.0:
		shot.free()
		return _fail("тяжёлый с пластиной не загорелся")
	shot.free()
	return 0


## Прогоняет _one_commander для boss_0 и mini_0.
func _real_commanders() -> int:
	var bad := _one_commander(&"boss_0", Config.BOSS_HP)
	if bad != 0:
		return bad
	return _one_commander(&"mini_0", Config.MINI_HP)


## Живой командир: AP и огонь через пластину, потолки удара, смерть от горения один раз.
func _one_commander(kind: StringName, hp: int) -> int:
	for old: Node in root.get_tree().get_nodes_in_group(&"waves"):
		old.remove_from_group(&"waves")
	for old: Node in root.get_tree().get_nodes_in_group(&"bus"):
		old.remove_from_group(&"bus")
	var waves := Node.new()
	waves.set_script(DummyWaves)
	waves.add_to_group(&"waves")
	root.add_child(waves)
	var bus := Node.new()
	bus.set_script(DummyBus)
	root.add_child(bus)
	var body := _commander(kind, hp)
	var facing := _aim(body)
	var ap := _fire_letter(body, -facing, "a", true)
	if String(body.get(&"last_hit_kind")) != "ap":
		ap.free()
		return _fail("%s take_damage/hurt потерял AP" % kind)
	if int(body.get(&"hp")) != hp:
		ap.free()
		return _fail("%s AP пробил пластину в HP" % kind)
	ap.free()
	var fire := _fire_letter(body, -facing, "f", false)
	if int(body.get(&"hp")) != hp:
		fire.free()
		return _fail("%s зажигательная пробила пластину в HP" % kind)
	if float(body.get_meta(&"burn", 0.0)) <= 0.0:
		fire.free()
		return _fail("%s не загорелся через пластину" % kind)
	fire.free()
	body.call(&"hurt", 999999, &"fmj", -facing)
	var lost_plate := hp - int(body.get(&"hp"))
	var cap_plate := int(floor(float(hp) * Config.BOSS_HIT_CAP))
	if lost_plate > cap_plate:
		return _fail("%s потолок 4%%: %d > %d" % [kind, lost_plate, cap_plate])
	body.set(&"plate_front", 0)
	body.set(&"plate_side", 0)
	body.set(&"hp", hp)
	body.set(&"_max_hp", hp)
	body.call(&"hurt", 999999, &"fmj", -facing)
	var lost_weak := hp - int(body.get(&"hp"))
	var cap_weak := int(floor(float(hp) * Config.BOSS_HIT_CAP_WEAK))
	if lost_weak > cap_weak or int(body.get(&"hp")) <= 0:
		return _fail("%s потолок 8%%: %d > %d" % [kind, lost_weak, cap_weak])
	body.set(&"plate_front", 0)
	body.set(&"plate_side", 0)
	body.set(&"hp", hp)
	body.set(&"_max_hp", hp)
	body.call(&"hurt", 999999, &"fmj", -facing)
	if int(body.get(&"hp")) != hp - mini(lost_weak, hp - 1) and int(body.get(&"hp")) <= 0:
		return _fail("%s погиб с полного здоровья одним ударом" % kind)
	if int(body.get(&"hp")) <= 0:
		return _fail("%s погиб с полного здоровья одним ударом" % kind)
	body.set(&"hp", 2)
	body.set_meta(&"burn", 0.0)
	Harm.ignite(body)
	Harm.burn_tick(body, 1.0)
	if int(body.get(&"hp")) > 0 or not body.is_queued_for_deletion():
		return _fail("%s не умер от горения" % kind)
	if int(waves.get(&"died")) != 1:
		return _fail("%s смерть от огня не закрыла волну" % kind)
	if int(bus.get(&"kills")) != 1:
		return _fail("%s смерть от огня не дала enemy_killed" % kind)
	if is_instance_valid(body):
		body.call(&"_die")
	if int(waves.get(&"died")) != 1 or int(bus.get(&"kills")) != 1:
		return _fail("%s повторная смерть от огня" % kind)
	return 0


## Создаёт командира kind с пластиной BOSS_PLATE и выключенной физикой.
func _commander(kind: StringName, hp: int) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.set_script(Boss)
	body.set(&"kind", kind)
	body.set(&"hp", hp)
	body.set(&"phases", 2 if String(kind).begins_with("mini") else 3)
	root.add_child(body)
	body.set_physics_process(false)
	body.set_process(false)
	body.set(&"hp", hp)
	body.set(&"_max_hp", hp)
	body.set(&"plate_front", Config.BOSS_PLATE)
	body.set(&"plate_side", 0)
	body.set(&"armor", 0.0)
	return body


## Пуля штурмовой с буквой letter бьёт цель target через _damage_once.
func _fire_letter(target: Node3D, travel: Vector3, letter: String, is_ap: bool) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	root.add_child(bullet)
	bullet.set(&"from_player", true)
	bullet.set(&"_gun", &"rifle")
	bullet.set(&"damage", Config.AP_DAMAGE)
	bullet.set(&"is_ap", is_ap)
	bullet.set(&"direction", travel)
	bullet.set_meta(&"round_kind", letter)
	bullet.set_meta(&"born", target.global_position + Vector3(0.0, 0.0, 15.0))
	bullet.global_position = target.global_position + Vector3(0.0, Config.ENEMY_HEIGHT * 0.35, 0.0)
	bullet.call(&"_damage_once", target)
	return bullet


## Зажигательная пуля штурмовой бьёт цель target через _damage_once.
func _fire_round(target: Node3D, travel: Vector3) -> Node:
	var bullet := CharacterBody3D.new()
	bullet.set_script(BulletScript)
	root.add_child(bullet)
	bullet.set(&"from_player", true)
	bullet.set(&"_gun", &"rifle")
	bullet.set(&"damage", Config.AP_DAMAGE)
	bullet.set(&"direction", travel)
	bullet.set_meta(&"round_kind", "f")
	bullet.set_meta(&"born", target.global_position + Vector3(0.0, 0.0, 15.0))
	bullet.global_position = target.global_position + Vector3(0.0, Config.ENEMY_HEIGHT * 0.35, 0.0)
	bullet.call(&"_damage_once", target)
	return bullet


## Тик огня убивает рядового, снимает с волны и шлёт enemy_killed один раз.
func _burn_kill() -> int:
	var waves := Node.new()
	waves.set_script(DummyWaves)
	waves.add_to_group(&"waves")
	root.add_child(waves)
	var bus := Node.new()
	bus.set_script(DummyBus)
	bus.add_to_group(&"bus")
	root.add_child(bus)
	var body := _body(Profile, &"runner", 5)
	Harm.ignite(body)
	Harm.burn_tick(body, 1.0)
	if int(body.get(&"hp")) > 0 or not body.is_queued_for_deletion():
		return _fail("тик огня не убил")
	if int(waves.get(&"died")) != 1:
		return _fail("смерть от огня не сняла с волны")
	if int(bus.get(&"kills")) != 1:
		return _fail("смерть от огня не дала enemy_killed")
	body.call(&"_die")
	if int(waves.get(&"died")) != 1 or int(bus.get(&"kills")) != 1:
		return _fail("повторная смерть от огня")
	return 0


## Печатает ошибку и возвращает 1.
func _fail(text: String) -> int:
	push_error(text)
	return 1


## Заглушка flow: множители урона 2 и 3, чтобы отличить свой взрыв от чужого.
class DummyFlow extends Node:
	## Множитель урона объекта.
	func damage_mult() -> float:
		return 2.0


	## Множитель повышенной сложности.
	func hard_damage_mult() -> float:
		return 3.0


## Заглушка волн: считает вызовы enemy_died.
class DummyWaves extends Node:
	var died: int = 0


	## Увеличивает счётчик смертей.
	func enemy_died() -> void:
		died += 1


## Заглушка шины: считает сигнал enemy_killed.
class DummyBus extends Node:
	var kills: int = 0
	signal enemy_killed(kind: StringName, place: Vector3, by_ap: bool)


	## Кладёт узел в группу bus и слушает enemy_killed.
	func _ready() -> void:
		add_to_group(&"bus")
		enemy_killed.connect(_on_kill)


	## Увеличивает счётчик убийств.
	func _on_kill(_kind: StringName, _place: Vector3, _by_ap: bool) -> void:
		kills += 1


## Создаёт тело с скриптом роли, behavior и hp; при marks ставит affixes.
func _body(script: Script, behavior: StringName, hp: int, marks: Array = []) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.set_script(script)
	body.set(&"behavior", behavior)
	body.set(&"kind", behavior)
	body.set(&"hp", hp)
	if not marks.is_empty():
		body.set(&"affixes", marks)
	root.add_child(body)
	body.set_physics_process(false)
	return body
