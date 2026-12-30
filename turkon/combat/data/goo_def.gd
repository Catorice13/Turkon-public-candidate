class_name GooDef
extends Resource
## 地上一块粘脚的东西，不伤人。铺开的样子是一段有粗细、两头是圆的长条，横在人要逃的路上。
## 时间单位为 60 Hz 物理步，长度为米。

## 丢出去以后飞几步才落地。飞的时候地上先画出范围，落地才粘。
@export_range(1, 120) var flight_ticks := 24
## 该收掉时，边缩边化用几步。缩到哪里就只粘到哪里。
@export_range(1, 120) var melt_ticks := 18

@export_group("Feel")
## 踩在上面跑不起来，走路速度还要乘一个数：刚拔出脚时乘 slow，走出 stretch 米以后越来越沉，沉到 heavy。
@export_range(0.05, 1.0, 0.01) var slow := 0.6
@export_range(0.05, 1.0, 0.01) var heavy := 0.32
@export_range(0.05, 3.0, 0.05) var stretch := 0.9
## 起步和拐弯时每秒最多加多少速度。越小越像从泥里拔脚，平地上是 40。
@export_range(0.5, 40.0, 0.5) var pull := 5.0
## 松开方向当场停住，再用几步往回扯多远。没走满 stretch 的按比例少扯。要比 stretch 小，否则会越走越往后。
@export_range(0.0, 1.0, 0.01) var recoil := 0.18
@export_range(1, 60) var recoil_ticks := 14

@export_group("Spread")
## 半边有多宽。
@export var radius := 1.25
## 从人的正前方往封住的那一侧伸多长，往留空的那一侧多盖多少。
@export var length := 3.0
@export var lap := 0.6
## 落地时，离他那时会走到的地方还差多少。小了会直接铺到脚上。
@export var margin := 0.5

@export_group("Way Out")
## 必须给人留下的路：这么宽、这么长，还不能是往首领那边走的。找不到就缩小，再找不到就不铺。
@export var path_width := 1.8
@export var path_length := 4.0
## 最小缩到原来的几成。
@export_range(0.1, 1.0, 0.05) var least_size := 0.6
