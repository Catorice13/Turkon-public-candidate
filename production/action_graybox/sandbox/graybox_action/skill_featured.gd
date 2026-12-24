extends RefCounted
## Phase-two cards. These are data compositions of the laboratory's shared
## motion, feet, posture, trajectory and event operations. Times are 60 Hz steps.


static func cards(c: Script) -> Dictionary:
	return {
		"mirror_lance":_mirror_lance(c),
		"double_orbit":_double_orbit(c),
	}


static func _mirror_lance(c: Script) -> Dictionary:
	var pierce: Dictionary = c.blade("PierceLine", 1.64, 0.18, {"guide_side_m":0.64})
	var pierce_load: Dictionary = c.blade("PierceLine", 0.61, 0.18, {"start_reach":0.61,"guide_side_m":0.64,"harmful":false})
	var mirage_line: Dictionary = c.blade("PierceLine", 1.08, 0.18, {"guide_side_m":0.58, "start_reach":0.64})
	var final_point: Dictionary = c.blade("LineThrust", 1.76, 0.21, {"guide_side_m":0.65})
	var final_sweep: Dictionary = c.blade("WideArc", 2.05, 0.24, {"start_deg":56.0,"sweep_deg":-132.0})
	var slots := [
		{"yaw_deg":-155.0, "radius":1.51, "height":0.62},
		{"yaw_deg":-92.0, "radius":2.17, "height":0.86},
		{"yaw_deg":-28.0, "radius":1.36, "height":0.73},
		{"yaw_deg":41.0, "radius":1.87, "height":0.93},
		{"yaw_deg":104.0, "radius":1.65, "height":0.55},
		{"yaw_deg":166.0, "radius":2.24, "height":0.78},
	]
	return {"label":"镜阵回斩 · 穿刺 / 六影 / 强斩 / 回位", "stages":[
		c.segment("charge", 12, "ChargeLoad", "PairedGuide", {}, [], {
			"charge_input":true,"charge_min_ticks":12,"aim_in":true,"input_weight":0.20,
			"cancel_from":1,"interrupt":"settle","weapon":pierce_load,
			"marks":[{"at":1,"name":"Windup"},{"at":12,"name":"ChargeReady"}]}),
		c.segment("pierce", 15, "PushOff", "Drive", {"kind":"PierceDash","distance":2.30}, [
			c.strike("entry",1,7,15,pierce,{"hold":2,"impact":0.50,"damage":12.0,"stagger_ticks":4})
		],{"release":1,"commit":1,"on_miss":"settle","on_block":"settle","interrupt":"settle",
			"input_weight":0.0,"weapon":pierce}),
		c.segment("mirrors", 48, "Settle", "Recover", {}, [], {
			"input_weight":0.0,"interrupt":"settle",
			"afterimages":{
				"slots":slots,"span_ticks":8,"follow_mps":4.0,"max_offset":1.2,"reveal_after":3,
				"strike":{"weapon":mirage_line,"hold":1,"impact":0.32,"damage":5.0,
					"stagger_ticks":2,"knockback_m":0.0}
			}}),
		c.segment("finisher", 22, "LungeStep", "Arc", {}, [
			c.strike("point",3,5,7,final_point,{"group":"final","hold":0,"damage":14.0,"stagger_ticks":3}),
			c.strike("sweep",12,15,18,final_sweep,{"group":"final","hold":4,"impact":0.86,
				"damage":25.0,"stagger_ticks":9,"knockback_m":0.14})
		],{"face_anchor":true,"release":3,"input_weight":0.0,"interrupt":"settle","weapon":final_point,
			"keep_weapon_between_contacts":true,"bridge_weapon_ticks":3,
			"marks":[{"at":19,"name":"FollowThrough"}]}),
		c.segment("return", 22, "BackStep", "Recover", {"kind":"Relocate","bypass_enemies":true}, [], {
			"input_weight":0.0,"return_offset_m":0.32,"on_block":"settle","interrupt":"settle",
			"marks":[{"at":1,"name":"ReturnOpen"},{"at":22,"name":"ReturnClose"}]}),
		c.settle(10),
	]}


static func _double_orbit(c: Script) -> Dictionary:
	var charge_guide: Dictionary = c.blade("WideArc", 1.00, 0.12, {
		"start_deg":76.0, "sweep_deg":0.0, "harmful":false})
	var inner_ring: Dictionary = c.blade("OrbitSweep", 0.80, 0.16, {"inner_offset":0.20})
	var outer_ring: Dictionary = c.blade("OrbitSweep", 0.86, 0.17, {"inner_offset":0.20})
	var air_right: Dictionary = c.blade("AirArcDown", 2.20, 0.16, {
		"height":0.60, "pitch_deg":-38.0, "start_deg":90.0, "sweep_deg":-180.0})
	var air_left: Dictionary = c.blade("AirArcDown", 2.20, 0.18, {
		"height":0.60, "pitch_deg":-38.0, "start_deg":-90.0, "sweep_deg":180.0})
	var air_ready: Dictionary = c.blade("AirArcDown", 2.20, 0.16, {
		"height":0.60, "pitch_deg":-38.0, "start_deg":90.0, "sweep_deg":0.0, "harmful":false})
	var down: Dictionary = c.blade("Slam", 1.08, 0.17, {"height":0.72,"harmful":false})
	return {"label":"偏心双环 · 公转 / 滞空半圆双斩 / 落地", "stages":[
		c.segment("charge", 12, "ChargeLoad", "PairedGuide", {}, [], {
			"charge_input":true,"charge_min_ticks":12,"aim_in":true,"input_weight":0.20,
			"cancel_from":1,"interrupt":"settle","weapon":charge_guide,
			"marks":[{"at":1,"name":"Windup"},{"at":12,"name":"ChargeReady"}]}),
		c.segment("inner_orbit", 42, "OrbitLeanDash", "OrbitGuide",
			{"kind":"Orbit","radius":0.75,"direction":1.0,"degrees":360.0,"entry_mps":1.8,"exit_mps":7.0}, [
			c.strike("inner_circle",1,22,42,inner_ring,{"hold":2,"impact":0.45,"damage":10.0,"stagger_ticks":4})
		],{"commit":1,"release":1,"input_weight":0.0,"on_block":"settle","interrupt":"settle",
			"motion_facing":true,"pose":c.pose("OrbitLeanDash","OrbitGuide",0.86)}),
		c.segment("outer_orbit", 50, "OrbitLeanDash", "OrbitGuide",
			{"kind":"Orbit","radius":1.25,"direction":1.0,"degrees":360.0,"entry_mps":7.0,"exit_mps":3.0}, [
			c.strike("outer_circle",1,26,50,outer_ring,{"hold":2,"impact":0.53,"damage":12.0,"stagger_ticks":4})
		],{"input_weight":0.0,"on_block":"settle","interrupt":"settle",
			"motion_facing":true,"pose":c.pose("OrbitLeanDash","OrbitGuide",0.82)}),
		c.segment("rise", 12, "Takeoff", "PairedGuide",
			{"kind":"VerticalJump","height":1.0,"rise":12,"hold":0,"fall":10,"iframes":[0,0]}, [], {
			"input_weight":0.0,"on_block":"descent","interrupt":"descent","weapon":air_ready,"bridge_weapon_ticks":7,
			"marks":[{"at":1,"name":"Takeoff"},{"at":12,"name":"Apex"}]}),
		c.segment("hang", 26, "AirHangPose", "Down", {"kind":"AirHang","hold":26,"iframes":[0,0]}, [
			c.strike("lower_arc",2,6,10,air_right,{"hold":2,"impact":0.54,"damage":16.0,"stagger_ticks":5}),
			c.strike("return_arc",13,18,24,air_left,{"hold":3,"impact":0.70,"damage":20.0,"stagger_ticks":6})
		],{"release":2,"input_weight":0.0,"on_block":"descent","interrupt":"descent","weapon":air_ready,
			"keep_weapon_between_contacts":true,"marks":[{"at":25,"name":"FollowThrough"}]}),
		c.segment("descent", 10, "AirTuck", "Down", {"kind":"SlamDown","fall":10,"iframes":[0,0]}, [], {
			"input_weight":0.0,"weapon":down,"bridge_weapon_ticks":9,"on_block":"landing","marks":[{"at":1,"name":"Descent"}]}),
		c.segment("landing", 10, "LandAbsorb", "Recover", {}, [], {
			"input_weight":0.0,"cancel_from":6,"marks":[{"at":6,"name":"RecoverControl"},
			{"at":10,"name":"RecoverEnd"}],"on_end":"$end"}),
		c.settle(10),
	]}
