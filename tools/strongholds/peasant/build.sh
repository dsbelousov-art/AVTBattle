#!/bin/sh
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
echo "$tmp"
clang++ -O2 -std=c++17 -fobjc-arc -framework Foundation -framework CoreGraphics -framework ImageIO render.mm -o "$tmp/render"
"$tmp/render" "$tmp"
folder=../../../assets/tiny_rpg/dawn_peasant
mkdir -p "$folder"
for act in idle walk block attack01 hurt death; do
    cp "$tmp/$act.png" "$folder/"
done
clang++ -O2 -std=c++17 -fobjc-arc -framework Foundation -framework CoreGraphics -framework ImageIO preview.mm -o "$tmp/preview"
"$tmp/preview" "$tmp"
