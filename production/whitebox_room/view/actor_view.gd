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


## 预热用：不出手也把水幕和水滴画出来。
func show_off() -> void:
	_trail.show_off()


func snap() -> void:
	weapon.snap()
	performer.snap()
