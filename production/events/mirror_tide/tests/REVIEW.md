# 镜水双形态 / 逮住你了 · 样房回归记录（含玩法）

## 2026-12-28 第四版 · 逮住你了

[直接试玩](../Catch.cmd) · [末两轮约 14 秒](three-wakes.mp4) · [四人完整录像](relay.mp4) · [水下三条游线](three-wakes.png) · [普通材质](relay.png) · [同帧剪影](relay-black.png)

- `EN_SteamerCatch_A` 沿用第三版竹编笼盖、红提手、手套与星星，未换模型。按探头轮数而非已亮灯数，前两轮单笼，第 3–6 轮双笼，第 7–8 轮三笼。两只空笼共用网格，独立水痕、可达白边、开盖和误敲下沉。三笼在潜游进度 38% / 65% 先后交叉，出水同拍，声像取三个落点的中心。
- `chase.gd` 保留 14 个起点与方向组合，前六轮沿原路线。后两轮每轮出发时取队伍位置，对每个水口计算到最近玩家的距离，排除上一真笼落点后取最远三个。前两名相差不足 1.2 m 时可让次远点出真笼。选定后不再改道，因此不能只靠种子还原后两轮。
- `tide.gd` 仍按实际攻击扫掠与动作编号去重。浮出 31 步后开放，基础窗口按轮次为 96/90/84/78/72/66/60/54 步，所有人数一致。每名新玩家命中真笼累加 36 步，不刷新、不跨轮；空笼不续时。最后一击立即锁分，原有 19 步反应加 36 步眩晕展示，再下潜 39 步。原档位不变。计时为 60 Hz，基础值属试调。
- `thief.gd`、`pier.gd`、`mirror.gdshader` 和 `room.gd` 只消费规则结果。Godot 4.7.2、RTX 5080 Laptop、D3D12 Forward+，42° 正交样间，1152×648，画面高约 10.23 m，普通出水笼约 100 px 高。四人实录约 45 秒三道水痕分开，47.04 秒差红方，47.37 秒集齐。前景玩家可能短暂遮脸，席位珠仍可辨。两片均为 30 fps H.264/AAC，已解码核对有声。

复测：候选仓根目录，`$g` 指工作区 Godot 控制台版。`series` 另加 `route=3`、`route=9` 各跑一次。图形版加 `silhouette` 可录制同姿态剪影。

```powershell
& $g --headless --path turkon --fixed-fps 60 --quit-after 150 -s ../production/events/mirror_tide/tests/check.gd
& $g --headless --path turkon --fixed-fps 30 --quit-after 8700 ../production/events/mirror_tide/tests/take.tscn -- catch series
& $g --headless --path turkon --fixed-fps 30 --quit-after 2100 ../production/events/mirror_tide/tests/take.tscn -- catch seats=2 tricked
& $g --path turkon --rendering-method forward_plus --rendering-driver d3d12 --fixed-fps 30 --quit-after 2100 ../production/events/mirror_tide/tests/take.tscn -- catch seats=4
```

`check.gd` 新增预期在旧版先报 12 项失败，现 **272/272**。包括两岸换位、途中不改道、双空笼、末步接力和重置。三条路线各 1–4 席共 12 局及双人误敲补救均八次合击、只领取一次。正常和剪影实录均为 3438 步，剪影版还核验出水时模型可见数。脚本输入知道目标，仅验证可达性，非真人难度结论。无画面版有 Windows 根证书读取提示；多进程并行回归时出现 Jolt 任务数上限告警，单进程路线 0 和两次完整图形录制未复现。仅改独立追捕试样、对应清单与交接，无公共契约变化。正式接图及真人手柄待验。

## 2026-12-28 第三版 · 追捕规则与录像已由第四版替代

[试玩入口](../README.md) · [整合交接](../../../../docs/handoff/2026-12-28-事件房整合交接.md)。设计者选「逮住你了」为早市常规事件，另两间作为独立隐藏小游戏。以下三间均为 Preview，新增调校等设计者验收，未挂地图、成就或正式奖励。

### 逮住你了

- [双人完整追捕](crossing.mp4)：约 11.2 秒并游，11.7 秒交叉，13.6 秒 1P 误敲，14.2 秒 2P 先中，14.7 秒 1P 赶回合击。[四人节选](cooperation.mp4)：约 5.3 秒亮三颗，等最后一个席位。仅第一击后显示按席位排好的漆珠，空心有色边，实心带高光。部分命中仅轻颤、眯眼、响木声；凑齐才抛包、冒星、眩晕、亮灯。单人保持一击。
- 14 种起点和游向，每局八次探头。第 3、5、6、8 次有空笼，其中三次两道水痕连续交叉，另一次各游各的。潜行时真笼收手藏脸，两者共用水纹、同时探头、同样检查可达白边，出水音取中点。不是中途替换真伪。冒头 31 步后开放；首轮单人 116 步，2/3/4 人分别 151/163/175 步，逐轮减 6 步。每秒 60 步。
- 同次探头每人最多命中真笼一次；敲空消耗此动作但不锁席位。禁止用连按预存下一次命中后的空挥，打空可在收招时缓冲补击。末步命中仍保留 19 步反应和 39 步下潜。缺席不跨轮累计。每两次误敲扣一分，按净分单人 3/5/7、多人 3/5/6 分档。只验证法棍真实扫掠，非伤害、非击杀。

### 隐藏小游戏

- 躲日头：[单人失误短片](footprint.mp4)保留左实右虚，右边水影直立，水面白点为判定中心，细水沿与判定距离共用 0.405 m。[双人同岸倒影](local.mp4)改为每人脚下采样，实体遮住水面，蓝光判定、闪避留下的缺口及受击反馈也在本岸。仍是左右分队、沉桥、六轮、升桥。每轮至少一人无失误即亮灯，全员无失误灯更大。五灯或六灯直接三档；不足五灯按通过人数占比加全过 0.25 分的累计值，1.75/3.75 分给一、二档。`trap` 实测第二轮倒影中蓝光，五灯三档。
- `Challenge.cmd` 只提高前两间难度，不影响追捕。缺口半宽从 1.15 m 收至 0.82 m，画面和命中判断一致。躲日头扫过时间为原来的 84%，回光延迟为 77%。[水天一色双人高难实录](twilight-hard.mp4)在原红蓝光上增加第三道斜扫，周期 312 步、交替换层，红蓝主周期缩为 246/225 步；换面、提示和已点灯规则不变。普通速度保留作对照。

### 实测

- Godot 4.7.2。`check.gd` **246/246**：14 条路线、错击补救、同帧及错峰敲击、连续按键的真实法棍动作计数、末步命中、失败重置、判定岸别、真实闪避、四五六灯分界和难度隔离等。
- `take.tscn` 模拟输入：追捕路线 0、3、9 各 1–4 席，原速与高难的躲日头、水天一色各 1–4 席，共 28 局均完成且只领一次。四人追捕每局 24 次 `knock`、8 次 `bonk`；双人 `tricked` 误敲后补回。高难水天一色 1–4 人失误 3/6/9/12 次。自动输入知道目标和路线，只验证可达性，不能推断真人难度。图形版 `keys.tscn` 七阶段通过。
- RTX 5080 Laptop，D3D12 Forward+，1152×648、30 fps，实机画面与引擎声音，已查关键帧和五段 H.264/AAC 非静音。追捕录像后补了连按缓冲保护，原录像的逐次按键路线和命中步复测一致。图形版交付录像无脚本或渲染错误；沙箱无画面进程有 Windows 根证书读取提示。共键盘冲突、实体手柄、真人分工、听感和难度待验。

候选仓根目录下运行，`$g` 为 Godot 控制台版。复用下方第二版命令，补充参数如下：

```powershell
& $g --headless --path turkon --fixed-fps 30 --quit-after 8600 ../production/events/mirror_tide/tests/take.tscn -- catch series route=3
& $g --headless --path turkon --fixed-fps 30 --quit-after 1900 ../production/events/mirror_tide/tests/take.tscn -- catch seats=2 tricked
& $g --headless --path turkon --fixed-fps 30 --quit-after 8600 ../production/events/mirror_tide/tests/take.tscn -- challenge series
& $g --headless --path turkon --fixed-fps 30 --quit-after 8600 ../production/events/mirror_tide/tests/take.tscn -- dusk challenge series
```

---

## 第二版归档 · 对岸多人倒影、助攻和旧奖励已废止

2026-12-28 第二版，设计者试玩前。镜水 A/B 共享早市、集合、席位、光阵和开箱。`EN_SteamerCatch_A` 是独立追捕。三者是 Preview，数值为试调。没有改动正式游戏、场景会话文件、核心战斗或全局输入。

- [镜水 A 双人录像](banks.mp4) · [截图](banks.png) · [单人蓝光诱导片段](trap.mp4)。全员集合 90 步后，1、3 席滑向左岸，2、4 席向右，桥面下沉。停止输入或向中间冲刺都不能渡岸。六轮过后升桥 52 步，成功才弹箱，未达档 144 步后重新集合。
- 红光只查本体；蓝光只查映射到对岸的 `(-x,y)`，不会因为实体正在闪避而免判。穿红光的闪避在这对光中划出 2.30 m 的缺口，可供自己或同岸伙伴的倒影通过。第 2、4、5、6 轮有两岸不同方向的独立蓝光。不同玩家判定独立，每人每轮最多扣一次。通过人数占比加全员通过的 0.25 分，累计 1.75 / 3.75 / 5.5 为一至三档。实机对照：单人常规全过；`trap` 在第二轮多向下闪避，第 728 步仅右岸倒影失误，其他五轮通过。
- [镜水 B 双人录像](twilight.mp4) · [截图](twilight.png)。同一地块有水上蒸笼与水下果篮两套碰撞。水口可换面时显示本席黄色交互键，翻转和干地隐藏，开箱采用同一提示。32 步中点切换个人碰撞层；红、蓝只扫对应层，失误退回最近水口，保留点灯。单人两灯，多人四灯，全员上岸抵达右侧莲盘。总失误不超过人数 / 四倍人数 / 其余分别三、二、一档。
- [逮住你了双人录像](catch.mp4) · [截图](catch.png)。七个外围水口加中央井，起点和游向组合出 14 种路线，连续游动，八次探头，四次伴随提前探头的假笼。露出 31 步后可敲，单人首轮窗口 116 步、多人 94 步，每轮缩短 6 步。只接法棍普攻的真实扫掠，沿用可达白边；道具无危险动作，不触发红警、伤害或击杀。每次真笼只计一分，同动作不能重复计分，其他玩家 14 步内追打可助攻。每两次误敲抵消一分，净分 3 / 5 / 7 分三档，6 分且至少两次助攻也能三档。结尾成功时大笼交还包子，失败恢复集合。包子仅作演出。

`tide.gd` 和 `chase.gd` 管规则；`room.gd` 管输入、席位、固定镜头和现有水声、木器、铜锣等音效。`pier.gd`、`mirror.gdshader`、`echo.gdshader`、`ray.gdshader` 管分层、水桥、脚色圈和光阵；`thief.gd`、`submerged.gdshader` 管原创竹编蒸笼、表情、抛物和水线分割。水上部分由地表深度遮挡，水下副本在世界水线裁切，用透明子视口合入水面。A 的倒影单独合成以避免近岸截头；B 的人物仍在翻转中点切层。光阵的 0.21、0.575、0.94 米三股光使用同一地面轴和缺口，蓝光降低透明覆盖率并错开波动。四个演示文件为 RTX 5080 Laptop 实机录制，1152×648、D3D12 Forward+、30 fps、H.264/AAC；输入为脚本模拟，非真人联机。

### 第二版回归

从候选仓根目录运行。`$g` 指工作区 Godot 4.7.2 控制台版：

```powershell
& $g --headless --path turkon --fixed-fps 60 --quit-after 150 -s ../production/events/mirror_tide/tests/check.gd
& $g --headless --path turkon --fixed-fps 30 --quit-after 8500 ../production/events/mirror_tide/tests/take.tscn -- series
& $g --headless --path turkon --fixed-fps 30 --quit-after 8500 ../production/events/mirror_tide/tests/take.tscn -- dusk series
& $g --headless --path turkon --fixed-fps 30 --quit-after 8500 ../production/events/mirror_tide/tests/take.tscn -- catch series
& $g --headless --path turkon --fixed-fps 30 --quit-after 8500 ../production/events/mirror_tide/tests/take.tscn -- catch series route=9
& $g --headless --path turkon --fixed-fps 30 --quit-after 1750 ../production/events/mirror_tide/tests/take.tscn -- trap
& $g --path turkon --rendering-method forward_plus --rendering-driver d3d12 --fixed-fps 30 --quit-after 125 ../production/events/mirror_tide/tests/keys.tscn
```

161 项检查通过，含 14 种蒸笼游线、实际闪避、四人出生点站桩无奖、升桥和失败重试。三间各 1–4 席 12 条模拟输入路线及追捕反向 4 条均只领一次。A 失误 0/0/1/3，B 换面 4/8/12/16 次，追捕两组均八次截获。图形版七阶段切房与键位测试通过；无画面引擎有 Windows 根证书提示，交付录像无脚本或渲染错误。录像复现用图形版 `--fixed-fps 30 --write-movie <输出.avi>`，测试场景参数分别为 `-- seats=2`、`-- dusk seats=2`、`-- catch seats=2`、`-- trap`。

真人待验：共键盘同时多键、真手柄、多位重叠下倒影归属、蓝光读感、追捕末两轮时间及听感。按 [试玩说明](../README.md) 切房。失联席位需按 R 重置，奖励仅展示，不接入随机房池、存档或网络。回退范围为本目录和资产清单三行，不依赖正式玩法变更。

---

## 以下为首版归档，录像及规则已过期

2026-12-28。`EN_MirrorSun_A`、`EN_MirrorDusk_A` 为两间独立 Preview，尚待设计者试玩，不代表正式契约。`room.tscn` / `room.gd` 负责本地输入、席位、演出和重试。`tide.gd` 只派生样间内的 Battle，负责物理步、碰撞、跨层、光幕、计分和领取。`pier.gd`、`mirror.gdshader`、`ray.gdshader` 消费这些状态。没有改动正式游戏或原有事件。

### 首版两间规则

- [躲日头 · 双人实录](shade.mp4) · [一次缺口半速](ripple-half.mp4) · [双岸截图](shade.png)。从中央集合盘开始，金色入射与青色回光以两岸中线对称。单人回光滞后 143 步，多人 54 步。闪避无敌段碰到入射线会在该束光留下宽 2.30 m 的横向缺口，同时作用于源和回光，下一束不继承。同一步先统一收集所有人的踩水，再判断命中。回光中有人未用闪避从人为缺口经过才记借光。自然缺口不算。六轮依次是单扫、双列、交叉、换岸、两岸对扫和转向扇扫。末轮为两道边行进边转向的光，不是固定轴心。
- 每轮每人至多一次失误。灯笼按轮亮起，部分通过较小，全过较大。每轮得分为通过人数占比，全过另加 0.25。六轮合计 1.75 / 3.75 / 5.5 三档，最高档还要求至少一次借光。未达档位等 144 步恢复准备踏板。实录九次踩水，七次队友借光，一次自己借光，一人次失误，三档一次领取。
- [水天一色 · 双人实录](dusk.mp4) · [水下截图](dusk.png)。同一平面坐标有两套独立碰撞层。蒸笼拦水上，果篮拦水下。石埠上八片镜水，站在水中按交互，角色单独翻面，移动方向不变；32 步内完成，中点换碰撞层，边缘落点只挪出目标层障碍。上层金光、下层青光各自扫过，受照退回自己最近一次换面的水域，已点灯保留。单人两灯，多人四灯；全部取到且所有人回到水上右侧莲盘后开箱。全队失误不超过人数为三档，不超过人数四倍为二档，否则一档。实录共八次换面、两次失误，三档一次领取。
- 两间均只转发移动和闪避，交互取新按下沿，分数不改生命、装备或金币。落箱后 55 步才能领取；共用一个箱，第一个有效交互代领。箱盖金珠表示档位。掉线后由 `R` 回准备场清理席位，不支持途中补人。

### 首版画面与声音

使用现有木叶、法棍、席位笔触、早市石埠和天气系统；复用旧样件 `water_gates/harbour.gd` 的石岸、摊船和水滴工具，不调用其控制器、时空枪或旧关卡。复用 `borrow_shadow` 食盒演出、项目水声、石岸混响、脚步和铜锣，没有外部音源或音乐。拍摄使用 RTX 5080 Laptop、D3D12 Forward+、1152×648、30 fps、MSAA 4×，正交水平 42°，两间分别俯视 37°、42°。

第一间使用项目实时反射相机按横向对岸坐标采样；第二间额外一台正交相机只拍水下层，角色绕脚底翻转，交界处用水纹遮渡，在中点交接渲染层，没有通用任意物体双面几何裁切。两种物件都沿用早市光照，水下作冷色处理，并非完整的第二套黄昏城市。水面上挡住水下队友的整排摊位会变淡。多人同点仍可能重叠，暗处读图、实际按键冲突和听感需真人复核。

### 首版回归

候选仓根目录，`$g` 指 Godot 4.7.2 控制台版：

```powershell
& $g --headless --path turkon --fixed-fps 60 --quit-after 150 -s ../production/events/mirror_tide/tests/check.gd
& $g --headless --path turkon --fixed-fps 30 --quit-after 8500 ../production/events/mirror_tide/tests/take.tscn -- series
& $g --headless --path turkon --fixed-fps 30 --quit-after 8500 ../production/events/mirror_tide/tests/take.tscn -- dusk series
& $g --path turkon --rendering-method forward_plus --rendering-driver d3d12 --fixed-fps 30 --quit-after 110 ../production/events/mirror_tide/tests/keys.tscn
```

`check.gd` 56 项通过，包括 90 步集合、原地无奖、重新亮盘、独立换面、干地拒绝、两面边缘落点和战斗隔离。`keys.tscn` 六阶段通过，模拟 F2、右 Shift、回车、数字切换和重开。`take.tscn` 分别跑两间各 1–4 人，八条路线均只开一次箱。第一间借用他人缺口 0 / 7 / 9 / 14 次，单人自用 3 次；第二间换面 4 / 8 / 12 / 16 次。固定输入只提交移动、闪避和交互，不改位置和进度。模拟席位不代表真人手柄已测。

录像以 `--fixed-fps 30 --write-movie <输出.avi>` 启动测试场景，参数用 `-- seats=2` 或 `-- dusk seats=2`。双人完整录制日志无脚本或渲染报错，录后又补了水缘避障保护，路线复测时步数及结果一致。无画面进程有 Windows 根证书提示。提前强行截断部分短片时引擎报退出对象残留提示，完整通关录制及切房测试未复现。独立样板回退范围为本目录和资产清单两条登记；后续接图须另行确认房间锁、退出、权威结算与奖励归属。
