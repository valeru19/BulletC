## Обмен last_known: сосед в 8 м через задержку, дальше 8 м тишина, один хоп.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, catalog.gd, tactics.gd, player.gd.
## Док: docs/ENEMIES.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает tactics.gd.
const TacticsScript := preload("res://scripts/world/tactics/tactics.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")

## Число ошибок.
var _bad := 0
## Шаг прогона.
var _phase := 0
## Тактика стенда.
var _tactics: Node
## Герой стенда.
var _player: CharacterBody3D
## Служебное поле стенда проверки.
var _a: CharacterBody3D
## Служебное поле стенда проверки.
var _b: CharacterBody3D
## Служебное поле стенда проверки.
var _c: CharacterBody3D
## Служебное поле стенда проверки.
var _wall: StaticBody3D
## Прошедшее время стенда.
var _elapsed := 0.0
## Служебное поле стенда проверки.
var _early_b := false


## Ускоряет время стенда.
func _init() -> void:
	Engine.time_scale = 4.0


## Собирает сцену один раз и переходит к физическому прогону.
func _process(_delta: float) -> bool:
	if _phase != 0:
		return false
	_boot()
	_phase = 1
	return false


## Тикает слух и тактику; после 0,85 с сверяет seen у A, shared у B и тишину у C.
func _physics_process(delta: float) -> bool:
	if _phase != 1:
		return false
	_elapsed += delta
	_tactics.call(&"_tick_sense", delta)
	if Engine.get_physics_frames() % 4 == 0:
		_tactics.call(&"step")
	if _elapsed < 0.35 and bool(_tactics.call(&"heard_known", _b)):
		var mem: Dictionary = _tactics.call(&"memory_of", _b)
		if String(mem.get("source", "")) == "shared":
			_early_b = true
	if _elapsed < 0.85:
		return false
	if _early_b:
		push_error("обмен раньше 0,6 с")
		_bad += 1
	if not bool(_tactics.call(&"heard_known", _a)):
		push_error("видящий не получил seen")
		_bad += 1
	if not bool(_tactics.call(&"heard_known", _b)):
		push_error("сосед в 8 м не получил shared")
		_bad += 1
	else:
		var mem_b: Dictionary = _tactics.call(&"memory_of", _b)
		if String(mem_b.get("source", "")) != "shared":
			push_error("сосед не source=shared")
			_bad += 1
		if float(mem_b.get("spread", 0.0)) + 0.01 < Config.MEM_SHARE_SPREAD:
			push_error("spread соседа не вырос")
			_bad += 1
	if bool(_tactics.call(&"heard_known", _c)):
		push_error("дальше 8 м получили информацию")
		_bad += 1
	print("SHARING a=%s b=%s c=%s" % [
		str(_tactics.call(&"heard_known", _a)),
		str(_tactics.call(&"heard_known", _b)),
		str(_tactics.call(&"heard_known", _c)),
	])
	print("SHARING bad=%d" % _bad)
	print("SHARING_EXIT %d" % (1 if _bad > 0 else 0))
	quit(1 if _bad > 0 else 0)
	_phase = 2
	return true


## Ставит игрока, стену, тактику и трёх боевиков: видящий, сосед, дальний.
func _boot() -> void:
	_player = CharacterBody3D.new()
	_player.set_script(PlayerScript)
	_player.add_to_group(&"player")
	root.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	_player.hp = 900
	_player.global_position = Vector3(0, 0.9, 0)
	_tactics = Node.new()
	_tactics.set_script(TacticsScript)
	root.add_child(_tactics)
	_tactics.set_process(false)
	_tactics.call(&"bind", { "radius": 16, "span": 16 })
	_tactics.call(&"set_player", _player)
	_wall = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, 3, 0.4)
	shape.shape = box
	_wall.add_child(shape)
	_wall.collision_layer = Config.LAYER_WORLD
	_wall.global_position = Vector3(0, 1.5, 4)
	root.add_child(_wall)
	_a = _make(Vector3(0, 0.9, 2))
	_b = _make(Vector3(0, 0.9, 6.5))
	_c = _make(Vector3(12, 0.9, 6.5))
	_tactics.call(&"step")


## Создаёт боевика в at и регистрирует его в тактике.
func _make(at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[&"runner"]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", &"runner")
	body.set(&"hp", 30)
	body.set(&"speed", float(row["speed"]))
	body.position = at
	root.add_child(body)
	body.set_physics_process(false)
	_tactics.call(&"register_body", body)
	return body
