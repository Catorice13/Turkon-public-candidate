extends Node3D
## Shared geometry for both enemy corn and 抱玉褶. Distances in metres, time in seconds.
const RANGE := 3.0
const FAN_ANGLE := 2.0
static func axes(forward: Vector3, count: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in count:
		out.append(forward.rotated(Vector3.UP, -FAN_ANGLE * .5 + FAN_ANGLE * i / float(count-1)).normalized())
	return out
