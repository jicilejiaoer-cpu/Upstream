# 第三方与素材来源

| 项目 | 版本或文件 | 来源与授权 | 用途 |
| --- | --- | --- | --- |
| Godot Engine | 4.7.2 stable，标准版 | [Godot](https://godotengine.org/)，MIT；引擎完整许可见 [License](https://godotengine.org/license/) | 编辑器、运行时、渲染、UI、音频与资源导入 |
| Three.js GLTFExporter | 0.187.0，仅用于离线生成测试资产 | [Three.js](https://github.com/mrdoob/three.js)，MIT | 基座制作期间将程序化几何导出为 GLB |
| 测试山谷 | `game/assets/models/test_valley.glb` | 本仓库搭建时以几何体生成，无外部模型或纹理 | 验证 GLB 导入与镜头，不包含真实村民或可识别房屋 |
| 系统中文字体 | 本机可用的宋体与黑体回退 | 使用系统字体接口，仓库未分发字体文件 | 当前标题和正文 |

测试 GLB 的几何与配色为基座占位素材。正式美术、CC0 素材、字体子集、音频和剧情插件接入时，在此追加文件路径、作者、来源链接与许可。

人物与信物草稿取自用户提供的 Gemini 润色设计稿，原文见 `docs/design-content.md`。人物为虚构设定，外部报道链接尚需按规格核对后进入正式真实档案。


## 青山村三维走访

村落由用户提供的《青山村三维全景》及其可编辑场景迁移。下列数据归属与许可沿用原稿「关于这片地景」中的记录。Godot 版本重新组织了网格、以距离分级的民居和植被，改编了地表、天空、水面和照明。下列来源适用于 `game/assets/models/qingshan/`、`game/assets/textures/qingshan/` 及 `game/data/qingshan_*.json`。

| 素材 | 原稿记录的来源与使用范围 |
| --- | --- |
| 地形高程 | SRTM，经 [Mapzen Terrain Tiles](https://registry.opendata.aws/terrain-tiles/) 提供。 |
| 山地和谷地底色 | EOX IT Services GmbH 的 Sentinel-2 cloudless，含已处理的 Copernicus Sentinel 2024 数据。原稿经过调色与地表重绘，迁移版叠加近景地表纹理。[EOX](https://s2maps.eu/) · [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/) |
| 道路、溪流和水库边界 | © OpenStreetMap 贡献者，ODbL。[OpenStreetMap 版权说明](https://www.openstreetmap.org/copyright) |
| 民居轮廓与估算高度 | Zhu 等，GlobalBuildingAtlas（2025），本区原稿采用慕尼黑工业大学提取数据，CC BY-NC 4.0。场景也包含依据参考资料补建的房屋。公共建筑点位参考百度地图。[数据集](https://doi.org/10.14459/2025mp1782307) · [Source Cooperative 分发版](https://source.coop/tge-labs/globalbuildingatlas-lod1) |
| 天空 | Greg Zaal、Jarod Guest，Kloofendal 48d Partly Cloudy (Pure Sky)，CC0。水库岸线倒影由本项目在 Godot 村落内采集。[Poly Haven](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) |
| 建筑、材质、近景植被与工具 | 村落公共建筑、民居、栈道与物件复用原稿的程序化几何。粉墙、瓦面、门窗与枝叶等纹理由原稿使用 ImageGen 参考本地场景生成。离线转换使用原稿自带的 Three.js r170，MIT。[Three.js](https://github.com/mrdoob/three.js/tree/r170) |
| 实景对照与立面参考 | 原稿内的中国网艺术中国、融设计图书馆、大自然保护协会 TNC、埃及中国周报等来源。照片的逐图标题、发布方与链接随 `qingshan_sites.json` 保存，可在游戏的「实景对照」查看。融设计图书馆和访客中心的立面材质来自原稿对应建筑参考。[融设计图书馆](https://www.ronglibrary.com/zh/urban-rural/work/RongDesignLibrary) · [青山访客中心](https://www.ronglibrary.com/zh/urban-rural/work/QingshanVillageVisitorCenter) |

原图库按内部调研资料整理。公开发布照片或用于商业版本前，应另行核对摄影与建筑作品授权，以及底图和建筑数据的非商业使用条款。八户人物与具体建筑的对应关系为游戏创作设定。
