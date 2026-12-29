## Спуск не стреляет, пока открыт ящик, тумба, снабженец или вопрос замены ствола.
## Проверка, в игру не входит. Читает weapon.gd, weapon_shot.gd, side_panel.gd.
## Док: docs/WEAPONS.md; docs/CODE_GUIDE.md
extends SceneTree

## Подключает weapon.gd (ствол в руках).
const WeaponScript := preload("res://scripts/combat/weapons/weapon.gd")
## Подключает weapon_shot.gd.
const ShotScript := preload("res://scripts/combat/weapons/weapon_shot.gd")
## Подключает side_panel.gd.
const OffersScript := preload("res://scripts/ui/side_panel.gd")

## Прогон закончен.
var _done := false


## Один раз сверяет спуск при открытом предложении и без него.
func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	var bad := 0
	var weapon := Node.new()
	weapon.set_script(WeaponScript)
	root.add_child(weapon)
	weapon.set_physics_process(false)
	weapon.call(&"reset_slots")
	var shot: RefCounted = ShotScript.new()
	var offers := CanvasLayer.new()
	offers.set_script(OffersScript)
	root.add_child(offers)
	offers.visible = false
	_ensure_fire()
	Input.action_release(&"fire")
	weapon.set("_fire_was", false)
	weapon.set("_offer_open", true)
	if not bool(shot.call(&"pointer_on_hud", weapon)):
		bad += _fail("offer_waiting не закрыл спуск")
	Input.action_press(&"fire")
	if bool(shot.call(&"trigger_down", weapon)):
		bad += _fail("спуск при offer_waiting")
	Input.action_release(&"fire")
	weapon.set("_fire_was", false)
	weapon.set("_offer_open", false)
	offers.visible = true
	if not bool(shot.call(&"pointer_on_hud", weapon)):
		bad += _fail("видимые offers не закрыли спуск")
	Input.action_press(&"fire")
	if bool(shot.call(&"trigger_down", weapon)):
		bad += _fail("спуск при видимых offers")
	Input.action_release(&"fire")
	weapon.set("_fire_was", false)
	offers.visible = false
	if bool(shot.call(&"pointer_on_hud", weapon)):
		bad += _fail("без оффера спуск всё ещё закрыт")
	Input.action_press(&"fire")
	if not bool(shot.call(&"trigger_down", weapon)):
		bad += _fail("спуск вне оффера не сработал")
	Input.action_release(&"fire")
	print("OFFER_FIRE bad=%d" % bad)
	weapon.free()
	offers.free()
	if bad > 0:
		push_error("спуск через оффер не сошёлся")
		quit(1)
		return true
	print("OFFER_FIRE_EXIT 0")
	quit(0)
	return true


## Добавляет действие fire (огонь), если его ещё нет.
func _ensure_fire() -> void:
	if not InputMap.has_action(&"fire"):
		InputMap.add_action(&"fire")


## Пишет ошибку проверки и увеличивает счётчик сбоев.
func _fail(text: String) -> int:
	push_error(text)
	return 1
