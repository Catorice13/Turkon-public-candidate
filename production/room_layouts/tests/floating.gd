extends SceneTree
## Force label rewrites and reuse in one window. The image readback is outside the timed interval.
const Kit = preload("../../whitebox_room/tests/kit.gd")
const Numbers = preload("../../whitebox_room/view/numbers_view.gd")
var kit := Kit.new(self)
var elapsed := 0


class Probe:
	extends "../../whitebox_room/view/numbers_view.gd"
	var cache := false
	var matches := 0

	func _reuse(i: int, text: String, style: Array) -> bool:
		if cache and super._reuse(i, text, style):
			matches += 1
			return true
		return false


func _initialize() -> void:
	await process_frame
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.0
	camera.position.z = 10.0
	root.add_child(camera)
	var numbers := Probe.new()
	root.add_child(numbers)
	await process_frame
	var original: Image
	var timings := [[], []]
	for frame in 104:
		numbers.rest()
		numbers.cache = frame % 4 in [1, 2]
		# Cycle over three sets so the same slot does not always see the same number.
		var base := 10 + 10*((frame/4)%3)
		var start := Time.get_ticks_usec()
		for i in 12:
			var look := Numbers.Look.WEAPON if i < 6 else Numbers.Look.TRIGGER
			numbers._put(Vector3((i%6)-2.5, 0.6-(i/6)*1.2, 0), str(base+i%3), look)
		numbers.present(1.0/60)
		_finish.call_deferred(start)
		await RenderingServer.frame_post_draw
		if frame < 8:
			continue
		timings[int(numbers.cache)].append(elapsed)
		if frame == 100 and DisplayServer.get_name() != "headless":
			original = root.get_texture().get_image()
		if frame == 101 and original != null:
			var current := root.get_texture().get_image()
			var colors := {}
			for y in range(0, current.get_height(), 3):
				for x in range(0, current.get_width(), 3):
					colors[current.get_pixel(x,y)] = true
			kit.expect(colors.size() > 8 and original.get_data() == current.get_data(), "Visible labels match original pixels")
	for mode in 2:
		var sample: Array = timings[mode]
		sample.sort()
		print("FLOAT reuse=%d n=%d median_us=%d p95_us=%d" % [mode, sample.size(), sample[24], sample[45]])
	kit.expect(numbers.matches > 500, "Repeated values use prepared labels: %d" % numbers.matches)
	numbers.rest()
	numbers.cache = true
	numbers._next = 0
	for i in 5:
		numbers.damage({"by": &"", "target": self, "at": Vector3.ZERO, "amount": 10.0})
	numbers.damage({"by": &"item", "target": self, "at": Vector3.ZERO, "amount": 10.0})
	kit.expect(numbers._next == 4 and numbers._labels[0].text == "10" and numbers._labels[1].text == "10"
		and numbers._labels[2].text == "30" and numbers._labels[3].text == "10", "Multiple hits preserve merged rows")
	kit.expect(numbers._labels[0].modulate == Numbers.INK and numbers._labels[3].modulate != Numbers.INK,
		"Same amount keeps different styles")
	var unique := {}
	for label in numbers._labels:
		unique[label] = true
	kit.expect(unique.size() == Numbers.MAX_LABELS and numbers.get_child_count() == Numbers.MAX_LABELS, "Fixed pool with distinct nodes")
	for i in range(4, Numbers.MAX_LABELS):
		numbers._put(Vector3.ZERO, "10", Numbers.Look.WEAPON)
	var oldest := numbers._labels[0]
	numbers._put(Vector3.UP, "99", Numbers.Look.HURT)
	kit.expect(oldest.text == "99" and numbers._labels[1].text == "10" and numbers._next == 1, "Full pool still replaces oldest")
	numbers.present(2.0)
	numbers.present(0.0)
	kit.expect(numbers._labels.all(func(label): return not label.visible), "All labels expire")
	kit.finish("Floating")


func _finish(start: int) -> void:
	elapsed = Time.get_ticks_usec() - start
