# 重建模型与对照图

现成的 18 套模型可从[地标索引](../地标设计索引.md)直接打开。要生成几何、重新渲染或调整图卡文字，使用 Blender 5.2、Godot 4.7.2 和带 Pillow 的 Python。下列命令从仓库根目录运行。`out` 是新建的输出目录，便于和已入库版本逐一核对。

```sh
kit="$PWD/demos/qingshan-landmarks"
out="$PWD/build/qingshan-landmarks"
mkdir -p "$out"
```

## 生成两期模型

八处发展后模型共用[分部件脚本](生成地标.py)。其中图书馆读取[项目自建的 LOD1 底模](底模/Rong_Library_LOD1.glb)，再选取外壳、木排架和前厅陈设；其余场景使用脚本中的几何与[仓库村落纹理](../../../game/assets/textures/qingshan)。塔边市场的竹屋盖、天井和摊桌使用[市场脚本](生成塔边市场.py)。

```sh
blender -b --python-exit-code 1 -P "$kit/制作/生成地标.py" -- "$out"
blender -b --python-exit-code 1 -P "$kit/制作/生成塔边市场.py" -- "$out/模型/塔边市场"
```

泉水厂、村口空地、经营竹林和旧稻田四处发展前状态由同一分部件脚本生成。可在命令最后追加地标 ID，例如 `--before wetland` 只生成旧稻田。

```sh
blender -b --python-exit-code 1 -P "$kit/制作/生成地标.py" -- "$out" --before
```

另外五处发展前状态取自[老青山村场景](../../../game/assets/models/old_qingshan)。Godot 导出旧礼堂、旧校舍和旧菜市场的网格与材质，Blender 将各 GLB 转为可编辑工程。第一行完成主工程资源导入，第二行在有图形桌面的环境运行，以取得导出的材质纹理。

```sh
godot --headless --path game --editor --import
godot --path game --script "$kit/制作/导出旧建筑.gd" -- "$out"
blender -b --python-exit-code 1 -P "$kit/制作/旧建筑转Blender.py" -- "$out"
```

## 重渲、排版与核对

[渲染脚本](渲染两期.py)取两套模型的合并边界，固定相机、光线和渲染尺寸，输出每期一张全貌图及该地标的机位文件。可在输出路径后追加中文地标名，只重渲一组。编辑现有 Blender 工程后，也可将 `out` 指向包含对应 `模型/` 子目录的副本，直接从渲染这步开始。

```sh
blender -b --python-exit-code 1 -P "$kit/制作/渲染两期.py" -- "$out"
python3 "$kit/制作/排版对照图.py" "$out" --sans "/path/to/NotoSansCJKsc-Regular.otf" --serif "/path/to/NotoSerifCJKsc-Regular.otf"
```

将两处字体路径换成本机字体文件。排版读取[地标时期清单](地标时期.json)，输出 `对照/` 中的九张图卡和 `新旧对照总览.jpg`。在预览中按 Tab 比较两期，检查同一处的朝向、比例和镜头是否对齐；再用[设计索引](../地标设计索引.md)复核文字与依据。
