# 金字铸印 · 预览

2026-12-31，Codex。设计者已选定金币与金条共用的「金」字铸印，保留当前字母比例，以战斗距离观感为准。[规则与范围](../../../docs/decisions/2026-12-31-威胁档位与铸金.md)。这里的独立预览不写入旅程钱包。2027-01-01 起，[单人整合试玩](../../journey/README.md)直接复用战斗网格、材质与钱包，不运行此处的预览场景；每房可通过 `clear_path` 限制合条，独立规则扩充至 16 项通过。

## 试看

在宿主机双击 [Play.cmd](Play.cmd)。`1` 特写，空格暂停、按住鼠标左键左右转、Esc 退出。`2` 月牙汀，`3` 橘光放映厅，沿用试房的木叶操作。原地等约 2.6 秒，右边六枚随第七枚到达收成一根，左侧两枚不合。走近可吸取；在合条前拿走金币就不会凑够七枚。这里使用固定落点和一人测试钱包，不是敌人真实掉落，无正式 HUD。

## 母版与观感

创意来自设计者的「金」字与美食世界。字母轮廓直接画进 [Blender 脚本](build.py)，无外部字体或纹理。`k` 串起中竖，六字母代替中横，金字的两点改作稻米，金条两侧各一穗。背面翻模保证两面正读。轮缘、凹槽、字、稻穗均为几何，轴心是含浮雕的包围盒中心。每个模型一个表面，顶点色分深金底、暗槽和亮金脊。[金属材质](gilt.gdshader)叠加沿面扫过的窄反光，不挂点光源或粒子。没有用图标、贴花或朝镜头的面片代替实体。

| AssetID | 特写 / 战斗三角面 | Godot 回读尺寸 X/Y/Z（米，转为直立前） |
|---|---:|---|
| PR_Turkon_Coin_A | 8644 / 2204 | 0.36946 / 0.04758 / 0.36946 |
| PR_Turkon_Ingot_A | 2976 / 1092 | 0.65016 / 0.14471 / 0.32336 |

使用 Blender 5.2.3 后台执行 `blender -b --factory-startup --python-exit-code 1 --python production/rewards/mint/build.py`。会重建本机 `Mint.blend` 及 `exports/` 四个自包含 GLB；手工修改母版前另存。母版不入 Git。无蒙皮或贴图 UV。Blender 四件非流形边、零面积面各 0，Godot 校验尺寸、轴向、中心（误差 < 0.1 mm）与颜色。初版金条的浮雕抬高中心 3.7 mm，已随几何居中；初版 T 挤内圈、k 接缝、侧边泛白已调整。战斗距离省去细齿、细倒角和边缘小菱形，保留双面文字。

## 验证

在仓库根目录，以 Godot 4.7.2 运行。仅宿主机录制。两间房均复用 `room_layouts/preview.gd`，不改场景光，正交 32°、高 9.15 米，1440×810 下金币正面约 33 像素，先辨认形状与材质，不要求读清每个字母。特写用独立正交机位、高 0.72 米、ACES 曝光 1.0。

```powershell
godot --headless --path turkon -s ../production/rewards/mint/tests/rules.gd
godot --path turkon --resolution 1440x810 --fixed-fps 30 ../production/rewards/mint/showcase.tscn -- stills
godot --path turkon --resolution 1440x810 --fixed-fps 60 ../production/rewards/mint/room.tscn -- morning seed=55 focus=SC film
godot --path turkon --resolution 1440x810 --fixed-fps 60 ../production/rewards/mint/room.tscn -- mall seed=43 focus=HC stills
```

工作站审片在仓库外层 `production/reviews/mint/`：[特写](../../../../production/reviews/mint/die0.png)、[侧边](../../../../production/reviews/mint/die1.png)、[背面](../../../../production/reviews/mint/die2.png)、[剪影](../../../../production/reviews/mint/die3.png)、[早市合条前](../../../../production/reviews/mint/room/060.jpg)、[早市合条后](../../../../production/reviews/mint/room/108.jpg)、[百货](../../../../production/reviews/mint/mall210.png)、[特写与实机录像](../../../../production/reviews/mint/Turkon-Mint.mp4)。特写 `film` 和早市 `film` 分别产出 216 和 117 张 30 fps 画面，按顺序编码，未配音。

规则只在新币落地时检查本片区域，以落点为圆心，半径 1.2 米内同归属才合。后续落在条旁的同类金币直接记入面额。共享、不同席位之间不互并。当前单个 `Piles` 应限于一片可通行区域，不负责跨障碍寻路。整数万分位记累计收入，扣款只记整数支出。正式调度、任务、持久化和多人联调尚未接入。

独立规则 13 项通过；主机 RTX 5080 Laptop、D3D12 Forward+ 两场均在第 156 步报 `amount=7 live=3`。退出时样板房仍有 5 个 ObjectDB、4 个战斗资源告警，百货另有 7 个 Texture RID；独立特写与独立规则无这些告警。固定帧率录制不是性能测试。
