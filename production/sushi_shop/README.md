# 回转寿司店 · 泗寿司的场地

一整圈石英台桌嵌着不锈钢传送带，黑镜面石地，远侧是吧台。光、调色、泛光沿用百货美食广场的 `mall_room/view/light.gd`。两种用法：白盒房的泗寿司对练（`Enemy.cmd` 按 S），和**整间首领房**（双击 `Play.cmd`）。性能未测，交宿主机。

## 首领房：怎么开、怎么走

`Play.cmd` 不带参数就从店外走道开始：往西走过大鱼缸 → 进门 → 走到台桌里侧，卷帘落下 → 开场约 4.4 秒 → 打四只 → 开门。
可加的词：`duo` 双人；`order=mango,roe` 出场顺序；`last=eel` 只练狂暴的那只，再加 `ult` 第一招就是绝技；`cut` 不演开场；`mute` 不出声；`seed=N`。开场按住攻击半秒跳过，看过一遍后演 2 秒的短版。

| 文件 | 内容 |
|---|---|
| `room.gd`、`room.tscn` | 首领房入口，把下面这些接起来 |
| `stage.gd`、`boss_arena.gd`、`pilot.gd`、`boss_log.gd` | 门外走道和起点；开场时规则停着、跳过；自动走位；日志（`logs/`） |
| `view/boss_shop.gd` | 整间店面：玻璃墙、门框卷帘、吧台高凳、师傅操作台、四格展示柜、门外走道和中庭 |
| `view/tank.gd`、`fish/weed/water/caustic.gdshader` | 大鱼缸：真鲷、竹荚鱼、河豚、水草、气泡、光网 |
| `view/boss_place.gd` | 跟着战斗变的地方：灯分五组、卷帘、展示柜、狂暴停带子和四盏射灯 |
| `view/opening.gd`、`view/skip_hint.gd` | 开场演出，每一步的样子只由步数算出来，所以跳过不会错位 |
| `view/edge_mark.gd` | 转台上出手的那只实在离得太远时，画面边上的小标记 |
| `sound.gd` | 全部音效：谁先响、最多同时几声、抬手提示、环境声 |
| `music.gd` | 战斗曲什么时候放哪一段，数字都在开头；谱子在 `../music/sushi/` |
| `tests/music_test.gd`、`tests/music_take.gd` | 换段检查；把每种换段录成声音听接头 |
| `tests/boss_test.gd` | 检查：`door`、`duo`、`ward`、`fight`、`ult`、`view` 六段，可同时开，每段几秒到半分钟 |
| `tests/boss_shots.gd`、`tests/boss_listen.gd`、`tests/mix.py` | 出图连拍；把一段战斗的声音记下来（含玩家自己的），离线混成文件试听，`mix.py full` 连音乐换段一起混（`boss_listen.gd` 加 `quick` 可记完整一场） |

### 改的时候容易弄错的

- 开场时四只的身子就是 `sushi_view.gd` 排队用的那四份，演完接着用。没上场的从合照的位置接着往前转（`seats`），别另建一份。
- 芒果的安可也会压暗全店的灯（`sushi_fx.gd` 的 `_house`），它压着时 `boss_place.gd` 不动灯。
- 狂暴时只有画面上的带子停，规则里的米数照走。
- 抬手的声音做得和出手步数一样长。**改了某一招的出手时刻，要到 `../audio/source/sushi_foley_r2.py` 改同名 `_wind` 的步数再导一次**（后面写名字可以只重做那一条），`boss_test.gd fight` 和 `ult` 会查出对不上的。
- 店里新加会虚化的材质，用 `safe(see.paint())`，别直接用 `see.paint()`。钢片前沿这样极窄的面不压住负的颜色，画面上会一闪一闪地烧出白团。
- 音效走 `foley.gd` 的房间总线，音乐走 `TurkonMusic`。进房后 `-`、`=` 调音乐大小，`M` 开关。
- 音乐只看“倒了几只”“谁狂暴”和开场演到第几步，不看血量，重置数值后不用改。**开场的重音是按 `boss_arena.gd` 和 `opening.gd` 的步数写进曲子的**，改了开场时刻要到 `../music/sushi/suite.py` 重导 `intro_full`、`intro_brief`。

### 音效

`../audio/exports/sushi/` 103 条，全由 `../audio/source/sushi_foley_r2.py` 做，主体是 earshot 里照真实录音学的实物声。每条用了哪段录音、谁录的，在 `../audio/source/sushi_sources.csv`，全部 CC0。`sushi_foley.py` 是停用的第一版。

- 设计者不要电子提示音。**不用正弦音，不拿音高排队**；同一招连着响只差一点点快慢和轻重。earshot 里的 `splash/small`、`water/drop`、`glass/set`、`note/*`、`sparkle/*` 是程序合成的，别当主体用。
- 四只靠材质和动作分：芒果是湿果肉扑打，鱼籽是弹的颗粒和脆膜，鳗鱼是稠酱和浪，牛油果是闷的果泥裹着硬木核。抬手最上面那层细响各占一段频率，写在脚本开头，挪到一起就分不清是谁。
- 抬手要压过战斗音乐的失真吉他，所以 `sound.gd` 的 `LEVEL` 里提示那一档最高。改音乐或改提示后，用 `mix.py full` 混一场听一遍。
- 文件名末尾的数字是轮换的条数，多放一条就自动进轮换。打在身上那几种（`mango_pop`、`roe_pop`、`eel_dab`、`avocado_lob`）响得最勤，各三条。
- 开场的声音切掉了低频，重击留给音乐的鼓。上餐铃分两条：`pose_lead` 先轻轻摇起来，`pose` 的头一下正好在亮相那步，跃下前余音退完；短开场和跳过时摇不完，`BELL_HUSH` 提前捂住。
- 店里的底子是 `room_air_loop`（双声道）、`belt_loop`、`tank_loop`，开战后在 `_ambience` 里慢慢退下去，打完再回来。

## 场地和台桌（对练房也用）

| 文件 | 内容 |
|---|---|
| `arena.gd` | 房间规则：圆角场地、台桌的碰撞、门口的活板 |
| `view/place.gd` | 对练房里的画面：台桌跟着规则转、活板升降、近处挡人的台桌局部变淡 |
| `view/belt.gd` | 台桌和传送带。`build` 搭，`roll(走过多少米, 有寿司坐着的位置)`，`sink(沉下几成)`，`at(s)` 给出带面位置 |
| `view/shop.gd` | 地面、吧台、展示柜、吊灯、倒影用的吊顶灯。`build` 是出图用的一角，`furnish` 按给定的整圈布置 |
| `view/counter*.gdshader` | 台桌用的石英：碎石粒、拼缝、台沿下的暗、踢脚灯的漫光；颜色取自 `quartz.gdshaderinc` |
| `view/steel*.gdshader` | 拉丝不锈钢：月牙片、导轨、压条 |
| `view/dish*.gdshader`、`view/dishes/dishes.glb` | 十六种小菜盘：模型一份，釉、生鱼、蛋、米、汤等材质一份，贴着碟底的影子一份 |
| `view/kick_glow.gdshader` | 踢脚灯漫在地上的一条冷光 |
| `view/floor.gdshader` | 黑镜面石地，`mirror` 调倒影多亮 |
| `tests/check.gd`、`tests/shots.gd` | 无画面检查；出图，画面名字写在文件开头 |
| `tests/belt_shots.gd` | 转台近景、台沿断面、活板门、全部小菜的排列图，都在首领房的光里拍；也能连拍带子走动 |

## 转台和小菜（第二轮）

- **加一种菜**：在 `C:/Turkon/production/sushi_shop/build/10_dishes.py` 里照着写一个函数，`sh run.sh 10_dishes.py` 导出，把 `exports/dishes.glb` 拷到 `view/dishes/`，再到 `belt.gd` 的 `MENU` 加一行（配哪几种釉、影子方不方、能不能随便转、排到的机会）。Blender 工程是同一处的 `Dishes.blend`。
- **不要做**芒果、鱼籽、鳗鱼、牛油果，也不要做得像它们。蜜瓜第一版深绿皮配浅绿肉，远看就是牛油果，已改成浅色网纹皮、奶黄色瓜肉。
- 碟子的釉色不在模型里，由 `MENU` 给，一种模型能出几种颜色。材质编号写在顶点上，对照 `dish.gdshaderinc` 和 `dish_kit.py` 的第一行，两边要一起改。
- 摆放由 `_lay` 用固定的随机数排：间距有疏有密、偶尔空一段，同一种至少隔开五只，相邻两只釉色不同。每次进店都是同一圈。
- 盘子整体压暗、压淡的两个数是 `dish.gdshaderinc` 的 `calm_tone`、`calm_tint`。觉得抢眼先调这两个。
- 钢片的明暗写在 `belt.gd` 的 `ROW` 最后一列：只有被压住的一窄条是黑的，前沿一道最亮。远处看不看得清折痕，看这一列。
- 台桌断面从外到里：圆边台沿、台面、橡胶垫圈、拱起的钢导轨、橡胶刮边、钢片。台沿底下有一道暗缝，石板拼缝和导轨接缝都不等距，也互相错开。
- 映在釉面和钢上的顶灯是着色器按吊顶灯的间距算的。弯得很急的边上一个像素会映进好几盏灯，那里要换成平均亮度，不然是一串碎点。
- 新的材质都列在 `belt.skins`，`shop.gd` 逐个交给虚化。

## 设计者定的（和旧方案冲突时听这里）

- 转台整圈是**圆角矩形**，场地碰撞也跟着圆角走。带面离地约 **0.75 米**，高度已认可。
- 带子下面不用柱子，是回转寿司店常见的**石英台桌**。
- 钢片明暗要鲜明，**远处看得清折痕**。明暗写在钢片自己的颜色里，不只靠反光。
- 寿司上下传送带都是**高高跃起**，不是走上去。
- 不放文字招牌和简易图案。

## 尺寸怎么排

全从 `turkon/combat/content/sushi/sushi.tres` 读：`counter_inset` 台桌从墙往里多宽，`belt_inset` 带子中线离墙多远，`corner` 场地圆角半径。规则（`sushi_counter.gd`）、碰撞和画面用同一套算法，改一处三边一起变。

- 人走得到的地方仍是 24×20 米，四角半径 2.2 米。台桌在它外面一圈，所以房间外扩到 28.4×24.4 米。
- 台桌的碰撞只有 0.55 米高。弹丸在 0.6 米高处算，从台面上飞过去；画面把它们抬高一点，不会穿进石英里。
- 门口那段是活板：没开战时沉在地下，锁门时升起，清场再沉下去。人走到台桌里侧才开战，不会被夹住。
