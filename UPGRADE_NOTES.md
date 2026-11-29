1. 3D 青山村实景开放漫游与走近 NPC 触发任务系统（scenes/world/qingshan_village.tscn）：连通村口古樟碑亭、龙坞库湾亲水茶寮、塔边菜市廊棚、竹坡王家小院、东坞竹岭步道口与新文化礼堂六大片区，支持第三/第一人称切换（C）、148x148 东方罗盘小地图、走近乡邻播放原声招呼并按 E 实景触发五章任务、按 M 展开全村舆图，水质随治理进度从 20（IV类浊水）实时演进至 100（I类镜明）。
2. 4K 超清写实数字高程地形舆图与 1024x1024 无缝江南 PBR 材质：升级 4434x2112 流域冬夏高程地图（含 96,365 株毛竹与马尾松树冠粒度）、3172x1984 勘测底图、14 张 2x 地标版画与 16 张无缝粉墙、黛瓦、青石、老杉木法线 PBR 贴图。
3. Blender 52 骨蒙皮精雕人物与零滑步解析 IK 步态：重制驻村调研员、阿茗婶、老陈、王康云、林知夏、沈伯等角色 GLB 模型与 512x512 肖像。
4. 六角色专属音色 38 条自然中文原声配音（assets/audio/vo/*.ogg）与 BGM 智能闪避播放器（src/audio/voice_line_player.gd）。
5. 验收测试：Godot 4.7.2 全量 11/11 自动化契约与实景漫游回归测试（含 task_link_test、fund_charter_test、qingshan_explore_test、village_hub_test、field_map_zoom_test 等）全部 PASS。
