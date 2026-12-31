class_name MangoDef
extends "sushi_def.gd"
## 芒果寿司的数。招式时间线在 attacks 和 ultimate 里。时间单位为 60 Hz 物理步，长度为米，角度为度。

@export_group("Slices")
## 三片回旋镖：飞多远，去多久，回来多久，两边各偏多少。
@export var slice: FoeDef
@export var slice_reach := 7.0
@export var slice_out_ticks := 36
## 飞到头停这么久，再认准人这时候站的地方收拢着飞回来。
@export var slice_hover_ticks := 8
@export var slice_back_ticks := 56
@export var slice_turn := 22.0
@export var slice_damage := 12.0
@export var slice_knockback := 0.3
## 飞回到离它这么近就接住了，打不到。不然贴着它乱打也能打落。
@export var slice_catch := 2.0
## 回来的路上打落几片算掉料。
@export var slices_needed := 2

@export_group("Row")
## 坐在传送带上时：从离它最近的那条场边飞出一整排，隔 row_gap 米一片，去多久、回来多久。
## 掉头时整排横着挪半格，站在原来的空当里会被扫到。
@export var row_gap := 2.4
@export var row_out_ticks := 84
@export var row_back_ticks := 84
@export var row_damage := 10.0

@export_group("Guard")
## 同伴挨过打以后，这么久以内会跳过去护着。
@export var guard_memory := 150

@export_group("Encore")
## 第几步开始转，每一拍多长。一拍是往外扩一次、收回来一次。
@export var encore_from := 56
@export var beats: Array[int] = [96, 84, 72, 60, 50]
@export var ring := Vector2(2.6, 6.5)
## 人跑得比外圈还远，这一拍就一直扩到他身后 ring_beyond 米，最多到 ring_most。不然绕着场边跑就没事。
@export var ring_beyond := 1.4
@export var ring_most := 13.0
@export var ring_band := 0.5
## 圈上几个缺口，各多宽，一秒转多少度。
@export var gaps := 2
@export var gap_deg := 58.0
@export var spin_deg := 28.0
## 每拍滑向一边，免得站在圈外或圈里不动就没事。
@export var glide_speed := 3.0
## 最后一拍飞到多远，去多久，回来多久。
@export var last_reach := 9.5
@export var last_out_ticks := 32
@export var last_back_ticks := 42
@export var ring_damage := 10.0
@export var ring_knockback := 0.4
