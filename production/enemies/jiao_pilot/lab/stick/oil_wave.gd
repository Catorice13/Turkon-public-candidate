extends Node3D
## One expanding area implementation for enemy and food. Only the leading front can hit.
const Paint = preload("res://stick/oil_paint.gd")
var room: Node3D
var waves: Array[Dictionary] = []
var coating := ShaderMaterial.new()
var wet_parts: Array[MeshInstance3D] = []
var wet_time := 0.

func setup(arena: Node3D) -> void:
	room = arena
	coating.shader = preload("res://stick/sheen.gdshader")
	for mesh in room.rig.silhouette_subjects:
		if "skirt" in mesh.name or "Sash fly" in mesh.name or "Trouser leg" in mesh.name:
			wet_parts.append(mesh)
	for mesh in room.rig.loaf.find_children("*","MeshInstance3D",true,false): wet_parts.append(mesh)

func coat() -> void:
	wet_time = .94
	coating.set_shader_parameter("strength", 1.)
	for mesh in wet_parts:
		if mesh.material_overlay == null: mesh.material_overlay = coating

func launch(actor: Node3D, origin: Vector3, recipe: Dictionary, friendly: bool, context: Dictionary) -> void:
	var id: int = room.next_id()
	var paint := Paint.new()
	add_child(paint)
	paint.position = origin
	paint.setup(recipe.radius_m,friendly,room.look_rng.randf_range(0.,TAU))
	var fields := context.merged({"effect_id":id,"radius_m":recipe.radius_m,"origin":[origin.x,0.,origin.z],"direct_source":"oil:%d"%id},true)
	var spawn: Dictionary = room.log_event("oil_wave_spawn",fields)
	fields = fields.merged({"parent_event_id":spawn.id,"parent":spawn.id,"created_by_effect_id":id},true)
	waves.append({"owner":actor,"origin":origin,"radius":recipe.radius_m,"duration":recipe.spread_seconds,"age":0.,"seen":{},"friendly":friendly,"context":fields,"paint":paint})
	room.sound("sauce" if friendly else "explosion",-17. if friendly else -19.,1.35 if friendly else 1.16)

func advance(dt: float) -> void:
	if wet_time>0.:
		wet_time = maxf(0.,wet_time-dt)
		coating.set_shader_parameter("strength",smoothstep(0.,.73,wet_time))
		if wet_time==0.:
			for mesh in wet_parts:
				if mesh.material_overlay==coating: mesh.material_overlay=null
	for i in range(waves.size()-1,-1,-1):
		var wave := waves[i]
		var live: bool = wave.age < wave.duration-.000001
		wave.age += dt
		var progress := minf(1.,(wave.age+.000001)/wave.duration)
		var front := progress*(1.55-.55*progress)
		wave.paint.paint(front,maxf(0.,wave.age-wave.duration))
		if live and room.result=="battle":
			if wave.friendly:
				for target in room.targets:
					if room.targetable(target): contact(wave,target,front)
			else: contact(wave,room.hero,front)
		if wave.age >= wave.duration+.38:
			wave.paint.queue_free()
			waves.remove_at(i)

func contact(wave: Dictionary, target: Node3D, front: float) -> void:
	if wave.seen.has(target): return
	var delta: Vector3 = target.position-wave.origin
	if delta.length() > front*wave.radius: return
	wave.seen[target] = true
	if not room.segment_wall(wave.origin,target.position).is_empty(): return
	var axis := delta.normalized() if delta.length_squared()>.0001 else Vector3.BACK
	var fields: Dictionary = wave.context
	if wave.friendly:
		var hit: Dictionary = room.log_event("hit",fields.merged({"target":target.name,"incoming":[axis.x,0.,axis.z]}))
		room.log_event("damage",fields.merged({"target":target.name,"parent":hit.id,"parent_event_id":hit.id},true))
	else:
		var hp_before: int = room.player_hp
		room.damage_player(wave.owner,axis,int(fields.amount),fields.action,fields.parent_event_id,"oil",{
			"direct_source":fields.direct_source,"created_by_effect_id":fields.created_by_effect_id,
			"root_event_id":fields.root_event_id,"parent_event_id":fields.parent_event_id})
		if room.player_hp < hp_before: coat()
