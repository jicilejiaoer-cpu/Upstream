#!/bin/zsh
set -eu
cd -- "${0:A:h}"
engine=$(command -v godot || true)
for candidate in "$HOME/Library/Caches/Upstream/godot-4.7.2/Godot.app/Contents/MacOS/Godot" /Applications/Godot.app/Contents/MacOS/Godot; do
    if [[ -x "$candidate" ]]; then engine="$candidate"; break; fi
done
if [[ ! -x "$engine" ]]; then
    print "查看交互模型需要 Godot 4。静态图可直接打开上级目录下的 对照/塔边市场.jpg。"
    exit 1
fi
project_dir="$PWD/../../../game"
if [[ ! -d "$project_dir/.godot/imported" ]]; then
    "$engine" --headless --path "$project_dir" --import
fi
exec "$engine" --path "$project_dir" --windowed --resolution 1280x800 --script "$PWD/市场预览.gd" -- "$@"
