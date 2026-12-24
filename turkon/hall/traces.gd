extends Node3D

const STARTS := [Vector3(.49,2.45,.08),Vector3(0.,2.05,.08),Vector3(.54,2.18,.08),Vector3(.75,1.96,.08),Vector3(-.22,1.06,.08)]
const DURATION := 2.42
var pieces: Array[MeshInstance3D]
var shadows: Array[MeshInstance3D]
var age := DURATION
var motif := 0


func _ready() -> void:
	for i in 4:
		for dark in [false,true]:
			var m := MeshInstance3D.new()
			var plane := QuadMesh.new()
			plane.size = Vector2.ONE
			m.mesh = plane
			m.layers=32
			var mat := ShaderMaterial.new()
			mat.shader = preload("traces.gdshader")
			mat.set_shader_parameter("paper",preload("art/fibre.png"))
			mat.set_shader_parameter("shadow",dark)
			m.material_override=mat
			add_child(m)
			if dark:
				shadows.append(m)
			else:
				pieces.append(m)
	visible=false


func release(index: int) -> void:
	motif=index
	age=0.
	visible=true
	for m in pieces+shadows:
		m.material_override.set_shader_parameter("motif",motif)


func _process(delta: float) -> void:
	if not visible:
		return
	age+=delta
	for j in pieces.size():
		var bit := pieces[j]
		var shade := shadows[j]
		var t := clampf((age-j*.087)/DURATION,0.,1.)
		bit.visible = j < [3,2,2,3,1][motif] and t>0.
		shade.visible = bit.visible
		var flight := 1.-pow(1.-minf(1.,t*1.32),3.)
		var side := -1. if motif==4 or j%3==2 or (motif==1 and j==1) else 1.
		var p: Vector3 = STARTS[motif]
		var size: float = [.31,.49,.57,.57,.34][motif]*(1.-j*.119)
		var time := t*TAU+j
		p.x += side*(flight*(1.28+.19*cos(j))+.153*sin(1.54*time))
		p.z += flight*(1.21+j*.206)
		p.y += (.29+j*.16)*sin(t*PI)+.11*sin(1.74*time)
		p.y -= (1.65+j*.18)*t*t
		if motif==4:
			p.y = maxf(.163,1.05+1.37*sin(PI*minf(t*1.65,1.))-t*1.62)
			p.y+=.17*maxf(0.,sin((t-.61)*25.))*smoothstep(.6,.69,t)*(1.-t)
		p.y=maxf(.12,p.y)
		bit.position=p
		bit.scale=Vector3.ONE*size
		bit.rotation=Vector3(.32*sin(time),.74*sin(time*1.56),-side*(time*.71+.52*sin(time*1.72)))
		shade.position=Vector3(p.x+.06,.025,p.z)
		shade.rotation.x=-PI*.5
		shade.scale=Vector3(size*1.2,size*.54,1.)
		var alpha := smoothstep(0.,.068,t)*(1.-smoothstep(.71,1.,t))
		bit.material_override.set_shader_parameter("amount",alpha)
		shade.material_override.set_shader_parameter("amount",alpha/(1.+p.y))
	visible=age<DURATION+.33
