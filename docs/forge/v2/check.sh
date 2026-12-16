set -e
P=~/Applications/PixelboltStudio/pixelbolt
for pair in materials:6 buttons:4 icons:4; do
 n=${pair%:*}
 "$P" validate "$n.json" | head -c 190
 "$P" inspect "$n.json" --out "$1-$n.png" --native --diagnostics > /dev/null
 "$P" render "$n.json" --out "$1/$n" --columns "${pair#*:}" --scale 1 --plain > /dev/null
done
