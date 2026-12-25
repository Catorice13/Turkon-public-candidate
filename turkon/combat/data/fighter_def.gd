class_name FighterDef
extends Resource
## 追画人的移动、闪避和生存数值。步态与外观不在这里。

@export var max_hp := 100.0
@export var radius := 0.28

@export_group("Move")
@export var walk := 2.60
@export var run_bonus := 0.60
@export var run_after_ticks := 150
@export var run_ramp_ticks := 18
@export var walk_ramp_ticks := 48
@export_range(0.0, 1.0, 0.01) var start_fraction := 0.22
@export var brake := 22.0

@export_group("Dodge")
@export var dodge_distance := 2.75
@export var dodge_ticks := 13
@export var dodge_cooldown_ticks := 27
@export var dodge_safe := Vector2i(1, 11)

@export_group("Buffer")
@export var attack_buffer_ticks := 12
## 要长过任何一段连招从提交到可取消的间隔（最长是连刺的 12 步），否则会吞键。
@export var dodge_buffer_ticks := 14

@export_group("Hurt")
@export var hurt_safe_ticks := 36

@export_group("Rescue")
@export var rescue_radius := 1.6
@export var rescue_ticks := 300
@export_range(0.05, 1.0, 0.05) var rescue_hp := 0.4
@export var rescue_safe_ticks := 90
