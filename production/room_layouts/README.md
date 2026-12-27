# 战斗房空间样板 | 卸货码头、排队区与茶座

Production / Preview。独立入口，未替换正式场景。首批六间空间样板已获设计者认可，新增茶座 A 待审。

**独桥直达：双击 `Play.cmd` 选 `3`**。等价于 `Play.cmd morning seed=78 focus=T`。从左岸桥头入战。另试 `Play.cmd morning seed=7 focus=T`，两岸都有普通门，从 11 号门走到 7 或 10 号门必须过桥。

双击 `Play.cmd`，选 `1` 早市或 `2` 百货，选 `0` 从休息处开始，或 `A` / `B` / `C` 直接进战斗房。`F2` 加入 2P，`M` 看地图，`R` 回本层起点，`N` 下一层。定点只用于第一层单人进场，重来后从正常起点出发。自选参数示例：`Play.cmd morning seed=59 duo`、`Play.cmd mall seed=7 focus=B`。换种子不保证每层集齐三款；没有目标款时从正常起点开始。日志在 `logs/morning/` 或 `logs/mall/`。

| 样板 ID | 默认种子 / 房号 | 重点 |
|---|---|---|
| EN_Unloading_A | 59 / 6 | 宽腹篷船与青布捆货之间的 6.4 m 清洗槽。绕槽两端找射角，四口含单向入口、暗门 |
| EN_Unloading_B | 59 / 3 | 双栈台夹果船。两列错位的卸货滚台，中间可对射，外侧能包抄 |
| EN_Unloading_C | 59 / 4 | 岸角吊运，两个绞盘斜向合围，狭口和宽口两种接敌距离 |
| EN_Queue_A | 7 / 3 | 双道折返，栏带打掉后依然有两条错位花池形成折线 |
| EN_Queue_B | 7 / 2 | 两台点餐机前是一道 12.6 m 的拱墙，中央净开口 3.9 m。贴墙挡弹，从拱下或两端穿过 |
| EN_Queue_C | 7 / 4 | 小心地滑牌和收盘车，沿弧形冰轨滑向取餐台，保温台外侧可绕行 |
| EN_Tea_A | 78 / 9 | 一水独桥。24 × 23 m，四口，左岸两普通口和单向入口，右岸有暗门。另有种子 7 的横河三口样本 |

## 茶座 A · 一水独桥

[14 秒有声过桥与实战](../../../production/reviews/scene_1227_tea/TeaBridge.mp4) · [13°](../../../production/reviews/scene_1227_tea/tea_13.png) · [32°](../../../production/reviews/scene_1227_tea/tea_32.png) · [茶桌](../../../production/reviews/scene_1227_tea/tea_table.png) · [四口门位](../../../production/reviews/scene_1227_tea/tea_plan.png) · [三口门位](../../../production/reviews/scene_1227_tea/seed7/tea_plan.png) · [横河实机](../../../production/reviews/scene_1227_tea/seed7/tea_32.png)。Godot 4.7.2、RTX 5080 Laptop，正交 42°，1152 × 648。短片前 7 秒为清场后的输入走测，后 7 秒从原遭遇开战。没有改敌人技能或配声。

- `tea.gd` 从 `layout.gd` 的早市战斗房里选一间，跳过每种码头第一次出现的房号。两岸均有接口，河口避开切角，门前留 4.5 m，岸边净道至少 2.2 m。全摆件半米网格验证失败就尝试下一种摆法，没有合适位置则沿用旧陈设。每层最多一间，未设正式权重。保留外部图、接口、遭遇资源和原有 A/B/C 快捷入口。
- `tea_view.gd` 将石埠裁成两岸，另铺桥面。河宽 5.6 m，桥净宽 3.7 m，水位低 0.55 m。拱券、望柱、青釉桥灯、荷叶、靠岸竹篷茶船、收拢的伞、茶壶与热茶属程序网格或原有早市器物。`quay.gd`、`weather.gd` 和水雾着色器只在有内河时增加河口遮罩、流纹和局部减雾。未引入外部资产。
- 本次试值：桥面与石埠齐平，拱形在桥腹和栏顶，脚底、受击和地面预警沿用同一平面。两段水域碰撞和石栏一起挡人、闪避、近战视线及普通平射，桥面可对射，抛射规则未变。茶桌长凳固定，瓦罐和木箱共用破碎系统。`preview.gd` 只为本房无专属行为的近战实例复制定义，引导其沿岸走向桥头，不覆盖专属行为。原 AI 在横河种子 7 偏出桥心 4.6 m 时曾沿岸走反，已列入回归。
- 仍待设计者实玩：堵桥压力、贴栏预警、两岸远程互射是否改为开放。自动走测不代表真人多人手感、全部敌人寻路或战斗平衡通过。茶座 B/C 和其余场面仍按[场面草案](../../../production/reviews/scene_1226_pass3/ROOMS.md)另审，不用河道旋转充当新子样。

沿用文末复测命令，日志和影片在外层 `production/reviews/scene_1227_tea/`：

- `river.gd -- batch`：早市种子 1 至 100，共 11 间独桥、27 个接口，其中 9 间两岸均有普通门。核对图、遭遇、复现、门距和完整陈设通行；去掉全部家具，只保留水域后再封住桥面，跨岸路线全部断开，0 失败。
- `bridge.gd -- morning seed=78 crew=4 cold` 和 `seed=7`：25 + 23 项通过。逐门四人归队、各 100 次出生采样、双向四人并排过桥、岸边冲刺、挡弹与桥上通射、正对及偏两侧的肉包追击。
- `tour.gd -- morning seed=78 crew=2 cold` 和 `crew=4`：加厚血量，两次均走完 11/11 并离层。`layouts.gd -- batch` 原六样 200 层、2,350 接口，`cover.gd` 早市 59 和百货 7 各 54、62 项，均 0 失败。无画面运行有系统证书库读取提示，正常预热直达实测进入 9 号房，定帧退出报 2 个 ObjectDB 实例未回收。
- 图形录制用 `film.gd -- morning seed=78 cold bridge out=<绝对目录>`，横河换 `seed=7`。视频用 `--write-movie <目录>/crossing.avi --script ../production/room_layouts/tests/tea_film.gd -- morning seed=78 cold`，按日志 `TAKE 0/1` 各取 420 帧，音频同步每帧 800 个采样。成片 840 帧，48 kHz 双声道，完整解码通过。

## 边界

`layout.gd` 先取得现有整层图纸，再替换兼容的普通战斗房陈设。单独的主题、种子、房号随机流不改地图、敌群选择或战斗随机源。先整体放置不可破坏的核心结构，再为小件找位置；优先不重复邻房版型。没有合适岸位或空间时保留原陈设。长条障碍按包住四角的胶囊体保守筛选，仍留 4.5 m 门前净空、2.2 m 间距。主路不依赖击碎摆件。栈台在石栏外，仅供看景；真实连接只由地牢图纸给出。

`preview.gd` 复用楼层、进战、清场、单向门、暗门和换层。新入口是单主题整层，商场走平层连廊；没有把样板扶梯或倒影翻转自动布进随机层。`dock.gd` 和 `queue.gd` 复用原主题程序网格、光照、反射、材质和 `room_props` 受击系统。没有新增外部资产或更改掉落、战斗、人物。俯视图标注不进入试玩。

## 掩体版实测

[12 秒挡弹与冰轨](../../../production/reviews/scene_1226_layouts/cover/Lanes.mp4) · [六房实录](../../../production/reviews/scene_1226_layouts/cover/SixRooms.mp4) · [门位](../../../production/reviews/scene_1226_layouts/cover/plan.png) · [13°](../../../production/reviews/scene_1226_layouts/cover/13.png) · [32°](../../../production/reviews/scene_1226_layouts/cover/32.png)。深色白框是固定掩体，金框是可破坏组。普通平射和近战视线被挡，抛射物沿用原有规则。百货玩家镜头排除仅供反射的天花板层，拱墙只在遮住人物的位置虚化。

冰轨暂定随本层保留，重开恢复，离层清空。用 `battle.stain`、甜筒的 `slide_speed`（1.3）及共用的地面材质，未改敌人的持续时间。九个半径 1.46 m 的圆组成约 8.3 m 长的冰带；不堵入口。视觉、尺寸、持续时间均为样板试值。

- 200 张图：1,074 间普通战斗房中 952 间采用新陈设，122 间保留原陈设。2,350 个接口，425 间至少三接口，147 间冰轨房另查干地绕行。半米网格和间距检查 0 失败。
- 双人早市 10/10、四人百货 12/12 均完成自动离层，血量加厚，不验证难度。栏带 12 项通过。正常预热启动分别进入 6 号、4 号房。录制退出仍有 ObjectDB 和百货纹理回收警告。
- 掩体检查早市 54 项、百货 62 项通过。专项短片另有 5 项通过：先对固定靶隔墙开火，再绕到拱门口命中，走到墙后；另录冰上松键续滑 1.11 m。数值仅对应片中速度和方向。固定靶和输入只用于录制。

## 初版对照

本机对照：[42 秒视频](../../../production/reviews/scene_1226_layouts/final/SixRooms.mp4) · [门位](../../../production/reviews/scene_1226_layouts/final/plan.png) · [13°](../../../production/reviews/scene_1226_layouts/final/13.png) · [32°](../../../production/reviews/scene_1226_layouts/final/32.png) · [开战](../../../production/reviews/scene_1226_layouts/final/combat.png)。Godot 4.7.2，RTX 5080 Laptop，正交，1152 × 648，60 Hz 录制。每间 7 秒，按表中顺序展示定点取景和房心开战片段。门位图绿线是普通通道，蓝线是特殊接口，金框是可破坏组；路径只供检查。

- `layouts`：两主题合计 200 层、1,074 间普通战斗房。965 间采用新陈设，109 间保留原陈设。新陈设覆盖 2,382 个接口，431 间有至少三个接口，检查 0 失败。
- `tour`：早市双人 10/10 房间，13 项通过；百货四人 12/12 房间，7 项通过，均完成离层。早市三辆货橇的网格在各自占地内，A/B/C 分别为 3,508 / 2,988 / 3,192 三角面，最高 0.964 m。实机直达早市 A 进 6 号房、百货 B 进 2 号房，日志已分开。早市 A 修改货物前后两次短启动采样约 3.25 / 2.39 ms 每帧，采样长度和预热不同，不作为性能改善结论。
- `belts`：12 项通过。旧白盒、地牢、早市（39 项）、百货（68 项）回归通过。完美闪避仍用 A（`rise`），未另做声音。
- 另测早市种子 6，双人自动走测曾在 `(10, 0, 52.75)` 附近停滞，旧版同位置复现。此处待共享寻路单独检查。无画面检查时有系统证书库读取提示，图形录制结束时有 ObjectDB 回收警告，百货另报 7 张纹理；未验证长时间切层的资源占用和真人多人手感。

## 复测

在候选仓运行 `../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon --fixed-fps 60 --script ../production/room_layouts/tests/脚本名 -- 参数`：

- `layouts.gd -- batch`：每主题种子 1 至 100。校验房间图、战斗编排、种子复现、障碍间距、门前净空、所有接口内侧至房心的半米网格路径。暗门测内侧落点，不代表未发现时能通行。
- `tour.gd -- morning seed=59 crew=2 cold`、`tour.gd -- mall seed=7 crew=4 cold`：加厚血量，只查真实整层通行，不测难度。
- `belts.gd -- mall seed=7 cold`：逐款从左右两端实击、分离和远段留存。
- `cover.gd -- morning seed=59 cold`、`cover.gd -- mall seed=7 cold`：移除可破坏组后测试真实碰撞、双向平射、穿门和冰面生命周期。
- 录制 `film.gd` 去掉 `--headless`，加 `--log-file <目录>/morning.log --write-movie <目录>/morning.avi`，参数 `morning seed=59 cold action out=<绝对目录>`。百货改为 `mall` 和 `seed=7`。专项用 `lanes.gd -- mall seed=7 cold weapon=corn`，文件名用 `lanes.log` 和 `lanes.avi`。文件在外层 `production/reviews/scene_1226_layouts/cover/`，从该目录执行 `py -3.14 ../final/cut.py --cover`。
