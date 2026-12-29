extends RefCounted
const Room = preload("encounter.gd")
const Foley = preload("../../room_props/foley.gd")
const RATE := 24000
static var bank := {}
var pool := Foley.new()


func setup(root: Node, actors: Array) -> void:
	pool.actors = actors
	pool.setup(root,true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 81263
	for key in ["reed","rattle","glaze","silk"]:
		if not bank.has(key):
			bank[key] = [_bake(key,rng),_bake(key,rng)]
		pool._bank[key] = bank[key]


func _bake(key: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	var length := 0.62 if key == "rattle" else 0.46
	pcm.resize(ceili(RATE*length)*2)
	var body := 0.0
	var air := 0.0
	var pitch := rng.randf_range(0.967,1.03)
	for i in pcm.size()/2:
		var t := float(i)/RATE
		var n := rng.randf_range(-1,1)
		air += (n-air)*0.44
		body += (air-body)*0.069
		var a := TAU*t*pitch
		var y := 0.0
		match key:
			"reed":
				y = (0.55*sin(a*237)+0.29*sin(a*772)+1.15*body)*exp(-22*t)+air*exp(-75*t)
			"glaze":
				y = (0.56*sin(a*624)+0.21*sin(a*1527)+0.11*sin(a*3571))*exp(-12*t)
				y += (0.53*sin(a*169)+1.15*air)*exp(-51*t)
			"rattle":
				var friction := 0.38+0.51*pow(cos(a*(3.9+3.6*t)),6)
				y = (body*1.58+air*0.45+0.19*sin(a*(228-108*t)))*friction*sin(PI*t/length)
			"silk":
				y = (air+body)*exp(-pow(10*(t-0.17),2))*(0.43+0.22*sin(a*24))
				y += 0.27*sin(a*(434+1377*t))*exp(-17*t)
		var fade := smoothstep(0,0.002,t)*(1.0-smoothstep(length-0.04,length,t))
		pcm.encode_s16(i*2,roundi(tanh(y)*30000*fade))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = RATE
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = pcm
	return wav


func present(w: Room) -> void:
	pool.frame(w.battle)
	for f in w.fighters:
		pool.foot(f.global_position,f.last_motion.length(),f.slot,"")
	for e in w.events:
		match e.kind:
			&"pan": pool.play("reed",e.at,-10.0 if e.down else -15.0,0.94 if e.down else 1.16)
			&"level": pool.play("glaze",e.at,-6.0,0.86)
			&"claimed": pool.play("reed",e.at,-6.0,1.28)
	if w.age == 20:
		pool.play("rattle",Room.point(Room.Layout.RACK),-6.5)
	if w.age == Room.DELIVERY:
		pool.play("reed",Room.point(w.layout.landing),-3.5,0.69)
	if w.taken == 11:
		pool.play("silk",Room.point(w.layout.landing),-5.5)
