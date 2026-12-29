extends RefCounted
const W = preload("service.gd")
const SlotSound = preload("../food_slots/sound.gd")
const RATE := 24000
const LENGTH := {"roller":0.47,"dock":0.32,"slip":0.46,"piston":0.4,"receipt":0.56}
static var samples := {}
var pool := SlotSound.Foley.new()


func setup(parent: Node, actors: Array) -> void:
	pool.actors = actors
	pool.setup(parent,false)
	var r := RandomNumberGenerator.new()
	r.seed = 20783
	var slots := SlotSound.new()
	for key in ["latch","bell","glass"]:
		if not samples.has(key):
			samples[key] = [slots._pcm(key,r),slots._pcm(key,r)]
		pool._bank[key] = samples[key]
	for key in LENGTH:
		if not samples.has(key):
			samples[key] = [_make(key,r),_make(key,r)]
		pool._bank[key] = samples[key]


func _make(key: String,r: RandomNumberGenerator) -> AudioStreamWAV:
	var length: float = LENGTH[key]
	var bytes := PackedByteArray()
	var count := roundi(length*RATE)
	bytes.resize(count*2)
	var low := 0.0
	var soft := 0.0
	var variant := r.randf_range(0.974,1.028)
	for i in count:
		var t := i/float(RATE)
		var n := r.randf_range(-1,1)
		soft += (n-soft)*0.32
		low += (soft-low)*0.068
		var grit := soft-low
		var a := t*TAU*variant
		var y := 0.0
		match key:
			"roller":
				var k := fmod(t,0.0667)
				y = (0.52*grit+0.28*sin(a*226)+0.14*sin(a*627))*exp(-78*k)
				y += 0.19*sin(a*96+0.47*sin(a*11))+0.8*low
			"dock":
				y = (0.73*sin(a*137)+0.56*sin(a*309)+1.65*soft)*exp(-28*t)
				y += (0.3*sin(a*1043)+0.14*sin(a*2112))*exp(-17*t)
				y += 0.81*grit*exp(-32*absf(t-0.089))
			"slip":
				var spool := fmod(t,0.029+0.0007*sin(47*t))
				y = (0.43*sin(a*346)+0.61*grit)*exp(-82*spool)*exp(-4*t)
				y += (0.6*n+grit)*exp(-24*absf(t-0.283))*(0.68+0.32*sin(77*a))
			"piston":
				y = (2.6*low+0.37*grit)*exp(-23*absf(t-0.07))
				y += (0.54*sin(TAU*(240*t-253*t*t))+0.23*sin(a*118))*exp(-7.6*t)
				y += (1.1*soft+0.46*sin(a*87))*exp(-41*absf(t-0.115))
			"receipt":
				y = (0.32*sin(a*746)+0.17*sin(a*1833)+0.085*sin(a*3022))*exp(-8.3*t)
				y += (0.52*sin(a*197)+0.65*grit)*exp(-28*t)
		var edge := smoothstep(0,0.002,t)*(1.0-smoothstep(length-0.045,length,t))
		bytes.encode_s16(i*2,roundi(tanh(y)*edge*30100))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	return wav


func present(w: W) -> void:
	pool.frame(w.battle)
	for e in w.events:
		match e.kind:
			&"ring": pool.play("bell",e.at,-5.5,1.07)
			&"clutch":
				pool.play("piston",e.at,-4.5,0.74)
				pool.play("roller",W.point(w.direction*W.HALF,0),-10.0,0.63)
			&"reverse":
				pool.play("latch",W.point(-w.direction*W.HALF,0),-2.8,0.83)
				pool.play("dock",e.at,-7.5,0.73)
			&"feed": pool.play("latch",e.at,-6.0)
			&"push": pool.play("dock",e.at,-2.8)
			&"rim": pool.play("dock",e.at,-8.0,0.72)
			&"served": pool.play("receipt",e.at,-1.8)
			&"wrong": pool.play("latch",e.at,-3.0,0.63)
			&"reject":
				pool.play("piston",e.at,-1.8)
				pool.play("slip",e.at,-4.4)
			&"again": pool.play("roller",e.at,-10.5,1.35)
			&"miss": pool.play("latch",e.at,-7.0,0.8)
			&"result": pool.play("slip",e.at,-4.0)
			&"claimed": pool.play("bell",e.at,-4.0,1.27)
	if w.phase == W.RUN and w.braking == 0 and w.age%24 == 2:
		pool.play("roller",W.point(0,0),-18.0)
	if w.phase == W.RESULT and w.tier() > 0 and w.age == 37:
		pool.play("glass",W.point(0,W.PAD),-4.0,0.96)
