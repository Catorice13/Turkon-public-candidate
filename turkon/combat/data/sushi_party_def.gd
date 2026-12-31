class_name SushiPartyDef
extends Resource
## 泗寿司这一场：四只各有血条，算一个首领。谁先上、谁补位、轮到谁出手，都由 behavior 按这里的数安排。
## 时间单位为 60 Hz 物理步，长度为米。

const FoeDef = preload("foe_def.gd")
const ActionDef = preload("action_def.gd")

@export var id: StringName
@export var label := ""
@export_multiline var description := ""
@export var behavior: Script
@export var roster: Array[FoeDef] = []
## 1、2、3、4 名玩家时同时在场几只。
@export var on_stage: Array[int] = [2, 3, 4, 4]

@export_group("Warm Up")
## 开战、补位、最后一只进狂暴，各罩着多久。这段时间打不动，也不出手。
@export var opening_ticks := 90
@export var entry_ticks := 150
@export var rage_ticks := 90

@export_group("Turns")
## 轮到下一只以前隔多久，按 1、2、3、4 名玩家分开写。
@export var gap_ticks: Array[int] = [12, 34, 45, 45]
## 最后一下放出去多少步以后就算交棒：手上在收招、东西还在飞，下一只已经开始抬手。-1 是等它收完招。
@export var follow_ticks: Array[int] = [14, -1, -1, -1]
## 狂暴时自己接自己隔多久；最后一下放出去这么多步以后不再站着收招。
@export var rage_gap_ticks := 16
@export var rage_follow_ticks := 24
## 往后跳开时离人最多多远，要留在画面里。
@export var far_most := 6.5
## 大鱼籽还在追人时先不放的招。写招的 id。
@export var wide: Array[StringName] = []
## 芒果的护盾减几成伤害。
@export_range(0.0, 0.9, 0.05) var guard := 0.35

@export_group("Belt")
## 靠墙一圈是带传送带的石英柜台，人和地上的寿司只能走到柜台里侧。
## 柜台里侧离墙多远；里侧四个角是多大的圆弧（设计者定：圆角矩形，碰撞也照圆角走）。
@export var counter_inset := 2.2
@export var corner := 2.2
## 传送带中线离墙多远，寿司坐在上面走多快；没有寿司坐着时自己慢慢转。
@export var belt_inset := 1.2
@export var belt_speed := 8.5
@export var belt_idle := 1.2
## 平均每只出过几次手，就一起跳上传送带。按玩家人数分开写。
@export var ride_after: Array[int] = [3, 2, 2, 2]
@export var hop_ticks := 22
## 每只出一次手；场上不够这么多只时轮着再来，凑够这个数。各自的招写在它自己的 ride 里。
@export var least_throws := 4
## 上一只的东西从人身边过去以后隔多久，下一只才抬手；最后一样过去多久以后一起转晕。
@export var throw_gap_ticks := 8
@export var stop_ticks := 24

@export_group("Trial")
## 只给单独试招用，正式那一场都空着。
## 指定出场顺序，写寿司的 id，没写到的随机排在后面。
@export var order: Array[StringName] = []
## 只上 order 里的第一只，直接从狂暴开始。
@export var only_last := false
## 狂暴的第一招就是绝技。
@export var ultimate_first := false
