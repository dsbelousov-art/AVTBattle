#!/bin/sh
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
clang++ -O2 -std=c++17 -fobjc-arc -framework Foundation -framework CoreGraphics -framework ImageIO render.mm -o "$tmp/render"
"$tmp/render" "$tmp"
for action in idle walk attack01 aoe hurt summon enrage death; do
    cp "$tmp/$action.png" "../../../assets/tiny_rpg/dawn_berserker/$action.png"
done
node preview.js "$tmp" ../../../docs/chaos
echo "Frames: $tmp"
