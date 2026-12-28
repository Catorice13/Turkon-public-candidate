# 阿折 · 共用头、两岸试装与对话眼神

## 第五稿规格

1. **角色和依据**：`NPC_AZhe`，按 A 右上做百货电梯接待，不改早市四稿。铜船徽、立领、礼帽、手套和邀请姿保留轮渡制服的味道。右上全身仅有一个角度；后片、袖底、帽托、指掌纵深和鞋底为推定。头部与眼墨以三稿为准。
2. **视角与比例**：沿用米制、Z 朝上、正面 -Y、脚下原点、0.89 m 颈转心。以微仰短檐、手掌与脸之间的留白、两侧不同的袖口和前襟开衩定剪影。先调袖口与肘尖的横向差，再调肩线、裤脚和帽冠。原画为弱透视近似，试装以归一剪影 IoU 0.85、十带最大宽差 0.05 复核，并记录距严格 0.90 / 0.03 的偏差。
3. **造型与材质**：`CH_AZhe_mall.blend` 保留 `LOW`，分 `Hat`、`Garments`。象牙帽、墨色檐、哑铜浮雕、酒红呢料，褶向跟随弯肘和前摆受力。先查剪影和灰模，再看同光试色、背面和 1080p 原尺寸。帽檐不可遮眼，领口不可穿纸。白手套不应抢过纸脸。
4. **表情**：另存两套 `*_dialogue.blend`。在眼墨窗口内分开画眼睑、瞳底、留白；笑眼上拱，眨眼下弯，睁大不改变瞳距，侧望时两眼同向。对话特写验证睁合中段、停顿和循环，检查是否漏墨、双影、闭眼残留亮点。只做试演，不改对话、暗门逻辑、场景或运行时。

## 第五轮检查

[百货全身](review/mall/AZhe_05.png) · [双装特写](review/dialogue/AZhe_05.mp4) · [眼神](review/dialogue/expressions.png) · [原画对照](review/mall/compare.png) · [八向灰模](review/mall/clay_spin.png) · [十二向材质](review/mall/material_spin.png)

| 检查 | 结果 |
|---|---|
| [外形](review/mall/shape_checks.json) | A 右上去背景及鞋影，宽高比 0.4062。-6° / 2.5° 正交近似，[剪影](review/mall/outline.png) IoU 0.8351，质心差（右、下）为 (-0.03, 0.55) px / 256 px。自上 25% 一带宽差 +0.1015，其余九带绝对差均不超过 0.0195。未达到 0.85 / 0.05 试装目标：三稿卷纸的下缘比 A 右上厚，保留已认可的跨装头脸，交设计者评估。 |
| [试装](review/mall/fit.json) | 立领后侧压低、帽圈抬高、袖口内衬收回。帽托接触纸面，手套接触袖口。四个机位 40 条眼部视线未挡。[原尺寸与灰度](review/mall/cameras.png)中 15°、8.6°、32° 身高分别为 249、178、105 px，非 Godot 实拍。 |
| [早市](review/dialogue/market_fit.json) / [百货](review/dialogue/mall_fit.json) | 各 20 个时间点、每点双眼各 5 条射线；所列分件与纸面、折角无穿插，视线未遮挡。早市仅在试演副本将系带下移 5 mm。两份试演和百货试装的纸脸、折角局部顶点及 UV 与共用头一致。 |
| [动画](paint/dialogue.json) | 24 fps，1–144 帧，6 秒静音循环。重开两份文件逐帧核对图集索引和首尾 `HeadTilt` 变换。`AZhe_Ink_Dialogue` 在 `AZ_Ivory` 节点树控制两眼，`AZhe_Greeting_*` 控制颈转，二者可拆。两张 5 × 5 图集，每格 400 × 320，从左上逐行 0 起。中立 0，微眯到笑 1–8，睁大 9–13，眨眼 14–19，侧望 20–24。眼睑遮罩控制高光与琥珀，眨眼和弯眼笑完全闭合时无瞳色和留白。未使用脚本驱动。 |
| [结构](review/mall/validate.json) | 百货高精度试装 23 件，187,152 三角面，预检 0 失败、40 警告（21 件无 UV、19 件有多边形封口）。当前为生产母版。仍需低模、衣装 UV、烘焙、全身绑定、图集采样与引擎导出回读测试。没有加入正式对话、暗门或运行时。 |

### 第五稿复现

在本目录使用原有 `$py`、`$bin`。`06_mall.py` 只重建所属服装，`06_dialogue.py --build` 从两份静态试装重新生成试演副本。`06_expressions.py` 读取原眼墨 ORA，自制两张七层 `paint/dialogue{L,R}.ora`、同名 PNG 和时间表。重建会覆盖同名派生文件，手修前另存。图集已内嵌试演，其他原有纸面、衣料贴图仍需保留相对路径。中间连续帧可重新生成，不纳入版本库。

```powershell
$skill = Resolve-Path ../../../../.agents/skills/blender-image-to-3d/scripts
$bg = @("-b","--factory-startup","--disable-autoexec","--python-exit-code","1")
& $py -X utf8 build/06_reference.py
& $py -X utf8 build/06_expressions.py
& $bin @bg -P build/06_mall.py -P build/04_review.py -- --mall
& $bin @bg -P build/04_review.py -- --mall --tone
& $bin @bg -P build/04_review.py -- --mall --spin
& $bin @bg -P build/06_dialogue.py -- --build --film
& $bin @bg -P build/06_dialogue.py -- --mall --build --film
& $bin @bg -P build/06_checks.py -- --all
& $bin @bg -P "$skill/validate.py" -- --blend CH_AZhe_mall.blend --collections LOW,Garments,Hat --out review/mall/validate.json
foreach ($pair in @("silhouette/silhouette:outline","clay/clay:clay_compare","tone/material:compare")) {
    $source,$out = $pair.Split(":")
    & $py -X utf8 "$skill/compose_review.py" --ref ref/A_mall_measure.png --render "review/mall/${source}_ref.png" --out "review/mall/$out.png" --height 560 --gameplay-px 238 --measure
}
& $py -X utf8 build/06_board.py --film
```

## 第四稿衣料规格

0. **范围与诊断**：`NPC_AZhe`，早市暗门静态试装。设计者认可三稿的远景身份；近处袖面缺少肘部受力、腰下褶量平均，蓑片像平切条，布边全新。只处理衣料与蓑草。共用头、斗笠、握桨、脚位、光位与相机沿用三稿。
1. **命名**：`CH_AZhe_market_worn.blend`，沿用 `Garments` 原分件，`Wear` 取样坐标，`paint/` 下 `market_` 前缀的可编辑衣装色层。与三稿分开。
2. **顺序**：先按版片坐标从腰结压出长短褶、从抬腕和垂肘引出不同的折势，再折弯草束末梢。最高权重是腰下拢褶的深度，试 8–18 mm，过大会像硬质百褶。灰模复核后才加沿经纬的旧色、袖缘擦白、下摆补针和草梗纤维。背面、针脚、磨损位置和弯折幅度均属推定。
3. **验收**：以三稿四向同机位剪影为保形基准，交并比 ≥ 0.95，十条宽差 ≤ 0.03，质心位移 ≤ 2 px（归一高 256）。继续测 A 左上弱透视近似，不用衣褶追改原定姿势。四机位共 40 条眼部视线无阻挡；比较灰模、同光材质、灰度原尺寸及近景。
4. **禁止**：不整圈做亮描边，不均匀撒脏点，不改脸、武器、正式项目、动画及玩法。生产区试色不作运行时交付。
5. **偏差排查**：像瓦片先检查草梗的弯曲与断口；像条纹先看折线是否等距贯穿下摆；若远景花纹比眼神醒目，降低褪色层覆盖率。
6. **依据**：三稿定远景和三维比例，A 左上定衣料方向。尺度、视口、投影及未见面沿用下节；按《追画人、出餐机器人与画卷世界》§6 保留跨主题头脸。

## 第四轮检查

[全身和局部](review/market_worn/AZhe_04.png) · [三四稿同机位](review/market_worn/before_after.png) · [原画对照](review/market_worn/compare.png) · [八向灰模](review/market_worn/clay_spin.png) · [十二向材质](review/market_worn/material_spin.png)

| 检查 | 结果 |
|---|---|
| [同机位剪影](review/market_worn/shape_checks.json) | 三稿与四稿按画布逐像素比较，正面、侧面、斜侧和原画近似角的 IoU 分别为 0.9849、0.9848、0.9913、0.9841。质心位移 (右,下) 分别为 (0.15,-0.10)、(0.06,0.32)、(0.20,0.04)、(0.14,-0.13) px，十条宽差最大 0.0273。与 [A 全身](review/market_worn/outline.png)归一剪影 IoU 约 0.875，最大宽差仍是鞋位的 0.043。A 是单幅绘画，未达到严格三视图 0.90 / 0.03；保留设计者喜欢的试装比例。 |
| [静态网格](review/market_worn/fit.json) | 侧后方看见蓝布穿过蓑草，已收拢持桨侧上臂布量。持桨袖与三层蓑草及内衬的 BVH 相交面对应数均为 0。四机位十点共 40 条视线无阻，保留指桨和帽托的有意接触。仅验证列出的分件和姿势。 |
| [灰度与试色](review/market_worn/cameras.png) | 保持三稿 AgX +0.55 和灯位。岸边、船上、32° 正交代理含桨高分别为 253、179、112 px。近景可见受力拢褶、袖边退色、蓑草卷梢及下摆补针，俯视主要读笠、纸脸和桨。未改 Godot、过场、玩法接口或其他衣装。 |
| [结构预检](review/market_worn/validate.json) | Blender 5.2.3，23 件、121,192 三角面，0 失败，29 项警告（14 件尚无 UV、15 件有多边形封口）。7 件新增 `Wear` 为局部叠色坐标，非正式无重叠图集；当前是可编辑高细节母版。后续仍须低模、烘焙、绑定、动作穿插、导出回读及实机复验，未占用运行时预算。 |

### 第四稿复现

从本目录执行。`05_wear.py` 首次从三稿另存，重跑从四稿内 `Pattern.*` 原始版片重算衣物，不叠加位移。`05_folds.py` 的版片坐标同时供造型、沿褶染色使用。`paint/market_{indigo,bell,oar,sash,sedge}.ora` 共五份 33 层，可用 Krita 编辑，已比对合成图与同名 PNG。衣料图层为自制，未取用概念图像素。仅初次生成或完整重建时运行 `05_dyes.py`，会覆盖同名分层稿和 PNG，手修前另存。`quick` 只留作中途试色，最终图看 `tone`。

```powershell
$skill = Resolve-Path ../../../../.agents/skills/blender-image-to-3d/scripts
$bg = @("-b","--factory-startup","--disable-autoexec","--python-exit-code","1")
& $py -X utf8 build/05_dyes.py
& $bin @bg -P build/05_wear.py -P build/04_fit_checks.py -- --worn --pigment
& $bin @bg -P build/04_review.py -- --worn
& $bin @bg -P build/04_review.py -- --worn --tone
& $bin @bg -P build/04_review.py -- --worn --spin
& $bin @bg -P "$skill/validate.py" -- --blend CH_AZhe_market_worn.blend --collections LOW,Garments,Hat,Paddle --out review/market_worn/validate.json
foreach ($pair in @("silhouette/silhouette:outline","clay/clay:clay_compare","tone/material:compare")) {
    $source,$out = $pair.Split(":")
    & $py -X utf8 "$skill/compose_review.py" --ref ref/A_market_measure.png --render "review/market_worn/${source}_ref.png" --out "review/market_worn/$out.png" --height 560 --gameplay-px 238 --measure
}
& $py -X utf8 build/05_board.py
```

## 第三稿试装规格

**ASSET / CATEGORY** `CH_AZhe_market`，双足角色。先试早市「篷客」的静止候船姿态，共用脸另存 `CH_AZhe_shared`。以下无帽记录为前两轮留档。

**VIEWS / SCALE** A 左上全身为唯一服装依据，[量测图](ref/A_market_measure.png)仅去除画纸背景及地面投影。试估 -7° / 1°，弱透视用正交近似。沿用无帽 1.12 m、颈枢轴 0.89 m，脚间为地面原点。斗笠、木桨不计入身高。

**PROPORTIONS** 单幅含桨的投影宽高 0.559，5% 至 95% 十条横跨宽 / 总高为 0.273、0.426、0.352、0.367、0.469、0.512、0.465、0.367、0.289、0.195。手绘视角不可反推出正交尺寸。先看相对外形与质心，再看披蓑是否有重量、握桨是否可信。

**PARTS / SILHOUETTE** 保留二稿头、折角和纸纹。墨眼各绕自身瞳心等比放大 15%，不拉开瞳距。倾头随笠，露出卷口。画面左侧抬手握独立长桨，右侧宽袖垂落。蓑衣短前襟、长后摆，下接交领、布带、散褶袍身、裤脚和布鞋。

**MATERIALS** 旧竹黄、鼠尾草灰绿、深靛、原麻、磨旧木色；眼墨和象牙纸面优先。衣物先看灰模与试色，非最终贴图。

**ARTICULATION / INFERRED** 帽与头共用颈部转心，桨可拆。帽托、背部编法、左手在袖内的位置、鞋底和纵深均属推定。尚未绑定，静态接触不代表动作净空。

**TARGET** 仅 Blender 审看。在 15°、8.6°、32° 正交代理机位检查眼睛和衣帽遮挡。不占用运行时路径，不改雾渡或正式场景。

## 第三轮检查

| 项目 | 结果与边界 |
|---|---|
| [无帽正面](review/market/eyes.png) / [数值](review/market/shape_checks.json) | 以 `Ink.L/R` 的 (0.420, 0.485) 为取样中心，图案宽高各放大 15%。原始 ORA、PNG、纸面形体、厚度和卷角未改。1440 × 966 正面同光同机位，琥珀色像素重心间距均约 330.37 px，眼墨内缘间距 212 → 194 px。只比较这两次正面渲染。 |
| [全身](review/market/AZhe_03.png) / [八向灰模](review/market/spin.png) | 三层分片竹笠、笠骨与绑线，三层灰青蓑草、交领宽袖、麻布扁结、裤与布鞋，右手执桨，左侧袖内未做手。姿势为头颈向画面右平移 14 mm、上移 6 mm，局部旋转 XYZ 为 -5°、-10°、1°。共用头保持中立。含桨实体宽约 0.710、深 0.613、高 1.276 m；不含审看相机拟合用的空白包围盒。 |
| [黑剪影](review/market/outline.png) / [灰模](review/market/clay_compare.png) / [试色](review/market/compare.png) | -7° / 1° 正交近似，含桨剪影 IoU 0.8779，十条宽差最大 0.043 个框高，归一高 256 px 时质心偏右 0.61、偏上 1.31 px。相对 A 抬了前檐、放宽了鞋距，正面比原画多露一些上卷。参考遮罩按亮度取样，纸面亮点可能有少量漏选。 |
| [正交试镜](review/market/cameras.png) / [网格检查](review/market/fit.json) | 正交裁窗底排未缩放，1080p 岸边 143 × 253、船上 101 × 179、俯视 65 × 112 px。近正面、船上、岸边与俯视每眼五点的视线均未被挡。笠面、笠骨、扎线与纸头、桨杆未相交，交领未穿纸。帽托与纸顶、握指与桨有意搭接；只测所列静态分件，不保证任意视角、层间接触或动画。 |
| [共用头预检](review/market/head/validate.json) / [试装预检](review/market/validate.json) | 共用头 21,012 三角面，要求 UV 时无警告或失败。整套含头 23 件，启用修改器共 109,032 三角面；常规预检无失败，36 项警告来自 21 件未展 UV 和 15 件存在多边形封口。衣装为程序材质试色，未到运行时预算。减面、规范拓扑、展 UV、烘焙、绑定、动作、导出及 Godot 实测均另做。 |

### 第三稿复现

工作目录为本文件所在目录。保留二稿母版与 `paint/`。使用 Blender 5.2.3 和带 Pillow、NumPy、OpenCV 的 Python。`04_head.py` 首次从二稿另存，`04_market.py` 首次从中立三稿另存。试装是快照，不实时链接中立文件；更新共用头后要另存既有试装，再从新共用头重建。重跑会替换脚本拥有的服装分件，手修前保留副本。

```powershell
$skill = Resolve-Path ../../../../.agents/skills/blender-image-to-3d/scripts
$bg = @("-b","--factory-startup","--disable-autoexec","--python-exit-code","1")
& $py -X utf8 build/04_reference.py
& $bin @bg -P build/04_head.py -P build/04_review.py -- --head
& $bin @bg -P build/04_market.py -P build/04_fit_checks.py -P build/04_review.py -- --quick
& $bin @bg -P build/04_review.py
& $bin @bg -P build/04_review.py -- --tone
& $bin @bg -P "$skill/validate.py" -- --blend CH_AZhe_shared.blend --collections LOW --require-uv --out review/market/head/validate.json
& $bin @bg -P "$skill/validate.py" -- --blend CH_AZhe_market.blend --collections LOW,Garments,Hat,Paddle --out review/market/validate.json
foreach ($pair in @("silhouette/silhouette:outline","clay/clay:clay_compare","tone/material:compare","quick/material:quick/compare")) {
    $source,$out = $pair.Split(":")
    & $py -X utf8 "$skill/compose_review.py" --ref ref/A_market_measure.png --render "review/market/${source}_ref.png" --out "review/market/$out.png" --height 560 --gameplay-px 238 --measure
}
& $py -X utf8 build/04_board.py
```

## 无帽共用头 · 形体审看与精修

**ASSET** `CH_AZhe` / `NPC_AZhe`。角色原点保留在两脚之间的地面；本次只建头，不含帽、领、船或身体。

**CATEGORY** character / biped，跨主题暗门引路人。纸本身是脸。最高权重是眼尾的落势，不能让上眼线变成挑眉。

**VIEWS** [A 主图](concept/A_harbor.png) 1024 × 1536，像素从左上计。没有两组可检验的平行硬边，四幅均为概念透视，角度与焦距只用于找近似审看机位。

| 区域 x,y,w,h | 内容与优先级 | 试估方位 / 仰俯 / 焦距 | 占原图高 / 地面 |
|---|---|---|---|
| 32,983,548,401 | 左下无帽，主依据 | -19° / +2° / 55 mm，头向画面左偏 21.5° | 约 25%，无地面 |
| 640,1080,330,259 | 右下，辅助看近端的上下回卷 | -54° / +7° / 55 mm | 约 15%，无地面 |
| 28,16,550,963 | 左上，早市衣装 | -8° / 0° / 70 mm | 人约 59%，鞋底 y=970 |
| 570,35,436,948 | 右上，百货衣装 | -18° / 0° / 70 mm | 人约 61%，鞋底 y=976 |

**SCALE** 1 BU = 1 m，+Z 向上，朝 -Y。以[木叶试作身高](../../../../production/characters/muye_reset/asset-brief.md) 1.68 m 的约 2/3 为试摆基准，H=1.12 m。头部先试约 0.40 × 0.21 × 0.23 m，颈枢轴 z=0.89 m。除 H 外均为推定，非从透视图换算，不能据此改玩法尺度。

**PROPORTIONS** [量测用遮罩](ref/A_portrait_measure.png)仅在审看时消除倾头角度、排除领口，不拉伸。归一外框宽高约 1.695。自上而下 5%、15% 直到 95% 共十个高度处，轮廓横跨宽度 / 框高：0.922、1.633、1.606、1.535、1.520、1.656、1.688、1.676、1.617、1.020。瞳心约 (258,188)、(400,188)，间距 / 框宽约 0.292，眼线主峰高差小于 3 px。量的是这张图的投影，不是正交三视图或世界尺寸。

**PARTS** `CH_AZhe_Paper_LOD0` 连续纸面，青色纸背独立材质，沿横轴放样，上缘折回、下缘内卷。`CH_AZhe_Fold_LOD0` 单独一折贴在画面右上。初稿的 `CH_AZhe_EyeL_LOD0` 和 `CH_AZhe_EyeR_LOD0` 在第二稿改为两张独立眼墨，左右按人物自身计。均随颈枢轴刚性转动，不用身体或帽子撑开卷口。

**SILHOUETTE** 横向长纸页、略鼓的上沿、两端向前露出的青色内层、下沿小回卷、画面右上一处折角。侧面上腔大、下腔小。

**MATERIALS** 形体期仅用分色。参考左下纸面亮部约 `#F0DFCA`、卷腔暗部 `#1D2B2D`、瞳底 `#AD7E4F`、眼墨 `#1D1613`、折角 `#ECCEAE`；含环境明暗，不直接当反照率。哑光纸粗糙度试 0.75–0.9，墨层 0.6–0.8，无金属、无自发光。后续只在折线与卷边局部积色。

**ARTICULATION** 预留单头枢轴，后续接双足颈骨、帽托及左右眼睁合；倾头听人说话、点头及抬帽为后续动作方向。本轮无绑定和动画。

**INFERRED** 整张纸的背后连续走向、总深、纸厚、左右卷腔的张角、颈内支撑、纸底与帽托净空未给出。远端在大特写只露下半，衣装图能见上半，暂按近端结构左右同源，仅保留一个不对称折角。无看不见的徽记或职业图案。

**TARGET** Godot 4.7.2 / GLB，后续整人暂按 Standard 20–35k 三角形规划，当前不产出运行时资源。雾渡 [R2 运镜](../../fog_ferry/take.gd) 正交，1920 × 1080，距离 36 m；岸边俯 15° 视高 5.47 m，船上俯 8.6° 视高 7.74 m。按 0.23 m 的竖直线段估算约 44 / 32 px；含纵深和倾头的实际投影另测。另用 32° 正交代理检查俯视。待穿衣后才能验证实机遮挡。

## 首轮检查

仅作形体审看，未开始纸纹、正式墨层、UV 或绑定。左大图通过审看相机滚转模拟偏头，母版保持中立。正侧面的上下卷腔可透视，属推断，尤其要看是否过空。额角目前是独立折片，精修时检查搭接阴影。

| 证据 | 结果和限制 |
|---|---|
| [尺寸](review/silhouette/render_info.json) | 宽 0.413、深 0.212、高 0.229 m。最高点 1.120 m，最低点 0.890 m。尚无身体和帽子。 |
| [外形](review/outline.json) / [试色](review/compare.json) | 对照机位从初估调整为 -12° / 1° / 112 mm，以兼顾远端露出的卷口和近端轮廓。黑剪影与去倾角的 A 特写归一交并比 0.960，十条宽差绝对值最大 0.039 个框高；试色透明通道交并比约 0.958。阈值分别为 0.85 和 0.05。不是正交校准，也不代表神情还原率。 |
| [眼神](review/compare.png) | 渲染图瞳底中心约 x=554 / 826，间距约占框宽 29.6%，参考约 29.2%。两眼整体相对原画偏画面左约 4% 框宽。远眼尾比原画长，倾头时更像在认真听；表情是否足够温柔由设计者判断。 |
| [原尺寸](review/AZhe.png) | 固定方位 -18°，正交 1080p 中心裁窗。岸边 81 × 50 px、船上 57 × 35 px、32° 视高 12 m 代理 37 × 27 px。船上可分开双眼，琥珀色已接近不可辨，俯视主要认卷口。标准对照工具中的 44 px 小图仅供等高比较，不作实机证据。 |
| [结构预检](review/validate.json) | 纸面、折角、双眼共四件。审看细分版 48,248 三角面减至 20,088，0 个失败，4 项未展 UV 警告。此数仅为头部源模型，不能直接占用整人预算；后续拓扑和眼部合层另核。 |

## 第二轮检查

设计者认可第一稿大形。第二稿仅精修共用头，仍以 A 的无帽大特写为准。没有改变姿势、服饰、机位或暗门逻辑。先复核外形与卷腔，再试眼墨、纸色。下列数值是生产区试作，不是世界设定或引擎预算。

| 复看项 | 结果 |
|---|---|
| [前后对照](review/forms/before_after.png) | 初稿上眼线外的细弧和下落过长的眼尾一起形成八字眉。二稿用圆弧收住上眼皮，抬起外侧分锋，保留琥珀和小留白。眼睛变成纸面颜料，无悬浮眼片；`Ink.L/R` 是供换表情的独立取样坐标，尚无睁合动画。 |
| [卷口](review/forms/material/material_curl.png) | 初稿单一 4.8 mm；二稿修改器以 12 mm 为上限，按顶点权重在主纸面约 7.6 mm、外缘约 12 mm、紧卷处约 4.2–6.6 mm。是夸张的视觉厚度，不是实物厚度。上腔、卷底和折角背部仍为推断。侧视实色像素占各自外框 37.9% → 48.5%，保留中空。 |
| [剪影与质心](review/forms/shape_checks.json) | 保持 -12° / 1° / 112 mm。主图匹配的归一剪影 IoU 0.9606，十条宽差绝对值最大 0.0234 个框高，阈值 0.90 / 0.03。归一高 256 px 时质心偏移右 3.72、下 0.13 px。仅衡量单幅绘画与近似镜头的投影。 |
| [神情对照](review/forms/compare.png) | 二稿瞳底中心约 x=622 / 925，间距占头宽约 29.2%，与 A 接近。双眼整体仍比绘画偏画面左约 5% 框宽，保留对称中立脸，不用两眼一起偏移来追单幅画。 |
| [近远试色](review/forms/AZhe_02.png) | Cycles / AgX，曝光 +0.55，沿用首稿的审看灯光，偏头只模拟镜头滚转。正交岸边、船上、俯视的原尺寸投影为 80 × 50、57 × 35、37 × 26 px。俯视只读大眼形，细墨与纤维看近景。尚未在 Godot 验证。 |
| [八向灰模](review/forms/spin.png) / [几何预检](review/forms/validate.json) | 约 0.412 × 0.212 × 0.229 m。卷纸与折角两件，启用修改器共 21,012 三角面；纸面 BVH 非相邻面自穿 0，折片根部有意与纸面搭接。`validate.py --require-uv` 0 失败，0 警告。当前是审看源模型，UV 可供分层试色，不是交付图集。后续需重拓扑、烘焙、绑定、回读和实机试装。 |

**可编辑试色**：`paint/` 下为自制 OpenRaster，Krita 可打开。`ivory`、`indigo`、`crease` 分别是暖白正面、青黛背面和折角，每张六层；`eyeL`、`eyeR` 各七层。检查过五份源稿的合成图与同名 PNG 相同。Blender 使用相对路径，保持 `paint/` 与 `ref/` 在母版旁。手工修订后只需从 Krita 导出同名透明 PNG；不要再生成并覆盖手修层。初稿母版及预览留作回退。

## 第二稿复现

在本目录用 `$bin` 指向 Blender 5.2.3，`$py` 指向带 Pillow、NumPy、OpenCV 的 Python。先保留原始母版。以下命令面向从头重建，若有手工修改，先另存源稿与母版。

```powershell
$skill = Resolve-Path ../../../../.agents/skills/blender-image-to-3d/scripts
& $py -X utf8 build/03_pigment.py
& $bin -b --factory-startup --disable-autoexec --python-exit-code 1 -P build/03_forms.py -P build/03_review.py
& $bin -b --factory-startup --disable-autoexec --python-exit-code 1 -P build/03_review.py -- --tone
& $bin -b --factory-startup --disable-autoexec --python-exit-code 1 -P "$skill/validate.py" -- --blend CH_AZhe_forms.blend --collections LOW --out review/forms/validate.json --require-uv
& $py "$skill/compose_review.py" --ref ref/A_portrait_measure.png --render review/forms/silhouette/silhouette_ref.png --out review/forms/outline.png --height 300 --gameplay-px 44 --measure
& $py "$skill/compose_review.py" --ref ref/A_portrait_measure.png --render review/forms/clay/clay_ref.png --out review/forms/clay_compare.png --height 300 --gameplay-px 44 --measure
& $py "$skill/compose_review.py" --ref ref/A_portrait_measure.png --render review/forms/material/material_ref.png --out review/forms/compare.png --height 300 --gameplay-px 44 --measure
& $py -X utf8 build/03_board.py
```

## 初稿复现

工作目录为本文件所在目录。需要本机 Blender 5.2.3、带 Pillow / NumPy 的 Python、Windows 字体。`$skill` 指向工作区的技能脚本目录。母版已存在时跳过初始化；手工修改分件前另存版本，重建会替换本阶段拥有的对象。

```powershell
$skill = Resolve-Path ../../../../.agents/skills/blender-image-to-3d/scripts
& $py build/01_measure.py
if (!(Test-Path CH_AZhe_master.blend)) {
    & $bin -b --factory-startup --disable-autoexec --python-exit-code 1 -P "$skill/init_master.py" -- --out CH_AZhe_master.blend --name CH_AZhe --height 1.12 --ref-extra ref/A_portrait_measure.png --capsule 0.19 1.12 --cam-az -18 --cam-elev 15 --cam-dist 36 --cam-lens 55
}
& $bin -b --factory-startup --disable-autoexec --python-exit-code 1 -P build/02_blockout.py -P build/02_review.py
& $bin -b --factory-startup --disable-autoexec --python-exit-code 1 -P "$skill/validate.py" -- --blend CH_AZhe_master.blend --collections LOW --out review/validate.json
& $py "$skill/compose_review.py" --ref ref/A_portrait_measure.png --render review/silhouette/silhouette_ref.png --out review/outline.png --height 300 --gameplay-px 44 --measure
& $py "$skill/compose_review.py" --ref ref/A_portrait_measure.png --render review/tone/material_ref.png --out review/compare.png --height 300 --gameplay-px 44 --measure
& $py -X utf8 build/02_board.py
```
