extends "../borrow_shadow/sound.gd"
static var _bronze: AudioStreamWAV


func setup(root: Node,wet: bool) -> void:
	super(root,wet)
	if not _bronze:
		var pcm := PackedByteArray()
		var n := int(1.63*RATE)
		pcm.resize(n*2)
		for i in n:
			var t := float(i)/RATE
			var a := TAU*(176.0*t+0.61*exp(-13*t))
			var ring := sin(a)+0.43*sin(a*1.486)+0.32*sin(a*2.72)
			var hit := sin(a*5.43)+0.8*sin(a*7.26)+0.36*sin(a*10.74)
			var wave := ring*exp(-2.87*t)+hit*(0.36*exp(-8*t)+0.54*exp(-57*t))
			var fade := smoothstep(0,65,i)*(1-smoothstep(n-1700,n,i))
			pcm.encode_s16(i*2,roundi(tanh(wave)*fade*28500))
		_bronze = AudioStreamWAV.new()
		_bronze.mix_rate = RATE
		_bronze.format = AudioStreamWAV.FORMAT_16_BITS
		_bronze.data = pcm
		_bronze = _quay(_bronze,0.19)
	pool._bank["bronze"] = [_bronze]
