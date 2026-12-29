#!/bin/sh
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
clang++ -O2 -std=c++17 -fobjc-arc -framework Foundation -framework CoreGraphics -framework ImageIO -framework CoreText gallery.mm -o "$tmp/gallery"
"$tmp/gallery"
