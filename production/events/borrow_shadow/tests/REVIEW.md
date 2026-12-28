# 借个影儿 · 水镜版技术记录（含剧透）

2026-12-27，`morning.borrow_shadow.mirror.01`。按设计者建议，踩机关后进入上下水镜，绕障到箱，宝箱破水回到石埠。设计者通过单人六图和第二轮[入场与开箱](surge-and-gold.mp4)。旧扁担秤样间另归[奖励房 01](../../../rewards/morning_scale/README.md)，不同时注册到事件池。

## 结构

- `encounter.gd`：60 Hz 规则。`WAIT → OPEN → PLAY → FOLD → RISE → READY → TAKEN`。11 × 5 格，局部 x 向屏右、z 向前岸，格宽 1.25 米、深 1.28 米。图按下岸坐标写，`X` 是真人侧障碍，`#` 是水镜侧障碍，映射 `(x,z) → (x,-z)`。上下障碍合并到同一组 Jolt 碰撞体，闪避也不能越墙。不设失败、计时或扣血。接入时按房间存图号、阶段、领奖状态，不能从镜头状态判定完成。
- `room.gd` / `room.tscn` / `Play.cmd`：原早市天气，水平 42°，平时俯角 32°。72 步转入，58 步合回；只在变镜期间暂挂移动。按 N 换题，按 R 原题重试。首景固定，之后同组不重复。单人键鼠，手柄 Start 切换。没有文本、指路、提示音、倒计时或内置解法演示。
- `reflection.gd` / `double.gd` / `seam.gdshader` / `tide.gdshader`：独立半高 SubViewport，上岸水色、琉璃瓦和荷叶。转入后主相机 28°，镜面 38°，正交取景宽度相同，缩放随窗口比例变化。只有主世界接输入和声音。复用奖励房的角色网格绑定，实时复制姿态，不重播旧版延时轨迹。没有第二个战斗单位。
- `shore.gd` / `crown.gdshader`：早市石埠、启动盘、蒸笼、漆木宝箱、水冠、水滴和退水。复用奖励样间 `quay.gd`、`props.gd` 与早市 `landfall.gdshader`，未改主项目资源。宝箱飞行 69 步，落地后重新按交互只发一次 `claimed`；金币造型为占位，不写正式经济。拟音复用大包样间合成的水声、扣响和项目脚步池，不加配乐。工程交接时需将样间间的复用改为审核后的共享资源引用。
- 同一层正式接入、重访、存档回滚、联网未实现。不要把本房当成普通多人奖励房或把测试路径带进正式房间。

## 第四轮 · 全员集合

设计者认可多人画面和玩法，指定改为全员同踩 1.5 秒后通过。[四人集合实录](gather.mp4)只到水镜展开。接图以本轮为准，不沿用第三轮录像里一人启动的方式。

- `encounter.gd`：单人原盘半径 0.57 米，即踩即开。2–4 人共享中央盘，半径试调为 1.5 米。每步移动后检查本房所有席位，全部处于 `FREE` 且脚底中心在盘内连续 90 步才发一次 `engage`，随后转入原 72 步演出。缺人、离盘或动作打断即清零，不锁输入、不设等候上限。等待中换席仍重开准备场。
- `shore.gd`：仅多人扩大并压薄盘面，脚底色标随盘下沉回地面。不增加倒计时、进度圈或教学。仅本事件生效，不改通用机关、多人箱、战斗或地图接口。
- `tests/pairs.gd` 旧版在 18 组边缘等待用例全部失败，改后多人 522 项通过；`tests/routes.gd` 单人 53 项通过。按下方命令跑 `roster.tscn` 通过 7 个场景状态，`check.tscn` 和 `regatta.tscn`（分别 `seats=2/3/4 series`）无画面各 6/6。Windows 无画面模式仍有根证书读取告警。RTX 5080 Laptop D3D12 实录四人首图跑至领取，模拟方向输入第 221 步站齐、第 310 步启动、第 382 步交还控制。未测真人四手柄或联网。
- 手验：让一人留在岸边，其余人等超过 1.5 秒，镜头应不动；到齐后约一秒时任一人离盘，再回盘应重等完整 1.5 秒。单人无需等候。

## 第三轮 · 回浪与本地双箱试样

`morning.borrow_shadow.mirror.pairs.01`。`Party.cmd` 使用 `-- pairs`，与 `Play.cmd` 共享 `room.gd` 和早市光照；单人布局、碰撞尺寸、进出时间不变。`seam.gdshader` 和 `reflection.gd` 在原 58 步合回内从分界线起浪，再带走镜面平台。`sound.gd` 为本房机关、锁扣、铜钱的独立副本烘入约 23/40/59/85 ms 的衰减早反射，保留原声池与脚步、水声，不改大包音源或共用总线。[同增益实录：先旧后新](quay-ab.wav)。

- `twin.gd` 以 8 种支路编排 6 组 17 × 7 格布局。两侧分开，四人时各有起点，同箱最短路等长且只在目标汇合，实际自由走动仍可能重叠。镜头取景覆盖宽板，关闭该试样内常规战斗镜头的牵引，保留墙体。`room.gd` 只在等待期接受新席，按房间打乱席位，R 保留分组、N 重新抽；不能把测试脚本虚拟席位带入试玩。
- `encounter.gd` 按箱保存候选、胜者、锁定步、领取步。一箱先到不必继续站住；同一步同箱平局按事先乱序的席位优先，双箱同一步完成也只折回一次。`marked` 是确认归属，不发物；落地后持有人重新按交互，每箱一次 `claimed`（`box`、`slot`、`at`）。这是本地样间试调，正式接入须持久化房间、分组和两箱记录，另议断线、平局和三人收益。
- `cutout.gdshader`、`tide.gdshader`、`reflection.gd` 和 `shore.gd`：暖朱、靛蓝、藤黄、紫墨；脚底笔触与墨影和漆板同色，双色箱锁定后合为胜者色。上层 7.25 米取景高，38°，实际镜头 1152 × 648，AgX 1.12。首拍箱底压住头，调整悬起高度为 1.82 米；分开落点到左右 3.68 米，降低压住等候者的概率。[2/3/4 人同机位对照](colors.png) · [四人含声实录摘录，剪去解法](twin-tide.mp4)。

```powershell
& $g --headless --path turkon --quit-after 160 -s ../production/events/borrow_shadow/tests/pairs.gd
& $g --headless --path turkon --quit-after 120 ../production/events/borrow_shadow/tests/roster.tscn
& $g --headless --path turkon --fixed-fps 30 --quit-after 5200 ../production/events/borrow_shadow/tests/regatta.tscn -- seats=3 series
& $g --path turkon --rendering-method forward_plus --rendering-driver d3d12 --fixed-fps 30 --quit-after 1000 --write-movie E:/Turkon/production/events/gather-live.avi ../production/events/borrow_shadow/tests/regatta.tscn -- seats=4
& $g --path turkon --rendering-method forward_plus --rendering-driver d3d12 --fixed-fps 30 --quit-after 5200 ../production/events/borrow_shadow/tests/regatta.tscn -- seats=4 series
```

第三轮：单人 47 项、多人 432 项规则检查通过；模拟设备 7 个场景状态通过。`tests/route.gd` 仅供测试。`regatta.tscn` 以方向输入走图，`seats=2/3/4` 无画面各 6/6，显卡单人和四人各 6/6，双人、三人各首图实录通过。含同帧锁定、分别或同时开箱、等待、错色和去重检查。没有真人四手柄或网络测试。拔手柄后 R 重开清席，不做中途接管。

## 第二轮演出

- 原先画面平移且水线始终等宽。现将水头、碎沫与岛的运动分开，镜面相机先错开 2.24 米，追到时回摆 0.24 米，在第 72 步复位。只改转入；合回、出水、碰撞与六图规则不变。实拍修去水珠的斜向拉丝，浪头用低频轮廓，白沫集中在前沿。
- `cutout.gdshader` 只给本事件的 `double.gd` 使用。不做半透明叠色、法线边光；以脚下为锚，在镜面相机平面叠浓墨、淡墨和飞白。复验移动中与靠岸时的头发、腿和武器剪影。正式玩家与扁担秤的墨影材质不变。
- `shore.gd` / `treasure.gd` / `gold.gdshader`：消费 `TAKEN` 的步龄。开箱第 19 步解除蓄劲、27 步掀盖，光从箱缝过渡到局部扇光；初拍箱口发白，缩短亮衬、降低灯强并复拍。内盖金纹取自启动盘。9 枚方孔钱与 44 片碎金分两批 MultiMesh 绘制，钱收向领取者当下位置；112 步关灯退场。无新增输入锁，不等演出发奖，换题可立即中断。铜钱不是可拾取实体或金额。
- `sound.gd` / `room.gd`：在原水声和声池上补原创锁扣、铜钱散响，GDScript 离线式合成 PCM，24 kHz、16 位、种子 15027、各两变体，复用空间、音高微扰与限幅。无新外部资产。复听锁扣、弹盖、箱体落地和收钱的同步，检查开箱后立即跑开、重开或换题是否有残留。

## 验证

仓库根目录，`$g` 为 Godot 4.7.2 控制台版。`route.gd` 只在测试中调用 AStarGrid2D。`check.tscn` 使用八方向模拟输入从出生点走到领取，第二间中途触发一次 R，完成后走正常 N 键分支。

```powershell
& $g --headless --path turkon --quit-after 150 -s ../production/events/borrow_shadow/tests/routes.gd
& $g --headless --path turkon --fixed-fps 30 --quit-after 4400 ../production/events/borrow_shadow/tests/check.tscn -- series
& $g --path turkon --rendering-method forward_plus --rendering-driver d3d12 --fixed-fps 30 --quit-after 4400 ../production/events/borrow_shadow/tests/check.tscn -- series
& $g --path turkon --rendering-method forward_plus --rendering-driver d3d12 --fixed-fps 60 --quit-after 1200 --write-movie E:/Turkon/production/events/mirror-showcase.avi ../production/events/borrow_shadow/tests/check.tscn
```

第二轮规则 47 项通过，含上下通路、贴边直线、连续闪避、空中抢领与去重。无画面、RTX 5080 Laptop D3D12 各跑通 6/6，每图只领取一次。`check.gd` 实机检查入场先后、控制恢复时归位、墨剪影材质、预震、光与盖同步、九钱跃起、归身和退场；第 3 号图额外验证跑开超过 2.5 米，六图均为 `visual faults=0`。首图实录 1152 × 648，60 fps、977 帧，AgX 1.12，48 kHz 双声道峰值 -11.1 dBFS。上方摘录删去解题过程，转场后短暂停帧仅供看片。[上一轮实机对照](qa.mp4)含路线。Windows 无画面模式有系统根证书读取告警。未做真人手柄、多显示器或实际地图压力测试。
