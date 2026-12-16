#!/bin/sh
set -eu
cd "$(dirname "$0")"

for engine in "${GODOT_BIN:-godot}" /Applications/Godot.app/Contents/MacOS/Godot \
    "$HOME/Applications/Godot.app/Contents/MacOS/Godot" ./.godot-local
do
    if command -v "$engine" >/dev/null 2>&1; then
        if [ ! -d .godot/imported ]; then
            "$engine" --headless --path . --import
        fi
        exec "$engine" --path . "$@"
    fi
done

echo "未找到 Godot 4.5.1，请安装 Godot 或设置 GODOT_BIN 指向可执行文件。" >&2
exit 1
