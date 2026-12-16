class_name GemGrid
## 网格 + 途经点分段寻路 + 迷宫合法性校验
## 规则来源：原版宝石TD —— 4向移动；角对角墙不可穿越（4向BFS天然满足）；
## 怪物必须按顺序经过 起点→5途经点→终点；飞行怪走直线。

const DX := [0, 0, -1, 1]
const DY := [-1, 1, 0, 0]

var cols: int
var rows: int
var spawn: Vector2i
var exit_pt: Vector2i
var waypoints: Array[Vector2i]   # 含首尾：[spawn, wp1..wp5, exit]
var blocked: Dictionary = {}     # Vector2i -> true（宝石或石块）
var version := 0                 # 阻挡布局版本号：每次变更 +1，外部据此缓存路径

# 一维阻挡表（0=空 1=障碍 2=出生/终点）：BFS 与绘制热路径都查它，避免每格哈希 + Vector2i 构造
var _wall := PackedByteArray()
# BFS 复用缓冲：时间戳代替 Dictionary/清空
var _seen := PackedInt32Array()
var _prev := PackedInt32Array()
var _stamp := 0

func setup(map: Dictionary) -> void:
	cols = int(map["size"][0]); rows = int(map["size"][1])
	spawn = Vector2i(map["spawn"][0], map["spawn"][1])
	exit_pt = Vector2i(map["exit"][0], map["exit"][1])
	waypoints = [spawn]
	for w in map["waypoints"]:
		waypoints.append(Vector2i(w[0], w[1]))
	waypoints.append(exit_pt)
	_rebuild_wall()

func _rebuild_wall() -> void:
	_wall.resize(cols * rows)
	_wall.fill(0)
	for c in blocked:
		_wall[c.y * cols + c.x] = 1
	_wall[spawn.y * cols + spawn.x] = 2
	_wall[exit_pt.y * cols + exit_pt.x] = 2

func is_blocked(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= cols or c.y >= rows: return false
	return _wall[c.y * cols + c.x] != 0

func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < cols and c.y < rows

func set_block(c: Vector2i, on: bool) -> void:
	if on: blocked[c] = true
	else: blocked.erase(c)
	if _wall.size() == cols * rows:
		_wall[c.y * cols + c.x] = 1 if on else 0
	version += 1

## 清空全部阻挡（重开一局用）；直接 blocked.clear() 会让一维表失效
func reset_blocks() -> void:
	blocked.clear()
	_rebuild_wall()
	version += 1

## BFS 最短路（4向）。返回格子序列；不可达返回空数组
## 性能要点：出队用 head 游标（不用 pop_front 的 O(n) 搬移）；
## seen/prev 用 PackedInt32Array + 时间戳（不用 Dictionary，也不每格 new 数组）
func bfs(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var n := cols * rows
	if _seen.size() != n:
		_seen.resize(n)
		_prev.resize(n)
	if _wall.size() != n:
		_rebuild_wall()
	_stamp += 1
	var st := _stamp
	var toi := to.y * cols + to.x
	var start := from.y * cols + from.x
	_seen[start] = st
	_prev[start] = -1
	var q := PackedInt32Array()
	q.append(start)
	var head := 0
	while head < q.size():
		var cur: int = q[head]
		head += 1
		if cur == toi:
			var path: Array[Vector2i] = []
			var k := cur
			while k >= 0:
				@warning_ignore("integer_division")
				path.push_front(Vector2i(k % cols, int(k / cols)))
				k = _prev[k]
			return path
		var cx: int = cur % cols
		@warning_ignore("integer_division")
		var cy: int = int(cur / cols)
		for d in 4:
			var nx: int = cx + DX[d]
			var ny: int = cy + DY[d]
			if nx < 0 or ny < 0 or nx >= cols or ny >= rows: continue
			var ni: int = ny * cols + nx
			if _seen[ni] == st: continue
			if ni != toi and _wall[ni] != 0: continue
			_seen[ni] = st
			_prev[ni] = cur
			q.append(ni)
	return []

## 全线路径 = 各途经点分段拼接（去重接缝）
func full_path() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in range(waypoints.size() - 1):
		var seg := bfs(waypoints[i], waypoints[i + 1])
		if seg.is_empty(): return []
		if out.size() > 0: seg.remove_at(0)
		out.append_array(seg)
	return out

## 放置校验：假设 c 被占用后，所有分段仍可达
func placement_ok(c: Vector2i) -> bool:
	if not in_bounds(c) or is_blocked(c) or waypoints.has(c): return false
	set_block(c, true)
	var ok := not full_path().is_empty()
	set_block(c, false)
	return ok
