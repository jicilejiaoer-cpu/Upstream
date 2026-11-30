# 任务包 · 代理工作规则（多 AI 并行统一基座版）

本目录的每个子目录是一个独立任务包。地图和各任务由多名 AI / 开发者并行开发，为了让所有分支可以按任意顺序合并且视觉、交互、3D 品质完全一致，**严禁私自重造公共 UI、对话、镜头或人偶基座**。

动手前必读三份文档：
1. 本规则 + [任务启动样板 `docs/task-starter-kit.md`](../../docs/task-starter-kit.md)（可直接复制最小场景/脚本/规则/测试模板）
2. [村图坐标分配与 `cue` 词汇表 `docs/cue-and-map-registry.md`](../../docs/cue-and-map-registry.md)（查清自己的 `map_pin.point`、`reveal_after` 与标准 `tx.cue()` 名）
3. [通信开发手册 `docs/task-link.md`](../../docs/task-link.md)（`TaskLink` v2 完整契约）

> `docs/map-task-api.md`、`map-integration.md`、`map-development.md` 是旧版 v1 接口，不要照着做，尤其不要在 `game/scenes/map_tasks/` 建场景或继承 `map_task_shell.gd`。

---

## 一、可以改和不可以改

- **可以改**：自己任务的 `game/tasks/<id>/`，清单 `scene` 指向的场景及其脚本和素材，`game/tests/<id>_test.gd`，`game/screenshots/<id>*.png`。
- **不可以改**：`game/src/link/`、`game/src/sim/`、`game/src/store/`、`game/src/ui/village_hub.gd`、`game/src/ui/field_*.gd`、`game/components/`（除非受命升级公共组件）、`game/project.godot`、`game/export_presets.cfg`、别的任务目录。
- 完成任务必须改上面这些共享文件时，停下来向用户说明需要什么接口，不要自行修改。

---

## 二、硬性契约规则

1. 现场脚本与外界的往来只有 `TaskLink.entry()`、`TaskLink.submit()`、`TaskLink.remember()`、`TaskLink.leave()`。可以读 `GameStore.content` 的内容表和 `EntryPreferences`。
2. 现场脚本里不出现 `OldVisit`、`GameStore` 名字带 `map` 的方法、`village_hub`、`field_*`、`chapter_map` 界面的路径。
3. 一个任务一个现场场景。不调用 `change_scene_to_file`、`change_scene_to_packed`、`reload_current_scene`。现场内部换景用显示和隐藏子节点，离开只用 `TaskLink.leave()`。
4. 养成数值只在 `rules.gd` 的 `apply()` 里通过 `tx` 改。现场不计算也不保存数值。
5. `rules.gd` 不读写别的任务的记录，里面不出现别的任务的 ID。先后次序写进清单的 `requires`。现场判断某个动作能不能做，只看 `"动作名" in entry.available`。现场确实要向玩家说明「还差哪件事」时，可以读 `entry.done["对方任务ID"]`，这是现场脚本里唯一允许出现别的任务 ID 的地方。
6. 目录名等于清单的 `id`。`INITIAL_RECORD` 含 `done = false`，字段只用布尔、整数、文本。
7. 已发布的记录字段和动作名不改名、不删除，旧存档靠它们读回。新增字段给出初值即可。
8. 界面文案放在清单或自己的内容表里，由脚本读取。
9. GDScript 用**制表符缩进**。新脚本和素材必须带上 Godot `--import` 生成的 `.uid` 和 `.import`。

---

## 三、强制复用的公共组件栈（禁止重复造轮子）

所有新任务（04–13 及后续）必须统一组装以下公共组件，严禁在各自任务里重画对话框、右上角返回按钮、读数条、手记抽屉、长按盖印条或重写 WASD/AStar 漫游器：

| 层级 | 必须使用的公共组件 | 路径 / 类名 | 严禁的私造做法 |
| --- | --- | --- | --- |
| **主题样式** | 青山古籍主题 | `res://components/field_visit/task_theme.tres`（含 `MeterStrip`/`SealDock`/`SealButton`/`PaperTab`） | 严禁每任务手写 150 行 `StyleBoxFlat` |
| **水墨对话** | `FieldDialogueOverlay` | `res://components/field_dialogue/dialogue_overlay.tscn` | 严禁再造底部圆角面板或自定义选项按钮 |
| **右上角按钮** | `FieldTopRightActions`（A1 书本手记 + 折页村图） | `res://components/field_visit/top_right_actions.tscn` | 严禁单独放 `%Back` 按钮或换位置/样式 |
| **左上角读数** | `FieldMeterStrip`（紧贴地标条 `(34, 106)`） | `res://components/field_visit/meter_strip.tscn` | 严禁自造不同色值的读数条或改档位文案 |
| **右上角手记** | `FieldJournalDrawer`（自动绑定 `FieldTopRightActions`） | `res://components/field_visit/journal_drawer.tscn` | 严禁自建不统一的悬浮清单框 |
| **长按盖印** | `FieldHoldSealDock`（鼠/触/空格，失焦安全取消） | `res://components/field_visit/hold_seal_dock.tscn` | 严禁重造长按按钮或与对话选项区重叠 |
| **地点与互动提示** | `FieldInteractionHUD` + `FieldInteractionPoint` | `res://components/field_visit/interaction_hud.tscn` | 详见[走访组件](../../docs/field-interaction.md) |
| **可操控驻村员** | `Fieldworker` | `res://characters/fieldworker/fieldworker.tscn` | 详见[驻村员文档](../../docs/fieldworker.md) |
| **3D 漫游/特写控制** | `FieldRoamController`（WASD+触屏+AStar+绕轨+窄窗拉远+世界标签） | `res://components/field_visit/roam_controller.gd` | 严禁在任务脚本里复制 400 行相机与寻路代码 |
| **NPC 骨骼驱动** | `FieldNpcRig`（NLA 平滑淡入 + `reduced_motion` 静止帧） | `res://components/field_visit/npc_rig.gd` | 严禁直接对骨骼硬编码摆动或忽略 `reduced_motion` |
| **音效标准** | `FieldAudio`（环境音 `-16 dB` / 音效 `-5 dB` / 无头静默） | `res://components/field_visit/field_audio.gd` | 严禁重复拷贝 `winter_bamboo.wav` / `turn_sheet.wav` / `registry_stamp.wav` |
| **材质与进度环** | `FieldPropKit`（青山共享 PBR + 哑光宣纸 + 3D 环） | `res://components/field_visit/field_prop_kit.gd` | 严禁把 `sky.webp`/`plaster.webp`/`roof.webp`/`timber.webp`/`stoneBlock.webp` 复制进任务目录 |
| **光影环境预设** | 3 套 `gl_compatibility` 安全环境（`tonemap_mode = 0`） | `res://components/field_env/env_{daylight_spring,rainy_night,summer_dusk}.tscn` | 严禁开启 ACES/Filmic 导致 WebGL2 泛白过曝 |

> **按键冲突铁律**：当 `FieldHoldSealDock` 处于可见且允许长按状态时，调用 `dialogue.show_beat(..., {"capture_confirm_keys": false})`，防止 `Space`/`Enter` 长按盖印时误触发对话确认。

---

## 四、清单 `task.json` 与村图 `map_pin`

```json
{
  "id": "shanshui_ledger",
  "order": 4,
  "scene": "shanshui_ledger.tscn",
  "sites": ["hall"],
  "rules": "rules.gd",
  "requires": {
    "approve": ["chen_accounts", "reservoir_sample", "fund_charter"]
  },
  "map_pin": {
    "point": [1540, 1490],
    "reveal_after": ["chen_accounts", "reservoir_sample", "fund_charter"],
    "avatar": "assets/zhuren_avatar.webp",
    "title": "善水第一笔公账",
    "subtitle": "筹码 · 文化礼堂 · 信托启动",
    "who": "村委主任",
    "place": "村委旁旧文化礼堂",
    "summary": "三项前置凭据齐备，走进旧礼堂核对首笔 33 万慈善信托公账。",
    "objectives": [
      {"key": "checked", "text": "核验核算账页、水样报告与王家首印"},
      {"key": "done", "text": "长按加盖公账启封印，到账善水启动筹码"}
    ],
    "enter_label": "前往礼堂",
    "resume_label": "继续查账",
    "revisit_label": "回看公账"
  },
  "fixtures": {
    "ready": {
      "warmth": 35,
      "tasks": {
        "chen_accounts": {"compensation": true, "work_note": true, "done": true},
        "reservoir_sample": {"sampled": true, "spot": "LW-N1", "done": true},
        "fund_charter": {"pledged": true, "done": true}
      }
    }
  }
}
```

- `point` 和 `reveal_after` **必须直接取自** [村图坐标分配表](../../docs/cue-and-map-registry.md)，严禁拍脑袋填坐标（`task_link_test.gd` 会自动校验图钉与地标/其他图钉是否重叠）。
- **第二、三、终幕任务必须填写 `reveal_after`**（必要时叠加 `"reveal_on_spring": true`），避免开局村图出现后期人物图钉。
- `map_pin.avatar` 须为 320×320 圆形宣纸墨框 `.webp`（由 `tools/qingshan/common/portrait_badge.py` 生成，尺寸上限 512×512）。
- 仅三个旧任务保留二维图集兼容字段（`pin`/`place`/`name`/`brief`/`result`/`track`/`art`/`advice`），新任务不需要这些旧字段；若需在手记留档信物，请按 [cue-and-map-registry.md](../../docs/cue-and-map-registry.md) 第四节填写 `keepsake`。

---

三维驻点在任务清单用 `exploration_station` 唯一登记。选玩任务还须填写 `optional: true`。沙盘的拨款和消费使用本任务的记录字段，善水启动资金统一经主线公账入账。

## 五、规则 `rules.gd` 与数值红线

```gdscript
extends RefCounted

const Settlement = preload("res://src/sim/map_settlement.gd")
const INITIAL_RECORD := {"checked": false, "done": false}


static func available(state: Dictionary) -> Array:
	var task: Dictionary = state["tasks"]["shanshui_ledger"]
	if task["done"]:
		return []
	return ["approve"] if task["checked"] else ["check"]


static func apply(tx: Settlement, op: String) -> void:
	if op == "check":
		tx.mark("checked")
		return
	tx.mark("done")
	tx.add_progress("tokens", 33)
	if int(tx.state.get("warmth", -1)) >= 0:
		tx.add_progress("warmth", 4)
	tx.cue("shanshui_funded", {"tokens": 33})
```

| `tx` | 用途与红线 |
| --- | --- |
| `tx.args` | `submit` 传来的参数字典。 |
| `tx.mark(key)` | 本任务的布尔字段置真。 |
| `tx.note(key, value)` | 写本任务的整数或文本字段，类型须与初值一致。 |
| `tx.add_progress(key, delta)` / `tx.set_progress(key, value)` | `clarity`、`warmth` 限 `0–100`；`tokens`、`nextRebate` 不为负；`vetoes` 限 `0–2`。越界则整笔作废。**⚠️ `warmth == -1` 陷阱**：尚未建立烟火时（`warmth == -1`）调用 `add_progress("warmth", +N)` 会整笔作废！所有增量改烟火的任务须先在 `requires` 中前置 `chen_accounts` 或判 `int(tx.state.get("warmth", -1)) >= 0`。 |
| `tx.open_spring()` / `tx.set_node_level(level)` | 开春、春季节点升级。`spring` 只能用 `open_spring()` 打开。 |
| `tx.cue(name, data := {})` | 上报一次性地图演出，不改存档。**必须使用** [标准 `cue` 词汇表](../../docs/cue-and-map-registry.md) 的英文过去式蛇形短语。 |
| `tx.state` | 结算中的只读状态；直接写入会让整笔作废。 |

---

## 六、3D 美术、Blender 公共管线与 Web 体积/字体预算

1. **人形 NPC 严禁手拼几何体**：一律通过 `tools/qingshan/common/npc_builder.py` 从 `assets/makehuman_source/` 的 48 骨骼 MakeHuman `hm08` 底模派生（支持 `male_work` / `male_elder` / `female_young`、改衣裤发色、自动烘焙站姿/坐姿 NLA 骨骼动画，并同步渲染 `320×320` 圆形水墨头像 `.webp`）。
2. **山地与毛竹林**：使用 `tools/qingshan/common/botany.py` 的 `add_heightfield()`（内置 `g2b` 绕序保护，确保 Godot 中法线恒朝 `+Y`）与 `FoliageBatch` 写实毛竹林。
3. **体积与 WebGL2 预算**（导出目标为 `gl_compatibility` 浏览器包）：
   - 单个 NPC `.glb` ≤ **4 MB**；单个任务场景 `.glb` ≤ **12 MB**。
   - 任务内贴图统一使用 `.webp`，边长 ≤ **1024 px**；头像徽章 `320×320 .webp`。
   - 共享纹理（`plaster`/`roof`/`brick`/`stoneBlock`/`timber`/`footpath`/`sky` 等）一律通过 `FieldPropKit.qingshan_pbr()` 引用 `res://assets/textures/qingshan/`，**严禁复制进任务目录**（契约测试会直接报错）。
   - 不使用 `OmniLight3D` 阴影（仅主方向光开软阴影）和后处理 Glow/SSAO/SSR。
4. **Web 字体子集检查**：`game/assets/fonts/village_print.otf` 为浏览器端 CJK 兜底字体。写完任务文案后**务必运行**：
   ```sh
   python3 tools/qingshan/common/check_web_font.py
   ```
   确认新增对白、选项、手记、按钮中没有缺字（如出现缺字，先协调重打子集或调整生僻用字）。

---

## 七、提交前必跑的 10 项验证门禁

本机无 `godot` 命令时，使用 `$HOME/Library/Caches/Upstream/godot-4.7.2/Godot.app/Contents/MacOS/Godot`。从仓库根目录运行：

```sh
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/task_link_test.gd
godot --headless --path game --script res://tests/task_kit_test.gd
godot --headless --path game --script res://tests/<id>_test.gd
godot --headless --path game --script res://tests/village_hub_test.gd
python3 tools/qingshan/common/check_web_font.py
```

每个新任务必须自带 `game/tests/<id>_test.gd`（模板见 [task-starter-kit.md](../../docs/task-starter-kit.md)），覆盖以下 10 项检查：
1. `fresh` 进场零报错，默认机位与 `FieldMeterStrip` / `FieldTopRightActions` 正常显示；
2. 完整流程推进并逐一 `submit()`，验证 `TaskLink.snapshot()` 数值与 `done == true` 落盘；
3. 前置未满足时（如有 `requires`）关键动作被阻拦，且界面文案清晰提示缺哪件事；
4. 所有 `fixtures` 预设（含 `partial`、`done` 回访态）重新进场画面恢复准确；
5. 点击右上角手记图标可展开/收起 `FieldJournalDrawer`；
6. 若有长按动作，验证中途松手取消、窗口失焦取消、完整长按成功；
7. 窗口切至 `960×600` 窄屏与 `1280×800` 标准屏均无 HUD 遮挡或出界；
8. `EntryPreferences.reduced_motion = true` 下对白秒显、NPC 静止帧稳定、无卡死动画；
9. 点击右上角村图图标通过 `TaskLink.leave()` 干净返回村图且不留残留存档；
10. 有 3D 或 UI 画面改动时，在 `game/screenshots/` 留存真实渲染截图并目视验收。

---

## 八、改地图一侧时

村图脚本是 `game/src/ui/village_hub.gd` 和 `field_*.gd`。它们只通过 `TaskLink` 的 `tasks_at`、`map_pins`、`resources`、`begin`、`end`、`take_return`、`snapshot`、`display_snapshot`、`next_feedback`、`acknowledge` 和两个信号与任务往来，不写任何任务场景的路径和任务 ID，也不出现 `res://tasks/`。变化到画面的对应关系只写在 `village_hub.gd` 的 `_react(event)` 里。改动后加跑 `field_arrival_test.gd` 和 `village_hub_test.gd`。
