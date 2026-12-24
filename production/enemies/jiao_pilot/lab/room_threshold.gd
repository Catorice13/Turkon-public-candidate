extends Node3D
## The chamber boundary and its west passage use the same dimensions for movement and art.

const GATE_X := -5.18
const CORRIDOR_WEST := -9.45
const CENTER_Z := .20
const HALF_WIDTH := 1.04
const GATE_DEPTH := .20
const HERO_RADIUS := .29
const INSIDE_EDGE := GATE_X + GATE_DEPTH * .5 + HERO_RADIUS + .015
const OUTSIDE_EDGE := GATE_X - GATE_DEPTH * .5 - HERO_RADIUS - .015
const GATE_HEIGHT := 1.48

var barrier: StaticBody3D
var door := Node3D.new()
var elevation := 0.
var sealed := false

func _ready() -> void:
	var length := GATE_X - CORRIDOR_WEST
	var middle := (CORRIDOR_WEST + GATE_X) * .5
	var stone := Color("717f6b")
	var stone_light := Color("919b81")
	var joinery := Color("3f554b")
	var warm := Color("bc9c64")
	box(self, Vector3(middle,-.24,CENTER_Z), Vector3(length + .22,.43,HALF_WIDTH * 2. + .36), stone)
	for column in 8:
		var slab_x := CORRIDOR_WEST + (column + .5) * length / 8.
		for row in 2:
			var hue := [Color("aaa98c"),Color("b6b294"),Color("a2a68e")][(column * 2 + row) % 3] as Color
			box(self, Vector3(slab_x,-.054,CENTER_Z + (row - .5)*HALF_WIDTH),
				Vector3(length/8. - .021,.10,HALF_WIDTH - .023), hue)
	for side: float in [-1.,1.]:
		var seam := CENTER_Z + side * HALF_WIDTH
		var rail_z := seam + side * .10
		box(self, Vector3(middle,.095,rail_z), Vector3(length,.26,.20), stone)
		box(self, Vector3(middle,.222,rail_z), Vector3(length,.055,.23), stone_light)
		wall_box(Vector3(middle,.79,rail_z), Vector3(length,1.58,.20))
		# Low masonry continues from the jamb to the edge of the walkable chamber.
		box(self, Vector3(GATE_X,.16,seam + side*.57), Vector3(.35,.38,1.14), stone)
		box(self, Vector3(GATE_X,.36,seam + side*.57), Vector3(.39,.075,1.14), stone_light)
		wall_box(Vector3(GATE_X,.8,seam + side*1.9),Vector3(GATE_DEPTH,1.6,3.8))
		box(self, Vector3(GATE_X,.39,rail_z), Vector3(.43,.82,.23), joinery)
		box(self, Vector3(GATE_X,.82,rail_z), Vector3(.49,.10,.28), warm)
	box(self, Vector3(GATE_X,.014,CENTER_Z), Vector3(.41,.026,HALF_WIDTH * 2.), joinery)
	box(self, Vector3(CORRIDOR_WEST - .12,.095,CENTER_Z), Vector3(.22,.26,HALF_WIDTH * 2. + .40), stone)

	barrier = wall_box(Vector3(GATE_X,.8,CENTER_Z),Vector3(GATE_DEPTH,1.6,HALF_WIDTH * 2.))
	barrier.name = "PassageSealCollider"
	barrier.collision_layer = 0
	add_child(door)
	for slat in 9:
		var z := CENTER_Z + (slat - 4.) * .23
		var tint := joinery.lightened(.055 * (slat % 3))
		box(door, Vector3(GATE_X,GATE_HEIGHT*.5,z), Vector3(.14,GATE_HEIGHT,.205), tint)
	box(door, Vector3(GATE_X,.20,CENTER_Z), Vector3(.19,.085,HALF_WIDTH * 2.), stone_light)
	box(door, Vector3(GATE_X,GATE_HEIGHT - .17,CENTER_Z), Vector3(.19,.092,HALF_WIDTH * 2.), warm)
	update_door()

func seal(enabled: bool) -> void:
	sealed = enabled
	barrier.collision_layer = 2 if sealed else 0

func advance_visual() -> void:
	elevation = move_toward(elevation,1. if sealed else 0.,1./30.)
	update_door()

func update_door() -> void:
	door.visible = elevation > 0.
	door.position.y = -GATE_HEIGHT * (1. - smoothstep(0.,1.,elevation))

func wall_box(center: Vector3, size: Vector3) -> StaticBody3D:
	var solid := StaticBody3D.new()
	solid.collision_layer = 2
	solid.collision_mask = 0
	var column := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	column.shape = shape
	solid.add_child(column)
	solid.position = center
	add_child(solid)
	return solid

func box(parent: Node3D, center: Vector3, size: Vector3, color: Color) -> void:
	var block := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var pigment := StandardMaterial3D.new()
	pigment.albedo_color = color
	pigment.roughness = .96
	block.mesh = mesh
	block.material_override = pigment
	block.position = center
	parent.add_child(block)
