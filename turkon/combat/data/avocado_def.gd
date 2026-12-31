class_name AvocadoDef
extends "sushi_def.gd"
## 牛油果寿司的数。招式时间线在 attacks 和 ultimate 里。时间单位为 60 Hz 物理步，长度为米。

const PoolDef = preload("pool_def.gd")
const ShockwaveDef = preload("shockwave_def.gd")

@export_group("Bombs")
@export var bomb: FoeDef
@export var bomb_fly_ticks := 34
## 落地以后多久爆。
@export var bomb_fuse_ticks := 38
@export var bomb_radius := 1.7
@export var bomb_damage := 14.0
@export var bomb_knockback := 0.6
@export var juice: PoolDef

@export_group("Bowl")
@export var pit: FoeDef
## 刚滚出来多快，弹满 pit_bounces 次以后多快；伤害也跟着涨，最后是原来的 pit_grow 倍。
@export var pit_speed := 8.5
@export var pit_top := 15.5
@export var pit_bounces := 8
@export var pit_damage := 14.0
@export var pit_grow := 1.6
## 每次碰到场边压扁停这么几步再弹走，弹走时最多往人那边偏这么多度。
@export var pit_rest_ticks := 5
@export var pit_home_deg := 16.0
@export var pit_knockback := 0.8
## 刚离手这么多步打不到，不然贴着它乱打也能打回去。
@export var pit_arm_ticks := 14
## 打回去以后多快；朝它偏这么多度以内就算瞄准了。
@export var pit_back_speed := 18.0
## 打回去撞到寿司身上多疼。
@export var pit_back_damage := 42.0
@export var pit_aim_deg := 50.0

## 坐在传送带上滚出来的那颗，只剩几次可弹。
@export var ride_bounces := 3

@export_group("Duel")
@export var duel_pit: FoeDef
## 每个来回多快。最后一个数是第四次打回去的速度。
@export var duel_speeds: Array[float] = [6.5, 7.8, 9.2, 10.4, 14.0]
## 每一程最少飞多少步，离得近时按它放慢；再近也不低于 duel_slowest。
@export var duel_least_ticks: Array[int] = [56, 48, 42, 38, 20]
@export var duel_slowest := 3.5
@export var duel_returns := 4
## 一次绝技最多掏几颗，前一颗没了以后多久掏下一颗。
@export var duel_pits := 3
@export var duel_wind_ticks := 46
@export var duel_arm_ticks := 8
@export var duel_radius := 1.9
@export var duel_damage := 18.0
## 爆开以后再荡一圈：冲刺躲过爆炸的人，无敌刚过就会碰上。
@export var duel_ripple: ShockwaveDef
## 接不住时它自己挨多少。
@export var duel_self_damage := 40.0
