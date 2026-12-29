## Дроп с трупа и коробки со стволами на полу. Поле ctx.loot.
## Узел коробки — pickup.gd (подбор с пола). Ряды тумбы считает room_fill.gd. extends RefCounted.
## Док: docs/IMPLEMENTED.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает pickup.gd.
const PickupScript := preload("res://scripts/world/room/pickup.gd")
## Подключает relics.gd (карточки стволов).
const Relics := preload("res://scripts/data/relics.gd")

## Узел сцены, куда кладутся коробки.
var host: Node
## Сколько коробок спецпатронов уже упало в этом помещении.
var box_count: int = 0


## Запоминает узел сцены для постановки коробок.
func setup(p_host: Node) -> void:
	host = p_host


## Роняет патроны с трупа. Вид и число зависят от убитого и ствола в руках.
func drop_kill_ammo(place: Vector3, source: Node = null) -> void:
	var courier := source != null and source.has_meta(&"courier")
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var gun := &"rifle"
	if weapon != null:
		gun = StringName(weapon.call(&"active_gun"))
	var spot := place
	spot.y = 0.4
	spot.x += randf_range(-0.45, 0.45)
	spot.z += randf_range(-0.45, 0.45)
	var siege := host.get_tree().get_first_node_in_group(&"siege")
	if siege != null and bool(siege.call(&"active")):
		_siege_drop(spot, gun)
		return
	var kind: StringName = &"shell" if gun == &"shotgun" else &"ammo"
	var drop_kind := &"courier" if courier else _drop_kind(source)
	var floor_n := _floor_index()
	var span := Catalog.ammo_span(drop_kind)
	var ammo_n := Config.scale_loot(randi_range(span.x, span.y), floor_n)
	if Config.RESOURCE_DROP_MULT < 0.999:
		ammo_n = maxi(1, int(round(float(ammo_n) * Config.RESOURCE_DROP_MULT)))
	spawn_pickup(kind, spot, ammo_n, 0.0, gun, &"fmj", Config.roll_scrap(drop_kind, floor_n))
	if courier or randf() < Config.DROP_HEAL_CHANCE:
		spawn_pickup(&"heal", spot + Vector3(0.35, 0.0, 0.2), Config.DROP_HEAL_AMOUNT, 0.0)


## Дроп осады: обычные патроны, бронебойные, зажигательные или граната по броску.
func _siege_drop(spot: Vector3, gun: StringName) -> void:
	var roll := randf()
	if roll < 0.40:
		var ammo := &"ammo" if gun != &"shotgun" else &"shell"
		spawn_pickup(ammo, spot, Config.roll_ammo(&"runner"), 0.0, gun)
	elif roll < 0.60:
		spawn_pickup(&"box", spot, 6, 0.0, gun, &"ap")
	elif roll < 0.68:
		spawn_pickup(&"box", spot, 6, 0.0, gun, &"fire")
	elif roll < 0.70:
		if randf() < 0.5:
			spawn_pickup(&"grenade", spot, 1, 0.0)
		else:
			spawn_pickup(&"box", spot, 1, 0.0, &"launcher", &"shrap")


## Какие патроны падают с этого трупа.
func _drop_kind(source: Node) -> StringName:
	if source == null:
		return &"runner"
	var raw: Variant = source.get(&"kind")
	if raw == null and source.has_meta(&"kind"):
		raw = source.get_meta(&"kind")
	if raw == null:
		return &"runner"
	return StringName(raw)


## Кладёт ствол на пол с заданной обоймой и запасом.
func spawn_floor_gun(
	id: StringName,
	place: Vector3,
	loaded: String,
	stock: int,
	ap_n: int = 0,
	fire_n: int = 0,
	shrap_n: int = 0,
	atts: Variant = [],
) -> void:
	var pickup := Node3D.new()
	pickup.set_script(PickupScript)
	pickup.set("kind", &"gun")
	pickup.set("gun_id", id)
	pickup.set("rounds", loaded)
	pickup.set("amount", stock)
	pickup.set("ap_count", ap_n)
	pickup.set("fire_count", fire_n)
	pickup.set("shrap_count", shrap_n)
	pickup.set("attachments", atts)
	pickup.position = place
	host.add_child(pickup)


## После боя иногда кладёт ещё не надетый ствол.
func offer_gun() -> void:
	var flow := host.get_tree().get_first_node_in_group(&"flow")
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	var player := host.get_tree().get_first_node_in_group(&"player") as Node3D
	if flow == null or weapon == null or player == null:
		return
	var node: Dictionary = flow.call(&"node_at", int(flow.get(&"node_id")))
	var room := StringName(String(node.get("type", "")))
	if room != &"combat" and room != &"elite":
		return
	if randf() > Config.GUN_OFFER_CHANCE:
		return
	var id := StringName(weapon.call(&"missing_gun"))
	if id == &"":
		return
	var spot := player.global_position + Vector3(1.4, 0.0, 0.6)
	spot.y = 0.4
	var rounds := String(weapon.call(&"full_rounds", id))
	var stock := int(weapon.call(&"full_stock", id))
	spawn_floor_gun(id, spot, rounds, stock)


## Ставит коробку: патроны, спецзапас или ствол.
func spawn_pickup(
	kind: StringName,
	place: Vector3,
	amount: int,
	life: float,
	gun_id: StringName = &"",
	ammo_kind: StringName = &"ap",
	scrap_pay: int = 0,
) -> void:
	var pickup := Node3D.new()
	pickup.set_script(PickupScript)
	pickup.set("kind", kind)
	pickup.set("amount", amount)
	pickup.set("life", life)
	pickup.set("gun_id", gun_id)
	pickup.set("ammo_kind", ammo_kind)
	pickup.set("scrap_pay", scrap_pay)
	pickup.position = place
	host.add_child(pickup)


## Объект текущей операции. Нет flow — склад.
func _floor_index() -> int:
	var flow := host.get_tree().get_first_node_in_group(&"flow")
	if flow == null:
		return 0
	return int(flow.get(&"floor_index"))


## Коробка спецпатронов для ствола в руках.
func drop_special_box(place: Vector3) -> void:
	if box_count >= Config.AMMO_BOX_CAP:
		return
	var weapon := host.get_tree().get_first_node_in_group(&"weapon")
	if weapon == null:
		return
	var id := StringName(weapon.call(&"active_gun"))
	var pool := StringName(weapon.call(&"wheel_name"))
	if pool != &"ap" and pool != &"fire":
		var ap := int(weapon.call(&"special_stock", id, &"ap"))
		var fire := int(weapon.call(&"special_stock", id, &"fire"))
		pool = &"fire" if ap > fire else &"ap"
	if id == &"launcher" and pool == &"ap":
		pool = &"fire"
	var key := "ap_box" if pool == &"ap" else "fire_box"
	var amount := int(Relics.slot(id).get(key, 0))
	if amount <= 0:
		return
	box_count += 1
	var spot := place
	spot.y = 0.4
	spawn_pickup(&"box", spot, amount, 0.0, id, pool)
