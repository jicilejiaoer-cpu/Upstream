# 上游 · Upstream

Qoder 高校创造大赛三人协作项目。以青山村为背景的生态模拟与叙事探索游戏。

当前交付为 T01 基座，包含 Godot 项目、标题页、可旋转缩放的测试山谷、GameStore 流程入口、无窗口测试和 Web 导出预设。玩法与任务编号见 [开发规格](docs/spec.md)，已知缺项见 [TODO](TODO.md)。

## 首次启动

1. 安装 **Godot 4.7.2 标准版**。版本记录在根目录 `.godot-version`，脚本语言为 GDScript。
2. 克隆仓库并切换到基座分支。

   ```sh
   git clone --branch codex/bootstrap https://github.com/jicilejiaoer-cpu/Upstream.git
   cd Upstream
   ```

3. 在 Godot 项目管理器点击“导入”，选择 `game/project.godot`。等待首次资源导入完成。
4. 按 **F5** 运行主场景。点击“走进山谷”进入预览，鼠标左键拖动旋转，滚轮缩放，点击“返回标题”或按 Esc 返回。

项目依赖为 Godot 自带的渲染、UI、GLB 导入和音频功能。测试模型及文案随仓库提交，首次启动无需安装第三方插件。引擎下载及对应版本归档见 [Godot 官方网站](https://godotengine.org/download/archive/4.7.2-stable/)。

已克隆仓库的队友可以执行以下命令获取基座。

```sh
git fetch origin
git switch --track origin/codex/bootstrap
```

若本地已有同名分支，使用 `git switch codex/bootstrap`，再执行 `git pull --ff-only`。

## 三人协作建议

规格提供了分层和 T01—T16，但尚未指定三位成员。以下按 A、B、C 划分目录与任务，队伍认领时填入姓名即可。

| 成员 | 主要目录 | 任务 | 基座完成后从这里开始 |
| --- | --- | --- | --- |
| A · 规则与集成 | `game/src/sim/`、`game/src/store/`、`game/src/main.gd`、`tools/` 中的平衡脚本 | T02、T03、T04、T06，协调 T16 | T02 模拟核心与规则测试 |
| B · 场景与声音 | `game/scenes/world/`、`game/src/world/`、`game/src/audio/`、`game/assets/` | T07、T08、T09、T11、T12、T15，配合 T16 | T07 场景契约与占位场景 |
| C · 内容与界面 | `game/scenes/ui/`、`game/src/ui/`、`game/src/story/`、`game/src/content/`、`game/data/`、`content/source/` | T05、T10、T13、T14，配合 T16 | T05 内容加载和剧情接入 |

A 的 T02、B 的 T07、C 的 T05 可以同时开始。后续衔接按规格中的前置关系推进，T06 依赖 T03 和 T05，T09 依赖 T06 和 T08，T10 依赖 T06 和 T05。

`main.tscn` 负责组合独立的 `world/valley.tscn` 与 `ui/ui_root.tscn`。B 和 C 分别修改自己的场景文件，新增场景后由集成人接入主场景。修改 `project.godot`、Autoload、公共接口或导出预设时，在对应提交说明中标明对其他模块的影响。

推荐每个任务一个分支，从同一基座开始。

```sh
git switch codex/bootstrap
git pull --ff-only
git switch -c codex/t02-sim-core
# B 可使用 codex/t07-scene，C 可使用 codex/t05-content

git add game/src/sim game/tests
git commit -m "feat(sim): implement T02 simulation core"
git push -u origin codex/t02-sim-core
```

基座合入 `main` 后，新任务从最新的 `main` 建分支。通过 Pull Request 合并任务，提交说明包含任务编号、验证结果和涉及的公共接口。二进制美术文件由负责该资产的成员维护，可以把复杂场景拆成独立子场景后集成。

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
  src/sim/                  A 的规则与数值
  src/world/                B 的镜头与画面映射
  src/audio/                B 的声音混音逻辑
  src/ui/                   C 的 UI 控制脚本
  src/story/ink/            C 的剧情原稿
  src/content/              C 的内容加载与校验
  assets/                   models、textures、audio、fonts
  data/ui.json              当前界面文案
  tests/smoke_test.gd        基座测试入口
  screenshots/              实际运行截图
content/source/             CSV 原稿
tools/                      后续内容构建和平衡脚本
docs/spec.md                规格及任务验收条件
```

当前信号链为 `UIRoot.enter_requested → main.gd → GameStore.set_phase → phase_changed → UI/CameraRig`。T01 中“走进山谷”直接进入 LOOK 预览，T06/T12 接入正式流程后改为序章入口。T02 的规则以独立于场景树的 GDScript 实现，T06 由 GameStore 的 `dispatch()` 调用 `step()`，画面与 UI 读取结果。

`test_valley.glb` 用于验证本地模型导入，正式 `scene.glb` 和 `scene_contract.json` 在 T07 接入。空目录通过 `.gitkeep` 保留，后续在对应目录添加实现。

## 命令行验证

以下命令均在仓库根目录运行。`godot` 表示已安装的 Godot 4.7.2 可执行文件。如果未加入 PATH，可替换为可执行文件的完整路径。macOS 通常是 `/Applications/Godot.app/Contents/MacOS/Godot`，Windows 可以使用 `Godot_v4.7.2-stable_win64_console.exe`。

```sh
godot --version
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/smoke_test.gd
godot --path game
```

首次克隆后先导入再运行测试。测试加载真实主场景，检查中文文案、GLB 房屋与溪流节点、标题/预览切换、返回操作和镜头缩放边界。通过时输出 `PASS: Godot foundation smoke checks`，失败返回非零退出码。

在有图形桌面的环境运行下方命令，可同时生成标题与山谷的验收截图，保存到 `game/screenshots/`。

```sh
godot --path game --script res://tests/smoke_test.gd -- --screenshots
```

可检查资源打包，产物位于被 Git 忽略的 `build/`。

```sh
mkdir -p build
godot --headless --path game --export-pack Web ../build/upstream.pck
```

## 后续 Web 导出

在 Godot 的“编辑器 → 管理导出模板”中安装与引擎相同版本的模板，然后在“项目 → 导出”中选择已配置的 Web 预设。预设采用 Compatibility 和单线程模式。命令行导出如下。

```sh
mkdir -p build/web
godot --headless --path game --export-release Web ../build/web/index.html
python3 -m http.server 8080 --directory build/web
```

通过 `http://localhost:8080` 访问导出结果。浏览器导出验收、部署及离线包属于 T16，需按目标浏览器单独验证。[Godot Web 导出文档](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)

## Git 中的资源文件

提交 `.gd`、`.tscn`、`.tres`、`.gdshader`、`.uid`、素材和素材旁的 `.import` 文件。`.uid` 维护资源身份，`.import` 保存共享导入选项。`.godot/` 缓存、导出产物、日志和本地配置由 `.gitignore` 排除。队友拉取后由 Godot 自动重建缓存。[Godot 版本控制文档](https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html)

第三方库和素材来源记录在 [CREDITS.md](CREDITS.md)。当前字体使用系统宋体/黑体回退，正式字体子集及最终美术在后续任务接入。
