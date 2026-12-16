# Обход каталога, этап 25

Роль: проверки. Раунд 1. Игровой код не менялся. Сверены `scripts/runtime/telegraph_check.gd`, таблицы `TELEGRAPHS` и `ATTACKS_FOR` в `scripts/data/config.gd` и ключи `Catalog.ENEMIES`.

## Дыры нет

`_walk_catalog` берёт каждый ключ `Catalog.ENEMIES`. Обычный вид ищет свой список в `ATTACKS_FOR` по id. `boss_0`, `boss_1`, `boss_2`, `mini_0`, `mini_1`, `mini_2` подменяют ключ на `behavior`: `stock`, `weld`, `watch`. У всех шести списки по три атаки, пустых нет. Ключа нет в `ATTACKS_FOR` — `bad` растёт. У `mini_*` пустой список сам растит `bad`.

Связка типа и ударов:

- `runner` — `runner_dash`
- `shooter` — `shooter_burst`
- `heavy` — `heavy_stomp`
- `shield` — `shield_bash`
- `elite` — `elite_bash`
- `grenadier` — `grenade_lob`
- `sapper` — `sapper_blast`
- `swarm` — `swarm_bite`
- `charger` — `charger_dash`
- `sniper` — `sniper_laser`
- `summoner` — `summon_portal`
- `saboteur` — `saboteur_fuse`
- `medic` — пустой список, удара в каталоге нет
- `stock` (`boss_0`, `mini_0`) — `boss_melee`, `boss_charge`, `boss_slam`
- `weld` (`boss_1`, `mini_1`) — `boss_shot`, `boss_lob`, `boss_portal`
- `watch` (`boss_2`, `mini_2`) — `boss_laser`, `boss_blink`, `boss_break`

`_walk_table` вызывает `_expect` на каждый ключ `TELEGRAPHS`. Эти 21 ключ — то же множество, что объединение `ATTACKS_FOR`. Девять вызовов `attack_warn` в `boss.gd` — те же девять id, что у `stock`, `weld` и `watch`.

`_expect` читает `attack_warn`. Порог — `TELEGRAPH_MIN` = 0.4, сравнение строгое: `warn < 0.4` растит `bad`. При `_bad > 0` скрипт делает `quit(1)`. Строка `TELEGRAPH_EXIT 0` печатается только на нуле.

Исключение одно. Ранний выход есть только у id `swarm_bite`, и только когда `exempt` истинно и `warn` короче 0.4. Сейчас это `0.0` и `exempt: true`. Любой другой id с `warn < 0.4` растит `bad`. Чужой `exempt: true` растит `bad`. `swarm_bite` без `exempt` или с `warn >= 0.4` тоже растит `bad`.

Среди опасных строк короче 0.4 сейчас нет. Нижняя граница — 0.45 (`runner_dash`, `shooter_burst`, `heavy_stomp`, `shield_bash`, `elite_bash`, `grenade_lob`, `sapper_blast`, `boss_melee`, `boss_lob`). `boss_shot` равен 0.50.

Оставить как есть.
