class_name EncounterDef
extends Resource
## 一间战斗房的敌人安排：依次出现的几波。

const WaveDef = preload("wave_def.gd")

@export var weight := 1.0
@export var waves: Array[WaveDef] = []
