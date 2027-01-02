# INT-02 · 启程、事件、奖励与归厅

2026-12-29，收尾基线 `integration/v0.0.5` 的 `db63d7f`。这是可返回、可重开的单人整合试玩，待设计者验收。不是发行主入口，不是完整一层的通关验收。

## 01/01 普通战威胁值

[Play.cmd](Play.cmd) 已用[威胁编队](encounters.gd)替换普通战固定小队。单人首层第一间**实际锁门的普通战**必为 5 只，分 2+3 或 3+2。可以先在岔路试探一扇门，半秒内退出再进另一间；未锁门、事件战、回访不消耗首战。留意独桥、拱门和常驻冰轨的压力是否低于开阔场，特别是同波铺地、远程交叉火力和巧克力亡语的空窗。

- 生成图纸后、预热前排好本层波次，首层另备首战。`RunSession` 复用原进房裁决；锁门后只切换一次，沿用原水岸寻路、出场、警戒、死亡与清场。`THREAT` 日志：`room` 为房号，`ground` 为地形位，`base` 为地形调整后的单人预算，`target` 乘了开局人数倍率，`actual` 是实际编队合计，`waves` 是各波只数。编队不推进战斗 RNG，不计银龙，倒地不重算。出生候选排除角色身体重叠，随机取点全失败时才复查房内干地。
- [设计与试行参数](../../docs/decisions/2026-12-31-威胁档位与铸金.md)：早市、百货共九种，单只 1 / 1.25 点。无地形减量的标准房按 `6.18 ± 0.5` 抽，人数每多一席预算乘 1.13。同种子多人只数上限 `floor(单人只数 × 1.45)`，不足的压力靠二档配比补，不加第二次人数系数。当前每波最多 4 只，未做二层群怪或多人伤害调整。首领、精英及事件战不套普通编队。
- [2 万个房间种子](tests/threat.gd)，单人平地含稀疏和密集例外，不含首战：4 / 5 / 6 / 7 / 8 / 9 只分别为 1589 / 3717 / 12892 / 1404 / 298 / 100 间，三波 1002 间。下表只取其中 **16609 间标准房**，按相同种子比较。金币是碎三件、开一箱、全捡、无加成的每席理论均值，不是实收或全层平均。

| 开局人数 | 普通敌 HP 倍率 | 平均只数 | 实际平均威胁 | 期望金币 |
|---:|---:|---:|---:|---:|
| 1 | 1 | 5.78 | 6.174 | 6.178 |
| 2 | 1.5 | 6.66 | 6.981 | 6.356 |
| 3 | 2.1 | 7.53 | 7.898 | 6.558 |
| 4 | 2.8 | 7.78 | 8.907 | 6.780 |

## 01/01 实体掉金

从 [Play.cmd](Play.cmd) 正常开局，左下角初始 5 金（试用，不计入累计收集）。在普通战消灭敌人、打碎篮筐或纸箱，末波结束会在附近空地落下一个主题箱。靠近站定按住 `F` 半秒，箱子吐出金币后收起。走近自动吸金，核对头顶增量和左下余额。可以先留几枚去别处，再回原房收走；跨层只带走钱包。早市[散币](../../../production/reviews/mint/morning_coins.jpg)、[金条](../../../production/reviews/mint/morning_bar.jpg)与百货[开箱](../../../production/reviews/mint/mall_flight.jpg)为本机审片，不入仓库。

- [房间掉落](loot.gd)只登记普通房 `BattleRoom.wave_member` 的波次主身，再用 `foe_down` 结算。木桩、额外召唤、换相离场和首领占位不进普通池。`piece_broken` 由近战、光束或弹丸的实际破坏者触发，逐件一次，`break_bonus_bp` 暂为加概率百分点。房间种子、层、房号、来源、波次席号或摆件序号决定抽签，战斗随机流不参与。`room_cleared` 生成独立 `Spot`，不挡路，沿用所在主题的箱子与交互。重返不补箱。
- [铸金](../rewards/mint/piles.gd)按房间、归属和实际通路处理，半径 1.2 米第七枚合条。落地后同房 1.05 米内可吸取，隔墙隔水不合不吸。共享币一人拾取，每席按自己 `bonus_bp` 收全额，个人币仅本人能吸。`Wallet` 记万分位收入、整数支出，`Fighter.gold` 在整合地牢步末显示可用整数。现有战斗 `gold` 收据按本席记一次；新增交易直接走钱包，勿再写角色整数或重复发同一收据。`Gifts` 在整合入口仅供热汤使用。[模型和抛落表现](loot_view.gd)不结算。
- 后续层及剩余普通奖励位的箱子暂沿用[首层表](../../docs/decisions/2026-12-31-商店分档与补给价格.md)，不套物价倍率，不再加旧箱 20 金。敌人掉金复用编队档位，当前理论均值为 `4.37 + 0.15 × 碎件数 + 0.22 × 实际威胁`，**6.18 金不是保底**。箱表尚未按房间基准威胁分档，不因多人额外加量。未接精英/首领档、额外物资、事件实发、特殊道具三秒协杀、局外开局成长与断局存档。
- [商店库存](shop_stock.gd)只验证合法货池、抽档和成交后原位补货。食材店六格，按开局人数合计 6/8/10/12 件；三种酱不补货，血瓶单列。保留同一份 `Stock`，成交回调须同步完成资格、扣款和交付。还没有商店房型或实际购物；目前整合便当只有四件食材，不能用白盒道具冒充完整货池。

## 12/31 普通战摆件

[整合图纸](floor.gd)在原双主题房型确定后用[独立房间种子](prop_clusters.gd)补可破坏摆件，不改拓扑、敌群和旧独立巡游。保留原手摆点，新增位置优先沿边，紧凑岸位可用一叠小蒸笼。抽签目标 2 / 3 / 4 堆先试 15% / 70% / 15%，空间不宜硬塞时优先保通道。**这轮可以试打摆件，尚不能用真实掉金购物**。定价与血瓶见[试行表](../../docs/decisions/2026-12-31-商店分档与补给价格.md)。

宿主机 `tests/fragile_counts.gd -- strict`：种子 1–128 和 294，共 705 间普通战，2 / 3 / 4 堆分别 128 / 468 / 109 间，按半米网格检查摆件完整时门间通路，冰轨房另避开冰区。`tests/catalog.gd` 136 项通过，`tests/route.gd` 带截图 104 项通过（种子 33、78，含模型和高光绑定、出生和换层）。退出仍报 5 个 ObjectDB 实例和 4 个资源，图形测试另有 7 个 Texture RID；非性能验收。

实机近景，原正交战斗镜头、1440×810、RTX 5080 Laptop；仅取景时隐藏 HUD，图在本机仓库外：[双岛窄岸](../../../production/reviews/mint/clusters_89_2_baskets.jpg) · [码头货箱与陶罐](../../../production/reviews/mint/clusters_33_3_freight.jpg) · [百货散座](../../../production/reviews/mint/clusters_78_3_cafe.jpg)。试玩时留意清场前后的绕行空间、黄高光辨识度和是否有专门回头砸摆件的意愿。

## 怎么玩

设计者电脑上双击 [Play.cmd](Play.cmd)。直接启动同一个 Godot 工程里的 [journey.tscn](journey.tscn)，换房、开局、归厅不重启进程。

1. 龙女从灶间出发，`W` 走近中央画卷，`F` 观画。镜头停定后按 `↑` 或向上拖动画心，`F` 确认。预览时 `Esc` 撤销。
2. 退镜进启程之庭，在画前按 `F` 备行。上下选行、左右换内容，也可鼠标点选。选「共同入画」启程；「暂别」或 `Esc` 撤回。庭中靠画按 `Home` 重新观画，再 `Home` 选原厅，`F` 返回。
3. 入局直接控制追画人。`WASD` 移动，鼠标瞄准，左键或 `J` 攻击，长按蓄力，右键或 `K` 技能，空格闪避。按住 `F` 使用灶台、宝箱；靠近阿折按 `F` 交谈。`M` 展开地图。
4. `Esc` 小憩，可继续、调帧率上限与垂直同步，或二次确认放弃。倒地后自动归厅。关闭窗口会结束试玩，**没有断局续玩**。
5. 地图「事」房内有带名字的金色笔圈。站定按住 `F` 半秒赴约，事件中用新按的 `F` 互动。可离开时点右上角「返回地牢」，或从 `Esc` 小憩菜单返回。会回到原来站的位置，未结束的邀请仍能继续。八轮追逐、送餐运行、战斗签和机器出结果时暂锁返回。
6. 地图「奖」若在早市，有一处会是「扁担秤」。用同样的笔圈进出，领取要松开再按 `F`。同层没生成早市奖励位就没有此房。余下奖励位仍可开旧箱。

## 单人事件接线

- [事件位与进度](event_world.gd)：原图纸每层 2 或 3 间事件，可能只落在其中一个主题。同主题先轮遍再重复；用实际图纸种子、主题及房号定内容，不依赖访问顺序。撤掉该房旧签、碰撞、抽签提示与给奖。入口笔圈和蒸笼转场暂用现有素材，不是正式房间装饰。
- 早市「逮住你了」仅 CATCH，未达档回集合盘，同路线重试；「借个影儿」单人六景之一，一箱；「大白胖肉包」正反两面同一个房号，战斗签从命中至回正面锁门。百货「请取餐，别取错」固定订单和方向，零档也可离场但不刷新；「食来运转」每台五次试抽，排除起始食材，保留招待、坏炸弹与待取状态。独立试样的付费与伙伴没有搬进局内。
- [舞台](event_stage.gd) 按需建立带独立光照和碰撞的视口，借用原 `Battle`、战斗角色、Actor、镜头、设备与 60 Hz 步进，不加载独立 `room.gd`。银龙暂隐。回到地牢时恢复镜头、单向门碰撞层、冰面、地图和银龙，释放演出、音频总线和临时视口。未完成的活动只保留停用的规则及必要碰撞。换层销毁，未写存档。
- [武器直击](../events/activity.gd) 统一由 [EventBattle](../events/event_battle.gd) 核对。敲笼、推餐、敲包子只认在有效阶段提交的本席武器普攻或蓄力。替换普攻、满层普攻光束算；技能、道具、伙伴、攻击附带的甩滴、爆炸、反弹、分裂及上轮余弹不算。每次动作去重。仅限事件机关，不限制对真正敌人的伤害。
- 只有规则发 `claimed` 才按房间及箱号、签号或抽次登记占位结果，保留档位与附加分。事件不向背包、钱包发货，试抽不扣钱。扁担秤属奖励房，两个隐藏小游戏也不进常规事件池。
- [扁担秤](../rewards/morning_scale/README.md) 复用同一舞台，不运行样间脚本。每层图纸按房号取第一间早市奖励，保留 `REWARD` 图标，撤销旧箱及碰撞。第一次实际赴约才消费六景序列，首景 0，同局跨层续抽，组内不重复。离场清理墨影与短时承重，锁定、运送和待领状态冻结；领完返回才关闭邀约。未实装正式奖励分配或磁盘恢复。

## 接入边界

| 交接点 | 本轮实现与替换位置 |
| --- | --- |
| [大厅 B](../../turkon/hall/hall.gd) | 可注入人形组件。用实际位移和画心局部标记对位，指尖接触才推镜；折画预览不建地牢。仅庭院的 `prepare_requested` 打开邀约。独立大厅不注入时仍用原角色。 |
| [便当](../../turkon/journey/departure.gd) | 追画人、武器、食材、酱四个稳定 ID。`begin/change` 只改草案，`submit` 锁定一次，首层揭幕后 `arrived` 才写 `user://journey_bento.cfg`。失效格需补选，取消不发物。不是局次快照、永久进度或解锁池。 |
| [启程](journey.gd) | 暂用纸本菜单、实时预览和蒸笼遮幕代替正式庭院、越框递盒与变身。默认木叶，织丝者仅为试型外观；法棍、紫糯玉米、百货四件食材、四种酱头槽可选。常规为占位，未做难度、独立角色技能和多人选择。 |
| [局内](floor.gd) | 复用 `connected.gd`、`DungeonSession`、`DeviceInput` 和原 60 Hz 规则。`Pantry.fit` 与 `triggers.hold` 仅开局一次。银龙只跟随，不占席、不发弹、不结算；特殊过场暂隐，落点重聚。未接自动战斗、跨障碍寻路与正式同行演出。木叶三招粗版和白盒快捷键不开放。 |
| [普通战斗](encounters.gd) | 按实际图纸种子、层、房号与地块主题生成，普通敌生命按开局席数在本层副本上缩放，不改样板资源。早市肉包、水饺、豆浆、油条、鲜奶、茶叶蛋、锅盔、甜咸豆花（一对占一个名额、一份威胁和一份金币，同一波不出两对）、潜水肉夹馍（同一波最多一只）、旋风春卷、烫嘴糖三角（窄房里茶叶蛋和锅盔少见）；百货巧克力、冰淇淋、[猪猪奶茶 R2](../enemies/mall_four/tea/tea.gd)、千层面。预热含首战备选，不保证单局全见。 |
| 关卡与退出 | 首层奇数种子早市在前、百货电梯回井，偶数反序、早市雾渡回船厅。后续层暂沿用主题顺序。旧热汤和两波队长仍占位。沿用首领清场出口换层；地牢和事件共用 `FloorSession.check_wipe`，`on_wipe` 只在整合局接管归厅，老样板照常重启。 |
| [显示偏好](../../turkon/journey/display.gd) | `user://journey_display.cfg` 独立存不限、60、90、144、240、300 与垂直同步；同步开启时还可能受刷新率限制。未改规则时钟，非实测帧率承诺。 |

## 主机依赖

需要 Godot 4.7.2 和工作站制作库。首次启动由 [prepare.ps1](prepare.ps1) 从**仓库上一级** `production/characters/` 的 `hall_avatar_pilot/contact_take/lab/pearl` 与 `hover_pilot/drift/lab/silver` 取冻结组件，复制到 Git 忽略的 `turkon/_journey_local/`，再导入。已有副本内容不一致会停下，不覆盖母版。仅供本机内部验证，不将副本或审片提交、转交虚拟机或打进发行包。尚无独立发行所需的授权、导出和冷启动验收。

`project.godot` 未指定新主场景。**Claude 虚拟机不跑整合渲染、全量套件或压力测试**。后续先由宿主机完成伙伴来源、奖励与全层回归。建议生产开发在私仓，公开阶段版单独从审核清单导出，排除本机组件、录像、母版、预览和日志。切换主入口前须在新检出中验证 `turkon/` 不依赖上级制作库、`res://../production` 或本机绝对路径，完成授权与冷启动、导出包复测。此处未迁移或发布。

## 宿主机复验

2027-01-01 威胁增量：`threat` 61 项（含种子 33、78、2、12、16、43、294 的 41 间普通战，逆序移位进房、将敌人 HP 设零等候清场，含四席倒地一人）；`catalog` 136、`economy` 35、`gold` 37（不留帧）、`route` 104（1440×810 留帧）、`rules_test` 20、`bridge` 25、`tides` 55 均通过。不是四人整局试玩、全程步行或帧率测试。`party_test -- gate arrive clear` 18/19：单人法棍自动清两房 150 秒超时，基线 `4d4a868` 独立导出复现相同位置、怪物余血和两次倒地；玉米和双人通过。未调角色、旧白盒或该测试时限。

```powershell
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon --fixed-fps 60 -s ../production/journey/tests/threat.gd
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon --fixed-fps 60 -s ../production/journey/tests/newcomers.gd
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon --fixed-fps 60 -s ../production/room_layouts/tests/bridge.gd -- morning seed=78 crew=4 cold
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon --fixed-fps 60 -s ../production/room_layouts/tests/tides.gd -- morning seed=55 crew=4 cold
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon --fixed-fps 60 -s ../production/dungeon_floor/tests/rules_test.gd
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon --fixed-fps 60 -s ../production/whitebox_room/tests/party_test.gd -- gate arrive clear
```

2027-01-01，新增三组：铸金 16 项，经济 35 项（含四席规则、真实弹丸、模拟商店货池），掉金 41 项（含 8 张图）。图形回放使用原波次与按键，测试脚本移位、将敌人生命设零、强制摆件掉率并注入七枚测合条，不等于自然掉率抽样或四人实玩。原整合图纸 136、事件规则 26、地牢规则 20、启程与归厅 90、整合事件与扁担秤 109 项通过。无画面测试仍有证书读取告警；部分进程退出仍见 5 个 ObjectDB、4 个资源及图形模式 7 个 Texture RID。

```powershell
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon -s ../production/rewards/mint/tests/rules.gd
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon --fixed-fps 60 -s ../production/journey/tests/economy.gd
../Godot_v4.7.2-stable_win64_console.exe --path turkon --resolution 1440x810 --fixed-fps 60 --disable-vsync --quit-after 6000 -s ../production/journey/tests/gold.gd -- shots=E:/Turkon/production/reviews/mint/
```

Godot 4.7.2、Forward+ / D3D12、RTX 5080 Laptop。仓库根目录运行，`route.gd` 可在 `--` 后加 `shots=<已存在的仓外目录>` 留帧。测试的便当与偏好不读写玩家配置。

```powershell
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon -s ../production/journey/tests/departure_test.gd -- write
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon -s ../production/journey/tests/departure_test.gd -- read
../Godot_v4.7.2-stable_win64_console.exe --path turkon --fixed-fps 60 --resolution 1600x900 --disable-vsync --quit-after 60000 -s ../production/journey/tests/route.gd
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon --fixed-fps 60 -s ../production/journey/tests/event_rules.gd
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon --fixed-fps 60 -s ../production/journey/tests/catalog.gd
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon -s ../production/journey/tests/fragile_counts.gd -- strict
../Godot_v4.7.2-stable_win64_console.exe --path turkon --fixed-fps 60 --resolution 1600x900 --disable-vsync --quit-after 36000 -s ../production/journey/tests/events.gd
../Godot_v4.7.2-stable_win64_console.exe --headless --path turkon --fixed-fps 60 -s ../production/whitebox_room/tests/enemy_view_test.gd
../Godot_v4.7.2-stable_win64_console.exe --path turkon --resolution 1280x720 --fixed-fps 60 --disable-vsync --quit-after 2500 -s ../production/mall_room/tests/tea_film.gd -- shots=tea cold seed=3 out=E:/Turkon/production/reviews/journey_i1/
```

- 12 月 29 日收尾：图纸 136、事件规则 26、敌人规则 44、敌人表现 48、百货道具 47；1600×900 不留帧回放大厅路线 88、整合事件 109，合计 498 项通过。与下方留帧版的差异是存图断言。图形退出仍报 7 个 Texture RID。未做多人性能或发行包验收。
- 奶茶 R2：[表现用例](../whitebox_room/tests/enemy_view_test.gd)核对五发管口、预热、敌弹离管放大 2.4 倍、打断、闪白、冻结、退边、液面独立及糖浆回稳；[百货实景](../mall_room/tests/tea_film.gd)在指定位置调用正常生成与飞弹池，留 0、42、49、50、54、188、219 步七帧。没有替换试镜实例或改血量。仅用于检查表现，不代表随机层一定在奶茶店旁刷出它。
- 宿主机仓外 `production/reviews/journey_i1/pearl_bright/tea_r2.mp4`：上方录帧命令将 `shots=tea` 换为 `shots=edges`，在 `--` 前加 `--write-movie <仓外路径>.avi`。从 `TEA START` 起第 39 帧淡墨、55 帧可达白边、102 帧蓄力转红、290 帧第五发离手退红。录制结束时另见 2 个 ObjectDB 实例回收提示，随 F06 跟踪。
- 12 月 29 日接入复核：[图纸覆盖](tests/catalog.gd) 136/136，[事件与奖励实机](tests/events.gd) 127/127，[大厅路线](tests/route.gd) 102/102。实机均 1600×900，追加 `-- shots=E:/Turkon/production/reviews/journey_i1`，断言数含留帧。新增同一食盒未完成退回、运送暂停、待领再进、领完去重与跨层轮换。修前 33/78/122 均误选早市码头，修后精修店面均选百货房，前两张图另验证灯牌与炉火实例；不强求短墙放满所有店。[复现种子和边界](../../docs/handoff/2026-12-29-现有内容整合交接.md)。
- 本轮另验 `event_rules` 26、`rewards/morning_scale/tests/flow.gd` 38、`party.gd` 无画面 8、`check.tscn` 不传送自动走取 6/6；`whitebox_room/tests/moves_test.gd` 48、`enemy_view_test.gd` 38、`room_layouts/tests/item_warm.gd -- mall seed=43` 9、`fog_ferry/tests/connection_test.gd` 64。用上列无画面脚本命令替换 `../production/` 下路径，`.tscn` 不带 `-s`。没有新作音频、真人多人、性能压测或发行包测试；两次最终图形回放退出仍报 7 个 Texture RID。
- 12 月 29 日增量：`event_rules` 26 项；`events` 在同局早市在前的三层（手动换层输入种子 33、78、122）覆盖五间各两次进入、时钟、回访、资源释放及两种领箱，1600×900 含仓外留帧 89 项。`route` 同分辨率含留帧 100 项，新增玉米赴约、暂停返回、换层后事件内模拟致命伤归厅。`events` 与 `route` 可在 `--` 后加 `shots=<已存在的仓外目录>`。测试直接定位到事件点、目标和水镜终点；不代表从出生步行全通或所有分支人工验收。
- 独立规则复验：水镜 272、取餐 295、借影 53 + 522、肉包 67、机器 35 + 9。原地牢规则 20、白盒 435。正式多人、所有签与抽次的整合实机、断局恢复、正式掉落及完整通关待验。进程退出仍见原有 7 个 Texture RID 告警。
- 实机输入回放：1600×900 含留帧 93 项、1280×800 不留帧 80 项均通过。后一轮带 `demo duo mall_items focus=second cold weapon=corn` 验证旧入口参数隔离。窗口失焦使用通知模拟。另验独立大厅、整合场景直接启动。
- 种子 `33 → 78824763`、`78 → 96943282`、第二局换层 `1351580948 → 2917335116`（输入 → 接待厅净空重选后的图纸）。测试定位至战斗房门内，经正式裁决锁门刷怪、出招；第二局直接调用换层并模拟致命伤。未验证全程步行、完整清场、首领实战通关、所有地形下九敌绕行或终局性能。
- 分进程便当与偏好 7 项，白盒 `tests/run.sh` 435 项，地牢 `rules_test` 20 项、`cross_test -- order` 6 项、暗门 `connection_test` 64 项通过。暗门脚本含四席规则验证，不表示整合入口已支持多人。
- 留帧及日志在宿主机仓外 `production/reviews/journey_i1/`。早期跑次报过 `Parameter "particles" is null`，最终两轮未复现；退出仍报 7 个 Texture RID，按 [F06](../../docs/handoff/2026-12-28-整合TODO.md) 跟踪，不能据此判断是否逐层增长。
