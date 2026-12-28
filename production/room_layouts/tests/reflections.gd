extends SceneTree
## Separate from timing: force a visible change in the mirrored camera between steps.
const Preview = preload("../preview.gd")
const Kit = preload("../../whitebox_room/tests/kit.gd")
const World = preload("res://floors/floor_world.gd")


func _initialize() -> void:
	await process_frame
	if DisplayServer.get_name()=="headless" or physics_interpolation:
		printerr("Run in a window without interpolation: -- morning seed=21 cold")
		quit(1)
		return
	var kit := Kit.new(self)
	var scene := Preview.new()
	scene.live = false
	scene.crossing.least_seconds = 0
	root.add_child(scene)
	scene.set_physics_process(false)
	while scene.crossing.busy or not scene.curtain.opened():
		await process_frame
	scene.hud.hide()
	var mirror: Preview.Mirror = scene.scenery.weather.mirror
	var mask := mirror.eye.cull_mask
	var previous := PackedByteArray()
	for variant in [Preview.Village.MILL, Preview.Strand.COVE]:
		var index := scene.find_room(variant)
		if index<0:
			printerr("Expected morning seed 21")
			quit(1)
			return
		var fit: Preview.Layout = scene.world.sheet.fittings[index]
		var at: Vector2 = fit.center if variant==Preview.Village.MILL else (fit as Preview.Strand).point(Vector2(4.5,-2.45))
		var hero := scene.dungeon.battle.fighters[0]
		hero.relocate(World.solid(at),0)
		scene.actors[0].snap()
		scene.camera.snap()
		for i in 8:
			scene.camera.advance(Preview.DT)
			scene.actors[0].present(Preview.DT,scene.camera.global_basis.z)
			scene._present_place()
			await RenderingServer.frame_post_draw
		var capture := mirror.get_texture().get_image()
		var first := capture.get_data()
		kit.expect(capture.get_size()==Vector2i(Vector2(root.size)*Preview.Mirror.ZOOM)
			and mirror.msaa_3d==root.msaa_3d, "Reflection keeps resolution and MSAA")
		kit.expect(not first.is_empty() and first!=previous, "New viewpoint produces a new reflection")
		previous = first
		var surface := root.get_texture().get_image()
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("out="):
				var file := arg.trim_prefix("out=")+("mill" if variant==Preview.Village.MILL else "cove")+".png"
				kit.expect(surface.save_png(file)==OK, "Captured "+file)
		mirror.eye.cull_mask = 0
		for i in 3:
			await RenderingServer.frame_post_draw
		kit.expect(mirror.get_texture().get_image().get_data()==first, "Extra draws reuse the last image")
		kit.expect(surface.get_data()!=root.get_texture().get_image().get_data(), "Main image continues animating")
		scene._present_place()
		await RenderingServer.frame_post_draw
		var cleared := mirror.get_texture().get_image().get_data()
		kit.expect(cleared!=first, "Next scene step applies changed culling")
		mirror.eye.cull_mask = mask
		scene._present_place()
		await RenderingServer.frame_post_draw
		kit.expect(mirror.get_texture().get_image().get_data()!=cleared, "Scene returns without a blank frame")
	scene.queue_free()
	await process_frame
	await process_frame
	kit.finish("Mirror")
