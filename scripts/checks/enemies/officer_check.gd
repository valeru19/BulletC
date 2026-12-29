## Офицер: угроза, потолок вида, роль support, аура хода и паузы, телеграф не сжимается.
## Проверка, в игру не входит. Зовётся без окна. Читает config.gd, catalog.gd, steer.gd, player.gd.
## Док: docs/ENEMIES.md.
extends SceneTree

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")
## Подключает catalog.gd (карточки противника и укрытий).
const Catalog := preload("res://scripts/data/catalog.gd")
## Подключает steer.gd (ход и взгляд противника).
const Steer := preload("res://scripts/actors/enemies/core/steer.gd")
## Подключает player.gd.
const PlayerScript := preload("res://scripts/actors/player.gd")


## Сверяет таблицы офицера, ауру на боевике и снятие ауры после смерти.
func _process(_delta: float) -> bool:
	var bad := 0
	if int(Config.ENEMY_THREAT.get(&"officer", 0)) != 4:
		push_error("ENEMY_THREAT офицера не 4")
		bad += 1
	if int(Config.ENEMY_CAP.get(&"officer", 0)) != 1:
		push_error("ENEMY_CAP офицера не 1")
		bad += 1
	if Config.TACTIC_ROLES.get(&"officer", &"") != &"support":
		push_error("TACTIC_ROLES офицера не support")
		bad += 1
	var player := _player(Vector3(0.0, 0.9, 20.0))
	var off := _kind(&"officer", Vector3.ZERO)
	var run := _kind(&"runner", Vector3(0.0, 0.7, 2.0))
	var base := Steer.pace(run.get_tree(), 3.5, run)
	if absf(base - 3.5 * 1.2) > 0.05:
		push_error("аура не ускорила бег")
		bad += 1
	var raw := 1.0
	var cool := Steer.cool_delta(run, raw)
	if absf(cool - raw / 0.85) > 0.02:
		push_error("аура не режет паузу атак")
		bad += 1
	var warn := Config.attack_warn(&"runner_dash")
	var table := float(Config.TELEGRAPHS[&"runner_dash"]["warn"])
	if not is_equal_approx(warn, table) or not is_equal_approx(warn, 0.45):
		push_error("телеграф сжался: warn=%.3f table=%.3f" % [warn, table])
		bad += 1
	if absf(cool - raw) < 0.01:
		push_error("пауза не сжата, а телеграф проверять не на чем")
		bad += 1
	off.set(&"hp", 0)
	off.call(&"_die")
	if absf(Steer.pace(run.get_tree(), 3.5, run) - 3.5) > 0.05:
		push_error("аура жива после смерти офицера")
		bad += 1
	if Catalog.enemies()[&"officer"]["behavior"] != &"officer":
		push_error("офицер всё ещё behavior elite")
		bad += 1
	print("OFFICER pace=%.2f cool=%.2f bad=%d" % [base, cool, bad])
	player.free()
	if bad > 0:
		quit(1)
		return true
	print("OFFICER_EXIT 0")
	quit(0)
	return true


## Создаёт тело kind из каталога в at.
func _kind(kind: StringName, at: Vector3) -> CharacterBody3D:
	var row: Dictionary = Catalog.enemies()[kind]
	var body := CharacterBody3D.new()
	body.set_script(row["script"])
	body.set(&"kind", kind)
	if row.has("behavior"):
		body.set(&"behavior", row["behavior"])
	body.set(&"hp", int(row["hp"]))
	body.set(&"speed", float(row["speed"]))
	body.set(&"color", row["color"])
	root.add_child(body)
	body.global_position = at
	body.set_physics_process(false)
	return body


## Создаёт игрока в at в группе player.
func _player(at: Vector3) -> CharacterBody3D:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.add_to_group(&"player")
	root.add_child(player)
	player.global_position = at
	player.set_physics_process(false)
	return player
