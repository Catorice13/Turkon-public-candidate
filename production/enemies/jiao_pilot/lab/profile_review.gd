extends SceneTree
# Two actual meshes in the same camera, material and light; exports a pair of stills.
func _initialize():
 call_deferred('capture')
func capture():
 var stage:=Node3D.new();root.add_child(stage)
 var sky:=WorldEnvironment.new();var ambient:=Environment.new();sky.environment=ambient;stage.add_child(sky)
 ambient.background_mode=Environment.BG_COLOR;ambient.background_color=Color('#e7e3d6');ambient.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;ambient.ambient_light_color=Color.WHITE;ambient.ambient_light_energy=.8
 var light:=DirectionalLight3D.new();stage.add_child(light);light.rotation_degrees=Vector3(-53,-33,0);light.light_energy=1.2
 var camera:=Camera3D.new();stage.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=1.;var center:=Vector3(0,0,.585);camera.position=center+Vector3(-3.2,3.7,.04);camera.look_at(center);camera.current=true
 for label in ['previous','revised']:
  var model:Node3D
  if label=='previous':
   var doc:=GLTFDocument.new();var state:=GLTFState.new();var status:=doc.append_from_file(ProjectSettings.globalize_path('res://../build/previous_profile.glb'),state);assert(status==OK);model=doc.generate_scene(state)
  else:model=preload('res://shared/baguette.glb').instantiate()
  stage.add_child(model)
  await process_frame;await RenderingServer.frame_post_draw;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png(ProjectSettings.globalize_path('res://../review/'+label+'.png'))
  model.free()
 quit()
