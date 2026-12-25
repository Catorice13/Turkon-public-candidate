extends RefCounted
## 一名玩家在一个物理步里的全部输入。模拟只认这一份数据，
## 不关心它来自键鼠、手柄、回放还是局域网。

var move := Vector3.ZERO          ## 世界水平面方向，长度 0–1
var aim := Vector3.ZERO           ## 世界水平面单位方向；为零表示没有明确瞄准
var soft_aim := false             ## 没有精确瞄准的设备，出手时允许轻度吸附
var attack := false               ## 这一步刚按下
var attack_held := false
var skill := false
var dodge := false
var interact_held := false
