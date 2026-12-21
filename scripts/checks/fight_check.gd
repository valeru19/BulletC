## Щит держит лицо, рой достаёт до пули, турель после calm молчит.
## Этап 26: проверка веера убрана вместе с самим оружием (см. docs/PHASE4_TZ.md, 1.1).
## Док: docs/DESIGN_BIBLE.md › 6. Враги. Проверка, в игру не входит
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Harm := preload("res://scripts/combat/harm.gd")
const Profile := preload("res://scripts/actors/enemy_profile.gd")
const Special := preload("res://scripts/actors/enemy_special.gd")
const Fixture := preload("res://scripts/world/fixture.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")
const BulletScript := preload("res://scripts/combat/bullet.gd")
const Relics := preload("res://scripts/data/relics.gd")


func _process(_delta: float) -> bool:
	var bad := 0
	bad += _shield()
	bad += _heavy()
	bad += _swarm_height()
	bad += _turret()
	bad += _head_hit()
	bad += _self_blast()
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


func _aim(body: Node3D) -> Vector3:
	body.look_at(body.global_position + Vector3(0.0, 0.0, 4.0), Vector3.UP)
	return -body.global_transform.basis.z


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


func _heavy() -> int:
	var heavy := _body(Profile, &"heavy", Config.HEAVY_HP)
	var facing := _aim(heavy)
	heavy.call(&"absorb_hit", Config.AP_DAMAGE, -facing, 0, false)
	var armored := maxi(1, int(round(float(Config.AP_DAMAGE) * Harm.resist(Config.HEAVY_ARMOR, &"fmj"))))
	var plate_left := Config.HEAVY_PLATE_FRONT - maxi(1, int(round(float(armored) * Config.PLATE_FMJ)))
	if int(heavy.get(&"hp")) != Config.HEAVY_HP or int(heavy.get(&"plate_front")) != plate_left:
		push_error("пластина груди не приняла FMJ, hp=%d plate=%d" % [int(heavy.get(&"hp")), int(heavy.get(&"plate_front"))])
		return 1
	heavy.call(&"absorb_hit", Config.AP_DAMAGE, facing, 0, false)
	var fmj := int(round(float(Config.AP_DAMAGE) * (1.0 - Config.HEAVY_ARMOR)))
	if int(heavy.get(&"hp")) != Config.HEAVY_HP - fmj:
		push_error("FMJ в спину снял %d, ждали %d" % [Config.HEAVY_HP - int(heavy.get(&"hp")), fmj])
		return 1
	heavy.call(&"absorb_hit", Config.AP_DAMAGE, facing, 0, true)
	var ap := int(round(float(Config.AP_DAMAGE) * (1.0 - Config.HEAVY_ARMOR * (1.0 - Config.AP_ARMOR_IGNORE))))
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


func _swarm_height() -> int:
	var swarm := _body(Special, &"swarm", Config.SWARM_HP)
	swarm.global_position.y = 0.28
	var top := -1.0
	var bottom := 99.0
	for child in swarm.get_children():
		if not child is CollisionShape3D:
			continue
		var shape_node := child as CollisionShape3D
		var capsule := shape_node.shape as CapsuleShape3D
		if capsule == null:
			continue
		var center := swarm.global_position.y + shape_node.position.y
		top = center + capsule.height * 0.5
		bottom = center - capsule.height * 0.5
	if bottom > Config.BULLET_HEIGHT or top < Config.BULLET_HEIGHT:
		push_error("рой не пересекает высоту пули %.2f, стойка %.2f..%.2f" % [Config.BULLET_HEIGHT, bottom, top])
		return 1
	return 0


func _turret() -> int:
	var turret := StaticBody3D.new()
	turret.set_script(Fixture)
	turret.set(&"mode", &"turret")
	root.add_child(turret)
	turret.set_physics_process(false)
	turret.global_position = Vector3(0.0, 0.0, -6.0)
	var bait := _body(Special, &"swarm", 3)
	bait.global_position = Vector3(0.0, 0.28, -2.0)
	turret.set(&"_clock", 2.0)
	turret._physics_process(0.0)
	if not bool(turret.get(&"_aiming")):
		push_error("турель не взяла цель")
		return 1
	turret.call(&"calm")
	turret.set(&"_clock", 5.0)
	turret._physics_process(0.0)
	if bool(turret.get(&"_aiming")) or bool(turret.get(&"_aim_player")):
		push_error("после рубильника турель снова целится")
		return 1
	return 0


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


func _fail(text: String) -> int:
	push_error(text)
	return 1


class DummyFlow extends Node:
	func damage_mult() -> float:
		return 2.0

	func hard_damage_mult() -> float:
		return 3.0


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
