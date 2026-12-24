## Каждая атака каждого типа, включая боссов, предупреждает не короче 0.4 с. Рой — исключение.
## Док: docs/DESIGN_BIBLE.md › 8. Боссы. Проверка, в игру не входит
## Путеводитель: docs/CODE_GUIDE.md.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")

var _bad := 0


func _initialize() -> void:
	_walk_catalog()
	_walk_table()
	_tokens()
	_no_group_scan()
	print("TELEGRAPH bad=%d" % _bad)
	if _bad > 0:
		quit(1)
		return
	print("TELEGRAPH_EXIT 0")
	quit(0)


func _walk_catalog() -> void:
	for id: Variant in Catalog.enemies():
		var kind := StringName(id)
		var row: Dictionary = Catalog.enemies()[kind]
		var lookup := kind
		if str(kind).begins_with("boss_") or str(kind).begins_with("mini_"):
			lookup = row["behavior"]
		if not Config.ATTACKS_FOR.has(lookup):
			push_error("нет списка атак для %s" % String(kind))
			_bad += 1
			continue
		var attacks: Array = Config.ATTACKS_FOR[lookup]
		if str(kind).begins_with("mini_") and attacks.is_empty():
			push_error("у мини-босса нет атак")
			_bad += 1
		for attack: Variant in attacks:
			_expect(StringName(attack), kind)


func _walk_table() -> void:
	for attack: Variant in Config.TELEGRAPHS:
		_expect(StringName(attack), StringName(attack))


func _expect(attack: StringName, owner: StringName) -> void:
	if not Config.TELEGRAPHS.has(attack):
		push_error("%s ссылается на неизвестную атаку %s" % [String(owner), String(attack)])
		_bad += 1
		return
	var warn := Config.attack_warn(attack)
	var exempt := Config.attack_exempt(attack)
	if attack == &"swarm_bite":
		if not exempt or warn >= Config.TELEGRAPH_MIN:
			push_error("рой должен быть единственным коротким исключением")
			_bad += 1
		return
	if exempt:
		push_error("исключение из порога есть не только у роя: %s" % String(attack))
		_bad += 1
	if warn < Config.TELEGRAPH_MIN:
		push_error("%s / %s предупреждает %.2f с" % [String(owner), String(attack), warn])
		_bad += 1


func _tokens() -> void:
	var melee: Array[StringName] = [&"runner_dash", &"shield_bash"]
	for attack: StringName in melee:
		if Config.TELEGRAPHS[attack]["token"] != &"melee":
			push_error("%s не тратит жетон ближнего" % String(attack))
			_bad += 1
	if Config.TELEGRAPHS[&"shooter_burst"]["token"] != &"shot":
		push_error("очередь стрелка не тратит жетон выстрела")
		_bad += 1
	for shot: StringName in [&"heavy_burst", &"shield_burst", &"elite_burst"]:
		if Config.TELEGRAPHS[shot]["token"] != &"shot":
			push_error("%s не на жетоне shot" % String(shot))
			_bad += 1
	if String(Config.TELEGRAPHS[&"officer_burst"]["token"]) != "":
		push_error("очередь офицера всё ещё на жетоне")
		_bad += 1


func _no_group_scan() -> void:
	if _body_has("res://scripts/world/tactics/tactics.gd", "func marked", "get_nodes_in_group"):
		push_error("реестр стрелок ищет группу")
		_bad += 1
	if _body_has("res://scripts/combat/pool.gd", "func enemy_live", "get_nodes_in_group"):
		push_error("лимит пуль ищет группу")
		_bad += 1
	if _body_has(
		"res://scripts/ui/hud/hud_edge_arrows.gd",
		"func edge_arrows",
		"get_nodes_in_group",
	):
		push_error("стрелки края ищут группу")
		_bad += 1


func _body_has(path: String, header: String, needle: String) -> bool:
	var text := FileAccess.get_file_as_string(path)
	var start := text.find(header)
	if start < 0:
		return true
	var next := text.find("\nfunc ", start + header.length())
	var body := text.substr(start, next - start if next >= 0 else -1)
	return body.find(needle) >= 0
