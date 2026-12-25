extends RefCounted
## 各类房间的代表色和图案。地面、门柱和小地图共用，看到同样的颜色和边数就是同一类房间。

const Plan = preload("res://floors/floor_plan.gd")
const COLORS := {
	Plan.Kind.REST: Color("4f9a6c"), Plan.Kind.FIGHT: Color("6f8b8c"), Plan.Kind.REWARD: Color("d9992b"),
	Plan.Kind.EVENT: Color("7d62b8"), Plan.Kind.BOSS: Color("c1442f")}
const WORDS := {Plan.Kind.REST: "休", Plan.Kind.FIGHT: "战", Plan.Kind.REWARD: "奖", Plan.Kind.EVENT: "事", Plan.Kind.BOSS: "首"}
const NAMES := {Plan.Kind.REST: "休息烹饪处", Plan.Kind.FIGHT: "战斗房", Plan.Kind.REWARD: "奖励房", Plan.Kind.EVENT: "事件房", Plan.Kind.BOSS: "首领房"}
## 地上图案的边数，32 就是圆。
const SIDES := {Plan.Kind.REST: 32, Plan.Kind.FIGHT: 0, Plan.Kind.REWARD: 4, Plan.Kind.EVENT: 3, Plan.Kind.BOSS: 8}
## 石板染色，顶点色不能超过 1。
const STONES := {
	Plan.Kind.REST: Color(0.84, 1.0, 0.87), Plan.Kind.FIGHT: Color(0.97, 0.98, 1.0), Plan.Kind.REWARD: Color(1.0, 0.92, 0.70),
	Plan.Kind.EVENT: Color(0.88, 0.84, 1.0), Plan.Kind.BOSS: Color(1.0, 0.78, 0.72)}
const LANE_STONE := Color(0.80, 0.83, 0.86)
