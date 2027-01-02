class_name ShockwaveDef
extends Resource
## 冲击波：一圈往外走的薄环，环里和环外都安全。时间单位为 60 Hz 物理步，长度为米。

@export var id: StringName
## 放出那一刻环中线的半径，一般贴着放出者的身子。
@export var start := 0.8
## 环中线走到这么远就消失。
@export var reach := 9.0
## 每秒往外走多少米。
@export_range(0.5, 30.0, 0.1) var speed := 6.0
## 环有多厚。画面上两条亮边之间就是它。
@export_range(0.05, 3.0, 0.05) var band := 0.4
@export var damage := 12.0
@export var knockback := 0.35
@export var safe_ticks := -1
## 打中就挂上哪几种状态，写 content/statuses/ 里的 id。谁施加、带出哪种、免不免疫都由 battle.gd 的 afflict 管。
@export var afflicts: Array[StringName] = []
## 只往放出者面前这么宽的一片走，360 是整圈。
@export_range(10.0, 360.0, 1.0) var arc_deg := 360.0
## 墙、摊位和水道都挡不住。
@export var through := false
