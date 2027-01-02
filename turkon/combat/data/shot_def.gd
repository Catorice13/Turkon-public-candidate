class_name ShotDef
extends Resource
## 一种飞行物的静态定义。时间单位均为 60 Hz 物理步。

## 会爆的弹分三种，先定是哪一种，再谈穿透和反弹。
##   ON_HIT 每打中一个就在那里爆一次，弹接着飞；撞墙、飞到头都不爆。
##   ON_END 打中、撞墙、飞到头都当场炸掉，所以永远不穿透、不反弹。
##   ON_FOE 只有打中敌人才炸掉，不穿透，撞墙照常反弹；没打中就安静消失。
enum Blast { NONE, ON_HIT, ON_END, ON_FOE }

@export var id: StringName
@export var look: StringName = &"kernel"
@export_range(0.5, 30.0, 0.1) var speed := 12.0
@export_range(0.02, 1.0, 0.01) var radius := 0.12
@export_range(1, 600) var life_ticks := 45
@export var damage := 5.0
@export var poise := 0.5
@export var knockback := 0.05
## 大弹不会被轻击切碎，只能在反击时机里拍回。
@export var big := false
@export var safe_ticks := -1
## 打中就挂上哪几种状态，写 content/statuses/ 里的 id。谁施加、带出哪种、免不免疫都由 battle.gd 的 afflict 管。
@export var afflicts: Array[StringName] = []
## 高抛弹只在落点结算；冲锋在原地预警后出发，不属于可格挡弹幕。
@export var arc_height := 0.0
@export var charge_ticks := 0
@export var trail_radius := 0.0
@export var trail_ticks := 0
@export var slide_speed := 1.0
## 还能穿过几个目标，-1 不限。每个目标只打一次。
@export_range(-1, 50) var pierce := 0
## 撞到墙还能折回来几次。和切回敌弹的弹反（reflect）是两回事。
@export_range(0, 50) var wall_bounce := 0
## 打中后还能弹向下一个敌人几次。先留着，现在还没人用。
@export_range(0, 50) var enemy_chain := 0
## 横着的宽度，像一道浪那样推过去。0 就是普通的一颗。
@export_range(0.0, 8.0, 0.1) var span := 0.0
## 碰到的敌人被带着一起走，1 表示跟浪一样快。越重的敌人越带不动。
@export_range(0.0, 1.5, 0.05) var carry := 0.0

## 从水道上空飞过去，不被水道挡下；墙、栏杆和摊位照样挡。
@export var over_water := false

@export_group("Burst")
@export var blast_kind := Blast.NONE
## 爆开范围；0 表示不爆开。
@export var blast_radius := 0.0
@export var blast_damage := 0.0
@export var blast_poise := 0.0
@export var burst_count := 0
@export var burst_shot: ShotDef

@export_group("Back")
## 打中敌人后，从他背后朝外喷出的飞行物。不会再打到他自己。
@export var back_shot: ShotDef
@export var back_count := 0
@export var back_spread_deg := 60.0

## 天赋“长”放大出来的副本才有：原来是哪一份，放大了几倍。画面照原来的样子画，再放大同样的倍数。见 growth.gd。
var plain: ShotDef
var size := 1.0


## 放大之前的那一份。拿去和资源比对时用它。
func origin() -> ShotDef:
	return plain if plain != null else self


## 它怎么爆。写了范围或小弹却没写是哪一种的，按一结束就炸算；高抛弹总是落地才炸。
func bursts() -> Blast:
	if blast_radius <= 0.0 and burst_shot == null:
		return Blast.NONE
	return Blast.ON_END if blast_kind == Blast.NONE or arc_height > 0.0 else blast_kind


## 一炸就没了的弹。穿透永远是 0。
func self_destructs() -> bool:
	return bursts() in [Blast.ON_END, Blast.ON_FOE]
