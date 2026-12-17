# BulletCurrency

Вид сверху, рогалик-шутер на три этажа. Смерть постоянная, комнаты собираются заново каждый забег. Игрок начинает с револьвера, подбирает стволы с пола и тратит скрап в лавке. Враги выходят пачками и не ждут, пока предыдущая пачка умрёт.

Одна сцена `scenes/main.tscn`. Мир строится кодом. Числа забега лежат в `scripts/data/config.gd`. Скрипты подключаются через `preload`, автозагрузок нет.

## Технологии

- Godot 4.8, рендер Forward Plus
- GDScript
- 3D, окно 1280×720
- Одна сцена, без автозагрузок
- Проверки боя запускаются отдельными скриптами в headless

## Запуск

Нужен Godot 4.8. В редакторе: Import, указать папку проекта, затем Play.

Из консоли, если `godot` есть в PATH:

```
godot --path .
```

Проверка, что проект вообще собирается:

```
godot --headless --path . --quit
```

На Windows бинарник часто лежит в установке Godot 4.8 console, например `Godot_v4.8-stable_win64_console.exe`. Его и подставляют вместо `godot`.

## Управление

| Клавиша | Действие |
|---|---|
| WASD | ход |
| мышь | прицел и выстрел |
| Пробел | кувырок |
| R | перезарядка: короткое нажатие берёт обычные патроны, удержание — выбранный спецзапас |
| колесо | бронебойные или зажигательные |
| 1 / 2 / 3 | лёгкий, основной и тяжёлый слот |
| F | сменить ствол |
| B | одиночный огонь и очередь у штурмовой |
| V | рукопашный удар впереди |
| G | граната |
| E | взаимодействие |
| Q | магнит, когда он открыт |
| M | карта |
| Esc | пауза |

## Проверка

Каждый файл `scripts/runtime/*_check.gd` — отдельный прогон. Он печатает `ИМЯ bad=N` и `ИМЯ_EXIT 0`, затем сам завершается. Флаг `--quit-after` таким скриптам не передают: он обрывает многокадровые проверки раньше времени.

```
godot --headless --path . --script res://scripts/runtime/ammo_check.gd
```

Так же запускаются `armor_check`, `balance_check`, `boss_check`, `brute_check`, `caps_check`, `director_check`, `drop_check`, `enemy_check`, `feel_check`, `fight_check`, `gore_check`, `hazard_check`, `horde_check`, `kit_check`, `mode_check`, `pressure_check`, `relic_check`, `reload_check`, `room_check`, `sim_check`, `streams_check`, `tactics_check`, `telegraph_check`, `weapon_check`, `arena_check`.

`peak_check` гоняют отдельно, не вместе с остальными: он мерит кадр и рядом с другими процессами Godot врёт.

```
godot --headless --path . --script res://scripts/runtime/peak_check.gd
```

`calc_sheet.gd` печатает бумажное время убийства. Расхождение с полосами баланса ожидаемо, пока здоровье врагов не сведено.

У `feel_check` и `reload_check` на выходе остаются старые предупреждения ObjectDB. На код выхода это не влияет.

## Документы

- `docs/DESIGN_BIBLE.md` — карточки оружия, врагов и боссов
- `docs/IMPLEMENTED.md` — что уже есть в скриптах
- `docs/BALANCE.md` — текущие числа
- `docs/AUDIT_COMBAT.md` — замер боя до этой шкалы
