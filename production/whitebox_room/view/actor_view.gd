extends Node3D
## 一名玩家的全部画面：身体、武器、牵引、尾迹和脚边水雾。只读战斗状态。

enum Look { MUYE, WEAVER }

const Fighter = preload("res://combat/fighter.gd")
const WeaponView = preload("res://players/look/weapon_view.gd")
const Performer = preload("res://players/look/performer.gd")
const Muye = preload("res://players/look/muye.gd")
const Weaver = preload("res://players/look/weaver.gd")
const SkeletalSkin = preload("res://players/look/skeletal_skin.gd")
const Models = preload("models.gd")
const Wear = preload("../../characters/muye/wear.gd")
const Mannequin = preload("mannequin_skin.gd")
const LinkView = preload("link_view.gd")
const TrailView = preload("trail_view.gd")
const Shades = preload("res://players/look/shades.gd")
const Marks = preload("status/marks.gd")
const MIST = preload("mist.gdshader")

var fighter: Fighter
var look := Look.MUYE
var performer: Performer
var weapon: WeaponView
## 留在原地的墨影，谁要用就调 shades.leave(shape(), 几秒)。
var shades := Shades.new()
## 身上的霜、焦边和青绿晕，和火、雾这些长在哪里。画得比敌人身上轻。
var marks := Marks.new()

var _link: LinkView
var _trail: TrailView
var _mist: MeshInstance3D
var _shape: Array[MeshInstance3D] = []
## 这一段已经留了几道影子。
var _left := 0
var _leg := -1
var _echo: Node3D
var _rig: Skeleton3D
var _ink: StandardMaterial3D
var _way := Vector3.ZERO
var _age := 1.0
## 冻住时整个人停着；被推走的话脚也跟着平移。
var _ice: StandardMaterial3D
var _coat: Material
var _stood := Vector3.ZERO


func setup(target: Fighter, wear: Look) -> void:
	fighter = target
	look = wear
	weapon = WeaponView.new()
	add_child(weapon)
	weapon.setup(fighter, Models.baguette() if fighter.weapon.def.look == &"baguette" else Models.corn())
	var fresh := look == Look.MUYE and Wear.ready()
	performer = Weaver.new() if look == Look.WEAVER else (Wear.performer() if fresh else Muye.new())
	add_child(performer)
	var model := Models.read(Models.MUYE) if look == Look.MUYE and not fresh else null
	if fresh:
		Wear.dress(performer, fighter, weapon)
	elif model != null:
		var skin := SkeletalSkin.new()
		performer.setup(fighter, weapon, skin)
		skin.setup(model)
	else:
		performer.setup(fighter, weapon, Mannequin.new())
	_link = LinkView.new()
	add_child(_link)
	_link.setup(performer, look == Look.WEAVER)
	_trail = TrailView.new()
	add_child(_trail)
	_trail.setup(weapon)
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(1.7, 1.7)
	var paint := ShaderMaterial.new()
	paint.shader = MIST
	paint.set_shader_parameter("strength", 0.26)
	paint.set_shader_parameter("scale", 1.5)
	paint.set_shader_parameter("round_edge", 1.0)
	_mist = Models.part(sheet, paint)
	_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mist)
	add_child(shades)
	marks.setup("玩家 %d %s %d" % [look, fresh, performer.skin.meshes.size()], performer.skin.meshes, _place, 0.62)


func present(delta: float, toward_camera: Vector3) -> void:
	marks.follow(fighter.statuses)
	var still := fighter.frozen > 0
	if still:
		_carry(fighter.global_position - _stood)
	weapon.present(0.0 if still else delta)
	_stood = fighter.global_position
	var reel := _reel if marks.shown[&"nausea"] > 0.0 and not performer.guide.is_valid() else Callable()
	if reel.is_valid():
		performer.guide = reel
	performer.present(0.0 if still else delta)
	if reel.is_valid():
		performer.guide = Callable()
	_dress()
	_link.present(delta, toward_camera)
	_trail.present(delta)
	shades.present(delta)
	_leave_shades()
	_mist.global_position = fighter.global_position + Vector3.UP * 0.10
	if _age < 1.0:
		_age = minf(1.0, _age + delta / 0.38)
		_echo.position = _way * (0.26 + 0.92 * ease(_age, 0.42)) + Vector3.UP * _age * 0.12
		_ink.albedo_color = Color(0.82, 1.0, 0.94, 0.62 * (1.0 - _age * _age))
		_echo.visible = _age < 1.0


# --- 状态 ---------------------------------------------------------------

## 身子站在哪、朝哪。商场里整个人被抬高，也算进来。
func _place() -> Transform3D:
	var facing := fighter.facing
	return Transform3D(Basis(-facing.cross(Vector3.UP), Vector3.UP, facing), fighter.global_position + Vector3.UP * position.y)


## 冻住的时候姿势定着，被推走就连脚一起平移。
func _carry(push: Vector3) -> void:
	if push.is_zero_approx() or push.length() > 1.0:
		return
	for foot in performer._feet:
		foot.at += push
		foot.from += push
		foot.to += push


## 反胃：头慢慢晃，手上不受影响。
func _reel(pose: RefCounted) -> void:
	var much: float = marks.shown[&"nausea"]
	pose.head = Basis(performer.forward, much * 0.17 * sin(performer.clock * 2.6)) * Basis(performer.right, much * 0.08 * sin(performer.clock * 1.7)) * pose.head


## 贴在身上的那一层：冰壳和敌人身上的同一种颜色，薄一些。全退掉以后把这一层拿走。
func _dress() -> void:
	var iced: float = marks.shown[&"freeze"]
	var under: Material = marks.paint if marks.coated() else null
	var coat := under
	if iced > 0.0:
		if _ice == null:
			_ice = Models.paint(Color(0.28, 0.8, 1.0), 0.14)
			_ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_ice.emission_enabled = true
			_ice.emission = Color("3485bd")
			_ice.emission_energy_multiplier = 0.45
		_ice.albedo_color.a = 0.42 * iced
		if _ice.next_pass != under:
			_ice.next_pass = under
		coat = _ice
	if coat != _coat:
		_coat = coat
		for mesh in performer.skin.meshes:
			mesh.material_overlay = coat


## 只复制受击那一刻的姿势，复用网格和骨架，不复制角色逻辑或碰撞。
func afterimage(way: Vector3) -> void:
	var skin := performer.skin
	if _echo == null:
		_echo = Node3D.new()
		add_child(_echo)
		_ink = Models.paint(Color.WHITE, 0.3, 0.3)
		_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		if skin is SkeletalSkin:
			_rig = Skeleton3D.new()
			_echo.add_child(_rig)
			for i in skin.skeleton.get_bone_count():
				_rig.add_bone(skin.skeleton.get_bone_name(i))
				_rig.set_bone_parent(i, skin.skeleton.get_bone_parent(i))
				_rig.set_bone_rest(i, skin.skeleton.get_bone_rest(i))
		for part: MeshInstance3D in skin.meshes:
			var copy := Models.part(part.mesh, _ink)
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_echo.add_child(copy)
			if _rig != null:
				copy.skin = part.skin
				copy.skeleton = copy.get_path_to(_rig)
	_echo.position = Vector3.ZERO
	if _rig != null:
		_rig.global_transform = skin.skeleton.global_transform
		for i in _rig.get_bone_count():
			_rig.set_bone_pose(i, skin.skeleton.get_bone_pose(i))
	for i in skin.meshes.size():
		var copy := _echo.get_child(i + int(_rig != null)) as MeshInstance3D
		copy.global_transform = skin.meshes[i].global_transform
		copy.visible = skin.meshes[i].visible
	_way = way if not way.is_zero_approx() else fighter.facing
	_age = 0.0


## 预热用：不出手也把水幕和水滴画出来。
func show_off() -> void:
	_trail.show_off()
	shades.leave(shape(), 60.0)
	marks.measure()
	marks.shown[&"freeze"] = 1.0
	marks.shown[&"frostbite"] = 1.0
	marks.dress(0.0)
	_dress()


## 只留身子：武器、牵引、尾迹和脚边的雾都收起来。复活演出里倒影那一份用。
func bare(on := true) -> void:
	for node: Node3D in [weapon, _link, _trail, _mist, shades]:
		node.visible = not on


# --- 复活演出来要的几样，见 twin/role.gd ----------------------------------

## 在 home 下面再造一个只有身子的自己，站在水里当倒影。
func double(home: Node) -> Node3D:
	var twin: Node3D = get_script().new()
	home.add_child(twin)
	twin.setup(fighter, look)
	twin.performer.build = performer.build
	twin.bare()
	return twin


func put_away(on: bool) -> void:
	weapon.visible = not on
	_link.visible = not on


func flutter(push: Vector3) -> void:
	if performer.skin.get(&"mantle") != null:
		performer.skin.mantle.breeze = push


## 照着留影用的全部模型：身体加武器。
func shape() -> Array[MeshInstance3D]:
	if _shape.is_empty():
		_shape.assign(performer.skin.meshes)
		_shape.append_array([weapon.model] if weapon.model is MeshInstance3D else [])
		_shape.append_array(weapon.model.find_children("*", "MeshInstance3D", true, false))
	return _shape


## 招式这一段写了要留几道影子，就沿路平均留下，等这一招最后一下打出来再一起散。
func _leave_shades() -> void:
	var run := fighter.run
	if run == null or run.def.segments.is_empty() or run.segment().shades <= 0:
		_leg = -1
		return
	var leg := run.id * 16 + run.segment_index()
	if leg != _leg:
		_leg = leg
		_left = 0
	var now := run.segment()
	# 第一道留在起步的地方，其余沿路平分。
	if _left < now.shades and float(run.segment_clock()) / maxi(now.travel_ticks, 1) >= float(_left) / now.shades + 0.15:
		_left += 1
		shades.leave(shape(), maxf(run.def.strikes[-1].open_tick - run.clock, 0.0) / 60.0 / run.rate)


func snap() -> void:
	if _echo != null:
		_age = 1.0
		_echo.hide()
	marks.clear()
	_dress()
	weapon.snap()
	performer.snap()
	shades.clear()
