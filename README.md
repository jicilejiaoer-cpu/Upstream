# 上游 · Upstream

Qoder 高校创造大赛三人协作项目。以青山村为背景的生态模拟与叙事探索游戏。

**试玩第一幕「老青山村」**。按 F5，桌上放着合拢的《上游》。首次点「打开首页」，书脊转动，内页的折图摊开，2014 年冬末的青山村水墨图铺满游戏窗口。七处旧址都在同一张图上。点「东坞旧礼堂」进入第一幕，或直接点另一处地名从那里出发。[观看翻书入村实机](game/screenshots/field_desk_walk.mp4) · [合上的《上游》](game/screenshots/field_book.png) · [全景走访图](game/screenshots/village_hub.png)

看村落细节时，可滚动鼠标滚轮或用双指捏合，以指向的位置为中心放大到四倍。放大后拖动地图，点右上角「看全村」或按 0 回到原来的全景。也可用图上 ＋、− 或键盘加减键逐级缩放。[放大后的新村实机](game/screenshots/field_map_zoom_future.png) · [同一批民居的烟火 0、50、100 对照](game/screenshots/field_map_house_warmth.jpg)

**试调村貌**。在全景地图点「手记目录 → 开发者模式」，或按 **F3**。右下角的三根滑杆分别调节资金、烟火与水质。资金改变原址民居和地标的样式，烟火让更多人沿村路走动，也让屋瓦、墙面和门窗逐渐显色，水质改变龙坞库水和汇水山坡的颜色。筹码分两行，靛青每枚记十，赭黄每枚记一。点「还原数值」可重新比较，按 Esc、F3 或点「收起预览」即恢复本册地图。直接启动可用 `godot --path game -- --field-map-dev`。[观看同机位试调与入村](game/screenshots/field_developer_walkthrough.mp4) · [冬末初访](game/screenshots/field_developer_winter.png) · [库水回清](game/screenshots/field_developer_clear_water.png) · [村巷新貌](game/screenshots/field_developer_renewed.png)

再次打开游戏，手记右侧多了一张夹着回形针的旧走访单，表头下用手写笔迹填着书签停留的地点和已访旧址数。点纸上的「继续阅读」会接回上次的步行位置与视角。只翻过地图时，书签就停在全景图。想自己选个地点，点书封「打开首页」即可，原有记录仍保留。七处走齐后仍可回村重访。[桌上的走访单](game/screenshots/field_book_return.png) · [观看续读实机](game/screenshots/field_reading.mp4)

书封上的「重新翻开」会翻到一对登记页。左页是这次走访的存根，点「保留这册」或按 Esc 可合上手记。右页说明重开会清除本册的走访印记和停留位置，点木戳或「开始新一册」盖印后，新册从全景图开始。主线存档、地图任务与声画设置各自保存。[存根、启用联与木戳](game/screenshots/field_book_restart.png)

想从第一章体验另一种结局，可在书封打开「主线分册」。另开一册会从头记录任务、抉择、信物和走访位置。旧版存档沿用为第 1 册，随时可以切回。音量、字幕和减动设置由各册共用。

进村后可环看建筑，选「落地步行」或按 V，沿旧村道路自由行走。「返回主地图」会回到展开的地图，已走过的地点有「已访」印记。「继续走访」可恢复上次的地点和步行位置。本入口只记录游览，主线任务和圆桌进度独立保存。[第一幕实机](game/screenshots/old_qingshan.png)

在全景图按 R 或选「实景漫游」可走进青山村。在六处驻点靠近人物或村碑，按 E 进入对应现场，办完回到原处，按 M 可回全景图。石扶梯「青山四景」与新礼堂「议事沙盘」可选玩。善水公账一次拨付 33 枚启动筹码，礼堂沙盘在公账到账后开放，推演支出记在沙盘自己的账上。[实景漫游](game/screenshots/v8_exploration.png)

地图下缘的「手记目录」可打开村志。翻到「地标今昔」，旋转旧址模型并对照现代建筑及实景照片，也可去「故事回看」，点播《冬雨入山》《竹根与暗渠》《一盏苦茶》。在设置里可调整音量、字幕和减弱动效。[村志](game/screenshots/field_desk_journal.png) · [素材总览](game/screenshots/asset_gallery.png) · [剧情演绎](game/screenshots/story_theater.png)

九处地标有独立的三维素材包。每处包含发展前后的 Blender 文件、可导入游戏的 GLB、同机位对照图及历史依据。[素材使用指南](demos/qingshan-landmarks/README.md) · [发展前后总览](demos/qingshan-landmarks/新旧对照总览.jpg)

### 原有模拟玩法

从编辑器打开 `game/scenes/main.tscn` 按 F6，可进入原有标题与以下玩法。

在青山村走访八户人家，决定给哪家补偿、村口挂多少个接待号，再到章末圆桌上看谁愿意签字。地图常显水质、善水池余额和常住人数。库水会晚一年显出今天的排水，游客的钱当季就能用来补偿上游。当前玩法、议案和成长门槛见 [开发规格](docs/spec.md)。

**直接试玩「溪口赶集」**。在原有标题选「试玩旺季」，或运行 `godot --path game -- --market-day`。把岔口的客人拖到竹编棚、老街面摊或回程桥，点路牌或按 1／2／3 也能指路。给上游凑够钱就能按 G 提前收摊，也能再接一拨。敲锣后到库岸点水样瓶。再过两个半年，瓶签会写出这场集留下的负荷。试玩独立于主存档。

选「走进山谷」，可以从空中看清树岛和弧形库岸，再贴水穿过库湾，越过临水展馆的屋檐，沿村道进入「一滴雨」序章。[观看入村实机预览](game/screenshots/village_arrival.mp4) · [查看水库同机位对比](game/screenshots/reservoir_comparison.jpg)

第一幕有六个走访季，后三幕各用一次调查和一场圆桌推进。圆桌表决、溪口指路和回访都会自动保存。每次回访都可亲自开市，或交给村里按号接客。「手记与放号」可查看本局的办事经验。第一幕之后可继续玩到 2036 年交班。

## 首次启动

1. 安装 **Godot 4.7.2 标准版**。版本记录在根目录 `.godot-version`，脚本语言为 GDScript。
2. 克隆仓库。基座已合入 `main`，队员从最新主分支建立任务分支。

   ```sh
   git clone https://github.com/jicilejiaoer-cpu/Upstream.git
   cd Upstream
   ```

3. 在 Godot 项目管理器点击“导入”，选择 `game/project.godot`。等待首次资源导入完成。
4. 按 **F5**，点击《上游》封面翻到全景地图，再点「走进青山村」或地点签。拖动环顾、滚轮缩放，点「落地步行」可沿旧村道路自由行走，**Shift** 快走。在地面视角，触屏左侧滑动行走、右侧滑动环顾。
5. 点「返回主地图」，从「手记目录 → 村志」打开「地标今昔」或「故事回看」。

项目依赖为 Godot 自带的渲染、UI、GLB 导入和音频功能。村落模型、贴图及文案随仓库提交，首次启动无需安装第三方插件。引擎下载及对应版本归档见 [Godot 官方网站](https://godotengine.org/download/archive/4.7.2-stable/)。

已克隆仓库的队友可以执行以下命令获取基座。

```sh
git fetch origin
git switch main
git pull --ff-only
```

切换分支前先提交自己的任务改动。更新后的内容基座位于本地 `codex/content-refresh` 分支，评审合并后可从 `main` 获取。

## 三人协作建议

旧村、王家院落和山谷步行使用公共的 3D 交互提示与驻村员。新现场可以单独放置角色，或直接放置带肩后镜头的角色场景。[走访组件与 Blender 母版](docs/field-interaction.md)

**地图与任务现场通过 `TaskLink` 通信。** 每个任务是 `game/tasks/<id>/` 下的一个目录，放入 `task.json` 即登记。现场用 `TaskLink.entry()` 带入数值，用 `submit()` 结算，用 `leave()` 回地图，地图按存档顺序逐条演出。0.5 人维护地图与核心，2.5 人按任务维护各自的目录和场景。[使用说明](docs/task-link-usage.md) · [通信开发手册 v2](docs/task-link.md) · [给代理的规则](game/tasks/AGENTS.md)

已登记的三个任务各有一份现场清单，写明要做的操作、对白和验收。[老陈账桌](docs/tasks/chen_accounts.md) · [库岸取样](docs/tasks/reservoir_sample.md) · [王家立契](docs/tasks/fund_charter.md)

<details>
<summary>二维图集阶段的做法（接口 v1，仅作参考，新任务不要照此开发）</summary>

第一章二维主地图固定使用青山村旅行图集的三张原版 PNG，默认水墨。每个任务在进场时读取 `GameStore.read_map_task(id)`，办妥时用 `submit_map_task(id, op)` 结算。GameStore 保存后，地图依次播放水纹、灯火、筹码与节点反馈。三人以同一份契约实现读数、写入与回访。[地图与任务接口 v1](docs/map-task-api.md) · [原版旅行图集](https://zhaozhaoyue.top/qingshan/chatgpt/)

从原有标题选「第一章任务地图」，或打开 `game/scenes/ui/chapter_map.tscn` 按 F6。A 认领「烟火 · 公告栏」，B 认领「水质 · 茶棚」，C 认领「资金 · 王家」并完成樟树立契和开春。三人分别交付从进入、操作、结算到回访的完整任务。地图、养成栏、存档和单点演练场已接好。[分工总览](docs/map-collaboration.md) · [框架接入](docs/map-integration.md)

三人按同一份开发手册建场景、独立试跑和验收，各自的现场细节见个人清单。[第一章并行开发手册](docs/map-development.md) · [A · 老陈账桌](docs/tasks/chen_accounts.md) · [B · 库岸取样](docs/tasks/reservoir_sample.md) · [C · 王家立契](docs/tasks/fund_charter.md)

团队自制的 UI 图标放 `game/assets/chapter_map/icons/`，公用场景底图放 `game/assets/chapter_map/scenes/`，画风参考放 `docs/images/第一章风格基准/`。[素材名与放置位置](docs/map-art-direction.md) · [基准提示词](docs/art-prompts.md)

</details>

<details>
<summary>基座阶段的目录分工、T01—T16 与分支示例</summary>

| 成员 | 主要目录 | 任务 | 最初对应的基座任务 |
| --- | --- | --- | --- |
| A · 规则与集成 | `game/src/sim/`、`game/src/store/`、`game/src/main.gd`、`tools/` 中的平衡脚本 | T02、T03、T04、T06，协调 T16 | T02 模拟核心与规则测试 |
| B · 场景与声音 | `game/scenes/world/`、`game/src/world/`、`game/src/audio/`、`game/assets/`、青山地图生成脚本与地图数据 | T07、T08、T09、T11、T12、T15，配合 T16 | T07 场景契约与占位场景 |
| C · 内容与界面 | `game/scenes/ui/`、`game/src/ui/`、`game/src/story/`、`game/src/content/`、`game/data/` 中的内容表、`content/source/` | T05、T10、T13、T14，配合 T16 | T05 内容加载和剧情接入 |

基座阶段的 T02、T07、T05 可以并行。扩展这些模块时沿用规格中的前置关系，T06 依赖 T03 和 T05，T09 依赖 T06 和 T08，T10 依赖 T06 和 T05。

`main.tscn` 负责组合独立的 `world/valley.tscn` 与 `ui/ui_root.tscn`。B 和 C 分别修改自己的场景文件，新增场景后由集成人接入主场景。修改 `project.godot`、Autoload、公共接口或导出预设时，在对应提交说明中标明对其他模块的影响。

推荐每个任务一个分支，从同一基座开始。

```sh
git switch main
git pull --ff-only
git switch -c codex/t02-sim-core
# B 可使用 codex/t07-scene，C 可使用 codex/t05-content

git add game/src/sim game/tests
git commit -m "feat(sim): implement T02 simulation core"
git push -u origin codex/t02-sim-core
```

新任务从最新的 `main` 建分支。通过 Pull Request 合并任务，提交说明包含任务编号、验证结果和涉及的公共接口。二进制美术文件由负责该资产的成员维护，可以把复杂场景拆成独立子场景后集成。

</details>

## 目录与模块入口

```text
game/
  project.godot              Godot 项目入口
  export_presets.cfg         Web 导出预设
  scenes/main.tscn           组合世界和 UI
  scenes/world/             B 的世界场景
  scenes/ui/                C 的界面场景和 Theme
  src/main.gd               组合 UI 信号与流程
  src/store/game_store.gd    GameStore Autoload，统一流程状态
  src/link/task_link.gd      TaskLink Autoload，地图与任务现场的唯一通信面
  tasks/<id>/                每个任务的清单、规则和自有文件
  src/sim/                  A 的规则与数值
  src/world/                B 的镜头与画面映射
  src/audio/                B 的声音混音逻辑
  src/ui/                   C 的 UI 控制脚本
  src/story/ink/            C 的剧情原稿
  src/content/              C 的内容加载与校验
  assets/                   models、textures、audio、fonts
  data/ui.json              当前界面文案
  data/households.json      八户人物、急需、信物、台词与弧光草稿
  tests/smoke_test.gd        基座测试入口
  screenshots/              实际运行截图
content/source/             CSV 原稿
tools/                      后续内容构建和平衡脚本
docs/spec.md                规格、内容差异与任务验收条件
docs/design-content.md      用户提供的 Gemini 润色稿原文
```

主场景将 UI 输入交给 GameStore，再经 `dispatch() → SimStep.step()` 推进模拟。水样、钱款、号牌、投票和成长都从同一份状态读取。章末议题和发言在 `game/data/chapters.json`，可复现的旺季试玩开局在 `game/src/sim/market_scenario.gd`。

### 青山村场景

`game/scenes/world/valley.tscn` 组合了可编辑的公共建筑与道路 `game/assets/models/qingshan/scene.glb`，以及 Godot 原生的 `landscape.scn`。后者按地区组织高程网格、远近两级民居、实例化树木、田间作物和街道设施。镜头、雾、光照、水面材质和拾取逻辑均在 Godot 中运行。龙坞水库另有原生场景 `longwu_waterfront.scn`，包含调整后的库湾地形、两座树岛、阶梯岸线、两处木栈桥和正对湖面的展馆。展馆分为带铜色百叶的双翼、中央门廊和后排叠檐。水面在近处映出展馆和植被，低帧率时使用同一库湾采集的四向倒影。原基座资产 `test_valley.glb` 仍可单独打开。

`game/data/qingshan_sites.json` 保存观察点、步行落点与实景对照图来源。`qingshan_walk.json` 与 `heightmap.res` 提供建筑和水面边界、地面高程、院坪和栈道高度。重建库湾的岸线、步行面与地形修订保存在 `longwu_waterfront.json`。巡库和采样共用右岸栈桥的落点，其余八处观察点沿用三维全景原稿的位置。游戏八户分配在学堂附近的现有建筑中，供虚构叙事使用。素材出处及使用范围见 [CREDITS.md](CREDITS.md)。

第一幕复用同一份山谷地形和民居，并在旧址坐标装配七个独立的 Godot 模型。网格、材质和字号牌可从建模脚本重烘焙。此步骤仅用于修改模型，平时游玩直接读取已提交的 `.scn`。[旧址位置及镜头](game/data/old_sites.json) · [建模依据](CREDITS.md#第一幕旧址)

```sh
godot --headless --path game --editor --import
godot --headless --path game --script "$PWD/tools/qingshan/build_old_qingshan.gd"
```

已提交的场景可直接运行。需要用修改后的原稿重建时，使用原始 `场景源码` 的 Three.js r170、Node.js、带 Pillow 的 Python 3 与项目指定 Godot。走访手册封面的中文字体会从系统宋体或 Noto 宋体中读取，也可通过 `QINGSHAN_FONT` 指定本机字体文件。以下命令在仓库根目录执行，将原稿路径换成本机位置。烘焙会更新生成的模型、地形、定位数据和对应的八户标记。

```sh
stage="$(mktemp -d)"
node --max-old-space-size=4096 tools/qingshan/convert.mjs "/path/to/Qingshan_village/场景源码" "$stage"
godot --headless --path game --editor --import
godot --headless --path game --script "$PWD/tools/qingshan/bake.gd" -- "$stage"
godot --headless --path game --script "$PWD/tools/qingshan/build_waterfront.gd"
godot --path game --script "$PWD/tools/qingshan/capture_reflection.gd"
godot --headless --path game --editor --import
```

T07 的完整玩法场景契约仍按规格推进。

## 内容接入方式

润色稿归档于 `docs/design-content.md`。当前内容表沿用 h01—h08 的固定 ID，新增 `keepsake`、`quote`、`arc` 字段。`arc` 是内容组的跨幕线索，人物面板显示背景、信物、急需和台词。所有记录保持 `draft: true`。

`Valley` 按 `house_markers.tscn` 的朝向与屋顶尺寸为八栋现有民居创建拾取节点。点击屋顶通过 `GameStore.visit_household()` 消耗一次脚力，进入对话和条件谈判。问清近况后可查看急需，签约后可以回访补办援助或安排岗位。

C 可直接编辑 `game/data/households.json`，B 可在 Godot 中预览八户定位，重烘焙时使用 `convert.mjs` 里的八个源建筑索引。正式相邻关系和入户剧情镜头在 T07/T08 实现。启动校验会定位缺失字段、重复 ID 和错误 draft 类型，错误内容会阻止进入预览。

章节名、人物关系与信物线索已同步到规格。润色稿中的时长、金额、岗位触发时机和结局扩展，详见 `docs/spec.md` 开头的差异表。

## 命令行验证

以下命令均在仓库根目录运行。`godot` 表示已安装的 Godot 4.7.2 可执行文件。如果未加入 PATH，可替换为可执行文件的完整路径。macOS 通常是 `/Applications/Godot.app/Contents/MacOS/Godot`，Windows 可以使用 `Godot_v4.7.2-stable_win64_console.exe`。

```sh
godot --version
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/sim_test.gd
godot --headless --path game --script res://tests/smoke_test.gd
godot --headless --path game --script "$PWD/tools/balance_sim.gd"
godot --path game
```

首次克隆后先导入再运行测试。规则测试覆盖两季延迟、人口与反哺、经验与表决。冒烟测试加载真实主场景，走完六季、四次圆桌、十二次回访和最终账单，也验证旧存档迁移和独立试玩。它使用单独的临时存档。平衡脚本生成 [策略实测结果](tools/balance_report.md)。

第一幕的回归检查实物点选、走访记录、入村转场、七个旧址、村志与设置，以及模型今昔切换和剧情播放。带画面的参数会更新对应实机截图。

游戏相关 PR 会在 Linux 上自动验证任务接口、正式封面、七个地标和跨进程存档恢复。要在本机运行同一组检查，可执行 `tools/game_smoke.sh`，或用 `GODOT_BIN=/path/to/godot tools/game_smoke.sh` 指定编辑器。每项结果保存在 `build/game-smoke/`，CI 同时保留可下载的日志。

```sh
godot --headless --path game --script res://tests/task_link_test.gd
godot --headless --path game --script res://tests/village_hub_test.gd
godot --headless --path game --script res://tests/book_progress_test.gd
godot --headless --path game --script res://tests/old_visit_test.gd
godot --headless --path game --script res://tests/field_menu_test.gd
godot --headless --path game --script res://tests/field_records_test.gd
godot --headless --path game --script res://tests/field_developer_test.gd
godot --headless --path game --script res://tests/field_map_zoom_test.gd
godot --headless --path game --script res://tests/field_arrival_test.gd
godot --headless --path game --script res://tests/old_qingshan_test.gd
godot --headless --path game --script res://tests/village_exhibits_test.gd
godot --path game --script res://tests/old_qingshan_test.gd -- --old-screenshot
godot --path game --script res://tests/village_exhibits_test.gd -- --screenshots
```

安装 4.7.2 的 macOS 导出模板后，可构建独立游戏包。

```sh
mkdir -p build
godot --headless --path game --export-release macOS ../build/OldQingshan.app
godot --headless --main-pack "build/OldQingshan.app/Contents/Resources/上游 · Upstream.pck" --script "$PWD/game/tests/village_hub_test.gd"
pck="$PWD/build/OldQingshan.app/Contents/Resources/上游 · Upstream.pck"
godot --headless --main-pack "$pck" --script "$PWD/game/tests/book_progress_test.gd" -- --cold-pack "$pck"
open build/OldQingshan.app
```

在有图形桌面的环境运行下方命令，会生成标题、鸟瞰、全村地图、图书馆街景、水库栈道、八户定位和小林家人物面板的实机截图，保存到 `game/screenshots/`。

```sh
godot --path game --script res://tests/smoke_test.gd -- --screenshots
godot --path game --script res://tests/smoke_test.gd -- --chapter-screenshots
godot --path game --script res://tests/smoke_test.gd -- --market-screenshots
```

可检查资源打包，产物位于被 Git 忽略的 `build/`。

```sh
mkdir -p build
godot --headless --path game --export-pack Web ../build/upstream.pck
```

## 重制走访手记与折图

书封、书芯、折页、木桌、独立走访单与木戳均由 Blender 建模。Godot 驱动书脊、登记页和木戳，按模型在当前机位下的位置响应点击。纸上的地点和计数取自本册存档。折页和全景图使用同一版水墨印刷图。重制时将 `CJK_SERIF_FONT` 和 `ROMAN_SERIF_FONT` 指向中西文衬线字体，`YOZAI_TTF` 指向悠哉字体的 Regular 原版文件，然后在仓库根目录执行下列命令。[手写字原版文件](https://github.com/lxgw/yozai-font/releases/tag/v0.868)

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

## 青山村交互导览

导览演示位于 [demos/qingshan-guide/](demos/qingshan-guide/)，可切换水墨、彩铅手绘和青绿山水三版地图，缩放全图并点选六处地标阅读村史。演示可用静态 HTTP 服务运行，目录内附地标图鉴、素材 ZIP、地理数据与三款 GLB 游戏卷轴。

```sh
python3 -m http.server 8081 --bind 127.0.0.1 --directory demos
```

[本机预览](http://127.0.0.1:8081/qingshan-guide/) · [公网演示](https://zhaozhaoyue.top/qingshan/chatgpt/) · [制图说明](demos/qingshan-guide/制图说明.md)

## Web 全页面试玩与导出

在 Godot 的“编辑器 → 管理导出模板”中安装与引擎相同版本的模板，然后在“项目 → 导出”中选择已配置的 Web 预设。Web 预设采用 Compatibility 和单线程模式。导出机需要能从 PATH 运行 Python 3（macOS、Linux 用 `python3`，Windows 用 `python`）。内置的编辑器导出插件会在完整 Web 导出后生成首包及 `packs/` 目录。命令行使用同一预设。

```sh
mkdir -p build/web
godot --headless --path game --export-release Web ../build/web/index.html
python3 -m http.server 8080 --directory build/web
```

打开 `http://localhost:8080` 从封面开始，或打开 `http://localhost:8080/?mode=developer` 直接预览村图。画布跟随当前浏览器内容区，横竖切换会重新布局。部署时将导出目录内的文件一起放在同一个静态站点目录中。[Godot Web 导出文档](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)

Web 首次进入时，Godot 用原有三维书桌的渲染图显示可操作的封面。玩家可以查看分册、续读书签或翻开村图。村图、共用现场素材和各走访现场分开下载，失败时可以重试。

将整个导出目录发布到同源静态站点。先上传 `boot/` 中按内容命名的 gzip 文件与 `packs/` 中的新资源，再发布引擎、首包、脚本和页面。保留旧哈希文件供正在游玩的玩家读取。HTTPS 或 localhost 上支持浏览器解压的客户端优先下载 gzip，其他客户端或压缩文件校验失败时会读取原始 WASM/PCK。原始文件也需要部署。导出后可复核包清单。

```sh
python3 tools/qingshan/web_field_packs.py build/web/index.html
```

安装 Chrome 后，可运行三次独立冷启动验收。脚本用临时本地静态服务器和新浏览器配置模拟 100 Mbps、40 ms 延迟，逐次检查导航到正式封面可操作是否在 3 秒内。它还会真实点击封面和村图中的手记按钮，将到达村图与打开手记的独立耗时写入结果目录。

```sh
uv run --with playwright python tools/qingshan/test_web_startup.py build/web /tmp/qingshan-startup
```

## Git 中的资源文件

提交 `.gd`、`.tscn`、`.tres`、`.gdshader`、`.uid`、素材和素材旁的 `.import` 文件。`.uid` 维护资源身份，`.import` 保存共享导入选项。`.godot/` 缓存、导出产物、日志和本地配置由 `.gitignore` 排除。队友拉取后由 Godot 自动重建缓存。[Godot 版本控制文档](https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html)

从村图档案的「游览设置」或现场的「走访设置」打开「制作与许可」，可以离线查看地图数据来源，并翻阅随版本发布的[素材台账原文](CREDITS.md)。浏览器版随包提供走访手写体和中文印刷字体子集。
