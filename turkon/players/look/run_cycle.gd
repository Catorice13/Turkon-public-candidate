extends Resource
## 慢跑和大步跑各一圈的身体数据，由 production/characters/muye/tools/bake_run.gd 从动画库取出。
## 坐标都是“面朝 -Z、脚下为原点”。每圈从左脚触地开始，右脚在正中间触地。

const SAMPLES := 48
const GAITS := 2

## 每种跑法四个时刻：左脚触地、左脚离地、右脚触地、右脚离地（占一圈的几分之几）。
@export var marks := PackedFloat32Array()
## 髋相对平均高度的起伏（米）。
@export var bob := PackedFloat32Array()
## 髋、胸、头的朝向，四元数。
@export var turns := PackedFloat32Array()
## 每只手两个方向：肩到肘、肘到腕。
@export var arms := PackedVector3Array()
## 每只脚：x 往前多少（米），y 踝离站平时抬高多少，z 脚尖下压的角度。
@export var feet := PackedVector3Array()


class Moment:
	extends RefCounted
	var bob := 0.0
	var hips := Quaternion.IDENTITY
	var chest := Quaternion.IDENTITY
	var head := Quaternion.IDENTITY
	var arm: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN]


## phase 是我们自己的一圈（左脚 0 触地、duty 离地，右脚 0.5 触地），换算成动画里对应的时刻。
func clip_time(gait: int, phase: float, duty: float) -> float:
	var at := fposmod(phase, 1.0)
	var ours := [0.0, duty, 0.5, 0.5 + duty, 1.0]
	for i in 4:
		if at <= ours[i + 1]:
			var a := marks[gait * 4 + i]
			var b := marks[gait * 4 + i + 1] if i < 3 else marks[gait * 4] + 1.0
			return lerpf(a, b, (at - ours[i]) / (ours[i + 1] - ours[i]))
	return marks[gait * 4]


## 单只脚：step 是它自己的一圈（0 触地，duty 离地），着地和抬腿两段分别对应，慢得没有腾空时也不会跳。
func foot_at(gait: int, foot: int, step: float, duty: float) -> Vector3:
	var on := marks[gait * 4 + foot * 2]
	var off := marks[gait * 4 + foot * 2 + 1]
	if step < duty:
		return _foot(gait, foot, lerpf(on, off, step / duty))
	return _foot(gait, foot, lerpf(off, on + 1.0, (step - duty) / (1.0 - duty)))


## 离地和触地时脚在前后哪里，用来把抬腿的形状缩放到我们的步幅。
func reach(gait: int, foot: int, landing: bool) -> float:
	return _foot(gait, foot, marks[gait * 4 + foot * 2 + (0 if landing else 1)]).x


func sample(gait: int, phase: float, duty: float) -> Moment:
	var time := clip_time(gait, phase, duty)
	var row := fposmod(time, 1.0) * SAMPLES
	var a := int(row) % SAMPLES
	var b := (a + 1) % SAMPLES
	var t := row - floorf(row)
	var base := gait * SAMPLES
	var out := Moment.new()
	out.bob = lerpf(bob[base + a], bob[base + b], t)
	out.hips = _turn(base, a, 0).slerp(_turn(base, b, 0), t)
	out.chest = _turn(base, a, 1).slerp(_turn(base, b, 1), t)
	out.head = _turn(base, a, 2).slerp(_turn(base, b, 2), t)
	for i in 4:
		out.arm[i] = arms[(base + a) * 4 + i].slerp(arms[(base + b) * 4 + i], t)
	return out


func _foot(gait: int, foot: int, time: float) -> Vector3:
	var row := fposmod(time, 1.0) * SAMPLES
	var a := int(row) % SAMPLES
	var base := gait * SAMPLES
	return feet[(base + a) * 2 + foot].lerp(feet[(base + (a + 1) % SAMPLES) * 2 + foot], row - floorf(row))


func _turn(base: int, row: int, which: int) -> Quaternion:
	var i := ((base + row) * 3 + which) * 4
	return Quaternion(turns[i], turns[i + 1], turns[i + 2], turns[i + 3])
