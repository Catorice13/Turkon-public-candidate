extends RefCounted
## Laboratory cards exercise composable operations in isolation. Values are
## seed parameters (m and 60 Hz physics steps), not final balance.

static func pose(legs: String, upper: String, bank := 0.0) -> Dictionary:
	return {"legs":legs, "upper":upper, "side":1, "bank":bank, "yaw_limit_deg":22.0}

static func blade(module: String, reach: float, width := 0.16, extra := {}) -> Dictionary:
	var item := {"module":module, "reach":reach, "radius":width, "side":1}
	item.merge(extra, true)
	return item

static func strike(id: String, a: int, b: int, c: int, spec: Dictionary, extra := {}) -> Dictionary:
	var item := {"id":id, "open":a, "peak":b, "close":c, "weapon":spec}
	item.merge(extra, true)
	return item

static func segment(id: String, steps: int, lower: String, upper: String, travel := {}, contacts := [], extra := {}) -> Dictionary:
	var item := {"id":id, "ticks":steps, "pose":pose(lower, upper), "contacts":contacts}
	if not travel.is_empty():
		item.space = travel
	item.merge(extra, true)
	return item

static func settle(steps := 10, id := "settle") -> Dictionary:
	return segment(id, steps, "Settle", "Recover", {}, [], {"cancel_from":3,
		"marks":[{"at":3,"name":"RecoverControl"},{"at":steps,"name":"RecoverEnd"}]})

static func primitives() -> Dictionary:
	var poke := blade("PierceLine", 1.64, 0.18)
	var orbit := blade("OrbitSweep", 0.80, 0.16, {"inner_offset":0.18})
	var twirl := blade("Flourish", 1.18, 0.13)
	var slam := blade("Slam", 1.10, 0.18, {"height":0.80})
	var round_slam := blade("360Slam", 1.6, 0.19, {"height":0.32})
	var settle_row := settle()
	return {
		"perfect_dodge":{"label":"PerfectDodge · 判定变体","stages":[
			segment("evade", 16,"SideStep","CounterDrive",
				{"kind":"PerfectDodge","distance":1.30,"iframes":[4,11],"phase_enemies":false},[],
				{"commit":1,"release":1,"on_block":"settle","weapon":blade("Arc",1.10,0.12,{"harmful":false})}),settle_row]},
		"flourish":{"label":"Flourish · 无伤棍花","stages":[
			segment("twirl",32,"StartLoad","Flourish",{},[strike("visual",2,16,31,twirl)],
				{"release":2,"commit":2,"weapon":twirl}),settle_row]},
		"orbit_sweep":{"label":"OrbitSweep · 实际公转索引","stages":[
			segment("orbit",46,"OrbitLeanDash","OrbitGuide",{"kind":"Orbit","radius":0.92,"degrees":360.0},
				[strike("ring",1,23,46,orbit)],{"commit":1,"release":1,"on_block":"settle","motion_facing":true,
				"pose":pose("OrbitLeanDash","OrbitGuide",0.75)}),settle_row]},
		"pierce_dash":{"label":"PierceDash · 穿敌直刺","stages":[
			segment("charge",12,"ChargeLoad","PairedGuide",{},[],{"cancel_from":1,"weapon":poke}),
			segment("pierce",15,"PushOff","Drive",{"kind":"PierceDash","distance":2.30},
				[strike("pierce",1,7,15,poke)],{"commit":1,"release":1,"on_block":"settle"}),settle_row]},
		"normal_dash":{"label":"普通前冲 · 敌体阻挡对照","stages":[
			segment("drive",15,"LungeStep","Drive",{"kind":"Lunge","distance":2.30},
				[strike("poke",2,7,14,blade("LineThrust",1.28))],{"commit":2,"release":2,"on_block":"settle"}),settle_row]},
		"safe_return":{"label":"Relocate · 连续碰撞安全回位","stages":[
			segment("return",25,"BackStep","CounterDrive",{"kind":"Relocate","distance":2.5},[],{"on_block":"settle"}),settle_row]},
		"air_slam":{"label":"VerticalJump / AirHang / SlamDown","stages":[
			segment("load",10,"ChargeLoad","PairedGuide"),
			segment("rise",12,"Takeoff","PairedGuide",{"kind":"VerticalJump","height":1.0,"rise":12,"hold":0,"fall":10}),
			segment("hang",26,"AirHangPose","CounterDrive",{"kind":"AirHang","hold":26},[],{"weapon":blade("AirArcDown",1.15)}),
			segment("descent",10,"AirTuck","Down",{"kind":"SlamDown","fall":10},[],{"weapon":slam}),
			segment("landing",10,"LandAbsorb","Down",{},[strike("impact",1,2,4,slam)],
				{"commit":1,"release":1,"marks":[{"at":6,"name":"RecoverControl"}]})]},
		"pole_vault":{"label":"PoleVaultPlant + 360Slam","stages":[
			segment("load",9,"ChargeLoad","PoleVault"),
			segment("vault",26,"PoleVaultPlant","PoleVault",
				{"kind":"PoleVaultPlant","distance":1.72,"height":0.78,"plant":5,"rise":8,"hold":4,"fall":9},
				[],{"on_block":"settle","weapon":blade("VaultArc",1.13,0.14,{"harmful":false})}),
			segment("heel",6,"LandAbsorb","Down"),
			segment("circle",22,"LungeStep","Arc",{},[strike("slam360",1,11,21,round_slam)],
				{"commit":1,"release":1}),settle_row]},
		"steps":{"label":"足、髋、肩、手势接续","stages":[
			segment("load",10,"StartLoad","Press"),
			segment("side",13,"SideStep","CounterDrive",{"kind":"Lunge","distance":0.44},[],{"aim_in":true}),
			segment("cross",16,"CrossStep","Scoop",{"kind":"Lunge","distance":0.50},[],{"aim_in":true}),
			segment("back",15,"BackStep","PairedGuide",{"kind":"Lunge","distance":0.39},[],{"aim_in":true}),
			segment("press",14,"LungeStep","Drive",{},[strike("press",3,6,9,blade("WideArc",1.55))],
				{"commit":3,"release":3}),settle_row]},
		"timeline":{"label":"多 Contact / 反馈组 / 取消边沿","stages":[
			segment("test",30,"LungeStep","Arc",{},[
				strike("a",3,4,6,blade("Arc",1.9,0.38),{"group":"pair","hold":5}),
				strike("b",6,6,8,blade("Arc",1.9,0.38),{"group":"second","hold":5}),
				strike("c",11,12,14,blade("WideArc",1.9,0.38),{"group":"pair","hold":3}),
				strike("d",18,20,22,blade("Arc",1.9,0.38),{"group":"last","hold":3})
				],{"commit":3,"release":3,"cancel_from":23}),settle_row]}
	}
