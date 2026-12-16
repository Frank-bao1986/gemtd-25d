"""GemTD 2.5D • build the new vertex-painted GLBs with CPython 3.10+, no packages.
Coordinates in grid units. Y up, +Z forward. Separate animated nodes use explicit pivots.
Run on a working copy. Overwrites models in this project only.
"""
import json,math,struct,os,random
from math import sin,cos,pi,sqrt
from pathlib import Path
root=Path(__file__).resolve().parents[1]
os.chdir(root)
T=pi*2
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def mul(a,k):return tuple(x*k for x in a)
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def unit(a):return mul(a,1/max(1e-8,sqrt(sum(x*x for x in a))))
def rgb(h):
 if isinstance(h,tuple):return h
 return tuple((k/255)**2.2 for k in bytes.fromhex(h))
def shade(h,t):return tuple(min(1,v*t) for v in rgb(h))
def mix(a,b,w):return add(mul(rgb(a),1-w),mul(rgb(b),w))
def reset():
 global data
 data={}
 part('Body')
def part(name='Body',org=(0,0,0)):
 global buf,pivot
 buf,pivot=data.setdefault(name,([],org))
def tri(a,b,c,col,inside=None):
 n=unit(cross(sub(b,a),sub(c,a)))
 if n==(0.,0.,0.):return
 if inside and sum(x*y for x,y in zip(sub(a,inside),n))<0:
  b,c=c,b;n=mul(n,-1)
 for p in a,b,c:buf.append(sub(p,pivot)+n+rgb(col))
def strip(a,b,col,ctr,spark=0):
 n=len(a)
 for j in range(n):
  i=(j+1)%n
  for k,(p,q,r) in enumerate(((a[j],b[j],b[i]),(a[j],b[i],a[i]))):
   co=col
   if spark:
    s=(j*5+k*3+spark)%9
    co=mix(col,'ffffff',.76 if s==2 else .21 if s==1 else .042 if s==4 else 0) if s<5 else shade(col,[.58,.16,.35,.84][s-5])
   tri(p,q,r,co,ctr)
def lat(p,layers,n=10,flat=1,rot=0,spark=False,lean=0):
 x,y,z=p
 for k,(h,r,col,*extra) in enumerate(layers):
  t=rot+(extra[0] if extra else 0)
  ring=[(x+lean*h+r*sin(i*T/n+t),y+h,z+r*flat*cos(i*T/n+t)) for i in range(n)]
  if k:strip(last,ring,col,(x+lean*(h+old)/2,y+(h+old)/2,z),k if spark else 0)
  last=ring;old=h
def disk(p,r,h,c,n=10,flat=1):
 lat(p,[(-h/2,0,c),(-h/2,r*.88,c),(-h*.28,r,shade(c,.58)),(h*.25,r,c),(h/2,.91*r,mix(c,'fff7d9',.2)),(h/2,0,c)],n,flat,pi/n)
def ball(p,r,c,n=9,m=6,lean=0,spark=False):
 if isinstance(r,(float,int)):r=(r,)*3
 lat(p,[(r[1]*-cos(k*pi/m),r[0]*sin(k*pi/m) if k not in (0,m) else 0,shade(c, .6+.45*k/m),(k%2)*pi/n) for k in range(m+1)],n,r[2]/r[0],0,spark,lean)
def rod(a,b,r,c,f=None,n=7):
 if f==None:f=r
 d=unit(sub(b,a));u=unit(cross(d,(0,1,0) if abs(d[1])<.9 else (1,0,0)));v=cross(u,d)
 ctr=mul(add(a,b),.5)
 A=[];B=[]
 for i in range(n):
  q=add(mul(u,cos(i*T/n)),mul(v,sin(i*T/n)))
  A.append(add(a,mul(q,r)));B.append(add(b,mul(q,f)))
 strip(A,B,c,ctr)
 for i in range(n):
  tri(a,A[i],A[i-1],c,ctr);tri(b,B[i],B[i-1],c,ctr)
def tip(a,b,r,c):rod(a,b,r,c,0)
def loop(p,r,w,c,n=20,tilt=0,yaw=0):
 def q(t):
  x=r*cos(t);z=sin(t)*r*cos(tilt)
  return add(p,(x*cos(yaw)-z*sin(yaw),r*sin(t)*sin(tilt),z*cos(yaw)+x*sin(yaw)))
 for i in range(n):rod(q(i*T/n),q((i+1)*T/n),w,c,n=4)
def wing(poly,c,depth=.06):
 mid=mul(tuple(map(sum,zip(*poly))),1/len(poly))
 for i,pt in enumerate(poly):
  for s in [-1,1]:
   tri(poly[i-1],pt,add(mid,(0,depth*.55,s*depth)),shade(c,[.62,1.28,.85,1.6][i%4]),mid)
def export(name,scale=1):
 G=dict(asset=dict(version="2.0",generator="GemTD / Forge"),scene=0,scenes=[dict(nodes=[])],nodes=[],meshes=[],materials=[{"name":"Enamel","doubleSided":True,"pbrMetallicRoughness":{"metallicFactor":.12,"roughnessFactor":.4}}],bufferViews=[],accessors=[])
 raw=bytearray()
 for key,(vs,p) in data.items():
  if not vs:continue
  i=len(G['nodes']);G['nodes'].append(dict(name=key,mesh=i,translation=mul(p,scale)))
  G['scenes'][0]['nodes'].append(i);attrs={}
  for k,j in [('POSITION',0),('NORMAL',3),('COLOR_0',6)]:
   arr=[mul(v[j:j+3],scale if j==0 else 1) for v in vs]
   attrs[k]=len(G['accessors'])
   G['accessors'].append(dict(bufferView=attrs[k],componentType=5126,count=len(vs),type='VEC3',min=list(map(min,zip(*arr))),max=list(map(max,zip(*arr)))))
   G['bufferViews'].append(dict(buffer=0,byteOffset=len(raw),byteLength=12*len(arr),target=34962))
   raw.extend(b''.join(struct.pack('<fff',*v) for v in arr))
  G['meshes'].append(dict(name=key,primitives=[dict(attributes=attrs,material=0)]))
 G['buffers']=[dict(byteLength=len(raw))]
 desc=json.dumps(G,separators=(',',':')).encode();desc+=b' '*(-len(desc)%4)
 Path('models/'+name+'.glb').write_bytes(struct.pack('<4sIII4s',b'glTF',2,len(desc)+len(raw)+28,len(desc),b'JSON')+desc+struct.pack('<I4s',len(raw),b'BIN\0')+raw)
dark='182039';navy='30375a';stone='445777';gold='f7ad39';brass='a45126';sun='ffe598';white='fcfbff';ice='6af9ff';blood='ff3041';mint='0ff5b6'
def crystal(p,r,h,c,n=6,slant=0,style=0):
 form=[[(0,0),(.35,1),(.68,.86),(1,0)],[(0,0),(.5,1),(.62,1),(.91,.66),(1,0)],[(0,0),(.2,.86),(.78,.86),(1,0)],[(0,0),(.22,.79),(.54,1),(.85,.68),(1,0)]][style]
 lat(p,[(y*h,x*r,mix(c,white,.2) if y==1 else c,k%2*pi/n) for k,(y,x) in enumerate(form)],n,1,.24,True,slant)
def horns(x,y,z,s,c,r=.085):
 a=(s*x,y,z);b=(s*(x+.14),y+.095,z-.04)
 rod(a,b,r,c,r*.64);tip(b,(s*(x+.18),y+.295,z-.1),r*.68,mix(c,sun,.3))
def eyes(y,z,w,c,angry=True):
 for s in [-1,1]:
  a=(s*w,y,z)
  ball(a,(.044,.069,.026),c,8,4,.5*s if angry else 0)
  ball(add(a,(0,.018,.022)),.018,white,6,4)
def helmet(y,c,trim,skin=navy):
 ball((0,y,0),(.274,.248,.221),skin,12)
 ball((0,y-.02,.093),(.236,.158,.166),dark)
 eyes(y-.012,.249,.09,c)
 for s in [-1,1]:
  rod((0,y+.034,.269),(.22*s,y+.092,.166),.031,trim,.044)
  rod((s*.21,y+.07,.154),(s*.18,y-.18,.18),.064,skin,.031)
  tip((s*.2,y+.09,.15),(s*.29,y+.20,.02),.04,trim)
 crystal((0,y+.04,.223),.062,.17,c)
def foe(t):
 reset()
 big=t in ['boss','boss2','boss3','titan']; bat=t in ['flyer','imp','boss3']; shadeghost=t in ['ghost','stealth','shielder']
 body,c,trim={
 'grunt':('5633a8','fff197','e69961'),'runner':('ec4924','fff89b','742444'),'armored':('435581','ff5438','a8d8f6'),
 'brute':('b9382c','ffd83e','50264d'),'swarm':('22635c','caff42','89bf26'),'flyer':('2a55ab',ice,'6bb7ff'),
 'imp':('ce2147','ffdd3d','722657'),'ghost':('134275',ice,'26e5ef'),'stealth':('472180','ea6cfb','9960f7'),
 'shielder':('293191',ice,'8884ff'),'titan':('705453','ff9b23','dfa86b'),'boss':('9d2043','ffc227',gold),
 'boss2':('562276','ff5fd8','dda6f8'),'boss3':('67183b','ff5d16','ffbc4a')}[t]
 shell=t in ['armored','boss','boss2','titan','boss3']
 if t=='swarm':
  ball((0,.285,-.058),(.30,.243,.39),trim,10)
  ball((0,.21,.227),(.21,.19,.194),body)
  eyes(.24,.403,.065,c)
  for i in range(3):
   z=.088-.17*i
   rod((-.245,.34,z),(0,.525,z-.04),.027,body)
   rod((.245,.34,z),(0,.525,z-.04),.027,body)
   for s in [-1,1]:
    part(('L' if s<0 else 'R')+'Foot'+str(i),(s*.17,.26,z))
    rod((s*.15,.23,z),(s*.38,.29,z+.03),.05,body)
    tip((s*.38,.29,z+.03),(s*.42,0,z+.1),.053,dark)
  export('enemies/'+t,.84);return
 if t=='runner':
  ball((0,.32,-.08),(.208,.212,.35),body)
  for i in range(3):tip((0,.35-i*.04,-.22-i*.12),(0,.65-i*.11,-.54-i*.08),.135,trim)
  ball((0,.46,.205),(.27,.25,.234),body)
  ball((0,.396,.38),(.15,.106,.143),'ffe08e')
  ball((0,.437,.496),.056,dark)
  for s in [-1,1]:
   tip((.165*s,.61,.174),(.262*s,.91,-.011),.121,trim)
   ball((s*.12,.506,.41),(.055,.06,.031),dark,8,4,.6*s)
   ball((s*.12,.518,.435),.025,c)
   for i in range(2):
    z=.19-i*.43
    part(('L' if s<0 else 'R')+'Foot'+str(i),(s*.128,.29,z))
    rod((s*.135,.30,z),(s*.146,.07,z),.09,trim,.058)
    ball((s*.146,.078,z+.02),(.089,.078,.128),body)
  export('enemies/'+t);return
 if shadeghost:
  lat((0,0,0),[(0,0,dark),(.23,.19,trim),(.38,.298,body),(.69,.248,body),(.88,.186,body),(1.135,0,trim)],10,1,0,False,-.08)
  loop((0,.22,0),.206,.021,c)
  for i in range(5):
   a=i*T/5;tip((.222*cos(a),.35,.222*sin(a)),(.31*cos(a),.04,.31*sin(a)),.081,trim)
 else:
  ball((0,.39,0),(.338,.32,.263) if shell else (.265,.269,.218),body,10)
  if not bat or big:
   for s in [-1,1]:
    part('LFoot' if s<0 else 'RFoot',(s*.137,.273,0))
    rod((s*.139,.265,0),(s*.149,.103,0),.102,dark)
    ball((s*.149,.10,.051),(.125,.107,.174),body if not shell else navy)
   part()
 if shell:
  helmet(.73,c,trim,body)
  disk((0,.324,0),.348,.093,trim,10,.812)
  crystal((0,.266,.258),.092,.237,c)
  if t=='boss2':loop((0,.883,-.175),.46,.033,c,16,1.38)
  if t=='titan':
   for j in range(5):crystal(((j-2)*.133,.61,-.185),.135,.613-abs(j-2)*.1,c,5,(j-2)*.19)
  if t in ['boss','boss3']:
   disk((0,.895,0),.236,.09,gold)
   for j in range(5):
    a=T*j/5;tip((.18*sin(a),.89,.18*cos(a)),(.235*sin(a),1.097,.235*cos(a)),.069,sun)
 else:
  ball((0,.58,0),(.345,.31,.293),body,11)
  ball((0,.552,.138),(.304,.212,.181),dark)
  eyes(.593,.305,.115,c)
  for s in [-1,1]:
   tip((s*.087,.483,.29),(s*.089,.401,.305),.032,white)
   if not shadeghost:wing([(s*.22,.52,0),(s*.493,.788,-.132),(s*.248,.718,.08)],trim,.089)
  if shadeghost:crystal((0,.695,.253),.066,.18,c)
 for s in [-1,1]:
  if not shadeghost:horns(.194,.813 if shell else .751,-.02,s,trim,.096 if big else .078)
  if t=='brute':tip((s*.186,.41,.201),(s*.235,.632,.325),.075,sun)
  if not bat or big:
   part('ArmL' if s<0 else 'ArmR',(s*.29,.547,0))
   size=.157 if big or shell or t=='brute' else .093
   rod((s*.227,.51,.005),(s*.368,.305,.083),size*.7,body)
   ball((s*.363,.257,.12),(size,size*1.05,size*1.12),dark if shell else body)
   if big or shell or t=='brute':
    ball((s*.347,.542,0),(.21,.181,.228),body,8)
    disk((s*.35,.554,0),.211,.062,trim,8)
    for j in range(2):tip((s*(.28+.13*j),.637,0),(s*(.37+.195*j),.876-j*.083,-.048),.078,trim)
   if t=='shielder' or (t=='armored' and s==1):
    wing([(s*.121,.54,.244),(s*.34,.63,.24),(s*.536,.505,.24),(s*.477,.215,.286),(s*.327,.095,.35),(s*.16,.24,.26)],trim,.104)
    crystal((s*.333,.19,.36),.092,.367,c)
  if bat:
   part('LWing' if s<0 else 'RWing',(s*.173,.555,-.101))
   a=(s*.164,.506,-.112);b=(s*.453,.862,-.228);d=(s*.823,.823,-.38)
   rod(a,b,.064,trim,.046);rod(b,d,.048,trim,.008)
   last=d
   for i in range(3):
    q=(s*(.782-.211*i),.298-.055*i,-.18)
    wing([b,last,q,a],body if i%2 else mix(body,c,.153))
    tip(b,q,.027,trim)
    last=q
  part()
 export('enemies/'+t,{'boss3':1.64,'boss2':1.5,'boss':1.38,'titan':1.25,'grunt':.88,'flyer':.82,'imp':.74}.get(t,1))
for t in json.load(open('data/waves.json'))['enemies']:foe(t)
# The silhouettes correspond to skills. Different cuts, number of facets, height,
# accent and constellation are part of each recipe's design.
def jewel(t,co,index,base=False):
 reset()
 accent,shape={
 'ruby':('ff163e','rose'),'sapphire':('1270ff','frost'),'topaz':('ffb900','cluster'),'moonstone':('bddcff','luna'),
 'emerald':('00e57c','oct'),'amethyst':('b131ff','cluster'),
 'silver':('afeaff','crest'),'malachite':('17e989','fan'),'star_ruby':('ff2040','fire'),'pink_diamond':('ff57ad','rose'),
 'lapis':('247aff','orbit'),'peridot':('adf23c','eye'),'silver_knight':('9ddcff','knight'),'great_malachite':('00fa94','fan'),
 'volcano':('ff500d','magma'),'great_pink_diamond':('ff499d','wings'),'bloodstone':('e9132a','thorn'),
 'topaz_sapphire':('2997ff','frost'),'sea_pearl':('cdfdfc','shell'),'paraiba':('00ffc3','cluster'),
 'chalcedony':('47ff9a','flower'),'obsidian':('843fff','obelisk'),'kohinoor':('e7faff','wings'),'monkey_king':('ffce1a','crown'),
 'crown_prince':('ff3928','crown'),'cullinan':('74e5ff','royal'),'adams_star':('ffd15e','orbit'),
 'red_coral':('ff4934','coral'),'north_sword_eye':('41eaff','blade'),'world_tree':('53fd52','tree'),
 'agate':('ff8b34','orbit'),'dream_shrimp':('ff6884','shrimp'),'burning_stone':('ff5917','magma'),
 'alexandrite':('23fbbe','luna'),'philosophers_stone':('ffc115','royal'),'gem_giant':('ec4aff','giant')
 }.get(t,(co,'war'))
 c=accent
 b=shade(c,.17)
 tr='beebff' if shape in ['crest','knight','frost','luna','shell','blade','obelisk'] else gold
 high=index>=12 and not base
 royal=index>=22 and not base
 n=[8,10,6,12][index%4]
 disk((0,.077,0),.45,.154,navy,n)
 disk((0,.128,0),.431,.057,tr,n)
 disk((0,.184,0),.38,.104,b,n)
 disk((0,.229,0),.337,.032,c,n)
 y=.247 if base else (.50 if high else .379)
 if not base:
  lat((0,.202,0),[(0,.334,dark),(y-.268,.215,stone),(y-.184,.346,navy)],n)
  disk((0,y-.023,0),.349,.089,tr,n)
  disk((0,y+.02,0),.261,.059,b,n)
 for j in range(4 if base else 6):
  a=(j+.5)*T/(4 if base else 6)
  p=(sin(a)*.315,.131,cos(a)*.315)
  q=(sin(a)*.355,y+.068,cos(a)*.355)
  rod(p,q,.074,brass,.043)
  ball(q,.06,tr,6,4)
  if not base:crystal((sin(a)*.349,.193,cos(a)*.349),.049,y-.095,c,4)
 if shape in ['war','knight','giant']:
  y+=.015
  ball((0,y+.178,0),(.267,.259,.227),b)
  helmet(y+.466,c,tr,'5576a7' if shape=='knight' else shade(c,.36))
  crystal((0,y,.204),.113,.235,c)
  for s in [-1,1]:
   ball((s*.309,y+.228,0),(.148,.126,.176),tr,7,4)
   ball((s*.32,y+.116,.106),.108,b,7,4)
   if shape=='giant' or t=='warrior_r':horns(.154,y+.541,0,s,tr)
   elif t=='warrior_y' or shape=='knight':wing([(s*.146,y+.501,0),(s*.446,y+.808,-.119),(s*.373,y+.544,0)],tr)
   else:crystal((s*.135,y+.581,0),.08,.244,c,6,s*.42)
  if t in ['warrior_d','warrior_b']:loop((0,y+.514,-.176),.346,.019,c,16,1.44)
  if t in ['warrior_p','warrior_e','gem_giant']:
   for j in range(3):crystal(((j-1)*.246,y+.327,-.198),.113,.549,c,5,(j-1)*.33)
  export('combos/'+t);return
 if shape in ['wings','fan','crest','royal']:
  for s in [-1,1]:
   for j in range(3 if shape!='crest' else 2):
    wing([(s*.061,y-.082,-.101),(s*(.522-j*.048),y+.156+j*(.192 if high else .14),-.118),(s*(.397-j*.042),y-.062+j*.158,-.076)],c if shape=='fan' else (sun if j%2 else tr))
   if high:crystal((s*.296,y+.398,-.104),.078,.275,c,4,s*.25)
 if shape in ['coral','tree','thorn','shrimp']:
  for s in [-1,1]:
   for j in range(2):
    a=(0,y-.136,j*.17-.089);d=(s*.338,y+.242,j*.314-.176)
    rod(a,d,.092,b,.051)
    for k in [-1,1]:
     q=add(d,(s*.114*k,.215+j*.103,.028))
     rod(d,q,.058,c if shape!='tree' else brass,.023)
     if shape=='tree':ball(q,(.148,.143,.155),shade(c,.7+j*.3),7,4)
     elif shape=='shrimp':tip(q,add(q,(-s*k*.106,.115,0)),.066,sun)
     else:tip(q,add(q,(s*k*.041,.13,0)),.049,tr)
 if shape in ['flower','shell','crown','fire','magma','frost','obelisk']:
  for j in range(8):
   a=j*T/8;r=.419 if j%2 else .365
   h=(.258 if j%2 else .489)*(.75-.45*cos(a))
   if shape=='magma':h*=1.28
   w=.155 if shape in ['flower','magma','shell'] else .088
   top=(sin(a)*r,y+h,cos(a)*r)
   wing([(sin(a)*.22,y-.077,cos(a)*.22),(sin(a)*r+cos(a)*w,y+.096,cos(a)*r-sin(a)*w),top,(sin(a)*r-cos(a)*w,y+.096,cos(a)*r+sin(a)*w)],{'crown':tr,'magma':dark,'shell':white,'frost':ice,'fire':gold,'obelisk':navy}.get(shape,c))
   if shape=='crown':ball(top,.052,c)
 if shape=='blade':
  for s in [-1,1]:
   tip((.106*s,y,0),(.392*s,y+.707,-.2),.069,tr)
   rod((.06*s,y+.221,0),(.334*s,y+.169,0),.045,gold)
 if shape=='luna':
  for s in [-1,1]:
   wing([(0,y,0),(s*.408,y+.219,0),(s*.345,y+.62,0),(s*.21,y+.23,0)],tr,.095)
 if shape in ['eye','orbit','royal']:
  loop((0,y+.367,0),.399,.026,tr,16,1.32)
  if shape!='eye':loop((0,y+.38,0),.445,.019,c,16,-.63,.22)
  for s in [-1,1]:ball((s*.403,y+.375,0),.078,c)
 part('Prism',(0,y+.392,0))
 if shape=='eye':
  ball((0,y+.336,0),(.34,.21,.224),c,10,6,0,True)
  ball((0,y+.336,.209),(.081,.164,.035),dark)
 elif shape=='cluster':
  for s in [-1,1]:crystal((s*.133,y+.015,.078),.168,.476,c,5,s*.525,2)
  crystal((0,y+.018,-.076),.239,.751,c,6,0,2)
 elif shape in ['shell','luna','orbit','rose','royal']:
  ball((0,y+.363,0),.237 if shape in ['orbit','royal'] else .303,c,10,6,0,True)
 elif shape=='oct':
  lat((0,y+.082,0),[(0,0,c),(.165,.366,b),(.266,.378,c),(.496,.294,c),(.502,0,c)],8,.83,.39,True)
 else:
  crystal((0,y+.018,0),.324 if shape!='blade' else .138,.699 if not royal else .845,c,5+index%4,0,index%4)
 if high:
  part('Orbit',(0,y+.506,0))
  for j in range(3 if royal else 2):
   a=j*T/(3 if royal else 2)
   crystal((.417*sin(a),y+.512,.417*cos(a)),.057,.168,tr if j%2 else c,4)
 export(('' if base else 'combos/')+t)
for j,t in enumerate(json.load(open('data/gems.json'))):jewel(t,'',j,True)
for j,rec in enumerate(json.load(open('data/combo_recipes.json'))['combos']):
 jewel(rec['id'],''.join('%02x'%round(k*255) for k in rec['color']),j)
reset()
disk((0,.082,0),.488,.164,'24364c',8)
lat((0,0,0),[(.08,.433,navy),(.236,.446,'516077'),(.427,.351,'728092'),(.48,.24,'83929c'),(.48,0,'63798c')],7)
export('block')
# Peripheral scenery stays outside the 32 x 32 playable grid.
rng=random.Random(721)
u=rng.uniform
reset()
for y,r,c in [(-.52,16.44,'0c1927'),(-.245,16.32,'a07444'),(-.18,16.282,'233b4e'),(-.11,16.05,'ffd383')]:
 for i in range(4):
  a=T*i/4
  v=(sin(a),0,cos(a));q=(cos(a),0,-sin(a))
  for k in range(32):
   p=add((16,y,16),add(mul(v,r),mul(q,k-15.5)))
   rod(add(p,mul(q,-.5)),add(p,mul(q,.5)),.265 if y==-.52 else .086,c,n=6)
   if k%4==0:ball(p,.132,gold,6,4)
for i in range(4):
 for j in range(95):
  a=T*i/4;v=(sin(a),0,cos(a));q=(cos(a),0,-sin(a))
  x=u(-21,21);dist=u(17.18,23.45)
  p=add((16,u(-2.52,-.72),16),add(mul(v,dist),mul(q,x)))
  r=min(u(.82,2.5),dist-16.32)
  c=rng.choice(['11243b','1e3149','273e55','202a45','194252'])
  lat(p,[(-5,r*.68,c),(-.7,r,c),(0,r*.81,c),(.13,0,'385867')],7,1,u(0,2))
  if j%3==1:
   for k in range(3):
    pt=add(p,(u(-.6,.6),0,u(-.6,.6)))
    h=u(1.4,3.7) if i!=0 or dist>20 else u(.7,1.41)
    rod(pt,add(pt,(0,h*.84,0)),.133,'362730')
    co=rng.choice(['07494b','113e49','125967','13616a','183457'])
    for b0 in range(3):
     lat(add(pt,(0,h*(.17+.213*b0),0)),[(0,.293*h*(1-.188*b0),co),(h*.475,0,shade(co,1+b0*.45))],7,1,b0*.48)
  if j%9==0:
   c=rng.choice(['26c3dc','5573ff','8155ff','04ffa8'])
   for k in range(4):
    crystal(add(p,(u(-.58,.58),0,u(-.47,.47))),u(.22,.49),u(.86,2.56),c,5,u(-.41,.41),2)
 for s in [-1,1]:
  for x in [5.9,12.45,16.4]:
   p=add((16,-1,16),add(mul(v,16.64),mul(q,s*x)))
   for h,r,z,c in [(0,.55,1.45,dark),(.61,.49,.17,brass),(.78,.4,.14,stone),(1.01,.225,.425,gold),(1.26,.33,.083,brass)]:
    disk(add(p,(0,h,0)),r,z,c,8)
   tip(add(p,(0,1.302,0)),add(p,(0,1.624,0)),.349,navy)
   for k in range(4):
    a=k*T/4;pos=add(p,(.224*cos(a),.8,.224*sin(a)))
    rod(pos,add(pos,(0,.425,0)),.034,dark)
# Two portal gates outside the left and right edges
for s,c in [(-1,'ff4825'),(1,'20e6ff')]:
 p=(16+s*16.96,0,16.5)
 disk(add(p,(0,-.23,0)),1.1,.45,stone,8)
 loop(add(p,(0,.549,0)),.925,.145,brass,12,1.4,s*1.06)
 loop(add(p,(0,.549,0)),.769,.094,c,16,1.4,s*1.06)
 for k in [-1,1]:
  crystal(add(p,(0,0,k*.901)),.312,1.167,c,5,k*.17,2)
export('valley')
# Lightweight tile LODs. Baked a thousand times at runtime, 10 faces per tile.
for j,which in enumerate("abc"):
 reset()
 def corner(r,h):
  return [(-r,h,-r),(r,h,-r),(r,h,r),(-r,h,r)]
 a=corner(.499,.045);b=corner(.477+j*.004,.12)
 strip(a,b,stone,(0,.03,0))
 tri(b[0],b[1],b[2],stone,(0,0,0))
 tri(b[0],b[2],b[3],stone,(0,0,0))
 export('tile_'+which)
