# AVT-38 и AVT-39 · Совместная проверка экипировки и рюкзака

База `93580fb3caa9bed36220fc94212b3f4bcddd74eb`. Ветка `codex/avt-38-39-integration` приняла [два слота](AVT-38_RESULT.md) через fast-forward до `a5a68ffbb5b10add35cce42fa9ad2a581c08a911`. Затем merge `ce886a5f7f0e268d5036c39e02b3f78785e41bbe` включил [рюкзак](AVT-39_RESULT.md) из `521920fc5c515815be10b22816d8ebd668c95715`. Оба исходных коммита — прямые родители слияния.

## Сценарий

[Интеграционный тест](../tools/demo_loot_integration_check.gd) использует два экземпляра одного меча, меч с другим суффиксом и два амулета. Все пять вещей принадлежат тестовому походу. Тест передаёт в `RunBackpack.stacks` ключ из типа, редкости, суффикса и признака реликвии. Для выбора копии он вызывает `take` по UID, для заполнения слота — `DemoEquipment.equip`. Снятие и зачисление выручки через `RunState.add_gold` выполняет сам тест.

1. Два воина получают по два предмета. В рюкзаке остаётся первый меч. Через `GameState.save_progress()` с подменой хранилища на `DemoArmySave` тест записывает JSON. Новый экземпляр читает владельцев, слоты, рюкзак и следующий UID. Тест удаляет временный файл.
2. Продажа надетого меча с UID 2 отклоняется. После снятия баланс меняется с 10 до 17 за одну копию. Повторная продажа даёт 0. Повтор волны возвращает исходное золото, счётчик UID, предметы и владельцев.
3. В тестовом бою карта «Оживление I» возвращает второго воина. Тест задаёт гибель первого и последнего врага. После победы в рюкзак переходят только UID 2 и 3. Повторная обработка даёт пустой список, воскресший сохраняет UID 4 и 5. Повтор волны восстанавливает состав до боя.
4. При окончательном поражении очищаются рюкзак, оба слота в основном и итоговом составах, очередь добычи, отчёт и снимок повтора.

## Результаты

Godot 4.4.1 stable (49a5bc7b6), GL Compatibility, macOS, headless. Для базы и слияния использованы временные копии проекта с кэшем импортированных ресурсов. Для каждого процесса создан отдельный профиль. Путь Godot проверен через `OS.get_user_data_dir()`. Первый холодный импорт прерван по таймауту. В таблице приведены полные прогоны после успешного импорта.

| Проверка | Код | Результат |
|---|---:|---|
| Импорт базы и слияния, запуск главной сцены слияния | 0 | Нет ошибок, сцена работала 5 кадров |
| AVT-38 | 0 | 1000 проверок, 0 ошибок. Ожидаемое предупреждение об отказе записи с третьим слотом |
| AVT-39 | 0 | `AVT-39 backpack OK` |
| Совместный тест | 0 | `AVT-38/39 integration OK` |
| Карты, крепости, скорость атаки | 0 | `Summon cards OK`, 0 ошибок комплекта, 38 проверок анимации |
| Рассвет, Пограничье, Орда | 0 | 15 волн и анимации, 19 профилей и 1226 кадров, семь орков |
| Самопроверка баланса | 1 на обеих версиях | Три сообщения «editor: нарушен контракт». `cmp` вернул 0, SHA-1 обоих журналов `e06802eacc7b0c2f7f242038a87bd5c8a99d67d3` |

## Воспроизведение на macOS

Из корня репозитория в zsh с Godot 4.4.1 в PATH. Команда `git archive` берёт зафиксированные файлы. Для запуска с чистым кэшем выделите время на импорт графики. Для сравнения журналов выполните весь блок с учётом ожидаемого кода 1 у обеих самопроверок.

```sh
tmp=$(mktemp -d)
git archive 93580fb3caa9bed36220fc94212b3f4bcddd74eb | tar -xf - -C "$tmp"
project=$(mktemp -d)
git archive HEAD | tar -xf - -C "$project"
check() {
  local profile
  profile=$(mktemp -d)
  env HOME="$profile" CFFIXED_USER_HOME="$profile" XDG_DATA_HOME="$profile" XDG_CONFIG_HOME="$profile" XDG_CACHE_HOME="$profile" AVT_PREVIEW_DIR="" godot --headless --path . "$@"
}
cd "$tmp"
check --import
check --script tools/balance_sim.gd -- --self-check-only > "$tmp/before.log" 2>&1
cd "$project"
check --import
check --quit-after 5
check --script tools/demo_equipment_check.gd
check --script tools/run_backpack_check.gd
check --script tools/demo_loot_integration_check.gd
check --script tools/summon_cards_check.gd
check --script tools/strongholds_check.gd
check --fixed-fps 60 --script tools/attack_speed_check.gd
check --fixed-fps 60 --script tools/dawn_check.gd
check --script tools/strongholds/frontier/check.gd
check --fixed-fps 20 --script tools/strongholds/horde/preview.gd
check --script tools/balance_sim.gd -- --self-check-only > "$project/after.log" 2>&1
cmp "$tmp/before.log" "$project/after.log"
```

## Осталось для ДЕМО

По [плану AVT-36](AVT-36_LOOT_PLAN.md) открыты каталог и эффекты AVT-37, цены AVT-31, интерфейс и ручной путь от последней крутки до боя AVT-32, миграция и судьба реликвий AVT-34, связи с ХАОСом AVT-35. Модели ДЕМО вызываются из теста. Главная сцена запускает MVP. Золото проверяется в снимке волны. Формат сохранения армии хранит состав, рюкзак и счётчик UID. Для подключения к игре ещё требуется связать завершение боя, выдачу добычи и запись результата с выбором игрока.
