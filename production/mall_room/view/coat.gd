extends RefCounted
## 一种表面：颜色、粗糙度、金属度、发光强度，和虚化后还留多少。商场全部用到的都列在这里。

const Self = preload("coat.gd")

var color := Color.WHITE
## 粗糙度、金属度。
var a := Vector2.ZERO
## 发光、虚化后的残留。
var b := Vector2.ZERO


func _init(tint: Color, rough := 0.4, metal := 0.0, glow := 0.0, keep := 0.04) -> void:
	color = tint
	a = Vector2(rough, metal)
	b = Vector2(glow, keep)


static func lamp(tint: Color, power := 3.0) -> Self:
	return Self.new(tint, 0.5, 0.0, power, 0.01)


## 细灯带：虚化后仍看得见，勾出墙和楼板的边。
static func strip(tint: Color, power := 3.0) -> Self:
	return Self.new(tint, 0.5, 0.0, power, 0.34)


static func paint(tint: Color, rough := 0.4) -> Self:
	return Self.new(tint, rough)


## 白墙板、深色石材、拉丝钢、黑胶、深色吊顶。棱边和金属在虚化后留得多一些，墙的轮廓还看得见。
static var white := Self.new(Color("e6e8ec"), 0.32)
static var trim := Self.new(Color("d3d7dd"), 0.26, 0.0, 0.0, 0.18)
## 楼板边：和压条同色，但整条横在乘梯的人腿前，要淡得干净，位置由底下那条灯勾出来。
static var edge := Self.new(Color("d3d7dd"), 0.26)
static var stone := Self.new(Color("20242c"), 0.16, 0.0, 0.0, 0.16)
static var steel := Self.new(Color("b9c0c9"), 0.27, 0.92, 0.0, 0.20)
static var dark_steel := Self.new(Color("4b525c"), 0.34, 0.85, 0.0, 0.14)
static var rubber := Self.new(Color("121318"), 0.42, 0.0, 0.0, 0.30)
static var black := Self.new(Color("16181e"), 0.38, 0.0, 0.0, 0.14)
static var wood := Self.new(Color("b98a5c"), 0.48)
static var leaf := Self.new(Color("3f7f45"), 0.5)
static var leaf_tip := Self.new(Color("86bd58"), 0.45)
static var soil := Self.new(Color("3b2c24"), 0.9)
static var warm := strip(Color("ffd49a"), 2.6)
static var cool := strip(Color("bfe2ff"), 2.4)
