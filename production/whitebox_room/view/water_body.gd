extends RefCounted
## 一片水。场地造一份，写明自己盖住哪里、水面多高、什么颜色、是深水还是薄薄一层，交给 pond.gd 登记。
## 做得到的本事填成函数，做不到的空着，调用的地方会安静跳过。

## 这片水属于谁。它离开场景树，这片水就自动注销。
var owner: Node
## 这一点是不是水：给世界坐标，返回离水边多少米，正的在水里；只分得清是不是，就返回 1 和 -1。
var covers := Callable()
## 水面的世界高度。
var level := 0.0
## 开在上面的花，底下那点影子用什么颜色。
var tint := Color("27505c")
## 深水里花漂着；薄薄一层时贴着地长，个头小一点。
var deep := true
## 整个场地都踩在水面上。首领的水浪、碎渣、笔触据此改画法，只有真的整片都是镜面才能开。
var whole := false
## 起涟漪：(位置, 大约多大, 几秒后)。
var ripple := Callable()
## 让一圈地方静下来：(位置, 半径, 几成)。每一步都要重说，不说就自己恢复。
var hush := Callable()
## 给特效的材质换上这片水的颜色：(材质, 着色器名字)。
var dress := Callable()
## 照着这间房的平面反射镜头，见 morning_room/view/mirror.gd。没有就空着。
var mirror: SubViewport


func _init(of: Node) -> void:
	owner = of


func alive() -> bool:
	return is_instance_valid(owner) and owner.is_inside_tree()


func depth_at(at: Vector3) -> float:
	return covers.call(at) if covers.is_valid() else -1.0
