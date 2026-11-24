# Upstream

玩法以 `docs/spec.md` 为准。用户已确认使用 Godot，引擎与目录以该文档开头的 Godot 修订说明和 `README.md` 为准。

- 项目入口为 `game/project.godot`，引擎版本记录在 `.godot-version`。使用标准版 Godot 与 GDScript。
- 模拟层 `game/src/sim/` 使用独立于场景树的 GDScript 逻辑。游戏规则和数值遵循规格，界面与场景通过 GameStore 接入。
- 地图与任务现场只通过自动加载 `TaskLink` 通信，接口与目录归属见 `docs/task-link.md`。每个任务独占 `game/tasks/<id>/`，做任务前先读 `game/tasks/AGENTS.md`，改动后运行 `game/tests/task_link_test.gd`。
- 界面文案来自内容表或 ink。第三方库和素材来源记录在根目录 `CREDITS.md`。
- `docs/design-content.md` 是用户提供的 Gemini 内容润色稿，人物与信物文案已接入。数值与范围差异记录在 `docs/spec.md` 开头。
- 本次基座对应 T01，并提供八户人物内容预览。后续任务与三人协作建议见 `README.md`，规格缺项见 `TODO.md`。
- 按 README 运行 Godot 的无窗口导入和测试，有画面改动时将截图放在 `game/screenshots/`。
- `.tscn`、`.tres`、`.gd`、`.uid` 和素材的 `.import` 配置进入 Git，`.godot/` 缓存由本机重建。
