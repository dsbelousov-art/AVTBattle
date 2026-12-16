# Этап 2 · Версия 6

[Макет 1360×1080](campaign.png) · [Предыдущая версия](../v5/campaign.png)

Герб с тремя башнями на щите и значки подкреплений заменяют знамя и миниатюры бойцов в панели. Это статический макет. Рецепты Pixelbolt — crest.json и recruits.json. Для атласа значков использовать --columns 5.

Для сборки на macOS с Pillow, Georgia и Arial выполнить из этой папки `python3 compose.py ../../../..`. Исходники Pixelbolt — valley.json и cards.json. Для сборки пейзажа выполнить `~/Applications/PixelboltStudio/pixelbolt render valley.json --out new --plain` и заменить build/valley.png в новой версии.
