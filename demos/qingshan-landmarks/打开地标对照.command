#!/bin/zsh
set -eu
cd -- "${0:A:h}"
engine=$(command -v godot || true)
for candidate in "$HOME/Library/Caches/Upstream/godot-4.7.2/Godot.app/Contents/MacOS/Godot" /Applications/Godot.app/Contents/MacOS/Godot; do
    if [[ -x "$candidate" ]]; then engine="$candidate"; break; fi
done
if [[ ! -x "$engine" ]]; then
    print "查看交互模型需要 Godot 4。静态图册可直接打开同目录的新旧对照总览.jpg。"
    exit 1
fi
exec "$engine" --path "$PWD/制作/预览工程" --windowed --resolution 1280x800 --script "$PWD/制作/预览.gd" -- "$@"
