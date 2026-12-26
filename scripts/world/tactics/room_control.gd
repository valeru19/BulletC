## Состояния комнат HOSTILE / CONTESTED / PLAYER / CONSOLIDATE.
## Не считает урон, не спавнит, не строит путь. tactics тикает каждый step.
## Открытая комната (G9) — другой признак: открытая может быть HOSTILE.
## Док: docs/ENEMIES.md
extends RefCounted

const Config := preload("res://scripts/data/config.gd")

var _st: Dictionary = {}
var _look: Dictionary = {}
var _consol_s: Dictionary = {}
var _player_room := -1


func reset() -> void:
	_st.clear()
	_look.clear()
	_consol_s.clear()
	_player_room = -1


func bind_zones(zone_of: Dictionary) -> void:
	reset()
	for cell: Variant in zone_of.keys():
		var z := int(zone_of[cell])
		if z < 0 or _st.has(z):
			continue
		_st[z] = Config.ROOM_ST_HOSTILE


func state_of(zone: int) -> StringName:
	return _st.get(zone, Config.ROOM_ST_HOSTILE) as StringName


func look_of(zone: int) -> int:
	return int(_look.get(zone, -1))


func player_room() -> int:
	return _player_room


func ready_to_advance(zone: int) -> bool:
	if state_of(zone) != Config.ROOM_ST_CONSOLIDATE:
		return false
	return float(_consol_s.get(zone, 0.0)) + 0.0001 >= Config.ROOM_ADVANCE_DELAY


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
