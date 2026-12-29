extends RefCounted
## Original mechanical Foley, sampled once per session. No sequencer or music.
const Room = preload("encounter.gd")
const M = Room.M
const Foley = preload("../../room_props/foley.gd")
const RATE := 24000
const TIMES := {"coin":0.29,"spring":0.23,"wheel":0.31,"glass":0.42,"latch":0.26,
	"ice":0.45,"fizz":0.38,"silk":0.52,"boom":0.66,"bell":0.67}
static var _bank := {}
var pool := Foley.new()


func setup(parent: Node,actors: Array) -> void:
	pool.actors = actors
	pool.setup(parent,false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31349
	for key in TIMES:
		if not _bank.has(key):
			_bank[key] = [_pcm(key,rng),_pcm(key,rng)]
		pool._bank[key] = _bank[key]


func _cabinet_knock(t: float, tone: float) -> float:
	if t <= 0.0:
		return 0.0
	var a := TAU*tone
	var body := sin(a*(91*t+0.68*(1.0-exp(-42*t))))
	return (body+0.42*sin(a*153*t))*smoothstep(0.0,0.004,t)*exp(-17*t)


func _pcm(key: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var data := PackedByteArray()
	var length: float = TIMES[key]
	var samples := ceili(length*RATE)
	data.resize(samples*2)
	var bass := 0.0
	var mid := 0.0
	var low := 0.0
	var tone := rng.randf_range(0.978,1.018)
	for i in samples:
		var t := float(i)/RATE
		var n := rng.randf_range(-1,1)
		bass += (n-bass)*0.024
		mid += (n-mid)*0.29
		low += (mid-low)*0.114
		var air := mid-low
		var y := 0.0
		var u := t*TAU*tone
		match key:
			"coin","ice":
				var k := t if t < 0.077 else t-0.077
				var a := TAU*k*tone*(1.0 if t < 0.077 else 0.79)
				if key == "ice":
					a *= 0.64
					y += 0.25*sin(TAU*(375*t+1588*t*t))*exp(-12*t)
				y += (0.42*sin(a*2273)+0.24*sin(a*3919)+0.24*sin(a*945))*exp(-32*k)+1.38*air*exp(-117*k)
			"wheel":
				var k := fmod(t,0.052)
				y = (0.42*air+0.22*sin(451*u))*exp(-83*k)+0.38*low+0.083*sin(112*u+0.86*sin(9*u))
			"spring","latch":
				var k := t if t < 0.083 else t-0.083
				y = (0.57*sin(733*k)+1.2*mid)*exp(-49*k)
				if key == "spring":
					y += (0.19*sin(u*(721-1341*t))+0.34*air)*exp(-8*t)
			"glass","bell":
				var a := u*(1.0 if key == "glass" else 0.78)
				var decay := 9.3 if key == "glass" else 6.1
				y = (0.41*sin(a*843)+0.23*sin(a*2046)+0.12*sin(a*3268))*exp(-decay*t)
				y += (0.56*sin(177*u)+1.32*air)*exp(-55*t)
				if key == "glass":
					# Only the stop's cabinet resonance gets early reflections; keep the glass attack crisp.
					y += 0.18*_cabinet_knock(t,tone)+0.078*_cabinet_knock(t-0.032,tone)
					y += 0.054*_cabinet_knock(t-0.047,tone)+0.036*_cabinet_knock(t-0.075,tone)
					y += (0.036*sin(a*3268)+0.09*sin(a*4673)+0.055*sin(a*6821))*exp(-18*t)
			"fizz":
				y = (0.51*air+0.16*n)*(0.85+0.54*sin(28*u))+0.19*sin(u*(1060+140*t))*exp(-23*t)
			"silk":
				y = (1.11*low+0.61*air)*exp(-pow((t-0.16)*10,2.0))+(1.7*mid+0.61*sin(116*u))*exp(-22*t)
			"boom":
				y = (0.92*sin(TAU*(48*t-1.76*exp(-45*t)))+3.68*bass)*exp(-7*t)+1.38*air*exp(-17*t)
		var fade := smoothstep(0,0.0015,t)*(1.0-smoothstep(length-0.041,length,t))
		data.encode_s16(2*i,roundi(tanh(y)*30300*fade))
	var stream := AudioStreamWAV.new()
	stream.mix_rate = RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = data
	return stream


func present(w: Room) -> void:
	pool.frame(w.battle)
	var center := Room.point(0,1.18)
	for e in w.events:
		match e.kind:
			&"pull": pool.play("latch" if w.trial else "coin",center,-6.0)
			&"stop": pool.play("glass",Room.point(e.wheel-1,1.13),-4.6,0.91+e.wheel*0.106)
			&"shut": pool.play("latch",center,-6.0,0.72)
			&"reject": pool.play("spring",center,-8.0,0.57)
			&"take": pool.play("bell",center,-7.0,1.35)
			&"sip": pool.play("ice",e.at,-6.0)
			&"detonate": pool.play("boom",e.at,-1.0)
			&"puff": pool.play("boom",e.at,-5.0,1.41)
			&"relit": pool.play("bell",e.at,-6.0,1.21)
			&"pet_hit": pool.play("latch",e.at,-6.0,1.4)
	var t := w.age
	match w.phase:
		Room.SPIN:
			if t == 14:
				pool.play("spring",Room.point(2,1),-4.0)
			if t == 24 or t == 43:
				pool.play("latch",Room.point(2,1),-5.5 if t == 24 else -10.5,0.89 if t == 24 else 1.32)
			if t >= 21 and t < 141 and t%14 == 8:
				pool.play("wheel",center,-7.3,1.12-0.34*smoothstep(62,139,t))
		Room.TRAY:
			if t == 5:
				pool.play("wheel",center,-10.5,0.79)
			if t == 26:
				pool.play("ice" if w.m.result == M.HEARTS else "bell",center,-4.5)
		Room.SETTLE:
			if not w.trial and w.m.refund() and t >= 5 and t%5 == 0 and t <= mini(w.m.refund()*5,55):
				pool.play("coin",Room.point(0.71,1.3),-5.7,1.16+0.17*sin(t))
			if w.m.result == M.JACKPOT and t == 6:
				pool.play("bell",center,-3.0)
			if w.m.result == M.MISS and t == 10:
				pool.play("latch",center,-6.0,0.83)
		Room.CHUTE:
			if t == 13:
				pool.play("silk",w.mark,-2.5)
			if t == 33:
				pool.play("bell",w.mark,-3.0,0.93)
		Room.FUSE:
			if t in [10,29,46,60,71]:
				pool.play("fizz",w.mark,-3.0,0.92+t*0.005)
