# 上游 · Upstream

在浙江杭州余杭的青山村，上游竹农少用一遍除草剂，下游就多一分喝上清水的盼头。可春笋少收了，谁来付上山劈草的工钱？

《上游》是一款 3D 叙事与生态策略游戏。你扮演一名驻村员，翻开 2014 年冬末的走访手记，从老陈的十八亩竹林走到五村共同签署《善水基金 2.0》。到了 2035 年，再回库岸喝一杯茶，看看当年的决定给村里留下了什么。

[本地试玩](#首次启动) · [翻书入村实机短片](game/screenshots/field_desk_walk.mp4) · [导出网页版](#web-导出) · [开发与协作](#开发与协作)

![《上游》的布面手记放在木桌上，右侧走访单记着上次停留的地点](game/screenshots/web_fast_bookmark_1280.png)

## 首次启动

用 **Godot 4.7.2 标准版**导入 `game/project.godot`，等待首次资源导入后按 **F5**。模型、字体和声音都随仓库提供。[下载对应版本的 Godot](https://godotengine.org/download/archive/4.7.2-stable/) · [项目入口](game/project.godot)

如果已将 `godot` 加入 PATH，也可以从终端启动。

```sh
git clone https://github.com/jicilejiaoer-cpu/Upstream.git
cd Upstream
godot --headless --path game --editor --import
godot --path game
```

第一次玩，点书封的 **「打开首页」**。跟着村图上的引导找到塔边旧菜场，点 **「坐下算账」**，老陈会把样账摆到你面前。下次打开游戏，点书签上的 **「继续阅读」** 就能接着走。想试另一种选择，可以在封面的 **「主线分册」** 另开一册，随时切回原来的进度。[首次入村画面](game/screenshots/first_visit_guide_960.png)

## 在村里走一趟

序章可以踏勘七处旧址，接下来的十三关从一户竹农的收支写到整条流域的共治。你可以在水墨村图上点选任务，也可以按 **R** 走进村子，在六个驻点靠近人物或村碑，按 **E** 进入现场，按 **M** 返回村图。[全景走访图](game/screenshots/village_hub.png)

| 塔边旧菜场 · 老陈的账桌 | 龙坞茶寮 · 阿茗婶的水样 |
| --- | --- |
| ![老陈账桌上的十三档算盘、林地栏和用工栏](game/screenshots/chen_accounts_abacus.png) | ![驻村员走到茶寮，靠近阿茗婶后出现现场交互提示](game/screenshots/v8_exploration.png) |
| 拨一拨十三档算盘，把停药后的林地保底和请人除草的工钱分开算。 | 从茶寮接下「一盏茶的来水」，在龙坞库岸留下第一份水样，等上游停药后再回来复测。 |

带齐老陈的账、水库的样本和王家的公约，才能在旧文化礼堂给**善水公账**盖章。账上一次收到 **33 枚启动筹码，对应 33 万元**。后来丽萍的竹篮卖出了钱，你还要和她一起定下十份收入怎么分，多少留给手艺人，多少留给工坊备料，又有多少送回上游护林。[主线年代与任务依赖](docs/quest_dependency_map.md)

途中还有**两处可选走访**。去石扶梯的「青山四景」，可以沿竹岭古道寻四枚风物印，在古樟下守候流萤。公账到账后，新文化礼堂的「议事沙盘」也会开放。你可以在单独的沙盘账本上试算露营提案和暗夜保护各要付出什么。[古樟下的流萤](game/screenshots/spring_sanctuary_firefly.png) · [礼堂里的木雕沙盘](game/screenshots/watershed_council_sandbox.png)

走完主线，翻开**「手记目录」**即可回看一路收到的十三件信物和最终结局。村志的「地标今昔」可以对照建筑旧貌与新貌。在全景图按 **F3**，还能调节资金、烟火与水质，看同一处山坡和屋瓦怎样随之改变。[结局档案实机](game/screenshots/polish_ending_archive.png) · [九处地标的新旧建模对照](demos/qingshan-landmarks/README.md)

<details>
<summary>村图操作与原四幕圆桌玩法</summary>

村图上用滚轮、双指或加减键缩放，拖动平移，按 **0** 回到全景。踏勘旧址时按 **V** 落地步行，**Shift** 快走。音量、字幕和减弱动效在「游览设置」中调整，各个主线分册共用这些偏好。

在 Godot 编辑器打开 `game/scenes/main.tscn` 并按 **F6**，可以体验原四幕模拟。第一幕用六季走访八户，后三幕通过调查、圆桌投票和回访推进到交班。挂出的接待号会带来当季收入，游客和农田的排水要晚两个半年才在水库里显现。原有标题的「试玩旺季」会进入独立的「溪口赶集」，也可从仓库根目录运行 `godot --path game -- --market-day`。[四幕模拟规格](docs/spec.md) · [平衡报告](tools/balance_report.md)

原有标题的「第一章任务地图」使用二维图集与 v1 接口。全景村图和后续任务使用 `TaskLink` v2。[二维图集维护说明](docs/map-integration.md) · [全景村图与任务接入](docs/task-link-usage.md)

</details>

## 开发与协作

本项目由三人团队使用 Godot、GDScript 和 Qoder 开发，参赛方向为 **2026 Qoder 高校创造力大赛 · Hack4Good 技术向善**。开工前先在任务大厅查找并认领对应工作，找不到时先发布再认领。交付时在同一任务回填 PR 与验证结果。[上游协作台](https://zhaozhaoyue.top/qingshan/board/) · [桌面端与 MCP 配置](tools/board/app/README.md) · [仓库协作约定](AGENTS.md)

| 想改什么 | 从哪里开始 |
| --- | --- |
| 村图、图钉和地图反馈 | 桌面主场景是 [village_hub.tscn](game/scenes/ui/village_hub.tscn)。村图通过 `TaskLink.tasks_at(site)` 查找地点上的任务。[地图开发约定](game/src/ui/AGENTS.md) |
| 一个任务现场 | 在 [game/tasks/](game/tasks/) 下建立独立目录，用 `task.json` 登记。现场通过 `TaskLink` 读进度、结算和返回，数值变化写在本任务的 `rules.gd`。[任务样板](docs/task-starter-kit.md) · [现场接入示例](docs/task-link-usage.md) |
| 规则、状态和接口 | [模拟层](game/src/sim/) 负责规则。[TaskLink](game/src/link/) 连接地图与现场。改动公共接口时同步更新[契约手册](docs/task-link.md)与[契约测试](game/tests/task_link_test.gd)。 |
| 史料、对白与场景 | 查阅[世界观与史料](docs/world_and_story_bible.md)、[人物与信物](docs/design-content.md)、[走访组件](docs/field-interaction.md)和[素材来源与许可](CREDITS.md)。 |

### 命令行验证

以下命令从仓库根目录运行。第一条与游戏相关 PR 的 Linux 检查一致，会先导入资源，再检查任务契约、正式入口、七处旧址和冷启动存档。第二条跑 **2,304 条主线路线**，检查三种结局，以及调换并行任务顺序后的结算。[GitHub Actions 工作流](.github/workflows/game-smoke.yml) · [路线矩阵用例](game/tests/balance_matrix_test.gd)

```sh
tools/game_smoke.sh
godot --headless --path game --script res://tests/balance_matrix_test.gd
```

`tools/game_smoke.sh` 默认将日志写入 `build/game-smoke/`。如果 Godot 没有加入 PATH，可以通过 `GODOT_BIN=/path/to/godot tools/game_smoke.sh` 指定可执行文件。

<details>
<summary>按需运行单关、旧版模拟或截图测试</summary>

修改老陈的账桌后，可以先跑契约和账桌用例，再从村图进入现场。最后两条命令分别覆盖原四幕模拟的数值规则与完整流程。[全部测试](game/tests/)

```sh
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/task_link_test.gd
godot --headless --path game --script res://tests/chen_accounts_test.gd
godot --headless --path game --script res://tests/sim_test.gd
godot --headless --path game --script res://tests/smoke_test.gd
```

有图形桌面时，以下两个入口会更新 `game/screenshots/` 中的实机截图。

```sh
godot --path game --script res://tests/old_qingshan_test.gd -- --old-screenshot
godot --path game --script res://tests/village_exhibits_test.gd -- --screenshots
```

</details>

## Web 导出

安装与引擎版本一致的导出模板，并确保终端能调用 Python 3。Web 预设使用 Compatibility 渲染器和单线程模式。完整导出会把可操作书封、村图和各个现场拆成按需加载的资源包。[导出预设](game/export_presets.cfg) · [Godot Web 导出指南](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)

```sh
mkdir -p build/web
godot --headless --path game --export-release Web ../build/web/index.html
python3 -m http.server 8080 --bind 127.0.0.1 --directory build/web
```

用浏览器打开 `http://localhost:8080/`。加上 `?mode=developer` 可以直接预览村图。发布时将整个 `build/web/` 放在同一静态站点下，先上传 `boot/`、`packs/` 的新资源，再更新页面和引擎文件。保留旧哈希资源，已经进村的玩家才能继续走完现场。

<details>
<summary>Web 冷启动测速与 macOS 打包</summary>

已安装 Chrome 时，可以测量三次独立冷启动，分别记录封面可操作、到达村图和打开手记的时间。

```sh
uv run --with playwright python tools/qingshan/test_web_startup.py build/web /tmp/qingshan-startup
```

macOS 预设使用同版本的 Godot 导出模板。打包后可从生成的应用中验证分册存档的跨进程恢复。

```sh
mkdir -p build
godot --headless --path game --export-release macOS ../build/OldQingshan.app
pck="$PWD/build/OldQingshan.app/Contents/Resources/上游 · Upstream.pck"
godot --headless --main-pack "$pck" --script "$PWD/game/tests/book_progress_test.gd" -- --cold-pack "$pck"
```

</details>

## 美术素材

游戏内的「制作与许可」可以离线查阅地图数据、模型与字体的来源。修改素材时，把对应的 `.import` 配置与资源 `.uid` 一并提交，`.godot/` 缓存由本机重建。[素材台账](CREDITS.md)

<details>
<summary>重建青山村地形、旧址和手记模型</summary>

日常运行直接读取已提交的模型。修改地形时，从原始 `场景源码` 转换地形和路网，再烘焙水岸与倒影。转换需要 Three.js r170、Node.js、Python 3 与 Pillow。把下例原稿路径换成本机位置。七处旧址和桌面手记可分别重建。[地标模型与 Blender 原稿](demos/qingshan-landmarks/README.md) · [制图依据](demos/qingshan-guide/制图说明.md)

```sh
stage="$(mktemp -d)"
node --max-old-space-size=4096 tools/qingshan/convert.mjs "/path/to/Qingshan_village/场景源码" "$stage"
godot --headless --path game --editor --import
godot --headless --path game --script "$PWD/tools/qingshan/bake.gd" -- "$stage"
godot --headless --path game --script "$PWD/tools/qingshan/build_waterfront.gd"
godot --path game --script "$PWD/tools/qingshan/capture_reflection.gd"
godot --headless --path game --script "$PWD/tools/qingshan/build_old_qingshan.gd"
godot --headless --path game --editor --import
```

书封、折页、走访单和木戳使用 [field_desk 工具](tools/qingshan/field_desk/)。先将 `CJK_SERIF_FONT`、`ROMAN_SERIF_FONT` 指向衬线字体文件，`YOZAI_TTF` 指向悠哉字体 Regular 原版，再按下列顺序生成印刷图、模型、字体和声音。[字体来源](https://github.com/lxgw/yozai-font/releases/tag/v0.868)

```sh
godot --path game --script "$PWD/tools/qingshan/field_desk/survey.gd" -- "$PWD/build/field_desk"
uv run --with pillow --with numpy --with scipy python tools/qingshan/field_desk/printwork.py "$CJK_SERIF_FONT" "$ROMAN_SERIF_FONT"
blender --background --python tools/qingshan/field_desk/model.py
uv run --with fonttools python tools/qingshan/field_desk/visit_hand.py "$YOZAI_TTF"
uv run --with fonttools python tools/qingshan/field_desk/web_type.py "$CJK_SERIF_FONT"
uv run --with pillow --with numpy python tools/qingshan/field_desk/register_paper.py "$CJK_SERIF_FONT" "$ROMAN_SERIF_FONT"
blender --background --python tools/qingshan/field_desk/reading_slip.py
blender --background --python tools/qingshan/field_desk/register_seal.py
python3 tools/qingshan/field_desk_sound.py
```

三种画风的青山村旅行图集也随仓库提供。从根目录运行 `python3 -m http.server 8081 --bind 127.0.0.1 --directory demos`，打开 `http://localhost:8081/qingshan-guide/` 即可浏览。[图集与地理数据](demos/qingshan-guide/)

</details>
