# 雾渡 R3 · 阿折候客

## 0. 范围与诊断

`EN_FogFerry_A` / `NPC_AZhe`，Codex，独立试演。按世界与身份 §6、第二步整层地牢的暗门约定，假设第二地块已找到暗门。只改 production。纸卷侧后露空腔，优先约束相机相对脸的水平夹角，不让她原地追着玩家转圈。沿用 A、早市四稿、百货五稿和雾渡 R2，后片、抬头幅度、电梯结构和台词为试值。

## 1. 命名

`characters/azhe/exports/shore` 放两份临时 GLB，`HeadTilt` 连帽转动，`Scroll`、`Ink.L` 定纸面和两眼，衣装按所在地选择。光照以场景现有 AgX 1.12 为准。

## 2. 顺序

导出脚下原点、米制、正面 +Z 的试装副本，回读。先测远处不能出发、近处对话、撤回，再接靠岸和运输。最后在 16:9 和宽屏看特写、船舷、桥洞、轿厢与落脚。保留单人 R2 的 15° / 8.6°、5.47 / 7.74 m 机位与声画时码。交谈时缩短视高，让眼墨读得出来。

## 3. 验收

一至四人；双人分船、三人随机两人同船、四人各两人。按一次交互不能直接走，取消不换岸，重按不重复提交，到岸只出现当地衣装。往返看同一个暗门。测试不作为正式地牢、联网、倒地救援或存档验收。

## 4. 禁止

不替换正式入口、运行时资产或地牢状态。旧混合底片与 R2 单人复验仍独立。不开新配乐，不拿预录视频替代实时角色。

## 5. 排查

眼墨重影看 UV 和格子边界；朝向反了看 -Y 到 +Z；对话被挡看木叶、武器与护栏；到岸抖动看下船落点到自由移动首帧的交接。

## 6. 试演结果

2026-12-28，Preview / Pending。[操作与录像](README.md#r3-阿折候客)。角色靠近后主动交谈，阿折稍抬眼、微眯；确认才侧望、点头，答「船来了。对岸见。」或「请进。另一层见。」。近景只保留阿折，限制身体偏航，不做跟着玩家绕圈的转身。她留在岸上。船在桥墩遮挡时、轿厢在层间横梁遮挡时切到目的地，另一套衣装已在等候。

- [早市特写](../../../production/reviews/fog_ferry_r3/boat1/film0063.jpg) · [百货特写](../../../production/reviews/fog_ferry_r3/boat4/back0062.png) · [双船离埠](../../../production/reviews/fog_ferry_r3/boat4/film0351.jpg) · [四人落岸](../../../production/reviews/fog_ferry_r3/boat4/film0710.jpg) · [观景梯](../../../production/reviews/fog_ferry_r3/lift4_mall/film0250.jpg)。
- 雾渡：双人各一船，三人随机抽一位独乘，四人两两搭船。外侧船先跳，错开 0.32 秒，两船各自起伏，落岸屈膝后分两排错身站定。单人保留原镜头和跳跃。确认后 1.42 秒开始航段，预混声从头放，返程也等船。
- 观景梯 `EN_ObservationLift_A`：沿用岸景与船形字，酒红双扇门、铜轨和层间横梁。确认后 1.42 秒开始 11 秒升降段，5.5 秒切换。百货往早市下行，反向上行。首版未配音效。
- [临时模型数据](../characters/azhe/exports/shore/asset-manifest.json)：[早市回读](../characters/azhe/review/shore/market/roundtrip.json)与[百货回读](../characters/azhe/review/shore/mall/roundtrip.json)均无错误。按实际顶点量得源高 1.276 / 1.2605 m，回读世界边界误差小于 0.1 mm；回读工具的旋转包围盒高度不是实高。Godot 内衣帽连头绕 `(0.014, 0.896, 0)` 转，试摆统一缩放 1.19。纸张用贴图，眼墨用两张外置图集，衣料暂用顶点色。不能把临时 GLB 单独放进正式包。

## 7. 复验

候选仓根目录下，使用本机 Godot 4.7.2。`--headless --path turkon --script ../production/fog_ferry/tests/route_test.gd` 覆盖两岸、两路线、四种人数和三次连续出发，[48 次零失败](../../../production/reviews/fog_ferry_r3/check_route.log)。

仅设计者本机运行图形检查，**Claude 虚拟机不运行**。`--path turkon --resolution 1600x900 --script ../production/fog_ferry/quayside.gd -- check 4`。`mall` 指百货起点，`lift` 指百货为第二地块，`corn` 调换御器。把 `check` 换为 `proof` 输出往返关键帧，`film` 配合 `--fixed-fps 30` 输出单程录像帧，会覆盖对应本机审片序列。

RTX 5080 Laptop / D3D12，本机往返均为零失败：雾渡 [一人](../../../production/reviews/fog_ferry_r3/check_boat1.log)、[双人宽屏](../../../production/reviews/fog_ferry_r3/check_boat2.log)、[三人](../../../production/reviews/fog_ferry_r3/check_boat3.log)、[四人](../../../production/reviews/fog_ferry_r3/check_boat4.log)，乘梯 [一人宽屏](../../../production/reviews/fog_ferry_r3/check_lift1.log)、[四人](../../../production/reviews/fog_ferry_r3/check_lift4.log)。覆盖远处交互无效、取消重谈、连按、两岸切换、入镜时引路人根节点朝向抽查、落点与返程。多人另测模拟 2P 键和手柄席位映射，未用实体手柄走测。旧 `watch.gd -- check` [跳船回归](../../../production/reviews/quay_r2.log)通过。

待设计者复看：是否读得出她在招呼船、双船遮挡、观景梯风格与出入节奏。多名木叶和两种武器为本地替身，不接整层队伍、战斗、联网、倒地、存档或正式按键配置。下次进地牢前还需处理衣料烘焙、模型减面和真实俯视角。
