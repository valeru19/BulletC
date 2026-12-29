## Боевые звуки кроме выстрела игрока: кэш, пик, перезарядка, щелчок, материалы, взрывы, роли.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, sound_fx.gd, sound.gd, shot_synth.gd.
## Док: docs/WEAPONS.md › Звук боя.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает sound_fx.gd.
const SoundFx := preload("res://scripts/fx/sound_fx.gd")
## Подключает sound.gd.
const SoundScript := preload("res://scripts/fx/sound.gd")
## Подключает shot_synth.gd.
const ShotSynth := preload("res://scripts/fx/shot_synth.gd")

## Восемь стволов для звука перезарядки.
const GUNS: Array[StringName] = [
	&"revolver", &"smg", &"rifle", &"shotgun", &"dmr", &"sniper_rifle", &"machine_gun", &"launcher",
]
## Материалы попадания для отрисовки звука hit.
const HITS: Array[StringName] = [
	&"flesh", &"head", &"armor", &"shield", &"wood", &"metal", &"concrete", &"gas",
]
## Виды взрыва для рендера blast.
const BLASTS: Array[StringName] = [&"grenade", &"he", &"shrap", &"barrel", &"gas"]
## Роли врагов для рендера выстрела врага.
const FOES: Array[StringName] = [
	&"shooter", &"sniper", &"grenadier", &"heavy", &"elite", &"officer", &"beam",
]


## Греет SoundFx и гоняет кэш, пик, перезарядку, щелчок, попадания, взрывы, роли и стену.
func _process(_delta: float) -> bool:
	var bad := 0
	var fx: RefCounted = SoundFx.new()
	fx.call(&"warm")
	bad += _cache(fx)
	bad += _clip(fx)
	bad += _reload(fx)
	bad += _dry(fx)
	bad += _hits(fx)
	bad += _blasts(fx)
	bad += _foes(fx)
	bad += _wall(fx)
	print("SOUND_FX bad=%d" % bad)
	if bad > 0:
		push_error("боевой звук разошёлся с проверкой")
		quit(1)
		return true
	print("SOUND_FX_EXIT 0")
	quit(0)
	return true


## Повтор события не собирает новый шум.
func _cache(fx: RefCounted) -> int:
	var before := int(fx.call(&"builds"))
	fx.call(&"render", &"reload", &"rifle", &"long")
	fx.call(&"render", &"hit", &"metal")
	fx.call(&"render", &"blast", &"barrel")
	fx.call(&"render", &"shot", &"shooter")
	fx.call(&"warm")
	var after := int(fx.call(&"builds"))
	if after != before:
		print("SOUND_FX cache grew %d -> %d" % [before, after])
		return 1
	var sound := Node.new()
	sound.set_script(SoundScript)
	root.add_child(sound)
	var first := int(sound.call(&"fx_builds"))
	sound.call(&"preview_fx", &"dry")
	sound.call(&"preview_fx", &"dry")
	var second := int(sound.call(&"fx_builds"))
	sound.free()
	if second != first:
		print("SOUND_FX sound cache grew")
		return 1
	return 0


## Пик каждого буфера не выше SOUND_PEAK и не тишина.
func _clip(fx: RefCounted) -> int:
	var bad := 0
	for gun: StringName in GUNS:
		bad += _peak(fx, &"reload", gun, &"short")
		bad += _peak(fx, &"reload", gun, &"long")
	bad += _peak(fx, &"dry", &"", &"")
	bad += _peak(fx, &"ricochet", &"metal", &"ap")
	for hit: StringName in HITS:
		bad += _peak(fx, &"hit", hit, &"")
	for blast: StringName in BLASTS:
		bad += _peak(fx, &"blast", blast, &"")
	for foe: StringName in FOES:
		bad += _peak(fx, &"shot", foe, &"")
	return bad


## Короткая и долгая перезарядка ствола отличаются; штурмовая и дробовик тоже.
func _reload(fx: RefCounted) -> int:
	var bad := 0
	for gun: StringName in GUNS:
		var short_buf: PackedFloat32Array = fx.call(&"render", &"reload", gun, &"short")
		var long_buf: PackedFloat32Array = fx.call(&"render", &"reload", gun, &"long")
		if gun != &"shotgun" and _same(fx, short_buf, long_buf):
			print("SOUND_FX reload same %s" % String(gun))
			bad += 1
		var cancel_buf: PackedFloat32Array = fx.call(&"render", &"reload", gun, &"cancel")
		if _same(fx, cancel_buf, long_buf):
			print("SOUND_FX cancel like long %s" % String(gun))
			bad += 1
	var rifle: PackedFloat32Array = fx.call(&"render", &"reload", &"rifle", &"long")
	var shell: PackedFloat32Array = fx.call(&"render", &"reload", &"shotgun", &"step")
	if _same(fx, rifle, shell):
		print("SOUND_FX rifle and shotgun reload same")
		bad += 1
	return bad


## Пустая обойма — короткий щелчок, не выстрел.
func _dry(fx: RefCounted) -> int:
	var click: PackedFloat32Array = fx.call(&"render", &"dry")
	var synth: RefCounted = ShotSynth.new()
	var shot: PackedFloat32Array = synth.call(&"render", &"rifle", &"fmj")
	var bad := 0
	if float(fx.call(&"duration_of", click)) >= float(synth.call(&"duration_of", shot)):
		print("SOUND_FX dry too long")
		bad += 1
	if float(fx.call(&"peak_of", click)) >= float(synth.call(&"peak_of", shot)):
		print("SOUND_FX dry as loud as shot")
		bad += 1
	return bad


## Дерево, металл и пластина звучат по-разному. Голова выше мяса.
func _hits(fx: RefCounted) -> int:
	var bad := 0
	var wood: PackedFloat32Array = fx.call(&"render", &"hit", &"wood")
	var metal: PackedFloat32Array = fx.call(&"render", &"hit", &"metal")
	var armor: PackedFloat32Array = fx.call(&"render", &"hit", &"armor")
	var flesh: PackedFloat32Array = fx.call(&"render", &"hit", &"flesh")
	var head: PackedFloat32Array = fx.call(&"render", &"hit", &"head")
	var shield: PackedFloat32Array = fx.call(&"render", &"hit", &"shield")
	if _same(fx, wood, metal) or _same(fx, metal, armor) or _same(fx, wood, armor):
		print("SOUND_FX hits not distinct")
		bad += 1
	if _same(fx, flesh, head) or _same(fx, shield, metal):
		print("SOUND_FX head or shield")
		bad += 1
	var ping: PackedFloat32Array = fx.call(&"render", &"ricochet", &"metal", &"ap")
	if _same(fx, ping, metal):
		print("SOUND_FX ricochet like metal hit")
		bad += 1
	return bad


## Граната и бочка различимы; шрапнель не равна фугасу.
func _blasts(fx: RefCounted) -> int:
	var bad := 0
	var grenade: PackedFloat32Array = fx.call(&"render", &"blast", &"grenade")
	var barrel: PackedFloat32Array = fx.call(&"render", &"blast", &"barrel")
	var he: PackedFloat32Array = fx.call(&"render", &"blast", &"he")
	var shrap: PackedFloat32Array = fx.call(&"render", &"blast", &"shrap")
	var gas: PackedFloat32Array = fx.call(&"render", &"blast", &"gas")
	if _same(fx, grenade, barrel):
		print("SOUND_FX grenade like barrel")
		bad += 1
	if _same(fx, he, shrap) or _same(fx, gas, grenade):
		print("SOUND_FX blast pair")
		bad += 1
	if float(fx.call(&"duration_of", barrel)) >= float(fx.call(&"duration_of", gas)):
		print("SOUND_FX barrel not shorter than gas")
		bad += 1
	return bad


## Выстрел врага не совпадает с выстрелом игрока; роли отличаются; луч без хлопка.
func _foes(fx: RefCounted) -> int:
	var bad := 0
	var synth: RefCounted = ShotSynth.new()
	var player: PackedFloat32Array = synth.call(&"render", &"rifle", &"fmj")
	var shooter: PackedFloat32Array = fx.call(&"render", &"shot", &"shooter")
	var sniper: PackedFloat32Array = fx.call(&"render", &"shot", &"sniper")
	var heavy: PackedFloat32Array = fx.call(&"render", &"shot", &"heavy")
	var beam: PackedFloat32Array = fx.call(&"render", &"shot", &"beam")
	var grenadier: PackedFloat32Array = fx.call(&"render", &"shot", &"grenadier")
	if _same_shot(fx, synth, shooter, player):
		print("SOUND_FX enemy like player")
		bad += 1
	if _same(fx, shooter, sniper) or _same(fx, heavy, shooter) or _same(fx, grenadier, sniper):
		print("SOUND_FX foe roles")
		bad += 1
	if _same(fx, beam, shooter):
		print("SOUND_FX beam like shot")
		bad += 1
	if float(fx.call(&"duration_of", beam)) > 0.12:
		print("SOUND_FX beam too long")
		bad += 1
	return bad


## Сквозь стену тише, дальше тише.
func _wall(fx: RefCounted) -> int:
	var open: PackedFloat32Array = fx.call(&"render", &"blast", &"grenade", &"", false, 1.0)
	var shut: PackedFloat32Array = fx.call(&"render", &"blast", &"grenade", &"", true, 1.0)
	var far: PackedFloat32Array = fx.call(&"render", &"blast", &"grenade", &"", false, 8.0)
	var bad := 0
	if float(fx.call(&"peak_of", shut)) >= float(fx.call(&"peak_of", open)) * 0.85:
		print("SOUND_FX wall peak")
		bad += 1
	if float(fx.call(&"peak_of", far)) >= float(fx.call(&"peak_of", open)):
		print("SOUND_FX distance")
		bad += 1
	return bad


## Один буфер: пик в пределах и не ноль.
func _peak(fx: RefCounted, kind: StringName, material: StringName, source: StringName) -> int:
	var buf: PackedFloat32Array = fx.call(&"render", kind, material, source)
	var peak := float(fx.call(&"peak_of", buf))
	if peak > Config.SOUND_PEAK + 0.0001:
		print("SOUND_FX clip %s %s %s peak=%.3f" % [String(kind), String(material), String(source), peak])
		return 1
	if peak < 0.04:
		print("SOUND_FX quiet %s %s %s peak=%.3f" % [String(kind), String(material), String(source), peak])
		return 1
	return 0


## Длина, пик или спектр разошлись.
func _same(fx: RefCounted, a: PackedFloat32Array, b: PackedFloat32Array) -> bool:
	if absf(float(fx.call(&"duration_of", a)) - float(fx.call(&"duration_of", b))) > 0.008:
		return false
	if absf(float(fx.call(&"peak_of", a)) - float(fx.call(&"peak_of", b))) > 0.012:
		return false
	var sa: Vector3 = fx.call(&"spectrum_of", a)
	var sb: Vector3 = fx.call(&"spectrum_of", b)
	return sa.distance_to(sb) <= 0.0008


## Враг против ствола игрока: разные синтезаторы, сравниваем длину и пик.
func _same_shot(
	fx: RefCounted,
	synth: RefCounted,
	foe: PackedFloat32Array,
	player: PackedFloat32Array,
) -> bool:
	if absf(float(fx.call(&"duration_of", foe)) - float(synth.call(&"duration_of", player))) > 0.02:
		return false
	if absf(float(fx.call(&"peak_of", foe)) - float(synth.call(&"peak_of", player))) > 0.04:
		return false
	return true
