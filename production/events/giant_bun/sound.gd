extends RefCounted
## Short, original material sounds. Bake PCM once; playback uses the room voice
## limit, spatial mix, random variation, shared early reflections and limiter.
const Draw = preload("draw.gd")
const Encounter = preload("encounter.gd")
const Foley = preload("../../room_props/foley.gd")
const RATE := 24000
const LENGTHS := {"dough":0.38,"pick":0.23,"paper":0.33,"snort":0.24,"undertow":1.47,"ink":1.02,"drop":0.26,"wash":0.62}
static var _baked := {}
var pool := Foley.new()


func setup(root: Node, wet: bool) -> void:
	pool.setup(root,wet)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2143
	for key in LENGTHS:
		if not _baked.has(key):
			_baked[key] = [_render(key,rng),_render(key,rng)]
		pool._bank[key] = _baked[key]


func play(key: String, at: Vector3, db: float, speed := 1.0) -> void:
	pool.play(key,at,db,speed)


func carry_water(move: Vector3) -> void:
	# Keep the remaining wash at the same pan and distance across the camera relocation.
	for voice in pool._voices:
		if voice.player.playing and voice.key in ["wash","undertow"]:
			voice.at += move


func _render(key: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	var n := ceili(LENGTHS[key]*RATE)
	pcm.resize(2*n)
	var low := 0.0
	var mid := 0.0
	var band := 0.0
	var flutter := 0.0
	for i in n:
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.0,1.0)
		low += 0.035*(noise-low)
		mid += 0.186*(noise-mid)
		band += 0.04*(mid-band)
		flutter += 0.002*(noise-flutter)
		var breath := mid-band
		var pulse := 0.0
		match key:
			"dough":
				pulse = (0.84*sin(TAU*(78.0*t-0.98*exp(-91*t)))+1.7*low)*exp(-13*t)
				pulse += (0.34*sin(TAU*208*t)+0.68*breath)*exp(-46*t)
			"pick":
				var k := t if t < 0.086 else t-0.086
				pulse = (0.51*sin(TAU*847*k)+0.27*sin(TAU*1845*k)+breath)*exp(-48*k)*(1.0 if t<0.086 else 0.46)
			"paper":
				pulse = (breath+0.13*noise)*sin(PI*t/0.33)*(0.56+absf(flutter)*12.0)
			"snort":
				pulse = (0.9*breath+1.6*low)*pow(sin(PI*t/0.24),1.6)
			"undertow":
				var swell := exp(-pow((t-0.74)*3.3,2.0))
				var pressure := maxf(0,t-0.78)
				pulse = low*swell*2.7 + 0.57*sin(TAU*(62*pressure-13*pressure*pressure))*exp(-6.0*pressure)
				pulse += breath*(0.42*exp(-pow((t-0.42)*6.0,2.0))+0.70*exp(-pow((t-1.14)*7.5,2.0)))
			"ink":
				pulse = (2.8*low+0.68*sin(TAU*(68*t-0.68*exp(-49*t))))*exp(-7*t)
				pulse += breath*exp(-pow((t-0.17)*6.2,2.0))*(0.5+18*absf(flutter))
				for drip in [0.31,0.47,0.69]:
					var k: float = maxf(0.0,t-drip)
					pulse += 0.36*sin(TAU*(285*k+1831*k*k))*exp(-48*k)
			"drop":
				pulse = (0.72*sin(TAU*(260*t+1020*t*t))+0.62*breath)*exp(-23*t)
			"wash":
				var tail := exp(-pow((t-0.16)*6.3,2.0))
				pulse = (1.34*low+0.61*breath)*tail*(0.55+12.0*absf(flutter))
				pulse += (1.52*low+0.53*sin(TAU*(86*t-0.9*exp(-78*t))))*exp(-15*t)
		var end := smoothstep(0.0,0.003,t)*(1.0-smoothstep(n/float(RATE)-0.04,n/float(RATE),t))
		pcm.encode_s16(i*2,roundi(30600*tanh(pulse)*end))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = pcm
	return wav


func present(world: Encounter) -> void:
	pool.frame(world.battle)
	var draw: Draw = world.draw
	for e in world.events:
		match e.kind:
			&"knock": play("dough",e.at,-3.0)
			&"claimed": play("drop",e.at,-6.0,1.16)
			&"opened": play("wood",e.at,-6.0)
	if draw.burst_now():
		play("ink",world.last_down if world.below else Vector3.ZERO,-1.0,0.84 if world.below else 1.0)
	if draw.phase == Draw.REVEALING:
		if draw.age == 11:
			play("pick",Vector3.ZERO,-4.0,0.92+0.04*draw.used)
		elif draw.age == 26:
			play("dough",Vector3.ZERO,-11.0,1.13)
		elif draw.age == Draw.REBOUND:
			play("pick",Vector3.ZERO,-6.0,0.71)
		elif draw.age in [86,128]:
			play("drop",Vector3.ZERO,-9.0,0.94 if draw.age == 86 else 1.19)
	elif draw.phase == Draw.PREP:
		if draw.age in [0,18]:
			play("snort",Vector3.ZERO,-5.0,1.14)
		elif draw.age in [34,52,94,112,154,172,214,232,274,292]:
			if draw.outcome == Draw.ELITE or draw.age <= 172:
				var side := -1 if draw.age%60 == 34 else 1
				play("dough",Foley.Frame.right()*side*2.6,-11.0,1.25+side*0.08)
		elif draw.age == 251 and draw.outcome == Draw.MOB:
			play("wash",Vector3.ZERO,-4.0)
	elif draw.phase == Draw.CAMEO:
		if draw.age in [51,72]:
			play("dough",Vector3.ZERO,-3.0,0.85)
		elif draw.age in [80,96]:
			play("snort",Vector3.ZERO,-4.0)
		elif draw.age == 131:
			play("dough",Vector3.ZERO,-1.0,0.65)
	elif draw.phase == Draw.PRIZE and draw.age == 1 and draw.outcome < Draw.MOB:
		play("paper",world.drop,-4.0)
	elif draw.phase == Draw.FIGHT:
		for foe in world.foes:
			if foe.run != null and foe.run.clock == foe.run.def.first_open() and foe.def.look == &"bun":
				play("dough",foe.global_position,-2.0,0.76)
