# 老陈账桌

在塔边市场把两张纸帖分别放进林地栏和用工栏。场景内的桌、账本、纸帖、算盘、老陈和缺口柴刀均为 Godot 原生三维几何；纸帖可以拖放，也可以先点选纸帖再点账栏。放错栏保留选择，移到桌外松手则放回原位。键盘使用 1 / 2 选纸、左右键选栏、Enter 贴入；Esc 先取消选择，再返回。

## 接入与存档

清单登记 `chen_accounts.tscn`，地点为 `market`，保留既有默认入口顺序。地图查询 TaskLink 即能发现该场景；具体的多任务入口由地图侧维护。独立演练也可直接进入现场。

仅通过 `TaskLink.entry/submit/remember/leave` 往来。保留既有 `rules.gd`，数值不在现场计算。两张纸分别提交 `compensation`、`work_note`，任意次序均可；完成时烟火记为 35，水质和筹码保持原值。只有提交成功才播放算盘与递刀动画。已完成回访直接显示结果，不重播结算。减少动态效果设置会关闭递刀和算珠动画。

页面文字在 `text.json`，正文区分林地保底与人工除草工钱。初访、两种单帖状态、完成状态均从真实记录恢复，不另存 UI 进度。

## 验证

Godot 4.7.2 标准版，在仓库根目录执行：

```sh
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/task_link_test.gd
godot --headless --path game --script res://tests/chen_accounts_test.gd
godot --path game --script res://tests/chen_accounts_test.gd -- --screenshots
godot --path game --script res://tests/task_preview.gd -- chen_accounts fresh
godot --path game --script res://tests/task_preview.gd -- chen_accounts partial
godot --path game --script res://tests/task_preview.gd -- chen_accounts partial_work
godot --path game --script res://tests/task_preview.gd -- chen_accounts done
```

自动测试使用临时存档；覆盖点选、鼠标拖放、模拟触屏输入、键盘、两种先后顺序、误投、桌外释放、失焦、中断后从磁盘重读、完成后重复点击和回访、非零资金/水质以及写盘失败。触屏以 Godot 输入事件测试，尚未在实体触摸屏上验证。截图保存在 `game/screenshots/chen_accounts_{fresh,partial,done}.png`。

## 素材出处

- `wood.webp` 原样复用本仓库 `game/assets/textures/qingshan/timber.webp`，来源和使用范围沿用根目录 `CREDITS.md` 的青山村模型与旧木桌说明。
- `paper.webp` 原样复用本仓库 `game/assets/field_desk/panorama/rag_paper.webp`，为本项目纸面素材。
- 中文字体沿用 `game/assets/fonts/village_print.otf` 及其 SIL OFL 许可。
- 场景和人物为本任务用 GDScript 制作的简化三维模型；不是参考插画的写实人物复刻。
- `abacus.wav` 为本任务合成的短促木珠敲击声，无外部音频素材。
