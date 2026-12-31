# 青团&花生之心 · 战斗曲

主旋律已由设计者选定：**A 冲锋**（2026-12-30）。D 小调，每分钟 180 拍，一拍正好是游戏的 20 步。不用人声。

| 文件 | 用途 |
|---|---|
| `sketch.py` | 三条候选旋律和程序合成的占位小样 |
| `sf2.py` | 读取 SoundFont 音色库，不需要音乐软件 |
| `arrange.py` | 用真实乐器编 A 冲锋，换一个参数就换领奏乐器 |
| `demos/` | 小样；`A_冲锋.mid` 是主旋律音符，可以用 MuseScore 之类的软件打开 |

运行（借用 Blender 自带的 Python，因为它带 numpy）：

```
C:/blender/5.2/python/bin/python.exe arrange.py C:/Turkon/reference/FluidR3_GM.sf2 <输出目录> 1
```

## 音源和授权

- **FluidR3 GM**：Frank Wen 2000–2002、2008，Toby Smithe 2008。音色库内写明 MIT 许可，可商用，发布时附上版权和许可文字。约 148 MB，放在仓库外的 `C:/Turkon/reference`，不进仓库。
- “唢呐”用的是同类的印度唢呐 Shenai，“琵琶”用的是三味线，都是相近乐器代替。
- “编钟”是教堂钟、管钟加程序合成的第二声，不是真编钟采样。
- `Before_the_Crown…编钟.mp3` 是一整首混好的曲子，切不出单独的钟声，没有使用。要用它还需要来源网址和授权说明。
