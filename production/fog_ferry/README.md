# 雾渡 | EN_FogFerry_A

## R9 双地块整层

双击 [Play.cmd](Play.cmd)，选 **G**（早市镜面水粉转去百货，乘电梯回井院）或 **H**（百货自动扶梯去早市，乘雾渡回百货船厅）。随后 `0` 从随机层起点出发，`1` 定位第一地块的封路处，`2` 定位第二地块的开放接待房门外，`3` 定位第一地块单向门。定位只改变初始落点，未清的战斗房仍需打完。

探索用地牢原控制。第二块的百货电梯间或早市船埠从开局就能走进去，走到阿折旁按 F 交谈。确认同行或 Esc 取消。首次抵达第一块的井院或百货船厅，原先挡路的摊位或警戒带才撤去；自己走出去，之后可以双向往返。2P 方向键用 F2 加入、互动用小键盘 0；手柄 Start 加入、X 互动。含原战斗和随机生成的 Production 联调入口，不改正式主场景。

复查原图：`Play.cmd floor mall seed=2010694893 focus=outward`。踏上扶梯后松手，梯级仍会带人和镜头上行；过线前逆着扶梯走，镜头回退，原来的百货逐渐露出。R9 实机：[上行](../../../production/reviews/fog_ferry_r9/Turkon_Escalator.mp4) / [折返再冲刺](../../../production/reviews/fog_ferry_r9/Turkon_Retreat.mp4) / [四人长梯](../../../production/reviews/fog_ferry_r9/Turkon_Escalator_4P.mp4) / [反向构图 21:9](../../../production/reviews/fog_ferry_r9/Turkon_Escalator_Wide.mp4)。

接待房与演出共用地标布局，取消回到原处；抵达时按各人脚下位置接回控制。保留 R8 片段：[水镜](../../../production/reviews/fog_ferry_r8/Turkon_Reflection.mp4) / [对话取消](../../../production/reviews/fog_ferry_r8/Turkon_Dialogue.mp4) / [抵达船厅](../../../production/reviews/fog_ferry_r8/Turkon_Lounge.mp4) / [抵达早市船埠](../../../production/reviews/fog_ferry_r8/Turkon_Pier.mp4) / [出井](../../../production/reviews/fog_ferry_r8/Turkon_Well.mp4) / [回到电梯间](../../../production/reviews/fog_ferry_r8/Turkon_Elevator.mp4)。均为连续片段，无声，游戏内保留原有声音。

**A/D/E/F 只审实时演出**，预设站位，F 开始交谈，不再模拟自由走动。B/C 是旧混合实验。见[交接与验证](INTEGRATION.md)、[上行有声](../../../production/reviews/fog_ferry_r6/Turkon_Ascent.mp4)、[下井有声](../../../production/reviews/fog_ferry_r6/Turkon_Descent.mp4)、[到站铃](../audio/exports/ambience/shaft_bell.wav)。

## R5 电梯井与雾渡（历史记录，以下操作仅适用于旧版）

双击 [Play.cmd](Play.cmd)，选路线和 1–4 人。**E** 百货乘梯，**F** 早市入井；**A** 早市候船，**D** 百货候船。推荐 E → 4，落地找阿折返程。也可直接运行 `Play.cmd shore lift mall 4` 或 `Play.cmd shore 4`。

1P 用 WASD 往左靠近阿折，按 F 交谈。用 W/S、上下或 Tab 选择，F、回车、空格确认，也可鼠标点选。选「再等等」或 Esc 回到岸上，非对话时 Esc 退出。任一席靠近都能发起，确认后自动集合全队；到站恢复控制，可原路返程。

2P 用方向键、小键盘 0。手柄在启动前连接，左摇杆移动，方向键左右切选项，X/A 交谈或确认，B 取消。按手柄数量优先留至多两个键盘席位，再按连接顺序分配；四人两手柄对应 3P、4P。一个人也能看全队登乘。

本机：[上行出井](../../../production/reviews/fog_ferry_r5/Turkon_Ascent.mp4) · [下井返百货](../../../production/reviews/fog_ferry_r5/Turkon_Descent.mp4) · [单人雾渡](../../../production/reviews/fog_ferry_r5/Turkon_Ferry.mp4) · [四人双船](../../../production/reviews/fog_ferry_r5/Turkon_TwoBoats.mp4) · [动作与实测](SHAFT.md)。早市在上，百货在下。演出实时渲染，审片录像为固定 30 Hz 取帧。电梯井暂为静音，雾渡保留原声。

R4 留档：[上井](../../../production/reviews/fog_ferry_r4/Turkon_Shaft.mp4) · [入井](../../../production/reviews/fog_ferry_r4/Turkon_Well.mp4) · [单船](../../../production/reviews/fog_ferry_r4/Turkon_Ferry.mp4)。R3、R4 的楼层指示和跳跃参数不再沿用。

## R3 阿折候客

旧版留档：[单人雾渡](../../../production/reviews/fog_ferry_r3/FogFerry_AZhe.mp4) · [四人双船](../../../production/reviews/fog_ferry_r3/FogFerry_party.mp4) · [旧观景梯](../../../production/reviews/fog_ferry_r3/AZhe_lift.mp4) · [走测与边界](QUAYSIDE.md)。

## R2 单人留档

参考[月牙汀](../../../production/reviews/rain_quay/strandC_bank.png)的低机位、青石桥和隔雾灯火。B 混合去程；C 同一底片换玉米。B/C 自动开播，F 只重播去程。`Play.cmd corn manual` 可试旧版实时单人候船。下方为 R2 记录，不含阿折。

R2：[实时 1080p60 去程](../../../production/reviews/fog_ferry_r2/FogFerry.mp4) · [实时 1080p60 返程](../../../production/reviews/fog_ferry_r2/FogReturn.mp4) · [混合玉米 900p60](../../../production/reviews/fog_ferry_r2/FogHybrid.mp4) · [原声](../audio/exports/ambience/fog_ferry.wav) · [去程分镜](../../../production/reviews/fog_ferry_r2/contact.png) · [返程分镜](../../../production/reviews/fog_ferry_r2/back.png)

同机位对照：[原片 0550](../../../production/reviews/fog_ferry/live/0550.jpg) / [R2 0550](../../../production/reviews/fog_ferry_r2/live/0550.jpg)。本轮不替换原片、音频、角色共享动作或正式入口。

## 镜头与复听清单

- [x] 发现：只在第二地块留线索；战斗中无效。第一地块不能砍、射或按住互动提前打开。打开后双方通行，小地图才画连线。
- [x] 候船：石阶浸水，绳索牵动铜环，石栏退开；先见灯再看见篷。无人掌舵。
- [x] 登船：移除搭板。[收腿越舷](../../../production/reviews/fog_ferry_r2/live/0292.jpg)、[落地屈膝](../../../production/reviews/fog_ferry_r2/live/0323.jpg)、[回弹与波环](../../../production/reviews/fog_ferry_r2/live/0341.jpg)。船头俯仰、船身横摇、吊灯摆动随之衰减。
- [x] 离埠：低机位保留柳枝、青瓦、荷叶和桥灯。回望船尾，水波离开船身继续传播，影响水面高度、倒影和碎沫。
- [x] 进洞：[前篷留光](../../../production/reviews/fog_ferry_r2/live/0596.jpg)，进桥后渐隐。御器避开木叶面部和吊灯，法棍与玉米分开调姿。
- [x] 换岸：拆掉旧圆徽、绑柱、横杠。实体铜字和细纹桥石共用侧光，[暖黄](../../../production/reviews/fog_ferry_r2/live/0640.jpg)过渡到[冷白](../../../production/reviews/fog_ferry_r2/live/0683.jpg)，返程反向。实心桥身遮尽画面时才切景。
- [x] 抵达：蹬船跳回石阶，实时版停靠后水波继续散开。重走不再演发现。
- [x] 音源：保留原水声和绳环声。未添加音乐、提示铃或独立落脚声，未改 WAV。
- [x] A/B：R2 重烘无人的空船，混合玉米版完整走过 1080 帧。只用 R2 底片，不能与 R1 搭板镜头混用。
- [ ] 设计者复看：落脚重量、进洞前晨光亮度、字形辨识与留镜长短、原水声与新动作的贴合度。

## 试镜笔记

2026-12-27。独立单人段落，木叶、法棍/玉米来自现有 ActorView。`take.gd` 在镜头内叠加跳跃姿势、御器和阻尼摇摆；`skiff.gd` 分出篷布受光层；`scenery.gd` 和 `river.gdshader` 按 24 个历史航迹样点、脚下冲量及岸边反射驱动 8 厘米局部水面网格。这是可重复的行波近似，不是刚体与流体双向求解。`foundry.gd` 用变宽曲线生成有倒角的 Turkon 船形字，T 是篷顶和立柱，篷下挂灯，斜桨越过船舷；`quarry.gdshader` 区分铜、石与灯芯。

正交相机，15 度候船，离岸降至 8.6 度，视高 5.47 → 7.74 米；第 11 秒收至 3.73 米（16:9），7.5 米宽的桥墩完全覆盖，两岸同一帧切换。避免同时绘制两套场景。试值非冻结规格。

| 首程秒数 | 检查点 |
|---|---|
| 0–1.69 | 0.62 秒右侧绳环短触，退栏。不要做成奖励铃。 |
| 1.69–4.48 | 灯从雾左侧先到，3.77 秒起余晃，木叶俯身蓄力。 |
| 4.48–6.10 | 起跳，5.24 秒落甲板，上下震荡、转身。手脚相对甲板计算，不让航速驱动跑步。 |
| 6.10–9.96 | 拉远转向桥腹，再转回侧视。第 550 帧保留原构图。 |
| 9.96–12.50 | 水声收窄、短反射，镜头稍放慢，船速不变。10.48–11.52 秒桥面交光，11 秒换景。 |
| 12.50–18 | 船离桥，冷暖招牌落到水上。16.56 秒蹬船，17.32 秒落岸。 |

返程和重复去程跳过开头 3.75 秒。实机使用 [Earshot 离线音源和混音工程](../audio/source/ferry_foley.py) 输出的一条定时立体声，视频封装用同一 WAV，不是录音设备回录。48 kHz PCM16，RMS -30.07 dBFS，峰值 -10.79 dBFS。右声道铜环单独声部 100 ms 窗最大 RMS 比首秒水声对应指标低 7.17 dB。首次混响让洞内高出约 10 dB，改为按水声归一反射能量。制作和来源见 AMB-FOG-FERRY-01。固定镜头的预混不替代正式环境声空间混音和互动声。

## R2 走测

本机 `watch.gd -- check` [1600×900 法棍](../../../production/reviews/fog_r2_check.log)、`-- check corn` [1680×720 玉米](../../../production/reviews/fog_r2_wide.log)、`-- check hybrid` [1600×900 混合](../../../production/reviews/fog_r2_hybrid_check.log) 均为 0 失败。三轮 F、重复输入、声音启动、落点；实时另验第 11 秒遮挡以及每秒 60 次采样的越舷、站位、灯罩净空。

| 方向 | 甲板落脚点下沉 / 随后回弹 | 鞋底至船舷最小高度 | 法棍 / 玉米轴线至灯罩最小距离 |
|---|---|---|---|
| 去程 | 17.4 / 20.3 cm | 55.6 cm | 33.2 / 34.2 cm |
| 返程 | 16.8 / 19.5 cm | 56.0 cm | 30.5 / 29.4 cm |

鞋底按踝点减踝高估算；灯罩按半径 34.4 cm 球估算，武器按轴线段估算。数值不等价于逐三角形碰撞检测。`film`、`return film`、`hybrid corn film` 审片均为固定 60 Hz 步进，不能据此推断实际帧率。

## R1 性能留档（非 R2 测量）

本机 RTX 5080 Laptop、D3D12 Forward+ 调试版，1600×900、4×MSAA，关闭垂直同步。两版各一次，预画 12 帧，按单调时钟运行 18 秒，记录 `_process` 回调间距，不含录制、加载及战斗。不是显示器实呈或低配性能结论。

| 模式 | P95 / 最长间隔 ms | 大于 16.67 ms | 观察 |
|---|---:|---:|---|
| [实时](../../../production/reviews/fog_live.log) | 2.606 / 5.569 | 0 | 角色与甲板同场受光、参加倒影；建议作为正式方向 |
| [混合](../../../production/reviews/fog_hybrid.log) | 1.933 / 4.327 | 0 | 1080 张全部解码；每秒最多 60 个不同位置，更多回调只是重复帧 |

## 复现与边界

R2 混合版的 1600×900 JPEG 底片 `fog_ferry_r2/canal.pack` 为 443110269 字节，约 423 MiB，留在宿主机审片目录，不入包。预读 5 帧，后台解码，按同一时码驱动实时木叶和武器。遮挡用近桥墩投影近似，没有逐像素深度，人物只有脚底接触阴影，不参与水面倒影，衣角雾感与实时版有差异。只验证这一条去程，不代表视频硬解或最终压缩方案。

宿主机在候选仓运行 `../Godot_v4.7.2-stable_win64_console.exe --path turkon --resolution 1600x900 --fixed-fps 60 --script ../production/fog_ferry/watch.gd -- bake` 生成底片。重录前归档原片。换 `film` / `return film` / `hybrid film` 输出审片序列。测间隔必须去掉 `--fixed-fps 60`，加入 `--disable-vsync`，参数 `measure` 或 `measure hybrid`。**Claude 虚拟机不运行上述命令。**

R1 地牢 `rules_test.gd` 20 项、早市 `room_test.gd -- floor whole seed=21` 5 项、百货 `theme_test.gd -- floors=3,7,11` 3 项通过；无画面模式有系统证书提示。本轮不改动地牢，未重跑这些测试。

此前进入随机地牢的改动只有第二地块独占暗门触发、第一地块取消旧线索及对应走测。整层仍沿用原有走廊和重开规则。后续接入要把真实队伍和武器、倒地随行、多人登船与中断、按地块生成的岸景、宽高比和落点衔接一起验收。R3 的两条路线只在生产样片可用。
