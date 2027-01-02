class_name ChunjuanDef
extends "foe_def.gd"
## 旋风春卷的数。拧身多久是招式的 open_tick，转多久到 close_tick，之后到 total_ticks 都在把皮卷回来。

@export_group("Whirl")
@export var turns := 2
## 皮刚甩出来、第一圈转完、第二圈转开以后，各有多长（从身子中心量）。
@export var peel_start := 0.85
@export var peel_first := 1.6
@export var peel_full := 2.6
## 前几成时间在加速，后几成在减速。
@export_range(0.05, 0.5, 0.01) var spin_up := 0.24
@export_range(0.05, 0.5, 0.01) var spin_down := 0.14
## 打中一个人以后，皮至少再转过几成圈才能再打中他。
@export_range(0.5, 1.0, 0.01) var lap := 0.85
## 停下以后，皮软在地上多久才开始卷回来。
@export var limp_ticks := 14
