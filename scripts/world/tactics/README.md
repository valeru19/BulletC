# world/tactics — пачка думает

`director.gd` — состав группы (кого выпустить). `tactics.gd` — жетоны «кому бить», наследует `tactics_grid.gd` (клетки твёрдости). Тела не создают.

`nav_field.gd` — помощник карты пути (поле расстояний от игрока). Своего `_process` нет, зовёт `tactics`.

```
tactics.gd (жетоны и слоты) → tactics_grid.gd (сетка 2 м)
                         └─ nav_field.gd (поле хода)
```
