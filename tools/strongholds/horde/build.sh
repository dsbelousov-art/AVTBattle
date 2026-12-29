#!/bin/sh
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
echo "$tmp"
clang++ -O2 -std=c++17 -fobjc-arc -framework Foundation -framework CoreGraphics -framework ImageIO render.mm -o "$tmp/render"
"$tmp/render" "$tmp" "$@"
if [ "$#" = 0 ]; then
    for role in warrior bow iron shaman fire ice rider; do
        dir="../../../assets/tiny_rpg/horde_$role"
        mkdir -p "$dir"
        cp "$tmp/$role/"*.png "$dir/"
    done
fi
