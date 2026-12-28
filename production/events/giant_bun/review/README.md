# 早市 · 大白胖肉包试演

实机素材，非游戏资源。Godot 4.7.2，Forward+ D3D12，60 Hz 物理步，1152×648，成片 30 fps。`demo` 是自动玩家给出攻击、移动、闪避、拾取输入，走真实集合、伤害与通关判定。为展示等待，自动玩家错开动身；正常游戏没有自动走位或超时。仅抽签按 `gifts`、`battle`、`elite` 指定；不是自然出现率的样本。

从仓库根运行，按需替换线路和目标路径：

```powershell
../Godot_v4.7.2-stable_win64_console.exe --path turkon --rendering-method forward_plus --rendering-driver d3d12 --resolution 1152x648 --fixed-fps 30 --write-movie E:/Turkon/elite.avi ../production/events/giant_bun/room.tscn -- demo elite seed=3
```

| 试片 | 观察点 |
|---|---|
| [gather.mp4](gather.mp4) | 集合短片，19.3 秒。依次为双人精英出发、四人普通战出发、四人清场后返回。只截取原速片段，原声。 |
| [duo.mp4](duo.mp4) | `demo elite duo seed=3`。12.28 秒大包离开，14.93 秒双人站定出发；22.50 秒可返程，25.02 秒一起回去。 |
| [gravity-half.mp4](gravity-half.mp4) | 去回程各 4.8 秒，另录 60 fps 原始物理帧、按 30 fps 无声播放，无插帧。约 2.6 秒及 7.4 秒水先触地，角色稍后落下。 |
| [elite.mp4](elite.mp4) | 单人，60 fps 录制。1.28 秒受击，4.78–9.78 秒可活动，9.78–12.28 秒精英特写，14.22 秒自行入水，15.45 秒水先触地，15.58 秒落脚，20.32 秒泼墨，24.27 秒返程。 |
| [battle.mp4](battle.mp4) | `demo battle crew=4 seed=3`。9.78 秒开始等人，13.75 秒四人到齐出发，15.12 秒落脚，22.17 秒等待返程，26.45 秒返程。 |
| [gifts.mp4](gifts.mp4) | 约 2.5 秒锁盾、歪头想象，4.78 秒出菜篮，10.20 秒出宝箱，开箱后另一次交互才领走。15.68 秒第三签泼墨。 |
| [market-flip.mp4](market-flip.mp4) | 原早市石埠，非肉包房。`morning_room/tests/film.gd -- reel frames=150 cold seed=3`，约 3 秒看木台上的水帘，无声音轨。 |
| [contact.png](contact.png) | 单人精英流程 12 个时刻，最后一行是墨花、回程集合水面和原岛奖品。 |

事件片直接使用 Godot 的 48 kHz 立体声实录，不加音乐，不另贴声音。已解码检查有声；音色、主次与晕动舒适度待设计者复听、试玩。
