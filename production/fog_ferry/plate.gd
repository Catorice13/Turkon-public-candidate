extends RefCounted
## A short, seekable 60 Hz plate. Only JPEG decoding runs on worker threads.
const Take = preload("take.gd")
const COMPOSITE = preload("composite.gdshader")
const AHEAD := 5
var file: FileAccess
var offsets := PackedInt64Array()
var sizes := PackedInt32Array()
var queue := {}
var frame := -1
var decoded := 0
var material := ShaderMaterial.new()
var sun := DirectionalLight3D.new()
var texture: ImageTexture


class Request:
	var job: int
	var data: PackedByteArray
	var image := Image.new()
	var result := ERR_BUSY

	func decode() -> void:
		result=image.load_jpg_from_buffer(data)
		if result==OK:
			image.convert(Image.FORMAT_RGBA8)


func open() -> bool:
	file=FileAccess.open(Take.OUT+"canal.pack",FileAccess.READ)
	if not file or file.get_32()!=Take.FRAMES:
		return false
	var end := file.get_length()
	for i in Take.FRAMES:
		var n := file.get_32()
		if n<16 or n>8000000 or file.get_position()+n>end:
			return false
		offsets.append(file.get_position())
		sizes.append(n)
		file.seek(file.get_position()+n)
	return file.get_position()==end


func _request(i: int) -> void:
	if queue.has(i):
		return
	var item := Request.new()
	file.seek(offsets[i])
	item.data=file.get_buffer(sizes[i])
	queue[i]=item
	item.job=WorkerThreadPool.add_task(item.decode,false,"Fog ferry plate")


func _finish(i: int) -> Request:
	var item: Request=queue[i]
	WorkerThreadPool.wait_for_task_completion(item.job)
	queue.erase(i)
	return item


func close() -> void:
	for i: int in queue.keys():
		_finish(i)
	file.close()


func mount(window: Window,stage: Take) -> void:
	var viewport := SubViewport.new()
	viewport.transparent_bg=true
	viewport.msaa_3d=window.msaa_3d
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	window.add_child(viewport)
	viewport.add_child(stage)
	var output := TextureRect.new()
	output.texture=viewport.get_texture()
	output.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	material.shader=COMPOSITE
	output.material=material
	window.add_child(output)
	var fit := func() -> void:
		var available := window.get_visible_rect().size
		var size := Vector2(16,9)*minf(available.x/16.,available.y/9.)
		output.position=(available-size)*.5
		output.size=size
		viewport.size=Vector2i(size.round()).max(Vector2i.ONE)
	window.size_changed.connect(fit)
	fit.call()


func install(stage: Take) -> void:
	# No scenery, secondary reflection viewport, fog or shadow geometry in this mode.
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b1c8d1")
	env.ambient_light_energy=.57
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.12
	env.adjustment_enabled=true
	env.adjustment_saturation=1.18
	env.adjustment_contrast=1.06
	world.environment=env
	stage.add_child(world)
	sun.basis=Basis.looking_at(Vector3(-.47,-.52,.71).normalized())
	sun.light_color=Color("ffe0ba")
	stage.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.basis=Basis.looking_at(Vector3(-.3,-.75,-.84).normalized())
	fill.light_energy=.55
	fill.light_color=Color("cfe2ee")
	stage.add_child(fill)


func show_frame(t: float,eye: Camera3D,_hub: Vector3,x: float,_back: bool) -> void:
	var next := clampi(roundi(t*Take.RATE),0,Take.FRAMES-1)
	if frame!=next:
		for i: int in queue.keys():
			if i<next or i>=next+AHEAD:
				_finish(i)
		for i in range(next,mini(next+AHEAD,Take.FRAMES)):
			_request(i)
		var item := _finish(next)
		if item.result!=OK:
			printerr("Damaged frame ",next)
			eye.get_tree().quit(2)
			return
		if texture==null:
			texture=ImageTexture.create_from_image(item.image)
			material.set_shader_parameter("plate",texture)
		else:
			texture.update(item.image)
		frame=next
		decoded+=1
	sun.light_energy=lerpf(.33,2.8 if t<11 else .84,smoothstep(3.,7.4,absf(x)))
	# Project the near pier into screen space. The live rig cannot draw through it.
	var w := eye.get_viewport().get_visible_rect().size.x
	var edge := Vector2(2.,-1.)
	for side: float in [-1,1]:
		for z: float in [4.70,8.94]:
			var u := eye.unproject_position(Vector3(side*Take.Scenery.PIER,0,z)).x/w
			edge.x=minf(edge.x,u)
			edge.y=maxf(edge.y,u)
	material.set_shader_parameter("pier",edge)
