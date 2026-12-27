## Слух с затуханием и last_known. Держит tactics, autoload нет.
## Считает пересечения стена/дверь одним лучом по сетке, только по событию выстрела.
## Док: docs/ENEMIES.md › Слух и память
extends RefCounted

const Config := preload("res://scripts/data/config.gd")
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")

## nid → точка, которую враг считает позицией игрока.
var pos: Dictionary = {}
var conf: Dictionary = {}
var spread: Dictionary = {}
var at: Dictionary = {}
var src: Dictionary = {}
var react: Dictionary = {}
var shared: Dictionary = {}
var hunt: Dictionary = {}
var patrol_i: Dictionary = {}
var share_q: Array = []
var posts: Dictionary = {}
var clock: float = 0.0


func clear() -> void:
	pos.clear()
	conf.clear()
	spread.clear()
	at.clear()
	src.clear()
	react.clear()
	shared.clear()
	hunt.clear()
	patrol_i.clear()
	share_q.clear()
	posts.clear()
	clock = 0.0


func forget(id: int) -> void:
	pos.erase(id)
	conf.erase(id)
	spread.erase(id)
	at.erase(id)
	src.erase(id)
	react.erase(id)
	shared.erase(id)
	hunt.erase(id)
	patrol_i.erase(id)


func informed(id: int) -> bool:
	if not pos.has(id):
		return false
	return float(conf.get(id, 0.0)) >= Config.MEM_CONF_MIN


func ready(id: int) -> bool:
	if not informed(id):
		return false
	return clock + 0.0001 >= float(react.get(id, 0.0))


func point(id: int) -> Vector3:
	if not pos.has(id):
		return Vector3(0.0, 9999.0, 0.0)
	return pos[id] as Vector3


func snapshot(id: int) -> Dictionary:
	return {
		"pos": point(id),
		"confidence": float(conf.get(id, 0.0)),
		"spread": float(spread.get(id, 0.0)),
		"time": float(at.get(id, 0.0)),
		"source": src.get(id, &""),
	}


## Уверенность падает сама. LOS не трогаем — его пишет tactics каждый кадр.
func tick(delta: float) -> void:
	clock += delta
	var drop: Array[int] = []
	for id: Variant in conf.keys():
		var n := int(id)
		conf[n] = float(conf[n]) - Config.MEM_CONF_DECAY * delta
		if float(conf[n]) < Config.MEM_CONF_MIN:
			drop.append(n)
	for n: int in drop:
		shared.erase(n)
		hunt.erase(n)


func flush_share(bodies: Array) -> void:
	if share_q.is_empty():
		return
	var keep: Array = []
	for row: Variant in share_q:
		var job: Dictionary = row
		if clock + 0.0001 < float(job.get("due", 0.0)):
			keep.append(job)
			continue
		var id := int(job.get("id", -1))
		var found: Node3D = null
		for item: Variant in bodies:
			if item is Node3D and Steer.nid(item) == id:
				found = item as Node3D
				break
		if found == null:
			continue
		_write(
			id,
			job.get("pos") as Vector3,
			float(job.get("conf", 0.0)),
			float(job.get("spread", 0.0)),
			&"shared",
			0.0
		)
	share_q = keep


func mark_seen(id: int, place: Vector3) -> void:
	if src.get(id, &"") == &"seen" and float(conf.get(id, 0.0)) >= 0.99:
		pos[id] = place
		conf[id] = 1.0
		spread[id] = 0.0
		at[id] = clock
		return
	_write(id, place, 1.0, 0.0, &"seen", 0.0)


func mark_heard(
	id: int,
	place: Vector3,
	distance: float,
	walls: int,
	kind: StringName,
) -> void:
	var spr := minf(
		Config.MEM_SPREAD_CAP,
		1.0 + distance * 0.12 + float(walls) * 1.5
	)
	var wait := float(Config.HEAR_REACT.get(kind, 0.6))
	_write(id, _jitter(id, place, spr), Config.MEM_HEAR_CONF, spr, &"heard", wait)


func queue_share(from_id: int, bodies: Array, place: Vector3, spr: float, confidence: float) -> void:
	if bool(shared.get(from_id, false)):
		return
	shared[from_id] = true
	var here := Vector3.ZERO
	for item: Variant in bodies:
		if not (item is Node3D):
			continue
		if Steer.nid(item) == from_id:
			here = (item as Node3D).global_position
			break
	for item: Variant in bodies:
		if not (item is Node3D):
			continue
		var other := item as Node3D
		var oid := Steer.nid(other)
		if oid == from_id:
			continue
		if other.global_position.distance_to(here) > Config.MEM_SHARE_RANGE:
			continue
		share_q.append(
			{
				"id": oid,
				"due": clock + Config.MEM_SHARE_DELAY,
				"pos": place,
				"spread": spr + Config.MEM_SHARE_SPREAD,
				"conf": maxf(0.0, confidence - Config.MEM_SHARE_CONF),
			}
		)


func pick_hunters(bodies: Array, kind_of: Callable) -> void:
	hunt.clear()
	var cand: Array = []
	for item: Variant in bodies:
		if not (item is Node3D):
			continue
		var body := item as Node3D
		var id := Steer.nid(body)
		if not ready(id):
			continue
		var kind: StringName = kind_of.call(body)
		var role: StringName = StringName(Config.TACTIC_ROLES.get(kind, &"pressure"))
		if role != &"pressure" and role != &"tank" and role != &"breaker":
			continue
		var gap := body.global_position.distance_to(point(id))
		cand.append({ "id": id, "gap": gap })
	cand.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["gap"]) < float(b["gap"]))
	for i: int in mini(Config.MEM_PURSUE_CAP, cand.size()):
		hunt[int(cand[i]["id"])] = true


func may_chase(id: int) -> bool:
	return bool(hunt.get(id, false))


func circle_point(id: int, origin: Vector3, spr: float) -> Vector3:
	var k := id % 4
	var yaw := float(k) * PI * 0.5
	var reach := maxf(spr, 1.2)
	match k:
		0:
			reach = maxf(0.4, spr * 0.35)
		1, 3:
			reach = maxf(1.6, spr * 0.85)
		_:
			reach = maxf(2.2, spr + 1.2)
	return origin + Vector3(sin(yaw), 0.0, cos(yaw)) * reach


func next_post(id: int, zone: int, here: Vector3) -> Vector3:
	var bag: Array = posts.get(zone, []) as Array
	if bag.is_empty():
		bag = posts.get(-1, []) as Array
	var ang := float(absi(id) % 6) * TAU / 6.0
	var side := Vector3(sin(ang), 0.0, cos(ang)) * Config.MEM_POST_GAP
	if bag.is_empty():
		return here + side
	var i := absi(id) % bag.size()
	var cur := int(patrol_i.get(id, i))
	if cur < 0 or cur >= bag.size():
		cur = i
	var want: Vector3 = bag[cur]
	if here.distance_to(want) < 0.85:
		cur = (cur + 1) % bag.size()
		patrol_i[id] = cur
		want = bag[cur]
	else:
		patrol_i[id] = cur
	return want + side


func rebuild_posts(
	zones: Dictionary,
	is_corner: Callable,
	is_hall: Callable,
	uncorner: Callable,
	in_cover: Callable,
) -> void:
	posts.clear()
	var by_zone: Dictionary = {}
	for key: Variant in zones.keys():
		if not (key is Vector2i):
			continue
		var cell: Vector2i = key
		var z := int(zones[cell])
		var world := Vector3(float(cell.x) * Config.GRID_STEP, 0.9, float(cell.y) * Config.GRID_STEP)
		if bool(is_hall.call(world)):
			continue
		if bool(is_corner.call(world)):
			continue
		if bool(in_cover.call(world)):
			continue
		var atp: Vector3 = uncorner.call(world)
		if bool(is_corner.call(atp)):
			continue
		if not by_zone.has(z):
			by_zone[z] = []
		(by_zone[z] as Array).append(atp)
	if by_zone.is_empty():
		by_zone[-1] = []
	for z: Variant in by_zone.keys():
		var raw: Array = by_zone[z]
		var picked: Array[Vector3] = []
		for atp: Variant in raw:
			var p: Vector3 = atp
			var ok := true
			for other: Vector3 in picked:
				if other.distance_to(p) < Config.MEM_POST_GAP:
					ok = false
					break
			if not ok:
				continue
			picked.append(p)
			if picked.size() >= 12:
				break
		if picked.size() < 2 and not raw.is_empty():
			picked.clear()
			var step := maxi(1, raw.size() / 4)
			for i: int in range(0, raw.size(), step):
				picked.append(raw[i] as Vector3)
				if picked.size() >= 4:
					break
		posts[int(z)] = picked


func hear_ok(from: Vector3, to: Vector3, base: float, hits_of: Callable) -> bool:
	var hits: Vector2i = hits_of.call(from, to)
	if hits.x + hits.y > Config.HEAR_MAX_HITS:
		return false
	var reach := base
	for _w: int in hits.x:
		reach *= Config.HEAR_WALL_MUL
	for _d: int in hits.y:
		reach *= Config.HEAR_DOOR_MUL
	return from.distance_to(to) <= reach + 0.05


func hear_spread(from: Vector3, to: Vector3, hits_of: Callable) -> float:
	var hits: Vector2i = hits_of.call(from, to)
	return minf(Config.MEM_SPREAD_CAP, 1.0 + from.distance_to(to) * 0.12 + float(hits.x) * 1.5)


func _write(id: int, place: Vector3, confidence: float, spr: float, source: StringName, wait: float) -> void:
	pos[id] = place
	conf[id] = confidence
	spread[id] = spr
	at[id] = clock
	src[id] = source
	react[id] = clock + wait
	if source != &"shared":
		shared[id] = false


func _jitter(id: int, place: Vector3, spr: float) -> Vector3:
	if spr <= 0.05:
		return place
	var h := (id * 1103515245 + int(clock * 97.0)) & 0x7fffffff
	var ang := float(h % 6283) / 1000.0
	var r := spr * float((h / 6283) % 1000) / 1000.0
	return place + Vector3(cos(ang), 0.0, sin(ang)) * r
