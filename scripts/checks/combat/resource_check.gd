## После зачистки патронов не всегда хватает до следующей комнаты склада.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd.
## Док: docs/BALANCE.md › Деньги и модель склада.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")


## Сверяет вилки каталога и долю нехватки патронов на 40 комнатах склада.
func _process(_delta: float) -> bool:
	var bad := 0
	bad += _catalog_spans()
	bad += _shortfall_share()
	print("RESOURCE bad=%d" % bad)
	if bad != 0:
		push_error("ресурсный цикл разошёлся")
		print("RESOURCE_EXIT 1")
		quit(1)
		return true
	print("RESOURCE_EXIT 0")
	quit(0)
	return true


## Каталог держит новые вилки, множитель дропа равен 1.
func _catalog_spans() -> int:
	if Config.ammo_span(&"runner") != Vector2i(9, 14):
		return _bad("вилка налётчика сменилась")
	if Config.ammo_span(&"shooter") != Vector2i(16, 25):
		return _bad("вилка стрелка сменилась")
	if Config.ammo_span(&"swarm") != Vector2i(5, 8):
		return _bad("вилка роя сменилась")
	if absf(Config.RESOURCE_DROP_MULT - 1.0) > 0.0001:
		return _bad("множитель дропа не 1,0")
	if Config.RESOURCE_SHOTS_PER_BODY < 4.0:
		return _bad("бумажный расход слишком мал")
	if Config.RESOURCE_SPEND_MIN < 1 or Config.RESOURCE_SPEND_MAX < Config.RESOURCE_SPEND_MIN:
		return _bad("вилка бумажного расхода пустая")
	return 0


## 40 комнат склада: примерно в 30% случаев запаса мало на следующую.
func _shortfall_share() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var short := 0
	var rooms := 40
	var bodies := int(Config.ROOM_BODIES[0])
	var need := int(round(float(bodies) * Config.RESOURCE_SHOTS_PER_BODY))
	var span := Config.ammo_span(&"runner")
	for _i: int in rooms:
		var stock := Config.MAG_SIZE + Config.START_RESERVE
		var spend := 0
		var drops := 0
		for _b: int in bodies:
			spend += rng.randi_range(Config.RESOURCE_SPEND_MIN, Config.RESOURCE_SPEND_MAX)
			var raw := rng.randi_range(span.x, span.y)
			drops += maxi(1, int(round(float(raw) * Config.RESOURCE_DROP_MULT)))
		stock = stock - spend + drops
		if stock < 0:
			stock = 0
		if stock < need:
			short += 1
	var share := float(short) / float(rooms)
	print("RESOURCE short=%d rooms=%d share=%.2f need=%d" % [short, rooms, share, need])
	if share < 0.18 or share > 0.48:
		return _bad("доля нехватки %.2f, ждали около 0,30" % share)
	if short <= 0:
		return _bad("патронов всегда хватает")
	if short >= rooms:
		return _bad("патронов не хватает всегда")
	return 0


## Печатает ошибку и возвращает 1.
func _bad(text: String) -> int:
	push_error(text)
	return 1
