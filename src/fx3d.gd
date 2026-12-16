class_name FX3D
extends RefCounted
## All procedural trails, runes and sparks share one translucent, depth-tested pass.
## Effects are visual only. Time, budget and noise are independent of the simulation.
const MAX_EFFECTS:=80
const MAX_LABELS:=48
const COLORS:={
	"flame":Color("ff490e"), "frost":Color("259aff"), "storm":Color("ffc12f"),
	"wild":Color("14e873"), "veil":Color("9e3afa"), "lunar":Color("9bdbff")
}
const FAMILY:={
	"agate":"flame","ruby":"flame","warrior_r":"flame","star_ruby":"flame","bloodstone":"flame",
	"red_coral":"flame","volcano":"flame","burning_stone":"flame","crown_prince":"flame",
	"sapphire":"frost","warrior_b":"frost","silver":"frost","silver_knight":"frost",
	"north_sword_eye":"frost","topaz_sapphire":"frost",
	"topaz":"storm","warrior_y":"storm","lapis":"storm","monkey_king":"storm","adams_star":"storm",
	"emerald":"wild","warrior_e":"wild","malachite":"wild","great_malachite":"wild",
	"world_tree":"wild","peridot":"wild","chalcedony":"wild","paraiba":"wild","alexandrite":"wild",
	"amethyst":"veil","warrior_p":"veil","gem_giant":"veil","obsidian":"veil","dream_shrimp":"veil",
	"moonstone":"lunar","warrior_d":"lunar","sea_pearl":"lunar","pink_diamond":"lunar",
	"great_pink_diamond":"lunar","cullinan":"lunar","kohinoor":"lunar","philosophers_stone":"lunar"
}
var main:Node
var visuals:GemVisuals
var fx_root:Node3D
var mesh:=ImmediateMesh.new()
var mat:=ShaderMaterial.new()
var active:Array=[]
var labels:Array=[]
var _pool:Array[Label3D]=[]
var _serial:=0
var _forward:Vector3
var _up:Vector3
var _right:Vector3
var _budget:=0
var _detail:=true
var _drawing:=false
var _scale:=1.0

func _init(m:Node, v:GemVisuals, root:Node3D):
	main=m
	visuals=v
	fx_root=root
	var batch:=MeshInstance3D.new()
	batch.mesh=mesh
	batch.name="SpellTrails"
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mat.shader=preload("res://src/sparks.gdshader")
	root.add_child(batch)

func clear():
	for f in active:
		if f.has("node"):f.node.queue_free()
	for f in labels:_recycle(f.node)
	labels.clear()
	active.clear()
	mesh.clear_surfaces()

func _emit(kind:String, p:Vector3, col:Color, dur:float, size:float, to:=Vector3.ZERO, family:="", crit:=false):
	if main.quick:return
	_serial+=1
	var f={"kind":kind,"p":p,"col":col,"dur":dur,"size":size,"to":to,
		"family":family,"crit":crit,"seed":_serial*2.39996,"age":0.0}
	var custom:=visuals.fx_user("beam" if kind in ["shot","zap"] else kind)
	if custom:
		f.node=custom
		custom.position=p
		fx_root.add_child(custom)
		if kind in ["beam","shot","zap"] and p.distance_to(to)>.001:
			custom.look_at(to,Vector3.RIGHT if absf(p.direction_to(to).y)>.99 else Vector3.UP)
	active.append(f)
	if active.size()>MAX_EFFECTS:
		var old=active.pop_front()
		if old.has("node"):old.node.queue_free()

func shoot(g:Dictionary,origin:Vector3,to:Vector3,crit:bool):
	var id:String=g.get("cid",g.get("type",""))
	var family:String=FAMILY.get(id,"lunar")
	var col:Color=COLORS[family]
	if g.has("cid"):
		col=col.lerp(main.gem_color(g),.43)
		if id=="lapis":col=Color("3a99ff")
		if id in ["pink_diamond","great_pink_diamond"]:col=Color("ff48a1")
	var weight:=1.28 if g.has("cid") else 1.
	if crit:weight*=1.34
	_emit("shot",origin,col,.49 if crit else .41,weight,to,family,crit)

func beam(a:Vector3,b:Vector3,col:Color,dur:=.18,w:=.09):
	_emit("beam",a,col,dur,w,b)
func zap(a:Vector3,b:Vector3,col:Color,dur:=.2):
	_emit("zap",a,col,dur,.113,b)
func ring(p:Vector3,r:float,col:Color,dur:=.7):
	_emit("ring",p+Vector3.UP*.075,col,dur,r)
func burst(p:Vector3,col:Color,dur:=.45,r:=1.):
	_emit("burst",p,col,dur,r)
func hit(p:Vector3,col:Color,dur:=.3,size:=1.):
	_emit("hit",p,col,dur,size)
func vortex(p:Vector3,col:Color,dur:=.55):
	_emit("vortex",p,col,dur,1.)

func text(p:Vector3,txt:String,col:Color,font_size:=26,dur:=.8):
	if main.quick:return
	if labels.size()>=MAX_LABELS:_recycle(labels.pop_front().node)
	var lbl:=Label3D.new() if _pool.is_empty() else _pool.pop_back() as Label3D
	if not lbl.is_inside_tree():fx_root.add_child(lbl)
	lbl.visible=true
	lbl.text=txt
	lbl.font_size=font_size
	lbl.pixel_size=.008
	lbl.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate=Color(col,1.)
	lbl.outline_size=maxi(6,font_size/5)
	# Let projected numbers rise to either side of the health strip.
	var offset:=.56 if labels.size()%2 else -.56
	lbl.position=p+Vector3.UP*1.21+Vector3.RIGHT*offset
	lbl.render_priority=6
	lbl.no_depth_test=true
	labels.append({"node":lbl,"dur":dur,"age":0.})
func gold_text(p:Vector3,amount:int):
	text(p,"+%d"%amount,Color("ffdb74"),26,.6)
func _recycle(lbl:Label3D):
	lbl.visible=false
	_pool.append(lbl)

func _vertex(p:Vector3,u:float,v:float):
	mesh.surface_set_uv(Vector2(u,v))
	mesh.surface_add_vertex(p)

# A segment tapers from width wa to wb. A nonzero v forms a camera-facing mote.
func _quad(a:Vector3,b:Vector3,wa:Vector3,wb:Vector3,col:Color,v:=0.):
	if _budget<=0 or col.a<.01:return
	_budget-=1
	if not _drawing:
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
		_drawing=true
	mesh.surface_set_color(col)
	_vertex(a-wa,-1,-v)
	_vertex(a+wa,1,-v)
	_vertex(b+wb,1,v)
	_vertex(a-wa,-1,-v)
	_vertex(b+wb,1,v)
	_vertex(b-wb,-1,v)

func _line(a:Vector3,b:Vector3,w:float,end:float,c:Color):
	var side:=(b-a).cross(_forward).normalized()*_scale
	_quad(a,b,side*w,side*end,c)
func _glow(p:Vector3,c:Color,r:float):
	var up:=_up*r*_scale
	var right:=_right*r*_scale
	_quad(p-up,p+up,right,right,c,1.)
func _star(p:Vector3,c:Color,w:float,angle:float):
	_glow(p,c,w)
	for i in 2:
		var axis:=(_up*cos(angle)+_right*sin(angle))*w*(.96 if i==0 else .6)
		_line(p-axis,p,0,w*.107,c)
		_line(p,p+axis,w*.107,0,c)
		angle+=PI*.5

func _lightning(a:Vector3,b:Vector3,c:Color,width:float,seed:float):
	var count:=clampi(ceili(a.distance_to(b)*3.6),4,19) if _detail else 5
	var prev:=a
	var axis:=(b-a).cross(_forward).normalized()
	for i in range(1,count+1):
		var p:=a.lerp(b,float(i)/count)
		if i<count:
			p+=axis*sin(seed+i*16.9)*minf(width*1.45,.17)+_up*cos(i*2.6+seed)*.078
		_line(prev,p,width,width*.91,c)
		if i%4==2 and _detail:
			var b1:=p+axis*.23*sin(seed+i)+_up*.16
			_line(p,b1,width*.56,width*.33,c)
			_line(b1,b1+axis*.23-_up*.089,width*.33,0,c)
		prev=p

func _scatter(p:Vector3, c:Color, r:float, k:float, n:int, seed:float, ice:=false):
	for j in n:
		var ang:=seed+j*2.4
		var h:=.28+.69*absf(sin(j*2.45+seed))
		var dir:=Vector3(sin(ang),h,cos(ang))
		var pos:=p+r*(dir*k*(.64+h*.53)-Vector3.UP*k*k*.88)
		var tip:=dir-Vector3.UP*k*1.32
		var w:=(.037 if not ice else .082)*(.47+h)*r
		_line(pos-r*tip*(.128 if not ice else .21),pos,0,w,c)
		_line(pos,pos+r*tip*.059,w,0,c)
		if j%3==1:_glow(pos,c,w*2.12)

func _circle(p:Vector3,c:Color,r:float,width:float,angle:float,arc:float,count:int):
	var prev:=p+Vector3(cos(angle),0,sin(angle))*r
	for j in range(1,count+1):
		var a:=angle+j*arc/count
		var q:=p+Vector3(cos(a),0,sin(a))*r
		_line(prev,q,width,width,c)
		prev=q
func _sigil(f:Dictionary,t:float):
	var r:float=f.size*(1.-.93*pow(1.-t,2.6))
	var p:Vector3=f.p
	var c:=Color(f.col,(1.-t)*.84)
	var w:=clampf(r*.053,.055,.157)
	_circle(p,c,r,w,0.,TAU,36 if _detail else 18)
	if not _detail or f.dur<.46:return
	var steps:=6 if f.size<=3 else 10
	for i in steps:
		var a:=i*TAU/steps+t*.73
		var axis:=Vector3(cos(a),0,sin(a))
		var side:=Vector3(axis.z,0,-axis.x)
		_circle(p,c,r*.888,w*.51,a+.137,TAU/steps-.274,5)
		for s in [-1,1]:
			var q:Vector3=p+r*.875*axis+side*w*.89*s
			_line(p+r*axis,q,w*.55,w*.35,c)
			_line(q,p+axis*r*.735,w*.35,.0,c)
		_glow(p+axis*r,Color(c,c.a*.55),.23)

func _trace(f:Dictionary,t:float):
	var kind:String=f.family
	var a:Vector3=f.p
	var b:Vector3=f.to
	var w:float=f.size
	var fade:=1.-smoothstep(.19,.885,t)
	var col:=Color(f.col,fade)
	var head:=minf(1.,.205+t*2.71)
	var tail:=smoothstep(.18,.82,t)
	var axis:=(b-a).cross(_forward).normalized()
	if fade>.01:
		_glow(a,Color(col,fade*.78),.634*w)
		if kind=="storm":
			_lightning(a,b,col,.176*w,f.seed+floorf(t*6.))
		else:
			var n:=12 if _detail else 6
			var branches:=2 if _detail and kind in ["wild","veil","flame"] else 1
			for j in branches:
				var prev:=a
				var width:=0.
				for i in n+1:
					var u:=lerpf(tail,head,float(i)/n)
					var p:=a.lerp(b,u)
					var v:=sin(PI*u)
					var size:=.149*w
					match kind:
						"flame":
							p+=Vector3.UP*v*.625+axis*v*.055*sin(19.*u+f.seed+t*11.)
							size*=1.69
							if j==1:
								p+=axis*v*.114*cos(23.*u+f.seed)
								size*=.39
						"frost":
							size*=1.26
							if i%4==1 and _detail:
								for s in [-1,1]:_line(p,p+axis*s*.101-(b-a).normalized()*.207,.047,0.,col)
						"lunar":
							p+=axis*v*.312
							size*=1.306
							if i%5==2 and _detail:_star(p,col,.102,u)
						"wild","veil":
							var phase:=u*(12. if kind=="wild" else 17.)+PI*j+t*8.
							p+=(axis*cos(phase)*.178+_up*sin(phase)*.142)*v
							if kind=="wild":p+=Vector3.UP*v*.298
							if i%3==2 and _detail:_glow(p,col,.085)
					var next_w:=size*(.24+1.07*i/n)
					if i:_line(prev,p,width,next_w,col)
					if kind=="flame" and _detail and j==0 and i%2==1:
						_glow(p+_up*.153*v*sin(i*2.2+t*12),Color("ff8a14",fade*.65),.216*w)
					prev=p
					width=next_w
					if j==0 and i%2==0 and _detail and i>0:
						var spark_dir=axis*sin(f.seed+i*1.8)*.144+_up*cos(t*8.+i*2.4)*.23
						var spark_pos=p+spark_dir
						_line(spark_pos,spark_pos+(a-b)*.048,.039*w,0,col)
						_glow(spark_pos,col,.091*w)
				if head<1. and j==0:_star(prev,col,.416*w,f.seed+t*3.)
	if t<.22 and kind!="storm":return
	var hit_t:=clampf((t-.247)/.753,0.,1.) if kind!="storm" else t
	var c:=Color(f.col,1.-hit_t)
	var point:=b+_forward*.49
	_star(point,c,w*(.787-.36*hit_t),f.seed+.415*hit_t)
	if _detail:
		var floor_pos:=Vector3(b.x,.12,b.z)
		_quad(floor_pos-Vector3.BACK*w,floor_pos+Vector3.BACK*w,Vector3.RIGHT*w,Vector3.RIGHT*w,Color(c,c.a*.443),1.)
	if _detail or f.crit:
		if kind=="frost":
			for i in 4:
				var root:=Vector3(b.x,.128,b.z)+Vector3(cos(i*1.87),0,sin(i*1.87))*.436
				var apex:=root+Vector3(sin(i*1.87)*.213,.28+.27*absf(sin(i*3.9)),.077)
				_line(root,apex,.174*w,0,c)
		if kind=="flame":
			for i in 4:
				var base:=point+Vector3(cos(i*1.62),-.28,sin(i*1.62))*.375
				var top:=base+Vector3(sin(i*2.7+t*14.)*.216,.29+.66*hit_t,.105)
				_line(base,top,.218*w,0.,Color("ff550b",c.a*.86))
				_glow(top,Color("ff9c12",c.a),.106)
		var spark:=Color("ffb33d",c.a) if kind=="flame" else c
		_scatter(point,spark,w*.81,hit_t,9 if f.crit else 6,f.seed,kind=="frost")
	if f.crit:
		var flash:=Color("ffb849",c.a)
		var d:=(_up+_right)*w*.49
		_line(point-d,point,0,.169,flash)
		_line(point,point+d,.169,0,flash)

func _render(f:Dictionary,t:float):
	var c:=Color(f.col,1.-t)
	var p:Vector3=f.p
	var r:float=f.size
	match f.kind:
		"shot":_trace(f,t)
		"hit":_star(p,c,r*.54,.37+t)
		"zap":
			_lightning(p,f.to,c,r,f.seed+floorf(t*4))
			_glow(f.to,c,.396)
		"beam":
			_line(p,f.to,r*1.59,r*2.31,c)
			_star(f.to,c,r*4.77,1.2+t)
			if _detail:
				for i in 5:_glow(p.lerp(f.to,fmod(i*.2+t,1.)),c,r*1.839)
		"ring":_sigil(f,t)
		"burst":
			_scatter(p,c,r,t,15 if _detail else 6,f.seed)
			_glow(p,c,r*.719)
		"vortex":
			for j in 3:
				var prev:=p
				for i in 14:
					var a:=i*.448+j*TAU/3.-t*7.
					var q:=p+Vector3(cos(a),.09*i,sin(a))*(i*.059*(1.-t))
					_line(prev,q,.095,.102,c)
					prev=q
			_glow(p,c,.51)

func _trap_status(e:Dictionary,now:float):
	var p:Vector3=e.node.position+_forward*.34
	var dots:Dictionary=e.get("dots",{})
	if e.get("bind_t",0.)>0:
		# Two crossing sets of threads wrap the body. Follow the enemy's lane.
		var thread:=Color("69ffc6",.86)
		for i in 5:
			var a:=(i-2)*.146
			var x:=sqrt(.168-a*a)
			for dir in [-1.,1.]:
				var center:Vector3=p+(_right+_up*dir)*a
				var span:Vector3=(_right-_up*dir)*x
				_line(center-span,center+span,.034,.034,thread)
		for i in 12:
			var a:=TAU*i/12.
			var b:=a+TAU/12.
			_line(p+(_right*cos(a)+_up*sin(a))*.58,p+(_right*cos(b)+_up*sin(b))*.58,.055,.055,thread)
	if dots.has("fire"):
		for i in 6:
			var a:=i*2.4+now*.9
			var base:=p+Vector3(cos(a)*.34,-.292,sin(a)*.32)
			var wick:=base+Vector3(sin(i+now*14.)*.116,.39+.34*absf(cos(now*8.+i)),.008)
			_line(base,wick,.182,.012,Color("ff4a0b",.93))
			_glow(base+Vector3.UP*.111,Color("ff971c",.78),.234)
			_glow(wick+Vector3.UP*fmod(now+i*.52,.37),Color("ffb22f",.91),.059)
	if dots.has("quake"):
		var pulse:=fmod(now*3.45,1.)
		_circle(e.node.position-Vector3.UP*.405,Color("ff9b32",1.-pulse),.314+.638*pulse,.091,0,TAU,16)
	if e.get("mark_t",0.)>0:
		var sign_center:=p+_up*.16
		var red:=Color("ff1757",.92)
		for i in 4:
			var a:=TAU*i/4.+.12*sin(now*3.)
			var b:=a+PI*.5
			_line(sign_center+(_right*cos(a)+_up*sin(a))*.5,sign_center+(_right*cos(b)+_up*sin(b))*.5,.072,.043,red)
		_star(sign_center,red,.186,now)

func _ambient():
	var now:float=main.effect_time
	for g in main.placed_gems:
		var prism=g.get("prism")
		if not is_instance_valid(prism):continue
		var phase:float=now*2.13+g.cell.x*4.+g.cell.y*3.
		var col:Color=main.gem_color(g)
		var p:Vector3=prism.global_position
		_glow(p+_forward*.288,Color(col,.18+.084*sin(phase)),.463)
		if main.cam_d<19.:
			var spark:=p+Vector3(cos(phase)*.32,.194*sin(phase*1.4),sin(phase)*.32)
			_star(spark,Color(col.lightened(.3),.4+.4*sin(phase)),.097,phase*.4)
	for e in main.enemies:
		if not e.has("node") or not e.get("revealed",false):continue
		if _budget<32:break
		if not main.traps.cells.is_empty() and not e.fly:_trap_status(e,now)
		if e.freeze_t>0:
			var p:Vector3=e.node.position-Vector3.UP*(.49 if not e.fly else .04)
			for i in 5:
				var v:=Vector3(cos(i*TAU/5.),0,sin(i*TAU/5.))
				_line(p+v*.279,p+v*.51+Vector3.UP*(.37+.294*absf(sin(i*4.))),.148,.009,Color("57cfff",.91))
			_circle(p,Color("8ce7ff",.68),.43,.071,0.,TAU,14)
		elif e.poison_t>0 or e.get("dots",{}).has("venom"):
			for i in 3:
				var phase:=fmod(now*1.47+i*.34,1.)
				var p:Vector3=e.node.position+Vector3(sin(i*2.18)*.387,phase-.14,cos(i*2.18)*.332)
				_glow(p,Color("97f027",.91-phase*.74),.148)
		if _budget<32:break

func update(dt:float):
	for i in range(labels.size()-1,-1,-1):
		var l:Dictionary=labels[i]
		l.age+=dt
		if l.age>=l.dur:
			_recycle(l.node)
			labels.remove_at(i)
			continue
		l.node.position.y+=dt*1.28
		l.node.modulate.a=1.-smoothstep(.26,1.,l.age/l.dur)
	mesh.clear_surfaces()
	_drawing=false
	var basis:Basis=main.cam.global_basis
	_up=basis.y
	_right=basis.x
	_forward=basis.z
	_scale=clampf(main.cam_d/15.,1.,1.66)
	_detail=active.size()<27 and main.game_speed<=4
	# Cap additive exposure under sustained split shots or accelerated play.
	mat.set_shader_parameter("energy",clampf(22./maxi(1,active.size()),.43,1.))
	_budget=1024 if _detail else 673
	for i in range(active.size()-1,-1,-1):
		var f:Dictionary=active[i]
		f.age+=dt
		if f.age>=f.dur:
			if f.has("node"):f.node.queue_free()
			active.remove_at(i)
		elif _budget>0 and not f.has("node"):
			_render(f,f.age/f.dur)
	if _budget>48 and not main.quick:_ambient()
	if _drawing:mesh.surface_end()
