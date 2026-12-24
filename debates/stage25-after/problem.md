# Ревью этапа 25

Код уже написан. Один раунд. Ищи только расхождения с ТЗ и с уточнениями ниже. Не предлагай новый объём.

Уточнения, которые обязательны:
- Острый приём тратит жетон этапа 24, а не обходит его. Названы рывок бегуна, удар щита, топот тяжёлого, очередь стрелка.
- Таблица телеграфов в данных подключена к уже существующим часам. Второй системы нет.
- Стрелки за экраном и лимит вражеских пуль не зовут `get_nodes_in_group` в кадре. Реестр — `tactics.gd`. Босс в реестр тел не входит.
- `telegraph_check.gd` обходит все атаки всех типов, включая боссов, и падает, если опасное предупреждение короче 0.4 с. Рой — исключение.

Смотри: `scripts/data/config.gd` (`TELEGRAPHS`, `ATTACKS_FOR`), `scripts/actors/enemy_runner.gd`, `enemy_shooter.gd`, `enemy_profile.gd`, `enemy_special.gd`, `boss.gd`, `scripts/world/tactics.gd` (`marked`, `bind_boss`), `scripts/combat/pool.gd` (`enemy_live`), `scripts/ui/hud/hud.gd` (`_edge_arrows`), `scripts/runtime/telegraph_check.gd`, `scripts/fx/sound.gd`.

Напиши, что сломано относительно ТЗ, и что можно оставить. Если поломок нет, так и скажи.
