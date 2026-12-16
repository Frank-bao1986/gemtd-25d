class_name FX3D
extends RefCounted
## 3D 特效层：beam(光束) / ring(扩散环) / burst(爆散) / hit(命中闪光) / vortex(漩涡) / text(飘字)。
## - 程序化特效：mesh 全部共享 + 材质按颜色缓存；beam/hit/text 走对象池。
## - 用户特效：manifest.fx 里填 .tscn 路径 → 实例化用户预制，寿命到自动释放，不再做程序动画。
## 特效用原始帧时推进（不受游戏倍速放大），高倍速下不会闪成一团。

const MAX_EFFECTS := 250

var main: Node
var visuals: GemVisuals
var fx_root: Node3D
var active: Array = []          # {kind,node,t,dur,user,data}
var _beam_pool: Array = []
var _ring_pool: Array = []
var _text_pool: Array = []
var _unit_torus: TorusMesh
var _beam_box: BoxMesh
var _hit_quad: QuadMesh
var _spark_box: BoxMesh

func _init(p_main: Node, p_visuals: GemVisuals, p_root: Node3D) -> void:
	main = p_main; visuals = p_visuals; fx_root = p_root
	_beam_box = BoxMesh.new(); _beam_box.size = Vector3.ONE
	_hit_quad = QuadMesh.new(); _hit_quad.size = Vector2(1.2, 1.2)
	_spark_box = BoxMesh.new(); _spark_box.size = Vector3(0.14, 0.14, 0.14)
	_unit_torus = TorusMesh.new(); _unit_torus.inner_radius = 0.9; _unit_torus.outer_radius = 1.0
	_unit_torus.rings = 32; _unit_torus.ring_segments = 6

func clear() -> void:
	for f in active:
		f["node"].queue_free()
	active.clear()

# ---------- 对外 API ----------
## 光束：池化细盒沿 from→to 拉伸，尾端收细即淡出
func beam(from: Vector3, to: Vector3, col: Color, dur: float = 0.18, w: float = 0.09) -> void:
	if main.quick:return
	if from.distance_to(to)<.001:return
	var um := visuals.fx_user("beam")
	if um != null:
		_push({"kind": "beam", "node": um, "t": 0.0, "dur": dur, "user": true})
		return
	var mi: MeshInstance3D = _beam_pool.pop_back() if not _beam_pool.is_empty() else MeshInstance3D.new()
	if mi.mesh == null:
		mi.mesh = _beam_box
	mi.material_override = visuals.emissive_mat(Color(col.r, col.g, col.b, 0.9))
	var axis := to - from
	var ln := axis.length()
	mi.position = (from + to) * 0.5
	_push({"kind": "beam", "node": mi, "t": 0.0, "dur": dur, "user": false, "w": w})
	# look_at 必须在入树后调用；与 UP 平行时退化，换 up 向量
	var up := Vector3.UP
	if ln > 0.001 and absf(axis.normalized().dot(Vector3.UP)) > 0.999: up = Vector3.FORWARD
	mi.look_at(to + axis.normalized() * 0.001, up)
	mi.scale = Vector3(w, w, maxf(ln, 0.01))

## 折线闪电：拆成小段光束，每段随机抖动
func zap(from: Vector3, to: Vector3, col: Color, dur: float = 0.2) -> void:
	if main.quick:return
	var a := from; var segs := maxi(3, int(from.distance_to(to) / 0.8))
	for i in segs:
		var t := float(i + 1) / float(segs)
		var b := from.lerp(to, t)
		if i < segs - 1:
			b += Vector3(randf_range(-0.22, 0.22), randf_range(0.0, 0.3), randf_range(-0.22, 0.22))
		beam(a, b, col, dur, 0.055)
		a = b

## 地面扩散环（程序化淡出：每实例独立材质调 alpha）
func ring(pos: Vector3, r_cells: float, col: Color, dur: float = 0.7) -> void:
	if main.quick:return
	var um := visuals.fx_user("ring")
	if um != null:
		um.position = pos
		_push({"kind": "ring", "node": um, "t": 0.0, "dur": dur, "user": true})
		return
	var mi: MeshInstance3D = _ring_pool.pop_back() if not _ring_pool.is_empty() else MeshInstance3D.new()
	if mi.mesh == null:
		mi.mesh = _unit_torus
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 1.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.position = pos + Vector3(0, 0.06, 0)
	mi.scale = Vector3(0.15, 0.15, 0.15) * r_cells
	_push({"kind": "ring", "node": mi, "t": 0.0, "dur": dur, "user": false, "r": r_cells, "col": col})

## 爆散：8 块碎片向四周飞 + 下落
func burst(pos: Vector3, col: Color, dur: float = 0.45, r_cells: float = 1.0) -> void:
	if main.quick:return
	var um := visuals.fx_user("burst")
	if um != null:
		um.position = pos
		_push({"kind": "burst", "node": um, "t": 0.0, "dur": dur, "user": true})
		return
	var root := Node3D.new()
	root.position = pos
	var mat := visuals.emissive_mat(Color(col.r, col.g, col.b, 0.95))
	var vels: Array[Vector3] = []
	for i in 8:
		var mi := MeshInstance3D.new()
		mi.mesh = _spark_box
		mi.material_override = mat
		var ang := TAU * float(i) / 8.0 + randf_range(-0.3, 0.3)
		var v := Vector3(cos(ang), randf_range(1.5, 3.2), sin(ang)) * r_cells
		vels.append(v)
		root.add_child(mi)
	_push({"kind": "burst", "node": root, "t": 0.0, "dur": dur, "user": false, "vels": vels})

## 命中闪光：billboard 方形 pop，放大 + 淡出
func hit(pos: Vector3, col: Color, dur: float = 0.3, scale: float = 1.0) -> void:
	if main.quick:return
	var um := visuals.fx_user("hit")
	if um != null:
		um.position = pos
		_push({"kind": "hit", "node": um, "t": 0.0, "dur": dur, "user": true})
		return
	var mi := MeshInstance3D.new()
	mi.mesh = _hit_quad
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, 0.9)
	m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = 1.4
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture=visuals.blob_mat().albedo_texture
	mi.material_override = m
	mi.position = pos
	mi.scale = Vector3.ONE * 0.5 * scale
	_push({"kind": "hit", "node": mi, "t": 0.0, "dur": dur, "user": false, "scale": scale})

## 漩涡：自旋双锥，涨落后收缩
func vortex(pos: Vector3, col: Color, dur: float = 0.55) -> void:
	if main.quick:return
	var um := visuals.fx_user("vortex")
	if um != null:
		um.position = pos
		_push({"kind": "vortex", "node": um, "t": 0.0, "dur": dur, "user": true})
		return
	var root := Node3D.new()
	root.position = pos + Vector3(0, 0.6, 0)
	var mat := visuals.emissive_mat(Color(col.r, col.g, col.b, 0.7))
	var c1 := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.4; cm.bottom_radius = 0.0; cm.height = 1.2
	c1.mesh = cm; c1.material_override = mat; root.add_child(c1)
	var c2 := MeshInstance3D.new(); c2.mesh = cm; c2.material_override = mat
	c2.rotation_degrees = Vector3(180, 0, 0); root.add_child(c2)
	_push({"kind": "vortex", "node": root, "t": 0.0, "dur": dur, "user": false})

## 伤害飘字：池化 Label3D 上浮淡出
func text(pos: Vector3, txt: String, col: Color, font_size: int = 26, dur: float = 0.8) -> void:
	if main.quick:return
	var lbl: Label3D = _text_pool.pop_back() if not _text_pool.is_empty() else Label3D.new()
	lbl.text = txt
	lbl.font_size = font_size
	lbl.pixel_size = 0.008
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(col.r, col.g, col.b, 1.0)
	lbl.outline_size = maxi(6, font_size / 5)
	lbl.position = pos + Vector3(0, 1.0, 0)
	_push({"kind": "text", "node": lbl, "t": 0.0, "dur": dur, "user": false})

func gold_text(pos: Vector3, amount: int) -> void:
	text(pos, "+%d" % amount, Color(1, 0.85, 0.3), 26, 0.6)

# ---------- 内部 ----------
func _push(f: Dictionary) -> void:
	var node: Node3D = f["node"]
	if not node.is_inside_tree():
		fx_root.add_child(node)
	node.visible = true
	active.append(f)
	if active.size() > MAX_EFFECTS:
		var old: Dictionary = active[0]
		active.remove_at(0)
		_recycle(old)

func _recycle(f: Dictionary) -> void:
	var kind := String(f["kind"])
	var node: Node3D = f["node"]
	if bool(f.get("user", false)):
		node.queue_free()
	elif kind == "beam":
		node.visible = false
		_beam_pool.append(node)
	elif kind == "ring":
		node.visible = false
		_ring_pool.append(node)
	elif kind == "text":
		node.visible = false
		_text_pool.append(node)
	else:
		node.queue_free()

## 用原始帧时（raw dt）推进，与游戏倍速无关
func update(raw_dt: float) -> void:
	for i in range(active.size() - 1, -1, -1):
		var f: Dictionary = active[i]
		f["t"] = float(f["t"]) + raw_dt
		var prog := float(f["t"]) / float(f["dur"])
		var node: Node3D = f["node"]
		if prog >= 1.0:
			active.remove_at(i)
			_recycle(f)
			continue
		if bool(f.get("user", false)):
			continue   # 用户特效自己做动画
		var fade := pow(1.0 - prog, 0.65)
		match String(f["kind"]):
			"beam":
				var w := float(f["w"]) * fade
				node.scale.x = w; node.scale.y = w
			"ring":
				var s := lerpf(0.15, 1.0, prog) * float(f["r"])
				node.scale = Vector3(s, s, s)
				var mi := node as MeshInstance3D
				var m: StandardMaterial3D = mi.material_override
				var col: Color = f["col"]
				m.albedo_color = Color(col.r, col.g, col.b, col.a * fade)
				m.emission_energy_multiplier = fade
			"burst":
				var vels: Array = f["vels"]
				var ch: Array = node.get_children()
				for j in ch.size():
					if j >= vels.size(): break
					var v: Vector3 = vels[j]
					ch[j].position = v * float(f["t"]) + Vector3(0, -4.5 * prog * prog, 0)
					var sc := maxf(1.0 - prog, 0.05)
					ch[j].scale = Vector3(sc, sc, sc)
			"hit":
				var s0 := float(f["scale"])
				var sc := (0.5 + prog * 1.1) * s0
				node.scale = Vector3(sc, sc, sc)
				var mi2 := node as MeshInstance3D
				var m2: StandardMaterial3D = mi2.material_override
				m2.albedo_color.a = 0.9 * fade
				m2.emission_energy_multiplier = 1.4 * fade
			"vortex":
				node.rotate_y(raw_dt * 9.0)
				var g := sin(prog * PI)          # 涨落曲线
				var vs := 0.3 + g * 1.1
				node.scale = Vector3(vs, vs, vs)
			"text":
				var lbl := node as Label3D
				lbl.position.y += raw_dt * 1.4
				lbl.modulate.a = fade