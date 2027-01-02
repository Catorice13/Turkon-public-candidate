class_name GuokuiDef
extends "foe_def.gd"
## 硬核锅盔的数。招式时间线在 attacks 里，按 id 认：charge 顶盾冲锋，smash 举盾砸地，butt 盾碎以后的铁锅头槌。
## 时间单位为 60 Hz 物理步，长度为米，角度为度。

@export_group("Plate")
## 饼盾自己的血量，和本体分开算。
@export var plate_hp := 120.0
## 朝向左右各挡多少度。105 就是正面一共 210 度。
@export var plate_half_deg := 105.0
## 冻在盾上的冰多久化掉。只是盾的状态，不挡它行动。
@export var plate_ice_ticks := 240
## 举着盾时一秒最多转几弧度。
@export var plate_turn := 1.25
## 从砸中地面到盾重新举好一共多久。被打断、冻住时这段时间停着不走。
@export var planted_ticks := 90

@export_group("Charge")
## 一秒冲几米，最多冲多少步。撞停以后晕多久是招式的 total_ticks 减 close_tick。
@export var charge_speed := 5.6
@export var charge_ticks := 285
## 盾面在身前多远、多厚。宽度写在招式的 width 里。
@export var plate_ahead := 0.72
@export var plate_thick := 0.5
## 前面连这么远都没有的时候不冲。
@export var charge_room := 2.4

@export_group("Bare")
## 盾碎以后走多快、歇多久。
@export var bare_speed := 3.5
@export var bare_rest := Vector2i(16, 34)
## 人在这么近以内才用头槌。
@export var bare_reach := 3.2
## 连撞这么多下就站着喘这么久。被打断、冻住就重新数。
@export var bare_streak := 3
@export var winded_ticks := 72
