## Headless combat audit. Not part of the game. Prints AUDIT lines.
## Док: docs/AUDIT_COMBAT.md › 7. Замеры. Проверка, в игру не входит
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Catalog := preload("res://scripts/data/catalog.gd")
const Relics := preload("res://scripts/data/relics.gd")
const Director := preload("res://scripts/world/director.gd")
const Layout := preload("res://scripts/world/layout.gd")
const TacticsScript := preload("res://scripts/world/tactics.gd")
const PlayerScript := preload("res://scripts/actors/player.gd")
const BulletScript := preload("res://scripts/combat/bullet.gd")
const PoolScript := preload("res://scripts/combat/pool.gd")

const SOLO: Array[StringName] = [
	&"runner", &"shooter", &"heavy", &"shield", &"grenadier", &"sapper", &"elite",
	&"swarm", &"charger", &"sniper", &"medic", &"summoner", &"saboteur",
]
const BOSSES: Array[StringName] = [&"boss_0", &"boss_1", &"boss_2", &"mini_0", &"mini_1", &"mini_2"]
const GUNS: Array[StringName] = [&"revolver", &"smg", &"shotgun", &"rifle", &"machine_gun", &"launcher"]


func _init() -> void:
	if OS.get_environment("AUDIT_PART") == "wave":
		Log.say("AUDIT WAVE_POOL")
	else:
		Log.reset()
	_plans()
	_ttk()
	_relics()
	var world := World.new()
	root.add_child(world)
	current_scene = world
	var driver := Driver.new()
	driver.tree_ref = self
	world.add_child(driver)


func _plans() -> void:
	for floor_index: int in 3:
		var bodies := 0
		var waves := 0
		var biggest := 0
		var rooms := 0
		for seed: int in 12:
			var rng := RandomNumberGenerator.new()
			rng.seed = 1000 + seed * 17 + floor_index
			var plan: Array = Director.plan(Layout.ROOM_COMBAT, floor_index, rng)
			rooms += 1
			for wave: Variant in plan:
				var pack := wave as Array
				waves += 1
				bodies += pack.size()
				biggest = maxi(biggest, pack.size())
		var mean_bodies := float(bodies) / float(rooms)
		var mean_wave := float(bodies) / float(maxi(1, waves))
		Log.say("AUDIT PLAN floor=%d rooms=%d mean_bodies=%.1f mean_wave=%.2f max_wave=%d waves_per_room=%.2f" % [floor_index, rooms, mean_bodies, mean_wave, biggest, float(waves) / float(rooms)])


func _ttk() -> void:
	for gun: StringName in GUNS:
		var prof := Relics.slot(gun)
		var damage := int(prof.get("damage", 1))
		var shots := 1
		if gun == &"shotgun":
			shots = Config.SHOTGUN_PELLETS
		var interval := float(prof.get("interval", 1.0))
		var burst := damage * shots
		Log.say("AUDIT GUN %s damage=%d shots=%d burst=%d interval=%.2f fast=%.2f long=%.2f kind=%s mag=%s reserve=%s" % [gun, damage, shots, burst, interval, float(prof.get("fast", 0.0)), float(prof.get("long", 0.0)), str(prof.get("kind", "")), str(prof.get("mag", "")), str(prof.get("reserve", ""))])
		for kind: StringName in SOLO + BOSSES:
			var hp := int(Catalog.ENEMIES[kind]["hp"])
			var hard := maxi(1, int(round(float(hp) * Config.HARD_HP)))
			var hits := int(ceil(float(hp) / float(maxi(1, burst))))
			var hits_hard := int(ceil(float(hard) / float(maxi(1, burst))))
			if kind == &"heavy" or kind == &"elite":
				if StringName(prof.get("kind", &"")) == &"raw":
					var raw := Config.HEAVY_RAW_DAMAGE
					hits = int(ceil(float(hp) / float(raw)))
					hits_hard = int(ceil(float(hard) / float(raw)))
			Log.say("AUDIT TTK gun=%s kind=%s hp=%d hard_hp=%d hits=%d hits_hard=%d" % [gun, kind, hp, hard, hits, hits_hard])


func _relics() -> void:
	var burn := 0
	var spark := 0
	var pierce := 0
	var mag := 0
	var reload := 0
	var heal := 0
	var plate := 0
	for row: Dictionary in Relics.ITEMS:
		var effect := StringName(row.get("effect", &""))
		var power := int(row.get("power", 0))
		match effect:
			&"burn":
				burn += power
			&"spark":
				spark += power
			&"pierce":
				pierce += power
			&"mag":
				mag += power
			&"reload":
				reload += power
			&"kill_heal":
				heal += power
			&"cover_plate":
				plate += power
	Log.say("AUDIT RELIC burn=%d spark=%d pierce=%d mag=%d reload_points=%d kill_heal=%d cover_plate=%d items=%d" % [burn, spark, pierce, mag, reload, heal, plate, Relics.ITEMS.size()])


class Log:
	const PATH := "C:/Users/valeru19/AppData/Local/Temp/bullet_audit.txt"

	static func reset() -> void:
		var file := FileAccess.open(PATH, FileAccess.WRITE)
		if file != null:
			file.store_line("AUDIT START")
			file.close()

	static func say(line: String) -> void:
		print(line)
		var file := FileAccess.open(PATH, FileAccess.READ_WRITE)
		if file == null:
			file = FileAccess.open(PATH, FileAccess.WRITE)
		if file == null:
			return
		file.seek_end()
		file.store_line(line)
		file.close()


class World extends Node3D:
	func is_running() -> bool:
		return true

	func end_game(_win: bool = false, _why: String = "") -> void:
		pass

	func micro_slow() -> void:
		pass

	func hit_stop(_seconds: float) -> void:
		pass

	func add_shake(_amount: Vector3) -> void:
		pass

	func add_kick(_dir: Vector3, _time: float) -> void:
		pass

	func set_blackout(_on: bool) -> void:
		pass

	var drops: Array[Vector3] = []
	var drop_amounts: Array[int] = []
	var dropped := 0
	var picked := 0

	func drop_kill_ammo(place: Vector3, source: Node = null) -> void:
		var id := &"runner"
		if source != null:
			var raw: Variant = source.get(&"kind")
			if raw != null:
				id = StringName(raw)
		var amount := Config.ammo_mean(id)
		drops.append(place)
		drop_amounts.append(amount)
		dropped += amount

	func take_drops(player: Node3D, weapon: Node) -> int:
		var got := 0
		var keep_at: Array[Vector3] = []
		var keep_n: Array[int] = []
		for i: int in drops.size():
			if player.global_position.distance_to(drops[i]) <= Config.PICKUP_RANGE:
				weapon.call(&"add_reserve", drop_amounts[i])
				got += drop_amounts[i]
				picked += drop_amounts[i]
			else:
				keep_at.append(drops[i])
				keep_n.append(drop_amounts[i])
		drops = keep_at
		drop_amounts = keep_n
		return got


class Driver extends Node:
	var tree_ref: SceneTree
	var phase := 0
	var clock := 0.0
	var limit := 60.0
	var player: CharacterBody3D
	var tactics: Node
	var enemy: Node
	var hp0 := 0
	var hits := 0
	var last_hp := 0
	var still := 0.0
	var idle := 0.0
	var windups := 0
	var saw_wind := false
	var circle := false
	var angle := 0.0
	var dmg30 := -1
	var alive_sum := 0
	var alive_n := 0
	var alive_peak := 0
	var first_hit := -1.0
	var queue: Array = []
	var waves: Array = []
	var spawn_wait := 0.0
	var label := ""
	var solo_i := 0
	var boss_i := 0
	var wave_i := 0
	var pool: Node
	var samples := ""
	var next_mark := 10.0
	var dry := 0.0
	var probe_body: Node
	var probe_bullet: Node
	var probe_before := 0
	var probe_armed := false
	var reload_tap := false
	var planned := 0

	func _ready() -> void:
		Engine.time_scale = 8.0
		for action: StringName in [&"fire", &"reload"]:
			if not InputMap.has_action(action):
				InputMap.add_action(action)
		var floor_body := StaticBody3D.new()
		floor_body.collision_layer = Config.LAYER_WORLD
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(80.0, 1.0, 80.0)
		shape.shape = box
		shape.position = Vector3(0.0, -0.5, 0.0)
		floor_body.add_child(shape)
		add_child(floor_body)
		tactics = Node.new()
		tactics.set_script(TacticsScript)
		add_child(tactics)
		tactics.call(&"bind", {"radius": 16})
		player = CharacterBody3D.new()
		player.set_script(PlayerScript)
		add_child(player)
		player.hp = 500000
		player.set_physics_process(false)
		player.set_process(false)
		_new_pool()
		var weapon := player.get_node("Weapon")
		weapon.call(&"set_pool", pool)
		weapon.set_physics_process(false)
		tactics.call(&"set_player", player)
		var effects := EffectsStub.new()
		effects.name = "Effects"
		add_child(effects)
		var waves := WavesStub.new()
		waves.name = "Waves"
		waves.driver = self
		add_child(waves)
		var cover := Node3D.new()
		cover.name = "Cover"
		cover.position = Vector3(0.0, 0.0, 1.2)
		add_child(cover)
		cover.add_to_group(&"covers")
		tactics.call(&"register_cover", cover)
		var part := OS.get_environment("AUDIT_PART")
		if part == "wave":
			phase = 2
			_begin_wave()
		elif part == "focus":
			phase = 0
			_begin_solo()
		else:
			_begin_solo()

	func _physics_process(delta: float) -> void:
		if circle:
			angle += delta * (Config.PLAYER_SPEED / 5.0)
			player.global_position = Vector3(cos(angle) * 5.0, 0.9, sin(angle) * 5.0)
			player.velocity = Vector3(-sin(angle) * Config.PLAYER_SPEED, 0.0, cos(angle) * Config.PLAYER_SPEED)
		else:
			player.global_position = Vector3(0.0, 0.9, 0.0)
			player.velocity = Vector3.ZERO
		if phase == 2:
			_aim_gun()
			_hold_trigger()
			player.get_node("Weapon").call(&"_physics_process", delta)
			var world := get_parent() as World
			if world != null:
				world.take_drops(player, player.get_node("Weapon"))
			if _gun_dry():
				dry += delta
		else:
			Input.action_release(&"fire")
			Input.action_release(&"reload")
		if phase == 0:
			_tick_one(delta)
		elif phase == 1:
			_tick_one(delta)
		elif phase == 2:
			_tick_wave(delta)
		elif phase == 3:
			_tick_probe(delta)

	func _tick_one(delta: float) -> void:
		clock += delta
		if player.hp < last_hp:
			hits += 1
			if first_hit < 0.0:
				first_hit = clock
			last_hp = player.hp
		else:
			last_hp = player.hp
		if enemy != null and is_instance_valid(enemy):
			var speed := 0.0
			if enemy is CharacterBody3D:
				speed = (enemy as CharacterBody3D).velocity.length()
			var winding := _winding(enemy)
			if speed < 0.2:
				still += delta
				if not winding:
					idle += delta
			if winding and not saw_wind:
				windups += 1
			saw_wind = winding
		if clock < limit:
			return
		var kind := "dead"
		if enemy != null and is_instance_valid(enemy):
			kind = str(int(enemy.get("hp")))
		var pct := 100.0 * still / limit
		var idle_pct := 100.0 * idle / limit
		var dist := -1.0
		if enemy != null and is_instance_valid(enemy):
			dist = enemy.global_position.distance_to(player.global_position)
		Log.say("AUDIT SOLO label=%s hits=%d dmg=%d windups=%d still_s=%.1f still_pct=%.0f idle_s=%.1f idle_pct=%.0f dist=%.1f enemy_hp=%s first=%.2f" % [label, hits, hp0 - player.hp, windups, still, pct, idle, idle_pct, dist, kind, first_hit])
		_clear_enemy()
		if phase == 0:
			solo_i += 1
			if solo_i < _solo_list().size():
				_begin_solo()
			else:
				phase = 1
				boss_i = 0
				_begin_boss()
		else:
			boss_i += 1
			if boss_i < _boss_list().size():
				_begin_boss()
			elif OS.get_environment("AUDIT_PART") == "focus":
				phase = 3
			else:
				phase = 2
				wave_i = 0
				_begin_wave()

	func _tick_wave(delta: float) -> void:
		clock += delta
		if player.hp < last_hp:
			if first_hit < 0.0:
				first_hit = clock
			last_hp = player.hp
		if not queue.is_empty():
			spawn_wait -= delta
			if spawn_wait <= 0.0:
				_spawn(String(queue.pop_front()), _edge())
				spawn_wait = Config.SPAWN_INTERVAL
		elif _alive_count() == 0 and not waves.is_empty():
			var next: Variant = waves.pop_front()
			queue = next as Array
			spawn_wait = Config.WAVE_GAP
		var alive := _alive_count()
		alive_sum += alive
		alive_n += 1
		alive_peak = maxi(alive_peak, alive)
		if clock >= next_mark:
			samples += "%d:%d " % [int(next_mark), alive]
			next_mark += 10.0
		if clock >= 30.0 and dmg30 < 0:
			dmg30 = hp0 - player.hp
		if clock < limit:
			return
		var world := get_parent() as World
		var dropped := 0
		var picked := 0
		if world != null:
			dropped = world.dropped
			picked = world.picked
		var weapon := player.get_node("Weapon")
		var gun: StringName = weapon.call(&"active_gun")
		var rounds := str(weapon.call(&"_rounds", gun))
		var stock := int(weapon.call(&"_stock", gun))
		Log.say("AUDIT WAVE label=%s planned=%d dmg30=%d dmg60=%d alive_mean=%.2f alive_peak=%d first=%.2f dry_s=%.1f dropped=%d picked=%d rounds=%s stock=%d samples=%s" % [label, planned, dmg30, hp0 - player.hp, float(alive_sum) / float(maxi(1, alive_n)), alive_peak, first_hit, dry, dropped, picked, rounds, stock, samples])
		_clear_enemy()
		wave_i += 1
		if wave_i < 6:
			_begin_wave()
		else:
			phase = 3

	func _solo_list() -> Array[StringName]:
		if OS.get_environment("AUDIT_PART") == "focus":
			return [&"sniper", &"grenadier", &"summoner", &"saboteur"]
		return SOLO

	func _boss_list() -> Array[StringName]:
		if OS.get_environment("AUDIT_PART") == "focus":
			return [&"boss_0", &"boss_1", &"mini_0"]
		return BOSSES

	func _begin_solo() -> void:
		label = "solo_" + String(_solo_list()[solo_i])
		circle = false
		_arm(_solo_list()[solo_i], Vector3(0.0, 0.7, 8.0))

	func _begin_boss() -> void:
		label = "boss_" + String(_boss_list()[boss_i])
		circle = false
		_arm(_boss_list()[boss_i], Vector3(0.0, 0.7, 8.0))

	func _begin_wave() -> void:
		var floor_index := wave_i % 3
		circle = wave_i >= 3
		label = "wave_f%d_%s" % [floor_index, "circle" if circle else "still"]
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242 + floor_index
		var plan: Array = Director.plan(Layout.ROOM_COMBAT, floor_index, rng)
		waves = plan.duplicate(true)
		planned = 0
		for pack: Variant in plan:
			planned += (pack as Array).size()
		queue = []
		player.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 0.0))
		_new_pool()
		if not waves.is_empty():
			queue = waves.pop_front()
		spawn_wait = 0.2
		clock = 0.0
		limit = 60.0
		hits = 0
		still = 0.0
		windups = 0
		saw_wind = false
		first_hit = -1.0
		dmg30 = -1
		alive_sum = 0
		alive_n = 0
		alive_peak = 0
		player.hp = 500000
		hp0 = player.hp
		last_hp = player.hp
		enemy = null
		samples = ""
		next_mark = 10.0
		dry = 0.0
		var world := get_parent() as World
		if world != null:
			world.drops.clear()
			world.drop_amounts.clear()
			world.dropped = 0
			world.picked = 0
		player.get_node("Weapon").call(&"reset_slots")

	func _new_pool() -> void:
		if pool != null:
			pool.queue_free()
		pool = Node.new()
		pool.set_script(PoolScript)
		add_child(pool)
		var factory := func() -> Node:
			var bullet := CharacterBody3D.new()
			bullet.set_script(BulletScript)
			add_child(bullet)
			return bullet
		pool.call(&"setup", Config.BULLET_POOL_LIMIT, factory)
		var weapon := player.get_node_or_null("Weapon")
		if weapon != null:
			weapon.call(&"set_pool", pool)

	func _arm(kind: StringName, at: Vector3) -> void:
		_clear_enemy()
		clock = 0.0
		hits = 0
		still = 0.0
		idle = 0.0
		windups = 0
		saw_wind = false
		first_hit = -1.0
		player.hp = 500000
		hp0 = player.hp
		last_hp = player.hp
		enemy = _spawn(String(kind), at)

	func _spawn(kind: String, at: Vector3) -> Node:
		var row: Dictionary = Catalog.ENEMIES[StringName(kind.split("@")[0])]
		var body := CharacterBody3D.new()
		body.set_script(row["script"])
		body.set(&"kind", StringName(kind.split("@")[0]))
		body.set(&"hp", int(row["hp"]))
		body.set(&"speed", float(row["speed"]))
		body.set(&"color", row["color"])
		if row.has(&"behavior"):
			body.set(&"behavior", row[&"behavior"])
		if row.has(&"title"):
			body.set(&"title", String(row[&"title"]))
		if row.has(&"phases"):
			body.set(&"phases", int(row[&"phases"]))
		if row.has(&"hunt_speed"):
			body.set(&"hunt_speed", float(row[&"hunt_speed"]))
		if row.has(&"melee_damage"):
			body.set(&"melee_damage", int(row[&"melee_damage"]))
			body.set(&"melee_range", float(row[&"melee_range"]))
			body.set(&"melee_cooldown", float(row[&"melee_cooldown"]))
		if row.has(&"fire_interval"):
			body.set(&"fire_range", float(row[&"fire_range"]))
			body.set(&"fire_interval", float(row[&"fire_interval"]))
			body.set(&"hunt_interval", float(row[&"hunt_interval"]))
			body.set(&"shot_damage", int(row[&"shot_damage"]))
			body.set(&"retarget_interval", float(row[&"retarget_interval"]))
		body.set(&"bullet_pool", pool)
		body.position = at
		add_child(body)
		return body

	func _winding(body: Node) -> bool:
		if body.get("_wind") != null and float(body.get("_wind")) > 0.0:
			return true
		if body.get("_telegraph") != null and float(body.get("_telegraph")) > 0.0:
			return true
		if body.get("_line") != null and float(body.get("_line")) > 0.0:
			return true
		var attack: Variant = body.get("_attack")
		return attack != null and String(attack) != ""

	func _alive_count() -> int:
		var n := 0
		for node: Node in get_tree().get_nodes_in_group(&"enemies"):
			if int(node.get(&"hp")) > 0:
				n += 1
		return n

	func _edge() -> Vector3:
		var side := randi() % 4
		var along := randf_range(-10.0, 10.0)
		match side:
			0:
				return Vector3(along, 0.7, 12.0)
			1:
				return Vector3(along, 0.7, -12.0)
			2:
				return Vector3(12.0, 0.7, along)
		return Vector3(-12.0, 0.7, along)

	func _clear_enemy() -> void:
		for group_name: StringName in [&"enemies", &"grenades", &"charges"]:
			for node: Node in get_tree().get_nodes_in_group(group_name):
				node.set_physics_process(false)
				node.remove_from_group(group_name)
				node.queue_free()
		enemy = null

	func _aim_gun() -> void:
		var best: Node3D = null
		var best_d := 99999.0
		for node: Node in get_tree().get_nodes_in_group(&"enemies"):
			if int(node.get(&"hp")) <= 0:
				continue
			var body := node as Node3D
			if body == null:
				continue
			var dist := player.global_position.distance_squared_to(body.global_position)
			if dist < best_d:
				best_d = dist
				best = body
		if best == null:
			return
		var target := best.global_position
		target.y = player.global_position.y
		if not target.is_finite() or player.global_position.distance_squared_to(target) < 0.04:
			return
		player.look_at(target, Vector3.UP)

	func _hold_trigger() -> void:
		var weapon := player.get_node("Weapon")
		var gun: StringName = weapon.call(&"active_gun")
		var rounds := str(weapon.call(&"_rounds", gun))
		if rounds.is_empty():
			Input.action_release(&"fire")
			if reload_tap:
				Input.action_release(&"reload")
			else:
				Input.action_press(&"reload")
			reload_tap = not reload_tap
		else:
			reload_tap = false
			Input.action_release(&"reload")
			Input.action_press(&"fire")

	func _gun_dry() -> bool:
		var weapon := player.get_node("Weapon")
		var gun: StringName = weapon.call(&"active_gun")
		var rounds := str(weapon.call(&"_rounds", gun))
		return rounds.is_empty() and int(weapon.call(&"_stock", gun)) <= 0

	func _tick_probe(delta: float) -> void:
		if not probe_armed:
			_clear_enemy()
			Input.action_release(&"fire")
			Input.action_release(&"reload")
			probe_body = _spawn("runner", Vector3(0.0, 0.7, 1.2))
			probe_before = int(probe_body.get(&"hp"))
			probe_bullet = CharacterBody3D.new()
			probe_bullet.set_script(BulletScript)
			add_child(probe_bullet)
			probe_bullet.call(&"launch", Vector3(0.0, 0.0, 1.0), Vector3(0.0, Config.BULLET_HEIGHT, 0.2), true, Config.AP_DAMAGE, true, 30.0, false)
			probe_armed = true
			clock = 0.0
			return
		clock += delta
		if clock < 0.45:
			return
		var after := -1
		if is_instance_valid(probe_body):
			after = int(probe_body.get(&"hp"))
		var ids: Variant = probe_bullet.get(&"_hit_ids")
		var n := 0
		if ids is Array:
			n = (ids as Array).size()
		Log.say("AUDIT DOUBLE before=%d after=%d lost=%d bullet_hits=%d" % [probe_before, after, probe_before - after, n])
		Log.say("AUDIT DONE")
		tree_ref.quit(0)


class EffectsStub extends Node:
	func _ready() -> void:
		add_to_group(&"effects")

	func explode(place: Vector3, source: Node, scale: float = 1.0) -> void:
		_blast(place, source, Config.BLAST_RADIUS * scale)

	func explode_tuned(place: Vector3, source: Node, radius: float, _damage: int, _cover_damage: int) -> void:
		_blast(place, source, radius)

	func _blast(place: Vector3, source: Node, radius: float) -> void:
		var body := get_tree().get_first_node_in_group(&"player") as Node3D
		if body == null or body == source:
			return
		if body.global_position.distance_to(place) > radius:
			return
		body.call(&"take_damage", Config.BLAST_PLAYER_DAMAGE, "взрыв")


class WavesStub extends Node:
	var driver: Node

	func _ready() -> void:
		add_to_group(&"waves")

	func spawn_extra(kind: String, at: Vector3) -> void:
		if driver != null:
			driver.call(&"_spawn", kind, at)

	func enemy_died() -> void:
		pass
