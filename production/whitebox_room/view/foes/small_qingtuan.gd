extends RefCounted
## 小青团的占位表演：巴掌大的一颗团子，头上顶着一小片花生酱结晶。从水里蹿出来，一蹦一蹦绕着人转，先蹲一下再扑过来碾。
## 碗撒芝麻时，它学着碗一起往后仰、往前泼，地上画出自己那一小把的扇面。

const Foe = preload("res://combat/foe.gd")
const ActionDef = preload("res://combat/data/action_def.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
const Models = preload("../models.gd")
const Flow = preload("pose_flow.gd")
const Dough = preload("dough.gd")
const Hops = preload("hops.gd")
const Crystal = preload("crystal.gd")
const Pour = preload("pour.gd")

## 离地、高矮、前后倾、左右晃。
enum { UP, TALL, TILT, SWAY, CHANNELS }
const LIFT := 0.75
## 学着碗歪身子时歪得比碗还夸张，个子小也看得出来。
const MIMIC := 1.15
## 扑过来的落点圈仍由通用的预警圈画，这里只多画一把扇面。
var own_warning := false

var body := Node3D.new()
var pour := Pour.new()
var flow := Flow.new(PackedFloat32Array([0.0, 1.0, 0.0, 0.0]))
var shown: PackedFloat32Array:
	get:
		return flow.shown

var _radius := 0.34
var _source: Array = []
var _curves := {}


func _init(def: FoeDef) -> void:
	_radius = def.radius


func build() -> Node3D:
	var dough := Models.part(Dough.mesh(func(way: Vector3, _key: StringName) -> Vector3: return Dough.ball(way) * _radius), Dough.skin())
	dough.name = "Dough"
	body.add_child(dough)
	var gem := Models.part(Crystal.mesh(), Crystal.skin())
	gem.name = "Crystal"
	gem.set_meta(&"skip_edge", true)
	gem.transform = Transform3D(Basis(Vector3.BACK, 0.22) * Basis.from_scale(Vector3.ONE * _radius * 0.62), Vector3.UP * _radius * 1.95)
	body.add_child(gem)
	return body


func ground() -> Array[MeshInstance3D]:
	return [pour.build()]


func show_off() -> void:
	pour.show_off()


func pose(foe: Foe, clock: float, gait: float) -> void:
	var source := [foe.state, foe.run.id if foe.run != null else 0]
	var want := _wanted(foe, clock, gait)
	if _source.is_empty():
		flow.snap(want)
	var changed := not _source.is_empty() and source != _source
	_source = source
	if foe.flash == 6:
		flow.kick(-2.2)
	flow.step(want, changed, {TALL: 0.3})
	var tall := maxf(shown[TALL] + flow.jelly, 0.3)
	var wide := 1.0 / sqrt(tall)
	var facing := foe.facing
	body.transform = Transform3D(
		Basis(-facing.cross(Vector3.UP), Vector3.UP, facing) * Basis(Vector3.RIGHT, shown[TILT]) * Basis(Vector3.BACK, shown[SWAY]) * Basis.from_scale(Vector3(wide, tall, wide)),
		Vector3.UP * shown[UP])
	pour.present(foe)


func _wanted(foe: Foe, clock: float, gait: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0, 1.0, 0.0, 0.0])
	var t := foe.state_ticks
	match foe.state:
		Foe.State.ENTER:
			# 从水面下蹿出来，落地压扁，弹一下站住。
			out[UP] = Flow.along([[0, -0.85], [13, 0.6], [26, 0.0], [31, 0.08], [36, 0.0]], t)
			out[TALL] = Flow.along([[0, 1.25], [13, 1.0], [23, 1.2], [28, 0.62], [34, 1.12], [Foe.ENTER_TICKS, 1.0]], t)
		Foe.State.ATTACK:
			var def := foe.run.def
			var at := foe.run.clock
			if foe.echoing():
				if not _curves.has(def):
					_curves[def] = Pour.curves(def)
				out[TALL] = 1.0 + (Flow.along(_curves[def][0], at) - 1.0) * MIMIC
				out[TILT] = Flow.along(_curves[def][1], at) * MIMIC
				return out
			var open := def.first_open()
			out[TALL] = Flow.along([[0, 1.0], [def.lunge_from * 0.7, 0.64], [def.lunge_from - 3, 0.60], [def.lunge_from + 4, 1.28], [open - 7, 0.98], [open - 1, 1.18], [open + 3, 0.58], [open + 11, 1.16], [open + 18, 0.96], [open + 24, 1.0]], at)
			out[TILT] = Flow.along([[0, 0.0], [def.lunge_from - 3, -0.16], [def.lunge_from + 6, 0.2], [open, 0.0]], at)
			if at >= def.lunge_from and at < open:
				out[UP] = LIFT * Hops.arc(float(at - def.lunge_from + 1) / (open - def.lunge_from))
		Foe.State.STAGGER:
			var fade := 1.0 - t / float(foe.def.stagger_ticks)
			out[TALL] = 1.0 - 0.2 * fade
			out[SWAY] = 0.3 * sin(t * 0.8) * fade
		_:
			out[UP] = 0.2 * absf(gait)
			out[TALL] = 0.94 + 0.16 * absf(gait) + 0.02 * sin(clock * 4.0)
	return out
