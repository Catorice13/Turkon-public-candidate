extends AudioStreamPlayer2D
## One continuous, floor-owned voice, outside the pool of short impacts.
const Foley = preload("../room_props/foley.gd")
const FILE := "../audio/exports/ambience/mill_race.wav"
const REACH := 11.0
var _source := Foley.Voice.new()
var _rng := RandomNumberGenerator.new()
var _fade := 0.0


func setup(foley: Foley,at: Vector3) -> void:
	var folder: String = get_script().resource_path.get_base_dir()
	var water := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(folder.path_join(FILE)))
	if water==null:
		return
	water.loop_end = water.data.size()/2
	water.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream = water
	max_distance = 100000.0
	attenuation = 0.0
	bus = foley._bus
	_source.player = self
	_source.key = "mill_race"
	_source.at = at
	_rng.seed = hash(["mill_race",at])
	reset()


func reset() -> void:
	stop()
	volume_db = -80.0
	_fade = 0.0


func follow(foley: Foley,delta: float,angle: float) -> void:
	if stream==null:
		return
	var distance := _source.at.distance_to(foley._focus)
	if distance>=REACH:
		if playing:
			reset()
		return
	if not playing:
		if distance>REACH-.5:
			return
		pitch_scale = _rng.randf_range(.986,1.014)
		play(_rng.randf()*stream.get_length())
	_fade = minf(_fade+delta/.33,1.0)
	var gain := _fade*(1.0-smoothstep(4.35,REACH,distance))
	# Swell gently as each pocket empties. Room reverb, pan and combat ducking
	# use the same listener as the wet footsteps, including shared-screen play.
	_source.db = -10.0+linear_to_db(maxf(.0001,gain))+.48*cos(angle)
	foley._mix(_source)
