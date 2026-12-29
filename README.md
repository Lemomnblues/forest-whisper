# 森之语

一场林间决斗。观察猎人的起手，在金光碰到剑刃前按下格挡，听到弹反声就按 J 反击。

![森之语主菜单，金发剑士与猎人在林间对峙](游戏预览/森之语·金发主角.png)

## 运行游戏

1. 用 **Godot 4.5.1 标准版**导入 [Godot/project.godot](Godot/project.godot)。仓库不包含引擎。
2. 等待资源导入完成，按 **F5** 运行。按回车进入林地，按 Tab 观摩战斗。
3. A / D 移动，空格跳跃，J 连斩，K 闪避，L 格挡。完美格挡会点燃刀刃，此时按 J 反击。按 F1 查看招式。

macOS 上可将 Godot.app 放入「应用程序」，再双击「打开工程.command」或「开始游戏.command」。这两个脚本优先使用项目内的 `引擎/Godot.app`。界面使用系统中文字体，缺字时可安装 Noto Sans CJK SC。

## 开发入口

| 想修改的内容 | 从这里开始 |
| --- | --- |
| 主场景、输入和战斗判定 | [forest.tscn](Godot/whisper/forest.tscn)、[forest.gd](Godot/whisper/forest.gd)、[duel.gd](Godot/whisper/duel.gd) |
| 双方姿势和动作过渡 | [stances.gd](Godot/whisper/stances.gd)、[fighter.gd](Godot/whisper/fighter.gd) |
| 林地、血条和头像 | [grove.gd](Godot/whisper/grove.gd)、[interface.gd](Godot/whisper/interface.gd)、[portrait.gd](Godot/whisper/portrait.gd) |
| 音效和混音 | [sfx](Godot/whisper/sfx/)、[sound.gd](Godot/whisper/sound.gd) |

[金发换装素材](森之语·金发换装素材/)包含 Aseprite 分层源文件、整身精灵表和 JSON 帧信息，共 19 组动作、495 帧，每帧 192 × 128 像素。游戏中由代码绘制身体，从 [golden_heads.png](Godot/whisper/golden_heads.png) 读取头部。要让换装在游戏里生效，请同步更新头部图集或 [golden_art.gd](Godot/whisper/golden_art.gd) 中的绘制逻辑。

[操作说明和动作时序](Godot/README.md) · [实战与特效预览](游戏预览/) · [藤蔓血条动画](游戏预览/森之语·藤蔓血条.gif)

## 运行测试

从仓库根目录执行下列命令。如果 Godot 没有加入 PATH，请把 `godot` 换成可执行文件的路径。

```sh
godot --headless --path Godot --import
godot --headless --path Godot --script res://whisper/test_duel.gd
```
