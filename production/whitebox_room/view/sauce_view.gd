extends Node3D
## 一名玩家武器上的酱：外面裹的那一层，以及从武器喷出去的光束。
## 挂在角色画面下面，跟着它一起抬高、一起换掉。只读战斗状态。

const Fighter = preload("res://combat/fighter.gd")
const Battle = preload("res://combat/battle.gd")
const WeaponView = preload("res://players/look/weapon_view.gd")
const SeasoningDef = preload("res://combat/data/seasoning_def.gd")
const BeamView = preload("beam_view.gd")
const COAT = preload("sauce_coat.gdshader")
const NONE := Color(0, 0, 0, 0)

var fighter: Fighter
var weapon: WeaponView
var _coat := ShaderMaterial.new()
var _pieces: Array[GeometryInstance3D] = []
var _beam := BeamView.new()


func setup(target: Fighter, view: WeaponView) -> void:
	fighter = target
	weapon = view
	add_child(_beam)
	_coat.shader = COAT
	var ends := Vector2(INF, -INF)
	for piece: GeometryInstance3D in weapon.model.find_children("*", "GeometryInstance3D", true, false):
		_pieces.append(piece)
		var box := _within(piece) * piece.get_aabb()
		ends = Vector2(minf(ends.x, box.position.z), maxf(ends.y, box.end.z))
	if weapon.model is GeometryInstance3D:
		_pieces.append(weapon.model)
		ends = Vector2(weapon.model.get_aabb().position.z, weapon.model.get_aabb().end.z)
	_coat.set_shader_parameter("ends", ends)
	dress()


## 零件相对武器根部的位置。
func _within(piece: Node3D) -> Transform3D:
	var out := piece.transform
	var up := piece.get_parent()
	while up != weapon.model and up is Node3D:
		out = up.transform * out
		up = up.get_parent()
	return out


## 换过酱以后调用。
func dress() -> void:
	var tints := PackedColorArray()
	var specks := PackedColorArray()
	for i in 3:
		var sauce: SeasoningDef = fighter.weapon.sauces[i] if i < fighter.weapon.sauces.size() else null
		tints.append(sauce.color if sauce != null else NONE)
		specks.append(sauce.speck if sauce != null else NONE)
	_coat.set_shader_parameter("tints", tints)
	_coat.set_shader_parameter("specks", specks)
	var bare := fighter.weapon.sauces.all(func(s: SeasoningDef) -> bool: return s == null)
	for piece in _pieces:
		piece.material_overlay = null if bare else _coat


func present(delta: float, battle: Battle) -> void:
	for beam in battle.beams:
		if beam.run.owner == fighter:
			# 从武器尖端喷出，高度跟着武器。
			var level := weapon.tip.y
			_beam.aim(weapon.tip, Vector3(beam.to.x, level, beam.to.z), beam.strike.beam.radius, beam.strike.beam.look)
	_beam.present(delta)


func _process(_delta: float) -> void:
	# 到这里武器已经摆到最终位置，包括整体抬高。
	_coat.set_shader_parameter("to_weapon", weapon.model.global_transform.affine_inverse())
