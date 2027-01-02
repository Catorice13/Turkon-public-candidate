extends RefCounted
## 规则测试用的小场地：四面高墙，里面随便摆摊位（不到 1 米高）和水道（正好 1 米高）。


static func box(battle: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = size
	shape.shape = block
	shape.position = at + Vector3.UP * size.y * 0.5
	body.add_child(shape)
	battle.add_child(body)


static func walls(battle: Node3D, half: Vector2, thick := 0.3) -> void:
	for side: float in [-1.0, 1.0]:
		box(battle, Vector3(side * (half.x + thick * 0.5), 0, 0), Vector3(thick, 3, half.y * 2 + 2))
		box(battle, Vector3(0, 0, side * (half.y + thick * 0.5)), Vector3(half.x * 2 + 2, 3, thick))


static func channel(battle: Node3D, at: Vector3, size: Vector2) -> void:
	box(battle, at, Vector3(size.x, 1.0, size.y))


static func stall(battle: Node3D, at: Vector3, size: Vector2) -> void:
	box(battle, at, Vector3(size.x, 0.9, size.y))


static func noted(battle: Node3D, kind: StringName) -> Array:
	return battle.events.filter(func(e: Dictionary) -> bool: return e.kind == kind)


## 上场就能动手的一只。
static func ready_foe(battle: Node3D, def: Resource, at: Vector3) -> Node3D:
	var foe: Node3D = battle.add_foe(def, at)
	foe.state = foe.State.ROAM
	foe.rest = 0
	foe.target = battle.nearest_fighter(at)
	return foe


## 从 by 那里打它一下。
static func slap(battle: Node3D, foe: Node3D, by: Node3D, amount: float, knockback: float, poise: float) -> bool:
	return battle.deal(foe, by.global_position, amount, knockback, poise, {"action": 0, "strike": -1, "weapon": 0, "source": &"melee", "owner": by, "deed": null})


## 让它马上出某一招。
static func launch(foe: Node3D, id: StringName) -> void:
	for action in foe.def.attacks:
		if action.id == id:
			foe.choose_attack(0.0)
			foe.run = foe.AttackRun.new(action, foe)
			foe.run.kind = &"foe"
			foe._enter(foe.State.ATTACK)
