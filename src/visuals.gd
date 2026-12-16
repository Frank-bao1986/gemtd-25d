class_name GemVisuals
extends RefCounted
## 3D 视觉工厂：所有实体模型的唯一出口。
## 规则：manifest（data/model_manifest.json）里填了 res:// 路径 → 实例化用户模型；
##      没填 / 文件不存在 → 程序化基础模型。用户后期放 .glb 进 models/ 即无缝替换。
## 约定：实体节点树根一定是 Node3D，且必须有一个子节点叫 "Model"（渲染主体）。
##      血条、等级环、状态标记等程序化挂件由主逻辑挂在根上，与 Model 互不影响。

var main: Node                 # 宿主（main3d），用于取数据
var manifest: Dictionary = {}
var _pigments: Array[ShaderMaterial] = []
var _scene_cache: Dictionary = {}   # path -> PackedScene
var _mat_cache: Dictionary = {}     # "kind|r,g,b" -> material

# 基础共享网格
var _box_mesh: BoxMesh
var _gem_mesh: ArrayMesh
var _capsule_mesh: CapsuleMesh
var _sphere_mesh: SphereMesh
var _cone_mesh: CylinderMesh
var _torus_mesh: TorusMesh
var _quad_mesh: QuadMesh

func _init(p_main: Node) -> void:
	main = p_main
	var f := FileAccess.open("res://data/model_manifest.json", FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary: manifest = parsed
	for jewel in [false,true]:
		var pigment:=ShaderMaterial.new()
		pigment.shader=preload("res://src/tempera.gdshader")
		pigment.set_shader_parameter("brush",preload("res://art/glade.png"))
		pigment.set_shader_parameter("jewel",jewel)
		_pigments.append(pigment)
	_build_base_meshes()

# ---------- manifest 查询 ----------
func _model_spec(section: String, key: String) -> Variant:
	var sec: Variant = manifest.get(section, null)
	if sec == null or not (sec is Dictionary): return null
	var v: Variant = (sec as Dictionary).get(key, null)
	if v == null: return null
	if v is String:
		return {"path": v, "scale": 1.0, "y": 0.0} if (v as String) != "" else null
	if v is Dictionary and (v as Dictionary).has("path"):
		return {"path": String(v["path"]), "scale": float(v.get("scale", 1.0)), "y": float(v.get("y", 0.0))}
	return null

## 尝试实例化用户模型；成功返回配好缩放的 Node3D，失败返回 null
func _try_user_model(spec: Variant) -> Node3D:
	if spec == null: return null
	var path := String(spec["path"])
	# 容错：漏写 res:// 前缀时自动补全（"models/ruby.glb" → "res://models/ruby.glb"）
	if path != "" and not path.begins_with("res://") and not path.begins_with("user://"):
		path = "res://" + path
	if path == "" or not ResourceLoader.exists(path): return null
	var ps: PackedScene = _scene_cache.get(path, null)
	if ps == null:
		ps = load(path) as PackedScene
		if ps == null: return null
		_scene_cache[path] = ps
	var inst := ps.instantiate()
	if not (inst is Node3D): return null
	var n: Node3D = inst
	n.scale = Vector3.ONE * float(spec.get("scale",1.0))
	n.position = Vector3(0, float(spec.get("y",0.0)), 0)
	paint_model(n)
	return n

# Only Forge GLBs opt into the shared palette. User models retain their materials.
func paint_model(n:Node3D):
	for mi in _mesh_instances(n):
		for s in mi.mesh.get_surface_count():
			var mat:=mi.mesh.surface_get_material(s)
			if mat and mat.resource_name=="Tempera":
				mi.set_surface_override_material(s,_pigments[1 if mi.name in ["Prism","Orbit"] else 0])

# ---------- 基础网格 ----------
func _build_base_meshes() -> void:
	_box_mesh = BoxMesh.new(); _box_mesh.size = Vector3.ONE
	_capsule_mesh = CapsuleMesh.new(); _capsule_mesh.radius = 0.28; _capsule_mesh.height = 0.9
	_sphere_mesh = SphereMesh.new(); _sphere_mesh.radius = 0.42; _sphere_mesh.height = 0.84
	_cone_mesh = CylinderMesh.new(); _cone_mesh.top_radius = 0.03; _cone_mesh.bottom_radius = 0.42; _cone_mesh.height = 0.9
	_torus_mesh = TorusMesh.new(); _torus_mesh.inner_radius = 0.34; _torus_mesh.outer_radius = 0.42
	_torus_mesh.rings = 24; _torus_mesh.ring_segments = 8
	_quad_mesh = QuadMesh.new(); _quad_mesh.size = Vector2.ONE
	# 宝石：八面体（上尖下矮），低模宝石轮廓
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var T := Vector3(0, 1.15, 0); var U := Vector3(0, -0.7, 0)
	var ring := [Vector3(0.62, 0, 0), Vector3(0, 0, 0.62), Vector3(-0.62, 0, 0), Vector3(0, 0, -0.62)]
	for i in 4:
		var a: Vector3 = ring[i]; var b: Vector3 = ring[(i + 1) % 4]
		st.add_vertex(T); st.add_vertex(b); st.add_vertex(a)
		st.add_vertex(U); st.add_vertex(a); st.add_vertex(b)
	st.generate_normals()
	_gem_mesh = st.commit()

func quad_mesh() -> QuadMesh: return _quad_mesh
func torus_mesh() -> TorusMesh: return _torus_mesh

# ---------- 材质 ----------
func gem_mat(col: Color) -> StandardMaterial3D:
	var key := "gem|%f,%f,%f" % [col.r, col.g, col.b]
	if _mat_cache.has(key): return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, 1.0)
	m.metallic = 0.4; m.roughness = 0.25
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.45
	_mat_cache[key] = m
	return m

func enemy_mat(col: Color) -> StandardMaterial3D:
	var key := "enemy|%f,%f,%f" % [col.r, col.g, col.b]
	if _mat_cache.has(key): return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.7
	_mat_cache[key] = m
	return m

func block_mat() -> StandardMaterial3D:
	var key := "block"
	if _mat_cache.has(key): return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.32, 0.33, 0.36)
	m.roughness = 0.95
	_mat_cache[key] = m
	return m

func emissive_mat(col: Color) -> StandardMaterial3D:
	var key := "emis|%f,%f,%f,%f" % [col.r, col.g, col.b, col.a]
	if _mat_cache.has(key): return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.8
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if col.a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if col.a < 1.0 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_mat_cache[key] = m
	return m

# ---------- 实体模型 ----------
## 宝石塔主体（type=宝石种类；cid=合成配方 id，二者其一）
func gem_model(g: Dictionary) -> Node3D:
	var col: Color = main.gem_color(g)
	var spec: Variant = null
	if g.has("cid"):
		spec = _model_spec("combos", String(g["cid"]))
	if spec == null and g.has("type"):
		spec = _model_spec("gems", String(g["type"]))
	var um := _try_user_model(spec)
	if um != null:
		return um
	# 基础模型：八面体宝石；合成塔/战士用底座区分
	var mi := MeshInstance3D.new()
	mi.name = "Model"
	mi.mesh = _gem_mesh
	mi.material_override = gem_mat(col)
	var root := Node3D.new()
	root.add_child(mi)
	if g.has("cid"):
		var base := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(1.0, 0.18, 1.0)
		base.mesh = bm
		base.material_override = emissive_mat(Color(col.r, col.g, col.b, 0.85))
		base.position = Vector3(0, 0.09, 0)
		root.add_child(base)
	return root

## 石块
func block_model() -> Node3D:
	var um := _try_user_model(manifest.get("block", null))
	if um != null: return um
	var mi := MeshInstance3D.new()
	mi.name = "Model"
	var bm := BoxMesh.new(); bm.size = Vector3(0.8, 0.55, 0.8)
	mi.mesh = bm
	mi.material_override = block_mat()
	return mi

## 敌人主体。基础形状按特征区分：飞行=锥、隐身=半透明球、大块头=大球、其余=胶囊
## base_y：模型子节点的整体下沉量（地面怪 = -根节点离地高度，让「底面贴地」的模型落到地面；
##         飞行怪传 0，模型底面即悬空高度）
func enemy_model(etype: String, et: Dictionary, base_y: float = 0.0) -> Node3D:
	var spec: Variant = _model_spec("enemies", etype)
	var um := _try_user_model(spec)
	if um != null:
		um.position.y += base_y
		# 隐身怪：材质换半透明版（modulate 的 alpha 对不透明材质无效，必须换材质）
		if bool(et.get("stealth", false)):
			set_ghost(um, true)
			root_add_ghost_ring(um, 0.03)
		return um
	var col := Color(et["color"][0], et["color"][1], et["color"][2])
	var mi := MeshInstance3D.new()
	mi.name = "Model"
	var fly := bool(et.get("fly", false))
	var stealth := bool(et.get("stealth", false))
	var big := float(et.get("hp", 100.0)) >= 2000.0
	if fly:
		mi.mesh = _cone_mesh
		# 锥形默认尖朝上：飞行姿态
	elif big:
		mi.mesh = _sphere_mesh
		mi.scale = Vector3(1.7, 1.7, 1.7)
	elif stealth:
		mi.mesh = _sphere_mesh
		var m := enemy_mat(col)
		var tm := m.duplicate() as StandardMaterial3D
		tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tm.albedo_color = Color(col.r, col.g, col.b, 0.45)
		mi.material_override = tm
		root_add_ghost_ring(mi)
	else:
		mi.mesh = _capsule_mesh
	if mi.material_override == null:
		mi.material_override = enemy_mat(col)
	var root := Node3D.new()
	root.add_child(mi)
	return root

func root_add_ghost_ring(mi: Node3D, y: float = -0.3) -> void:
	var ring := MeshInstance3D.new()
	ring.mesh = _torus_mesh
	ring.material_override = emissive_mat(Color(0.7, 0.5, 0.8, 0.5))
	ring.position = Vector3(0, y, 0)
	ring.scale = Vector3(1.4, 1.4, 1.4)
	mi.add_child(ring)

# ---------- 模型遍历 / 高度 / 隐身 ----------
func _mesh_instances(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append(n as MeshInstance3D)
	for ch in n.get_children():
		out.append_array(_mesh_instances(ch))
	return out

## 模型包围盒（相对 n 的局部坐标），用于把血条/标签摆到模型头顶、算接触阴影大小
func model_aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in _mesh_instances(n):
		var t: AABB = mi.transform * mi.mesh.get_aabb()
		if first:
			out = t
			first = false
		else:
			out = out.merge(t)
	return out

## 模型最高点（相对 n 的局部坐标）
func model_height(n: Node3D) -> float:
	return model_aabb(n).end.y

var _blob_tex: GradientTexture2D
## 接触阴影贴片材质：径向渐隐的黑色半透明
func blob_mat() -> StandardMaterial3D:
	if _blob_tex == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(0, 0, 0, 0.62))
		gr.set_color(1, Color(0, 0, 0, 0.0))
		_blob_tex = GradientTexture2D.new()
		_blob_tex.gradient = gr
		_blob_tex.fill = GradientTexture2D.FILL_RADIAL
		_blob_tex.fill_from = Vector2(0.5, 0.5)
		_blob_tex.fill_to = Vector2(1.0, 0.5)
		_blob_tex.width = 64
		_blob_tex.height = 64
	var m := StandardMaterial3D.new()
	m.albedo_texture = _blob_tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

var _ghost_cache: Dictionary = {}   # 原材质 instance_id -> [不透明, 半透明]

func _ghost_pair(m: BaseMaterial3D) -> Array:
	var k := m.get_instance_id()
	if _ghost_cache.has(k): return _ghost_cache[k]
	var solid := m.duplicate() as BaseMaterial3D
	var ghost := m.duplicate() as BaseMaterial3D
	ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost.albedo_color = Color(m.albedo_color.r, m.albedo_color.g, m.albedo_color.b, 0.42)
	_ghost_cache[k] = [solid, ghost]
	return _ghost_cache[k]

## 隐身/显形切换：半透明 ↔ 不透明（按表面逐个换 override 材质）
func set_ghost(model: Node3D, ghost: bool) -> void:
	for mi in _mesh_instances(model):
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m is BaseMaterial3D:
				if not ghost and m.resource_name=="Tempera":
					mi.set_surface_override_material(s,_pigments[0])
				else:
					mi.set_surface_override_material(s, _ghost_pair(m)[1 if ghost else 0])


# ---------- 特效（程序化绘制或自定义场景） ----------
## 用户特效场景：fx 段按 kind 键；没有则返回 null 由主逻辑用程序化 mesh
func fx_user(kind: String) -> Node3D:
	var spec: Variant = _model_spec("fx", kind)
	return _try_user_model(spec)
