# 第一章美术放置位置

| 你们要放的图 | 仓库目录 | 命名示例 |
| --- | --- | --- |
| 三人共用的 UI 图标 | [game/assets/chapter_map/icons/](../game/assets/chapter_map/icons/) | `water_turbid.png`、`lantern_warm.png`、`celadon_token.png`、`seal_stamp.png` |
| 游戏里直接显示的场景底图 | [game/assets/chapter_map/scenes/](../game/assets/chapter_map/scenes/) | `market.png`（公告栏）、`reservoir.png`（茶棚）、`wang.png`（王家）、`camphor.png`（樟树） |
| 三人对照画风的参考图 | [docs/images/第一章风格基准/](images/第一章风格基准/) | 可命名为 `01-场景基准.png`、`02-人物器物基准.png`。三份任务清单均指向此目录。 |

二维主地图固定取 `game/assets/chapter_map/atlas/` 内的三张原版 PNG。默认水墨，彩铅和青绿可切换。上表的场景底图供走访手记和点内现场使用。三人可从同一份原图或樟树立约图取色。[原图与校验值](../game/data/chapter_atlas.json) · [彩铅原图](../game/assets/chapter_map/atlas/sketch.png) · [樟树立约](images/序幕/06-樟树立约.webp)

## 能自动显示的文件名

每件资源单独一张，运行时可读取同名 PNG 或 WebP，二者同时存在时优先 PNG。图标使用透明底，场景使用横幅。Godot 完成导入后重新进入地图即可看效果。

| 显示位置 | 文件名，不含扩展名 |
| --- | --- |
| 顶栏水滴仪，按浊水、微清、澄碧、镜明顺序 | `water_turbid`、`water_clearing`、`water_celadon`、`water_mirror` |
| 顶栏灯笼，按冷灶、暖灯、喧市、归乡顺序 | `lantern_cold`、`lantern_warm`、`lantern_bustling`、`lantern_home` |
| 底栏筹码、底线印 | `celadon_token`、`seal_stamp` |
| 三张入口手记的现场图 | `market`、`reservoir`、`wang` |
| 春季节点手记 | `site_bamboo`、`site_school`、`site_workshop`、`site_tea_house` |

`camphor` 是 C 的场内换景，C 在落印段引用它。图还没放齐时，手记照常显示正文，顶部显示阶梯名、底部用实心和空心圆显示筹码。每人特有的动作、道具与差分放 `game/assets/map_tasks/<本人的任务ID>/`。需要扩图时可按主题取用提示词。[单件主体提示词](art-prompts.md)
