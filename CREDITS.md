# 第三方与素材来源

| 项目 | 版本或文件 | 来源与授权 | 用途 |
| --- | --- | --- | --- |
| Godot Engine | 4.7.2 stable，标准版 | [Godot](https://godotengine.org/)，MIT；引擎完整许可见 [License](https://godotengine.org/license/) | 编辑器、运行时、渲染、UI、音频与资源导入 |
| Three.js GLTFExporter | 0.187.0，仅用于离线生成测试资产 | [Three.js](https://github.com/mrdoob/three.js)，MIT | 基座制作期间将程序化几何导出为 GLB |
| 测试山谷 | `game/assets/models/test_valley.glb` | 本仓库搭建时以几何体生成，无外部模型或纹理 | 验证 GLB 导入与镜头，不包含真实村民或可识别房屋 |
| 系统中文字体 | 本机可用的宋体与黑体回退 | 使用系统字体接口，仓库未分发字体文件 | 桌面端标题和正文 |

测试 GLB 的几何与配色为基座占位素材。正式美术、CC0 素材、字体子集、音频和剧情插件接入时，在此追加文件路径、作者、来源链接与许可。

人物与信物草稿取自用户提供的 Gemini 润色设计稿，原文见 `docs/design-content.md`。人物为虚构设定，外部报道链接尚需按规格核对后进入正式真实档案。

## 走访任务的主人公

共享驻村员使用 MakeHuman Community 的 hm08 人体、官方服饰、发型、肤色和 MPFB 的体型及权重素材，均按 CC0 发布。项目制作帆布走访包、布料配色、绑定、步行和小跑动作。可编辑的 Blender 场景包含蒙皮与纹理。[角色工程](tools/qingshan/fieldworker/) · [MakeHuman 许可](https://www.makehumancommunity.org/about/license.html) · [CC0 素材包](https://download.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) · [MPFB](https://github.com/makehumancommunity/mpfb2)

## 第一章二维主地图

第一章二维主地图使用用户指定的《青山村 · 旅行图集》。水墨、彩铅手绘和青绿山水三张 4224 × 2140 PNG 按原文件保存，原图保有制图署名。地标标签、建筑和右栏热区来自同版 `map-points.js`。原站制图说明记录了美国地质调查局 SRTM 地形与 OpenStreetMap 数据来源。任务和养成反馈由游戏另层绘制。村志内页的山水插图截取自该图集水墨版的龙坞水库一带。[原站](https://zhaozhaoyue.top/qingshan/chatgpt/) · [制图说明](https://zhaozhaoyue.top/qingshan/chatgpt/制图说明.md) · [本地文件名与校验值](game/data/chapter_atlas.json)

## 溪口赶集

溪口岔路和四类来客是本项目使用内置 ImageGen 创作的游戏插画。Godot 将人物的正面、背面姿态放入现场，绘制行走、落叶、白鹭和水纹。收摊锣声由项目的 GDScript 音源合成。

- 场景原画保存在 [creek-market.webp](game/assets/textures/qingshan/creek-market.webp)。
- 透明人物图集保存在 [market-visitors.webp](game/assets/textures/qingshan/market-visitors.webp)。

<details>
<summary>两张原画的生成提示词</summary>

**溪口岔路**

> Use case: stylized-concept. A single landscape 16:10 background plate for a playable hand-painted Chinese village management game, no interface, text or characters. Fixed three-quarter overhead view of a fork in the village footpath at Qingshan in Jiangnan. At left a glowing ochre bamboo craft shelter with indigo awning, stacked woven baskets, trestle tables and yellow cloth, its open forecourt at 24% across and 53% down. Upper right a short market street, whitewashed houses, charcoal tile roofs, persimmon-red striped market awnings, a produce cart, open forecourt at 72% across and 45% down. A clear jade stream on the far right falls diagonally toward lower right; an old timber return footbridge crosses it at 84% across and 70% down. Broad warm pale stone and packed-earth clearing in the lower middle at 48% across and 69% down, connected unobstructed walkable paths to both venues and bridge. The people will be drawn by the game, leave all paths empty. Early autumn, long painterly honey light with cool shadow masses, bamboo canopy framing the outer corners, small richly observed details, dry gouache, fine lively sepia ink contours, tactile pigment grain, clean elegant silhouette design, flat blocks of color. A beautifully art-directed indie management game environment with an elevated map-like composition. Whole image full bleed, no border, no typography, no human figures, no UI or markers.

**四位来客**

> Use case: stylized-concept. Production sprite atlas for a small painted Chinese village management game. A wide 3:2 canvas on a TRULY TRANSPARENT background containing EIGHT separate full-body figures on a rigid grid, four columns and two rows. One figure strictly centered in each equal cell, generous completely transparent margin between every figure, entire silhouette from head to shoes visible, no ground or shadows. Columns are the same four present-day Chinese visitors: column 1 a cheerful black-haired adult woman in an indigo work jacket and mustard skirt holding a small bamboo market basket; column 2 a young Chinese hiker in a moss-green jacket, sunhat, brown trousers, vermilion rucksack; column 3 a Chinese design student in an ochre coat with sketchbook, dark blue pants and short black hair; column 4 a child with two short dark pigtails, terracotta-red short coat and blue trousers. Top row three-quarter front view angled slightly toward the viewer's left in a standing or walking pose. Bottom row three-quarter REAR view of exactly the same four outfits, slightly walking away with legs parted. Faces simple but expressive and warm. Cohesive hand-painted dry gouache and fine lively dark sepia contours, clean slightly chunky silhouette, pleasing 3.8-head-tall figure proportions for legibility, matte pigment, warm daylight and cool undershadows. Camera slightly elevated looking down to suit a three-quarter village street adventure game. Draw at equally consistent scale (child shorter), feet aligned at same baseline in each row, keep each body inside its own grid cell, empty transparent background, no ground, no cast shadows, no titles, no words, no grid lines, no labels, no framing.

</details>


## 青山村交互导览

导览的三款山水底图和地标小像由项目使用 ImageGen 绘制。SRTM 高程由美国地质调查局提供，经 Mapzen Terrain Tiles 分发。GeoJSON 中的游线和地图中相应的地理要素参考 OpenStreetMap。外部实景照片与文字史料按地标附来源链接。[制图说明与逐项参考](demos/qingshan-guide/制图说明.md) · [Mapzen Terrain Tiles](https://registry.opendata.aws/terrain-tiles/) · [© OpenStreetMap 贡献者，ODbL](https://www.openstreetmap.org/copyright)

## 青山村三维走访

龙坞水库入场参考了 Sac 的深圳 APEC 演示中的树岛、弧形岸线、滨水建筑构图与航拍。项目在青山村地形上艺术化拓宽了游戏库湾，用 GDScript 原创建模了临水展馆、折带雕塑、阶梯看台和木栈桥。展馆和广场属于游戏场景设计。[小红书《Fable 5.2重现深圳APEC核心区》](https://xhslink.cn/o/3RhpIfwLFqB)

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

## 第一幕旧址

第一幕使用原村庄的地形、道路、水系和民居，在七处位置重新建模。建筑尺度、门窗排布、磨损、植被和道具是面向游览的美术重建。

| 旧址模型 | 建模依据 |
| --- | --- |
| 东坞旧礼堂 | 根据项目图库的 R01_02、R01_03、R01_04 修缮前照片制作阶梯形门楼、阳台、砖封门洞与缺瓦木架。十一开间和估算占地沿用既有图书馆建模资料。[融设计图书馆项目档案](https://www.ronglibrary.com/urban-rural/work/RongDesignLibrary) |
| 塔边小学旧厂院 | 塔边小学停用后曾作厂房、工地，场景用旧校舍、砖堆和木料表现这段使用史。[青山学堂项目档案](https://www.ronglibrary.com/urban-rural/work/QingshanSchool) |
| 东坞小学 | 保留原址两层砖混校楼与单层夯土仓储用房的建筑组合。[青山自然学校项目档案](https://www.ronglibrary.com/urban-rural/work/QingshanNatureSchool) |
| 村委旁旧文化礼堂 | 档案记载新礼堂建设前拆除了村委旁的旧文化礼堂。场景中的砖会堂、门廊、石阶和宣传栏为推想。[新文化礼堂项目档案](https://www.ronglibrary.com/urban-rural/work/QingshanVillageCulturalAuditorium) |
| 塔边旧菜场 | 沿用旧菜市功能，以竹棚、摊案、菜筐推想改造前的日常使用。[塔边菜市场项目档案](https://www.ronglibrary.com/urban-rural/work/TaBianMarket) |
| 村口竹料场、龙坞旧库岸 | 在现代访客中心所在位置设置竹料分拣棚，在原水库岸线设置取水石阶、小船和水尺。两处为结合村中竹业和取水生活的场景设定。[访客中心项目档案](https://www.ronglibrary.com/urban-rural/work/QingshanVillageVisitorCenter) · [龙坞水源地](https://tnc.org.cn/content/details33_933.html) |

七个模型由 `tools/qingshan/build_old_qingshan.gd` 与 `old_architecture.gd` 调用原库岸项目的材质分组网格工具生成。旧墙使用程序材质和原村庄贴图。建筑题字由 `old_signs.py` 使用 Pillow 与 Noto Serif CJK SC Regular（SIL Open Font License 1.1）栅格化。[Noto CJK 项目](https://github.com/notofonts/noto-cjk)

网页版的印刷文字使用 Noto Serif CJK SC 的内容子集，随包保留 SIL Open Font License 1.1。修改文案后可用 `tools/qingshan/field_desk/web_type.py` 重新生成。[字体来源](https://github.com/notofonts/noto-cjk) · [随包许可](game/assets/fonts/OFL.txt)

## 走访手记与旧木桌

走访图沿用仓库「青山村交互导览」的无字水墨底图。山水和道路保留原绘图，建筑速写由第一幕的七件三维旧址模型出图。图上引线连接旧址位置与错开的纸签。桌面木纹使用村庄原有的木料贴图。布面、折痕、缺釉茶杯、竹影风声、纸页声及实时翻书动画均为项目制作。手记相片取自游戏实景。

右侧走访单、回形针、双联登记纸、木戳和盖印声由项目制作。存根上的东坞旧礼堂速写取自第一幕模型。纸张和木戳的可重建素材保存在 [走访桌美术源文件](tools/qingshan/field_desk/)。

网页版封面、书签和登记页的三张底图取自同一张三维走访桌，当前地点及走访进度由游戏显示。[网页版书桌底图](game/assets/field_entry/)

走访人的笔迹使用悠哉（Yozai Regular v0.868）的硬笔字形。随游戏分发的 Visit Hand 是第一幕所用字符的子集。字体采用 SIL Open Font License 1.1。[原字体](https://github.com/lxgw/yozai-font/releases/tag/v0.868) · [随包许可](game/assets/field_desk/register/OFL.txt)

## 全景走访图与手记实物

全景图继续使用项目的青山村水墨山谷。纸面、冬末和回清谷地、七对地标小像与独立的住宅和行人图层来自本项目的村图美术。七处地标从既有新旧模型同机位制图，普通民居和村路行人使用本项目的 ImageGen 插图。走访记录里的公账、炉灶、水样瓶由项目用 Blender 建模，各有两种状态。相关生成工具分列在 [村图印版](tools/qingshan/field_atlas) 和 [走访实物](tools/qingshan/field_records)。

地形沿用 SRTM 高程，村路参照 OpenStreetMap 贡献者数据（ODbL）。聚落按 DLR WSF Evolution、ESA WorldCover 及 Impact Observatory / Microsoft / Esri 的 Sentinel-2 土地覆盖交叉核对。东坞参考点的 Wayback 影像拍摄于 2012 年 10 月和 2025 年 5 月，供目视核对。单户样式与层数采用游戏美术推演，塔边小学旧厂院的位置仍为相对定位。[村图落位与来源](game/data/field_atlas.json) · [OpenStreetMap](https://www.openstreetmap.org/copyright) · [DLR WSF Evolution](https://download.geoservice.dlr.de/WSF_EVO/) · [ESA WorldCover](https://esa-worldcover.org/en) · [Sentinel-2 年度土地覆盖](https://livingatlas.arcgis.com/landcover/)

民居美术另据杭州市余杭区黄湖镇青山村的三组实拍校对。2025 年 8 月 6 日《人民日报》刊发余杭区委宣传部提供的村景航拍，拍摄日未注明。图中浅色住宅沿弯路成组，深灰坡顶间夹有少量红顶，屋后留有田地和林带。2025 年 11 月 7 日的探村图册收录了主理人提供的「慢所」与「有陶」照片，拍摄日亦未注明。前者在同一面瓦檐下保留小方格窗，又加了宽窗，底层门前直接接铺地小院。后者可见旧宅保留下来的木柱、木梁与浅色墙。设计浙江 2026 年 2 月 26 日发布的报道记录了 1 月 21 日的自建房工地踏勘，三层房屋可见混凝土梁柱、红砖填充墙和上下对齐的矩形窗洞。上述照片仅以来源链接收录，版权归原权利人。[《人民日报》原版第 14 版图③](https://paper.people.com.cn/rmrb/pc/attachement/202508/06/dcae7a4e-f9e5-451b-90f1-cc3a24700a2b.pdf) · [秋季探村图册「慢所」「有陶」](https://www.10100.com/article/31937511) · [设计浙江自建房现场图](https://www.sohu.com/a/990340957_122106100)

2026 年 10 月，良渚博物院刊出青山集分会场的市集人流与沿街摊位照片，作为当代村庄公共生活的补充参照。[青山集现场图集](https://www.lzmuseum.cn/LiangBoXinWen/2026585271582.html)

## 青山地标发展前后模型

九组模型与图册由本项目制作。东坞礼堂发展后模型沿用项目自建的融设计图书馆 LOD1 底模，五处旧建筑由仓库的老青山村场景导出。其余地标使用分部件建模脚本和村落材质制作。库岸与湿地的变化参照大自然保护协会项目记录和《浙江日报》现场采访。建筑项目档案、设计团队、实景照片发布方和逐图链接见素材包。[逐处设计依据](demos/qingshan-landmarks/地标设计索引.md) · [摄影与航片参考](demos/qingshan-landmarks/参考资料.md)

## 竹坡第一印

竹坡、王家三开间敞厅、院门、石桥和樟树坪按游戏动线建模。堂屋的 2015 年 3 月挂历、竹枝画和春联由项目绘制，字形沿用项目的 Village Print。王家衣着参照任务设定中的春季竹林劳动，服装颜色、走访包、室内陈设和三条对话由项目创作。王康云曾任村长、带项目人员逐户核对竹林情况，有当事人受访记录。报道记载首批村民在 2015 年 11 月加入善水基金，游戏将走访和签约编入同一段行程。人物造型和屋址均为美术推演。[澎湃新闻采访](https://m.thepaper.cn/newsDetail_forward_2042947) · [大自然保护协会项目记录](https://www.tnc.org.cn/content/details33_933.html)

四个人物在 MakeHuman Community 的 hm08 人体、官方基础服装、鞋、发型和肤色素材上制作，使用 MPFB 的基础体型目标和标准蒙皮权重。上述人物素材由原作者按 CC0 发布。项目完成了角色体型适配、布料着色与磨损、骨骼、动作和游戏导出。地图头像从同一角色的近景渲染制成纸本小像。[MakeHuman 许可](https://www.makehumancommunity.org/about/license.html) · [官方 CC0 素材包](https://download.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) · [hm08 网格](https://github.com/makehumancommunity/makehuman) · [MPFB 体型与权重](https://github.com/makehumancommunity/mpfb2)

## 塔边菜场老陈与龙坞库岸竹林

- **老陈 3D 骨骼模型与地图小像**（`game/tasks/chen_accounts/assets/chen_elder.glb`、`chen_avatar.webp`）：基于项目既有的 MakeHuman hm08 48 骨村民基础模型（CC0），由 `tools/qingshan/chen_accounts/build_chen_elder.py` 重新着色为蓝灰粗布衣裤与花白短发，烘焙案头坐姿表演动画（`seated_worried` / `seated_attentive` / `seated_relieved`），并同机位渲染为宣纸水墨小像。
- **龙坞北岸地形与毛竹林**（`game/tasks/reservoir_sample/assets/bamboo_grove.glb`）：由 `tools/qingshan/reservoir_sample/build_bamboo_bank.py` 按 `fund_charter/landscape.py` 同源的分节竹竿、竹节环与折面披针形竹叶规范离线烘焙，用于替换旧版方块竹叶与直立草坡。


## 五村流域沙盘

黄湖镇山水沙盘按美国地质调查局 SRTM 高程雕成 35 米等高层。游戏内使用 89 × 65 个采样点，模型与取样脚本随任务提供。村名标牌与共治水路为展陈示意，位置参照镇域规划。木桌采用项目已有的村庄木料贴图。[Mapzen Terrain Tiles](https://registry.opendata.aws/terrain-tiles/) · [地形署名](https://github.com/tilezen/joerd/blob/master/docs/attribution.md) · [黄湖镇国土空间总体规划公示](https://zjjcmspublic.oss-cn-hangzhou-zwynet-d01-a.internet.cloud.zj.gov.cn/jcms_files/jcms1/web3095/site/attach/0/86c11da2edf749a88360cf84c74d3393.pdf)

## 实景漫游与任务声画

青山村的漫游场景、村民动作、角色普通话配音、算盘和青瓷等器物声景、八首场景音乐由队友随 v8 交付。人物沿用项目的 MakeHuman 角色体系。交付资料将《青山晨卷》《竹坡清岚》《樟下立契》《故村风物》标为非商业原创曲，使用 FluidSynth 与 FluidR3_GM 音色渲染。器物拟音及自然声景按交付资料标注的 CC0 / MIT 分发。[语音与字幕索引](game/data/voice_manifest.json) · [MakeHuman 素材许可](https://www.makehumancommunity.org/about/license.html)

界面手写体 Upstream Field Hand 的两个字重从霞鹜文楷 Lite 按游戏所用文字提取，随包保留 SIL Open Font License 1.1 与版权声明。[霞鹜文楷 Lite](https://github.com/lxgw/LxgwWenKai-Lite) · [Klee](https://github.com/fontworks-fonts/Klee) · [随包许可](game/assets/fonts/OFL.txt)
