extends Node

## Единственная запись состояния забега. В комнату пускает только карта.
## Сид переживает одну перезагрузку сцены статическим пакетом, это не автозагрузка.

const Config := preload("res://scripts/data/config.gd")
const Streams := preload("res://scripts/runtime/streams.gd")
const Layout := preload("res://scripts/world/layout.gd")
const Modes := preload("res://scripts/data/modes.gd")

enum State { MAIN_MENU, MAP, ROOM, CLEARED, REWARD, PAUSED, RUN_END }

static var pending_seed: int = -1
static var pending_snapshot: Dictionary = {}
static var pending_rules: Dictionary = {}

var state: int = State.MAIN_MENU
var seed_value: int = 0
var streams: RefCounted
var reason: String = ""
var victory: bool = false
var started_msec: int = 0
var kills: int = 0
var shots: int = 0
var hits: int = 0
var run_map: Dictionary = {}
var floor_index: int = 0
var node_id: int = -1
var mode: StringName = &"run"
var start_gun: StringName = &"revolver"
var difficulty: StringName = &"normal"
var mutators: Array[StringName] = []

var _edges: Dictionary = {}
var _visited: Dictionary = {}
var _done: Dictionary = {}
var _rewarded: Dictionary = {}
var _resume_state: int = State.ROOM


func _ready() -> void:
	add_to_group(&"flow")
	_edges = {
		State.MAIN_MENU: [State.MAP],
		State.MAP: [State.ROOM, State.CLEARED, State.PAUSED],
		State.ROOM: [State.PAUSED, State.RUN_END, State.CLEARED, State.MAP],
		State.CLEARED: [State.ROOM, State.MAP, State.PAUSED, State.RUN_END],
		State.PAUSED: [State.ROOM, State.CLEARED, State.MAP, State.RUN_END],
		State.RUN_END: [State.MAIN_MENU],
		# Reserved. Nothing transitions here. Kept so later enum values stay stable.
		State.REWARD: [],
	}
	var bus := get_tree().get_first_node_in_group(&"bus")
	if bus != null:
		bus.connect(&"enemy_killed", _on_kill)
		bus.connect(&"shot_fired", _on_shot)
		bus.connect(&"entity_hit", _on_hit)


static func accepts(current: int, next: int) -> bool:
	var edges := {
		State.MAIN_MENU: [State.MAP],
		State.MAP: [State.ROOM, State.CLEARED, State.PAUSED],
		State.ROOM: [State.PAUSED, State.RUN_END, State.CLEARED, State.MAP],
		State.CLEARED: [State.ROOM, State.MAP, State.PAUSED, State.RUN_END],
		State.PAUSED: [State.ROOM, State.CLEARED, State.MAP, State.RUN_END],
		State.RUN_END: [State.MAIN_MENU],
	}
	return edges.has(current) and (edges[current] as Array).has(next)


func change(next: int) -> bool:
	var allowed: Array = _edges.get(state, [])
	if not allowed.has(next):
		return false
	if state == State.PAUSED and next != State.RUN_END and next != _resume_state:
		return false
	if next == State.PAUSED:
		_resume_state = state
		Engine.time_scale = 1.0
	if next == State.MAIN_MENU or next == State.RUN_END:
		Engine.time_scale = 1.0
	var previous := state
	state = next
	_apply(previous)
	return true


func boot() -> void:
	get_tree().paused = false
	if not pending_snapshot.is_empty():
		var snap := pending_snapshot.duplicate(true)
		pending_snapshot = {}
		_open_run(int(snap.get("seed", 1)))
		_apply_snapshot(snap)
		floor_index = maxi(0, int(snap.get("floor", 0)))
		_settle_map()
		state = State.MAIN_MENU
		change(State.MAP)
		return
	if pending_seed > 0:
		_open_run(pending_seed)
		pending_seed = -1
		_settle_map()
		state = State.MAIN_MENU
		change(State.MAP)
		return
	state = State.MAIN_MENU
	_apply(State.MAIN_MENU)


func request_room(requested_seed: int) -> void:
	pending_snapshot = {}
	pending_seed = Streams.resolve(requested_seed)
	get_tree().reload_current_scene()


func request_daily() -> void:
	request_room(Streams.daily_seed())


func request_menu() -> void:
	pending_seed = -1
	pending_snapshot = {}
	get_tree().reload_current_scene()


func travel(target: int) -> bool:
	if not can_travel(target):
		return false
	node_id = target
	_mark(target)
	return change(State.ROOM)


func can_travel(target: int) -> bool:
	var nodes := _nodes()
	if target < 0 or target >= nodes.size():
		return false
	if node_id < 0:
		return target == 0
	var nxt: Array = nodes[node_id]["next"]
	return nxt.has(target)


func leave_to_map() -> bool:
	return change(State.MAP)


func back_to_cleared() -> bool:
	if node_id < 0:
		return false
	return change(State.CLEARED)


func resume() -> bool:
	return change(_resume_state)


func on_room_cleared() -> void:
	if state != State.ROOM:
		return
	if current_node().is_empty():
		return
	_mark_set(_done)
	change(State.CLEARED)


func room_done() -> bool:
	return _has_set(_done)


func reward_taken() -> bool:
	return _has_set(_rewarded)


func mark_reward() -> void:
	_mark_set(_rewarded)


func finish_floor() -> bool:
	if state != State.CLEARED:
		return false
	var row := current_node()
	if row.is_empty():
		return false
	var is_boss := StringName(row["type"]) == Layout.ROOM_BOSS
	var is_exit := (row["next"] as Array).is_empty()
	var endless := mode == &"endless"
	if not is_boss and not (endless and is_exit):
		return false
	if endless:
		var floors: Array = run_map.get("floors", [])
		if floor_index >= floors.size() - 1 and streams != null:
			Layout.grow(run_map, streams.map, floor_index + 1)
		floor_index += 1
		node_id = -1
		return change(State.MAP)
	if floor_index >= Config.MAP_FLOOR_COUNT - 1:
		victory = true
		reason = "Босс последнего этажа пал"
		return change(State.RUN_END)
	floor_index += 1
	node_id = -1
	return change(State.MAP)


func merchant_here() -> bool:
	return floor_index + 1 <= Config.SHOP_LAST_FLOOR


func last_merchant_floor() -> bool:
	return floor_index + 1 == Config.SHOP_LAST_FLOOR


func fighting() -> bool:
	return state == State.ROOM


func magnet_open() -> bool:
	return state == State.CLEARED


func seen(target: int) -> bool:
	return _visited.get(floor_index, {}).has(target)


func current_node() -> Dictionary:
	return node_at(node_id)


func node_at(target: int) -> Dictionary:
	var nodes := _nodes()
	if target < 0 or target >= nodes.size():
		return {}
	return nodes[target]


func floor_title() -> String:
	var floors: Array = run_map.get("floors", [])
	if floor_index < 0 or floor_index >= floors.size():
		return "Этаж"
	return "%s, этаж %d" % [floors[floor_index]["name"], floor_index + 1]


func current_biome() -> int:
	var floors: Array = run_map.get("floors", [])
	if floor_index < 0 or floor_index >= floors.size():
		return 0
	return int(floors[floor_index]["biome"])


func _open_run(seed: int) -> void:
	seed_value = seed
	streams = Streams.new()
	streams.open(seed_value)
	run_map = Layout.make_map(streams.map)
	_adopt_rules()
	floor_index = 0
	node_id = -1
	_visited.clear()
	_done.clear()
	_rewarded.clear()
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"reset_run")
		board.call(&"prepare_kits", streams.loot)


func _nodes() -> Array:
	var floors: Array = run_map.get("floors", [])
	if floor_index < 0 or floor_index >= floors.size():
		return []
	return floors[floor_index]["nodes"]


func _mark(target: int) -> void:
	_put(_visited, floor_index, target)


func _mark_set(book: Dictionary) -> void:
	_put(book, floor_index, node_id)


func _has_set(book: Dictionary) -> bool:
	return book.get(floor_index, {}).has(node_id)


func _put(book: Dictionary, floor_key: int, room_key: int) -> void:
	if room_key < 0:
		return
	if not book.has(floor_key):
		book[floor_key] = {}
	book[floor_key][room_key] = true


func _blob(book: Dictionary) -> String:
	var parts: PackedStringArray = []
	for floor_key in book:
		var rooms: Dictionary = book[floor_key]
		for room_key in rooms:
			parts.append("%s:%s" % [floor_key, room_key])
	return ",".join(parts)


func _read_blob(text: String) -> Dictionary:
	var book: Dictionary = {}
	if text == "":
		return book
	for piece in text.split(",", false):
		var bits: PackedStringArray = piece.split(":")
		if bits.size() != 2:
			continue
		_put(book, int(bits[0]), int(bits[1]))
	return book


func save_and_leave() -> void:
	_write_run()
	pending_seed = -1
	pending_snapshot = {}
	get_tree().reload_current_scene()


func continue_run() -> bool:
	var snap := take_run()
	if snap.is_empty():
		return false
	pending_seed = -1
	pending_snapshot = snap
	get_tree().reload_current_scene()
	return true


func has_run_file() -> bool:
	return FileAccess.file_exists("user://run.cfg")


func load_settings() -> Dictionary:
	var data := {
		"fullscreen": true,
		"vsync": true,
		"fx": Config.FX_QUALITY_DEFAULT,
		"shake": Config.SHAKE_SCALE_DEFAULT,
		"fps": false,
		"master": 0.8,
		"sfx": 0.7,
		"ui": 0.6,
		"ui_scale": 1.0,
		"weapon_side": "right",
		"panel_alpha": 0.7,
		"hints": "auto",
	}
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") != OK:
		return data
	data["fullscreen"] = bool(cfg.get_value("video", "fullscreen", true))
	data["vsync"] = bool(cfg.get_value("video", "vsync", true))
	data["fx"] = int(cfg.get_value("video", "fx", Config.FX_QUALITY_DEFAULT))
	data["shake"] = float(cfg.get_value("video", "shake", Config.SHAKE_SCALE_DEFAULT))
	data["fps"] = bool(cfg.get_value("video", "fps", false))
	data["master"] = float(cfg.get_value("audio", "master", 0.8))
	data["sfx"] = float(cfg.get_value("audio", "sfx", 0.7))
	data["ui"] = float(cfg.get_value("audio", "ui", 0.6))
	return data


func store_settings(data: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "fullscreen", bool(data["fullscreen"]))
	cfg.set_value("video", "vsync", bool(data["vsync"]))
	cfg.set_value("video", "fx", int(data["fx"]))
	cfg.set_value("video", "shake", float(data["shake"]))
	cfg.set_value("video", "fps", bool(data["fps"]))
	cfg.set_value("audio", "master", float(data.get("master", 0.8)))
	cfg.set_value("audio", "sfx", float(data.get("sfx", 0.7)))
	cfg.set_value("audio", "ui", float(data.get("ui", 0.6)))
	cfg.save("user://settings.cfg")


func load_records() -> PackedStringArray:
	var cfg := ConfigFile.new()
	if cfg.load("user://records.cfg") != OK:
		return PackedStringArray()
	var lines: PackedStringArray = []
	for row: Dictionary in Modes.MODES:
		for diff: Dictionary in Modes.DIFFICULTIES:
			var key := "%s|%s" % [String(row["id"]), String(diff["id"])]
			var best := int(cfg.get_value("best", key, 0))
			if best > 0:
				lines.append("%s, %s: %d" % [String(row["name"]), String(diff["name"]), best])
	var day := int(Time.get_unix_time_from_system() / 86400)
	var daily := int(cfg.get_value("best", "daily|%d" % day, 0))
	if daily > 0:
		lines.append("Сегодня: %d" % daily)
	for index: int in 8:
		var line: String = str(cfg.get_value("board", "line%d" % index, ""))
		if line != "":
			lines.append(line)
	return lines


func _apply(previous: int) -> void:
	var scene := get_tree().current_scene
	var playing := state == State.ROOM or state == State.CLEARED
	if scene != null and scene.has_method(&"set_playing"):
		scene.call("set_playing", playing)
	get_tree().paused = state == State.PAUSED or state == State.RUN_END
	if state == State.MAIN_MENU or state == State.RUN_END:
		var shop := get_tree().get_first_node_in_group(&"shop")
		if shop != null:
			shop.call("close_shop")
	if state == State.ROOM and previous != State.PAUSED:
		if started_msec == 0:
			started_msec = Time.get_ticks_msec()
			kills = 0
			shots = 0
			hits = 0
		if scene != null:
			scene.call(&"enter_room")
	elif state == State.CLEARED and previous == State.ROOM:
		if scene != null:
			scene.call(&"open_doors")
	elif state == State.MAP and previous != State.PAUSED:
		if scene != null:
			scene.call(&"present_map")
	elif state == State.RUN_END:
		Engine.time_scale = 1.0
		var folder := DirAccess.open("user://")
		if folder != null and folder.file_exists("run.cfg"):
			folder.remove("run.cfg")
		_write_record()
	var shell := get_tree().get_first_node_in_group(&"shell")
	if shell != null:
		shell.call("refresh")


func _arm_waves(shopping: bool, wave_index: int) -> void:
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves == null or streams == null:
		return
	waves.call("arm", streams.event, wave_index, shopping)


func _apply_snapshot(snap: Dictionary) -> void:
	var player := get_tree().get_first_node_in_group(&"player")
	if player != null:
		player.set("hp", int(snap.get("hp", Config.PLAYER_MAX_HP)))
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		weapon.call("apply_run", snap)
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		waves.call("apply_run", snap)
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"import_state", snap)
	mode = StringName(String(snap.get("mode", "run")))
	difficulty = StringName(String(snap.get("difficulty", "normal")))
	_set_mutators(String(snap.get("mutators", "")))
	node_id = int(snap.get("node", -1))
	_visited = _read_blob(String(snap.get("visited", "")))
	_done = _read_blob(String(snap.get("done", "")))
	_rewarded = _read_blob(String(snap.get("rewarded", "")))


func _write_run() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("run", "seed", seed_value)
	cfg.set_value("run", "floor", floor_index)
	cfg.set_value("run", "wave", 1)
	cfg.set_value("run", "shopping", false)
	var player := get_tree().get_first_node_in_group(&"player")
	cfg.set_value("run", "hp", Config.PLAYER_MAX_HP if player == null else int(player.get("hp")))
	var weapon := get_tree().get_first_node_in_group(&"weapon")
	if weapon != null:
		cfg.set_value("run", "mag", int(weapon.get("mag")))
		cfg.set_value("run", "reserve", int(weapon.get("reserve")))
		cfg.set_value("run", "scrap", int(weapon.get("scrap")))
		cfg.set_value("run", "scale_v2", true)
		cfg.set_value("run", "mag_size", int(weapon.get("mag_size")))
		cfg.set_value("run", "reload_level", int(weapon.get("reload_level")))
		cfg.set_value("run", "mag_level", int(weapon.get("mag_level")))
		cfg.set_value("run", "spread_level", int(weapon.get("spread_level")))
		cfg.set_value("run", "pierce_bonus", int(weapon.get("pierce_bonus")))
		cfg.set_value("run", "ricochet_bonus", int(weapon.get("ricochet_bonus")))
		cfg.set_value("run", "reload_move_level", int(weapon.get("reload_move_level")))
		cfg.set_value("run", "using_shotgun", bool(weapon.get("using_shotgun")))
		cfg.set_value("run", "has_shotgun", bool(weapon.get("has_shotgun")))
		cfg.set_value("run", "tube", int(weapon.get("tube")))
		cfg.set_value("run", "shotgun_reserve", int(weapon.get("shotgun_reserve")))
		cfg.set_value("run", "slot_a", String(weapon.get("slot_a")))
		cfg.set_value("run", "slot_b", String(weapon.get("slot_b")))
		cfg.set_value("run", "active_slot", int(weapon.get("active_slot")))
		cfg.set_value("run", "guns", String(weapon.call(&"guns_blob")))
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		var pack: Dictionary = board.call(&"export_state")
		cfg.set_value("run", "relics", String(pack.get("relics", "")))
		cfg.set_value("run", "gadget", String(pack.get("gadget", "")))
		cfg.set_value("run", "kit", bool(pack.get("kit", false)))
		cfg.set_value("run", "plates", int(pack.get("plates", 0)))
	cfg.set_value("run", "node", node_id)
	cfg.set_value("run", "visited", _blob(_visited))
	cfg.set_value("run", "done", _blob(_done))
	cfg.set_value("run", "rewarded", _blob(_rewarded))
	cfg.set_value("run", "mode", String(mode))
	cfg.set_value("run", "difficulty", String(difficulty))
	var marks: PackedStringArray = []
	for id: StringName in mutators:
		marks.append(String(id))
	cfg.set_value("run", "mutators", ",".join(marks))
	var waves := get_tree().get_first_node_in_group(&"waves")
	if waves != null:
		cfg.set_value("run", "wave", int(waves.get("wave")))
		cfg.set_value("run", "shopping", bool(waves.get("shopping")))
		cfg.set_value("run", "cover_level", int(waves.get("cover_level")))
		cfg.set_value("run", "cover_bonus", int(waves.get("cover_bonus")))
		cfg.set_value("run", "barrel_level", int(waves.get("barrel_level")))
	cfg.save("user://run.cfg")


static func take_run() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load("user://run.cfg") != OK:
		return {}
	var seed_found := int(cfg.get_value("run", "seed", 0))
	if seed_found <= 0:
		return {}
	var snap := {
		"seed": seed_found,
		"floor": int(cfg.get_value("run", "floor", 0)),
		"wave": int(cfg.get_value("run", "wave", 1)),
		"shopping": bool(cfg.get_value("run", "shopping", false)),
		"hp": int(cfg.get_value("run", "hp", 100)),
		"mag": int(cfg.get_value("run", "mag", 6)),
		"reserve": int(cfg.get_value("run", "reserve", 12)),
		"scale_v2": bool(cfg.get_value("run", "scale_v2", false)),
		"mag_size": int(cfg.get_value("run", "mag_size", 6)),
		"reload_level": int(cfg.get_value("run", "reload_level", 0)),
		"mag_level": int(cfg.get_value("run", "mag_level", 0)),
		"spread_level": int(cfg.get_value("run", "spread_level", 0)),
		"pierce_bonus": int(cfg.get_value("run", "pierce_bonus", 0)),
		"ricochet_bonus": int(cfg.get_value("run", "ricochet_bonus", 0)),
		"reload_move_level": int(cfg.get_value("run", "reload_move_level", 0)),
		"using_shotgun": bool(cfg.get_value("run", "using_shotgun", false)),
		"has_shotgun": bool(cfg.get_value("run", "has_shotgun", false)),
		"tube": int(cfg.get_value("run", "tube", 0)),
		"shotgun_reserve": int(cfg.get_value("run", "shotgun_reserve", 0)),
		"relics": String(cfg.get_value("run", "relics", "")),
		"gadget": String(cfg.get_value("run", "gadget", "")),
		"kit": bool(cfg.get_value("run", "kit", true)),
		"plates": int(cfg.get_value("run", "plates", 0)),
		"cover_level": int(cfg.get_value("run", "cover_level", 0)),
		"cover_bonus": int(cfg.get_value("run", "cover_bonus", 0)),
		"barrel_level": int(cfg.get_value("run", "barrel_level", 0)),
		"mode": String(cfg.get_value("run", "mode", "run")),
		"difficulty": String(cfg.get_value("run", "difficulty", "normal")),
		"mutators": String(cfg.get_value("run", "mutators", "")),
		"node": int(cfg.get_value("run", "node", -1)),
		"visited": String(cfg.get_value("run", "visited", "")),
		"done": String(cfg.get_value("run", "done", "")),
		"rewarded": String(cfg.get_value("run", "rewarded", "")),
	}
	if cfg.has_section_key("run", "scrap"):
		snap["scrap"] = int(cfg.get_value("run", "scrap", 0))
	if cfg.has_section_key("run", "slot_a"):
		snap["slot_a"] = String(cfg.get_value("run", "slot_a", "rifle"))
		snap["slot_b"] = String(cfg.get_value("run", "slot_b", ""))
		snap["active_slot"] = int(cfg.get_value("run", "active_slot", 0))
		snap["guns"] = String(cfg.get_value("run", "guns", ""))
	var folder := DirAccess.open("user://")
	if folder != null:
		folder.remove("run.cfg")
	return snap


func arm_rules(data: Dictionary) -> void:
	pending_rules = data.duplicate(true)


func hp_mult() -> float:
	return _floor_factor(Config.FLOOR_HP) * hard_hp_mult()


func hp_mult_for(kind: String) -> float:
	if kind.begins_with("boss") or kind.begins_with("mini"):
		return hard_hp_mult()
	if kind == "elite" and floor_index <= 0:
		return float(Config.ELITE_FLOOR1_HP) / float(maxi(1, Config.ELITE_HP)) * hard_hp_mult()
	return hp_mult()


func hard_hp_mult() -> float:
	return Config.HARD_HP if difficulty == &"hard" else 1.0


func damage_mult() -> float:
	return _floor_factor(Config.FLOOR_DAMAGE) * hard_damage_mult()


func hard_damage_mult() -> float:
	return Config.HARD_DAMAGE if difficulty == &"hard" else 1.0


func _floor_factor(table: Array) -> float:
	if table.is_empty():
		return 1.0
	var index := clampi(floor_index, 0, table.size() - 1)
	return float(table[index])


func priced(base: int) -> int:
	if base <= 0 or difficulty != &"hard":
		return base
	return maxi(1, int(round(float(base) * Config.HARD_PRICE)))


func has_mutator(id: StringName) -> bool:
	return mutators.has(id)


func tactical_on() -> bool:
	return mode == &"tactical" or has_mutator(&"tactical")


func wants_events() -> bool:
	return difficulty == &"hard"


func rules_line() -> String:
	var text := "%s, %s" % [Modes.mode_name(mode), Modes.difficulty_name(difficulty)]
	for id: StringName in mutators:
		for row: Dictionary in Modes.MUTATORS:
			if row["id"] == id:
				text += ", %s" % String(row["name"])
	return text


func _settle_map() -> void:
	if mode != &"endless":
		var count := (run_map.get("floors", []) as Array).size()
		floor_index = clampi(floor_index, 0, maxi(0, count - 1))
		return
	Layout.open_endless(run_map)
	var floors: Array = run_map["floors"]
	while floor_index >= floors.size() and streams != null:
		Layout.grow(run_map, streams.map, floors.size())
	floor_index = clampi(floor_index, 0, maxi(0, floors.size() - 1))


func _adopt_rules() -> void:
	if pending_rules.is_empty():
		mode = &"run"
		difficulty = &"normal"
		start_gun = &"revolver"
		mutators.clear()
		return
	mode = StringName(String(pending_rules.get("mode", "run")))
	difficulty = StringName(String(pending_rules.get("difficulty", "normal")))
	start_gun = StringName(String(pending_rules.get("start_gun", "revolver")))
	_set_mutators(String(pending_rules.get("mutators", "")))
	pending_rules = {}


func _set_mutators(packed: String) -> void:
	mutators.clear()
	if packed == "":
		return
	for piece: String in packed.split(","):
		if piece != "":
			mutators.append(StringName(piece))


func _write_record() -> void:
	var elapsed := 0
	if started_msec > 0:
		elapsed = int((Time.get_ticks_msec() - started_msec) / 1000.0)
	var accuracy := 0
	if shots > 0:
		accuracy = int(round(float(hits) / float(shots) * 100.0))
	var title := "Победа" if victory else "Поражение"
	var score := kills * Config.SCORE_KILL + (floor_index + 1) * Config.SCORE_FLOOR
	if victory:
		score += Config.SCORE_WIN
	for id: StringName in mutators:
		score += Modes.mutator_bonus(id)
	var line := "%s  %s  этаж %d  очки %d  убийства %d  сид %d" % [
		title, rules_line(), floor_index + 1, score, kills, seed_value
	]
	var cfg := ConfigFile.new()
	cfg.load("user://records.cfg")
	var recent: PackedStringArray = [line]
	for index: int in 8:
		var old := String(cfg.get_value("board", "line%d" % index, ""))
		if old != "" and recent.size() < 8:
			recent.append(old)
	for index: int in recent.size():
		cfg.set_value("board", "line%d" % index, recent[index])
	var key := "%s|%s" % [String(mode), String(difficulty)]
	var best := int(cfg.get_value("best", key, 0))
	if score > best:
		cfg.set_value("best", key, score)
	if mode == &"daily":
		var day := int(Time.get_unix_time_from_system() / 86400)
		var daily_key := "daily|%d" % day
		var daily_best := int(cfg.get_value("best", daily_key, 0))
		if score > daily_best:
			cfg.set_value("best", daily_key, score)
	cfg.save("user://records.cfg")


func summary() -> String:
	var elapsed := 0
	if started_msec > 0:
		elapsed = int((Time.get_ticks_msec() - started_msec) / 1000.0)
	var accuracy := 0
	if shots > 0:
		accuracy = int(round(float(hits) / float(shots) * 100.0))
	return "Этаж %d, %s\nУбийства %d, время %d с, точность %d%%\n%s\nСид %d" % [
		floor_index + 1, _room_text(), kills, elapsed, accuracy, reason, seed_value
	]


func _room_text() -> String:
	var row := current_node()
	if row.is_empty():
		return "карта"
	return Layout.room_title(StringName(row["type"]), false)


func _on_kill(kind: StringName, _place: Vector3, _by_ap: bool) -> void:
	kills += 1
	var board := get_tree().get_first_node_in_group(&"loadout")
	if board != null:
		board.call(&"note_enemy", kind)


func _on_shot(_is_ap: bool, _place: Vector3, _direction: Vector3) -> void:
	shots += 1


func _on_hit(_victim: StringName, source: StringName, _place: Vector3, _damage: int) -> void:
	if source == &"player_bullet":
		hits += 1
