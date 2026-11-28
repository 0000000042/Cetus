# Cetus · AI 识别框工具

> **鲸鱼座（Cetus）**——Earendel：经引力透镜放大后看到的单颗恒星，红移 z ≈ 6.2，光走了约 129 亿年，是已知最远的单颗恒星（2022 年发现）。这个工具做的事也一样：在画面里一个一个地把物体框出来。

离线、CPU 运行的“AI 识别 HUD”生成器：用 **YOLO11** 对照片做真实的目标检测，画出红橙色监控风格的识别框（细框 + 角标 + 十字准星 + 中文标签 + `class: 置信度`），可选 **小波原生性分析**（Milovanović–Rajković 小波隐马尔可夫树统计复杂度）。每张输出图旁边都有同名 JSON，记录所有框和数值。

**所有框和数字都来自模型的真实推理，没有任何手写的“假识别”。** 左上角的 `person: 0.00` 是模型给“人”这一类的最高置信度（空镜头模式下就是机器“没看到人”的读数）。

![示例：圣母安息（Met 公有领域藏品）](examples/Met_438690_Dormition_of_the_Virgin_1612_HUD.jpg)

## 同系列

| 仓库 | 工具 | 名字来源 |
| --- | --- | --- |
| [Sextans](https://github.com/0000000042/Sextans) | AI 视觉工作站 | 六分仪座 · MoM-z14 |
| [Fornax](https://github.com/0000000042/Fornax) | 存在必要性 | 天炉座 · JADES-GS-z14-0 |
| [UrsaMajor](https://github.com/0000000042/UrsaMajor) | AI 图像鉴别器 | 大熊座 · GN-z11 |
| **Cetus**（本仓库） | AI 识别框工具 | 鲸鱼座 · Earendel |

## 一键部署（Windows 10 / 11，64 位）

**不需要装 Python，不需要管理员权限，不需要懂电脑。**

1. 打开 [Releases 页面](https://github.com/0000000042/Cetus/releases/latest)，下载 **`Install-Cetus.bat`**（或者在本仓库直接下载 `一键部署.bat`）。
2. 双击它。黑色窗口会自动下载、解压、在桌面建快捷方式，然后打开程序。第一次约需下载 80 MB。
3. 以后从桌面的快捷方式打开。

- 下载断了：再双击一次，已下载的文件会跳过，断点续传。
- 想更新/修复：同样再双击一次。
- 想卸载：删掉 `%USERPROFILE%\DFY\Cetus` 文件夹和桌面快捷方式即可，没有写注册表。
- Windows 提示“已保护你的电脑”：点“更多信息”→“仍要运行”（脚本没有数字签名；内容就在本仓库，可以先打开看）。

## 用法

- 双击打开图形界面：选文件夹或单张照片 → 开始识别。结果在照片旁边的 `HUD输出\`：`xxx_HUD.jpg` + `xxx_HUD.json`。
- 中文标签：改程序旁边的 `label_map.json`（如 `"chair": "空的座位"`）。
- 命令行：
  ```
  Cetus.exe --cli <图片或文件夹> [--out DIR] [--title 竖排标题] [--scene GATE] [--conf 0.25] [--color "#E8462E"] [--show-person]
            [--orig fast|exact] [--regions both|boxes|grid] [--size 256|512]
  Cetus.exe --compare 图A.jpg 图B.jpg        # 两张图的小波复杂度成对比较（论文 2015 的做法）
  ```

## 从源码运行 / 自己打包

```powershell
git clone https://github.com/0000000042/Cetus.git
cd Cetus
python -m pip install -r requirements.txt
# 模型：从 Release 下载 yolo11s.onnx 放到 src\ 旁边（或程序目录）
python src\hud_app.py            # 图形界面
build_exe.bat                    # 用 PyInstaller 打包成 dist\Cetus\Cetus.exe
```

`src/hud_annotate.py` 是早期的 ultralytics 版本（`pip install ultralytics`，可直接用 `.pt` 权重），功能相同，保留作参考。

## 依赖

| 组件 | 版本（发布包实际使用） | 授权 |
| --- | --- | --- |
| Python | 3.11.9 | PSF |
| numpy | 2.4.6 | BSD-3-Clause |
| Pillow | 13.0.0 | MIT-CMU |
| onnxruntime | 1.32.0 | MIT |
| PyWavelets | 1.8.0 | MIT |
| PyInstaller（仅打包） | 6.22.3 | GPL-2.0 + 例外（不影响打包产物） |
| 模型 yolo11s.onnx | Ultralytics YOLO11s，COCO 80 类，导出为 ONNX | **AGPL-3.0** |

## 授权

本仓库代码以 **GNU AGPL-3.0** 发布（见 [LICENSE](LICENSE)），因为它分发并依赖 Ultralytics YOLO11（AGPL-3.0）。第三方声明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。

## 使用限制

**有法律约束力的：**
1. **商用**：YOLO11 是 AGPL-3.0。把本工具（或它的修改版）用在商业产品/网络服务中，必须按 AGPL 公开你的完整源代码；不想公开就要向 Ultralytics 购买企业授权：https://www.ultralytics.com/license
2. 再分发时必须保留 LICENSE 和 THIRD_PARTY_NOTICES。

> 下面的“使用须知”不是在开源许可证之外附加的法律条款（AGPL/Apache 都不允许再加限制），而是作者对使用方式的明确要求和免责说明；**真正有法律约束力的限制**单独列在前面。

**使用须知：**
- 这是艺术创作/影像实验工具。识别框是统计猜测，会漏、会错，不能用于监控、执法、身份识别或任何对真实个人作出决定的场景。
- 拍摄、处理他人照片前，请遵守当地肖像权与个人信息保护法律（如欧盟 GDPR）。
- **原生性分析不是 AI 图像检测器。** 它测的是小波树的状态结构，任何重采样、压缩、降噪都会改变数值；论文证据只有少量画作，未经过 AI 图像验证。详见 [docs/原生性算法_说明.md](docs/原生性算法_说明.md)。
- 软件按“现状”提供，没有任何担保。

## 来源

- Ultralytics YOLO11：https://github.com/ultralytics/ultralytics
- Milovanović & Rajković, *Quantifying self-organization with optimal wavelets*, EPL 102 (2013) — arXiv:1206.4893
- Rajković & Milovanović, *The Artists who Forged Themselves: Detecting Creativity in Art* (2015) — arXiv:1506.04356
- Crouse, Nowak & Baraniuk, *Wavelet-based statistical signal processing using hidden Markov models*, IEEE TSP 46(4), 1998
- 示例图：The Metropolitan Museum of Art 公有领域藏品（Open Access, CC0）
