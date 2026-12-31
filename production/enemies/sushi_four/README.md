# 泗寿司正式模型

造型、台桌和场地第二轮已通过（2026-12-31）。第三轮：眼里的亮点放大，狂暴的火重做，各招的特效补齐，**等设计者看**。都已接进战斗（白盒房 `Enemy.cmd` 按 S）。性能未测，交宿主机。

| 文件 | 内容 |
|---|---|
| `Mango` `Roe` `Eel` `Avocado` `.glb` | 四只寿司，平时显示 2.1 万到 2.5 万面。所有表情都在里面，只显示一套 |
| `Pieces.glb` | 飞行物、糖壳、餐罩、晕眩星星 |
| `look.gd` | 读入并补材质，**必须经过它**，用法写在文件开头 |
| `flame.gdshaderinc` | 狂暴的火长什么样，火焰和火尖的折射共用这一份 |
| `fire.gd`、`fire.gdshader`、`haze.gdshader`、`ember.gdshader`、`fire_floor.gdshader` | 火焰、火尖把画面推歪、往上飘的火星、地上映的光；爆开时推出去的一圈 |
| `fx/` | 各招特效的着色器，用法在 `../../whitebox_room/view/sushi_fx.gd` 开头 |
| `textures/`、`*.gdshader` | 米粒、海苔、鳗鱼的贴图和全部着色器 |
| `manifest.json` | 导出后读回来量的尺寸、面数、节点位置、形态键 |

正面朝 +Z，原点在脚下地面。无画面检查：`tests/check.gd`；出图：`tests/shots.gd`，都在 `../../sushi_shop/`。

## 设计者定的

- **整团饭只有白色和阴影**，不许有别的颜色，看不出一粒粒的米缝。第一版全光滑嫌过头，现在外面有一层短绒，要有**毛绒**感。
- 平时和战斗时**神情认真**，眼里只留一个亮点，不能太小，像针尖就显得凶；倒地、掉料才呆萌。
- 掉料后头顶留一点原来的料垫着，不能全空。
- 海苔的质感已认可，别再动。
- **狂暴的火**要看得出在动：从脚下往上冒，不是从头上开始；外圈略透、里圈偏实；火尖要有折射扭曲。
- 芒果不举盾牌；四只都是圆拳头，不画手指；眼睛圆，不嵌在皮里。

## 节点（名字和占位版 `whitebox_room/view/foes/sushi.gd` 的对应）

| 节点 | 占位版 | 说明 |
|---|---|---|
| `Seat` | `_seat` | 滑板、四个轮子（`Tyre_*`、`Hub_*`） |
| `Torso` | `_torso` | 高 0.2 米，原点同占位版 |
| `Torso/Topping` | `_topping` | 头上的料，原点同占位版。掉料时藏它，地上那份另外复制一个 |
| `Torso/Hand_L`、`Hand_R` | `_hands` | 原点在拳头中心，(±0.84, 0.36, 0.24)。L 是它自己的左手，在 +X |
| `Torso/Face/Eye_L`、`Eye_R` | `_eyes` | 眨眼照旧缩放 `scale.y`。鳗鱼只有 `Eye_R` |
| `Torso/Tail_L`、`Tail_R` | `_tails` | 鱼籽脑后的头巾尾，原点在结上 |
| `Torso/Eyepatch` | 眼罩 | 鳗鱼掉料后仍留着；压在鳗鱼上的那段是 `Topping/Strap` |

## 接口

| 用在哪 | 接口 |
|---|---|
| 神情 | `Look.mood(根, &"Calm" / &"Ready" / &"Dizzy" / &"Rage" / &"Blank")` |
| 掉料 | `Look.bare(根, true)` |
| 晕眼转圈 | 转 `Eye_*` 的 z 轴；头顶另有 `DizzyStar` |
| 眼珠看向 | 眼睛网格的实例参数 `gaze`，两个数，-1 到 1 |
| 鳗鱼回弹 | `Look.bend(根, 左, 右, 压平)`，0 到 1 是往上弹，负数往下垂；踩在脚下时压平给 1 |
| 鱼籽晃动 | `Eggs` 的实例参数 `sway`，单位米 |
| 狂暴烤焦 | `Look.rage(根, 0 到 1)`；火在 `fire.gd` |
| 挨打发亮 | 实例参数 `flash`，0 到 1 |
| 果核 | `Pit` 按半径 1 米做，滚核缩到 0.45、对攻缩到 0.62；实例参数 `heat` 越弹越红，`back` 打回去变绿 |
| 餐罩挨打 | `ShellIn`、`ShellOut` 的实例参数 `knock` |
| 糖壳、薄片淡出 | 实例参数 `strength` |

- `SugarCoat` 挂在寿司身上，离地 0.2 米。`GuardTile` 按 1 米宽做，安可那一圈直接替换原来的方块。
- `SmallRoe` 排成一串时，头一颗最大，后面依次缩小。
- 战斗里的姿势、神情切换、跃上跃下、晕眩在 `../../whitebox_room/view/foes/sushi.gd`；被打飞和排队的餐罩在 `../../whitebox_room/view/sushi_view.gd`。
- 火是朝着镜头的两片：身后一整片，脚前矮矮一排弯成半圈，所以脸和料一直看得见。改样子先跑 `C:/Turkon/production/enemies/sushi_four/build/flame_look.py`，几秒出一张，调好再抄进 `flame.gdshaderinc`。火自己拿不到地面倒影，地上的光是另画的一摊。
- 短绒是六层往外撑的壳（`Look.FUZZ_LAYERS`），长短粗细在 `fuzz.gdshader` 开头。太细会在平时的镜头里退成光滑的白团。

## 取舍

- 海苔用普通单层。四层半透明叠加试过（`nori_veil.gdshader`，`Look.veils = 4`）：在这个灯光下发灰发绒，丢了油亮，每处还多画四遍。
- 鱼籽是不透明的球，深色的芯和背光面的亮都是算出来的，不会互相画错先后。
- 颜色按寿司店样台的灯光调，换房间要重看。

母版、建模脚本、对照图在本机 `C:\Turkon\production\enemies\sushi_four\`，重做一遍是 `build/all.sh`（只覆盖 GLB、贴图和清单，着色器和 `look.gd` 以本文件夹为准）。
