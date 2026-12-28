# 战斗房空间样板 | 早市与百货美食广场

**双地块联调**：[暗门 Play.cmd](../fog_ferry/Play.cmd) 的 G/H 进入 `connected.tscn`，沿用这里的战斗房、输入和整层生成。原单主题审房与性能入口不变。[规则、验证与交接](../fog_ferry/INTEGRATION.md)。

Production / Preview。独立入口，未替换正式场景。早市与百货各 4 组，每组 3 款战斗房，共 24 款；不含独立试模、事件房、首领房。设计者喜欢空石埠，尤其是月牙汀的探索视角；这次的用餐区和中庭活动台待审。沿用当前默认的新木叶和法棍，不替换模型、动作或切换逻辑。

**双击 `Play.cmd` 选 `9`，再按 `0` 从头走完整层，或 `A` 至 `F` 直达新房。** 种子 43 一层含六款新房、冰轨取餐和草莓旋台。命令行 `Play.cmd mall seed=43 focus=LA`，另五间分别换 `LB`、`LC`、`HA`、`HB`、`HC`。[六间原声走测与战斗](../../../production/reviews/mall_galleries/MallGalleries.mp4)，每 11 秒换房。六间的实机画面和走测见下方「用餐区与中庭活动台」。

**遮挡约定：** 早市与百货的局部虚化只跟随玩家，每位本地玩家各自生效。敌人允许在掩体后伏击，不给敌人独立开洞。没有开启虚化材质的房间仍保持实体。此规则同样适用于单独的百货扶梯预览；不改碰撞、预警或伤害规则。

**试玩画质：** `Play.cmd morning seed=55 focus=SC fps=144 msaa=2`。`fps` 可选 `0`（不加引擎上限）、`60`、`90`、`144`、`240`、`300`；垂直同步仍按原项目。`msaa` 可选 `4`（默认）、`2`、`off`。只对本次预览生效，不改 60 Hz 物理步、不写入正式设置。

### 整合前回归

**性能工作只在设计者的 RTX 5080 Laptop 宿主机进行，Claude 虚拟机禁止启动本文所有压力测试（包括无画面模式）。** 入口检查机器名与 Git 忽略的本机许可，图形采样另核对实际适配器。误启动保护不用于安全认证。压测不挂日常测试、编辑器、CI 或游戏入口。

宿主机双击 [Pressure.cmd](Pressure.cmd) 选 `R`，或运行 `Pressure.cmd regression`。不要录屏、切换窗口、改画质或同时运行其他重负载。`D` 才是下方历史专项的选房、MSAA 和 `1` 至 `4` 诊断菜单，旧探针可替换 HUD、角色特效、镜头等，不用于回归验收。

1. [实景采样](tests/perf_run.gd) 加载当前 `Play.cmd` 的 `preview.tscn`，由原 `_physics_process` 驱动，旁路记录帧与物理步，不替换 HUD、相机、角色、敌人或特效。不记录试玩日志和实时帧率字样。整合后必须切换到正式场景另建基线，此处还没有正式战斗层、事件房或最终 UI。
2. [测试配置](tests/pressure_case.gd)：月牙汀 55、水车磨坊 21、橘光放映厅 43。四人同屏全法棍，十二敌，每人四件商场道具、三种酱。自动输入，测试专用加厚血量、触发概率调满。每房独立启动，交错三轮，预跑 150 步、计 480 步，1080p、4× MSAA、60 Hz 物理、不锁帧。仅衡量这段战斗，不等同于终局或进层加载时间。
3. [回归脚本](tests/performance.ps1) 在宿主机外层 `production/reviews/performance/` 留存每轮日志、`summary.json` 和比较结果。仅首次用 `Pressure.cmd baseline` 显式建档，已存在时拒绝覆盖。更换实际场景、驱动后端、引擎、设备、构筑或战斗计数时先核对差异，需重建时由宿主机负责人先归档旧基线，不能通过重录消除告警。
4. 退出码 `0` 为相对检查通过，`1` 需复查，`2` 为未授权、输入不完整、引擎错误或不可比。每项取三次中位数。试行告警：FPS 下降超过 15%，P95、含更新帧 P95、物理回调段 P95、主视口 GPU 或绘制次数上升超过 15%，P99 上升超过 20%，超过 6.94 ms 帧占比增加超过 10 个百分点，或最慢帧中位超过 25 ms。并非正式帧率承诺。`spikes` 单列超过 16.67 ms 的帧、所在步、物理回调与绘制墙钟时间及最后一步事件；`resources` 记录初、中、末三个快照，不据此断言泄漏。
5. 首次接入正式 HUD 时先核实输出的 `OBSERVE` 场景和 HUD 路径。保留小地图按状态更新、飘字复用和可读性检查，不冻结占位布局、字体或 Label3D 技术选型。自动测试不取代实际试玩，特别检查第一次道具转弹、冰冻、多人触发、换层以及进场等待。

#### 2026-12-27 收尾结果

Godot 4.7.2 调试版，D3D12 Forward+。三列按 [原始基线](../../../production/reviews/performance/20261227-031427-301-Baseline/summary.json) → [回归一](../../../production/reviews/performance/20261227-031817-305-Regression/summary.json) → [回归二](../../../production/reviews/performance/20261227-032145-661-Regression/summary.json) 排列，每个数为三次中位数。`最慢帧` 是每段最慢帧的中位数，不是 P99。

| 房间 | 平均 FPS | P95 ms | 主视口 GPU ms | 最慢帧 ms | 命中 / 弹丸峰值 / 触发 |
|---|---:|---:|---:|---:|---:|
| 月牙汀 | 329 / 220 / 248 | 6.46 / 6.65 / 7.27 | 1.95 / 3.10 / 2.56 | 10.91 / 11.19 / 11.61 | 225 / 18 / 176 |
| 水车磨坊 | 312 / 202 / 243 | 6.67 / 7.31 / 7.83 | 2.01 / 3.28 / 2.47 | 36.38 / 11.09 / 11.98 | 343 / 27 / 199 |
| 橘光放映厅 | 362 / 262 / 277 | 6.00 / 6.42 / 6.76 | 1.96 / 2.76 / 2.59 | 37.73 / 10.02 / 9.82 | 107 / 26 / 131 |

**局部卡顿修复，整体回归仍为 REVIEW。** 原先加入道具晚于开场预热，首次完闪转弹才构造巧克力幻影。现在 [preview.gd](preview.gd) 把本层四道具交给 [warm_up.gd](../whitebox_room/warm_up.gd)，沿用原资源收集、复用和归还流程。预备 4 个友方幻影，不限制并发。首个采样点约增加 10 MiB 显存及 212 个节点，成本前移至加载期，未测完整加载时间。正式接入按已持有和本层可获得清单准备。

宿主机 `powershell.exe -NoProfile -File tests/performance.ps1 -Mode WarmCompare` 的[关、开、开、关对照](../../../production/reviews/performance/20261227-032514-592-WarmCompare/control.json)：首次转弹帧，磨坊第 213 步为 42.154 / 7.773 / 7.116 / 40.164 ms；放映厅第 266 步为 40.959 / 6.538 / 7.271 / 37.742 ms。两次常规回归共 18 段均无超过 16.67 ms 的帧，战斗计数未变。`late_items` 只在诊断对照取消道具预热，不用于建档。

[告警一](../../../production/reviews/performance/20261227-031817-305-Regression/comparison.txt)、[告警二](../../../production/reviews/performance/20261227-032145-661-Regression/comparison.txt)：三房平均 FPS、GPU 均触发复查，第二组磨坊 P95、含更新帧 P95 和超 6.94 ms 比例也报警。同版本 GPU 时间波动大，交替实验能定位首次转弹卡顿，不能排除持续负载变化。保留原基线与告警，未放宽阈值。百货退出仍报 7 个 Texture RID，未证明跨层持续泄漏；无画面运行有系统证书提示。整合后先核实实际负载、机器运行状态和发布构建，暂不继续优化占位 UI。

宿主机无画面检查 `godot --headless --fixed-fps 60 --path turkon --script ../production/<目录>/tests/<脚本>`：`room_layouts/item_warm.gd` 修前 4 项失败，修后 `-- morning seed=21`、`-- mall seed=43` 各 9 项通过；`foe_feedback.gd` 19、`morning_room/room_test.gd -- warm` 2、白盒 `mall_item_test.gd` 47、`enemy_view_test.gd` 38、`enemy_test.gd` 44、`look_input_test.gd -- room` 34，另单独跑 [trigger_bench.gd](../../../production/reviews/performance/trigger-bench.log) 3，合计 205 项通过。后者是规则侧合成测试：四人 24 敌、每人 8 件强制连锁，最慢 11.8 ms、最长延后 5 步；16 件最长延后 14 步。不是终局可玩构筑。另做 `-Mode SelfTest`、非本机标记拒绝、无画面采样拒绝和已有基线保护检查。

### 节点同步与界面

2026-12-27。沿用下方「渲染专项」的 `Pressure.cmd` 末项 `4`，1080p、4× MSAA、四人十二敌、每人四道具三酱、预跑 150 步计 480 步。只改预览表现和测试，未把更多工作转给 GPU，未降低画质或限制特效。**本轮能复现的是局部耗时下降，独立启动的平均帧率未证实提高。**

| 同机本轮基线 → 最终单次 | 平均 FPS | P95 / P99 ms | 超 6.94 ms | 主视口 GPU 均值 ms | 地图绘制脚本 ms/帧 |
|---|---:|---:|---:|---:|---:|
| 磨坊 [前](../../../production/reviews/mall_galleries/sync-mill-base.log) / [后](../../../production/reviews/mall_galleries/sync-mill-final.log) | 303.6 → 288.0 | 7.28 / 8.12 → 7.45 / 8.58 | 9.55% → 9.95% | 1.994 → 2.047 | 0.264 → 0.0073 |
| 放映厅 [前](../../../production/reviews/mall_galleries/sync-mall-base.log) / [后](../../../production/reviews/mall_galleries/sync-mall-final.log) | 361.4 → 344.8 | 6.13 / 6.86 → 6.43 / 7.65 | 0.83% → 2.62% | 1.963 → 1.967 | 0.204 → 0.0051 |

基线已有上一轮优化。独立启动间有波动，测试探针也有增补。最终磨坊 229 / 478 个含更新帧超时，无步 0 / 1824；放映厅 72 / 479 和 0 / 2274。两场命中 / 弹丸峰值 / 触发分别始终为 343 / 27 / 199 和 107 / 26 / 131，遮挡只跟四人。不能用平均值承诺稳定 144 帧，也不能推断其他显卡。

- `dungeon_floor/view/mini_map.gd`：已知房间、暗门、层图或缩放变化才重建底图，移动只平移底图，按原坐标重画文字和队伍。静止时也检查倒地、换色、进出队和界面大小。原先每个渲染帧重画，最终两组预热后底图均重建 0 次，文字与标记分别重画 479 / 480 次。上表仅统计绘图回调，不含 `_process`。
- 命令行在 `render` 后追加 `map_ab`，同场每 15 步交替正常复用 / 强制重画 / 强制重画 / 正常复用，循环八遍。对比的是**分层后强制重画和复用**，不是重跑旧版，也不是逐帧相同的战况。含更新帧整帧中位数（强制 → 复用）：磨坊[首次](../../../production/reviews/mall_galleries/sync-mill-ab.log) 7.077 → 6.918 ms，[复测](../../../production/reviews/mall_galleries/sync-mill-ab-repeat.log) 6.936 → 6.724；放映厅[首次](../../../production/reviews/mall_galleries/sync-mall-ab.log) 6.189 → 6.000，[复测](../../../production/reviews/mall_galleries/sync-mall-ab-repeat.log) 6.231 → 6.035。无更新帧的绘制前耗时也下降，但绘制阶段变长，整帧没有相同收益。
- `whitebox_room/view/numbers_view.gd`：在 96 个池化 Label3D 内只交换空闲、文字和样式完全一致的标签，保留先后顺序、同目标合并行、动画和高度。`SYNC` 的 `one_text` / `many_text` 是新起一条 / 多条飘字时，从本步统计结束到 HUD 开画的区间中位数，包含其他回调，不是纯字形计时。[磨坊改飘字前](../../../production/reviews/mall_galleries/sync-mill-details.log) 0.262 / 0.343 ms，最终 0.111 / 0.213；[放映厅改飘字前](../../../production/reviews/mall_galleries/sync-mall-details.log) 0.231 / 0.304，最终 0.109 / 0.200。多条样本少，放映厅仅 19 帧。

`SYNC` 是测试侧墙钟区间（中位数 / P95）。`before` 从最后一次 `_tick` 末尾（无步时从上次绘制结束）到 `process_frame`，`process` 到高优先级数值的末尾 `_process` 探针，`after` 再到 `frame_pre_draw`。其余字段是重叠的子区间，不能相加。`post_queue` 从测试延迟标记起算；`transforms` 只测 `advance` 两侧标记的变换通知间隔，磨坊 / 放映厅分别 0.109 / 0.095 ms；最后一个通知到 `process_frame` 尚有 0.391 / 0.389 ms，未定位为骨骼或物理引擎。HUD 本体另有约 0.55 ms/次，下一步优先拆分常驻文字和动态反馈。`extra_steps` 为同一渲染帧内的额外物理步数。

复验：候选仓执行 `godot --path turkon --resolution 1280x720 --fixed-fps 60 --script ../production/room_layouts/tests/map_cache.gd -- out=E:/Turkon/production/reviews/mall_galleries/sync-map`（原版用 `record` 另存基准，不覆盖对照图）。[地图 19 项](../../../production/reviews/mall_galleries/sync-map-final.log)，十个状态全图零差异。`--resolution 1280x720 --disable-vsync --max-fps 0 --script ../production/room_layouts/tests/floating.gd` [飘字 7 项](../../../production/reviews/mall_galleries/sync-floating-varied.log)，三组轮换、每次 12 条、两种模式各 48 次，从提交到延迟标记中位 633 → 80 微秒，样图零差异。这是重复数字测试，不代表任意文本或整帧。

`godot --headless --fixed-fps 60 --path turkon --script ../production/<目录>/tests/<脚本>`：`dungeon_floor/rules_test.gd` 19、`whitebox_room/look_input_test.gd -- room` 34、`mall_room/lift_test.gd` 20、`morning_room/room_test.gd -- play flip` 20、同脚本 `-- floor whole seed=21` 5，合计 98 项通过。两房 `render check cold` 通过。手动复核四人同屏开启大图、暗门前后、连续触发同伤害、扶梯高度和切层。百货退出仍报 7 个 Texture RID，无画面仍有系统证书读取提示。

### 渲染专项

2026-12-27。`Pressure.cmd` 选场景、MSAA 后按 `4`。候选仓：`godot --path turkon --resolution 1920x1080 --disable-vsync --max-fps 0 --script ../production/room_layouts/tests/pressure.gd -- morning seed=21 mill render`，放映厅改 `mall seed=43 render`。Godot 4.7.2 调试版、RTX 5080 Laptop、D3D12 Forward+、4× MSAA。四人全法棍、十二敌、每人四件商场道具和三种酱，直接开始这一组，预跑 150 步、计 480 步。与 `3` 的连续重开顺序、随机进度不同，只比较 `4` 自身。未做发布构建、低配机或终局完整构筑验收。

| 同机单轮，改前 → 改后 | 平均 FPS | P95 / P99 帧时间 ms | 超 6.94 ms | 敌人表现 ms/步 | 平均绘制次数/帧 |
|---|---:|---:|---:|---:|---:|
| 磨坊 [前](../../../production/reviews/mall_galleries/render-mill-base.log) / [后](../../../production/reviews/mall_galleries/render-mill-dots.log) | 157.7 → 235.0 | 11.23 / 12.52 → 8.38 / 9.34 | 37.67% → 25.09% | 0.841 → 0.659 | 2086 → 1446 |
| 放映厅 [前](../../../production/reviews/mall_galleries/render-mall-base.log) / [后](../../../production/reviews/mall_galleries/render-mall-dots.log) | 216.2 → 277.8 | 10.32 / 11.72 → 7.53 / 8.39 | 27.74% → 12.89% | 0.870 → 0.713 | 1117 → 1118 |

磨坊前后命中 / 弹丸峰值 / 触发为 343 / 27 / 199，放映厅为 107 / 26 / 131；玩家遮挡均只跟踪四人。`PARTS` 按三只同型敌人合计，`edges` 已包含在相应敌人内。`DRAW` 是 `frame_pre_draw` 到 `frame_post_draw` 的墙钟时间，含引擎绘制与可能的等待，不等于纯驱动提交。`other_median` 是两次绘制间扣掉 `advance()` 后的其余耗时，含界面回调等。各视口 CPU/GPU 采样可能滞后，不相加。主视口 GPU 均值磨坊 2.282 → 2.356 ms，放映厅 2.303 → 2.352 ms；不能把整帧收益描述成主视口着色加速。

- 敌人：120,960 次潜在逐网格写入中，磨坊只有 4,015 次、放映厅只有 2,554 次对应闪白或冻结状态变化。`foe_view.gd` 仅重绑变化部分，冰冻渐隐仍连续。磨坊[仅改材质](../../../production/reviews/mall_galleries/render-mill-overlay.log)后，有更新帧绘制阶段中位数 4.297 → 3.198 ms。甜筒跳过未变的表情，千层面撕边保留 576 个三角形，由 1,728 个顶点改为 370 个独立顶点加共享索引；五个姿态的展开位置与法线哈希一致（1027392547），芝士膜仍不描边。
- 早市：`mirror.gd` 每次场景更新请求一次反射，有物理插值时保持每帧刷新。2304 × 1296、4× MSAA 和镜像相机不变，波纹和雾仍随主画面流动；镜中蒸汽等按场景步采样。`MIRROR requested` 按更新帧和模式推算请求，非 GPU 计数器；磨坊 479 / 1,878。早期 `render-mill-reuse.log` 的 `refresh` 只测到节点属性，作废。独立验图见[复用检查](../../../production/reviews/mall_galleries/render-verify.log)、[月牙汀](../../../production/reviews/mall_galleries/render-cove.png)、[磨坊](../../../production/reviews/mall_galleries/render-mill.png)。人工复核时注意贴水移动、快速转向、翻转后首帧和水车倒影。
- 界面：[放映厅圆点改前](../../../production/reviews/mall_galleries/render-mall-hud.log)每次 HUD 重画 1.405 ms，改后 0.577 ms，均为 75 行字。小地图和战斗状态共用 `status_dots.gd` 的圆形网格。独立[圆点对照](../../../production/reviews/mall_galleries/render-pips-final.log)在 1280 × 720 下 64 枚圆点绘制中位数 742 → 27 微秒，8,997 个着色像素、零差异。此数值仅针对该测试图。

复验：`--headless --fixed-fps 60` 跑 `room_layouts/tests/foe_feedback.gd` 19 项，白盒 `enemy_view_test.gd` 38、`enemy_test.gd` 44、`mall_item_test.gd` 47、`look_input_test.gd -- room` 34，地牢 `rules_test.gd` 19，早市 `room_test.gd -- flip` 14、`-- floor whole seed=21` 5，均通过。另用窗口 `--resolution 1280x720 --fixed-fps 60 --script ../production/room_layouts/tests/reflections.gd -- morning seed=21 cold out=<绝对路径前缀>` 14 项通过；`pips.gd` 用窗口、不加 `--fixed-fps`。原[三段磨坊](../../../production/reviews/mall_galleries/render-mill-focus.log)本轮未复现粒子报错，未确认修复；百货退出仍有 7 个 Texture RID 警告，无画面仍有系统证书提示。慢帧仍集中在含战斗更新的帧，未达到稳定 144 FPS。后续再测物理步后的节点同步与不同机器负载。

### 武器特效专项

2026-12-27，预览层。`Pressure.cmd` 选场景、MSAA 后选 `3`。候选仓用 `godot --path turkon --resolution 1920x1080 --disable-vsync --max-fps 0 --script ../production/room_layouts/tests/pressure.gd -- morning seed=21 mill focus`，放映厅换 `mall seed=43 focus`。RTX 5080 Laptop，Godot 4.7.2 调试版，D3D12、Forward+、4× MSAA，未录屏。每段四人同屏、法棍，预跑 150 步再计 480 步。先四敌，再十二敌每人四件商场道具（复制规则、概率调满），最后再为每人加番茄、麻酱和沙茶；只在测试放开同酱限制。三段与旧 `compare` 的准备顺序不同，只比较同一模式。

`PARTS` 单位是每物理步毫秒，均值 / P95。用测试子类包住原 `present`；`link` 是手腕牵引，`trail` 是武器笔画和水滴，`actor_other` 是其余玩家表现（含武器和挂酱），`foes` 含敌人创建、表现及镜头战斗状态赋值，`effects` 从镜头更新结束到场景表现开始。整帧 P95 另按实时时钟统计。新算法复用索引网格，让顶点着色器按每段端点、角度和年龄展开轨迹。保留九段细分、原消散时长、上下两道酱沿、箭头、水滴和手腕牵引；未改判定、动作、灯光、倒影或预警，未加自动特效避让。

| 场面 / 负载 | 牵引 + 笔画均值 ms，前 → 后 | 整帧 P95 ms，前 → 后 | 平均 FPS，前 → 后 |
|---|---:|---:|---:|
| 磨坊 / 四敌 | 1.027 → 0.069 | 6.72 → 6.26 | 290.0 → 284.1 |
| 磨坊 / 十二敌四道具 | 1.310 → 0.088 | 9.79 → 9.60 | 203.8 → 197.4 |
| 磨坊 / 再加三酱 | 1.943 → 0.117 | 12.03 → 9.95 | 179.7 → 194.5 |
| 放映厅 / 四敌 | 1.231 → 0.073 | 7.51 → 5.59 | 332.3 → 384.9 |
| 放映厅 / 十二敌四道具 | 1.230 → 0.074 | 10.27 → 8.36 | 248.9 → 300.2 |
| 放映厅 / 再加三酱 | 1.933 → 0.112 | 12.15 → 9.14 | 209.3 → 276.5 |

原始日志：[磨坊前](../../../production/reviews/mall_galleries/vfx-before-mill.log)、[后](../../../production/reviews/mall_galleries/vfx-after-mill.log)、[后复测](../../../production/reviews/mall_galleries/vfx-repeat-mill.log)、[放映厅前](../../../production/reviews/mall_galleries/vfx-before-mall.log)、[后](../../../production/reviews/mall_galleries/vfx-after-mall.log)。各组前后命中、弹丸峰值、触发总数一致；三酱组磨坊 165 / 23 / 142，放映厅 135 / 22 / 163。磨坊三酱复测 0.123 ms、整帧 P95 10.24 ms、177.6 FPS；主视口 GPU 均值在两次优化后测量间从 2.000 变为 2.465 ms。脚本耗时下降可重复，平均帧率有波动，不能推算其他机型。两场三酱组首测优化后仍各有 479/479 个含更新帧超 6.94 ms；下一项查敌人表现、渲染提交和反射子视口，仍需低配真机、发布版和真实终局负载复测。

验证：`godot --headless --path turkon --fixed-fps 60 --script ../production/room_layouts/tests/strokes.gd` 10 项通过；`pressure.gd` 用 `mall seed=43 focus check cold`、`morning seed=55 compare check cold` 通过，白盒 `tests/run.sh` 通过。`sauce_film.gd` 同姿势[织丝者前](../../../production/reviews/mall_galleries/thread_before_0_0_054.png)和[后](../../../production/reviews/mall_galleries/thread_after_0_0_054.png)，[水幕前](../../../production/reviews/mall_galleries/ink_before_0_4_060.png)和[改笔画后](../../../production/reviews/mall_galleries/ink_stroke_0_4_060.png)；演示的附加效果随机，不能据此声称整帧像素一致。实玩重点看转身后旧轨迹、闪避取消、酱沿和多人重叠。磨坊改前和改后复测在第二、三段结果之间各报一次 `particles_get_instance_buffer_motion_vectors_offsets` 的 `particles` 为空，原因未定。百货退出仍报 7 个 Texture RID，无画面有系统证书提示。

### 同屏人数对照

2026-12-27。`Pressure.cmd` 选场景、MSAA 后按 `2`；`1` 保留下面原三段快测。候选仓命令 `godot --path turkon --resolution 1920x1080 --disable-vsync --max-fps 0 --script ../production/room_layouts/tests/pressure.gd -- mall seed=43 compare`。另测 `morning seed=55 compare`、`morning seed=21 mill compare`。`--headless --fixed-fps 60` 只可配合末尾的 `check` 做逻辑检查，不计实际性能。脚本解析、三场 `compare check cold`、磨坊旧模式 `check cold` 通过。无需新插件。

原机调试版，1080p、D3D12、4× MSAA、不锁帧、无录屏。每组预跑 150 步，站立测 5 秒、战斗测 8 秒。一轮中先 1 / 2 / 4 人各做站立和四敌无道具；再固定四人，增加到 12 敌，最后加每人四件道具。全部使用法棍，保持角色槽位默认外观，按种子重置敌人生成随机数，核对同组出生点；四敌是甜筒、奶茶、巧克力、千层面各一，十二敌各三。多人会产生不同的动作、命中、镜头和站位，并非逐帧复刻。最后一段复制道具规则并调满触发概率，不保证满足所有触发条件；本轮全法棍与旧快测的法棍、玉米混搭不可直接比较。

| 平均 FPS | 站立 1 / 2 / 4 人 | 四敌 1 / 2 / 4 人 | 四人十二敌 | 再加道具 | 加道具 P95 毫秒 |
|---|---|---|---:|---:|---:|
| [放映厅](../../../production/reviews/mall_galleries/compare-mall.log) | 466 / 417 / 387 | 433 / 388 / 318 | 251 | 240 | 10.71 |
| [月牙汀](../../../production/reviews/mall_galleries/compare-cove.log) | 411 / 366 / 321 | 313 / 291 / 246 | 198 | 176 | 11.42 |
| [磨坊](../../../production/reviews/mall_galleries/compare-mill.log) | 372 / 341 / 308 | 308 / 286 / 254 | 182 | 158 | 12.68 |

`MEAN` 是每个 60 Hz 物理步的分段均值。`rules` 从保留木桩后到规则及其后处理结束，`views` 从事件响应到角色、武器、调味料、敌人、镜头与特效更新结束，`place` 为场景与剔除，三者不含自动输入和最终 HUD。`root_gpu` 为引擎报告的主视口 GPU 时间，不代表所有子视口或整帧延迟，不与 CPU 时间相加。

| 四敌无道具，每步毫秒 | 规则 1P → 4P | 表现 1P → 4P | 场景 1P → 4P | 超过 6.94 ms 的帧 1P → 4P |
|---|---|---|---|---|
| 放映厅 | 0.271 → 0.394 | 0.999 → 2.430 | 0.385 → 0.425 | 0% → 13.90% |
| 月牙汀 | 0.270 → 0.420 | 1.060 → 2.670 | 0.221 → 0.265 | 0.20% → 20.65% |
| 磨坊 | 0.255 → 0.371 | 1.033 → 2.157 | 0.279 → 0.328 | 0.16% → 14.49% |

最后一组磨坊另加 `LATE`，按相邻两次 `frame_post_draw` 之间是否调用过 `advance()` 分组，记录超过 144 FPS 预算的帧数 / 该组总帧数。四敌四人有步 294/479，无步 0/1550；十二敌带道具有步 478/478，无步 0/780。这里测的是本地同屏，不涉及网络。单轮结果只说明慢帧与更新同现，不能排除渲染提交或同步开销，也不能把整段耗时都归给骨骼动画。后续优先细分表现更新，并用真实终局配置复测。未改正式工程或降低预览默认画质。

### 1080p 实机压力记录

Godot 4.7.2 调试运行，Forward+ / D3D12，RTX 5080 Laptop + i9-14900HX，窗口 1920 × 1080，无限帧、关闭垂直同步。`tests/pressure.gd` 在独立预览中驱动原 `advance()` 和自动输入，关闭试玩日志。每段先跑 150 个物理步，再测站立 6 秒、单人对 4 个原房间敌人 8 秒、四人对 12 个新敌人 16 秒。双方加厚血量，避免提前清场。压力段每人四件商场道具，复制触发规则并将概率设为 100%，三组甜筒、奶茶、巧克力、千层面。仅压测用，不写回资源，不代表正常敌群密度或道具强度。

| 场面 / MSAA | 站立 FPS | 单人战斗 FPS | 四人高压 FPS | 高压 P95 / P99 毫秒 | 超过 6.94 毫秒的帧 |
|---|---:|---:|---:|---:|---:|
| [磨坊 4×](../../../production/reviews/mall_galleries/bench-mill.log) | 326.5 | 295.6 | 152.6 | 11.25 / 12.79 | 39.24% |
| [月牙汀 4× 首轮](../../../production/reviews/mall_galleries/bench-cove.log) | 180.7 | 199.1 | 126.0 | 10.42 / 11.49 | 76.24% |
| [放映厅 4×](../../../production/reviews/mall_galleries/bench-mall.log) | 424.7 | 405.5 | 209.6 | 10.96 / 11.97 | 28.60% |
| [月牙汀 2×](../../../production/reviews/mall_galleries/bench-cove2.log) | 425.5 | 331.6 | 183.7 | 11.50 / 12.49 | 32.66% |
| [月牙汀 4× 复测](../../../production/reviews/mall_galleries/bench-cove4-repeat.log) | 403.4 | 311.4 | 174.1 | 11.67 / 13.29 | 34.46% |

FPS 按连续 `frame_post_draw` 的真实时钟间隔计算，不是显示器实际呈现率。`step95` 只计一次场景推进（含自动输入、战斗与画面更新，不等于完整 CPU/GPU 时间）。高压时其 P95 是 4.51 至 5.31 毫秒，平均绘制 1120 至 1974 次。磨坊和放映厅在 1 / 4 人时分别只跟踪 1 / 4 个玩家；种子 55 没有需要该部件的遮挡材质，跟踪数为 0。另测 [扶梯四人遮挡](../../../production/reviews/mall_galleries/check-lift.log) 10 项通过。

高压样本均未稳定满足 144 FPS 的单帧预算。月牙汀的三轮命中、道具与弹丸峰值一致，但两次 4× 本身波动很大，不能将帧数差归因于抗锯齿。暂不下调默认画质。后续应固定供电与散热，分别测反射分辨率、阴影与装饰特效密度，拆分脚本、渲染提交和 GPU 时间，保留预警和玩家可读性。还需要低配实机和导出版本复测，不能据此推算其他型号。

**双击 `Play.cmd` 选 `8`，再按 `A` 照天坪、`B` 分潮脊、`C` 月牙汀，或 `0` 从头走种子 55 的完整楼层。** [空石埠 33 秒实机原声](../../../production/reviews/rain_quay/RainQuay.mp4)，0 / 11 / 22 秒切换子样，每间先沿岸走再开战。等价命令 `Play.cmd morning seed=21 focus=SA`、`Play.cmd morning seed=55 focus=SB`、`Play.cmd morning seed=55 focus=SC`。

**双击 `Play.cmd` 选 `7`，再按 `A` 蒸笼巷、`B` 水车磨坊、`C` 柳下早渡或 `0` 从头走完整层。** [17 秒磨坊原声实录](../../../production/reviews/village_breakfast/flow/MillRace.mp4) · [同增益立体声听样](../../../production/reviews/village_breakfast/flow/MillRace.wav) · [精修前三房实战](../../../production/reviews/village_breakfast/BreakfastStreet.mp4)。命令行 `Play.cmd morning seed=21 focus=VA`，另两间换 `focus=VB` 或 `focus=VC`。

**双击 `Play.cmd` 选 `6`，再按 `A` 草莓旋台、`B` 双湾冰柜、`C` 月牙烘焙或 `0` 走完整层。** [33 秒原声走测与实战](../../../production/reviews/scene_1228_sweets/DessertIslands.mp4)，三间依次从 0、11、22 秒开始。命令行 `Play.cmd mall seed=73 focus=DA`，另两间换为 `focus=DB` 或 `focus=DC`。

**双击 `Play.cmd`，按 `4` 试临水曲廊，按 `5` 试双岛回环。** 先看 [34 秒有声走测与混战](../../../production/reviews/scene_1227_gardens/TeaGardens.mp4)，第 14 秒开始是双岛。命令行等价入口为 `Play.cmd morning seed=14 focus=TB`、`Play.cmd morning seed=33 focus=TC`。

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
| EN_Tea_B | 14 / 8 | 临水曲廊。24 × 18 m，两口。9.2 m 宽水道上走两次直角弯，分别借内拐角挡平射 |
| EN_Tea_C | 33 / 11 | 双岛回环。23 × 23 m，两口。10.8 m 宽水道上两座石岛、四段短栈桥。一侧直射，一侧错口绕桌 |
| EN_Dessert_A | 73 / 6 | 草莓旋台。23 × 21 m，单向入口和普通口。直径 6.1 m，围绕圆柜追击或从两侧夹击 |
| EN_Dessert_B | 73 / 11 | 双湾冰柜。21 × 19 m，普通口和暗门。两柜纵向错开 2.76 m，净宽 3.56 m 的中路可以对射 |
| EN_Dessert_C | 73 / 8 | 月牙烘焙。21 × 22 m，三个普通口。约 220° 的弧柜围出内湾，开口接场内，贴柜端进出可切断射线 |
| EN_Breakfast_A | 21 / 6 | 蒸笼巷。20 × 23 m，两普通口。灶台和晾面案中间留 3.76 m 直巷，巷尾绕井回身 |
| EN_Breakfast_B | 21 / 7 | 水车磨坊。27 × 18 m，两普通口、单向入口、暗门。石磨长案和滤浆架接成 L 形，斜置手推车挡住外侧射线 |
| EN_Breakfast_C | 21 / 8 | 柳下早渡。23 × 23 m，两普通口。油锅和裹粽案前后错开，可从中间切入，也能贴石栏沿水跑射 |
| EN_Strand_A | 21 / 13 | 照天坪。25 × 18 m，一口。直径约 11.6 m 的积水可以踩过、闪避或对射，借两端的系缆石挡弹 |
| EN_Strand_B | 55 / 10 | 分潮脊。24 × 22 m，三普通口。两道 9.4 m 长的荷池错开 1.9 m，正面走宽 3.8 m 的干石脊，两翼可绕过池端 |
| EN_Strand_C | 55 / 9 | 月牙汀。27 × 18 m，两普通口和一处暗门。月牙湾切入 8.6 m，沿弧岸包抄。雾中三孔桥只作远景 |
| EN_Dining_A | 43 / 7 | 花窗双席。一口。靠花窗的长卡座与带儿童椅的家庭餐桌对望，9 m 直线穿过两席之间 |
| EN_Dining_B | 43 / 10 | 回转长席。三口。8.64 m 自取台隔开前后场，两端绕行，正面 11 m 跑射线 |
| EN_Dining_C | 43 / 9 | 折角卡座。三口。三组斜排卡座围出浅湾，穿过席间空隙绕向背后，中庭侧开阔 |
| EN_Atrium_A | 43 / 11 | 纸月首演。三口。横台陈列纸月与月饼，台后接中庭护栏，绕台可换边断射线 |
| EN_Atrium_B | 43 / 4 | 云端下午茶。三口。茶壶与三层点心台错开，中间可以斜穿对射 |
| EN_Atrium_C | 43 / 5 | 橘光放映厅。两口。扇形舞台朝向场内，贴弧面移动或从两侧切入银幕后方 |

## 用餐区与中庭活动台

[场景清单](../../docs/handoff/2026-12-25-场景清单-待确认.md)与[母板设计](../../../production/reviews/scene_1226_pass3/ROOMS.md)中的百货四组现已齐备。保留白砖、反射、店铺、无尽中庭和原正交镜头。`concourse.gd` 在 `dessert.gd` 布置完毕后保留首间排队区、首间甜品岛，在其余普通战斗房按种子试摆六款新房，单层不重复新款；不合适就保留原陈设。种子 7 和 73 完整保留。中庭只把远侧整段墙换成玻璃栏，原墙碰撞和所有门位不变。固定展台不可登台，扇面用 15 段碰撞，最外沿共用建模的弦端点。图上白框为固定物，金框为可破坏组。

| 直达 | 探索 | 战斗 | 走位 |
|---|---|---|---|
| A · LA | [花窗双席](../../../production/reviews/mall_galleries/mallA_13.png) | [32°](../../../production/reviews/mall_galleries/mallA_32.png) | [门位](../../../production/reviews/mall_galleries/mallA_plan.png) |
| B · LB | [回转长席](../../../production/reviews/mall_galleries/mallB_13.png) | [32°](../../../production/reviews/mall_galleries/mallB_32.png) | [门位](../../../production/reviews/mall_galleries/mallB_plan.png) |
| C · LC | [折角卡座](../../../production/reviews/mall_galleries/mallC_13.png) | [32°](../../../production/reviews/mall_galleries/mallC_32.png) | [门位](../../../production/reviews/mall_galleries/mallC_plan.png) |
| D · HA | [纸月首演](../../../production/reviews/mall_galleries/mallD_13.png) | [32°](../../../production/reviews/mall_galleries/mallD_32.png) | [台后](../../../production/reviews/mall_galleries/mallD_rear.png) · [门位](../../../production/reviews/mall_galleries/mallD_plan.png) |
| E · HB | [云端下午茶](../../../production/reviews/mall_galleries/mallE_13.png) | [32°](../../../production/reviews/mall_galleries/mallE_32.png) | [门位](../../../production/reviews/mall_galleries/mallE_plan.png) |
| F · HC | [橘光放映厅](../../../production/reviews/mall_galleries/mallF_13.png) | [32°](../../../production/reviews/mall_galleries/mallF_32.png) | [幕背](../../../production/reviews/mall_galleries/mallF_rear.png) · [门位](../../../production/reviews/mall_galleries/mallF_plan.png) |

`seating_view.gd` 与 `stage_view.gd` 使用商场原有建模和透视虚化。回转台有 23 盘、四种寿司，放映机双卷盘和橘子日落前的飞艇按同一个场景时钟运动。礼盒、立牌、圆桌沿用原破碎、高光和声音。仅在样板层复用按房追击网格给未指定行为的近战敌人。未改楼层连接、遭遇编排、事件、共用战斗或正式入口。当前战斗为预览用原敌群，百货新敌人尚未接入。

- `tests/halls.gd -- batch`：[100 个种子](../../../production/reviews/mall_galleries/batch.log)，新房 58 / 51 / 39 / 46 / 54 / 44 间，共 292 间、701 个接口。检查种子复现、旧试玩布局、门距、间距、半米网格通路和遭遇，0 失败。
- `tests/lunch.gd -- mall seed=43 crew=4 cold halls`：[200 项通过](../../../production/reviews/mall_galleries/lunch.log)。逐门归队、每房 100 个敌人出生点、走射、平射与冲刺挡停、破坏和重开、回转轨道与放映机运动。11 m 直道超过旧测试的固定时限，改用步速和距离计算走测上限；没有改角色速度。旧[排队区 62 项](../../../production/reviews/mall_galleries/queue.log)和[甜品岛 106 项](../../../production/reviews/mall_galleries/dessert.log)均通过。
- `tests/tour.gd -- mall seed=43 crew=2 cold halls`，另跑 `crew=4`：[双人](../../../production/reviews/mall_galleries/tour2.log)、[四人](../../../production/reviews/mall_galleries/tour4.log)均走遍 15/15 房并离层，越界 0 帧。自动角色加厚生命，不代表敌群难度与真人联机验收。
- `tests/film.gd -- mall seed=43 cold halls action out=<绝对目录>` 输出 13°、32°、遮挡、剪影、全房、门位和实战，`action` 改 `reel` 可录制。无画面模式仍有系统证书库读取提示，图形模式退出仍报原有 7 个纹理 RID 未回收；未做长时间切层测试。

## 空石埠 · 雨后

依据[早市场景清单](../../docs/handoff/2026-12-25-场景清单-待确认.md)与[母板草案](../../../production/reviews/scene_1226_pass3/ROOMS.md)。以早点街的镜面和雾气作对照。三间共用原早市水色、AgX 1.12、正交偏航 42°、1152 × 648；平时俯角 13° 高 6.3 m，战斗俯角 32° 基准高 9.15 m。靠低石压顶和没入水中的台阶区分深水，没围边的积水仍是平地。

| 子样 | 平时与局部 | 战斗 | 轮廓与接口 |
|---|---|---|---|
| 照天坪 | [13°](../../../production/reviews/rain_quay/seed21/strandA_13.png) · [青铜环、缆绳](../../../production/reviews/rain_quay/seed21/strandA_bank.png) | [32°](../../../production/reviews/rain_quay/seed21/strandA_32.png) · [踏水](../../../production/reviews/rain_quay/seed21/strandA_combat.png) | [剪影](../../../production/reviews/rain_quay/seed21/strandA_silhouette.png) · [门位](../../../production/reviews/rain_quay/seed21/strandA_plan.png) |
| 分潮脊 | [13°](../../../production/reviews/rain_quay/strandB_13.png) · [石脊端头](../../../production/reviews/rain_quay/strandB_bank.png) | [32°](../../../production/reviews/rain_quay/strandB_32.png) · [混战](../../../production/reviews/rain_quay/strandB_combat.png) | [剪影](../../../production/reviews/rain_quay/strandB_silhouette.png) · [门位](../../../production/reviews/rain_quay/strandB_plan.png) |
| 月牙汀 | [13°](../../../production/reviews/rain_quay/strandC_13.png) · [雾桥与河灯](../../../production/reviews/rain_quay/strandC_bank.png) · [种子 21 对照](../../../production/reviews/rain_quay/seed21/strandC_bank.png) | [32°](../../../production/reviews/rain_quay/strandC_32.png) · [混战](../../../production/reviews/rain_quay/strandC_combat.png) | [剪影](../../../production/reviews/rain_quay/strandC_silhouette.png) · [门位](../../../production/reviews/rain_quay/strandC_plan.png) |

`strand.gd` 在早点街之后保留每个已出现版型的首间，仅在其余普通战斗房试放，先找难得的完整远岸，再试内陆两款。没有余量时保留原陈设，不保证同层集齐。种子 21 同层有三款早点街、月牙汀和照天坪；55 的 9、10 号房直接相连。岸边瓦罐或货箱使用原破坏系统，通行不要求先打碎。水槽及水湾的 `channel` 占地共用于碰撞、出生、平射及走测。`preview.gd` 按房号取追击网格，只为没有专属行为的近战复制本房定义。未改共享战斗和地牢契约。

`strand_view.gd` 负责石岸、灯、荷、雾桥和浅水。第一次低机位试拍桥只露一角，缩小并向湾口移近，弧岸灯座退到水侧；分潮脊沿用石面薄雾，避开港面厚雾遮住荷叶。`footfall.gdshader` 只在照天坪浅水里按位移拨动倒影，四人共用八道短水纹，停步后约一秒恢复。镜面以外没有改动原水材质，无新音频、外部素材或正式资产导出。

复测方式见下方「复测」，脚本均位于 `tests/`：

- `strands.gd -- batch`：[种子 1 至 100](../../../production/reviews/rain_quay/batch.log)，58 / 12 / 3 间共 199 个接口。半米网格比对水域与地面、面积、门距、连通、旧款首间、泊位、遭遇、复现，0 失败。月牙汀仍较少见，出现率是试值。
- `tides.gd -- morning seed=21 crew=4 cold`、改 `seed=55`：[47 项](../../../production/reviews/rain_quay/check21.log) + [55 项](../../../production/reviews/rain_quay/check55.log)通过。逐门四人归队、每房 100 个敌人出生点、两侧绕行、近战视线、冲刺和平射、逐件击碎与重开、四人踏水消退。
- `tour.gd -- morning seed=21 crew=2 cold`、改 `seed=55 crew=4`：[双人 13/13](../../../production/reviews/rain_quay/tour21.log)、[四人 12/12](../../../production/reviews/rain_quay/tour55.log)，均未入深水并正常离层。加厚生命自动走测，不代表难度或真人多人验收。无画面测试有本机证书库读取提示。
- `film.gd -- morning seed=55 cold strand action out=<绝对目录>`，另拍 `seed=21`。将 `action` 换成 `reel` 加 `--write-movie` 录制，按日志 `TAKE` 各取 330 帧。成片 1980 帧、60 fps、48 kHz 双声道，完整解码通过。三种 `focus` 均用正常预热短启动，直达 13、10、9 号战斗房。美术与战斗可读性仍由设计者验收。

### 早点街互动提案（未接入）

设计者希望偶然扫到旧物时能得到回应。`street_goods.gd` 的 `_grind` 可把上磨盘和推柄围绕现有 `pivot` 独立转动，按命中侧给初速，逐渐停下，底座不动；`_noodles` 的面束可固定搭杆端，受扫处先扬起，邻束略滞后，再回垂。以后只消费实际武器扫过或受击的事实，不靠走近触发，不计伤害、掉落或破坏，也不用可破坏物的黄色高光。避免触碰当前认可的水车、水声和案架。

## 早点街 · 近景精修

同种子、同机位对照下一节初样。保留房间、通道、碰撞、倒影和原光照（AgX 1.12）。只在预览层加模型结构、局部水汽、轮旁水流及其声音。

| 近景 | 变化与观察点 | 走位检查 |
|---|---|---|
| [A 蒸笼巷](../../../production/reviews/village_breakfast/flow/streetA_13.png) | 原先长案像细棍直插石砖。石脚、榫头、牙板、湿木和筛架承重，面束从竹竿两侧落下。灶脚和案下压一层软影，薄汽最高 0.48 m，留出中路。 | [32°](../../../production/reviews/village_breakfast/flow/streetA_32.png) · [战斗](../../../production/reviews/village_breakfast/flow/streetA_combat.png) · [剪影](../../../production/reviews/village_breakfast/flow/streetA_silhouette.png) |
| [B 水车磨坊](../../../production/reviews/village_breakfast/flow/streetB_bank.png) | 柱础、挑檐、短帘和窗下木板收住原先断开的屋架。流槽在轮后伸出，轮斗接水、沿边泄水，水珠落到河面。清场后沿石栏往返，停在檐灯前复听。 | [32°](../../../production/reviews/village_breakfast/flow/streetB_shore.png) · [战斗](../../../production/reviews/village_breakfast/flow/streetB_combat.png) · [剪影](../../../production/reviews/village_breakfast/flow/streetB_silhouette.png) |
| [C 柳下早渡](../../../production/reviews/village_breakfast/flow/streetC_shore.png) | 旧树干的分段接头改为沿曲线渐细的干、根与枝。柳条分高低两层，枝叶向水面垂，留出船和岸线。 | [13°](../../../production/reviews/village_breakfast/flow/streetC_bank.png) · [战斗](../../../production/reviews/village_breakfast/flow/streetC_combat.png) · [剪影](../../../production/reviews/village_breakfast/flow/streetC_silhouette.png) |

- `street_goods.gd`、`village_view.gd` 和 `stall_wash.gdshader` 只改近景。`mill_water.gdshader` 用一个网格在轮轴局部空间画水槽、落水、溢流、水珠、泡沫和接水飞溅。24 个轮斗和水流共用场景时钟及转角，轮速 0.228 rad/s。是视觉模拟，不写入共享河面、地面或物理。
- `AMB-MILL-RACE-01`：用本机 Earshot `613c867` 环境执行 `production/audio/source/mill_foley.py`。`stream/brook`，种子 27439，Joseph Sardin 的 Small Stream，CC0，见 `production/audio/source/audio_license_manifest.csv`。单次连续声源，跨循环边界滤波，保留 137 至 639 Hz 的水体厚度。导出 `production/audio/exports/ambience/mill_race.wav`，24 秒、48 kHz 单声道 PCM16，峰值 -2.78 dBFS、RMS -20.13 dBFS，接缝差分 0.03528，低于相邻采样差分的 99.9 百分位。
- `mill_sound.gd` 每层有磨坊时才建一个循环播放器，和短音声池分开。重新靠近时起点随机、速度 ±1.4%，0.33 秒渐入，随轮斗轻起伏。共用 `Foley` 的房间混响、战斗避让、镜头左右轴、单人角色或多人画面中心听点。接近到 10.5 m 内开始，离开到 11 m 停止，重开停播、换层随场景回收。参数待复听。
- 复测：候选仓 `../Godot_v4.7.2-stable_win64_console.exe --path turkon --resolution 1152x648 --fixed-fps 60 --write-movie <目录>/mill.avi --script ../production/room_layouts/tests/mill.gd -- morning seed=21 cold`。清场走测、停步、返回、轮轴、增益、声像、受伤压低 3.5 dB、恢复和清理共 13 项通过。`mill.log` 的 `TAKE brook` 从第 100 帧取 1,020 帧，末尾单独触发的受伤检查不入片。60 fps、48 kHz 双声道，全片解码通过。第 5 至 7 秒水车在画面右侧，实录左右 RMS 分别 -40.44 / -37.75 dBFS。`../production/room_props/audio_test.gd -- morning` 另通过 76 项，包括多人听点。无画面 `mill.gd` 只查路线和同步，不验声音。
- `serving.gd` 四人种子 21 / 73 共 199 项通过；精修期间 `tour.gd` 种子 21 双人和四人均 13/13 离层，不代表真人平衡。图、片及日志在外层 `production/reviews/village_breakfast/flow/`。沿用下节相机，摊具剪影可见高度 419 / 408 / 453 px。正常预热 `focus=VB`，同分辨率、固定步进、900 帧短启动，旧版 / 结构与薄雾 / 加流水和声音分别为 301 / 292 / 297 fps（约 3.32 / 3.42 / 3.37 ms）。采样时长与缓存有差异，非性能结论。退出仍有 4 至 6 个 ObjectDB 实例警告，无画面运行有系统证书库提示。待真人复听近岸与战斗声的层次，未做长时间反复切层测试。

## 早点街 · 初样

雨后刚开灶的乡村小街。沿用早市的晨雾、青石、积水倒影和远处倒挂的港城。近岸用竹篷、木案和灶火辨认去处，不做连排门脸、发光字或现代设备。栏外是景，船、磨坊和下水石阶均不可进入。

| 房间 | 观察和试玩 |
|---|---|
| A [门位](../../../production/reviews/village_breakfast/streetA_plan.png) · [剪影](../../../production/reviews/village_breakfast/streetA_silhouette.png) | [13°](../../../production/reviews/village_breakfast/streetA_13.png) 看笼屉热气、揉面时留下的面团和垂下的面条。[三条船](../../../production/reviews/village_breakfast/streetA_shore.png)中间一条搭了布篷，另两条送菜和运货。[32°](../../../production/reviews/village_breakfast/streetA_32.png) 从巷口[开战](../../../production/reviews/village_breakfast/streetA_combat.png)，穿巷后试绕[辘轳井](../../../production/reviews/village_breakfast/streetA_yard.png)挡弹。 |
| B [门位](../../../production/reviews/village_breakfast/streetB_plan.png) · [剪影](../../../production/reviews/village_breakfast/streetB_silhouette.png) | [檐下和慢转的水车](../../../production/reviews/village_breakfast/streetB_bank.png) · [13°](../../../production/reviews/village_breakfast/streetB_13.png) · [32°](../../../production/reviews/village_breakfast/streetB_32.png)。滤浆布袋下放木桶，另一端摆豆浆碗。试在[内角](../../../production/reviews/village_breakfast/streetB_combat.png)躲斜射，再从[磨台后侧](../../../production/reviews/village_breakfast/streetB_rear.png)绕出去。 |
| C [门位](../../../production/reviews/village_breakfast/streetC_plan.png) · [剪影](../../../production/reviews/village_breakfast/streetC_silhouette.png) | [柳树下的粥船与篷船](../../../production/reviews/village_breakfast/streetC_shore.png) · [13°](../../../production/reviews/village_breakfast/streetC_13.png) · [32°](../../../production/reviews/village_breakfast/streetC_32.png)。试从[晒匾](../../../production/reviews/village_breakfast/streetC_yard.png)绕过裹粽案，比较[灶前接敌](../../../production/reviews/village_breakfast/streetC_combat.png)和沿岸直线对射。 |

- `village.gd` 在码头和茶座排完以后，只替换适配的普通战斗房，保留每款码头首间、所有茶座、地牢图、门与遭遇。独立随机流选择款式、靠岸位置及货物；每款每层最多一间，岸外泊位或场内净空不够则保留旧陈设。磨坊两案共用一条接缝，作为一个整体留通路。未设正式生成权重。
- `street_goods.gd` 与 `village_view.gd` 使用项目程序网格，无外部素材。高架、笼屉上部等遮挡处沿用茶座局部虚化；固定案台挡人、近战视线和普通平射。空蒸笼两摞各自受击，按笼屉和盖子分离，复用最近玩家方向高光、木质音效、碎片踢动与重开复原。瓦罐、木箱按位置混放。未改共享战斗、角色、音效或正式入口。
- Godot 4.7.2，RTX 5080 Laptop，1152 × 648，正交偏航 42°，单人 13° / 32°。战斗镜头下只取新增固定摊具的屏内剪影，A / B / C 可见高 419 / 408 / 450 px（A 左边、C 下边有裁切，含井或晒匾）。俯视线条仅在检查图中出现，暗门线到门内侧，不等于已解锁。

按文末方式复测，证据在外层 `production/reviews/village_breakfast/`：

- `streets.gd -- batch`：早市种子 1 至 100，A / B / C 分别 38 / 31 / 33 间，共 198 个接口。检查地图、遭遇、原快捷位、复现、泊位、门距、摆件完整时的通行，0 失败。原 `layouts.gd -- batch` 两主题 200 层、2,350 个接口通过。
- `serving.gd -- morning seed=21 crew=4 cold` 和种子 73，分别 103、96 项通过。逐门集合、每房 100 次出生、案台挡弹与冲刺、双向走射、水车定轴转动、破坏相邻分离与重开。斜冲按第一次接触台面的法向距离检查，允许顺台沿滑开。`waterway.gd` 双岛 20 项、`serving.gd` 甜品岛 106 项回归通过。
- `tour.gd -- morning seed=21 crew=2 cold` 和 `crew=4` 均走完 13/13 并离层，自动队伍加厚血量，不验证难度。正常预热 VA / VB / VC 确认新版木叶各进 6 / 7 / 8 号战斗房。无画面运行有系统证书库提示，图形退出报告 4 至 6 个 ObjectDB 实例未回收，未测长期切层占用。待真人确认乡街氛围、贴架时的预警可见度和多人绕行。
- 去掉 `--headless`，用 `film.gd -- morning seed=21 cold village action out=<绝对目录>` 拍图。录像将 `action` 换成 `reel` 并加 `--write-movie <目录>/Streets.avi`。每间先在已清场房间走测，再重开原遭遇；三次走完路线，三次均有命中。按 `movie.log` 六个 `TAKE` 各取 330 帧，音频同步每帧 800 采样，成片 1,980 帧，60 fps、48 kHz 双声道，全片解码通过。

## 甜品岛 · 实机

| 房间 | 观察和试玩 |
|---|---|
| A [门位](../../../production/reviews/scene_1228_sweets/sweetA_plan.png) · [剪影](../../../production/reviews/scene_1228_sweets/sweetA_silhouette.png) | [13°](../../../production/reviews/scene_1228_sweets/sweetA_13.png) 看糖霜、夹层、红果和外圈小点。只旋转托盘，柜身、玻璃和碰撞留在原位。[32°](../../../production/reviews/scene_1228_sweets/sweetA_32.png) 从一侧绕到[柜后](../../../production/reviews/scene_1228_sweets/sweetA_rear.png)看遮挡，再从[正面开战](../../../production/reviews/scene_1228_sweets/sweetA_combat.png)。 |
| B [门位](../../../production/reviews/scene_1228_sweets/sweetB_plan.png) · [剪影](../../../production/reviews/scene_1228_sweets/sweetB_silhouette.png) | [13°](../../../production/reviews/scene_1228_sweets/sweetB_13.png) 看分格冰淇淋、冰棒、出料杆和接水盘。[32°](../../../production/reviews/scene_1228_sweets/sweetB_32.png) 沿中路穿过，试从[圆头后侧](../../../production/reviews/scene_1228_sweets/sweetB_rear.png)绕到外线。[开战](../../../production/reviews/scene_1228_sweets/sweetB_combat.png) |
| C [门位](../../../production/reviews/scene_1228_sweets/sweetC_plan.png) · [剪影](../../../production/reviews/scene_1228_sweets/sweetC_silhouette.png) | [13°](../../../production/reviews/scene_1228_sweets/sweetC_13.png) 看高低两层点心、面包和还留在右炉上的手套与夹子。[32°](../../../production/reviews/scene_1228_sweets/sweetC_32.png) 从烤箱旁转入内湾，试试[外弧](../../../production/reviews/scene_1228_sweets/sweetC_rear.png)与[湾内开战](../../../production/reviews/scene_1228_sweets/sweetC_combat.png)的区别。 |

- 参考[场面草案](../../../production/reviews/scene_1226_pass3/ROOMS.md)和[排队区 B](../../../production/reviews/scene_1226_layouts/cover/queueB_32.png)的白瓷反射、门店光照与金属窄边。背面与顶面按柜台用途补建。Godot 4.7.2、RTX 5080 Laptop，1152 × 648，正交偏航 42°，13° / 32° 的单人基准视高 6.3 / 9.15 m。按战斗镜头纯色柜体剪影逐行测得 A / B / C 高 303 / 330 / 353 px。初版 A 顶层过曝，降低补光并上移；B 侧对镜头挡住操纵杆，优先斜转 0.48 rad；C 两头重复，右炉改成备餐位。俯视标线只在检查图出现，蓝线到暗门仅指接近门内侧。
- `dessert.gd` 在 `layout.gd` 初排后保留每款排队区首次出现的房号，只替换其他适配的普通战斗房。每层每款至多一次，未设正式生成权重。以独立随机流试转角、陈设，复用茶座半米通路检查；保留门前 4.5 m 和结构外侧 2.2 m 净空，内湾开口另留中线。失败保留旧陈设。柜台碰撞由相接或重叠的盒体近似，不把圆台中心用作玩家落点。不改地牢图、门类型、敌群、共享战斗或正式入口。
- `dessert_view.gd` 在 `queue.gd` 的商场外观上搭连续柜体、弧面玻璃与设备，用原场景时钟转动托盘。固定卡座、柜台挡人挡普通平射；高脚桌、试吃牌、礼盒和新增外带盒独立受击，复用朝最近玩家的高光、破碎、音效和踢动，重开复原。无新增外部素材。`preview.gd` / `Play.cmd` 只扩充预览入口与日志。

按文末方式运行，证据在外层 `production/reviews/scene_1228_sweets/`：

- `sweets.gd -- batch`：百货种子 1 至 100，A / B / C 分别 76 / 48 / 60 间，合计 420 个接口，图、遭遇、原快捷位、复现、门距、摆件完整时的路径和绕行点检查 0 失败。`layouts.gd -- batch` 原六款 200 层、2,350 接口，`cover.gd -- mall seed=7 cold` 62 项通过。
- `serving.gd -- mall seed=73 crew=4 cold` 和 `seed=21` 分别 106、101 项通过。逐门进房、各房 100 次出生、近战视线、冲刺与平射挡点、通路走射、各组左右半边分别击碎和重开。测试弹寿命 90 步，仅为覆盖 10.2 m 对穿距离。`tour.gd -- mall seed=73 crew=2 cold` 和 `crew=4` 两次均 11/11 离层，种子 21 双人 13/13 离层，均加厚血量，不验证难度。正常预热 DA / DB / DC 确认进入 6 / 11 / 8 号战斗房。
- 早期试摆种子 6 双人走测 6/14，非战斗时在 `(10, 0, 52.75)` 附近停滞（`tour2.log`），与旧早市走测坐标相同，根因未确认，未改共享导航。无画面运行有系统证书库提示；定帧退出报告 7 张纹理和 2 至 4 个 ObjectDB 实例未回收。待真人确认贴柜脚下的预警、多人包抄和不同敌人追击；未验证长期切层占用。
- `film.gd -- mall seed=73 cold dessert action out=<绝对目录>` 去掉 `--headless` 拍图。录像将 `action` 换成 `reel` 并加 `--write-movie <目录>/Sweets.avi`。先清场走测，重开后用原遭遇；三个走测终点和三次战斗命中通过。按 `movie.log` 每个 `TAKE` 起取 330 帧，音频每帧 800 采样，成片 1,980 帧，60 fps、48 kHz 双声道，完整解码通过。

## 茶座 B / C · 实机

**护栏修订**：[13° 近看](../../../production/reviews/scene_1228_sweets/isles_13.png) · [32° 复核](../../../production/reviews/scene_1228_sweets/isles_32.png)。`terrace_view.gd` 让相邻栏段先按原端点共用转角柱，再合并退距、将横杆收到柱面，并对齐灯脚。未改水域或栈桥碰撞，`waterway.gd -- morning seed=33 crew=4 cold` 20 项通过。设计者提出在双岛中间的小岛设置战时上锁、胜利解锁的宝箱，留作后续提案；未放置可交互宝箱，也没有改奖励或存档。

| 房间 | 观察和试玩 |
|---|---|
| B [门位](../../../production/reviews/scene_1227_gardens/walk_plan.png) · [剪影](../../../production/reviews/scene_1227_gardens/walk_silhouette.png) | [13°](../../../production/reviews/scene_1227_gardens/walk_13.png) 看雨棚下喝完一半的茶、蒸屉和铜壶台。[32°](../../../production/reviews/scene_1227_gardens/walk_32.png) 木板横向随转折改变，入口净宽 3.6 m，中段宽 3.8 m。试贴内角躲平射，转身反打；从[壶台旁](../../../production/reviews/scene_1227_gardens/walk_table.png)检查柱和棚面局部让开人物。[开战](../../../production/reviews/scene_1227_gardens/walk_combat.png) |
| C [门位](../../../production/reviews/scene_1227_gardens/isles_plan.png) · [剪影](../../../production/reviews/scene_1227_gardens/isles_silhouette.png) | [13°](../../../production/reviews/scene_1227_gardens/isles_13.png) 跟着收伞和朱色纸伞找到北桌。[32°](../../../production/reviews/scene_1227_gardens/isles_32.png) 低货船停在两岛之间，不可上船。北桥中线通射，南桥两头错开 2.4 m，纵桌前沿净宽 2.84 m。试从北桥过、沿白线从南桥回，或两人分头包抄。[开战](../../../production/reviews/scene_1227_gardens/isles_combat.png) |

- 参考茶座 A 的青灰石埠、湿石反射、雾与茶具。新几何来自 `terrace_view.gd`，没有新增外部素材。`sunshade*` 沿用已有的遮挡虚化计算，仅对本房棚架、油纸伞和铜壶台启用，镜像和阴影保留。原曝光 AgX 1.12、正交 42°、1152 × 648，沿用游戏缩放。俯视线条仅供复核，不在游戏里显示。
- `tea.gd` 留下每款码头首间；早市的两口候选由 `terrace.gd` 以独立种子决定 B / C 的尝试顺序，按两侧门距、缺角、陈设和带余量的半米网格筛选。失败回退独桥或原陈设。三口以上仍试独桥。每层最多一间茶座，出现次数不代表正式权重。没有新增地牢边或敌群。
- 沿河各条带分成互补的栈面和水域。只有临水边才起栏，水域占地共用于实体碰撞、出生、追击与雾面遮罩。房心目标在干地，双岛不指向河心。木箱或瓦罐沿用本层破碎与高光；岛上茶席固定在背栏。`preview.gd` 只为这两款房中无专属行为的近战实例按干路引导追击，网格按摆件完好时保守绕行。未改战斗核心、角色动作、专属行为、配声或正式入口。

按文末复测方式运行，日志、原片和对照帧保存在外层 `production/reviews/scene_1227_gardens/`：

- `terraces.gd -- batch`：种子 1 至 100，实际预览 A / B / C 分别 7 / 2 / 2 间，B、C 共 8 个接口。图、遭遇、原码头首个快捷位、种子复现、门距与摆件完整时的通路通过。去掉家具后，曲廊任一口或中段封住均断路；双岛只封任一岛仍通，两岛都封则断。`river.gd` 不启用 B/C，保留原 11 间独桥对照组。
- `waterway.gd -- morning seed=14 crew=4 cold`，另测 94、33、64（横河）。16 + 16 + 20 + 20 项全部通过，含逐门归队、各 100 次出生、四人双向移动、冲刺挡水、拐角与茶桌挡弹、北桥通射、近战追击。通射用寿命 90 步的测试弹，普通测试弹 45 步只能飞 9 m；不改变武器。`bridge.gd` 原两种朝向共 48 项通过；`layouts.gd` 200 层 2,350 个接口通过；`cover.gd` 早市 59 / 百货 7 各 54 / 62 项通过。
- `tour.gd -- morning seed=14 crew=4 cold` 和种子 33，另各测双人。加厚血量，B 完成 14/14，C 完成 12/12，四次均离层。C 早期对称版四人第 9823 步曾有 1 帧 `room_at` 返回房外，坐标 `(31.184, 13.25)` 在北岛内，左右偏移 0.0001 m 都识别为 11 号房，未入水（`trace.log`）。改南岛之后最终路线未复现；没有修订共享点判定。真人多人、实战平衡和其他敌人的专属寻路仍待实玩。
- 正常预热直达 8 / 11 房。部分无画面运行提示系统证书库读取失败，定帧退出有 1 至 3 个 ObjectDB 实例回收警告。`film.gd -- morning seed=14 cold terrace action out=<绝对目录>` 与 `seed=33` 拍图；`tea_film.gd` 配合 `--write-movie` 录制两段，按日志 `TAKE` 取 B 420+420、C 780+420 帧。先在已清场房间走路，再重开原遭遇。成片 2,040 帧，60 fps、48 kHz 双声道，全片解码通过。

## 茶座 A · 一水独桥

[14 秒有声过桥与实战](../../../production/reviews/scene_1227_tea/TeaBridge.mp4) · [13°](../../../production/reviews/scene_1227_tea/tea_13.png) · [32°](../../../production/reviews/scene_1227_tea/tea_32.png) · [茶桌](../../../production/reviews/scene_1227_tea/tea_table.png) · [四口门位](../../../production/reviews/scene_1227_tea/tea_plan.png) · [三口门位](../../../production/reviews/scene_1227_tea/seed7/tea_plan.png) · [横河实机](../../../production/reviews/scene_1227_tea/seed7/tea_32.png)。Godot 4.7.2、RTX 5080 Laptop，正交 42°，1152 × 648。短片前 7 秒为清场后的输入走测，后 7 秒从原遭遇开战。没有改敌人技能或配声。

- `tea.gd` 从 `layout.gd` 的早市战斗房里选一间，跳过每种码头第一次出现的房号。两岸均有接口，河口避开切角，门前留 4.5 m，岸边净道至少 2.2 m。全摆件半米网格验证失败就尝试下一种摆法，没有合适位置则沿用旧陈设。每层最多一间，未设正式权重。保留外部图、接口、遭遇资源和原有 A/B/C 快捷入口。
- `tea_view.gd` 将石埠裁成两岸，另铺桥面。河宽 5.6 m，桥净宽 3.7 m，水位低 0.55 m。拱券、望柱、青釉桥灯、荷叶、靠岸竹篷茶船、收拢的伞、茶壶与热茶属程序网格或原有早市器物。`quay.gd`、`weather.gd` 和水雾着色器只在有内河时增加河口遮罩、流纹和局部减雾。未引入外部资产。
- 本次试值：桥面与石埠齐平，拱形在桥腹和栏顶，脚底、受击和地面预警沿用同一平面。两段水域碰撞和石栏一起挡人、闪避、近战视线及普通平射，桥面可对射，抛射规则未变。茶桌长凳固定，瓦罐和木箱共用破碎系统。`preview.gd` 只为本房无专属行为的近战实例复制定义，引导其沿岸走向桥头，不覆盖专属行为。原 AI 在横河种子 7 偏出桥心 4.6 m 时曾沿岸走反，已列入回归。
- 仍待设计者实玩：堵桥压力、贴栏预警、两岸远程互射是否改为开放。自动走测不代表真人多人手感、全部敌人寻路或战斗平衡通过。其余场面仍按[场面草案](../../../production/reviews/scene_1226_pass3/ROOMS.md)另审。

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
