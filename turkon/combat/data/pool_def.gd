class_name PoolDef
extends Resource
## 溅在地上的果汁：不伤人，站在上面出手变慢，鳗鱼的板子踩上去更滑。

@export var radius := 1.6
@export_range(1, 3600) var last_ticks := 480
## 站在上面的攻击速度，1 是平常。
@export_range(0.1, 1.0, 0.05) var attack_pace := 0.7
