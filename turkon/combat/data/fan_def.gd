class_name FanDef
extends Resource
## 带缺口的一把扇形弹，用于连着撒几波、缺口每波往同一边挪。角度为度，时间单位为 60 Hz 物理步。
## 判定往哪些方向撒、画面把哪一格留空，都问这里，两边不会对不上。

## 扇形分几格，每格多宽，一格里撒几颗。留空的那一格一颗都没有。
@export_range(2, 15) var cells := 5
@export var cell_deg := 26.0
@export_range(1, 12) var per_cell := 4
## 第一波空着第几格，从一头数起，0 是最边上。往哪一头数由出招者每次随机定。
@export var first_gap := 1
## 每一波比上一波挪几格。
@export var gap_step := 1
## 撒出去之前多久在地上画出来。
@export var warn_ticks := 34


## 第 wave 波空着哪一格，按朝向从右往左数。side 是 1 或 -1，决定从哪一头数起。
func gap_at(wave: int, side: float) -> int:
	var gap := first_gap + gap_step * wave
	return gap if side > 0.0 else cells - 1 - gap


## 第 cell 格的中间偏离朝向多少弧度，往左为正。
func middle(cell: float) -> float:
	return deg_to_rad(cell_deg) * (cell + 0.5 - cells * 0.5)


## 除了空着的那一格，每一颗往哪边飞。
func ways(facing: Vector3, gap: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for cell in cells:
		if cell == gap:
			continue
		for i in per_cell:
			out.append(facing.rotated(Vector3.UP, middle(cell - 0.5 + (i + 0.5) / per_cell)))
	return out
