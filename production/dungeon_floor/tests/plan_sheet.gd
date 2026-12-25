extends SceneTree
## 把若干张地图画成一张总览，不需要显卡：
##   -- out=文件.png from=40 count=16 columns=4
## 蓝休息、红战斗、黄奖励、紫事件、鲜红首领；白边是最短路线；绿箭头是单向门，粉虚线是暗门。
const Maker = preload("res://floors/floor_maker.gd")
const Plan = preload("res://floors/floor_plan.gd")
const RULES = preload("res://floors/rules_default.tres")
const PAINT := {Plan.Kind.REST: "#4fa3c7", Plan.Kind.FIGHT: "#b0605a", Plan.Kind.REWARD: "#d8a93a", Plan.Kind.EVENT: "#8d63c2", Plan.Kind.BOSS: "#e31b1b"}
const CELL := 480.0


func _initialize() -> void:
	var options := {"out": "plans.png", "from": "1", "count": "16", "columns": "4"}
	for option in OS.get_cmdline_user_args():
		var pair := option.split("=")
		options[pair[0]] = pair[1]
	var count := int(options.count)
	var columns := int(options.columns)
	var body := ""
	for i in count:
		var plan := Maker.make(RULES, int(options.from) + i)
		body += _draw(plan, Vector2(i % columns, i / columns) * CELL)
		print("第 %d 行第 %d 列：种子 %d，首领第 %d 间；%s" % [i / columns + 1, i % columns + 1, plan.seed_used, plan.boss_order(), plan.summary()])
	var size := Vector2(columns, ceili(count / float(columns))) * CELL
	var image := Image.new()
	image.load_svg_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d'><rect width='%d' height='%d' fill='#ece6d6'/>%s</svg>" % [size.x, size.y, size.x, size.y, body])
	image.save_png(options.out)
	quit()


func _draw(plan: Plan, corner: Vector2) -> String:
	var box := Rect2(plan.rooms[0].bounds)
	for room in plan.rooms:
		box = box.merge(Rect2(room.bounds))
	for link in plan.links:
		for p in link.points:
			box = box.expand(p)
	var scale := (CELL - 36.0) / maxf(box.size.x, box.size.y)
	var place := func(p: Vector2) -> Vector2: return corner + Vector2(18, 18) + (p - box.position) * scale
	var out := "<rect x='%f' y='%f' width='%f' height='%f' fill='none' stroke='#c9bfa8'/>" % [corner.x, corner.y, CELL, CELL]
	for link in plan.links:
		var line := PackedStringArray()
		for p in link.points:
			var q: Vector2 = place.call(p)
			line.append("%f,%f" % [q.x, q.y])
		var look: String = {Plan.Way.OPEN: "stroke='#8b8474'", Plan.Way.ONE_WAY: "stroke='#1f9d55'", Plan.Way.SECRET: "stroke='#e667c7' stroke-dasharray='7 6'"}[link.way]
		out += "<polyline points='%s' fill='none' %s stroke-width='%f'/>" % [" ".join(line), look, link.width * scale]
		if link.way == Plan.Way.ONE_WAY:
			var spot := link.along(link.length() * 0.55)
			var tip: Vector2 = place.call(spot[0] + spot[1] * 2.5)
			var side := spot[1].orthogonal()
			var left: Vector2 = place.call(spot[0] - spot[1] * 1.5 + side * 2.2)
			var right: Vector2 = place.call(spot[0] - spot[1] * 1.5 - side * 2.2)
			out += "<polygon points='%f,%f %f,%f %f,%f' fill='#ffffff'/>" % [tip.x, tip.y, left.x, left.y, right.x, right.y]
	for room in plan.rooms:
		var line := PackedStringArray()
		for p in room.outline:
			var q: Vector2 = place.call(p)
			line.append("%f,%f" % [q.x, q.y])
		out += "<polygon points='%s' fill='%s' stroke='%s' stroke-width='3'/>" % [" ".join(line), PAINT[room.kind], "#ffffff" if room.on_path else "#4a443a"]
	return out
