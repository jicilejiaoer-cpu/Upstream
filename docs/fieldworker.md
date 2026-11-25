# 驻村员与三维任务运动

把 [Fieldworker 场景](../game/characters/fieldworker/fieldworker.tscn) 作为子节点放在任务入口。模型身高约 1.74 米，根节点位于鞋底，前方是 Godot 的 −Z。夹克、长裤、平底鞋和斜挎走访包随实例加载。王家、旧村和山谷步行使用同一份角色。[肩后镜头与近身交互](field-interaction.md)

![驻村员小跑的斜前方、侧面和右手近景](media/fieldworker-jog.webp)

## 接入场地

普通场景在第 1 物理层配置地板和墙体，将角色放在地板上。默认由角色读取项目的 WASD / 方向键和 Shift。相机旋转后设置角色的 `view_yaw`。位移、贴地、碰撞滑动、朝向和步频由角色处理。对话时调用 `stop()`，同时停用自动输入，恢复漫游时再启用。

有独立输入或程序地形的任务可以显式驱动角色。下面两种坐标均以世界空间的米为单位，`Vector2.y` 对应世界 Z。触屏摇杆保留输入幅度。

```gdscript
@onready var visitor: Fieldworker = $Fieldworker

func _ready() -> void:
	visitor.automatic_input = false
	visitor.use_heightfield(surface.floor_height, surface.can_step)
	visitor.route_finished.connect(_on_route_finished)

func _physics_process(delta: float) -> void:
	var keys := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	var direction := (keys + touch_axis).limit_length().rotated(-camera_yaw)
	visitor.advance(delta, direction, Input.is_key_pressed(KEY_SHIFT))

func visit(waypoints: PackedVector2Array) -> void:
	visitor.follow_path(waypoints)

func _on_route_finished(reached: bool) -> void:
	if reached:
		open_conversation()
```

调用方提供 `touch_axis`、`camera_yaw`、`surface` 和交谈逻辑。`floor_height(xz)` 返回脚下标高，`can_step(from_xz, to_xz)` 判断是否可走。实体碰撞场地可直接使用上面的输入代码并省略 `use_heightfield`。关卡可将 A* 或导航网格生成的路点传给 `follow_path`。到达报告 `true`，阻挡、停止或手动接管报告 `false`。用 `place(feet, yaw)` 恢复存档位置，用 `face_point(point)` 转向交互对象，用 `reduced_motion` 保留主动步态并减少待机动作。

## 美术与验证

[Blender 母版](../tools/qingshan/fieldworker/fieldworker.blend) 包含驻村员网格、衣物、包、骨骼、内嵌纹理和待机动作。运动导出器按同一绑定烘焙 `walk`、`jog`。走路和小跑切换时继承步相，播放速度取决于真实位移。小跑手型由各指骨的掌内弯曲、拇指在外和腕部朝向共同形成。

```sh
blender -b tools/qingshan/fieldworker/fieldworker.blend --python-exit-code 1 -P tools/qingshan/fieldworker/export.py
godot --headless --path game --editor --import
godot --headless --path game --script res://tests/fieldworker_test.gd
```
