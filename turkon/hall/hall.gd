extends Node3D

enum Mode { WALK, APPROACH, WATCH, TURN, WITHDRAW }
const NAMES := ["灶间大厅", "战斗测试房", "图鉴画展", "启程之庭", "行商铺"]
const DIRECTIONS := [Vector2.ZERO, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
const Sets = preload("sets.gd")
const SIZE := Vector2(2.56, 3.4)
const CENTER := Vector3(0, 1.7, .012)
const EYE := Vector3(0, 1.7, 4.23)

var stages := Sets.new()
var hero := preload("walker.gd").new()
var traces := preload("traces.gd").new()
var cam := Camera3D.new()
var effect := ShaderMaterial.new()
var prompt := Label.new()
var caption := Label.new()
var hint := Label.new()
var rustle := AudioStreamPlayer.new()
var note := AudioStreamPlayer.new()
var mode := Mode.WALK
var room := 0
var preview := 0
var next_room := 0
var focus := 0.0
var turn := 0.0
var from_turn := 0.0
var goal := 1.0
var age := 0.0
var naming := -1.0
var axis := Vector2.ZERO
var pressed := false
var dragging := false
var origin := Vector2.ZERO
var revert := false
var hold := 0.0
var landed := false
var repeated := false
var beat := .69
var idle := 0.0
var guide := .64
var painted := Vector2i(-1,-1)


func _ready() -> void:
	add_child(stages)
	add_child(hero)
	hero.position = Vector3(-.32,.01,5.08)
	add_child(cam)
	add_child(traces)
	cam.make_current()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43,-38,0)
	sun.light_energy = .89
	sun.light_color = Color("fff0d4")
	add_child(sun)
	cam.environment = Environment.new()
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color("ffefd6")
	cam.environment.ambient_light_energy = .74
	effect.shader = preload("scroll.gdshader")
	effect.set_shader_parameter("grain", Sets.FIBRE)
	stages.panel(Sets.SHARED, CENTER, SIZE, effect)
	set_room(0)
	setup_titles()
	add_child(rustle)
	add_child(note)
	rustle.stream = preload("art/fold.wav")
	note.stream = preload("art/rest.wav")
	note.volume_db = -11
	compose(0.)


func set_room(index: int) -> void:
	room = index
	cam.cull_mask = Sets.HALL | Sets.SHARED | (1 << room)


func in_range() -> bool:
	return absf(hero.position.x) < 1.28 and hero.position.z <= 3.38


func setup_titles() -> void:
	var overlay := CanvasLayer.new()
	add_child(overlay)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["STXingkai","KaiTi","STKaiti","Microsoft YaHei","Noto Serif CJK SC"])
	for label in [prompt,caption,hint]:
		overlay.add_child(label)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font",font)
		label.add_theme_font_size_override("font_size",44 if label == caption else (26 if label == prompt else 19))
		label.add_theme_color_override("font_color",Color("fff6da"))
		label.add_theme_color_override("font_outline_color",Color("282322cc"))
		label.add_theme_color_override("font_shadow_color",Color("1a1716cf"))
		label.add_theme_constant_override("outline_size",4)
		label.add_theme_constant_override("shadow_offset_y",2)
		label.size = Vector2(420,68)
		label.visible = false
	prompt.text = "F  观画"


func input_axis(key: int) -> Vector2:
	match key:
		KEY_LEFT,KEY_A: return Vector2.LEFT
		KEY_RIGHT,KEY_D: return Vector2.RIGHT
		KEY_UP,KEY_W: return Vector2.UP
		KEY_DOWN,KEY_S: return Vector2.DOWN
	return Vector2.ZERO


func cardinal(v: Vector2) -> Vector2:
	return Vector2(signf(v.x),0) if absf(v.x)>absf(v.y) else Vector2(0,signf(v.y))


func paper_uv(p: Vector2) -> Vector2:
	var corner := cam.unproject_position(CENTER+Vector3(-SIZE.x*.5,SIZE.y*.5,0))
	return (p-corner)/(get_viewport().get_visible_rect().size-2.*corner)-Vector2(.5,.5)


func pointer_dir(uv: Vector2) -> Vector2:
	var dist := maxf(absf(uv.x),absf(uv.y))
	return cardinal(uv) if dist>=.37 and dist<=.5 else Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.keycode
		if key == KEY_ESCAPE:
			cancel()
		elif key in [KEY_F,KEY_ENTER]:
			if mode == Mode.WALK and in_range():
				naming = -1.
				preview = room
				mode = Mode.APPROACH
			elif mode == Mode.WATCH:
				leave(true)
		elif mode == Mode.WATCH:
			if key == KEY_HOME and preview!=0:
				start_turn(DIRECTIONS[preview],false)
			elif input_axis(key) != Vector2.ZERO:
				start_turn(input_axis(key),false)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			cancel()
		elif event.button_index == MOUSE_BUTTON_LEFT and (mode == Mode.WATCH or dragging):
			var uv := paper_uv(event.position)
			var inside := maxf(absf(uv.x),absf(uv.y)) <= .5
			if event.pressed and inside:
				pressed = true
				origin = uv
			elif not event.pressed and pressed:
				pressed = false
				if dragging:
					settle(turn>=.36)
				elif inside and pointer_dir(uv)!=Vector2.ZERO:
					start_turn(pointer_dir(uv),false)
				elif inside:
					leave(true)
	elif event is InputEventMouseMotion and pressed:
		var motion := paper_uv(event.position)-origin
		if mode==Mode.WATCH and motion.length()>.017:
			start_turn(cardinal(motion),true)
		if dragging:
			turn = clampf(motion.dot(axis)/.68,0.,1.)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		pressed = false
		if dragging:
			settle(false)


func cancel() -> void:
	pressed = false
	if mode == Mode.TURN:
		settle(false)
	elif mode == Mode.WATCH and preview != room:
		start_turn(-axis,false)
		next_room = room
		revert = true
	elif mode == Mode.APPROACH or mode == Mode.WATCH:
		leave(false)


func start_turn(dir: Vector2, drag: bool) -> void:
	axis = dir
	var index := DIRECTIONS.find(dir)
	next_room = 0 if index == preview else index
	mode = Mode.TURN
	settle(true)
	dragging = drag
	pressed = drag
	rustle.play()


func settle(accept: bool) -> void:
	goal = 1. if accept else 0.
	from_turn = turn
	age = 0.
	dragging = false
	if not accept:
		revert = false


func advance(delta: float) -> void:
	if dragging:
		return
	age += delta
	var duration := .493 * maxf(.27,absf(goal-from_turn))
	turn = lerpf(from_turn,goal,smoothstep(0.,duration,age))
	if age < duration:
		return
	if goal > .5:
		preview = next_room
		note.pitch_scale = [1.,.75,1.25,1.5,1.125][preview]
		note.play()
	turn = 0.
	mode = Mode.WATCH
	if revert:
		revert = false
		leave(false)


func leave(commit: bool) -> void:
	pressed = false
	landed = commit and preview!=room
	if landed:
		set_room(preview)
		traces.release(room)
		beat = .29 if repeated else .69
		repeated = true
		hold = beat
	mode = Mode.WITHDRAW


func walk(delta: float) -> void:
	var v := Vector2.ZERO
	for key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP]:
		if Input.is_key_pressed(key):
			v += input_axis(key)
	var pos := hero.position + Vector3(v.x,0,v.y).limit_length()*minf(delta,.045)*3.2
	pos.z = clampf(pos.z,1.63,6.21)
	if pos.z < 5.36 and absf(hero.position.x)>1.24:
		pos.z = hero.position.z
	var lane := 1.24 if pos.z<5.36 else 3.99
	pos.x = clampf(pos.x,-lane,lane)
	hero.position = pos
	if v.length()>.1:
		hero.rotation.y = rotate_toward(hero.rotation.y,atan2(v.x,v.y),delta*11.)


func _process(delta: float) -> void:
	var previous := hero.position
	match mode:
		Mode.WALK:
			walk(delta)
		Mode.APPROACH:
			focus = minf(1.,focus+delta/1.12)
			if focus >= 1.:
				mode = Mode.WATCH
		Mode.TURN:
			advance(delta)
		Mode.WITHDRAW:
			if hold>0.:
				hold = maxf(0.,hold-delta)
			else:
				focus = maxf(0.,focus-delta/1.87)
				if landed and focus<.41:
					naming = 0.
					landed = false
				if focus <= 0.:
					mode = Mode.WALK
	if mode != Mode.WALK:
		hero.rotation.y = rotate_toward(hero.rotation.y,PI,delta*11.)
	hero.pose(delta,hero.position.distance_to(previous),smoothstep(.34,.62,focus))
	idle = idle+delta if mode==Mode.WATCH and not pressed else 0.
	compose(delta)
	titles(delta)


func titles(delta: float) -> void:
	var screen := get_viewport().get_visible_rect().size
	if naming>=0.:
		naming+=delta
		var fade := smoothstep(.08,.66,naming)*(1.-smoothstep(1.55,2.28,naming))
		caption.text=NAMES[room]
		caption.position=Vector2((screen.x-caption.size.x)*.5,screen.y*.074-9.*fade)
		caption.modulate.a=fade
		if naming>2.28:
			naming=-1.
	caption.visible=naming>=0. and caption.modulate.a>.001
	prompt.visible=mode==Mode.WALK and in_range() and naming<0.
	if prompt.visible:
		prompt.position=cam.unproject_position(Vector3(0,1.52,.21))-prompt.size*.5
	hint.visible = idle>.75 and preview!=room
	if hint.visible:
		hint.text = "F  入画"
		hint.modulate.a = .88*smoothstep(.75,1.16,idle)
		hint.position = Vector2((screen.x-hint.size.x)*.5,screen.y*.872-hint.size.y*.5)


func compose(delta: float) -> void:
	var t := smoothstep(0.,1.,focus)
	var p := hero.position
	var follow := Vector3(p.x*.73+.46,2.82,p.z+4.85)
	var aim := Vector3(p.x*.55,1.23,p.z-2.51)
	# Keep the closest edge of each side set outside wide frames while changing rooms.
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var half_height := (EYE.z-CENTER.z)*tan(deg_to_rad(22.5))
	var depth := (EYE.z-CENTER.z)*pow(minf(1.,(16./9.)/aspect),1.38)
	var eye := CENTER + Vector3.BACK*maxf(1.7,depth)
	cam.position=follow.lerp(eye,t)
	cam.look_at(aim.lerp(CENTER,t))
	cam.fov=lerpf(43.5,rad_to_deg(2.*atan(half_height/(eye.z-CENTER.z))),t)
	stages.shadow.position=Vector3(p.x,.023,p.z)
	stages.shadow.visible=focus<.51
	var pair:=Vector2i(preview,next_room)
	if painted!=pair:
		painted=pair
		effect.set_shader_parameter("face_a",Sets.PRINTS[preview])
		effect.set_shader_parameter("face_b",Sets.PRINTS[next_room])
	var attract := 0.
	if mode==Mode.WALK and naming<0.:
		attract = 1. if in_range() else (.42 if repeated else .77)
	guide = move_toward(guide,attract,delta*3.4)
	effect.set_shader_parameter("guide",guide)
	effect.set_shader_parameter("turn",turn)
	effect.set_shader_parameter("dir",axis)
	effect.set_shader_parameter("tips",float(mode==Mode.WATCH))
	effect.set_shader_parameter("pulse",sin(PI*hold/beat))
	if mode==Mode.WATCH:
		var hover := pointer_dir(paper_uv(get_viewport().get_mouse_position()))
		if hover == Vector2.ZERO and idle>1.15 and preview==room:
			var index := int((idle-1.15)*3.)%12
			if index<4:
				hover = DIRECTIONS[index+1]
		effect.set_shader_parameter("hover",hover)
