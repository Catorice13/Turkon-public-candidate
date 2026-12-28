# R9 双地块单向门与接待房 | 2026-12-28

设计者已通过 R9 通行镜头。当前仍为 Production 联调，不将未验收资源搬入 `turkon/`。**不是独立游戏控制器**。[INT-02 正式整合](../../docs/handoff/2026-12-28-整合总交接.md)以 [connected.gd](../room_layouts/connected.gd) 的整层流程为准，不能把 `quayside.gd` 装进关卡当作玩家控制。

## 入口

`Play.cmd` 选择 G 或 H，然后 0 随机层起点、1 第一侧封锁、2 第二侧开放接待房门外、3 第一侧单向门。也可 `Play.cmd floor morning seed=33 focus=second` 或 `Play.cmd floor mall seed=78 focus=outward`。定位不会解锁或清怪，仅第一层生效。未清房间要先打完。菜单 A/D/E/F 是导演审片，固定候场，直接按 F 交谈；能审反向片段，不表示地牢可以逆向首发。B/C 是 R2 混合实验。

| 路线 | 第一地块的单向门 | 第二地块：初始就能走进 | 第一地块：首次抵达才解封 |
|---|---|---|---|
| G | 早市镜面水粉转（倒影翻转） | 百货电梯间，乘梯上行 | 早市井院撤摊，可跳井下百货 |
| H | 百货上行自动扶梯 | 早市船埠，乘雾渡 | 百货船厅拆警戒带，可乘船回早市 |

第一侧只有封路物，互动只说「前面的区域以后再来探索吧！」。第二侧没有封路提示、可疑墙和发现进度。进房走到阿折身边，按 F、手柄 X 或小键盘 0 交谈，救援优先。挥击、射击、长按、交谈、取消、登乘和在途均不撤障。抵达才解锁，整队含倒地成员落在另一侧接待房里，阿折换当地衣装等候。可以走出房间，也可以松开再按互动返程。重开或换层重新按表初始化。

## 正式整合边界

1. `connected.paired` 使用既有 `FloorMaker` 和两份主题母板，按 `room.plot` 选陈设和遭遇。原图若不满足两厅净空或单向门连续直段至少 9 米的要求，[reception.gd](../dungeon_floor/reception.gd) 按输入种子确定性重选，最多 256 次，最后使用已验默认规则布局。两种顺序地图指纹相同，但可能与旧版同号种子不同。不要把这一筛选写进单主题白盒。生成目前计算两份同种子陈设；正式注册主题时可以在共用图纸上按地块执行陈设。
2. [transfer.gd](../dungeon_floor/transfer.gd) 只对双主题接管 `SECRET`，不走白盒砸墙逻辑。图上仍是一条边，物理上旧走廊拆除，两端各有独立的 10.4 × 8 米用地和 2.4 米门廊，水道和设备占用部分用地。`stop_of` 标识接待厅，战斗仍按原房间触发。`link.a` 是第一块，`link.b` 是第二块，`accessible` 不等同于 `world.secret_open`。`passage_closed`、`passage_talk` 为交互请求，`finish_passage` 在过场结束消费一次出发请求，首次只接受 b 端到达；`world.open_secret()` 后用 `relocate` 落在厅内，刷新单向挡板和地图。小地图先只画已探索到的第二侧接待房，解封后画两个独立的房间，不画贯通走廊。
3. 对照 `c8cbbde`，没有改木叶的共享步态、骨骼、移动参数和设备映射。旧 R4/R5 的问题是试镜用方向向量直接移动，改用 `BODY.walk` 后仍绕开加速、朝向和碰撞。这段自由移动已经删除。探索完全沿用 `whitebox_room/room.gd::advance → DeviceInput.read → DungeonSession.step → Battle.step → Fighter.step → ActorView.present`。其他会话的道具和受击残影改动保留。
4. [paired_view.gd](../room_layouts/paired_view.gd) 和 [reception_view.gd](reception_view.gd) 把两间接待房放在地牢世界里。装层期间预建独立演出世界，平时不更新；席位、外形或基础武器改变时，下一次交谈重建。演出暂挂整层步进，拦下切层和加入输入。`Take` 按席位读取角色外观与基础武器，演出中的步频、跃起、落船姿态只给视觉替身。调味料和道具仍在原实体上，不在特写里复制战斗特效。未接联网协议或正式主菜单。
5. 早市及百货登船台旧踏板后沿 `z=-2.441`，与岸砖 `z=-2.2715` 同高重叠。新踏板后沿 `-2.269`，保留 2.5 mm 砖缝，前沿和跳板落点不变；踏面与相邻砖同材质和倒角，深色基石退到踏面下方。
6. [outward.gd](../dungeon_floor/outward.gd) 只看第一块。早市用原 `Flip` 翻转，水镜与上岸露台间另有实体隔断，站进水镜才触发。百货用原 `Riser`、`RiserView` 和 `battle.travel`，换成无中隔的整幅单向上行梯级；沿用原地牢过线后半秒带人。梯级和双脚共用同一时钟。物理仍是平面，坡面采用表现层相对高度，未验证所有战斗特效在坡上时的高度。

## 镜头交接

- [x] 不再单独摆放一艘常驻船。两端调用演出 `Scenery.dock / stands / waiting_area`、`Landing`、`Well`。船从镜头前方来去，阿折、登船踏板、井口和门槛在两个坐标系里位置一致。地牢只补侧门、边栏和有限地基；长河、拱桥、商铺远景和井院后排仍按镜头取舍，不把跨越其他房间的大面积布景或碰撞照搬进来。
- [x] `Reception.from_stage` 将演出坐标变换到随机朝向的地牢接待房。`connected._match_shot` 同步两台正交相机的焦点、朝向、可视高度和近裁面，再短暂叠化光照及远景。F 由实景推进；Esc 沿原路退回，不提交出发。抵达后，按席位将 `movie.positions` 变换后交给 `finish_passage`，不能重新按 NPC 默认阵列摆人。等船离开再拉回，不用遮黑。HUD 跟随镜头收放。
- [x] R9 百货 [corner.gd](../room_layouts/corner.gd) 与 [corner.gdshader](../room_layouts/corner.gdshader)：角色共用，两个相机同步；百货和早市各有图层、环境与光照，早市石阶和铝梯共用 `Riser` 位置、时间和海拔。玻璃、梁、灯槽和实心转角共用扶梯中段的世界锚点，在屏幕空间合成，不加碰撞。正交镜头沿梯向有前景视差，横穿梯级时与栏杆等量移动。竖向按实际俯角和楼层高度投影。
- [x] 整合时保留 `PartyCamera.advance → paired_view.present → corner.frame → corner.compose` 的次序。**切边只看共用相机，不用玩家过线事件、计时器或自动补完。** 过线只约束通行。冲出走廊时如果镜头仍在转角前，让相机追上再停用第二视图。折返时同一机位应看到同一转角。松手不等于停镜，扶梯仍以 1.5 米/秒带人。
- [x] 早市水镜只先在倒影层显示目的露台，不让整间百货房倒挂穿入前景。浪峰遮住换光，原 `Flip` 完成落地。中庭背景按带有偏移的光学中心摆放，避免水镜回正时底边透空。单主题 `undertow` 的新增开关默认关闭。
- [ ] 设计者验收：不同朝向、队员分散或加入后首谈、低配显卡扫过时的峰值开销。画面检查不等于实机帧率测试，尚未覆盖全种子和全程战斗。

## 声音

[lift_foley.py](../audio/source/lift_foley.py) 在本机 Earshot 环境离线生成到站、滑轨、曳引、出水与入水五份双声道 WAV，授权行见 `audio_license_manifest.csv` 的 `SFX-SHAFT-*`。单次 CC0 `elevator/ding` 激发薄板和空腔，左右不同的早反射及衰减尾音已预混，不再走战斗混响。铃声单独最强 100 ms 为 -19 dBFS，420 Hz 以下约 8.9%。[lift_audio.gd](lift_audio.gd) 正向播放两种方向的时间表，入井与出水分开，与镜头共用 `Lift` 时钟。单个音源最多 4 声部，50 ms 冷却，变速幅度 1.5%。雾渡仍用原 `fog_ferry.wav`。

审片录制以固定 30 Hz 导出画面与 `mix.json`，再将同一份事件表、随机变速和增益传给 `lift_foley.py <mix.json>` 混音，与画面封装。不是声卡录音。[百货上行](../../../production/reviews/fog_ferry_r6/Turkon_Ascent.mp4) · [早市下井](../../../production/reviews/fog_ferry_r6/Turkon_Descent.mp4) · [到站铃](../audio/exports/ambience/shaft_bell.wav)。待设计者复听。

## 回归

- 原白盒 `dungeon_floor/tests/rules_test.gd` 20 项通过，`tests/connection_test.gd` 64 项通过。覆盖第一侧拒绝、错误出发端、第二侧初始可走、救援、倒地成员、取消、抵达解锁、双向、重开与换层。
- `tests/space_test.gd` 检查 200 个输入种子的净空及开局碰撞；`tests/landing_test.gd` 24 个种子两种顺序、两端各 4 个落点，384 次检查通过；同种子两种主题顺序地图指纹一致。`route_test`、`stride_test`、`berths_test`、`shaft_test` 通过。
- **仅设计者的 5080 机器**跑 `tests/floor_play.gd`、`quayside.gd -- proof/film`。Claude 虚拟机不要运行图形回归和任何压力测试。两种顺序均跑单人、四人。测试脚本定位到各门外并标记相邻战斗已清，使用移动输入走过门洞和尝试逆行，键盘触发对话、取消、确认和换层；检查在途封锁、抵达后小地图、步行离厅再回厅、原队伍与武器调味料保留。不代表从出生点完整打通一层。
- R9 仅改扶梯镜头。`floor_play.gd -- mall seed=2010694893 crew=1 outward_only record` 可只录单向门。单人定镜下模拟越线和离廊，单独前后移镜各 0.25 米，验证切边反向等量、回位时窗框和接缝复原；再实走逆行和冲刺。16:9 原种子单人、78 四人另含雾渡往返和换层；16:10 种子 33、21:9 种子 1、16:9 种子 2 仅跑单向门。五组通过，单人冲刺时 `progress` 最大变化 0.02965 以内/物理步。见 [R9 审片目录](../../../production/reviews/fog_ferry_r9/) 和 `E:/Turkon/production/reviews/r9_{final,h4,16x10,21x9,long_final}.log`。
- R8 实机 G：`morning seed=33` 单人与四人；H：`mall seed=2010694893` 单人、`mall seed=78` 四人，另测 `mall seed=33` 单人 16:10。用 `floor_play.gd -- mall seed=2010694893 crew=1 record` 可取帧。单人测扶梯退回与闪避，检查同一帧两侧踏面高度、过渡结束停用第二视图；四人复查水镜落地背景覆盖。交接以两镜头投影脚下坐标误差 <0.1 像素、恢复控制后与阿折的相对位置误差 <4 厘米为断言，不代表骨骼、服装、武器每个像素都相同。详见 [R8 审片目录](../../../production/reviews/fog_ferry_r8/) 与宿主机 `E:/Turkon/production/reviews/r8_{g1,g4,h1,h4,dash}.log`。
- 待排查：D3D12 退出时报告 7 个 Texture RID；同机原百货 `preview.tscn -- mall seed=78 cold` 不进演出也报告相同数量（`r6_control.log`）。未确认根因，不能据此断言反复换层无泄漏。
