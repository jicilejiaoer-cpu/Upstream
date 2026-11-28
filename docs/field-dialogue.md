# 国风沉浸式公共对话组件

公共无框水墨对话浮层位于 `game/components/field_dialogue/`，由队友的《国风沉浸式游戏对话组件》原稿抽离为 Godot 原生组件，可供所有三维与桌面走访任务直接复用。

## 视觉构成

- **底部水墨渐隐雾幕**（`dialogue_fog.gd`）：四段垂直渐隐墨雾，替代生硬的矩形黑框，画面与字幕自然衔接。
- **居中淡金说话人铭牌与菱形金线**（`speaker_rule.gd`）：淡金宋体字搭配渐隐金线及中心微光菱形；支持切换到极简字幕模式（`set_minimal_mode(true)`）。
- **居中宣纸字幕与逐字显字**：带深色电影级投影，响应 `EntryPreferences.reduced_motion`（减少动态时直接整句显示）。
- **右侧浮空羽化选项条**（`dialogue_choice.gd`）：左右羽化渐变墨带 + 顶部/底部淡金细线 + 菱形标（`◇` → 高亮发光 `◈`） + `[F]` 键帽 + 选中左移微动；内置轻柔悬停与古琴泛音确认音效（`dialogue_sound.gd`）。

## 在新现场接入

将 [dialogue_overlay.tscn](../game/components/field_dialogue/dialogue_overlay.tscn) 实例化到现场 `HUD` 的 `CanvasLayer` 内即可：

```gdscript
@onready var dialogue: FieldDialogueOverlay = %DialogueOverlay

func _ready() -> void:
	dialogue.choice_selected.connect(_on_dialogue_choice)
	dialogue.advance_requested.connect(_on_dialogue_advance)

func _show_farmer() -> void:
	dialogue.show_beat(
		"老茶农 · 捧着白瓷茶杯",
		"山泉不骗人，顺着东边石阶到北溪入库口瞧瞧吧。",
		[
			{"id": "go_inlet", "label": "前往北溪入库口"},
			{"id": "back_roam", "label": "退开继续漫步"},
		],
		{"hint": "可用 W/S 或方向键切换选项，按 F 或点击确认。"}
	)
```

### 常用接口

| 方法 / 信号 | 说明 |
| --- | --- |
| `show_beat(speaker, text, choices := [], options := {})` | 显示一轮对话与右侧浮空选项。选项项支持 `id`、`label`、`disabled`、`accent`、`key`（默认 `"F"`）；`options` 支持 `hint`、`instant`、`minimal`、`show_continue`、`continue_label`、`choices_bottom`、`capture_confirm_keys`（桌面/长按交互场景可设为 `false` 以避免抢占 `Enter`/`Space`）。 |
| `hide_dialogue()` | 关闭对话浮层并清空选项。 |
| `set_minimal_mode(enabled)` | 切换燕云式（带铭牌与金线）与黑神话式（极简纯字幕）。 |
| `set_choices_bottom_margin(px)` | 调整右侧选项条距底边距离，避免遮挡桌面道具。 |
| `choice_selected(choice_id)` | 玩家点击或按 `F`/`Enter`/`Space` 确认某个选项时触发。 |
| `advance_requested()` | 无选项时玩家点击字幕或按 `F`/`Enter`/`Space` 继续时触发。 |

## 回归验证

```sh
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/field_dialogue_test.gd
```
