extends RefCounted
## 无画面测试共用的搭建与断言。

const Session = preload("res://rooms/floor_session.gd")
const Fighter = preload("res://combat/fighter.gd")
const WeaponInstance = preload("res://combat/weapon_instance.gd")
const InputFrame = preload("res://combat/input_frame.gd")
const PartyFrame = preload("res://combat/party_frame.gd")
const Battle = preload("res://combat/battle.gd")
const FoeDef = preload("res://combat/data/foe_def.gd")
const Rule = preload("res://combat/triggers/trigger_rule.gd")
const Tags = preload("res://combat/triggers/tags.gd")
const Items = preload("../items/all.gd")
const Stage = preload("../stage.gd")
const BODY = preload("res://combat/content/fighter_default.tres")
const BAGUETTE = preload("res://combat/content/baguette.tres")
const CORN = preload("res://combat/content/corn.tres")
const BUN = preload("res://combat/content/bun.tres")
const JIAO = preload("res://combat/content/jiao.tres")

var tree: SceneTree
var failures := 0
var checks := 0


func _init(owner: SceneTree) -> void:
	tree = owner


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("  %s %s" % ["通过" if ok else "失败", what])


func finish(title: String) -> void:
	print("%s：%d 项检查，%d 项失败" % [title, checks, failures])
	tree.quit(1 if failures > 0 else 0)


func open(weapons: Array, seed_value := 7) -> Session:
	var session := Session.new()
	session.battle.rng.seed = seed_value
	tree.root.add_child(session)
	Stage.new().build(session)
	for i in weapons.size():
		var fighter := Fighter.new()
		fighter.setup(i, BODY, WeaponInstance.new(weapons[i]))
		session.battle.add_fighter(fighter, session.start_points[i])
	return session


func close(session: Session) -> void:
	session.queue_free()


## 没有墙的空场，几名玩家相隔 gap 米。只测规则时比整间房快得多。
func field(weapons: Array, gap := 30.0, seed_value := 7) -> Battle:
	var battle := Battle.new()
	battle.shared_view = false
	battle.rng.seed = seed_value
	tree.root.add_child(battle)
	for i in weapons.size():
		var fighter := Fighter.new()
		fighter.setup(i, BODY, WeaponInstance.new(weapons[i]))
		battle.add_fighter(fighter, Vector3(i * gap, 0, 0))
	return battle


## 打不动、不还手的靶子。它不是木桩，奖励照给。
func target(battle: Battle, at: Vector3, hp := 1e6) -> Node3D:
	var def := FoeDef.new()
	def.max_hp = hp
	def.poise = 1e9
	def.radius = 0.5
	def.rooted = true
	def.look = &"bun"
	var foe := battle.add_foe(def, at)
	foe.state = foe.State.ROAM
	return foe


func frame(move := Vector3.ZERO, aim := Vector3.ZERO) -> InputFrame:
	var f := InputFrame.new()
	f.move = move.limit_length(1.0)
	f.aim = aim
	return f
