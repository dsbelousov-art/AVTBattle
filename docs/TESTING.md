# Проверки и снимки интерфейса

[К проекту](../README.md) · [Состояние демо](STATUS.md) · [Файлы прогресса](DATA_AND_SAVES.md)

Выполняйте команды из корня проекта в отладочной сборке Godot 4.4.1. На macOS с локальной копией движка можно определить функцию для текущего терминала.

```sh
godot() { .tools/Godot.app/Contents/MacOS/Godot "$@"; }
```

**Автоматические проверки из Codex на macOS.** Godot 4.4.1 может падать до загрузки проекта при регистрации NSApplication в песочнице, даже с `--headless` (SIGABRT). Запрашивайте штатное разрешение для конкретной команды Godot вне песочницы сразу, вместо пробного запуска в ней. Не повторяйте аварийную команду и не скрывайте ошибки или системные отчёты. При отказе разрешения отметьте проверку как не выполненную; при обычном ручном запуске из Терминала используйте команды ниже.

Перед первой проверкой и после обновления атласов выполните импорт. Вторая команда загружает главную сцену и завершает процесс после нескольких кадров.

```sh
godot --headless --path . --import
godot --headless --path . --quit-after 5
```

## Выбор проверки

Каждая строка запускает отдельную проверку. При успехе процесс завершается с кодом 0. Для сценариев с `assert` проверьте также финальное сообщение и отсутствие `SCRIPT ERROR` в журнале.

```sh
godot --headless --path . --script tools/balance_sim.gd -- --self-check-only
godot --headless --path . --script tools/chaos_check.gd
godot --headless --path . --script tools/chaos_events_check.gd
godot --headless --path . --script tools/summon_cards_check.gd
godot --headless --path . --script tools/strongholds_check.gd
godot --headless --path . --fixed-fps 60 --script tools/attack_speed_check.gd
godot --headless --path . --fixed-fps 60 --script tools/dawn_check.gd
godot --headless --path . --script tools/strongholds/frontier/check.gd
godot --headless --path . --fixed-fps 20 --script tools/strongholds/horde/preview.gd
```

| Сценарий | Что проверяет | Признак успеха |
|---|---|---|
| [balance_sim](../tools/balance_sim.gd) | Игровые правила, экраны, предметы и метапрогрессия | Все проверки завершены |
| [chaos_check](../tools/chaos_check.gd) | Шкала ХАОСа, одна проверка за действие, расход и частота событий | `Chaos checks: 0 failures` |
| [chaos_events_check](../tools/chaos_events_check.gd) | Выбор, применимость, откат, повтор и расход на тестовых событиях | `Chaos events: 0 failures` |
| [summon_cards_check](../tools/summon_cards_check.gd) | Открытие карт, покупку, выбор точки, тела павших, состав сохранённой армии | `Summon cards OK` |
| [strongholds_check](../tools/strongholds_check.gd) | Атласы, карточки и границы элементов галереи | Ошибок 0 |
| [attack_speed_check](../tools/attack_speed_check.gd) | Длительность действия при изменении скорости | `Timed animation checks passed` |
| [dawn_check](../tools/dawn_check.gd) | Портрет Жреца, 15 волн, ходьбу, остановку и боевые анимации | `15 waves OK` и последующие сообщения `OK` |
| [frontier/check](../tools/strongholds/frontier/check.gd) | Кадры и поведение бойцов, лечение и временный призыв | `HD profiles` с числом кадров |
| [horde/preview](../tools/strongholds/horde/preview.gd) | Семь обликов орков, движение и остановки | `Seven orcs OK` |

## Симуляция и файлы результатов

```sh
godot --headless --path . --script tools/balance_sim.gd -- --runs=100 --strategies=front,archers --meta-campaigns=10
```

Симулятор записывает `tools/balance_report.json`. Допустимые стратегии — `front` и `archers`. В симуляции на обычной сложности после крутки без выигрышных линий `front` перекручивает столбец с наименьшим числом воинов, `archers` — лучников. При пустом списке распознанных стратегий запускаются обе. Для сравнения прогонов сохраняйте отчёт до следующего запуска.

## Проверка окна кампании

[Скрипт кампании](../tools/campaign_preview.gd) требует графического окна. В отдельный каталог он выводит по пять снимков для 1280×720, 1360×1080 и 1920×1080. Каталог должен существовать, путь должен заканчиваться косой чертой.

```sh
preview_dir=$(mktemp -d)
AVT_PREVIEW_DIR="$preview_dir/" godot --path . --fixed-fps 60 --script tools/campaign_preview.gd
```

Проверьте итоговое число ошибок и 15 изображений. На каждом размере сравните выбор сложности, подготовку до и после крутки, бой и итог. Убедитесь, что кнопки не перекрывают поле, а при перетаскивании карты бой замедляется и возвращается к обычной скорости после отпускания.

| Команда или скрипт | Что перезаписывает |
|---|---|
| `campaign_preview.gd` без переменной окружения | [Снимки этапа 4](forge/stage4/README.md) |
| `godot --path . --script tools/strongholds_check.gd -- --render` | [Снимки галереи этапа 3](forge/stage3/README.md) |
| [ui_run_preview.gd](../tools/ui_run_preview.gd) | Превью в `assets/ui_concepts/` |
| [battles.gd](../tools/strongholds/frontier/battles.gd) | Кадры и события в `docs/chaos/review/fights/` |

Для ручной проверки выберите сложность, выполните бесплатную крутку, перекрутите столбец и начните бой. Убедитесь, что перекрутка списалась один раз, игра не взяла за неё золото и не начислила награду за сохранившиеся линии второй раз. После победы пройдите через добычу и магазин до выбора сложности следующей волны.

## Редактор волн на macOS

В отладочной сборке откройте «Состав волны» мышью на выборе сложности и закройте окно без правок. Выберите сложность. В окне игры нажмите ⌘E и убедитесь, что редактор открывает ту же волну. После первой крутки повторное нажатие должно оставить игру на экране призыва. [Работа с составом](DATA_AND_SAVES.md#как-изменить-волну-на-macos)

## Просмотр анимаций на macOS

Откройте Терминал в корне проекта. Выполните нужную строку. Команда `open` откроет страницу в браузере по умолчанию. Встроенный просмотрщик Markdown может показывать HTML как текст или блокировать скрипты.

```sh
open docs/chaos/review/index.html
open docs/chaos/review/battles.html
open docs/chaos/review/poses/index.html
```

| Страница | Что должно появиться | Быстрый просмотр без скриптов |
|---|---|---|
| [Бойцы](chaos/review/index.html) | 19 карточек. Щёлкните бойца и переключите кадр стрелкой | [Анимации](chaos/review/army.gif) |
| [Бои](chaos/review/battles.html) | 15 сцен. В открытом бою выберите событие для перехода к кадру | [Подборка боёв](chaos/review/fights/preview.gif) |
| [Раскадровка](chaos/review/poses/index.html) | Выберите бойца и движение, откройте кадр и переключите «До» и «После» | [Три движения](chaos/review/poses/sample.png) |

В Finder можно открыть те же файлы через «Открыть в программе» → Safari. Держите HTML рядом с папками изображений и скриптами из `review/`. Замечания сохраняются в открытой вкладке, скопируйте их перед закрытием.
