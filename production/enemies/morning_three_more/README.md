# 早市第二批后三只：潜水肉夹馍、旋风春卷、烫嘴糖三角

正式模型、动作、特效、音效都做完了，2027-01-01，**设计者试玩通过**，按意见只调了两处：肉夹馍水下的时间延长一倍、扑咬加快，春卷起转加快。对练按 `../../whitebox_room/Enemy.cmd` 的 R、C、T；也登记进了早市的正式遭遇表。性能未测，交宿主机。

设计者只定了三句话的方向，其余都是 Claude 设计的，见[第二批方案](../../Undecided_plans/早市普通敌人-第二批方案.md)的“剩下的三只”。和方案不同、或者方案里没写的，列在下面“做的时候定的”。

| 文件 | 内容 |
|---|---|
| `Roujiamo.glb` | 潜水肉夹馍，5.00 万面 |
| `Chunjuan.glb` | 旋风春卷，5.80 万面。甩出去的软皮不在模型里，是 `fx/sash.gdshader` 画的 |
| `Tangsanjiao.glb` | 烫嘴糖三角，3.96 万面，鼓、瘪、喷靠形态键 |
| `SugarBits.glb` | 飞行的红糖团 |
| `fx/` | `pool` 水镜、`ghost` 水下的倒影、`geyser` 水柱和水冠、`sash` 软皮、`arc` 括号形预警、`wash` 水墨拖痕 |
| `manifest.json` | 从导出文件读回来的尺寸、面数、节点和形态键 |

正面朝 +Z，原点在脚下，单位米，没有贴图，颜色是顶点色。要经过 `../../whitebox_room/view/foes/more_rig.gd` 读入，肉夹馍偏褐、糖三角偏暖的底色也是它补的。

母版在本机 `C:/Turkon/production/enemies/morning_three_more/`：`MorningThreeMore.blend`、`build/`（`sh run.sh 10_models.py` 重建并导出，后面可跟 `rou chun tang bits` 只做几个）、`ref/`、`review/`（合影、动作拼图、试听）。重建后把 `exports/*.glb` 复制到这里，再跑一次 `build/manifest.py`，后面跟本目录的路径。

## 做的时候定的

- 肉夹馍水下从潜入到冒头约 3.7 秒，改前约 1.8 秒：先绕着人转至少 2.3 秒，最多游 4.5 秒；场上只剩它一只时最多 3.2 秒。停下张嘴 0.4 秒就冲出来。岸上扑咬 0.3 秒合第一口，0.3 秒后第二口，改前是 0.45 秒。
- 春卷拧紧身子 0.4 秒就甩出去，改前 0.6 秒，转速也起得更快。
- 它在空中被冻住，会先落地再冻成冰雕，不会挂在半空。每次冲出来落地后都要搁浅约 1.5 秒，咬没咬中都一样。
- 水下的倒影自带一小块水面，所以干地、没有镜面水的房间也能潜。它能从摊位和水道底下过，不能穿过墙和栏杆。
- 连咬两口前各画一条红色，第二条跟着它重新对准的方向。
- 春卷每圈每人最多挨一下，一招最多两下。
- 糖三角靠近栏杆时弧线会自动收窄，最少鼓 0.15 米，糖团不会一出手就撞栏杆。糖团是普通弹丸，能躲、能打掉、能弹回；它倒下时飞在路上的糖团一起散掉。

## 代码在哪

| 管什么 | 文件 |
|---|---|
| 规则 | `turkon/combat/foes/{roujiamo,chunjuan,tangsanjiao}.gd`；站不站得下、是不是水道在 `footing.gd` |
| 数值、名字、描述 | `turkon/combat/content/{roujiamo,chunjuan,tangsanjiao}.tres` |
| 姿势 | `../../whitebox_room/view/foes/` 里同名的三个，共用 `more_rig.gd` |
| 水花、碎屑、糖坨 | `../../whitebox_room/view/more_fx.gd` |
| 声音 | `../../whitebox_room/foe_sound.gd`；录音的取舍在 `../../audio/source/morning_more_foley.py` |
| 检查 | `../../whitebox_room/tests/` 的 `roujiamo_test`、`chunjuan_test`、`tangsanjiao_test`、`more_duel_test` |
