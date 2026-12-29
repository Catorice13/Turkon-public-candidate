extends Node
## 大切换的过场：先把画面完全盖住，动画期间分帧准备下一个场景，全部备好才放行。
## 进大厅、开一局、进下一层都用它。准备得慢，动画就多播一会儿，不会提前露出场景。
##
## curtain 是播动画的节点，由各主题或界面提供，需要实现：
##   close()、open()          开始盖上、开始揭开
##   closed()、opened() -> bool   已经完全盖住、已经完全揭开
##   show_progress(ratio)     准备到几成
##
## 准备工作写成 [名称, Callable] 的列表。Callable 的返回值：
##   null 或 DONE    做完了，这一帧还有余量就接着做下一件
##   NEXT_FRAME      做完了，但要等这一帧画出来再继续（预热材质时用）
##   AGAIN           还没做完，下一帧再叫一次（等别的线程、等编译时用）
##   Array           做完了，并在后面插入这些新的工作

enum { DONE, NEXT_FRAME, AGAIN }

## 每帧最多花多少毫秒做准备，剩下的留给动画。单件超过这个数时只能整件做完。
const BUDGET_MS := 5.0

## 动画至少播这么久，免得快的电脑上一闪而过。
var least_seconds := 1.8
var curtain: Node
## 正在过场，规则应当停下。
var busy := false
## 画面已经完全盖住。只有这期间才允许拆旧场景、搭新场景。
var covered := false
## 最近一次过场的记录，供日志使用：seconds、frames、worst_ms、jobs、
## slowest（最慢的几件工作）、stalls（停得最久的几帧，和那一帧之前刚做完的工作）。
var report := {}

var _last_job := ""


## 用 await 等它走完。jobs 在画面盖住之后才执行，ready 在揭开之前调用一次。
func run(jobs: Array[Array], ready := Callable()) -> void:
	assert(not busy, "上一次过场还没走完")
	busy = true
	var began := Time.get_ticks_usec()
	report = {"worst_ms": 0.0, "frames": 0, "jobs": 0, "slowest": [], "stalls": []}
	_last_job = "盖住画面"
	curtain.show_progress(0.0)
	curtain.close()
	while not curtain.closed():
		await _frame()
	covered = true
	await _work(jobs.duplicate())
	while (Time.get_ticks_usec() - began) / 1000000.0 < least_seconds:
		await _frame()
	report.seconds = (Time.get_ticks_usec() - began) / 1000000.0
	if ready.is_valid():
		ready.call()
	# 新场景先在幕布后面完整画一帧。
	await _frame()
	await _frame()
	covered = false
	curtain.open()
	busy = false


func _work(jobs: Array[Array]) -> void:
	var done := 0
	while not jobs.is_empty():
		var from := Time.get_ticks_usec()
		while not jobs.is_empty():
			var job: Array = jobs.pop_front()
			var began := Time.get_ticks_usec()
			var result: Variant = job[1].call()
			_note(report.slowest, job[0], (Time.get_ticks_usec() - began) / 1000.0)
			_last_job = job[0]
			if result is int and result == AGAIN:
				jobs.push_front(job)
				break
			done += 1
			if result is Array:
				for i in result.size():
					jobs.insert(i, result[i])
			if (result is int and result == NEXT_FRAME) or (Time.get_ticks_usec() - from) / 1000.0 >= BUDGET_MS:
				break
		curtain.show_progress(float(done) / maxf(done + jobs.size(), 1.0))
		await _frame()
	report.jobs = done


func _frame() -> void:
	var from := Time.get_ticks_usec()
	await get_tree().process_frame
	var ms := (Time.get_ticks_usec() - from) / 1000.0
	report.frames += 1
	report.worst_ms = maxf(report.worst_ms, ms)
	_note(report.stalls, _last_job, ms)


## 记下最慢的几件，日志里能看出时间花在哪。
static func _note(table: Array, label: String, ms: float) -> void:
	for row: Array in table:
		if row[0] == label:
			row[1] = maxf(row[1], ms)
			ms = -1.0
	if ms >= 0.0:
		table.append([label, ms])
	table.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	if table.size() > 5:
		table.resize(5)


## 把一件纯计算放到别的线程，算完把结果交给 receive。receive 可以返回后续工作。
static func in_background(label: String, compute: Callable, receive: Callable) -> Array:
	var box := {}
	# 后台可能比 add_task 返回得更早。任务号只由主线程写，结果单独存，等待完成后才读。
	var made := [null]
	return [label, func() -> Variant:
		if not box.has("task"):
			box.task = WorkerThreadPool.add_task(func() -> void: made[0] = compute.call(), true, label)
			return AGAIN
		if not WorkerThreadPool.is_task_completed(box.task):
			return AGAIN
		WorkerThreadPool.wait_for_task_completion(box.task)
		return receive.call(made[0])]


## 分帧释放一整棵树：每次放掉一个子节点，最后放掉根。
static func release(label: String, root: Node) -> Array:
	return [label, func() -> Variant:
		if not is_instance_valid(root):
			return DONE
		if root.get_child_count() == 0:
			root.free()
			return DONE
		root.get_child(root.get_child_count() - 1).free()
		return [[label, release(label, root)[1]]]]
