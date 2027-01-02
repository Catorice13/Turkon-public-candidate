extends "res://crossing/warm_up.gd"
## 占位外观的预热：每种敌人、飞行物、角色和特效怎样摆出来给显卡看。
## 清单由 res://crossing/warm_up.gd 从数据里自动收集，新加的内容不用在这里登记。

const Fighter = preload("res://combat/fighter.gd")
const Foe = preload("res://combat/foe.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
const ShotDef = preload("res://combat/data/shot_def.gd")
const BeamDef = preload("res://combat/data/beam_def.gd")
const ShockwaveDef = preload("res://combat/data/shockwave_def.gd")
const Sauces = preload("res://combat/content/sauces/all.gd")
const WeaponInstance = preload("res://combat/weapon_instance.gd")
const ActorView = preload("view/actor_view.gd")
const FoeView = preload("view/foe_view.gd")
const SauceView = preload("view/sauce_view.gd")
const BeamView = preload("view/beam_view.gd")
const Models = preload("view/models.gd")
const Surf = preload("view/surf.gd")
const Fighting = preload("view/sushi_view.gd")
const GATE = preload("view/gate_mist.gdshader")
const DT := 1.0 / 60.0
## 每种弹丸先备好的枚数。
const SHOTS := 12

## 进层后才有可能拿到的道具。只准备表现，不给玩家发道具。
var available_items: Array = []
var _room: Node3D
var _stock: Array[Array] = []


func _init(room: Node3D) -> void:
	_room = room
	if "mall_items" in OS.get_cmdline_user_args():
		available_items = room.MALL_ITEMS


## sources 是会用到的全部数据：武器、道具、各房间的敌人，随便怎么嵌套。
func gather(sources: Array) -> Array[Array]:
	if not available_items.is_empty():
		sources = sources + [available_items]
		# 真珠只在发射前生成变体，数据表里没有独立的弹丸。
		if available_items.any(func(rule): return rule.effect == &"pearl") and once(&"pearl_variant"):
			var pearl := ShotDef.new()
			pearl.look = &"pearl"
			sources.append(pearl)
	# 酱随时可能换上，每个场景都带着它们一起预热。
	var out := from_data(sources + [Sauces.ALL], {FoeDef: ["敌人", _foe], ShotDef: ["飞行物", _shot], BeamDef: ["光束", _beam], ShockwaveDef: ["冲击波", _wave]})
	for look: ActorView.Look in ActorView.Look.values():
		for weapon: Resource in _room.WEAPONS:
			# 新旧两版都备好，按 V 切换时也不卡。
			for fresh: bool in [true, false]:
				if once([look, weapon, fresh]):
					out.append(["角色 %d 用%s%s" % [look + 1, weapon.label, "" if fresh else "（旧版）"], _actor.bind(look, weapon, fresh)])
	if once(&"effects"):
		out.append(["命中火花、光带和数字", func(shelf: Node3D, at: Vector3) -> void: _room.effects.show_off(shelf.global_position + at)])
		out.append(["门上的雾", _gate])
		if _room.sushi != null:
			for party in find(sources, _room.SushiPartyDef):
				for def: FoeDef in party.roster:
					if once(def):
						out.append(["敌人 " + def.label, _foe.bind(def)])
			out.append(["泗寿司的飞行物、浪和果汁", func(shelf: Node3D, at: Vector3) -> void: _room.sushi.show_off(shelf.global_position + at)])
	return out


## 看完了，把借来的弹丸和特效收回去。
func finish() -> void:
	for pair in _stock:
		_room.effects.put_back(pair[0], pair[1])
	_stock.clear()
	_room.effects.rest()
	if _room.sushi != null:
		_room.sushi.put_away()


func _foe(shelf: Node3D, at: Vector3, def: FoeDef) -> void:
	if def.look in Fighting.LOOKS or def.look == &"roe_shade":
		# 寿司放出来的小东西由 sushi_view.gd 一起备好。
		return
	var foe: Foe = def.behavior.new() if def.behavior != null else Foe.new()
	foe.setup(def, RandomNumberGenerator.new())
	foe.collision_layer = 0
	shelf.add_child(foe)
	var view := FoeView.new()
	shelf.add_child(view)
	view.setup(foe)
	view.position = at
	view.show_off(available_items.any(func(rule): return rule.effect == &"snow"))


func _shot(shelf: Node3D, at: Vector3, def: ShotDef) -> void:
	# Each friendly phantom contains four model copies. Stock one per player; the pool can grow.
	var count := 4 if def.look == &"ally_phantom" else (2 if def.charge_ticks > 0 else SHOTS)
	var nodes: Array[Node3D] = _room.effects.stock(def, count)
	if def.trail_ticks > 0:
		var material := ShaderMaterial.new()
		material.shader = preload("view/slide.gdshader")
		shelf.add_child(Models.part(PlaneMesh.new(), material, at))
	for i in nodes.size():
		nodes[i].global_position = shelf.global_position + at + Vector3(0.05 * i, 0.72, 0)
	_stock.append([def, nodes])


func _actor(shelf: Node3D, at: Vector3, look: ActorView.Look, weapon: Resource, fresh: bool) -> void:
	var worn := ActorView.Wear.fresh
	ActorView.Wear.fresh = fresh
	var fighter := Fighter.new()
	fighter.setup(0, _room.BODY, WeaponInstance.new(weapon))
	fighter.weapon.season(Sauces.ALL.slice(0, weapon.slots()))
	fighter.collision_layer = 0
	shelf.add_child(fighter)
	fighter.position = at
	var view := ActorView.new()
	shelf.add_child(view)
	view.setup(fighter, look)
	if available_items.any(func(rule): return rule.effect == &"transfer"):
		view.afterimage(Vector3.RIGHT)
	view.present(DT, _room.camera.global_basis.z)
	view.show_off()
	var coat := SauceView.new()
	view.add_child(coat)
	coat.setup(fighter, view.weapon)
	ActorView.Wear.fresh = worn


func _beam(shelf: Node3D, at: Vector3, def: BeamDef) -> void:
	var view := BeamView.new()
	shelf.add_child(view)
	var from := shelf.global_position + at + Vector3.UP
	view.aim(from, from + Vector3.RIGHT * 0.6, def.radius, def.look)
	view.present(0.0)


func _wave(shelf: Node3D, at: Vector3, _def: ShockwaveDef) -> void:
	for node: MeshInstance3D in Surf.make():
		shelf.add_child(node)
		node.position = at
		node.show()


func _gate(shelf: Node3D, at: Vector3) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = GATE
	paint.set_shader_parameter("amount", 1.0)
	var curtain := Models.part(QuadMesh.new(), paint, at + Vector3.UP * 0.5)
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shelf.add_child(curtain)
