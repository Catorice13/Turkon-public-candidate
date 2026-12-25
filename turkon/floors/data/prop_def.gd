class_name PropDef
extends Resource
## 房间里一种能挡住人和子弹的摆设。外观由主题按 look 决定，规则只用尺寸。

@export var look: StringName
@export var weight := 1.0
## 宽、高、深，单位米。
@export var size := Vector3(3.2, 0.95, 1.1)
