## Звук выстрела: пары ствол×патрон, пик, глушитель, стена, режимы штурмовой, радиус слуха.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, shot_synth.gd, sound.gd, weapon.gd.
## Док: docs/WEAPONS.md › Звук выстрела.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает shot_synth.gd.
const ShotSynth := preload("res://scripts/fx/shot_synth.gd")
## Подключает sound.gd.
const SoundScript := preload("res://scripts/fx/sound.gd")
## Подключает weapon.gd (ствол в руках).
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")

## Восемь стволов игрока для рендера выстрела.
const GUNS: Array[StringName] = [
	&"revolver", &"smg", &"rifle", &"shotgun", &"dmr", &"sniper_rifle", &"machine_gun", &"launcher",
]
## Пять типов патрона для рендера выстрела.
const AMMO: Array[StringName] = [&"fmj", &"ap", &"fire", &"he", &"shrap"]


## Греет синтезатор и гоняет отличия, пик, глушитель, стену, режимы и слух.
func _process(_delta: float) -> bool:
	var bad := 0
	var synth: RefCounted = ShotSynth.new()
	synth.call(&"warm")
	bad += _distinct(synth)
	bad += _clip(synth)
	bad += _suppress(synth)
	bad += _wall(synth)
	bad += _rifle_modes(synth)
	bad += _hear()
	print("SOUND bad=%d" % bad)
	if bad > 0:
		push_error("звук выстрела разошёлся с проверкой")
		quit(1)
		return true
	print("SOUND_EXIT 0")
	quit(0)
	return true


## Каждая пара ствол×патрон отличается длиной, пиком или спектром.
func _distinct(synth: RefCounted) -> int:
	var rows: Array[Dictionary] = []
	for gun: StringName in GUNS:
		for ammo: StringName in AMMO:
			var buf: PackedFloat32Array = synth.call(&"render", gun, ammo)
			rows.append({
				"id": "%s/%s" % [String(gun), String(ammo)],
				"dur": float(synth.call(&"duration_of", buf)),
				"peak": float(synth.call(&"peak_of", buf)),
				"spec": synth.call(&"spectrum_of", buf) as Vector3,
			})
	var bad := 0
	for i: int in rows.size():
		for j: int in range(i + 1, rows.size()):
			if _same(rows[i], rows[j]):
				print("SOUND same %s %s" % [rows[i]["id"], rows[j]["id"]])
				bad += 1
	return bad


## Пик базы и живого рендера не выше SOUND_PEAK.
func _clip(synth: RefCounted) -> int:
	var bad := 0
	for gun: StringName in GUNS:
		for ammo: StringName in AMMO:
			var buf: PackedFloat32Array = synth.call(&"render", gun, ammo)
			var peak := float(synth.call(&"peak_of", buf))
			if peak > Config.SOUND_PEAK + 0.0001:
				print("SOUND clip %s %s peak=%.3f" % [String(gun), String(ammo), peak])
				bad += 1
			if peak < 0.05:
				print("SOUND quiet %s %s peak=%.3f" % [String(gun), String(ammo), peak])
				bad += 1
	return bad


## Глушитель тише примерно на 6–8 дБ.
func _suppress(synth: RefCounted) -> int:
	var loud: PackedFloat32Array = synth.call(&"render", &"rifle", &"fmj")
	var quiet: PackedFloat32Array = synth.call(
		&"render", &"rifle", &"fmj", &"auto", 0, true, false, 1.0
	)
	var a := float(synth.call(&"peak_of", loud))
	var b := float(synth.call(&"peak_of", quiet))
	if b >= a:
		print("SOUND suppressor not quieter %.3f %.3f" % [a, b])
		return 1
	var db := linear_to_db(b / maxf(a, 0.0001))
	if db > -5.5 or db < -8.5:
		print("SOUND suppressor db=%.2f" % db)
		return 1
	return 0


## Сквозь стену тише и меньше верха.
func _wall(synth: RefCounted) -> int:
	var open: PackedFloat32Array = synth.call(&"render", &"rifle", &"fmj")
	var shut: PackedFloat32Array = synth.call(
		&"render", &"rifle", &"fmj", &"auto", 0, false, true, 1.0
	)
	var a := float(synth.call(&"peak_of", open))
	var b := float(synth.call(&"peak_of", shut))
	if b >= a * 0.85:
		print("SOUND wall peak %.3f %.3f" % [a, b])
		return 1
	var hi_open: Vector3 = synth.call(&"spectrum_of", open)
	var hi_shut: Vector3 = synth.call(&"spectrum_of", shut)
	if hi_shut.z >= hi_open.z * 0.75:
		print("SOUND wall high %.4f %.4f" % [hi_open.z, hi_shut.z])
		return 1
	var far: PackedFloat32Array = synth.call(
		&"render", &"rifle", &"fmj", &"auto", 0, false, false, 8.0
	)
	if float(synth.call(&"peak_of", far)) >= a:
		print("SOUND distance")
		return 1
	return 0


## Одиночный, очередь и авто штурмовой отличаются длиной и нарастанием.
func _rifle_modes(synth: RefCounted) -> int:
	var single: PackedFloat32Array = synth.call(&"render", &"rifle", &"fmj", &"single", 0)
	var burst0: PackedFloat32Array = synth.call(&"render", &"rifle", &"fmj", &"burst", 0)
	var burst3: PackedFloat32Array = synth.call(&"render", &"rifle", &"fmj", &"burst", 3)
	var auto0: PackedFloat32Array = synth.call(&"render", &"rifle", &"fmj", &"auto", 0)
	var auto7: PackedFloat32Array = synth.call(&"render", &"rifle", &"fmj", &"auto", 7)
	var bad := 0
	if float(synth.call(&"peak_of", burst0)) >= float(synth.call(&"peak_of", single)):
		print("SOUND burst first not shorter/quieter")
		bad += 1
	if float(synth.call(&"peak_of", auto0)) >= float(synth.call(&"peak_of", auto7)):
		print("SOUND auto no crescendo")
		bad += 1
	if absf(float(synth.call(&"duration_of", burst0)) - float(synth.call(&"duration_of", burst3))) < 0.001:
		if float(synth.call(&"peak_of", burst0)) == float(synth.call(&"peak_of", burst3)):
			print("SOUND burst same sample")
			bad += 1
	if Config.RIFLE_SINGLE_INTERVAL <= Config.FIRE_INTERVAL:
		print("SOUND rifle tempo")
		bad += 1
	if Config.RIFLE_BURST_TAIL <= Config.RIFLE_BURST_INTERVAL:
		print("SOUND burst pause")
		bad += 1
	return bad


## Глушитель режет радиус слуха по прежним правилам hear_scale.
func _hear() -> int:
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	root.add_child(weapon)
	weapon.set_physics_process(false)
	weapon.call(&"reset_slots")
	weapon.call(&"apply_start", &"rifle")
	var open := Config.HEAR_SHOT_AIR * float(weapon.call(&"hear_scale"))
	weapon.call(&"install_attachment", &"suppressor")
	var quiet := Config.HEAR_SHOT_AIR * float(weapon.call(&"hear_scale"))
	var night_open := Config.HEAR_SHOT
	var night_quiet := Config.HEAR_SHOT * float(weapon.call(&"hear_scale"))
	weapon.free()
	if quiet >= open or night_quiet >= night_open:
		print("SOUND hear suppressor %.2f %.2f" % [open, quiet])
		return 1
	if absf(float(Config.ATTACH_SUPPRESSOR_HEAR) - 0.40) > 0.0001:
		print("SOUND hear scale changed")
		return 1
	var sound := Node.new()
	sound.set_script(SoundScript)
	root.add_child(sound)
	var buf: PackedFloat32Array = sound.call(&"preview_shot", &"smg", &"ap")
	sound.free()
	if buf.is_empty():
		print("SOUND preview empty")
		return 1
	return 0


## Две записи совпадают по длине, пику и спектру в допусках проверки.
func _same(a: Dictionary, b: Dictionary) -> bool:
	if absf(float(a["dur"]) - float(b["dur"])) > 0.008:
		return false
	if absf(float(a["peak"]) - float(b["peak"])) > 0.012:
		return false
	var sa: Vector3 = a["spec"]
	var sb: Vector3 = b["spec"]
	if sa.distance_to(sb) > 0.0008:
		return false
	return true
