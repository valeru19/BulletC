## Комната третьего этажа — 90 тел пачками, не одной толпой. Жетоны этажа — 8 и 7.
## Док: docs/DESIGN_BIBLE.md › 7. Масштаб. Проверка, в игру не входит
## Путеводитель: docs/CODE_GUIDE.md.
extends SceneTree

const Config := preload("res://scripts/data/config.gd")
const Director := preload("res://scripts/world/director.gd")
const Layout := preload("res://scripts/world/layout.gd")


func _process(_delta: float) -> bool:
	var bad := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 35
	var plan: Array = Director.plan(Layout.ROOM_COMBAT, 2, rng)
	var bodies := 0
	var thick := 0
	for wave: Variant in plan:
		var pack := wave as Array
		bodies += pack.size()
		thick = maxi(thick, pack.size())
	if bodies < int(Config.ROOM_BODIES[2]):
		push_error("этаж 3 собрал %d тел, нужно %d" % [bodies, int(Config.ROOM_BODIES[2])])
		bad += 1
	if thick > Config.THREAT_BASE + 4:
		push_error("пачка толще бюджета: %d" % thick)
		bad += 1
	if not is_equal_approx(Config.WAVE_PERIOD, 8.0):
		push_error("пачка не каждые 8 с")
		bad += 1
	if int(Config.MELEE_TOKENS[2]) != 8 or int(Config.SHOT_TOKENS[2]) != 7:
		push_error("жетоны этажа 3 не 8 и 7")
		bad += 1
	print("HORDE bodies=%d thick=%d bad=%d" % [bodies, thick, bad])
	if bad > 0:
		push_error("масштаб комнаты разошёлся")
		quit(1)
		return true
	print("HORDE_EXIT 0")
	quit(0)
	return true
