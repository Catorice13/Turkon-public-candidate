extends SceneTree
## Compare submission costs in one window and the rasterized pixels on the same background.
class Swatch:
	extends Control
	const Dots = preload("../../whitebox_room/view/status_dots.gd")
	var fast := false
	var us := 0

	func _draw() -> void:
		draw_rect(Rect2(0,0,320,160),Color.WHITE)
		var start := Time.get_ticks_usec()
		for i in 64:
			var at := Vector2(12+24*(i%12),12+24*(i/12))
			var r := 4.0+0.25*(i%17)
			var ink := Color(0.15,0.26,0.20,0.3+0.7*(i%4)/3)
			if fast:
				Dots.draw(self,at,r,ink)
			else:
				draw_circle(at,r,ink)
		us = Time.get_ticks_usec()-start


func _initialize() -> void:
	await process_frame
	if DisplayServer.get_name()=="headless":
		quit(1)
		return
	var swatch := Swatch.new()
	root.add_child(swatch)
	var original: Image
	for fast in [false,true]:
		swatch.fast = fast
		var times := PackedInt32Array()
		for frame in 60:
			swatch.queue_redraw()
			await RenderingServer.frame_post_draw
			if frame>=10:
				times.append(swatch.us)
		times.sort()
		var img := root.get_texture().get_image().get_region(Rect2i(0,0,320,160))
		print("PIPS mesh=",fast," 64 dots median_us=",times[25]," p95_us=",times[47])
		if not fast:
			original = img
			continue
		var changed := 0
		var colored := 0
		for y in img.get_height():
			for x in img.get_width():
				var ref := original.get_pixel(x,y)
				changed += int(ref!=img.get_pixel(x,y))
				colored += int(ref.r<0.98)
		print("PIPS changed=",changed," area=",colored)
		if colored<5000 or changed>colored*0.01:
			quit(1)
			return
	quit()
