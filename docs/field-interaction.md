# 3D 走访交互与第三人称驻村员

走近可操作的人、地点或家门，画面会显示一个目标标记，屏幕下方出现动作提示。按 E 或点提示即可操作。旧村七处旧址可察看地点说明，王家院落的交互点接入任务已有的走访流程，山谷八户的门口接入原有入户流程。山谷步行入户后选择告辞，会回到入户前的位置、朝向与镜头距离。按 P 仍可查看实景照片。[旧村](../game/screenshots/field_interaction_old_village.png) · [山谷](../game/screenshots/field_interaction_valley.png)

## 在新现场接入

| Godot 场景 | 使用方式 |
| --- | --- |
| [驻村员](../game/characters/fieldworker/fieldworker.tscn) | 有自己的运镜或程序地形时，单独放置角色。脚底是原点，朝前是 −Z。可调用 `use_heightfield()`、`place()` 和 `advance()`。 |
| [带肩后镜头的角色](../game/components/field_visit/third_person.tscn) | 放在有物理地面的出生点。共享角色支持 WASD、方向键和 Shift，右键拖动环顾，滚轮调节距离，触屏左右两侧分别控制行走与环顾。宿主可用 `set_input_enabled()` 暂停或恢复操作。 |
| [交互点](../game/components/field_visit/interaction_point.tscn) | 将标记放在可见物体上，设置 `action_id` 和范围 `reach`（米）。`approach_offset` 是从标记到可站立位置的局部偏移。`enabled` 控制此阶段能否操作。 |
| [交互界面](../game/components/field_visit/interaction_hud.tscn) | 放入 CanvasLayer。传入角色、目标父节点、动作文案、区域和地名。界面选择镜头内、范围内最近的可用目标，通过信号交给现场处理。固定镜头的桌面场景可以单独使用[地点条](../game/components/field_visit/location_tag.tscn)。 |
| [右上角图标栏](../game/components/field_visit/top_right_actions.tscn) | 放入 CanvasLayer，统一提供方案 A1 的无框悬浮图标按钮：缩小版《上游》布面手记 Logo（`手记`／`收起`，切换模式）与三折水墨舆图图标（`村图`）。连接 `journal_toggled(open)` 和 `map_requested` 即可，支持通过 `set_map_back_text(entry.back)` 同步提示文案、通过 `show_journal` 按需隐藏手记按钮。单个图标按钮可单独复用 `FieldHudIconButton`（`hud_icon_button.gd`）。 |
| [NPC 骨骼表演控制器](../game/components/field_visit/npc_rig.gd) | `FieldNpcRig`（`class_name`）。驱动所有 48 骨 MakeHuman `hm08` NPC GLB（王康云、村民代表、老茶农、老陈等）的 Blender NLA 姿态切换、平滑交叉淡化、相位偏移与 `EntryPreferences.reduced_motion` 静止姿态。 |

```gdscript
func _ready() -> void:
	hud.bind_scene(rig.actor, $Targets, copy.actions, copy.region, copy.place)
	hud.interaction_requested.connect(_on_interaction_requested)
	top_actions.set_map_back_text(String(entry.get("back", "")))
	top_actions.journal_toggled.connect(_on_journal_toggled)
	top_actions.map_requested.connect(TaskLink.leave)

func set_roaming(active: bool) -> void:
	rig.set_input_enabled(active)
	hud.set_active(active)
```

动作名称从现场内容表传入。`interaction_requested(action_id)` 可连接任务现有的查看、交谈或操作入口。每个正式任务仍通过 TaskLink 读写进度。[王家接入](../game/tasks/fund_charter/fund_charter.gd) · [山谷门口坐标与朝向](../game/data/household_entrances.json)

## 编辑角色

在 Blender 打开驻村员母版修改服装、骨架和纹理。项目导出器生成带待机、步行与小跑的 GLB，各现场引用同一份 Godot 角色。[Blender 母版](../tools/qingshan/fieldworker/fieldworker.blend) · [导出方式与角色接口](fieldworker.md)

从仓库根目录可运行走访回归，在有图形显示的环境中加 `-- --screenshots` 会保存正式场景实机图。

```sh
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/field_interaction_test.gd
```
