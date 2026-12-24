# 散场的早市 · 港雾试色

首战房环境二稿　·　2026 年 12 月 17 日　·　独立 Godot 样件　·　待设计者审看

[拖动比较两版](index.html)　[同路线并排实录](Compare.mp4)　[新版试走](Walk.mp4)　[启动场景](Play.cmd)　[色板、用笔与分层规范](STYLE.md)

[两波战斗试玩](Battle.cmd)　[自动切镜与移动录像](CameraMovement.mp4)　[战斗试点说明](BATTLE.md)

从西边石桥入市，走到青布棚前看竹屉冒出的热汽。沿湿石往右，门柱之间能看到桥头，过了油条摊就能回望对岸的亭子。正立的楼阁、拱桥和一条小船散在远处的云带里。桥的缺口只表示这里还有去处。对岸按画面缩小，暂时不可走。套内普通通路、清场接桥和旋转转场的试验见[待办 §2E](../../../docs/08_OPEN_QUESTIONS_AND_TEST_PLAN.md#2e-2026-12-17-房间套的多房间衔接-todo)。

![初版在左，港雾版在右。上排全岛，下排蒸笼。](review/pair.jpg)

## 审看

双击 `Play.cmd`。WASD 行走，桥上按 W+D 沿直桥前进。`Tab` 看全岛，`V` 近看，`B` 切换居民，`H` 切换候选出场点说明，`P` 切换最后一层纸纹与调色，`R` 回到桥头，`Esc` 退出。`P` 不会把场景还原到初版，整版对照用[审看页](index.html)。

| 键位与画面 | 看什么 |
| --- | --- |
| [1 西桥](review/bridge.png) · [2 上岛](review/arrival.png) | 低街、桥面和岛上石板的明暗是否衔接 |
| [3 蒸笼](review/steamer.png) · [4 场心](review/middle.png) | 能否先认出竹屉、肉包和水饺，中央是否足够安静 |
| [5 临岸](review/ferry.png) · [6 东摊](review/east.png) | 船和楼阁的虚实，奶车前的空地 |
| [7 橘车](review/cart.png) · [8 门前](review/gate.png) | 暖色落点和门下的空隙 |
| [9 望亭](review/lookout.png) · [Tab 全岛](review/island.png) | 拉远审看桥段、对岸和低街。只有审看键触发这个机位 |

常规机位沿用水平 42°、俯角 32° 和 9.15 米正交视野高度。近看 5.6 米，望亭 14.7 米，全岛 23.9 米。初版全岛为 22.7 米。两版试走都用原常规机位和同一个 600 帧路线。对照页中全岛构图有小幅变化，望亭和沥架特写单独展示。

## 范围与复核

木叶可以走动。五位居民为静态比例参照，沿用[项目造型](../../enemies/market_five/exports/)，未放入攻击、增援、房间切换或战斗 HUD。四处青布双结面对场内，分别对应蒸笼、油锅、豆浆桶与奶车。肉包与水饺共享蒸笼。橘车留在南岸，车旁掉落两颗橘子。[四处落位](review/sources.png)只供审看。

- [场地检查](review/walk.json)核对西桥进入、到门前的 101 个点、试走路线 600 个位置、中央 18 × 10 米内 18,281 个采样点、摊位原点、四个标记各 16 个方向的外圈。初次试摆奶车旁的箱子占了出场点，移开后通过。石坪外接尺寸 24 × 16 米，四角已切入。试走只用平面限位，未验证实战碰撞。
- [几何检查](review/validation.json)记录 15 组环境网格、110,714 个三角形，零警告、零失败。[GLB 回读](review/roundtrip.json)核对部件、三角数、UV、顶点色、原点和包围盒，最大坐标差为 0 米。[剪影](review/profile.png)仅含 Blender 几何。
- [场心灰度](review/grey.png)和[实录十二帧](review/strip.jpg)用来比对明暗。常规镜头有时只能看到一段桥，望亭视野才看全。东摊门柱和桥栏近看棱角仍明显，远城是多层画片，人物与油条的同色遮挡留在[可见度专项](../../../docs/08_OPEN_QUESTIONS_AND_TEST_PLAN.md#2d-2026-12-16-首战混战试玩-todo)。[混战试点](../../enemies/mixed_pilot/README.md)与正式入口独立保留。
- Godot 4.7.2 Compatibility 录制，单版 1280 × 720，并排 1920 × 540，均为 30 fps、20 秒、无声。录制帧率不代表正常游玩性能。沙箱提示系统证书、编辑器设置、缓存和缩略图受限，本轮导入、回读及录像已完成，未见脚本或着色器编译错误。

## 来源与重建

沿用[初版试摆](../morning_market/README.md)的摊车、角色、概念和行走路线，色调和桥的关系参照设计者提供的旧混战截图、[早市 A](../../design_proposals/morning_market/art/A.png)和[青棚 D](../../design_proposals/morning_market/art/D.png)。天纸、山层与崖纹取自[原有场景画层](../../enemies/jiao_pilot/lab/env_a/)和[绘制脚本](../../visual_foundation/source/env_a/paint_pass.py)。其余纹理由本目录的 [washes.py](build/washes.py) 生成。概念图仅作参考。详见[制作说明](asset-brief.md)。

[母版](EN_DawnQuay.blend)　[静态导出](exports/EN_DawnQuay.glb)　[导出清单](exports/asset-manifest.json)　[试走场景](lab/quay.tscn)　[实现](lab/quay.gd)

`lab/layout.json` 记录摊位和门楼的世界 X、Z、绕 Y 的角度、平面半宽、半深和居民代号。改动后用 Blender 5.2.3 在后台运行 `build/04_export.py`，同时更新 `cargo.json`、`trees.json`、`crowns.json` 和 `outline.json`。GLB 保留几何与顶点色，画层和最终调色在 Godot。下面的命令在本目录执行。

```powershell
py -B build/washes.py
..\..\..\Godot_v4.7.2-stable_win64_console.exe --headless --path lab --import --quit
.\Play.cmd --check
..\..\..\Godot_v4.7.2-stable_win64_console.exe --path lab --fixed-fps 30 --quit-after 44 -- --stills
..\..\..\Godot_v4.7.2-stable_win64_console.exe --path lab --fixed-fps 30 --write-movie E:/Turkon/production/environments/morning_market_wash/review/tour.avi --quit-after 600 -- --tour
ffmpeg -i review/tour.avi -an -c:v libx264 -preset fast -crf 16 -pix_fmt yuv420p -movflags +faststart -y Walk.mp4
```
