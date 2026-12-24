# world/room — одна комната

Крупная сущность: **текущее помещение**. Модули ниже — атрибуты главной сцены или штампа, не отдельные игры.

| Файл | Чей кусок | Смысл |
|---|---|---|
| `layout.gd` | вход для кода | карта объекта / сетка комнаты |
| `floor_map.gd` | layout | слои помещений до командира |
| `arena_stamp.gd` | layout | оркестр штампа одной комнаты |
| `stamp_cover.gd` / `stamp_doors.gd` / `stamp_hazards.gd` / `stamp_validate.gd` | штамп | куда ящики, двери, ловушки; проверка прохода |
| `room_shape.gd` / `room_zones.gd` / `room_floor.gd` | форма | маска пола, зоны, меш пола |
| `room_shell.gd` | сцена `walls` | стены |
| `room_portals.gd` + `door.gd` | сцена / узел двери | проёмы |
| `room_run.gd` | сцена | войти, расставить, зачистить |
| `room_fill.gd` + `pedestal.gd` + `merchant.gd` | сцена / тумба / снабженец | награды и покупки |
| `room_loot.gd` + `pickup.gd` | сцена / коробка | дроп на полу |
| `room_bench.gd` | только проверки | стенд для peak |

Подробнее — `scripts/world/README.md`.
