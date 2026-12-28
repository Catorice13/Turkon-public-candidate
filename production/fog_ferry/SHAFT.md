# R5 · 两岸步态与井水

2026-12-28，Codex，生产区独立试演，待设计者复看。沿用已认可的银色门厅、暗场字标、阿折和逐个出井的构图。方向按[设计者修订](../../docs/decisions/2026-12-24-第二步整层地牢.md)：百货乘梯向上，早市直落向下。旧稿仅作历史对照。

## 给动作与集成负责人

这次粘脚可在两种样片复现，与地面碰撞无关。`crossing.gd` 手工搬动位置，没有经过 `Fighter.step`。`MuyeMoves._choose_tread` 在 FREE 下需要 `input.move`，`Performer._compose` 还读 `last_motion`。仅改位置时站姿锁脚追不上髋。`_ground` 现用裁剪后的平面位移提供两者，并随行进方向转身。手控取原定义的 2.6 m/s。原地、空中和随船不填步行输入；换坐标系时先对齐锚点再 snap，骨骼解完才搬动角色。正式场景有真实 `Fighter.step` 时应直接消费它的结果，不要二次写输入。本轮未修改共享角色、物理判定、正式入口或地牢接口。

## 复看清单

- [x] [百货乘梯](../../../production/reviews/fog_ferry_r5/Turkon_Ascent.mp4)：`landing.gd` 和 `caption.gd` 调整上行层显、呼梯环和问答；`lift.gd` 按过门时间排队，门前不再停步再冲。标准四人门槛采样 1.483、1.733、1.983、2.217 s。保留原遮黑；多留 0.24 s [井心](../../../production/reviews/fog_ferry_r5/lift4_mall/film0326.jpg)，起跳最高脚位约 1.227 m，井沿高 0.815 m。
- [x] [早市下井](../../../production/reviews/fog_ferry_r5/Turkon_Descent.mp4)：按距离让近处先下，越沿后固定井心 XZ、保持朝向。`well.gd`、`yard.gdshader`、`spring.gdshader` 让地砖避开井筒，以 15 层水下石砌、屏幕空间折射和水深衰减表现[没入水中](../../../production/reviews/fog_ferry_r5/lift4/film0309.jpg)。溅水按入水时刻向前播放，不随转场反播。
- [x] [单船](../../../production/reviews/fog_ferry_r5/Turkon_Ferry.mp4) / [双船](../../../production/reviews/fog_ferry_r5/Turkon_TwoBoats.mp4)：`take.gd`、`crossing.gd` 先走近埠头再跳，单跳 0.76 → 0.50 s、额外弧高 0.83 → 0.385 m，收臂、屈膝。外船通过内船前甲板中转，近船落地和离船仍对齐原声。多人镜头略俯看，落岸先过护栏再散开。
- [ ] 设计者手控复看：`Play.cmd` 选 A → 1，横走、急停、折返后找阿折，检查武器和披风；E → 4 看上行、越井和交还控制；F → 4 看下井；D → 3 看随机分船。未覆盖任意重叠起点、所有网格净空、实体手柄或低配渲染。井水不是流体求解。电梯井仍静音，雾渡原声未改。

## 回归记录

候选仓根目录，Godot 4.7.2。`--headless --path turkon --script ../production/fog_ferry/tests/stride_test.gd`，同目录还有 `shaft_test.gd`、`berths_test.gd`、`route_test.gd`。30/60/144/300 Hz [脚踝轨迹](../../../production/reviews/fog_ferry_r5/stride.log)均通过；60 Hz 在同一条横移、掉头、直行、停步轨迹上，150 个移动帧中未进入跑步的帧数 150 → 0，双踝同时落后髋的最大距离 53.5 → 4.6 cm。此指标取两脚中更靠前的一只沿运动方向的投影，不是单脚滑移量。[门口和井沿](../../../production/reviews/fog_ferry_r5/shaft.log)、[三人三种组合与九种返程](../../../production/reviews/fog_ferry_r5/berths.log)、[48 次出发](../../../production/reviews/fog_ferry_r5/route.log)均零失败。

只在设计机运行图形检查，**Claude 虚拟机不运行**。`--path turkon --resolution 1280x720 --disable-vsync --script ../production/fog_ferry/quayside.gd -- check lift 4`；去掉 `lift` 测雾渡，`mall` 从百货出发。`quayside.gd` 额外测实际队形间距和船上位移突跳。D3D12 / RTX 5080 Laptop 两线 1–4 人往返零失败，含 1680×720 单人。[四人乘梯](../../../production/reviews/fog_ferry_r5/quad.log) · [双船](../../../production/reviews/fog_ferry_r5/skiffs.log) · [旧单船净空](../../../production/reviews/r5_boat_check.log)（`watch.gd -- check`，往返鞋底过舷余量至少 0.215 m）。审片 `--fixed-fps 30` 与 `film`，不是性能基准。

# R4 · 电梯井和两岸交谈

## 0. 范围与诊断

Codex / 独立试演 / 待设计者复看。依世界与身份 §6、整层地牢 12-24 决定、美术管线 §1–7。旧片 [候梯](../../../production/reviews/fog_ferry_r3/lift4_mall/film0000.jpg)、[轿厢](../../../production/reviews/fog_ferry_r3/lift4_mall/film0250.jpg)、[对白](../../../production/reviews/fog_ferry_r3/boat4/back0062.png)：前景是井架而非人物，跨层仍是同一台观景梯，四人同拍，背景高亮穿过帽子，答句与问句挤在一块。新镜头关键是门缝合拢后的信息差：先信这是百货的普通电梯，再看清从哪儿冒出来。

## 1. 命名

沿用 EN_ObservationLift_A（百货暗门·电梯井）、EN_FogFerry_A、NPC_AZhe。沿用百货 Forge、早市 Shape 参数化源，沿用审过的阿折 GLB 和原灯光曝光。`landing.gd` 百货门厅，`well.gd` 石井，`lift.gd` 运动和机位，`caption.gd` 交谈。设计者的字体截图只定交互字样；井背面、门内装、字标和时长均为试值。

## 2. 顺序

先核旧片、旧大厅字库和操作。先定人物通路和井口净空再摆绳、桶和灯。先锁住门缝、井口两个镜头再调材质。最后复看实机录像、两岸返程和共用对白。

## 3. 逐镜清单

- [x] 找到 `folded_hall/game/hall.gd` 的 `setup_titles()`，本机有 STXINGKA.TTF。
- [x] 候客：同款行楷、米白填字、暖墨细边、下投影；头顶让出字高。两岸各看一张近景。
- [x] 交谈：话、答分区，放大字号，选中态与点击区一致。取消不换场，确认只生效一次。
- [x] 候梯：门在演员后方，正面看见收口、门轨、层显与呼梯器；没有前景井架或红金门。
- [x] 进门：四个过门时刻不同，最后一人过门才关；回程反向验证。
- [x] 遮镜：关门贴近，暗部包住四角，独立升降字标，切场时画面全黑。
- [x] 出井：水面、井内壁、辘轳和井绳可辨。逐个探头离井，脚过井沿，先到的让路。
- [x] 落点：阿折已换装，四个脚位错开，可返程。再验 16:9 和宽屏、单人与四人。

## 4. 边界

只在候选仓 production 及本机审片目录工作。不改冻结大厅、阿折造型、船形字、地牢或角色公共动作，不把审片录屏当运行时过场。暂不设计其他主题的出口。不改变暗门规则。测试只在设计者机器运行。

## 5. 排查

若穿门先查最后一个过门时刻；露底先查遮镜时段和视口宽高比；出井浮空先查落脚高度和人影；文字发虚先查实际命中字库和采样尺寸。未通过的项保留待复验。

## 6. 本机复看

2026-12-28。设计者认可阿折现有造型，仍避开侧背。R4 演出、对话和灯光待看。仅限已打开暗门的生产样片。沿用 AgX 1.12 和正交机位，16:9 候客视高 5.47 m，720p 时阿折约 200 px；近景视高 1.20 m，给帽顶和手势留白。行楷按大厅顺序请求系统字库，Godot 实测 STXingkai；不分发字库，其他机器回退后需复验。以 900p 为基准，正文 31 → 47，回答 29 → 45。答句右列上下分开，姓名落在笺首。上、下、Tab 或鼠标悬停切换，点选、F 确认、Esc 撤回。

| 四人去程 | 复看位置 |
|---|---|
| 0–4.42 s | [呼梯前](../../../production/reviews/fog_ferry_r4/lift4_mall/film0024.jpg) · [接待员](../../../production/reviews/fog_ferry_r4/lift4_mall/film0062.jpg)。避开帽子后的立柱；百货瓷砖复用平面镜，贴门时关闭。`silver.gdshader` 的长灯反射是近似，不是实时光追。 |
| 4.42–8.57 s | [进门](../../../production/reviews/fog_ferry_r4/lift4_mall/film0204.jpg)。按出发站位分配通道，保留席位色；每人晚 0.29 秒入厢、转身。门内补挡条，门缝不再漏出御器。 |
| 8.57–10.44 s | [门标](../../../production/reviews/fog_ferry_r4/lift4_mall/film0272.jpg)。Tur 与 kon 随门拼合，o 为轿门与上下箭头。正视门缝，撤去色光。`blackdetect=d=0.1:pic_th=0.999:pix_th=0.03` 测得两个方向近黑段均为 0.40 s，换景处遮罩完全不透明。 |
| 10.44–18.13 s | [探头](../../../production/reviews/fog_ferry_r4/lift4_mall/film0342.jpg) · [越井](../../../production/reviews/fog_ferry_r4/lift4_mall/film0360.jpg) · [回望](../../../production/reviews/fog_ferry_r4/lift4_mall/film0447.jpg)。出井偏移 0、1.09、2.31、3.34 秒；两侧先行、中央后走。先完成跳跃骨骼求解再移整人。早市回程按当前站位重新排队。 |

[去程分镜](../../../production/reviews/fog_ferry_r4/down.jpg) · [返程分镜](../../../production/reviews/fog_ferry_r4/up.jpg) · [宽屏](../../../production/reviews/fog_ferry_r4/lift1_mall/live0360.png) · [早市候船](../../../production/reviews/fog_ferry_r4/boat1/film0062.jpg) · [百货接船](../../../production/reviews/fog_ferry_r4/boat4/back0062.png)。电梯井尚未配音效。井面是局部涟漪与水珠，未做流体求解。手柄、自由混站的所有排列和逐三角形净空未全测；真实地牢队伍、倒地和联网未接。未作性能基准。

## 7. 回归

候选仓根目录，Godot 4.7.2。`--headless --path turkon --script ../production/fog_ferry/tests/route_test.gd` [48 次通过](../../../production/reviews/fog_ferry_r4/routes.log)；换 `tests/shaft_test.gd` [1–4 人通过](../../../production/reviews/fog_ferry_r4/shaft.log)。按 60 Hz 扫描标准路径过门、升井、井沿净空、队友间距和切场。四人第 11.43 秒最近脚位曾仅 0.514 m，改第四人跳向后标准路径最小值 0.860 m。

设计者本机 `--path turkon --resolution 1600x900 --disable-vsync --script ../production/fog_ferry/quayside.gd -- check lift mall 4`。实机 D3D12 / RTX 5080 Laptop：电梯井 [一人 1680×720](../../../production/reviews/fog_ferry_r4/solo.log)、[两人玉米](../../../production/reviews/fog_ferry_r4/pair.log)、[三人](../../../production/reviews/fog_ferry_r4/three.log)、[四人](../../../production/reviews/fog_ferry_r4/quad.log)，雾渡 [一人](../../../production/reviews/fog_ferry_r4/boat.log)、[四人](../../../production/reviews/fog_ferry_r4/boat_party.log)往返均零失败。`proof` 留关键帧，`film` 配 `--fixed-fps 30` 留单程序列，写宿主机 `production/reviews/fog_ferry_r4/`。不要在 Claude 虚拟机运行。
