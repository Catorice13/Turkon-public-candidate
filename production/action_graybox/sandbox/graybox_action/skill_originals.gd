extends RefCounted
## Phase-three cards. Guard consumes an incoming event; delivery owns its
## lifetime after release. Both use the same independent SkillRecipe runner.


static func cards(c: Script) -> Dictionary:
	return {
		"press_counter":_press_counter(c),
		"return_disc":_return_disc(c),
	}


static func _press_counter(c: Script) -> Dictionary:
	var brace: Dictionary = c.blade("Arc", 0.92, 0.12, {
		"start_deg":50.0,"sweep_deg":0.0,"harmful":false})
	var retaliate: Dictionary = c.blade("Arc", 1.46, 0.21, {
		"start_deg":57.0,"sweep_deg":-114.0})
	return {"label":"压锋回拨 · 压引偏转 / 短反击", "stages":[
		c.segment("guard", 12, "SideStep", "Press",
			{"kind":"Lunge","distance":0.23,"yaw_deg":90.0}, [], {
			"aim_in":true,"input_weight":0.0,"weapon":brace,"interrupt":"failed","on_end":"failed",
			"reaction":{"open":4,"close":10,"half_angle_deg":50.0,"on_success":"counter","on_fail":"failed"},
			"marks":[{"at":1,"name":"Windup"}]}),
		c.segment("counter", 14, "LungeStep", "CounterDrive",
			{"kind":"Lunge","distance":0.30}, [
			c.strike("answer",3,6,9,retaliate,{"group":"counter","hold":3,"impact":0.74,
				"damage":19.0,"stagger_ticks":6,"knockback_m":0.09})
		],{"commit":3,"release":3,"weapon":retaliate,"input_weight":0.0,"on_block":"settle",
			"interrupt":"settle","on_end":"settle","marks":[{"at":10,"name":"FollowThrough"}]}),
		c.segment("failed", 22, "Settle", "Recover", {}, [], {
			"weapon":brace,"input_weight":0.0,"cancel_from":16,"on_end":"$end",
			"marks":[{"at":16,"name":"RecoverControl"},{"at":22,"name":"RecoverEnd"}]}),
		c.settle(9),
	]}


static func _return_disc(c: Script) -> Dictionary:
	var flight := {
		"y":0.65,"launch_forward_m":0.24,"launch_side_m":0.13,"wall_y":0.62,
		"radius":0.18,"away_mps":8.40,"away_ticks":15,
		"return_mps":6.90,"return_ticks":50,"max_ticks":66,"turn_deg_per_step":42.0,
		"catch_radius":0.37,"catch_open":3,"catch_close":50,
	}
	var delivery := {"launch":5,"spec":flight,
		"weapon":{"form":"disc","radius":0.18,"damage":11.0,"return_damage":8.0,
			"stagger_ticks":3,"knockback_m":0.0,"hold":0},
		"on_catch":"catch","on_expire":"lost"}
	return {"label":"回盘接引 · 侧撤抛接 / 双程接触", "stages":[
		c.segment("withdraw", 10, "BackStep", "Scoop",
			{"kind":"Lunge","distance":0.36,"yaw_deg":135.0}, [], {
			"aim_in":true,"input_weight":0.0,"carry_form":"disc","interrupt":"lost",
			"marks":[{"at":1,"name":"Windup"}]}),
		c.segment("throw", 12, "PushOff", "Scoop", {}, [], {
			"input_weight":0.30,"carry_form":"disc","commit":5,"release":5,"cancel_from":10,
			"delivery":delivery,"on_catch":"catch","on_expire":"lost","interrupt":"lost",
			"marks":[{"at":9,"name":"FollowThrough"}]}),
		c.segment("receive", 60, "Settle", "PairedGuide", {}, [], {
			"input_weight":0.75,"cancel_from":1,"on_catch":"catch","on_expire":"lost",
			"interrupt":"lost","on_end":"lost"}),
		c.segment("catch", 10, "StartLoad", "PairedGuide", {}, [], {
			"input_weight":0.45,"carry_form":"disc","cancel_from":6,"on_end":"$end",
			"marks":[{"at":6,"name":"RecoverControl"},{"at":10,"name":"RecoverEnd"}]}),
		c.segment("lost", 12, "Settle", "Recover", {}, [], {
			"input_weight":0.35,"cancel_from":6,
			"marks":[{"at":6,"name":"RecoverControl"},{"at":12,"name":"RecoverEnd"}]}),
	]}
