#!/bin/zsh
set -e
cd "${0:A:h}/../.."
exec ./.tools/Godot.app/Contents/MacOS/Godot --path . res://scenes/strongholds_gallery.tscn
