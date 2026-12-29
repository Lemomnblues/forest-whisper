#!/bin/zsh
set -eu
cd "${0:A:h}"
for engine in "$PWD/引擎/Godot.app" "/Applications/Godot.app" "$HOME/Applications/Godot.app"; do
    if [[ -x "$engine/Contents/MacOS/Godot" ]]; then
        exec open -n "$engine" --args --editor --path "$PWD/Godot" "$@"
    fi
done
echo "请用 Godot 4.5.1 导入 $PWD/Godot/project.godot，或将 Godot.app 放入「应用程序」文件夹。"
exit 1
