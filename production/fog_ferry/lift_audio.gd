extends Node
## Fixed-camera premixes already contain their room response. Do not send them
## back through the combat reverb. Drive both edits forward on elapsed time.
const Lift = preload("lift.gd")
const DIR := "res://../production/audio/exports/"
var events: Array[Array]=[]
var _streams := {}
var _pools := {}
var _last := {}
var _next := 0
var _rng := RandomNumberGenerator.new()


func _cue(t:float, name:String, gain:=0., speed:=1.) -> void:
	var file := "ambience/shaft_"+name+".wav"
	if name.begins_with("step"):
		file="room_props/"+name+".wav"
	if not _streams.has(file):
		_streams[file]=AudioStreamWAV.load_from_file(DIR+file)
		_pools[file]=[]
	events.append([t,file,speed*_rng.randf_range(.985,1.015),gain])


func start(ascending: bool, count: int) -> void:
	events.clear()
	_last.clear()
	_next=0
	var end := Lift.duration(count)
	_cue(.062 if ascending else end-4.47,"bell")
	_cue(.32 if ascending else end-4.15,"rail",-1.,1. if ascending else 1.14)
	_cue(3.44 if ascending else end-1.16,"rail",0.,1.14 if ascending else 1.)
	_cue(3.96 if ascending else end-6.42,"cable")
	for i in count:
		var base: float = Lift.RISE+Lift.OFFSETS[i]
		var landing := base+Lift.LAND
		var sill := 1.60+i*.245
		_cue(base+.30 if ascending else end-base-.625,"rise" if ascending else "fall",-1. if i else 0.)
		_cue(landing if ascending else end-landing,"step_"+str(i%3+1),-13.,.94)
		_cue(sill if ascending else end-sill,"step_"+str((i+1)%3+1),-17.)
		if count==1:
			_cue(sill-.51 if ascending else end-sill-.5,"step_1",-18.)
			_cue(sill+.46 if ascending else end-sill+.47,"step_3",-17.)
	events.sort_custom(func(a,b): return a[0]<b[0])


func advance(clock:float) -> void:
	while _next<events.size() and events[_next][0]<=clock:
		var cue := events[_next]
		_next+=1
		var file: String = cue[1]
		if clock-_last.get(file,-1.)<.05:
			continue
		_last[file]=clock
		var pool: Array = _pools[file]
		var voice: AudioStreamPlayer
		for player in pool:
			if not player.playing:
				voice=player
				break
		if not voice:
			if pool.size()>=4:
				continue
			voice=AudioStreamPlayer.new()
			add_child(voice)
			pool.append(voice)
			voice.stream=_streams[file]
		voice.pitch_scale=cue[2]
		voice.volume_db=cue[3]
		voice.play()
