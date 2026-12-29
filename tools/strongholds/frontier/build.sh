#!/bin/sh
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
clang++ -O2 -std=c++17 -fobjc-arc -framework Foundation -framework CoreGraphics -framework ImageIO render.mm -o "$tmp/render"
if [ "$#" = 0 ]; then
    set -- dawn_hound dawn_captain dawn_priest dawn_inquisitor raised_guard raised_bow abyss_demon wraith
fi
for role in "$@"; do
    echo "$role"
    "$tmp/render" "$tmp" "$role"
    dir="../../../assets/tiny_rpg/$role"
    mkdir -p "$dir"
    cp "$tmp/$role/"*.png "$dir/"
done
