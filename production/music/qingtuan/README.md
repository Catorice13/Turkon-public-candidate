# 青团&花生之心 · 战斗曲

主旋律已由设计者选定：**A 冲锋**（2026-12-30）。D 小调，每分钟 180 拍，一拍正好是游戏的 20 步。不用人声。

| 文件 | 用途 |
|---|---|
| `sketch.py` | 三条候选旋律和程序合成的占位小样 |
| `sf2.py` | 读取 SoundFont 音色库，不需要音乐软件 |
| `arrange.py` | 乐器和伴奏：每样乐器怎么发声、怎么修正，鼓、贝斯、吉他怎么配 |
| `suite.py` | **整首**：走近、一阶段、转阶段加二阶段、收尾，分段渲染，再拼成试听 |
| `game/` | 游戏里用的四段 ogg，由 `suite.py` 的 wav 转出（`ffmpeg -c:a libvorbis -q:a 6`）。重写曲子后要重新转，段落小节变了要同步改 `morning_boss/music.gd` |
| `amb/` | 水声、竹叶、纸声、水滴，由 earshot 合成 |
| `demos/` | 小样；`A_冲锋.mid` 是主旋律音符，可以用 MuseScore 之类的软件打开 |

用 Blender 自带的 Python 运行，因为它带 numpy，另外需要 ffmpeg。第二版的三段小样由旧脚本生成，只留 mp3 作记录。

整首用 `suite.py`，先分别渲染 `near`、`one`、`two`、`end` 四个文件，再拼试听：

```
C:/blender/5.2/python/bin/python.exe suite.py C:/Turkon/reference/FluidR3_GM.sf2 <输出目录> one
C:/blender/5.2/python/bin/python.exe suite.py - <输出目录> demo
```

每个文件旁边有同名的 `.json`：`loop_from` 是循环起点的秒数，文件末尾就是循环终点；`full` 是完整段第一遍放完的秒数。水面回响已经做在音乐里，接进游戏时音乐要走自己的总线，不经过房间音效的混响。

`demos/` 里的 A1、A2、A3 和音色对比是第一版，A2、A3 用的唢呐和三味线已被设计者否掉，只作记录。

## 音源和授权

- **FluidR3 GM**：Frank Wen 2000–2002、2008，Toby Smithe 2008。音色库内写明 MIT 许可，可商用，发布时附上版权和许可文字。约 148 MB，放在仓库外的 `C:/Turkon/reference`，不进仓库。
- 音色库里的筝（Koto）只有三个极短的采样，拉长后是电子音，不再使用。曲子里暂时没有筝。
- **earshot 1.0.0**：Leon Lin，MIT。声音由程序合成，用到的录音都是 CC0，不要求署名。用了 `stream/brook`、`wind/trees`、`paper/page`、`water/drop`。竹叶是用树叶风声代替的，纸钱是用翻纸声代替的。
- 碰铃、心跳、低频脉动由 `arrange.py` 直接算出来，没有采样。
- “编钟”是教堂钟、管钟加程序合成的第二声，不是真编钟采样。
- `Before_the_Crown…编钟.mp3` 是一整首混好的曲子，切不出单独的钟声，没有使用。要用它还需要来源网址和授权说明。
