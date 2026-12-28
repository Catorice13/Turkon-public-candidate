extends "../giant_bun/sound.gd"
## Two original, non-musical takes of a loose clasp and a handful of brass coins.
static var _chest_sounds := {}
static var _stone_returns := {}


func setup(root: Node, wet: bool) -> void:
	super(root,wet)
	var rng := RandomNumberGenerator.new()
	rng.seed = 15027
	for key in ["clasp","shower"]:
		if not _chest_sounds.has(key):
			_chest_sounds[key] = [_strike(key,rng),_strike(key,rng)]
		pool._bank[key] = _chest_sounds[key]
	for key in ["pick","clasp","shower"]:
		if not _stone_returns.has(key):
			_stone_returns[key] = []
			for take in pool._bank[key]:
				_stone_returns[key].append(_quay(take,0.24 if key == "pick" else 0.15))
		pool._bank[key] = _stone_returns[key]


## Only the mechanism gets the short, damped stone returns. The shared room bus
## and the original bun samples stay dry enough for footsteps and water.
func _quay(take: AudioStreamWAV, wet: float) -> AudioStreamWAV:
	var source := take.data
	var pcm := PackedByteArray()
	var count := source.size()/2+int(RATE*0.39)
	pcm.resize(count*2)
	var echo := PackedFloat32Array()
	echo.resize(count)
	var dark := 0.0
	for i in count:
		var dry := source.decode_s16(2*i)/32768.0 if 2*i < source.size() else 0.0
		dark += 0.26*(dry-dark)
		var tail := 0.0
		if i >= 556:
			tail += 0.66*echo[i-556]
		if i >= 953:
			tail += 0.47*echo[i-953]
		if i >= 1423:
			tail -= 0.39*echo[i-1423]
		if i >= 2051:
			tail += 0.29*echo[i-2051]
		echo[i] = dark+0.37*tail
		var mixed := lerpf(dry,dark,wet*1.45)+wet*tail
		pcm.encode_s16(2*i,roundi(clampf(mixed,-1,1)*32766*(1.0-smoothstep(count-930,count,i))))
	var out: AudioStreamWAV = take.duplicate()
	out.data = pcm
	return out


func _strike(key: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var release := key == "shower"
	var n := roundi((1.03 if release else 0.36)*RATE)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var low := 0.0
	var mid := 0.0
	for i in n:
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.0,1.0)
		low += 0.036*(noise-low)
		mid += 0.27*(noise-mid)
		if release:
			samples[i] = (0.76*sin(TAU*(97*t-0.72*exp(-54*t)))+1.2*low)*exp(-13*t)
			samples[i] += (1.4*low+0.43*mid)*exp(-pow(8.0*(t-0.15),2))
		else:
			var hit := fmod(t,0.104)
			samples[i] = (0.43*sin(1590*hit)+mid)*exp(-48*hit-2.7*t)
	for k in (13 if release else 3):
		var hit := 0.044+k*0.021+0.0028*k*k+rng.randf_range(0,0.025) if release else k*0.104
		var start := roundi(hit*RATE)
		var tone := rng.randf_range(0.81,1.18)*(1.0 if release else 0.64)
		var gain := rng.randf_range(0.16,0.29)*(1.0-0.039*k)
		for i in mini(n-start,roundi(0.31*RATE)):
			var u := float(i)/RATE
			var angle := u*TAU*tone
			var brass := sin(1511*angle)+0.48*sin(2963*angle)+0.27*sin(4681*angle)
			samples[start+i] += gain*brass*exp(-23*u)
	var pcm := PackedByteArray()
	pcm.resize(n*2)
	for i in n:
		var fade := smoothstep(0,49,i)*(1.0-smoothstep(n-900,n,i))
		pcm.encode_s16(2*i,roundi(tanh(samples[i])*fade*29800))
	var stream := AudioStreamWAV.new()
	stream.mix_rate = RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = pcm
	return stream
