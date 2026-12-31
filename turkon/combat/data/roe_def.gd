class_name RoeDef
extends "sushi_def.gd"
## 鱼籽寿司的数。招式时间线在 attacks 和 ultimate 里。时间单位为 60 Hz 物理步，长度为米，角度为度。

@export_group("Small")
@export var small: FoeDef
@export var small_count := 5
@export var small_every := 10
@export var small_speed := 6.2
## 一秒最多转多少度。转得慢，跑得快就能甩开。
@export var small_turn := 130.0
@export var small_life := 270
@export var small_damage := 5.0

@export_group("Big")
## 往后跳开以后在头上搓。血量在它自己的定义里。
@export var big: FoeDef
## 扔出去以后每秒多快：从 big_from 起越来越快，过了 big_ramp 步到 big_top。
@export var big_from := 3.0
@export var big_top := 24.0
@export var big_ramp := 420
@export var big_curve := 2.0
## 没打中时往前飞一段再绕回来，从错过到再碰到他一共多久。每错过一次换下一个，最后一个一直用。
## 24 步落在“冲刺无敌已过、下一次没好”的空档里，所以连按冲刺最多躲两次。
@export var big_return: Array[int] = [62, 44, 24]
## 这段时间的前几成往前飞，剩下的绕回来。
@export_range(0.1, 0.8, 0.05) var big_past := 0.4
@export var big_damage := 24.0
@export var big_radius := 1.5
@export var big_knockback := 0.8
## 被打爆时对附近寿司的伤害。
@export var burst_radius := 2.6
@export var burst_damage := 12.0

@export_group("Ride Spray")
## 坐在传送带上时：一把一把地撒，spray_volleys 把，每把 spray_count 颗，摊开 spray_spread 度。直着飞，不追人。
@export var spray: ShotDef
@export var spray_volleys := 3
@export var spray_every := 24
@export var spray_count := 7
@export var spray_spread := 72.0

@export_group("Shades")
@export var shade: FoeDef
@export var star: ShotDef
## 第几步散烟，三个围在离人多远的地方。
@export var smoke_ticks := 40
@export var shade_far := 4.5
## 轮流甩：隔多久一个，提前多久抬手，一共甩几次。
@export var star_every := 38
@export var star_warn := 24
@export var star_volleys := 12
## 每甩这么多次，散一次烟，重新围到人身边。
@export var star_regroup := 4
@export var star_count := 3
@export var star_spread := 30.0
## 第一次打错：真身过多久放一次大范围，几枚、多宽。
@export var rage_warn := 14
@export var rage_count := 11
@export var rage_spread := 110.0
## 第二次打错：出手快多少，到它下一次倒下为止。
@export var fury := 1.5
