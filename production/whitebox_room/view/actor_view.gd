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
const MIST = preload("mist.gdshader")

var fighter: Fighter
var look := Look.MUYE
var performer: Performer
var weapon: WeaponView

var _link: LinkView
var _trail: TrailView
var _mist: MeshInstance3D
var _echo: Node3D
var _rig: Skeleton3D
var _ink: StandardMaterial3D
var _way := Vector3.ZERO
var _age := 1.0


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


func present(delta: float, toward_camera: Vector3) -> void:
	weapon.present(delta)
	performer.present(delta)
	_link.present(delta, toward_camera)
	_trail.present(delta)
	_mist.global_position = fighter.global_position + Vector3.UP * 0.10
	if _age < 1.0:
		_age = minf(1.0, _age + delta / 0.38)
		_echo.position = _way * (0.26 + 0.92 * ease(_age, 0.42)) + Vector3.UP * _age * 0.12
		_ink.albedo_color = Color(0.82, 1.0, 0.94, 0.62 * (1.0 - _age * _age))
		_echo.visible = _age < 1.0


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


func snap() -> void:
	if _echo != null:
		_age = 1.0
		_echo.hide()
	weapon.snap()
	performer.snap()
