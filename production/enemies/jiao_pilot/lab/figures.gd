extends Control
# Brush numerals are painted in screen space from confirmed Damage facts.
var camera:Camera3D
var marks:Array=[]
var mixed_view := false
const STROKES={"3":[[0,1],[3,0],[5,2],[2,4],[5,5],[4,7],[1,8],[0,7]],"4":[[4,8],[4,0],[0,5],[5,5]],"7":[[0,0],[5,0],[2,8]],"8":[[2,4],[0,2],[1,0],[4,0],[5,2],[2,4],[0,6],[1,8],[4,8],[5,6],[2,4]],"9":[[5,3],[3,4],[0,3],[0,1],[2,0],[4,0],[5,2],[4,6],[1,8]],"2":[[0,2],[1,0],[4,0],[5,2],[4,4],[0,8],[5,8]],"0":[[1,0],[4,0],[5,2],[4,7],[1,8],[0,6],[1,0]],"1":[[0,2],[3,0],[2,8]],"5":[[5,0],[1,0],[0,4],[4,3],[5,5],[3,8],[0,7]],"6":[[5,0],[2,1],[0,5],[1,8],[4,7],[5,4],[2,4],[0,5]]}
func stamp(point:Vector3, amount:int, heavy:bool, incoming:=false):
	var previous_lane:=-1
	for mark in marks:
		if mark.point.distance_to(point)<.75:
			mark.fading=true
			previous_lane=mark.lane
	var lane:=(previous_lane+1)%3
	marks.append({"point":point,"text":str(amount),"age":0,"heavy":heavy,"lane":lane,"fading":false,"opacity":1.,"incoming":incoming})
func accumulate(key: String, point: Vector3, total: int) -> void:
	for mark in marks:
		if mark.get("key") == key:
			mark.age = 0
			mark.text = str(total)
			mark.fading = false
			mark.opacity = 1.
			return
	marks.append({"key":key,"point":point,"text":str(total),"age":0,"heavy":false,"lane":0,"fading":false,"opacity":1.})
func _physics_process(_dt):
	for i in range(marks.size()-1,-1,-1):
		marks[i].age+=1
		if marks[i].fading:marks[i].opacity=maxf(0.,marks[i].opacity-.10)
		if marks[i].age>31: marks.remove_at(i)
	queue_redraw()
func _draw():
	if not camera: return
	var occupied: Array[Rect2]=[]
	for mark in marks:
		var u:float=mark.age/31.
		var start:=camera.unproject_position(mark.point)+Vector2(8+float([0,28,-24][mark.lane]),-20-21*(1.-pow(1.-u,2)))
		var alpha:float=(1.-u*u)*mark.opacity
		var scale_px:=2.2 if bool(mark.heavy) else 1.75
		if mark.has("key"):
			scale_px = minf(2.9,1.55+log(1.+float(mark.text))*.32)
			start = camera.unproject_position(mark.point)+Vector2(12.,-35.)
		var ink := Color(.28,.16,.10,alpha)
		if mixed_view:
			var incoming: bool = mark.get("incoming",false)
			var width := 7.*scale_px*str(mark.text).length()
			if incoming:
				ink = Color(.76,.115,.07,alpha)
				start.x=camera.unproject_position(mark.point).x-width-26.
				start.y-=18.
			elif not mark.has("key"):
				start.x = camera.unproject_position(mark.point).x+22.
				start.y-=13.
			# Reserve a lane for the life of a mark, so fading numbers don't make others jump.
			if not mark.has("offset_y"):
				var box := Rect2(start-Vector2(3,3),Vector2(width+6,scale_px*8.+6.))
				var shift := 0.
				while shift > -84. and occupied.any(func(rect):return rect.intersects(box)):
					shift -= 24.
					box.position.y -= 24.
				mark.offset_y = shift
			start.y+=mark.offset_y
			occupied.append(Rect2(start-Vector2(3,3),Vector2(width+6,scale_px*8.+6.)))
		for letter in str(mark.text):
			var line:=PackedVector2Array()
			for xy in STROKES.get(letter,[]): line.append(start+Vector2(xy[0],xy[1])*scale_px)
			if line.size()>1:
				draw_polyline(line,Color(.95,.87,.70,alpha),4.6,true)
				draw_polyline(line,ink,2.25,true)
			start.x+=7.*scale_px
