## Полный набор снаряжения не должен снимать ветерана или командира объекта с одного удара.
## Проверка, в игру не входит. Док: docs/DESIGN_BIBLE.md › 3. Потолки
## Док: docs/DESIGN_BIBLE.md › 3. Потолки прокачки. Проверка, в игру не входит
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Relics := preload("res://scripts/data/relics.gd")
const Harm := preload("res://scripts/combat/harm.gd")
const Loadout := preload("res://scripts/runtime/loadout.gd")
const Profile := preload("res://scripts/actors/enemies/roles/enemy_profile.gd")
const Boss := preload("res://scripts/actors/boss.gd")


func _process(_delta: float) -> bool:
	var bad := 0
	var board := Node.new()
	board.set_script(Loadout)
	root.add_child(board)
	for row: Dictionary in Relics.ITEMS:
		board.call(&"add_relic", StringName(row["id"]))
	if board.has_method(&"tune_damage") or board.has_method(&"blast_scale"):
		push_error("снаряжение всё ещё имеет боевые множители")
		bad += 1
	var hit := Config.AP_DAMAGE
	if hit > int(floor(float(Config.AP_DAMAGE) * Config.DAMAGE_MULT_CAP)):
		push_error("множитель урона выше x1.6: %d" % hit)
		bad += 1
	var elite := CharacterBody3D.new()
	elite.set_script(Profile)
	elite.set(&"behavior", &"elite")
	elite.set(&"kind", &"elite")
	elite.set(&"hp", Config.ELITE_HP)
	root.add_child(elite)
	elite.set_physics_process(false)
	Harm.strike(elite, hit, Vector3.FORWARD, &"fmj")
	if int(elite.get(&"hp")) <= 0:
		push_error("полный набор убивает элиту с одного попадания")
		bad += 1
	var boss := CharacterBody3D.new()
	boss.set_script(Boss)
	boss.set(&"kind", &"boss_0")
	boss.set(&"hp", Config.BOSS_HP)
	root.add_child(boss)
	boss.set_physics_process(false)
	boss.set(&"plate_front", 0)
	boss.set(&"plate_side", 0)
	boss.set(&"hp", Config.BOSS_HP)
	boss.set(&"_max_hp", Config.BOSS_HP)
	boss.call(&"hurt", 999999, &"fmj", Vector3.FORWARD)
	var limit := int(floor(float(Config.BOSS_HP) * Config.BOSS_HIT_CAP_WEAK))
	var lost := Config.BOSS_HP - int(boss.get(&"hp"))
	if lost > limit or int(boss.get(&"hp")) <= 0:
		push_error("удар по боссу снял %d при потолке %d" % [lost, limit])
		bad += 1
	var mini := CharacterBody3D.new()
	mini.set_script(Boss)
	mini.set(&"kind", &"mini_0")
	mini.set(&"hp", Config.MINI_HP)
	mini.set(&"phases", 2)
	root.add_child(mini)
	mini.set_physics_process(false)
	mini.set(&"plate_front", 0)
	mini.set(&"plate_side", 0)
	mini.set(&"hp", Config.MINI_HP)
	mini.set(&"_max_hp", Config.MINI_HP)
	mini.call(&"take_damage", 999999, &"fmj")
	var mini_limit := int(floor(float(Config.MINI_HP) * Config.BOSS_HIT_CAP_WEAK))
	var mini_lost := Config.MINI_HP - int(mini.get(&"hp"))
	if mini_lost > mini_limit or int(mini.get(&"hp")) <= 0:
		push_error("удар по мини снял %d при потолке %d" % [mini_lost, mini_limit])
		bad += 1
	print("CAPS bad=%d hit=%d boss_lost=%d mini_lost=%d" % [bad, hit, lost, mini_lost])
	if bad > 0:
		push_error("потолки не держатся")
		quit(1)
		return true
	print("CAPS_EXIT 0")
	quit(0)
	return true
