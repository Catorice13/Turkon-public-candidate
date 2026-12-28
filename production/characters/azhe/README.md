# 阿折 | 双卷来客

> Git 协作版保留试演 GLB、`paint/dialogue{L,R}.png`、眼墨表和构建脚本。下文概念、母版、分层源稿、定格和录像留在宿主机，不是试玩依赖。当前演出以 [R9 通行交接](../../fog_ferry/INTEGRATION.md)为准，历史审片状态按当时记录保留。

`NPC_AZhe` · 设计者已选定 **[A](concept/A_harbor.png)**，2026-12-28 认可当前两岸阿折造型，镜头继续避开侧背面。新版 [电梯井与对白](../../fog_ferry/SHAFT.md) 单独待审，造型通过不等于运行时导出通过。见[画中常客](../../../docs/09_WORLD_AND_IDENTITY.md#6-画中常客阿折与阿祈)。阿祈是家人，负责祈愿；不在本轮造型范围内。

**岸边试演** · [雾渡与电梯井试玩](../../fog_ferry/README.md) · [实机特写](../../../../production/reviews/fog_ferry_r4/boat1/film0062.jpg) · [回读和实机检查](../../fog_ferry/QUAYSIDE.md#6-试演结果)。`build/07_shore.py` 从两套对话母版导出临时 GLB；衣料为试色，眼墨另载，非正式运行时导出。

**Production / Pending** · [第五稿：百货电梯接待](review/mall/AZhe_05.png) · [六秒对话试演](review/dialogue/AZhe_05.mp4) · [眼神定格](review/dialogue/expressions.png) · [十二向转台](review/mall/material_spin.png) · [原尺寸与灰度](review/mall/cameras.png) · [检查与复现](asset-brief.md#第五轮检查)

![早市和百货共用的眼神表演](review/dialogue/AZhe_05.gif)

[百货试装](CH_AZhe_mall.blend)与[早市对话](CH_AZhe_market_dialogue.blend)、[百货对话](CH_AZhe_mall_dialogue.blend)分开。两份对话文件均有特写相机、灯光和时间线标记；在材质预览下播放。面部只改变眼墨，不切换头模。下面是试演的取样帧，非正式台词顺序。

| 眼神 | 帧（从 1 起） | 墨层格（从 0 起） |
|---|---:|---:|
| 倾听 | 1 | 0 |
| 自然眨眼，眼尾收成浅下弧 | 14 | 19 |
| 微眯，留一线琥珀 | 26 | 4 |
| 侧望引路 | 50 | 24 |
| 睁大 | 70 | 13 |
| 弯眼笑，轻轻点头 | 101 | 8 |

留档：[第四稿：一蓑烟雨](review/market_worn/AZhe_04.png) · [三四稿对照](review/market_worn/before_after.png) · [原尺寸与灰度](review/market_worn/cameras.png) · [十二向转台](review/market_worn/material_spin.png) · [衣料精修母版](CH_AZhe_market_worn.blend) · [检查与复现](asset-brief.md#第四轮检查)

![早市篷客：蓑草、拢褶、补针](review/market_worn/AZhe_04.png)

留档：[第三稿：早市篷客](review/market/AZhe_03.png) · [眼睛对照](review/market/eyes.png) · [正交试镜](review/market/cameras.png) · [与 A 对照](review/market/compare.png) · [共用头](CH_AZhe_shared.blend) · [静态试装](CH_AZhe_market.blend) · [检查与复现](asset-brief.md#第三轮检查)

试装在 `LOW` 留一份共用头快照。`Garments`、`Hat`、早市的 `Paddle` 分开，`HeadTilt` 同时带动纸面、折角与帽子。百货从中立共用头出发，不继承早市站姿。

留档：[第二稿：眼墨与卷口](review/forms/AZhe_02.png) · [同机位前后对照](review/forms/before_after.png) · [与 A 对照](review/forms/compare.png) · [精修母版](CH_AZhe_forms.blend) · [分层源稿](paint/) · [检查与复现](asset-brief.md#第二轮检查)

留档：[第一稿](review/AZhe.png) · [第一稿侧面](review/angles.png) · [原始笼形](CH_AZhe_master.blend)。设计者认可整体形状，要求表情从委屈调回温和，并加厚卷口。

## 0. 先认出她，再认出职业

阿折在各个主题的暗门等人。设计者选 A 的理由是：这张脸温柔，离开渡口，也能自然地担任别处的引路人。第一眼看见的是一张微微偏头听你说话的卷纸脸，第二眼才看出她今天穿了什么。驼队领头、鱼群眷客、泉州港大轮渡接待员、拼图人只是检验换装适应性的设想，不是已立项的主题或职业。

![唯一造型依据：上排两岸服装，下排无帽头脸](concept/A_harbor.png)

## 1. 分件

| Blender 分件 / 后续衣装 | 设计约束 |
|---|---|
| `CH_AZhe_Paper` | 略鼓的暖白卷纸面，沿横轴回卷，两个端面露出青色纸背。口沿厚、内卷薄，断面带暖褐叠色。厚度参照羊皮卷的观感，身份仍是纸。 |
| `CH_AZhe_Fold` | 正视时画面右上角一小折，只做一处，不随换装镜像。 |
| `Ink.L`、`Ink.R` | 两眼分别用独立 UV 和可编辑墨层，取代初稿悬在纸面外的眼片。眼峰圆，外侧毛笔提锋止于瞳中附近；墨瞳下沿一点琥珀，上方小留白。无独立眉线，不发光。 |
| 早市 · 篷客 | 前沿微抬的旧竹笠、灰青蓑衣、深色交领宽袖、麻绳结与布鞋。木桨独立握持。 |
| 百货 · 电梯接待员 | 沿用 A 右上轮渡制服：象牙白短檐帽、铜船徽、酒红立领、单列铜扣、白手套与深色皮鞋。衣装随岸，暗门随第二地块：百货电梯井、早市雾渡。 |

## 2. 顺序

先看无帽头模的眼神、卷口和折角。再用同一头模试两顶帽子、两种领口，测试抬帽、压笠和握桨。最后细化纸边、积墨、纸背叠色和衣装材质。几何以 Blender 为准，绘制层留在 Krita，最终光照和遮挡在隔离的 Godot 场景复核。

## 3. 复看清单

- [x] 确认 A 的无帽特写为唯一头脸依据，衣装只看 A 上排。
- [x] 四个独立分件、[比例尺](review/scale/clay_front.png)、[灰模](review/clay/clay_ref.png)、[剪影对照](review/outline.png)和 1080p 投影试摆。详见[测量和偏差](asset-brief.md#首轮检查)。
- [x] 设计者认可第一稿整体形状。第二稿已做[八向灰模](review/forms/spin.png)、[形体检查](review/forms/shape_checks.json)、[结构预检](review/forms/validate.json)和分层试色。
- [x] 设计者复看二稿，认可神情缓和、纸纹保留，要求稍放大眼睛并试装。三稿双眼各绕瞳心等比放大 15%，已检查早市静态服装与眼部遮挡。
- [x] 设计者认可三稿远看像引渡人，方向保留，近看补衣物弯折、磨损和纹路。
- [ ] 设计者复看四稿。先看原尺寸能否认出阿折，再放大看垂袖的斜褶、蓑草枯梢和袍脚补针是否适量。
- [x] 两套试演使用同一头部几何与眼部 UV，由 `HeadTilt` 带动。各抽查 20 个姿势的近景眼部视线与纸面间隙，限已列分件。
- [ ] 设计者复看百货制服和两岸眼神，重点看微眯是否温柔、睁大是否过头、侧望与点头的节奏。
- [ ] 在正式俯视和雾渡 15° 岸边、8.6° 船上镜头验全身。参照 [R2 第 550 帧](../../../../production/reviews/fog_ferry_r2/live/0550.jpg)，不挪已认可的机位，不挡木叶、武器、船灯和桥上船形字。
- [ ] 导出、回读、轴向、尺寸、枢轴、表情与实机验收。

## 4. 不做什么

头上不固定船、桨、篷、徽章或地域纹样。不加人脸、眉鼻嘴、独立兜帽、发光描边或机器人缺角朱印。歪头是表演，不做成永久歪斜的五官。对话和双船只在生产样片内试演。

## 5. 造型偏差排查

| 现象 | 先检查 |
|---|---|
| 像委屈或求助 | 先看上眼线是否分离出八字眉，再看外眼尾有无低过瞳底，最后核对大面积高亮或水光 |
| 温柔变成警惕 | 外眼尾有没有向上挑，眼线内端有没有向下压，瞳底有没有被浓墨吃掉 |
| 脸像一根管子 | 两端是否只剩圆环；检查下缘回卷的方向、内层空隙与卷口向前张开的角度 |
| 戴帽后看不见眼 | 先调整帽托和帽檐仰角，再复看俯视；不移动共用脸上的眼睛 |
| 换岗像换了人 | 去掉头饰对照同机位剪影，核对折角方向和两眼间距 |

## 6. 读图与来源

主图左下特写定眼神、纸面张力和近端回卷；右下只补充侧面。画稿没有正交尺寸，隐藏结构与校图口径见[建模规格](asset-brief.md)。[B](concept/B_crest.png)、[C](concept/C_lantern.png)、[C 补图](concept/C_head_study.png)仅存档，不用于几何或材质。

依据设计者描述、[画卷世界](../../../docs/09_WORLD_AND_IDENTITY.md)、[视觉定位](../../art_bible/visual_identity.md)及雾渡 R2。概念图经 `generate-gpt-image-relay` 使用 `gpt-image-2.6-sunburst` 生成，A/B/C 为独立文字构思，C 补图仅引用 C。仅作内部参考，不作角色贴图，发行授权另核。
