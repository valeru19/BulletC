## После зачистки патронов не всегда хватает до следующей комнаты.
## Вилки H на месте, живой дроп множит RESOURCE_DROP_MULT. Ящик зачистки не зарплата FMJ.
## Проверка, в игру не входит. Док: docs/BALANCE.md › Деньги и модель склада
extends SceneTree

const Config := preload("res://scripts/data/config.gd")


func _process(_delta: float) -> bool:
	var bad := 0
	bad += _h_spans_stay()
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


## Каталог по-прежнему держит вилки H.
func _h_spans_stay() -> int:
	if Config.ammo_span(&"runner") != Vector2i(8, 12):
		return _bad("вилка налётчика сменилась")
	if Config.ammo_span(&"shooter") != Vector2i(14, 22):
		return _bad("вилка стрелка сменилась")
	if Config.RESOURCE_DROP_MULT <= 0.0 or Config.RESOURCE_DROP_MULT > 1.0:
		return _bad("множитель дропа вне (0, 1]")
	if Config.RESOURCE_SHOTS_PER_BODY < 4.0:
		return _bad("бумажный расход слишком мал")
	return 0


## 40 комнат склада: примерно в 30% случаев запаса мало на следующую.
func _shortfall_share() -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var short := 0
	var rooms := 40
	var bodies := int(Config.ROOM_BODIES[0])
	var need := int(round(float(bodies) * Config.RESOURCE_SHOTS_PER_BODY))
	for _i: int in rooms:
		var stock := Config.MAG_SIZE + Config.START_RESERVE
		var spend := 0
		var drops := 0
		for _b: int in bodies:
			spend += rng.randi_range(
				maxi(1, int(round(Config.RESOURCE_SHOTS_PER_BODY)) - 2),
				int(round(Config.RESOURCE_SHOTS_PER_BODY)) + 3,
			)
			var raw := rng.randi_range(8, 12)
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


func _bad(text: String) -> int:
	push_error(text)
	return 1
