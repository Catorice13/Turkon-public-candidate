# 泗寿司战斗曲

方案见 `production/Undecided_plans/泗寿司战斗曲-方案.md`（设计者已同意铺开）。整首写完，已接进首领房；换段规则在 `production/sushi_shop/music.gd`，唱机是和青团共用的 `../deck.gd`。

- `game/`：游戏里放的文件。混战是五条等长分轨（底子加四件乐器），要叠起来才是整首。
- `demos/`：试听。
- `suite.py`：谱子和混音。`suite.py <段名> <输出目录>`，段名见文件开头，一段半分钟到一分半钟；再 `sh export.sh <输出目录>` 压进 `game/`。
- `band.py`：音色、主题、分轨响度。`rig.py`：吉他采样加失真箱头和箱体模拟，鼓组多话筒混音。音色库读取借用 `../qingtuan/sf2.py`。
- 运行需要带 numpy、scipy、soundfile 的 Python，和 ffmpeg。

改谱子时容易弄错的：

- 段落长度、循环点、引子长度同时写在 `suite.py` 和 `music.gd`（`BAR`、`PRE`、`FILES`），要一起改，`sushi_shop/tests/music_test.gd` 会查。
- 每段狂暴前面有 1.5 秒引子，第 0 小节落在爆火那一步。
- 副歌的垫底和弦（`TRIADS`）避开了主题的长音，改和弦时别垫出差半音的。
- 主题开头和青团那句有同样的骨架（先往上跳四度，再爬到小三度）。设计者听出来了，也喜欢，保留。

## 音源和授权

采样都放在仓库外的 `C:/Turkon/reference/`，仓库里只有合成好的音乐。

| 音源 | 作者 | 授权 | 位置 |
|---|---|---|---|
| Seven String Guitar | Carbonthief | CC0（公有领域） | `guitar_7string/`，`wav/` 是解出来的格式 |
| MuldjordKit v1.0（sfz 版） | 演奏和录音 Lars Muldjord，DrumGizmo；映射 kinwie | **CC BY 4.0，发布时要在制作名单署名** | `drums_muldjord/`，只取了用得到的 904 个文件 |
| FluidR3 GM（三味线、手风琴、铜管、贝斯、钢琴） | Frank Wen 等 | MIT | `FluidR3_GM.sf2` |

制作名单建议写法：`Drum samples: MuldjordKit by Lars Muldjord / DrumGizmo, CC BY 4.0, modified`

来源：<https://files.renoise.com/forum/downloads/Instruments/Carbonthief-Seven_String_Guitar/description.html>、<https://github.com/sfzinstruments/DrumGizmo.MuldjordKit>
