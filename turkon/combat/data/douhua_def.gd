class_name DouhuaDef
extends "foe_def.gd"
## 甜咸豆花的数。招式按 id 认：quarrel 对泼，pour 朝玩家泼。一次泼几拨、隔多久写在招式的 open_tick、every_ticks、close_tick 里，
## 扇形多大是 spread_deg，飞多远由弹的速度和寿命定。整对的节奏以领头的那只（甜的）写的为准。

@export_group("Quarrel")
## 开泼以前两只站到玩家两边，离玩家多远；走这么多步还没站好就不等了。
@export var stance_far := 4.0
@export var stance_ticks := 130
## 两只离得比这还近就不泼，改成朝玩家泼。
@export var quarrel_least := 3.0
## 一把分几格，空着相连的几格给人钻，每拨空的地方不一样。
@export var slots := 8
@export var open_slots := 2
## 每块出手时前后错开多少米。
@export var stagger_far := 0.8

@export_group("Turns")
## 对泼完，每只轮流朝玩家泼几次，再对泼。
@export var turns_each := 2
## 一只泼完到另一只起手、一轮到下一轮，各歇几步。
@export var turn_gap := 26
@export var round_gap := 60
## 对泼到一半另一只被打败，愣这么久，然后马上朝玩家泼。
@export var shock_ticks := 60
## 朝玩家泼的那一道有多宽。
@export var lane_width := 1.4
