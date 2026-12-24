extends Node3D
## The stream and contact crown consume the same endpoint as the combat query.
const PAINT = preload("res://milk/liquid.gdshader")
const SIDES := 14
const RINGS := 25
const CROWN_STEPS := 48
var stream := MeshInstance3D.new()
var crown := MeshInstance3D.new()
var jet_mesh := ImmediateMesh.new()
var crown_mesh := ImmediateMesh.new()
var jet_paint := ShaderMaterial.new()
var crown_paint := ShaderMaterial.new()
var droplets: MultiMeshInstance3D
var bead_life: Array[Dictionary] = []
var age := 0.
var contact_age := 0.
var last_key := ""
var beat := 0.
var rng := RandomNumberGenerator.new()
var friendly_stream := false
var mixed_view := false:
	set(value):
		if mixed_view == value: return
		mixed_view = value
		jet_paint.set_shader_parameter("mixed_view", value)
		crown_paint.set_shader_parameter("mixed_view", value)

func configure(friendly: bool, seed_value: int) -> void:
	friendly_stream = friendly
	rng.seed = seed_value
	for item in [[stream,jet_mesh,jet_paint,false],[crown,crown_mesh,crown_paint,true]]:
		var node: MeshInstance3D = item[0]
		var paint: ShaderMaterial = item[2]
		paint.shader = PAINT
		paint.set_shader_parameter("friendly",friendly)
		paint.set_shader_parameter("film",item[3])
		node.mesh = item[1]
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	droplets = MultiMeshInstance3D.new()
	droplets.multimesh = MultiMesh.new()
	droplets.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var sphere := SphereMesh.new()
	sphere.radius = 1.
	sphere.height = 2.
	sphere.radial_segments = 7
	sphere.rings = 4
	droplets.multimesh.mesh = sphere
	droplets.multimesh.instance_count = 36
	droplets.multimesh.visible_instance_count = 0
	droplets.custom_aabb = AABB(Vector3.ONE*-38.,Vector3.ONE*76.)
	droplets.material_override = crown_paint
	droplets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(droplets)

func paint(dt: float, root: Vector3, nozzle: Vector3, axis: Vector3, length: float, width: float, contact: Dictionary) -> void:
	age += dt
	jet_paint.set_shader_parameter("clock_s",age)
	crown_paint.set_shader_parameter("clock_s",age)
	jet_mesh.clear_surfaces()
	crown_mesh.clear_surfaces()
	if length < .022: return
	var lateral := Vector3.UP.cross(axis)
	jet_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for j in RINGS:
		for i in SIDES+1:
			var ring_index := i if j % 2 == 0 else SIDES-i
			var rows := [j,j+1]
			if i == 0 and j > 0: rows.push_front(j)
			if i == SIDES and j+1 < RINGS: rows.append(j+1)
			for row in rows:
				var u := float(row)/RINGS
				var angle := TAU*float(ring_index)/SIDES
				var normal := lateral*cos(angle)+Vector3.UP*sin(angle)
				var along := u*length
				var point := root+axis*along
				var throat := 1.-smoothstep(0.,.62,along)
				point += (nozzle-root)*throat
				if not contact.is_empty():
					point.y += (float(contact.point.y)-root.y)*smoothstep(maxf(0.,length-.62),length,along)
				var speed_ripple := sin(along*8.-age*33.+angle*3.)*.022+sin(along*27.-age*49.+angle*2.)*.012
				var radius := width*.5*(1.+speed_ripple)*lerpf(.26,1.,smoothstep(.02,.56,along))
				if contact.is_empty(): radius *= lerpf(1.,.12,smoothstep(.91,1.,u))
				jet_mesh.surface_set_normal(normal)
				jet_mesh.surface_set_uv(Vector2(along,angle/TAU))
				jet_mesh.surface_add_vertex(point+normal*radius)
	jet_mesh.surface_end()
	var key := str(contact.get("key",""))
	if key.is_empty():
		last_key = ""
	else:
		var wall: bool = contact.wall
		var normal: Vector3 = contact.normal
		var at: Vector3 = contact.point
		# Keep a point-blank splash from swallowing the traveler's silhouette.
		var splash := width
		if mixed_view and friendly_stream and not wall:
			splash *= lerpf(.48,1.,smoothstep(.10,.92,length))
		var changed := last_key != key
		if changed:
			contact_age = 0.
			beat = .095
			spawn_beads(at,normal,wall,12,splash)
		contact_age += dt
		beat -= dt
		if beat <= 0.:
			spawn_beads(at,normal,wall,2,splash)
			beat = rng.randf_range(.060,.092)
		last_key = key
		paint_crown(at,normal,wall,splash)
	move_beads(dt)

func paint_crown(at: Vector3, normal: Vector3, wall: bool, width: float) -> void:
	var side := Vector3.UP.cross(normal).normalized()
	if side == Vector3.ZERO: side = Vector3.RIGHT
	var up := normal.cross(side).normalized()
	var bloom := smoothstep(0.,.10,contact_age)*exp(-maxf(0.,contact_age-.095)*11.)
	var spread := width*(.64 + 1.02*bloom) * (1. if wall else .76)
	var cross_sections: Array[PackedVector3Array] = []
	for i in CROWN_STEPS+1:
		var u := float(i)/CROWN_STEPS
		var angle := u*TAU if wall else lerpf(-.20,PI+.20,u)
		var radial := side*cos(angle)+up*sin(angle)
		var ripple := .52*sin(angle*7.+age*15.)+.30*sin(angle*11.-age*12.)+.18*sin(angle*3.+.9)
		var peak := pow(clampf(.55+ripple*.66,0.,1.),3.)
		var tears := smoothstep(.64,.92,sin(angle*11.+age*18.)*.5+.5)*smoothstep(.10,.32,contact_age)
		var rim := spread*(.88+.36*peak-.32*tears)
		var depth := width*(.13+.45*peak+.36*bloom)
		var origin := at + normal*.018
		var inner := origin + radial*width*.22 + normal*width*.10
		var belly := origin + radial*lerpf(width*.22,rim,.68) + normal*(depth*.28)
		var outer := origin + radial*rim + normal*depth
		var lip := outer - radial*width*.035 + normal*width*.025
		cross_sections.append(PackedVector3Array([inner,belly,outer,lip,inner+normal*width*.023]))
	for row in 4:
		crown_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in cross_sections.size():
			var u := float(i)/CROWN_STEPS
			var angle := u*TAU if wall else lerpf(-.20,PI+.20,u)
			var radial := side*cos(angle)+up*sin(angle)
			for col in [row,row+1]:
				var contour := (normal+radial*lerpf(-.14,.76,float(col)/4.)).normalized()
				crown_mesh.surface_set_normal(contour)
				crown_mesh.surface_set_uv(Vector2(u*.26,float(col)/4.))
				crown_mesh.surface_add_vertex(cross_sections[i][col])
		crown_mesh.surface_end()

func spawn_beads(at: Vector3, normal: Vector3, wall: bool, count: int, width: float) -> void:
	var side := Vector3.UP.cross(normal).normalized()
	if side == Vector3.ZERO: side = Vector3.RIGHT
	var up := normal.cross(side)
	for i in count:
		if bead_life.size() >= 36: break
		var angle := rng.randf_range(0.,TAU if wall else PI)
		var radial := side*cos(angle)+up*sin(angle)
		var velocity := radial*rng.randf_range(.65,2.2)+normal*rng.randf_range(.26,1.08)
		bead_life.append({"p":at+radial*width*rng.randf_range(.4,.72)+normal*.046,"v":velocity,
			"left":rng.randf_range(.17,.39),"size":width*rng.randf_range(.041,.104)})

func move_beads(dt: float) -> void:
	for i in range(bead_life.size()-1,-1,-1):
		var bead := bead_life[i]
		bead.left -= dt
		if bead.left <= 0.:
			bead_life.remove_at(i)
			continue
		bead.p += bead.v*dt
		bead.v += Vector3.DOWN*6.0*dt
	droplets.multimesh.visible_instance_count = bead_life.size()
	for i in bead_life.size():
		var bead := bead_life[i]
		var size: float = bead.size*smoothstep(0.,.075,bead.left)
		droplets.multimesh.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(size,size*1.12,size)),bead.p))
