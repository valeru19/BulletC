## Щит держит лицо, веер не обходит броню, рой достаёт до пули, турель после calm молчит.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Profile := preload("res://scripts/actors/enemy_profile.gd")
const Special := preload("res://scripts/actors/enemy_special.gd")
const Fixture := preload("res://scripts/world/fixture.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")


func _process(_delta: float) -> bool:
	var bad := 0
	bad += _shield()
	bad += _heavy()
	bad += _swarm_height()
	bad += _fan()
	bad += _turret()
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


func _shield() -> int:
	var face := _body(Profile, &"shield", Config.SHIELD_HP)
	face.look_at(face.global_position + Vector3(0.0, 0.0, 4.0), Vector3.UP)
	var facing := -face.global_transform.basis.z
	var into_face := -facing.normalized()
	var hp := Config.SHIELD_HP
	for _shot: int in Config.SHIELD_BLOCK_HITS - 1:
		face.call(&"absorb_hit", Config.AP_DAMAGE, into_face, 0, true)
		if int(face.get(&"hp")) != hp:
			push_error("щит пропустил пулю в лицо раньше четвёртого попадания")
			return 1
	face.call(&"absorb_hit", Config.AP_DAMAGE, into_face, 0, true)
	if int(face.get(&"hp")) != hp - Config.AP_DAMAGE:
		push_error("четвёртая пуля в лицо не открыла щит, hp=%d" % int(face.get(&"hp")))
		return 1
	var flank := _body(Profile, &"shield", Config.SHIELD_HP)
	flank.look_at(flank.global_position + Vector3(0.0, 0.0, 4.0), Vector3.UP)
	var side := (-flank.global_transform.basis.z).cross(Vector3.UP).normalized()
	flank.call(&"absorb_hit", Config.AP_DAMAGE, side, 0, true)
	if int(flank.get(&"hp")) != Config.SHIELD_HP - Config.AP_DAMAGE:
		push_error("сбоку щит держит удар")
		return 1
	var rear := _body(Profile, &"shield", Config.SHIELD_HP)
	rear.look_at(rear.global_position + Vector3(0.0, 0.0, 4.0), Vector3.UP)
	var into_back := (-rear.global_transform.basis.z).normalized()
	rear.call(&"absorb_hit", Config.AP_DAMAGE, into_back, 0, true)
	if int(rear.get(&"hp")) != Config.SHIELD_HP - Config.AP_DAMAGE:
		push_error("в спину щит не пускает урон")
		return 1
	return 0


func _heavy() -> int:
	var heavy := _body(Profile, &"heavy", Config.HEAVY_HP)
	heavy.call(&"absorb_hit", 4, Vector3.FORWARD, 0, false)
	if int(heavy.get(&"hp")) != Config.HEAVY_HP - Config.HEAVY_RAW_DAMAGE:
		push_error("сырая пуля по толстому сняла %d" % (Config.HEAVY_HP - int(heavy.get(&"hp"))))
		return 1
	heavy.call(&"absorb_hit", Config.AP_DAMAGE, Vector3.FORWARD, 0, true)
	if int(heavy.get(&"hp")) != Config.HEAVY_HP - Config.HEAVY_RAW_DAMAGE - Config.AP_DAMAGE:
		push_error("бронебойный по толстому не прошёл целиком")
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


func _fan() -> int:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	root.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	player.set(&"_aim_point", Vector3(0.0, 0.0, 8.0))
	var weapon := player.get_node("Weapon")
	weapon.set_physics_process(false)
	var front := _body(Special, &"swarm", Config.SWARM_HP)
	front.global_position = Vector3(0.0, 0.28, 2.4)
	var back := _body(Special, &"swarm", Config.SWARM_HP)
	back.global_position = Vector3(0.0, 0.28, -2.4)
	var shield := _body(Profile, &"shield", Config.SHIELD_HP)
	shield.global_position = Vector3(1.2, 0.0, 3.2)
	shield.look_at(player.global_position, Vector3.UP)
	weapon.call(&"_fan_blast", 1, 5.5, 0.34)
	if int(front.get(&"hp")) > 0:
		push_error("веер не снял рой в конусе")
		return 1
	if int(back.get(&"hp")) <= 0:
		push_error("веер задел рой за спиной")
		return 1
	if int(shield.get(&"hp")) != Config.SHIELD_HP:
		push_error("веер прошёл сквозь щит с лица")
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
