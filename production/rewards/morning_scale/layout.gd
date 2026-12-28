extends RefCounted
## Room-local coordinates: +x right, +y towards the near bank.
enum { CARRY, TEA, FERRY, RAIN, STEAM, CROSS }
const HALF := Vector2(5.45,3.75)
const RACK := Vector2(0,-2.8)
const RADIUS := 0.72
var index: int
var pads: Array[Vector2] = []
var blocks: Array[Transform2D] = []
var landing := Vector2(0,-1.68)


static func draw(rng: RandomNumberGenerator, last: int) -> Array[int]:
	var left: Array[int] = [0,1,2,3,4,5]
	var order: Array[int] = []
	if last < 0:
		order.append(left.pop_front())
	while not left.is_empty():
		var i := rng.randi_range(0,left.size()-1)
		if order.is_empty() and left[i] == last:
			continue
		order.append(left.pop_at(i))
	return order


func _init(which: int) -> void:
	index = which
	arrange(1)
	match which:
		TEA:
			_block(Vector2(-0.15,-0.17),Vector2(1.9,1.35))
		FERRY:
			landing = Vector2(0,-0.74)
			for bounds: Vector2 in [Vector2(-2.17,-1.39),Vector2(-0.09,1.15),Vector2(2.49,HALF.y)]:
				_block(Vector2(0,(bounds.x+bounds.y)*0.5),Vector2(1.94,bounds.y-bounds.x))
		RAIN:
			_block(Vector2(-1.25,-0.93),Vector2(3.36,0.67),-PI/4)
			_block(Vector2(1.25,1.21),Vector2(3.36,0.67),-PI/4)
			landing = Vector2(-0.58,-0.02)
		STEAM:
			_block(Vector2(0,-0.29),Vector2(1.46,1.28))
		CROSS:
			landing = Vector2(0,0.4)


func arrange(crew: int) -> void:
	match index:
		CARRY:
			if crew == 1:
				pads = [Vector2(-1.62,0.42),Vector2(1.62,0.42)]
			else:
				pads = [Vector2(-2.14,-0.94),Vector2(2.14,-0.94),Vector2(-2.14,1.78),Vector2(2.14,1.78)]
		TEA:
			pads = [Vector2(-1.95,-0.2),Vector2(1.45,1.18),Vector2(-2.23,1.96),Vector2(2.59,-0.91)]
		FERRY:
			pads = [Vector2(-1.76,0.18),Vector2(1.76,0.18),Vector2(-1.76,2.44),Vector2(1.76,2.44)]
		RAIN:
			pads = [Vector2(-1.46,1.55),Vector2(1.46,-1.37),Vector2(-3.62,-0.98),Vector2(3.65,1.38)]
		STEAM:
			pads = [Vector2(-3.25,-0.8),Vector2(-0.96,1.49),Vector2(0.96,1.49),Vector2(3.25,-0.8)]
		CROSS:
			pads = [Vector2(-1.98,0.4),Vector2(1.98,0.4),Vector2(0,-1.46),Vector2(0,2.26)]
	if crew == 1:
		pads.resize(2)


func _block(center: Vector2, size: Vector2, angle := 0.0) -> void:
	blocks.append(Transform2D(angle,center).scaled_local(size))


func spawn(slot: int) -> Vector2:
	return Vector2([-3.24,3.24,-4.26,4.26][slot],2.94)
