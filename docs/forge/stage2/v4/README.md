# Этап 2 · Версия 4

[Макет 1360×1080](campaign.png) · [Предыдущая версия](../v3/campaign.png)

Блок подготовки занимает 312 пикселей вместо 424. Панель боя расширена с 908 до 1020 пикселей. Из макета убрана кнопка отладки, оставлены рюкзак и выход. Размеры карт и персонажей сохранены. Действующий экран Godot не изменён.

Для сборки на macOS с Pillow, Georgia и Arial выполнить из этой папки `python3 compose.py ../../../..`. Исходники Pixelbolt — valley.json и cards.json. Для сборки пейзажа выполнить `~/Applications/PixelboltStudio/pixelbolt render valley.json --out new --plain` и заменить build/valley.png в новой версии.
