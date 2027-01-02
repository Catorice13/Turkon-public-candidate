# 早市第二批三只：茶叶蛋、锅盔、甜咸豆花

正式模型和特效，2027-01-01 做完，**设计者试玩通过**。已接进白盒房对练（`../../whitebox_room/Enemy.cmd` 按 E、G、D）和早市的正式遭遇表。性能未测，交宿主机。

| 文件 | 内容 |
|---|---|
| `Egg.glb` | 咕噜茶叶蛋，3.97 万面 |
| `Guokui.glb` | 硬核锅盔，5.87 万面，含饼盾、裂纹和碎开的八块 |
| `SweetDouhua.glb`、`SaltyDouhua.glb` | 甜豆花 4.85 万面、咸豆花 4.94 万面 |
| `Bits.glb` | 飞出去的甜、咸豆花块，蛋壳碎片 |
| `fx/` | 五个特效着色器：拖痕、水墨圈、面粉弧、茶雾和热气、铁锅反光 |
| `manifest.json` | 从导出文件里读回来的尺寸、面数、节点位置。锅盔的尺寸和面数都算进了平时藏着的碎块 |

正面朝 +Z，原点在脚下地面，单位米。没有贴图，颜色全是顶点色；粗糙度由 `../../whitebox_room/view/foes/morning.gd` 按材质名补。**必须经过它读入**，小配料“不描边”的记号也是它打的。

母版在本机 `C:/Turkon/production/enemies/morning_three/`：`MorningThree.blend`、`build/`（`sh run.sh 10_models.py` 重建并导出，后面可跟 `egg guokui sweet salty bits` 只做几个）、`ref/`（三视图和建模说明）、`review/`（合影、姿势、特效截图和试听）。重建后把 `exports/*.glb` 复制到这里；`manifest.json` 不会自动更新，要再跑一次母版 `build/` 里的 `manifest.py`，后面跟本目录的路径。

## 样子上定下的

- 保留早市的手绘、偏低饱和；和肉包、水饺、豆浆、油条、鲜奶同一种大圆眼、一点高光。
- 神情认真，不凶。只有晕住时换成转圈的眼睛（`EyesDizzy`）。
- 血量变化不让造型变丑：锅盔的盾一直是完整的圆饼，只多两道、四道裂纹，碎才整块碎。

## 节点

| 只 | 会动的节点 |
|---|---|
| 茶叶蛋 | `Roll` 整颗绕横轴滚；`FootL`、`FootR` 滚的时候收进壳底 |
| 锅盔 | `Lean` 身子前后倾；`Shield` 整块盾（`Plate`、`Sesame`、`Crack_0`–`3`）；`Pot` 铁锅；`HandL`、`HandR`；`Shard_0`–`7` 平时藏着 |
| 豆花 | `Arm` 勺柄的转轴，`Ladle` 勺，`Load` 勺里那团；`Top`、`Sheet_*`、`Syrup` 是会晃的豆花和浇头 |

## 再加一只敌人：通用逻辑核对表

前面三只都照这张表查过。写说明和描述时只写招式，不写怎么对付。

| 要有的 | 怎么接 |
|---|---|
| 读模型、材质、脚步、晕眼 | 用或继承 `view/foes/morning.gd`：`new("文件.glb")`，`walk()`、`dizzy()`、`halo()`；别的文件夹写 `../文件夹/文件.glb`。材质按名字补粗糙度，用 `Glaze_*` |
| 脸 | 眼睛、眉毛、嘴单独成网格，名字含 `Eye`、`Brow`、`Mouth`；晕眼叫 `EyesDizzy`。母版的做法在 `C:/Turkon/production/enemies/morning_three/build/kit.py` |
| 进射程白边、危险红边 | `foe_edge.gd` 自动给所有网格加壳；五官按名字跳过，撒在面上的小配料打 `skip_edge`。看红边有没有留到危险真正结束 |
| 受击闪白、冰霜 | 自动。网格不该被盖住就打 `skip_overlay`；有自己血量的部件（如盾）要自己画，冻住时仍要更新的写进 `still()` |
| 韧性、打断、击退、酱料 | 走规则，不用接。看被打断和冻住时姿势、特效、声音都收住 |
| 一时打不着（水下、飞着） | 规则里改 `untouchable()` 和 `solid()`：打击、自动瞄准、推挤都会跳过它；白边、红边、血条也要在这段时间收掉。看肉夹馍 `foes/roujiamo.gd` |
| 血条、数字 | 自动；第二条血用 `second_bar()` |
| 登场、倒下、影子、倒影 | 自动；网格留在默认层。倒下的碎块参考 `view/scraps.gd` |
| 预警 | 自动；形状特别的在规则里写 `warned_area()`（`shape` 是 `lane`、`fan` 或圆，`from`、`length`、`width`、`half`）。姿势脚本有 `ground()` 时通用预警默认关掉，还要用就写 `var own_warning := false`。红色提示自己画的，放进姿势脚本的 `red` 数组，`warning_test` 才看得到。只在出手前播 |
| 名字、描述 | `.tres` 里的 `label`、`description`、`effect` |
| 声音 | `foe_sound.gd` 的 `DIRS` 和 `TELLS`、`GO`、`HIT`、`HURT`、`DOWN`；登记两份音频清单 |
| 预热 | 敌人定义自动找到，派生的定义脚本也算；独有的碎块和特效在 `show_off` 里各亮一次 |
| 日志 | `play_log.gd` 的 `COUNTED` |
| 对练 | `stage.gd` 的 `DUELS`、`Enemy.cmd`、白盒房 README；进了 `DUELS`，`enemy_view_test` 会自动查白边和红边 |
| 正式遭遇 | `production/journey/encounters.gd` 的 `POOLS`（`[0]` 是 1 点，`[1]` 是 1.25 点，金币跟着走）。同一波最多一只：把 id 写进 `ALONE`；窄房少出：写进 `RUNNERS`。再加进 `journey/tests/catalog.gd` 的名单 |
| 2–4 人血量 | 自动按人数放大，`bodies` 里带来的同伴也算 |

## 代码在哪

| 管什么 | 文件（都在 `../../whitebox_room/`） |
|---|---|
| 姿势 | `view/foes/egg.gd`、`guokui.gd`、`douhua.gd`，共用 `morning.gd` |
| 特效 | `view/scraps.gd` |
| 声音 | `foe_sound.gd`；录音的取舍和出处在 `../../audio/source/morning_foley.py`、`morning_sources.csv` |
| 检查 | `tests/egg_test.gd`、`guokui_test.gd`、`douhua_test.gd`、`foe_sound_test.gd`、`enemy_view_test.gd` |

规则和数值在 `turkon/combat/content/{egg,guokui,douhua,salty_douhua}.tres`。
