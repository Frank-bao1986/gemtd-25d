class_name HUD3D
extends RefCounted
## 1600x900 design canvas. Hit geometry and artwork are drawn in the same pass.
class Canvas extends Control:
	var ui
	func _draw():ui.draw()
	func _input(event):
		if event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_MIDDLE and not event.pressed:ui.main.drag_active=false
			if ui.click(event):get_viewport().set_input_as_handled()
		if event is InputEventMouseMotion and (ui.covered() or not ui.on_board(event.position)):
			get_viewport().set_input_as_handled()
var main
var layer=CanvasLayer.new()
var paint=Canvas.new()
var modal=""
var pin=""
var page=0
var species=0
var watch=0
var info=""
var atlas=preload("res://art/atlas.png")
var head=preload("res://art/head.otf")
var body=preload("res://art/body.otf")
var bold=preload("res://art/bold.otf")
var hits=[]
var pointer=Vector2.ZERO
var ids=[]
var altar_index=0
var target_i=0
var core_i=0
var inspected=null
var swap_cell=Vector2i(-1,-1)
var trap_id="net"
var ingredients=[0,0]
var cached_wave=-1
var groups=[]
var advice=""
var halo:GradientTexture2D
var card_tip=""
var toast_t=0.0
var cache={}
const GOLD=Color("ffda91")
const BRASS=Color("a17c49")
const CYAN=Color("95e7cc")
const TEXT=Color("f3efe4")
const FAINT=Color("b6bcb6")
const NAVY=Color("171b1c")
const LINE=Color("51483a")
const BG=Color("262c2b")
const HOT=Color("ff846e")
const GREEN=Color("79e8ac")
const LILAC=Color("c6a4ff")
const names=["初阶","战士","进阶","传奇","秘方"]
func _init(m):
	main=m
	layer.layer=10
	paint.ui=self
	paint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(paint)
	m.add_child(layer)
	for section in ["gems","combos","enemies"]:ids.append_array(main.visuals.manifest[section].keys())
	halo=GradientTexture2D.new()
	halo.gradient=Gradient.new()
	halo.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.175),Color(1,1,1,0)])
	halo.gradient.offsets=PackedFloat32Array([0,.47,1])
	halo.fill=GradientTexture2D.FILL_RADIAL
	halo.fill_from=Vector2(.5,.5)
	halo.fill_to=Vector2(1,.5)
	halo.width=96
	halo.height=96

func covered():return main.paused or main.game_over or modal!=""
func on_board(p):return p.x<1220 and p.y>77 and p.y<817
func click(ev):
	if ev.pressed and ev.button_index==MOUSE_BUTTON_RIGHT and modal!="":
		if modal=="altar":main.on_altar_skip()
		elif modal=="resume":main.restore()
		else:modal=""
		return true
	if ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT:
		for i in range(hits.size()-1,-1,-1):
			var h=hits[i]
			if h[0].has_point(ev.position):
				if h[1].is_valid():
					main.sound("tap")
					h[1].call()
				hits.clear()
				return true
	return covered() or not on_board(ev.position)
func add_area(r,fn,tooltip=""):
	hits.append([r,fn])
	if r.has_point(pointer) and tooltip!="":card_tip=tooltip
func rectangle(x,y,w,h,c):
	paint.draw_rect(Rect2(x,y,w,h),c)
func box(x,y,w,h,c,b=Color.TRANSPARENT,r=7,n=1):
	var id=[c,b,r,n]
	if not cache.has(id):
		var st=StyleBoxFlat.new()
		st.bg_color=c
		st.border_color=b
		st.set_border_width_all(n if b.a>0 else 0)
		st.set_corner_radius_all(mini(3,r))
		cache[id]=st
	paint.draw_style_box(cache[id],Rect2(x,y,w,h))
func line(x,y,xx,yy,c,w=1):
	paint.draw_line(Vector2(x,y),Vector2(xx,yy),c,w,true)
func txt(x,y,t,size=18,c=TEXT,font=body,align=0):
	var off=0
	t=str(t)
	if align:off=font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*align*.5
	paint.draw_string(font,Vector2(round(x-off),y+round(size*.36)),t,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)
func center(x,y,t,size=18,c=TEXT,font=bold):txt(x,y,t,size,c,font,1)
func right(x,y,t,size=18,c=TEXT,font=body):txt(x,y,t,size,c,font,2)
func poly(pts,c):
	paint.draw_colored_polygon(PackedVector2Array(pts),c)
func rhomb(x,y,w,c):
	poly([Vector2(x,y-w),Vector2(x+w,y),Vector2(x,y+w),Vector2(x-w,y)],c)
func glow(x,y,r,c):
	paint.draw_texture_rect(halo,Rect2(x-r,y-r,r*2,r*2),false,c)
func icon(name,x,y,w):
	var i=ids.find(name)
	if i<0:return
	paint.draw_texture_rect_region(atlas,Rect2(x-w*.5,y-w*.5,w,w),Rect2((i%8)*180,floor(i/8.0)*180,180,180))
func coin(x,y,r=10):
	paint.draw_circle(Vector2(x,y),r,GOLD,true,-1,true)
	paint.draw_circle(Vector2(x,y),r*.78,Color("e69426"),true,-1,true)
	rhomb(x,y,r*.62,Color("fff4a8"))
func mark(x,y,s):
	for k in [-1,1]:
		for j in 3:
			var v=Vector2(x+k*s*(1.0-j*.1),y+s*(-.37+j*.28))
			poly([v,v+Vector2(-k*s*.57,s*.14),v+Vector2(-k*s*.69,s*.38)],GOLD.darkened(.115*j))
	rhomb(x,y,s*.745,GOLD)
	rhomb(x,y,s*.676,Color("072643"))
	rhomb(x,y,s*.568,Color("00aeab"))
	poly([Vector2(x,y-s*.554),Vector2(x-s*.51,y),Vector2(x+s*.28,y+.01*s)],Color("8bfffb"))
	poly([Vector2(x,y-s*.554),Vector2(x+.28*s,y),Vector2(x+s*.51,y)],Color("ecffff"))
	poly([Vector2(x,y+s*.555),Vector2(x+.29*s,y),Vector2(x+s*.52,y)],Color("006db2"))
func wash(x,y,w,h,top,bottom):
	paint.draw_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]),PackedColorArray([top,top,bottom,bottom]))
func filigree(x,y,w):
	for sign_x in [-1,1]:
		var a=x+sign_x*w*.5
		var b=x+sign_x*13
		poly([Vector2(a,y),Vector2(b,y-2),Vector2(b,y+2)],BRASS)
		rhomb(x+sign_x*10,y,3,BRASS)
	rhomb(x,y,6,BRASS)
	rhomb(x,y,3,GOLD)
func btn(x,y,w,h,t,fn,style=0,size=18,tip=""):
	var rect=Rect2(x,y,w,h)
	var over=rect.has_point(pointer)
	var active=fn.is_valid()
	var bg=[Color("333a3a"),Color("deb36a"),Color("24534b"),Color("452732")][style]
	var edge=[Color("827052"),Color("ffe3a1"),Color("6ac2a1"),Color("c65c62")][style]
	var ink=[TEXT,Color("251f1b"),CYAN,HOT][style]
	if not active:bg=Color("1e2424");edge=Color("373b36");ink=Color("737d78")
	elif over:bg=bg.lightened(.12);edge=Color.WHITE
	box(x,y+2,w,h,Color("090d10"),Color.TRANSPARENT,7)
	box(x,y,w,h,bg,edge,7)
	wash(x+1,y+1,w-2,h-2,Color(1,.92,.71,.132 if active else .035),Color(.03,.022,.018,.29))
	line(x+3,y+2,x+w-3,y+2,Color(1,.956,.78,.26 if active else .077))
	line(x+3,y+h-3,x+w-3,y+h-3,Color(0,0,0,.27))
	if style==1 and active and w>=135:
		for px in [x+16,x+w-16]:
			rhomb(px,y+h*.5,6,Color("865024"))
			rhomb(px,y+h*.5,3,GOLD)
	center(x+w*.5,y+h*.5-1,t,size,ink,bold)
	add_area(rect,fn,tip)
func glyph(x,y,kind,col):
	var o=Vector2(x,y)
	match kind:
		"pause":
			for s in [-1,1]:rectangle(x+s*5-2,y-8,4,16,col)
		"book":
			for s in [-1,1]:
				line(x,y+8,x+s*11,y+5,col,2)
				line(x,y-6,x+s*11,y-9,col,2)
				line(x+s*11,y-9,x+s*11,y+5,col,2)
			line(x,y+8,x,y-6,col,2)
		"aim":
			paint.draw_arc(o,8,0,TAU,32,col,1.6,true)
			for d in [Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN,Vector2.UP]:paint.draw_line(o+d*5,o+d*12,col,2,true)
		"mine":
			poly([o+Vector2(-11,-8),o+Vector2(0,-11),o+Vector2(11,-8),o+Vector2(9,5),o+Vector2(0,12),o+Vector2(-9,5)],col)
			rhomb(x,y,6,NAVY)
		"hammer":
			line(x-7,y+9,x+4,y-4,col,4)
			line(x-4,y-10,x+11,y+2,col,8)
		"route":
			for s in [-1,1]:
				line(x+s*5-3,y-7,x+s*5+3,y,col,2.5)
				line(x+s*5-3,y+7,x+s*5+3,y,col,2.5)
		"music":
			poly([o+Vector2(-9,4),o+Vector2(-9,-4),o+Vector2(-4,-4),o+Vector2(2,-10),o+Vector2(2,10),o+Vector2(-4,4)],col)
			if main.muted:
				line(x+5,y-5,x+13,y+5,HOT,2)
				line(x+5,y+5,x+13,y-5,HOT,2)
			else:
				for r in [6,10]:paint.draw_arc(o,r,-.85,.85,16,col,1.8,true)
func header():
	rectangle(0,0,1600,76,Color("161a1c"))
	wash(0,0,1600,75,Color(.27,.31,.29,.38),Color(.04,.044,.056,.26))
	glow(56,37,64,Color(.23,.86,.68,.18))
	line(0,76,1600,76,BRASS,2)
	line(0,73,1600,73,LINE)
	mark(55,38,41)
	txt(108,36,"宝石 TD",32,GOLD,head)
	txt(246,41,"2.5D",17,CYAN,bold)
	for x in [324,539,843,1040]:line(x,18,x,57,LINE)
	txt(355,36,"波次",19,FAINT,bold)
	txt(417,35,"%02d"%front(),30,TEXT,bold)
	txt(462,40,"/ 60",18,FAINT,bold)
	glyph(580,37,"mine",CYAN)
	txt(605,29,"矿洞耐久",16,TEXT,bold)
	right(809,29,"%d / 1000"%main.mine_hp,16,CYAN,bold)
	box(606,47,203,6,Color("403930"))
	box(606,47,maxf(1,203*main.mine_hp/1000.),6,CYAN if main.mine_hp>300 else HOT,Color.TRANSPARENT,3)
	coin(885,38,13)
	txt(912,36,str(main.gold),26,GOLD,bold)
	txt(1075,37,"速度",16,FAINT)
	var j=0
	for sp in [1,2,4,10]:
		btn(1128+j*66,17,60,41,str(sp)+"×",func():main.game_speed=sp,2 if main.game_speed==sp else 0,17)
		j+=1
	for i in 3:
		var x=1411+i*60
		var tips=["暂停与设置   P","音效开关","玩法与快捷键"]
		var cmds=[func():main.paused=true,func():main.muted=not main.muted,func():modal="help"]
		btn(x,16,48,43,"",cmds[i],0,16,tips[i])
		if i==2:center(x+24,37,"?",23,GOLD)
		else:glyph(x+24,37,["pause","music"][i],TEXT)
func front():return mini(60,main.wave if main.wave_active or main.game_over else main.wave+1)
func refresh_wave():
	if cached_wave==front():return
	cached_wave=front()
	groups=main.wave_groups(cached_wave)
	advice="利用石块改变路线，争取更多输出时间。"
	var all=[]
	for g in groups:all.append(g.type)
	if "armored" in all:advice="重甲抵挡物理伤害，搭配魔法塔。"
	if "shielder" in all:advice="魔盾抵挡魔法伤害，优先物理塔。"
	if "imp" in all or "flyer" in all:advice="沿横向中线布防，紫水晶优先对空。"
	if "stealth" in all or "ghost" in all:advice="月光石提供真视，射程内全塔可打隐身。"
	if cached_wave%10==0:advice="首领来袭！沿路布置减速与高伤单体塔。"
	for w in main.waves_data.waves:
		if int(w.wave)==cached_wave and w.get("hint","")!="":advice=w.hint
func panel_title(x,y,title,suffix):
	rhomb(x+5,y,5,GOLD)
	txt(x+22,y-2,title,23,GOLD,head)
	right(1574,y,suffix,16,FAINT,bold)

func draft_panel():
	var keep=main.phase=="select"
	var list=main.placed_this_wave if keep else main.draft
	panel_title(1244,116,"选择留塔" if keep else "本轮宝石","留 1 / %d"%list.size() if keep else "已放  %d / 5"%main.placed_this_wave.size())
	for i in (list.size() if keep else 5):
		var y=149+i*69
		var used=i>=list.size()
		var g=main.placed_this_wave[i-list.size()] if used else list[i]
		var active=(main.chosen_keep==g if keep else main.draft_idx==i and main.selected_gem==null and not main.hammer_mode) and not used
		var rect=Rect2(1244,y,330,62)
		var hover=rect.has_point(pointer) and not covered()
		var tone=main.gem_color(g).lightened(.24)
		box(1244,y,330,62,Color("264b42") if active else (Color("373f39") if hover else BG),CYAN if active else LINE,7,2 if active else 1)
		wash(1246,y+2,81,58,Color(tone,.10),Color(0,0,0,.26))
		glow(1282,y+30,47,Color(tone,.39))
		if active:rectangle(1245,y+3,4,56,CYAN)
		icon(g.type,1282,y+30,61)
		txt(1327,y+19,main.gem_name(g),19,TEXT if not used else FAINT,bold)
		txt(1327,y+43,ability(g),15,tone)
		if active:
			rhomb(1549,y+30,8,CYAN)
			rhomb(1549,y+30,4,NAVY)
		right(1523,y+30,"已放置" if used else "Lv.%d"%g.lv,16,FAINT if used else GOLD,bold)
		if (used or keep) and hover:inspected=g
		if used:
			add_area(rect,func():main.focus_cell(g.cell),main.gem_tip(g))
		elif keep:
			add_area(rect,func():main.pick_keep(g),main.gem_tip(g))
		else:
			add_area(rect,func():main.pick_draft(i),main.gem_tip(g))
		if (used or keep) and hover:circle_cell(g.cell,.57,CYAN)
	if keep:
		var merge=main.merge_partner(main.chosen_keep)
		if main.traps.spent_new:
			center(1409,454,"已铺设陷阱，从剩余宝石中留一座",16,CYAN,body)
		btn(1244,506,93,47,"撤回",main.undo if not main.traps.spent_new else Callable(),0,16)
		if merge:
			btn(1345,506,112,47,"合并留塔",main.merge_pick,2,16,"选中的新塔与相邻同色材料合并\n消耗材料并占用本轮留塔名额")
			btn(1465,506,109,47,"仅留此塔",func():main.confirm_keep(main.chosen_keep),1,16)
		else:btn(1345,506,229,47,"确认保留" if main.chosen_keep else "请选择一颗",func():main.confirm_keep(main.chosen_keep) if main.chosen_keep else null,1 if main.chosen_keep else 0)
	else:
		btn(1244,506,87,47,"撤回",main.undo if main.placed_this_wave.size() else Callable(),0,16,"撤回最后放下的宝石   Z")
		btn(1339,506,116,47,"重抽  45",main.reroll if main.gold>=45 and not main.rerolled and main.placed_this_wave.is_empty() else Callable(),0,16,"每波首次放置前，可花 45 金重抽一次")
		btn(1463,506,111,47,"补齐  Q",main.auto_place,2,16,"将余下的宝石放到路线旁，保留现有路径")
func ability(g):
	return {"ruby":"范围溅射","topaz":"三重分裂","sapphire":"减速光环","moonstone":"真视暴击","emerald":"物理增幅","amethyst":"对空专精"}[g.type]

func wrapped(x,y,t,w,size=16,col=FAINT):
	var a=""
	var pos=y
	for ch in t:
		if body.get_string_size(a+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>w:
			txt(x,pos,a,size,col)
			pos+=size+6
			a=""
		a+=ch
	txt(x,pos,a,size,col)
func tower_panel(g):
	panel_title(1244,116,"防御塔","Lv.%d"%g.lv)
	glow(1408,221,114,Color(main.gem_color(g),.36))
	icon(g.get("cid",g.get("type","")),1408,217,150)
	center(1408,318,main.gem_name(g),26,GOLD,head)
	center(1408,357,main.stats(g),18,TEXT,body)
	center(1408,398,main.table(g).desc,16,CYAN,body)
	if main.wave_active:center(1408,458,"本波伤害   %d"%g.get("dealt",0),18,GOLD)
	elif g.has("cid"):
		center(1408,451,"点击任意石块或合成塔，右键取消" if main.swap_mode else "可与任意石块或另一座合成塔换位",16,FAINT,body)
		if main.swap_mode:
			btn(1244,506,330,47,"取消换位",main.deselect)
		else:
			btn(1244,506,194,47,"换位   100 金" if main.gold>=100 else "换位需 100 金",main.arm_swap if main.gold>=100 else Callable(),1,18)
			btn(1447,506,127,47,"取消",main.deselect)
		return
	elif not main.placed_this_wave.has(g):center(1408,458,"可免费与石块换位，或点相邻塔合并",16,FAINT,body)
	if not g.has("cid") and g.lv<5 and not main.wave_active and not main.placed_this_wave.has(g):
		btn(1244,506,194,47,"精炼   %d 金"%main.price(g),main.polish if main.gold>=main.price(g) else Callable(),1)
		btn(1447,506,127,47,"取消",main.deselect)
	else:btn(1244,506,330,47,"返回",main.deselect)
func battle_panel():
	panel_title(1244,116,"战斗中" if main.wave_active else "布防完成","%d 座塔"%main.placed_gems.size())
	var total=0
	for g in groups:total+=g.count
	if main.wave_active:
		center(1408,203,"%d / %d"%[main.round_kills+main.round_hits,total],33,TEXT)
		box(1264,241,290,8,LINE)
		box(1264,241,maxf(2,290*(main.round_kills+main.round_hits)/float(total)),8,CYAN)
		center(1408,282,"击杀 %d     漏怪 %d     待出 %d"%[main.round_kills,main.round_hits,main.spawn_queue.size()],17,FAINT)
		var ranked=main.placed_gems.duplicate()
		ranked.sort_custom(func(a,b):return a.get("dealt",0)>b.get("dealt",0))
		txt(1246,333,"本波输出",17,GOLD,bold)
		if not main.traps.cells.is_empty():right(1574,333,"陷阱 %d 次  /  %d 伤害"%[main.traps.activations,roundi(main.traps.dealt)],15,CYAN)
		for i in mini(3,ranked.size()):
			var g=ranked[i]
			var y=372+i*47
			icon(g.get("cid",g.get("type","")),1271,y,48)
			txt(1309,y,main.gem_name(g),17,TEXT)
			right(1570,y,str(roundi(g.dealt)),17,CYAN,bold)
			add_area(Rect2(1244,y-22,330,46),func():main._on_cell_clicked(g.cell);main.focus_cell(g.cell))
		btn(1244,506,330,47,"暂停战斗     Space",func():main.paused=true)
	else:
		mark(1408,241,84)
		center(1408,357,"可以继续换位、精炼与合成",19)
		btn(1244,506,330,47,"开始战斗     Space",main.start_wave,1)
func sidebar():
	rectangle(1220,77,380,823,Color("161a1c"))
	wash(1224,77,376,230,Color(.361,.264,.15,.27),Color.TRANSPARENT)
	wash(1224,576,376,238,Color(.26,.346,.29,.19),Color.TRANSPARENT)
	line(1220,77,1220,900,BRASS,2)
	for y in [83,576,888]:
		rhomb(1221,y,7,BRASS)
		rhomb(1221,y,4,GOLD)
	line(1224,77,1224,900,LINE)
	if not main.traps.pending.is_empty():placement_panel()
	elif main.selected_gem!=null:tower_panel(main.selected_gem)
	elif main.phase in ["place","select"]:draft_panel()
	else:battle_panel()
	filigree(1409,575,336)
	panel_title(1244,608,"来袭情报","第 %02d 波"%front())
	var w=330.0/groups.size()
	for i in groups.size():
		var g=groups[i]
		var et=main.waves_data.enemies[g.type]
		var x=1244+i*w
		var single=groups.size()==1
		box(x,638,w-3,81,BG,LINE)
		if groups.size()>=3:
			icon(g.type,x+w*.5,663,52)
			center(x+w*.5,700,"%s ×%d"%[et.name,g.count],15,TEXT)
			add_area(Rect2(x,638,w,81),func():page=6;species=main.waves_data.enemies.keys().find(g.type);modal="book",main.enemy_tip({"type":g.type,"hp":et.hp*main.hp_factor(front()),"maxhp":et.hp*main.hp_factor(front())}))
			continue
		icon(g.type,x+46 if single else x+38,677,82 if single else 69)
		txt(x+100 if single else x+72,663,et.name,19,TEXT,bold)
		txt(x+100 if single else x+72,693,"× %d"%int(g.count),17,HOT,bold)
		if single:right(1557,679,"生命 %d"%roundi(et.hp*main.hp_factor(front())),16,FAINT)
		add_area(Rect2(x,638,w,81),func():page=6;species=main.waves_data.enemies.keys().find(g.type);modal="book",main.enemy_tip({"type":g.type,"hp":et.hp*main.hp_factor(front()),"maxhp":et.hp*main.hp_factor(front())}))
	wrapped(1245,748,advice,328,16,TEXT)
	if not main.traps.pending.is_empty():
		btn(1244,811,330,62,"返回陷阱工坊    G",open_traps)
		return
	var count=0
	if main.phase in ["place","select","ready"] and not main.combo_used_this_wave:
		var inventory=main.stock(false)
		for rec in main.combo_recipes:
			if main.needs(rec,inventory).n==0:count+=1
	var label="合成祭坛    F" if count==0 else "合成祭坛    ·    %d 项就绪"%count
	if main.combo_used_this_wave:label="本波已合成"
	if main.wave_active:btn(1244,811,330,62,"查看配方图鉴",func():modal="book",1,20)
	else:btn(1244,811,330,62,label,main.open_altar_manual if not main.combo_used_this_wave else Callable(),1,20,"每波一次，放满后可使用本轮的五颗宝石")

func screen(c):return main.cam.unproject_position(main.cell_center3(c)+Vector3.UP*.07)
func circle_cell(c,r,col):
	var p=screen(c)
	var points=PackedVector2Array()
	var rr=r*900/main.cam_d
	for i in 65:
		var a=i*TAU/64
		points.append(p+Vector2(cos(a),sin(a)*.669)*rr)
	paint.draw_colored_polygon(points,Color(col,.09))
	paint.draw_polyline(points,Color(col,.84),2,true)
func world():
	var t=main.effect_time
	if main.route_visible:
		var path=main.map_path()
		var s=900.0/main.cam_d
		var count=int(path.size()/6.0)+1
		for i in count:
			var progress=fmod(i*6+t*2.17,path.size()-1.0)
			var j=int(progress)
			if main.traps.cells.has(path[j]):continue
			var a=screen(path[j])
			var b=screen(path[j+1])
			var p=a.lerp(b,progress-j)
			if main._overlaps.has(path[j]) and main._overlaps.has(path[j+1]):p+=a.direction_to(b).orthogonal()*s*.112
			if p.x<0 or p.x>1232 or p.y<70 or p.y>828:continue
			var d=a.direction_to(b)
			var v=d.orthogonal()
			glow(p.x,p.y,.45*s,Color(1,.61,.09,.53))
			poly([p+d*s*.167,p-d*s*.115+v*.103*s,p-d*s*.115-v*.103*s],Color("ffe295"))
		for i in main.grid.waypoints.size():
			var p=screen(main.grid.waypoints[i])
			var col=HOT if i==0 else (CYAN if i==6 else GOLD)
			var r=clampf(s*.45,14,27)
			glow(p.x,p.y,r*2.1,Color(col,.3))
			rhomb(p.x,p.y,r*1.21,Color("452b18"))
			rhomb(p.x,p.y,r*1.14,col)
			paint.draw_circle(p,r+1,Color("151818"),true,-1,true)
			paint.draw_arc(p,r-1,0,TAU,40,col,2,true)
			center(p.x,p.y-1,"S" if i==0 else ("M" if i==6 else str(i)),int(r*1.22),col)
		for g in groups:
			if main.waves_data.enemies[g.type].get("fly",false):
				var a=screen(main.grid.spawn)
				var b=screen(main.grid.exit_pt)
				paint.draw_dashed_line(a+Vector2(14,-9),b-Vector2(14,9),Color(.3,.94,1,.75),1.8,9)
				break
	# Glowing sconces and wisps in the rock surrounding the board
	for side in [-1,1]:
		for axis in [0,1]:
			for offset in [-16.4,-12.45,-5.9,5.9,12.45,16.4]:
				var q=Vector3(side*16.64,.10,offset)
				if axis:q=Vector3(offset,.10,side*16.64)
				var p=main.cam.unproject_position(Vector3(16,0,16)+q)
				glow(p.x,p.y,900/main.cam_d*(1.1+.08*sin(t*3+offset)),Color(1,.52,.075,.76))
	for i in 45:
		var p=Vector2(fmod(i*382.23,1215),fmod(i*154.4+900-fmod(t*7,900),900))
		if p.x<99 or p.x>1124 or p.y<110 or p.y>790:
			paint.draw_circle(p,1.3,Color(.43,1,.99,.48+.38*sin(t*1.5+i)))
	var g=main.selected_gem if main.selected_gem!=null else main.chosen_keep
	if g!=null:circle_cell(g.cell,main.radius(g),main.gem_color(g).lightened(.3))
	if not main.wave_active:
		for q in main.placed_this_wave:
			var p=screen(q.cell)
			var y=p.y-900/main.cam_d*1.14-4*sin(t*3)
			var col=CYAN if main.chosen_keep==q else GOLD
			poly([Vector2(p.x-6,y-7),Vector2(p.x+6,y-7),Vector2(p.x,y)],col)
	if not on_board(pointer) or covered() or main.hover_cell.x<0 or main.swap_mode or not main.traps.pending.is_empty():return
	var c=main.hover_cell
	var under=main.gem_at(c)
	if under!=null and g==null:circle_cell(c,main.radius(under),main.gem_color(under).lightened(.3))
	if main.phase=="place" and not main.hammer_mode and g==null and main.preview.get("ok",false) and main.draft.size():
		var gem=main.draft[main.draft_idx]
		circle_cell(c,main.radius(gem),main.gem_color(gem).lightened(.36))
		if main.preview.has("path"):
			for pt in main.preview.path:
				if main._path_cells.has(pt):continue
				var a=screen(pt)
				rhomb(a.x,a.y,5,CYAN)
			txt(pointer.x+22,pointer.y-11,"+%d 格"%main.preview.diff,17,CYAN,bold)
	if under!=null or main.wave_active:card_tip=main._hover_tip(pointer,c)
func footer():
	rectangle(0,817,1220,83,Color("161a1c"))
	wash(0,818,1220,82,Color(.275,.322,.3,.35),Color(.04,.044,.056,.26))
	line(0,817,1220,817,BRASS,2)
	line(0,821,1220,821,LINE)
	var title={"place":"布阵","select":"留塔","wave":"防守","ready":"备战","altar":"祭坛"}[main.phase]
	if main.hammer_mode:title="拆除"
	if main.swap_mode:title="换位"
	if not main.traps.pending.is_empty():title="铺设"
	box(23,838,89,40,Color("223e38"),Color("497363"))
	center(67,857,title,21,CYAN,head)
	var t="左键放置宝石，放满 5 颗后保留 1 颗"
	if main.phase=="select":t="再点一次场上宝石或按空格确认留塔"
	if main.phase=="wave":t="点击防御塔可查看射程与本波伤害"
	if main.phase=="ready":t="整备完毕，按空格开始防守"
	if main.selected_gem!=null:t="右键取消选择"
	if main.hammer_mode:t="点击石块拆除，每次花费 15 金"
	if main.msg!=info:
		info=main.msg
		toast_t=main.effect_time+3.25
	if main.effect_time<toast_t and info!="":t=info
	if not main.traps.pending.is_empty() and main.effect_time>=toast_t:t="点击高亮石路铺设，右键取消"
	txt(130,842,t,15 if t.length()>24 else 17,TEXT,bold)
	if main.wave_active:
		btn(551,834,124,49,"配方  "+("开" if main.show_recipes else "关"),func():main.show_recipes=not main.show_recipes,0,17,"悬停宝石时显示相关配方   V")
	else:
		var inv=main.stock(false)
		var n=0
		if not main.traps.used:
			for r in main.traps.recipes.values():
				if main.needs(r,inv).n==0:n+=1
		btn(551,834,124,49,"陷阱  G"+(" · %d"%n if n else ""),open_traps,2 if n>0 or not main.traps.pending.is_empty() else 0,17,"陷阱工坊   G\n不限等级，优先使用本轮宝石")
	txt(130,874,"路径 %d 格    ·    Tab 换石    ·    滚轮缩放    ·    中键拖动"%(main.map_path().size()-1),15,FAINT)
	var options=[
		["aim","居中",func():main.cam_d=28.;main._apply_cam(),"回到全图视角   C"],
		["route","路线",main._toggle_route,"显示或隐藏路线   T"],
		["hammer","拆石",main._toggle_hammer if not main.wave_active else Callable(),"拆除石块   H"],
		["book","图鉴",func():modal="book","36 条合成配方   B"]]
	for i in 4:
		var x=687+i*131
		var o=options[i]
		var active=(i==2 and main.hammer_mode) or (i==1 and main.route_visible)
		btn(x,834,119,49,"    "+o[1],o[2],2 if active else 0,17,o[3])
		glyph(x+25,859,o[0],GOLD if o[2].is_valid() else FAINT)
	if pin!="" and main.traps.pending.is_empty():
		var rec=main.combo_by_id[pin]
		var need=main.needs(rec,main.stock(true))
		var tracking="追踪  "+rec.name+"     "+("缺  "+need.text if need.n else "材料已齐")
		var w=body.get_string_size(tracking,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+62
		box(120,118,w,44,NAVY,BRASS)
		txt(138,139,tracking,17,GOLD)
		btn(120+w-39,123,32,32,"×",func():pin="")
func show_altar(opts):
	altar_index=0
	target_i=0
	core_i=0
	modal="altar"
func hide_altar():
	modal=""
func modal_frame(w,h,title):
	var x=800-w*.5
	var y=450-h*.5
	box(x-5,y-5,w+10,h+10,Color("0b0f10"),BRASS,14)
	box(x,y,w,h,NAVY,LINE,11)
	wash(x+1,y+1,w-2,81,Color(.344,.279,.201,.31),Color.TRANSPARENT)
	filigree(x+w*.5,y+82,w-63)
	mark(x+61,y+41,28)
	txt(x+110,y+39,title,28,GOLD,head)
	if modal!="resume" and not main.game_over:
		btn(x+w-67,y+20,43,41,"×",close,0,22)
func close():
	if main.altar_open:main.on_altar_skip()
	elif modal!="":modal=""
	else:main.paused=false
func mat_text(rec):
	if rec.id=="philosophers_stone":return "5 种颜色各一座 ≥ Lv.4"
	if rec.id=="gem_giant":return "3 种不同的 Lv.5 战士"
	var mats=[]
	for q in rec.requires:
		mats.append(main.combo_by_id[q[0].substr(1)].name if q[0].begins_with("@") else main.gems_data[q[0]].name+str(int(q[1])))
	return " + ".join(mats)
func book():
	modal_frame(1320,800,"矿谷图鉴")
	for j in 5:
		btn(175+j*151,151,139,45,names[j],func():page=j,2 if page==j else 0)
	btn(931,151,139,45,"原石",func():page=5,2 if page==5 else 0)
	btn(1082,151,139,45,"怪物",func():page=6;watch=front(),2 if page==6 else 0)
	btn(1233,151,190,45,"波次预报",func():page=7;watch=front(),2 if page==7 else 0)
	if page==6:
		bestiary()
		return
	if page==7:
		forecast()
		return
	if page==5:
		basics()
		return
	right(1350,91,"数字为材料等级   ·   点击追踪   ·   悬停查看缺少的材料",16,FAINT)
	var row=0
	var book_stock=main.stock(true)
	for rec in main.combo_recipes:
		if rec.tier!=names[page]:continue
		var x=175+(row%2)*630
		var y=218+floor(row/2.)*121
		var miss=main.needs(rec,book_stock).n
		var r=Rect2(x,y,618,110)
		var focused=pin==rec.id
		box(x,y,618,110,Color("2b423e") if r.has_point(pointer) else BG,GOLD if focused else (CYAN if miss==0 else LINE))
		icon(rec.id,x+58,y+55,96)
		txt(x+121,y+21,rec.name,20,GOLD,bold)
		right(x+597,y+21,("追踪中   " if focused else "")+("已齐全" if miss==0 else "缺 %d 件"%miss),16,CYAN if not miss else FAINT,bold)
		txt(x+121,y+53,mat_text(rec),16,TEXT)
		txt(x+121,y+84,rec.desc,16,FAINT)
		add_area(r,func():
			pin=rec.id if pin!=rec.id else ""
			modal="", get_recipe_tooltip(rec))
		row+=1
func basics():
	var types=main.gems_data.keys()
	for i in 6:
		var x=176+(i%2)*630
		var y=220+floor(i/2.)*197
		var k=types[i]
		var g={"type":k,"lv":1}
		var color=main.gem_color(g).lightened(.31)
		box(x,y,615,180,BG,LINE)
		glow(x+91,y+88,92,Color(color,.28))
		icon(k,x+91,y+90,157)
		txt(x+182,y+31,main.gem_name(g),23,color,bold)
		txt(x+182,y+75,main.table(g).desc,17,TEXT)
		txt(x+182,y+114,"Lv.1    "+main.stats(g),17,FAINT)
		g.lv=5
		txt(x+182,y+144,"Lv.5    "+main.stats(g),17,FAINT)
func bestiary():
	var types=main.waves_data.enemies.keys()
	var lower=["一组沿路前进的地面怪，交叉路口适合溅射。","速度快，蓝宝石可延长输出时间。","高物防，使用月光石等魔法塔。","直飞矿洞。沿横向中线布置紫水晶。","进入月光石真视范围后，其他塔也能攻击。","半血后加速，提前部署减速与冰冻。","数量多，使用红宝石的溅射或黄玉的分裂。","高魔抗，换用物理塔或纯粹伤害。","高速飞行，需要多段对空火力。","隐身飞行。中线需要同时布置真视和对空塔。","双抗与回复兼备。使用纯粹伤害，无法吞噬或处决。","第一位首领。尽量延长地面路线。","持续回复。用单体暴击和减速创造击杀机会。","半血狂暴，突破立即摧毁矿洞。必须在出口之前击杀。"]
	for i in types.size():
		var x=175+(i%7)*180
		var y=219+floor(i/7.)*151
		box(x,y,169,140,Color("264b42") if species==i else BG,CYAN if species==i else LINE)
		icon(types[i],x+84,y+53,106)
		center(x+84,y+117,main.waves_data.enemies[types[i]].name,17,TEXT)
		add_area(Rect2(x,y,169,140),func():species=i)
	var et=main.waves_data.enemies[types[species]]
	box(175,535,1249,275,BG,LINE)
	glow(323,670,144,Color(.38,.64,1,.24))
	icon(types[species],323,674,245)
	txt(493,582,et.name,26,GOLD,head)
	txt(493,643,"基础生命  %d      移速  %.2f 格/秒       赏金  %d       突破损失  %d"%[et.hp,et.speed,et.bounty,et.leak],19,TEXT)
	txt(493,697,"物理减伤  %d%%      魔法减伤  %d%%      每秒回复  %d       %s"%[roundi(et.armor*100),roundi(et.magicRes*100),et.get("regen",0),"飞行" if et.get("fly",false) else "地面"],18,FAINT)
	txt(493,760,lower[species],18,CYAN)
func forecast():
	watch=clampi(watch,1,60)
	for j in 60:
		var x=176+j%10*79
		var y=230+floor(j/10.)*89
		btn(x,y,68,73,"%02d"%(j+1),func():watch=j+1,2 if j+1==watch else (3 if (j+1)%10==0 else 0),18)
	txt(180,790,"红色为首领波。数字代表波次，右侧显示出场顺序和单只生命。",17,FAINT)
	box(982,230,442,562,BG,LINE)
	panel_text(1012,270,"第 %02d 波"%watch)
	var roster=main.wave_groups(watch)
	for i in roster.size():
		var y=356+i*130
		var entry=roster[i]
		var et=main.waves_data.enemies[entry.type]
		icon(entry.type,1058,y,112)
		txt(1135,y-25,et.name+"  × %d"%entry.count,21,TEXT,bold)
		txt(1135,y+19,"生命 %d    突破 −%d"%[roundi(et.hp*main.hp_factor(watch)),et.leak],17,FAINT)
		add_area(Rect2(995,y-61,405,122),func():species=main.waves_data.enemies.keys().find(entry.type);page=6,"查看怪物详情")
	btn(1010,707,385,52,"回到当前波次",func():watch=front())
func panel_text(x,y,t):
	txt(x,y,t,23,GOLD,head)
func get_recipe_tooltip(rec):
	var g={"cid":rec.id,"lv":1}
	var t=main.stats(g)
	if rec.has("special_requires"):return t+"\n"+mat_text(rec)
	var available=main.placed_gems.duplicate()
	for req in rec.requires:
		var k=req[0]
		var found=null
		for a in available:
			if k=="@"+a.get("cid","") or (a.get("type","")==k and a.lv==req[1]):
				found=a
				break
		if found:available.erase(found)
		t+="\n"+("已有   " if found else "缺少   ")+(main.combo_by_id[k.substr(1)].name if k.begins_with("@") else main.gems_data[k].name+" Lv.%d"%req[1])
	return t
func altar():
	modal_frame(1090,668,"合成祭坛    /    每波一次")
	var opts=main.altar_options
	var opt=opts[altar_index]
	var rec=opt.recipe
	var mats=opt.gems
	var boost=rec.get("boost",false)
	var picks=mats if not boost else main.placed_gems.filter(func(g):return not g.has("cid") and g.lv<5 and (main.altar_from!="place" or not main.placed_this_wave.has(g)))
	var use_new=mats.any(func(g):return g in main.placed_this_wave)
	center(800,237,"第 %d / %d 项"%[altar_index+1,opts.size()],17,FAINT)
	btn(307,288,147,49,"上一项",func():cycle(-1))
	btn(1146,288,147,49,"下一项",func():cycle(1))
	glow(625,339,116,Color(GOLD,.23))
	icon(rec.id,625,337,168)
	txt(738,298,rec.name,28,GOLD,head)
	txt(738,341,main.stats({"cid":rec.id,"lv":1}) if not boost else "不消耗材料",19,TEXT)
	txt(738,381,rec.desc,17,CYAN)
	line(300,442,1300,442,LINE)
	center(800,479,mat_text(rec),21)
	var idx=target_i if boost else core_i
	if picks.size():
		var g=picks[idx]
		center(800,538,("升级目标" if boost else "成品位置")+"    "+main.gem_name(g)+"     (%d, %d)"%[g.cell.x+1,g.cell.y+1],19,GOLD)
		btn(1102,516,152,44,"切换位置",func():
			if boost:target_i=(target_i+1)%picks.size()
			else:core_i=(core_i+1)%picks.size())
	center(800,609,"免费提升一座普通塔 1 级，最高 5 级" if boost else ("消耗所列材料，其余新宝石变石块。本轮只留合成塔。" if use_new else "占用所选材料的格子，其他材料变石块。"),17,FAINT,body)
	btn(464,669,317,61,"跳过并保留材料",main.on_altar_skip)
	btn(806,669,324,61,"确认升阶" if boost else "确认合成",func():
		if boost:opt.target=picks[target_i]
		else:
			var core=mats.pop_at(core_i)
			mats.push_front(core)
		main.on_altar_pick(opt),1,21)
func cycle(d):
	altar_index=posmod(altar_index+d,main.altar_options.size())
	target_i=0
	core_i=0
func help():
	modal_frame(1050,740,"矿谷手册")
	var items=[
		["01   布阵","左键放 5 颗，选中其中 1 颗后再点一次确认。其余变成挡路石块。","Tab 切换宝石，Z 撤回，Q 沿路自动补齐。新手可优先留靠近 2、4、5 号路标的塔。"],
		["02   迷宫","地面怪从 S 经 1 到 5 号路标再到 M。可迫使它们绕路，不能封死通道。","飞行怪直穿横向中线。用紫水晶对空，月光石揭露隐身，翡翠增幅相邻物理塔。"],
		["03   合并与换位","普通塔换石块免费。合成塔可花 100 金与任意石块或合成塔交换。点相邻同色同级塔合并。","四向相邻两颗升 1 级，四颗连通升 2 级，上限 5。战士吃相邻同色 3 级以上普通塔晋升。"],
		["04   祭坛","F 打开祭坛，每波限一次，无需相邻。放满后可直接用本轮新宝石，成品占留塔名额。","B 查看配方，点击追踪。旧塔能花金币精炼。第 60 波必须击杀深渊领主。"],
		["05   陷阱","G 打开工坊，消耗两颗原石合成，每波一次。点击石路铺设，原位变石块，仍可留塔。","陷阱只触发地面怪。准备阶段点陷阱可移动。路标不能铺设。V 开关配方提示。"],
		["06   操作","右键取消，H 拆石，T 显示线路，滚轮缩放，中键或 WASD 平移，C 居中。","数字 1–4 调速，空格确认或暂停，F11 全屏，R 重新开始。每波结束自动保存。"]]
	for i in items.size():
		var y=186+i*90
		txt(318,y,items[i][0],20,CYAN,bold)
		txt(318,y+29,items[i][1],17,TEXT)
		txt(318,y+55,items[i][2],16,FAINT)
	btn(659,738,282,54,"返回游戏",close,1,19)
func reset_all():
	main.clear_save()
	main.restart()
func dialogs():
	hits.clear()
	card_tip=""
	rectangle(0,0,1600,900,Color(.006,.02,.044,.77))
	if modal=="altar":altar()
	elif modal=="traps":workshop()
	elif modal=="swap":swap_dialog()
	elif modal=="book":book()
	elif modal=="help":help()
	elif main.game_over:
		modal_frame(680,453,"矿谷守住了" if main.mine_hp>0 else "矿洞失守")
		center(800,370,"第 %d 波   ·   击杀 %d   ·   漏怪 %d"%[main.wave,main.stat_kills,main.losses],22,TEXT)
		center(800,431,"防御塔 %d 座    ·    发现秘方 %d 种"%[main.placed_gems.size(),main.unlocked_secrets.size()],19,CYAN)
		btn(573,534,454,68,"再来一局",reset_all,1,22)
	elif modal in ["reset","resume"]:
		var resume=modal=="resume"
		modal_frame(694,365,"发现波次存档" if resume else "重新开始")
		center(800,427,"第 %d 波   ·   耐久 %d   ·   金币 %d"%[main.resume_data.wave+1,main.resume_data.mine,main.resume_data.gold] if resume else "当前进度和自动存档将被清除，确认重开？",20)
		btn(510,510,274,61,"放弃存档" if resume else "取消",func():modal="reset" if resume else "")
		btn(812,510,274,61,"继续防守" if resume else "确认重开",main.restore if resume else reset_all,1)
	else:
		modal_frame(624,560,"已暂停")
		btn(548,289,504,60,"继续游戏",close,1,22)
		btn(548,368,248,51,"音效   "+("关" if main.muted else "开"),func():main.muted=not main.muted)
		btn(805,368,247,51,"伤害数字   "+("关" if main.quiet else "开"),func():main.quiet=not main.quiet)
		btn(548,434,504,51,"留塔后自动开波     "+("开" if main.auto_start else "关"),func():main.auto_start=not main.auto_start)
		btn(548,500,248,50,"游戏说明",func():modal="help")
		btn(805,500,247,50,"重新开始",func():modal="reset",3)
		center(800,590,"每波结束自动保存，重进从最近一波布阵开始",16,FAINT,body)
		btn(548,627,504,49,"退出游戏",func():main.get_tree().quit())
func tooltip():
	if card_tip=="":return
	var lines=card_tip.split("\n")
	var w=260
	for l in lines:w=maxf(w,body.get_string_size(l,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+42)
	var h=lines.size()*28+25
	var x=pointer.x+21 if pointer.x<1020 else pointer.x-w-22
	var y=clampf(pointer.y+19,6,891-h)
	box(x,y,w,h,Color("141919fb"),BRASS,8)
	for i in lines.size():txt(x+18,y+25+28*i,lines[i],17,GOLD if i==0 else TEXT,bold if i==0 else body)
func draw():
	pointer=paint.get_viewport().get_mouse_position()
	hits.clear()
	card_tip=""
	inspected=null
	refresh_wave()
	world()
	trap_overlay()
	header()
	footer()
	sidebar()
	recipe_sheet()
	if covered():dialogs()
	if forced_tip!="":pointer=forced_pos;card_tip=forced_tip
	tooltip()
	paint.mouse_default_cursor_shape=Control.CURSOR_ARROW
	for h in hits:
		if h[0].has_point(pointer) and h[1].is_valid():
			paint.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
			break

var forced_tip=""
var forced_pos=Vector2.ZERO
func show_tip(value,pos):
	forced_tip=value
	forced_pos=pos
	paint.queue_redraw()


# Non-modal recipe sheet. It changes sides before the cursor can cover a cell.
func recipe_focus():
	if inspected!=null:return inspected
	if on_board(pointer):
		var under=main.gem_at(main.hover_cell)
		if under!=null:return under
	if main.selected_gem!=null:return main.selected_gem
	if main.chosen_keep!=null:return main.chosen_keep
	if not main.placed_this_wave.is_empty():return main.placed_this_wave.back()
	return null

func recipe_rows(g):
	var inventory=main.stock(true)
	var available=main.stock(false)
	var towers=[]
	var floors=[]
	for rec in main.combo_recipes+main.traps.recipes.values():
		if not main.uses_gem(rec,g):continue
		var want=main.needs(rec,inventory)
		var trap=rec.has("pair")
		var used=main.traps.used if trap else main.combo_used_this_wave
		var ready=want.n==0 and not main.wave_active and not used and main.needs(rec,available).n==0
		var label="缺  "+want.text
		if want.n==0:
			if main.wave_active:label="下波可用"
			elif used:label="本波已用"
			elif not ready:label="已齐，待放满"
			else:label="可铺设   G" if trap else "可合成   F"
		var dest=floors if trap else towers
		dest.append({"rec":rec,"n":want.n,"label":label,"ready":ready})
	for group in [towers,floors]:group.sort_custom(func(a,b):return a.n<b.n)
	return [towers,floors]

func recipe_sheet():
	if covered() or not main.show_recipes or main.hammer_mode or main.swap_mode or not main.traps.pending.is_empty():return
	var g=recipe_focus()
	if g==null:return
	var lists=recipe_rows(g)
	var count=lists[0].size()+lists[1].size()
	var sections=int(not lists[0].is_empty())+int(not lists[1].is_empty())
	var top=102 if pin=="" else 174
	var stride=mini(57,floori((802.-top-70.-sections*33)/maxi(1,count)))
	var height=73+stride*count+sections*33 if count else 111
	var w=362
	var x=21 if screen(g.cell).x>608 else 1199-w
	if Rect2(x-8,top-8,w+16,height+16).has_point(pointer):x=1199-w if x==21 else 21
	box(x+3,top+5,w,height,Color("080c0c33"))
	box(x,top,w,height,Color("101918ce"),BRASS,4)
	line(x+4,top+3,x+w-4,top+3,Color("dab27085"))
	wash(x+1,top+1,w-2,62,Color(main.gem_color(g),.21),Color.TRANSPARENT)
	glow(x+35,top+31,39,Color(main.gem_color(g),.32))
	icon(g.get("cid",g.get("type","")),x+34,top+32,55)
	txt(x+67,top+23,main.gem_name(g)+"   Lv.%d"%g.lv,20,GOLD,bold)
	txt(x+67,top+47,"相关配方   %d 项"%count,15,FAINT)
	right(x+w-16,top+34,"V  隐藏",15,FAINT)
	var y=top+64
	if not count:txt(x+18,y+17,"此塔已是最终形态",17,CYAN)
	for i in 2:
		if lists[i].is_empty():continue
		rectangle(x+1,y,w-2,31,Color("71614946"))
		rhomb(x+19,y+16,4,GOLD)
		txt(x+32,y+15,"合成塔    F" if not i else "陷阱    G",16,GOLD,bold)
		right(x+w-16,y+15,"需指定等级" if not i else "材料不限等级",14,FAINT)
		y+=33
		for row in lists[i]:
			var rec=row.rec
			var cy=y+stride*.5
			if row.ready:
				rectangle(x+1,y,w-2,stride-1,Color("3a966c42"))
				rectangle(x+1,y,3,stride-1,CYAN)
			if i:sigil(rec,x+32,cy,mini(36,stride-4))
			else:icon(rec.id,x+32,cy,mini(52,stride))
			var v=minf(11,stride*.214)
			txt(x+62,cy-v,rec.name,17,TEXT,bold)
			if i:right(x+w-16,cy-v,rec.tag,15,rec.tint)
			txt(x+62,cy+v,row.label,15 if row.label.length()<18 else 14,CYAN if row.ready else (Color("ffb28c") if row.n else GOLD))
			line(x+13,y+stride-1,x+w-13,y+stride-1,Color("eed5a51f"))
			y+=stride

func sigil(rec,x,y,size):
	paint.draw_texture_rect(rec.icon,Rect2(x-size*.5,y-size*.5,size,size),false)

func open_traps():
	if not main.traps.can_plan():return
	if not main.traps.pending.is_empty():main.traps.cancel()
	var focus=recipe_focus()
	var best=-99
	var inv=main.stock(true)
	for r in main.traps.recipes.values():
		var score=4*int(focus!=null and main.uses_gem(r,focus))-main.needs(r,inv).n*6
		if score>best:
			best=score
			pick_trap(r.id)
	modal="traps"

func pick_trap(id):
	trap_id=id
	ingredients=[0,0]

func workshop():
	modal_frame(1260,746,"陷阱工坊")
	var field=main.traps
	var inv=main.stock(true)
	var legal=main.stock(false)
	right(1320,118,"已铺设 %d 处    ·    "%field.cells.size()+("本波已合成" if field.used else "每波可合成 1 处"),17,FAINT)
	txt(211,196,"选择陷阱",20,GOLD,bold)
	right(902,196,"两色原石，不限等级",16,FAINT)
	var i=0
	for r in field.recipes.values():
		var x=210+i%2*352
		var y=225+floori(i/2.)*126
		var rect=Rect2(x,y,340,114)
		var missing=main.needs(r,inv)
		var selected=trap_id==r.id
		var good=missing.n==0
		box(x,y,340,114,Color("253e38") if selected else (Color("333b39") if rect.has_point(pointer) else BG),r.tint if selected else LINE,4,2 if selected else 1)
		glow(x+49,y+55,50,Color(r.tint,.27))
		sigil(r,x+49,y+55,70)
		txt(x+100,y+24,r.name,21,TEXT,bold)
		right(x+321,y+24,r.tag,16,r.tint,bold)
		for j in 2:
			var key=r.pair[j]
			icon(key,x+112+j*110,y+59,34)
			txt(x+133+j*110,y+59,main.gems_data[key].name,16,CYAN if inv.counts.has(key) else FAINT)
		var status="缺  "+missing.text
		if good:status="材料齐全" if main.needs(r,legal).n==0 else "已齐，待放满 5 颗"
		txt(x+100,y+92,status,15,CYAN if good else Color("e6a78f"))
		add_area(rect,func():pick_trap(r.id))
		i+=1
	var rec=field.recipes[trap_id]
	box(931,178,460,541,Color("11191a"),LINE)
	wash(932,179,458,157,Color(rec.tint,.125),Color.TRANSPARENT)
	glow(1008,254,79,Color(rec.tint,.26))
	sigil(rec,1008,254,104)
	txt(1082,231,rec.name,29,GOLD,head)
	txt(1083,277,"半径 %.1f 格   ·   冷却 %.1f 秒"%[rec.radius,rec.cd],17,FAINT)
	var pair=[]
	for j in 2:
		var key=rec.pair[j]
		var pool=field.options(key)
		var y=406+j*71
		box(956,y,410,62,BG,LINE)
		icon(key,989,y+30,55)
		if pool.is_empty():
			txt(1024,y+30,"缺少"+main.gems_data[key].name,18,HOT)
			continue
		var g=pool[ingredients[j]]
		pair.append(g)
		var fresh=g in main.placed_this_wave
		txt(1024,y+18,"%s   Lv.%d"%[main.gem_name(g),g.lv],17,TEXT,bold)
		txt(1024,y+43,("本轮宝石" if fresh else "消耗旧塔")+"   (%d, %d)"%[g.cell.x+1,g.cell.y+1],15,CYAN if fresh else HOT)
		if pool.size()>1:btn(1238,y+11,112,40,"切换 %d/%d"%[ingredients[j]+1,pool.size()],func():ingredients[j]=(ingredients[j]+1)%pool.size(),0,15)
	var ready=field.usable(trap_id,pair)
	var factor=field.power(pair) if pair.size()==2 else 1.
	wrapped(956,328,field.describe(rec,factor),406,18,rec.tint)
	txt(956,384,"将消耗的材料",17,GOLD,bold)
	var common="点击石路后才消耗材料，原位变为石块"
	var warning=common
	if main.chosen_keep in pair:warning="包含已选的留塔，请切换材料或重新选塔"
	elif pair.any(func(g):return g not in main.placed_this_wave):warning="含旧塔，铺设后将失去对应的防御塔"
	txt(960,570,warning,16,HOT if warning!=common else FAINT)
	txt(960,599,"只触发地面怪，不挡路，跨波保留",16,FAINT)
	var label="选择铺设位置" if ready else ("本波已合成陷阱" if field.used else ("放满 5 颗后可铺设" if pair.size()==2 else "缺少材料"))
	var start=func():field.begin(trap_id,pair)
	btn(958,636,406,57,label,start if ready else Callable(),1 if ready else 0,20)
	center(800,773,"陷阱与祭坛次数独立。准备阶段点击已铺设的陷阱，可免费移到其他石路。",17,FAINT,body)

func confirm_swap(cell):
	if not main.valid_swap(main.selected_gem,cell):return
	if main.gold<main.SWAP_COST:
		main.msg="金币不足，换位需要 100 金"
		return
	swap_cell=cell
	modal="swap"

func swap_dialog():
	modal_frame(706,374,"确认换位")
	var a=main.selected_gem
	var b=main.gem_at(swap_cell)
	icon(a.cid,644,427,121)
	center(644,511,main.gem_name(a),20,TEXT)
	if b!=null:icon(b.cid,956,427,121)
	else:
		rhomb(956,427,40,Color("737267"))
		rhomb(956,427,28,Color("454941"))
	center(956,511,main.gem_name(b) if b!=null else "石块",20,TEXT)
	glyph(800,426,"route",GOLD)
	center(800,467,"%d 金 → %d 金"%[main.gold,main.gold-main.SWAP_COST],16,GOLD)
	btn(503,554,274,53,"取消",close)
	btn(819,554,274,53,"确认换位   100 金",func():
		modal=""
		main.swap_combo(a,swap_cell),1,19)

func placement_panel():
	var field=main.traps
	var rec=field.recipes[field.pending.id]
	panel_title(1244,116,"移动陷阱" if field.pending.has("from") else "铺设陷阱","右键取消")
	glow(1409,228,122,Color(rec.tint,.2))
	sigil(rec,1409,228,137)
	center(1409,337,rec.name,28,GOLD,head)
	var power=field.cells[field.pending.from].factor if field.pending.has("from") else field.power(field.pending.pair)
	wrapped(1244,385,field.describe(rec,power),330,17,rec.tint)
	center(1409,466,"点击高亮石路，避开路标",18,TEXT)
	btn(1244,506,330,47,"取消铺设",field.cancel)

func trap_overlay():
	var field=main.traps
	var s=900./main.cam_d
	if not field.pending.is_empty():
		var rec=field.recipes[field.pending.id]
		for cell in main._path_cells:
			if not field.can_place(cell):continue
			var q=screen(cell)
			if q.x< -s or q.x>1220+s or q.y<77-s or q.y>817+s:continue
			paint.draw_rect(Rect2(q-Vector2(.46,.3)*s,Vector2(.92,.60)*s),Color(rec.tint,.38))
			rhomb(q.x,q.y,clampf(.082*s,2,5),Color.WHITE)
		if field.can_place(main.hover_cell) and on_board(pointer):
			circle_cell(main.hover_cell,rec.radius,rec.tint)
			var p=screen(main.hover_cell)
			sigil(rec,p.x,p.y,maxf(26,s*.84))
	if main.swap_mode:
		var targets=main.blocks.keys()
		for g in main.placed_gems:
			if g.has("cid") and g!=main.selected_gem:targets.append(g.cell)
		for target in targets:
			var pt=screen(target)
			rhomb(pt.x,pt.y-.61*s,5,GOLD)
	for t in field.cells.values():
		var pos=screen(t.cell)
		if pos.x< -s or pos.x>1220+s or pos.y<77-s or pos.y>817+s:continue
		var rec=field.recipes[t.id]
		if not t.online:
			paint.draw_circle(pos,clampf(s*.39,10,21),Color("47161c"),true,-1,true)
			center(pos.x,pos.y-1,"!",19,HOT)
		elif main.wave_active and t.cd>0:
			var fraction=1.-t.cd/rec.cd
			if fraction>.005:
				var arc=PackedVector2Array()
				for i in 25:
					var angle=TAU*fraction*i/24.-PI*.5
					arc.append(pos+Vector2(cos(angle),sin(angle)*.669)*s*.469)
				paint.draw_polyline(arc,rec.tint,1.8,true)
		if not covered() and on_board(pointer) and main.hover_cell==t.cell and field.pending.is_empty() and not main.swap_mode:
			circle_cell(t.cell,rec.radius,rec.tint)
			var detail="点击免费移动" if not main.wave_active else "本波伤害 %d    冷却 %.1f 秒"%[roundi(t.dealt),t.cd]
			if not t.online:detail="路线已改变，准备阶段可免费移动"
			card_tip=rec.name+"   ·   "+rec.tag+"\n"+field.describe(rec,t.factor)+"\n"+detail
