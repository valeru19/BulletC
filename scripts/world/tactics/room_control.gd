## Состояния комнат HOSTILE, CONTESTED, PLAYER, CONSOLIDATE. Урон не считает и путь не строит.
## Не узел. tactics.gd (жетоны пачки) тикает каждый step. Открытая комната — другой признак.
## Док: docs/ENEMIES.md
extends RefCounted

## Подключает config.gd (числа игры).
const Config := preload("res://scripts/data/config.gd")

## Состояние каждой зоны комнаты.
var _st: Dictionary = {}
## Куда смотрит комната в CONSOLIDATE: зона игрока.
var _look: Dictionary = {}
## Секунды в CONSOLIDATE до готовности натиска.
var _consol_s: Dictionary = {}
## Зона, где сейчас стоит игрок. Минус один, если зоны нет.
var _player_room := -1


## Сбрасывает состояния, взгляды и таймеры закрепления.
func reset() -> void:
	_st.clear()
	_look.clear()
	_consol_s.clear()
	_player_room = -1


## Заводит все зоны комнат в HOSTILE. Коридор (отрицательная зона) пропускает.
func bind_zones(zone_of: Dictionary) -> void:
	reset()
	for cell: Variant in zone_of.keys():
		var z := int(zone_of[cell])
		if z < 0 or _st.has(z):
			continue
		_st[z] = Config.ROOM_ST_HOSTILE


## Состояние зоны. Неизвестная зона считается HOSTILE.
func state_of(zone: int) -> StringName:
	return _st.get(zone, Config.ROOM_ST_HOSTILE) as StringName


## Зона, куда комната смотрит в CONSOLIDATE. Минус один, если взгляда нет.
func look_of(zone: int) -> int:
	return int(_look.get(zone, -1))


## Зона, где сейчас игрок.
func player_room() -> int:
	return _player_room


## Комната в CONSOLIDATE уже выдержала ROOM_ADVANCE_DELAY и может слать натиск.
func ready_to_advance(zone: int) -> bool:
	if state_of(zone) != Config.ROOM_ST_CONSOLIDATE:
		return false
	return float(_consol_s.get(zone, 0.0)) + 0.0001 >= Config.ROOM_ADVANCE_DELAY


## Копия словаря состояний всех зон.
func states() -> Dictionary:
	return _st.duplicate()


## Считает живых по зонам и двигает HOSTILE→CONTESTED→PLAYER/CONSOLIDATE.
func tick(player_zone: int, alive_by_zone: Dictionary, dt: float) -> void:
	if player_zone >= 0:
		_player_room = player_zone
	for z: Variant in _st.keys():
		var zone := int(z)
		var n := int(alive_by_zone.get(zone, 0))
		var st: StringName = _st[zone]
		if st == Config.ROOM_ST_HOSTILE:
			if player_zone == zone:
				_st[zone] = Config.ROOM_ST_CONTESTED
		elif st == Config.ROOM_ST_CONTESTED:
			if n <= 0:
				_st[zone] = Config.ROOM_ST_PLAYER
			elif player_zone >= 0 and player_zone != zone:
				_st[zone] = Config.ROOM_ST_CONSOLIDATE
				_look[zone] = player_zone
				_consol_s[zone] = 0.0
		elif st == Config.ROOM_ST_PLAYER:
			if player_zone == zone and n > 0:
				_st[zone] = Config.ROOM_ST_CONTESTED
		elif st == Config.ROOM_ST_CONSOLIDATE:
			_consol_s[zone] = float(_consol_s.get(zone, 0.0)) + dt
			if player_zone == zone:
				_st[zone] = Config.ROOM_ST_CONTESTED
				_consol_s.erase(zone)
