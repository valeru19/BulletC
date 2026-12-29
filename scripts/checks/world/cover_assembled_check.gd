## Сборные укрытия: доля около 20–30%, отдельное здоровье плит, крыша, обломки и взрыв.
## Проверка, в игру не входит. Зовётся без окна. Читает scripts/data/archetypes.gd, scripts/world/room/layout.gd, scripts/data/config.gd, scripts/runtime/streams.gd, scripts/data/catalog.gd, scripts/world/cover/cover_kit.gd, scripts/world/cover/cover.gd, scripts/world/hazards/hazard.gd, scripts/fx/effects.gd.
## Док: docs/ARCHETYPES.md
extends SceneTree

## Подключает archetypes.gd (планы помещений).
const Archetypes := preload("res://scripts/data/archetypes.gd")
## Подключает layout.gd.
const Layout := preload("res://scripts/world/room/layout.gd")
## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает streams.gd.
const Streams := preload("res://scripts/runtime/streams.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает cover_kit.gd.
const CoverKit := preload("res://scripts/world/cover/cover_kit.gd")
## Подключает cover.gd.
const CoverScript := preload("res://scripts/world/cover/cover.gd")
## Подключает hazard.gd.
const HazardScript := preload("res://scripts/world/hazards/hazard.gd")
## Подключает effects.gd.
const EffectsScript := preload("res://scripts/fx/effects.gd")

## Шаг прогона.
var _phase := 0
## Собранный мир.
var _world: Node3D
## Узел эффектов.
var _fx: Node
## Число ошибок.
var _bad := 0


class Probe extends CharacterBody3D:
	var taken: int = 0
	var hp: int = 100


	## Копит урон в taken и снимает hp.
	func take_damage(amount: int, _src: String = "") -> void:
		taken += amount
		hp -= amount


## Кадр 0 собирает мир; кадр 1 гоняет коды, плиты, обломки и взрыв у крыши.
func _process(_delta: float) -> bool:
	if _phase == 0:
		_world = Node3D.new()
		root.add_child(_world)
		_fx = Node.new()
		_fx.set_script(EffectsScript)
		_world.add_child(_fx)
		_phase = 1
		return false
	if _phase == 1:
		_bad += _seeds()
		_bad += _plates()
		_bad += _debris()
		_bad += _blast_roof()
		print("COVER_ASSEMBLED bad=%d" % _bad)
		if _bad != 0:
			quit(1)
			return true
		print("COVER_ASSEMBLED_EXIT 0")
		quit(0)
		return true
	return true


## 1000 кодов: повтор сборки, двери свободны, доля сборных в допуске, крыша только где архетип её разрешает.
func _seeds() -> int:
	var mismatch := 0
	var blocked := 0
	var share_bad := 0
	var roofs_in_closed := 0
	var totals: Dictionary = { }
	var replaced: Dictionary = { }
	for code: int in 1000:
		var again := _build(code)
		var copy := _build(code)
		if again["sig"] != copy["sig"]:
			mismatch += 1
		blocked += int(again["blocked"])
		share_bad += int(again["share_bad"])
		roofs_in_closed += int(again["roof_closed"])
		for id: StringName in again["n"].keys():
			totals[id] = int(totals.get(id, 0)) + int(again["n"][id])
			replaced[id] = int(replaced.get(id, 0)) + int(again["k"][id])
	print(
		"COVER_ASSEMBLED mismatch=%d blocked=%d share_bad=%d roof_closed=%d"
		% [mismatch, blocked, share_bad, roofs_in_closed]
	)
	for id: StringName in Archetypes.BY_BIOME[0] + Archetypes.BY_BIOME[1] + Archetypes.BY_BIOME[2]:
		var n := int(totals.get(id, 0))
		var k := int(replaced.get(id, 0))
		var ratio := 0.0 if n == 0 else float(k) / float(n)
		print("COVER_ASSEMBLED %s share=%.3f n=%d k=%d" % [String(id), ratio, n, k])
	if mismatch != 0:
		return _fail("код не повторяется")
	if blocked != 0:
		return _fail("сборные закрыли дверь")
	if share_bad != 0:
		return _fail("доля сборных вне 20–30%")
	if roofs_in_closed != 0:
		return _fail("крыша в закрытом помещении")
	return 0


## Три боевые арены кода: считает сборные, долю, закрытые двери и крыши в закрытых помещениях.
func _build(code: int) -> Dictionary:
	var streams: RefCounted = Streams.new()
	streams.open(code)
	Layout.make_map(streams.map)
	var sig := ""
	var blocked := 0
	var share_bad := 0
	var roof_closed := 0
	var n: Dictionary = { }
	var k: Dictionary = { }
	for biome: int in 3:
		var built: Dictionary = Layout.make_arena(
			streams.arena,
			biome,
			Config.ARENA_SIZE_SMALL,
			2,
			Layout.ROOM_COMBAT,
			streams.map,
		)
		var id := StringName(built.get("archetype", &""))
		var covers: Array = built.get("covers", [])
		var got := 0
		for cover: Dictionary in covers:
			if StringName(cover.get("assembled", &"")) != &"":
				got += 1
			if StringName(cover.get("assembled",
				&"")) == &"roof" and not Archetypes.allows_roof(id):
				roof_closed += 1
		n[id] = int(n.get(id, 0)) + covers.size()
		k[id] = int(k.get(id, 0)) + got
		if not _share_ok(got, covers.size()):
			share_bad += 1
		if _door_blocked(built):
			blocked += 1
		sig += "%s:%d;" % [String(id), got]
		for cover: Dictionary in covers:
			sig += "%s" % StringName(cover.get("assembled", &""))
	return {
		"sig": sig,
		"blocked": blocked,
		"share_bad": share_bad,
		"roof_closed": roof_closed,
		"n": n,
		"k": k,
	}


## Доля сборных в [ASSEMBLED_SHARE_MIN, ASSEMBLED_SHARE_MAX] или около 0,25 с допуском 0,09.
func _share_ok(got: int, total: int) -> bool:
	if total <= 0:
		return got == 0
	var ratio := float(got) / float(total)
	if ratio >= Config.ASSEMBLED_SHARE_MIN and ratio <= Config.ASSEMBLED_SHARE_MAX:
		return true
	# 6 позиций: 2/6=0,333, целого в 20–30% нет.
	return absf(ratio - 0.25) <= 0.09


## Клетка двери игрока или противника лежит в blocked.
func _door_blocked(built: Dictionary) -> bool:
	var blocked: Dictionary = built.get("blocked", { })
	for door: Dictionary in built.get("player_doors", []) + built.get("enemy_doors", []):
		if blocked.has(Vector2i(int(door.get("x", 0)), int(door.get("z", 0)))):
			return true
	return false


## Стенка 2–3 металлические плиты по METAL_HP; слом одной не ломает соседнюю; деревянная плита WOOD_HP и ap_pierces.
func _plates() -> int:
	var row := { "material_id": &"metal", "foreign": false }
	CoverKit.place(_world, Vector3(0.0, 0.0, 0.0), row, &"wall")
	var plates: Array = []
	for node in _world.get_children():
		if node.is_in_group(&"covers"):
			plates.append(node)
	if plates.size() < 2 or plates.size() > 3:
		return _fail("стенка не 2–3 плиты: %d" % plates.size())
	for plate: Node in plates:
		if int(plate.get(&"hp")) != Config.METAL_HP:
			return _fail("плита не 180")
		if bool(plate.get(&"ap_pierces")):
			return _fail("металл пробивается")
	var first: Node = plates[0]
	first.call(&"take_damage", Config.METAL_HP)
	if (
		is_instance_valid(first)
		and not first.is_queued_for_deletion()
		and int(first.get(&"hp")) > 0
	):
		return _fail("плита не сломалась")
	var alive := 0
	for plate: Node in plates:
		if (
			is_instance_valid(plate) and not plate.is_queued_for_deletion()
			and int(plate.get(&"hp")) > 0
		):
			alive += 1
	if alive != plates.size() - 1:
		return _fail("сломалась соседняя плита")
	var wood := { "material_id": &"wood" }
	CoverKit.place(_world, Vector3(8.0, 0.0, 0.0), wood, &"carriage")
	for node in _world.get_children():
		if not node.is_in_group(&"covers"):
			continue
		if absf((node as Node3D).global_position.x - 8.0) > 2.0:
			continue
		if int(node.get(&"hp")) != Config.WOOD_HP:
			return _fail("деревянная плита не 90")
		if not bool(node.get(&"ap_pierces")):
			return _fail("деревянная плита без AP")
	print("COVER_ASSEMBLED plates ok")
	return 0


## Обломок не бьёт игрока под целой крышей; после слома крыши снимает HAZARD_DEBRIS_DAMAGE.
func _debris() -> int:
	var row := { "material_id": &"wood" }
	CoverKit.place(_world, Vector3(0.0, 0.0, 12.0), row, &"roof")
	var hazard := StaticBody3D.new()
	hazard.set_script(HazardScript)
	hazard.set(&"kind", &"debris")
	hazard.position = Vector3(0.0, 0.2, 12.0)
	_world.add_child(hazard)
	var probe := Probe.new()
	probe.collision_layer = Config.LAYER_PLAYER
	probe.collision_mask = 0
	probe.add_to_group(&"player")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.35
	shape.shape = sphere
	probe.add_child(shape)
	probe.position = Vector3(0.0, 0.9, 12.0)
	_world.add_child(probe)
	hazard.call(&"_hurt", Config.HAZARD_DEBRIS_DAMAGE, "обломок")
	if probe.taken != 0:
		return _fail("обломок пробил крышу: %d" % probe.taken)
	var roof: Node = CoverKit.roof_over(self, probe.global_position)
	if roof == null:
		return _fail("крыша не найдена")
	roof.call(&"take_damage", int(roof.get(&"hp")))
	hazard.call(&"_hurt", Config.HAZARD_DEBRIS_DAMAGE, "обломок")
	if probe.taken != Config.HAZARD_DEBRIS_DAMAGE:
		return _fail("после крыши обломок не бьёт: %d" % probe.taken)
	probe.free()
	print("COVER_ASSEMBLED debris ok")
	return 0


## Взрыв внутри крыши бьёт цель; снаружи крыша режет урон вдвое; сама крыша получает PLAYER_GRENADE_COVER.
func _blast_roof() -> int:
	var row := { "material_id": &"metal" }
	CoverKit.place(_world, Vector3(0.0, 0.0, 20.0), row, &"roof")
	var inside := Probe.new()
	inside.collision_layer = Config.LAYER_ENEMY
	inside.collision_mask = 0
	inside.add_to_group(&"enemies")
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.35
	shape.shape = sphere
	inside.add_child(shape)
	inside.position = Vector3(0.0, 0.9, 20.0)
	_world.add_child(inside)
	_fx.call(&"explode_tuned", Vector3(0.0, 0.7, 20.0), _fx, 5.0, 90, Config.PLAYER_GRENADE_COVER)
	var inner: int = inside.taken
	inside.taken = 0
	_fx.call(&"explode_tuned", Vector3(0.0, 0.7, 16.0), _fx, 5.0, 90, Config.PLAYER_GRENADE_COVER)
	var hid: int = inside.taken
	for node in get_nodes_in_group(&"covers"):
		var body := node as Node3D
		if body == null:
			continue
		if absf(body.global_position.z - 20.0) < 2.5:
			body.free()
	inside.taken = 0
	_fx.call(&"explode_tuned", Vector3(0.0, 0.7, 16.0), _fx, 5.0, 90, Config.PLAYER_GRENADE_COVER)
	var open: int = inside.taken
	print("COVER_ASSEMBLED blast inner=%d hid=%d open=%d" % [inner, hid, open])
	if inner <= 0:
		return _fail("граната внутри не бьёт")
	if hid <= 0 or open <= 0:
		return _fail("крыша не режет внешний взрыв")
	if hid != int(round(float(open) * 0.5)):
		return _fail("крыша не ×0,5: %d vs %d" % [hid, open])
	CoverKit.place(_world, Vector3(0.0, 0.0, 28.0), row, &"roof")
	var roof: Node = CoverKit.roof_over(self, Vector3(0.0, 0.9, 28.0))
	if roof == null:
		return _fail("крыша для урона не стоит")
	var before := int(roof.get(&"hp"))
	_fx.call(&"explode_tuned", Vector3(0.0, 2.1, 28.0), _fx, 5.0, 90, Config.PLAYER_GRENADE_COVER)
	var after := int(roof.get(&"hp")) if is_instance_valid(roof) else 0
	if before - after != Config.PLAYER_GRENADE_COVER:
		return _fail("крыша не получила 90, %d→%d" % [before, after])
	inside.free()
	return 0


## Пишет причину в журнал ошибок и возвращает 1.
func _fail(text: String) -> int:
	push_error(text)
	return 1
