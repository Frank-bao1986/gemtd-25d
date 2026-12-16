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
 return tuple((k/255)**1.74 for k in bytes.fromhex(h))
def shade(h,t):return tuple(min(1,v*t) for v in rgb(h))
def mix(a,b,w):return add(mul(rgb(a),1-w),mul(rgb(b),w))
def reset():
 global data
 data={}
 part('Body')
def part(name='Body',org=(0,0,0)):
 global buf,pivot
 buf,pivot=data.setdefault(name,([],org))
def tri(a,b,c,col,inside=None,tints=None,normals=None):
 n=unit(cross(sub(b,a),sub(c,a)))
 if n==(0.,0.,0.):return
 if inside and sum(x*y for x,y in zip(sub(a,inside),n))<0:
  b,c=c,b;n=mul(n,-1)
 for p in a,b,c:
  nn=normals[p] if normals else n
  buf.append(sub(p,pivot)+nn+(tints[p] if tints else rgb(col)))
def strip(a,b,col,ctr):
 for j in range(len(a)):
  tri(a[j-1],b[j-1],b[j],col,ctr)
  tri(a[j-1],b[j],a[j],col,ctr)
def lat(p,layers,n=10,flat=1,rot=0,lean=0):
 x,y,z=p
 for k,(h,r,col,*extra) in enumerate(layers):
  t=rot+(extra[0] if extra else 0)
  ring=[(x+lean*h+r*sin(i*T/n+t),y+h,z+r*flat*cos(i*T/n+t)) for i in range(n)]
  if k:strip(last,ring,col,(x+lean*(h+old)/2,y+(h+old)/2,z))
  last=ring;old=h
def disk(p,r,h,c,n=10,flat=1):
 lat(p,[(-h/2,0,c),(-h/2,r*.88,c),(-h*.28,r,shade(c,.58)),(h*.25,r,c),(h/2,.91*r,mix(c,'fff7d9',.2)),(h/2,0,c)],n,flat,pi/n)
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
def export(name,scale=1):
 G=dict(asset=dict(version="2.0",generator="GemTD / Forge"),scene=0,scenes=[dict(nodes=[])],nodes=[],meshes=[],materials=[{"name":"Tempera","doubleSided":True,"pbrMetallicRoughness":{"metallicFactor":.03,"roughnessFactor":.78}}],bufferViews=[],accessors=[])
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
# The palette runs from cool, occluded roots to warm lit edges.
dark='191622';navy='29333d';stone='555d60';gold='d79a47';brass='804332'
sun='ffe8a5';white='fffafa';ice='64ecff';blood='ff4426';mint='34f3a1'
bone='ecc997';iron='50566b';steel='9baebe';bark='543430'
def join(a,b,ca,cb,ctr,normals=None):
 colors=dict(zip(a+b,ca+cb))
 for i in range(len(a)):
  tri(a[i-1],b[i-1],b[i],None,ctr,colors,normals)
  tri(a[i-1],b[i],a[i],None,ctr,colors,normals)

def ball(p,r,c,n=9,m=6,lean=0):
 if isinstance(r,(float,int)):r=(r,)*3
 normals={}
 for k in range(m+1):
  t=k*pi/m
  ring=[];colors=[]
  for j in range(n):
   a=j*T/n+.18
   x,y,z=sin(t)*cos(a),-cos(t),sin(t)*sin(a)
   if k==m:x=z=0
   v=add(p,(x*r[0]+lean*y*r[1],y*r[1],z*r[2]))
   ring.append(v)
   normals[v]=unit((x/r[0],y/r[1]-lean*x/r[0],z/r[2]))
   colors.append(shade(c,.32+.81*k/m+.103*sin(j*4+k*2)))
  if k:join(last,ring,old,colors,p,normals)
  last=ring;old=colors

# Banded, tapering curves. A painted central ridge runs the length of each plate.
def sweep(points,widths,colors,n=7,flat=1):
 ref=(0,0,1)
 for j,(p,w,h) in enumerate(zip(points,widths,colors)):
  d=unit(sub(points[min(j+1,len(points)-1)],points[max(j-1,0)]))
  if abs(sum(x*y for x,y in zip(ref,d)))>.97:ref=(1,0,0)
  u=unit(cross(d,ref));ref=cross(u,d)
  ring=[];cols=[]
  for i in range(n):
   a=T*i/n
   ring.append(add(p,mul(add(mul(u,sin(a)),mul(ref,flat*cos(a))),w)))
   cols.append(shade(h,1+.28*cos(a*2+.7)+.22*cos(a-.7)))
  if j:join(last,ring,old,cols,mul(add(p,points[j-1]),.5))
  last=ring;old=cols
def arc(points,w,c,edge):
 sweep(points,[w*(1-k/(len(points)-1))**.74 for k in range(len(points))],
       [mix(c,edge,(k/(len(points)-1))**1.9) for k in range(len(points))])
def shield(vertices,c,edge,depth=.065):
 mid=mul(tuple(map(sum,zip(*vertices))),1/len(vertices))
 small=[add(mid,add(mul(sub(p,mid),.83),(0,0,depth*.33))) for p in vertices]
 hi=add(mid,(0,0,depth))
 for i,p in enumerate(vertices):
  a=small[i-1];b=small[i]
  tint=shade(edge,.38 if p[1]<mid[1] else 1.1)
  tri(vertices[i-1],p,b,tint,mid)
  tri(vertices[i-1],b,a,tint,mid)
  tri(a,b,hi,c,mid,{a:shade(c,.41),b:shade(c,.75),hi:shade(c,1.45)})
  tri(vertices[i-1],p,add(mid,(0,0,-.035)),dark,mid)
def crystal(p,r,h,c,n=6,slant=0,style=0):
 form=[[(0,0),(.38,1),(.77,.79),(1,0)],[(0,0),(.52,1),(.66,1),(.93,.58),(.93,0)],
       [(0,0),(.17,.89),(.7,.86),(1,0)],[(0,0),(.36,.9),(.63,1),(.88,.68),(1,0)]][style]
 for k,(f,w) in enumerate(form):
  t=.32+(pi/n if k==len(form)-2 else 0)
  ring=[];colors=[]
  for i in range(n):
   a=i*T/n+t
   ring.append(add(p,(w*r*sin(a)+slant*f*h,f*h,w*r*cos(a))))
   tint=shade(c,[.12,.63,1.1,.39,.95,.34,.77][(i+2*k)%7])
   if f==0:tint=mix(c,white,.38)
   elif f>.85:tint=mix(tint,white,.58 if i%3==1 else .14)
   colors.append(tint)
  if k:
   ctr=add(p,(slant*f*h,f*h,0))
   for j in range(n):
    a,b,d,e=prev[j-1],ring[j-1],ring[j],prev[j]
    glint=.64 if j==1 and k==len(form)-2 else .09 if (k+j)%3==1 else .0
    tri(a,b,d,c,ctr,{a:old[j-1],b:colors[j-1],d:colors[j]})
    tri(a,d,e,c,ctr,{a:shade(old[j-1],.53),d:mix(colors[j],white,glint),e:shade(old[j],.74)})
  prev=ring;old=colors
 if r>.156 and h>.443:
  x,z=sin(.32),cos(.32)
  m=add(p,(x*r+h*slant*.55,h*.581,z*r))
  for dx,dy in [(.04,.0),(0,.085)]:
   arc([add(m,(-dx,-dy,0)),m,add(m,(dx,dy,0))],.012,white,white)
def horns(x,y,z,s,c,r=.086):
 arc([(s*x,y,z),(s*(x+.114),y+.04,z+.025),(s*(x+.17),y+.16,z-.02),
      (s*(x+.155),y+.265,z-.099),(s*(x+.071),y+.357,z-.185)],r,c,bone)
def mask(y,z,c,metal,edge,span=.207):
 ball((0,y,z),(.216,.231,.19),dark,11)
 for s in [-1,1]:
  def v(x,h,d):return (x*s,y+h,z+d)
  # Eye sockets, cheek guards, swept brow and luminous eyes.
  shield([v(.013,.043,.2),v(span,.128,.133),v(.186,.205,.036),v(.02,.248,.102)],metal,edge,.053)
  shield([v(.068,-.074,.178),v(.192,.047,.13),v(.227,-.054,.085),v(.132,-.248,.169)],metal,edge,.046)
  sweep([v(.022,-.027,.204),v(.088,.005,.186),v(.181,.049,.151)],[.003,.03,0],[c,mix(c,white,.48),c],5)
  arc([v(.15,.11,.12),v(.246,.159,.019),v(.294,.267,-.12)],.055,metal,edge)
 shield([(0,y+.296,z+.067),(.069,y+.116,z+.198),(0,y-.139,z+.247),(-.069,y+.116,z+.198)],edge,metal,.062)
 crystal((0,y+.086,z+.24),.037,.108,c,4)
def pauldron(s,p,w,metal,trim,c):
 x,y,z=p
 lat(p,[(-.11,0,dark),(-.105,w*.87,dark),(-.068,w,trim),(-.03,w,brass),(.058,w*.88,metal),(.119,w*.59,metal),(.14,0,trim)],9,.96,.12,s*.44)
 arc([p,(x+s*w*.54,y+.092,z-.02),(x+s*w*1.31,y+.214,z-.145)],w*.5,metal,trim)
 crystal((x,y-.078,z+w*.93),w*.24,.125,c,4,s*.18)

def beast(t):
 if t=='swarm':
  # Chitin plates and hooked legs.
  ball((0,.29,-.052),(.29,.246,.407),'192d33')
  for i in range(3):
   z=.068-.165*i
   for s in [-1,1]:
    shield([(0,.414,z+.155),(s*.28,.313,z+.075),(s*.28,.407,z-.042),
            (s*.21,.477,z-.131),(0,.56,z-.104)],['477e56','81ab37','759733'][i],'d5ef61',.079)
    part(('L' if s<0 else 'R')+'Foot'+str(i),(s*.153,.27,z))
    sweep([(s*.151,.249,z),(s*.41,.38,z+.02),(s*.457,.296,z+.04),(s*.487,.02,z+.14-i*.092)],
          [.047,.063,.038,0],[dark,'81ab37','24443c',dark])
    part()
  ball((0,.242,.282),(.23,.165,.18),'255948')
  for s in [-1,1]:
   for i in range(2):ball((s*(.067+i*.091),.29,.441-i*.05),.036,'fcff64',6,4)
   arc([(s*.165,.2,.34),(s*.21,.14,.498),(s*.089,.223,.606)],.08,'6aa739',bone)
   arc([(s*.095,.351,.317),(s*.182,.543,.447),(s*.326,.56,.52)],.034,bark,gold)
 else:
  # Four jointed legs, layered hackles and a flame-tipped tail.
  ball((0,.354,-.045),(.194,.221,.391),'923332')
  sweep([(0,.37,-.3),(0,.331,-.537),(.039,.493,-.701),(.112,.702,-.719),(.29,.832,-.809)],
        [.057,.096,.115,.076,0],[brass,'912929','f14517','ff8521',sun])
  for i in range(4):
   z=.12-i*.119
   arc([(0,.473,z),(0,.669-.042*i,z-.085),(0,.78-.065*i,z-.31)],.149,'682237','f75c29')
  ball((0,.511,.24),(.224,.208,.232),'cf4025')
  ball((0,.406,.436),(.14,.105,.157),brass)
  ball((0,.44,.555),(.095,.062,.058),dark)
  for s in [-1,1]:
   arc([(s*.14,.58,.193),(s*.239,.732,.068),(s*.238,.796,-.125)],.099,dark,'ff8043')
   tip((s*.098,.39,.49),(s*.098,.283,.524),.037,bone)
   sweep([(s*.064,.502,.467),(s*.129,.543,.414),(s*.19,.591,.322)],[0,.037,0],[blood,sun,gold])
   for i in range(3):
    arc([(s*.15,.53-i*.056,.195),(s*.266,.598-i*.067,.089),(s*(.32-i*.017),.61-i*.099,-.14)],.076,'af2e22','ff7e12')
   for i in range(2):
    z=.153-i*.386
    part(('L' if s<0 else 'R')+'Foot'+str(i),(s*.126,.31,z))
    sweep([(s*.118,.398,z),(s*.161,.236,z-.057),(s*.169,.087,z+.022)],[.098,.069,.051],['c34421','5f2531',dark])
    ball((s*.167,.07,z+.055),(.086,.067,.134),dark,7,4)
 export('enemies/'+t,.82 if t=='swarm' else .95)
def foe(t):
 reset()
 if t in ['swarm','runner']:beast(t);return
 big=t in ['boss','boss2','boss3','titan']
 bat=t in ['flyer','imp','boss3']
 ghost=t in ['ghost','stealth','shielder']
 body,c,trim={
 'grunt':('713d6f','ffce72','bd8554'),'armored':('48546c','ff6128','acc3c4'),
 'brute':('be4030','ffd938','542d3c'),'flyer':('2b5166',ice,'7baac4'),
 'imp':('a5203d','ffde47','fa693c'),'ghost':('155256',ice,'4dbcb3'),
 'stealth':('43285f','ef77fb','9960d7'),'shielder':('2d4575',ice,'afbefe'),
 'titan':('674644','ff9b23','ae7960'),'boss':('84203c','ffbb2b',gold),
 'boss2':('5c2974','ff68e3','dba4f0'),'boss3':('721434','ff5315','ffac48')}[t]
 heavy=big or t in ['brute','armored']
 w=.326 if heavy else .238
 # Fitted waist, flared shoulders, cuirass. The back is painted for the overhead camera.
 lat((0,0,0),[(.18,0,dark),(.28,.212,dark),(.361,.189,brass),(.412,.21,trim),
    (.552,w,body),(.719,w*.98,body),(.793,.184,trim),(.8,0,dark)],10,.807)
 shield([(0,.391,.233),(-w,.66,.119),(-.133,.618,.27),(0,.724,.28),(.133,.618,.27),(w,.66,.119)],body,trim,.099)
 crystal((0,.444,.297),.066,.17,c,5)
 for s in [-1,1]:
  for i in range(3):
   arc([(s*.091,.676-i*.077,-.128),(s*.148,.79-i*.093,-.237),(s*.194,.863-i*.088,-.414)],.072,body,trim)
  if not bat:
   for i in range(2):
    x=s*(.09+i*.129)
    sweep([(x,.697,-.16),(x,.49,-.248),(x*1.26,.267,-.286),(x*1.57,.031+i*.053,-.441)],
          [.115,.134,.117,0],[body,shade(body,.41),body,trim if ghost else dark],6,.28)
  if not (ghost or bat):
   part('LFoot' if s<0 else 'RFoot',(s*.131,.319,0))
   sweep([(s*.139,.35,0),(s*.16,.204,.06),(s*.162,.093,0)],[.121,.108,.079],[body,trim,dark])
   ball((s*.166,.097,.051),(.128,.1,.17),navy if heavy else body)
   for j in [-1,1]:tip((s*.16+j*.047,.091,.143),(s*.16+j*.051,.032,.258),.051,bone)
   part()
 if ghost:
  for j in range(6):
   a=j*T/6
   arc([(.18*cos(a),.415,.18*sin(a)),(.27*cos(a+.37),.23,.27*sin(a+.37)),
        (.31*cos(a+1.29),.035,.31*sin(a+1.29))],.104,body,c)
  loop((0,.146,0),.243,.014,c,15)
 if t=='brute' or t=='grunt':
  ball((0,.812,.122),(.245,.209,.185),body)
  ball((0,.688,.267),(.178,.126,.117),shade(body,.51))
  for s in [-1,1]:
   arc([(s*.138,.637,.265),(s*.147,.725,.368),(s*.12,.834,.407)],.062,brass,bone)
   sweep([(s*.03,.822,.32),(s*.096,.851,.293),(s*.192,.905,.24)],[.009,.033,0],[blood,sun,c])
   arc([(s*.018,.858,.329),(s*.127,.923,.237),(s*.302,.997,.118)],.056,body,trim)
   horns(.17,.917,.033,s,dark,.102)
  for j in range(3):
   arc([(0,.961,.091-j*.08),(0,1.053,.028-j*.091),(0,1.1,-.083-j*.121)],.078,dark,'c1372b')
 else:
  mask(.835,.101,c,body,trim)
  for s in [-1,1]:
   if not ghost:horns(.168,.935,.046,s,trim if big else body,.085 if not big else .115)
   else:
    arc([(s*.162,.901,-.008),(s*.125,1.11,-.079),(s*.056,1.283,-.29)],.143,body,trim)
 if t=='titan' or t=='armored':
  for s in [-1,1]:
   for i in range(2):
    x=(w+.083*i)*s
    shield([(x,.667,.206),(x+s*.126,.58,.13),(x+s*.112,.31,.207),(x,.43,.24)],iron,trim,.036)
    arc([(x,.626,.205),(x+s*.04,.493,.251),(x+s*.086,.382,.247)],.021,trim,c)
 if t in ['boss2','shielder']:
  loop((0,.92,-.224),.46,.023,trim,21,1.4)
  for j in range(5):
   a=(j-2)*.61
   crystal((.43*sin(a),.855+.421*cos(a),-.212),.068,.186,c,4,sin(a)*.67)
 if t=='titan':
  for j in range(5):crystal(((j-2)*.12,.641,-.179),.124,.698-abs(j-2)*.132,c,5,(j-2)*.22)
 if t in ['boss','boss3']:
  for j in range(-2,3):
   arc([(j*.075,.958,.182),(j*.095,1.151,.079),(j*.148,1.435-abs(j)*.112,-.068)],.078,brass,gold)
  crystal((0,.993,.231),.079,.322,c,5)
 for s in [-1,1]:
  if not bat or big:
   part('ArmL' if s<0 else 'ArmR',(s*w,.591,0))
   r=.159 if heavy else .095
   sweep([(s*w,.652,0),(s*(w+.132),.434,.019),(s*(w+.109),.262,.175)],
         [r*.87,r*.69,r*.98],[body,dark,trim])
   ball((s*(w+.111),.248,.179),(r,r*.89,r),body)
   for j in range(3):
    x=s*(w+.11+(j-1)*r*.59)
    arc([(x,.264,.241),(x,.146,.317),(x-s*.045,.083,.347)],r*.38,dark,bone)
   pauldron(s,(s*(w+.045),.644,0),.213 if heavy else .14,body,trim,c)
   if t=='shielder' or (t=='armored' and s==1):
    shield([(s*.174,.62,.343),(s*.401,.812,.314),(s*.628,.607,.282),(s*.549,.282,.33),(s*.401,.084,.4),(s*.246,.297,.39)],body,trim,.12)
    crystal((s*.403,.268,.444),.079,.353,c)
  if bat:
   part('LWing' if s<0 else 'RWing',(s*.173,.555,-.101))
   a=(s*.16,.624,-.09);b=(s*.565,1.063,-.133)
   sweep([a,(s*.372,.777,-.195),b,(s*.803,1.152,-.145),(s*1.102,1.021,-.198)],
         [.078,.067,.064,.038,0],[body,dark,trim,body,bone])
   arc([b,(s*.559,1.166,-.055),(s*.603,1.213,.053)],.05,trim,bone)
   prev=(s*1.102,1.021,-.198)
   for i in range(4):
    q=(s*(1.03-.238*i),.448-.092*i,-.401-i*.065)
    notch=add(mul(add(prev,q),.5),(-s*.077,.125,0))
    for l,r in [(prev,notch),(notch,q)]:
     tri(b,l,r,body,None,{b:shade(body,.34),l:rgb(body),r:mix(body,c,.33)})
    arc([b,add(mul(add(b,q),.5),(s*.071,.063,.001)),q],.036,trim,bone)
    prev=q
   tri(a,b,prev,body)
  part()
 export('enemies/'+t,{'boss3':1.31,'boss2':1.35,'boss':1.29,'titan':1.17,'grunt':.801,'flyer':.73,'imp':.655}.get(t,.904))
for t in json.load(open('data/waves.json'))['enemies']:foe(t)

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
 metal='96bbce' if shape in ['crest','knight','frost','luna','shell','blade','obelisk','rose'] and t!='ruby' else gold
 edge='e6f7ff' if metal!=gold else sun
 cold=metal!=gold
 base_tone=mix(navy if cold else '493435',c,.057)
 high=index>=12 and not base
 royal=index>=22 and not base
 n=[8,9,6,10][index%4]
 y=.285 if base else (.513 if high else .407)
 # Cut stone foundation, inset band and splayed feet.
 lat((0,0,0),[(.005,0,dark),(.005,.46,dark),(.077,.466,stone),(.098,.421,metal),
     (.121,.411,brass),(.145,.378,dark),(.177,.371,shade(c,.66)),
     (y-.079,.269,base_tone),(y-.04,.35,iron),(y,.361,metal),(y+.032,.299,base_tone),(y+.034,0,dark)],n,1,pi/n)
 disk((0,y+.043,0),.231,.032,shade(c,.49),n)
 # Spaced metal bands and engraved crest on advanced towers.
 if high:
  disk((0,.238,0),.335,.036,brass if not cold else steel,n)
  disk((0,.302,0),.306,.068,base_tone,n)
  for j in range(8):
   a=T*j/8
   arc([(.35*cos(a),.174,.35*sin(a)),(.345*cos(a),.238,.345*sin(a)),(.32*cos(a),.319,.32*sin(a))],.031,metal,edge)
 for j in range(4):
  a=T*(j+.5)/4
  def foot(r,h):return (sin(a)*r,h,cos(a)*r)
  sweep([foot(.434,.02),foot(.404,.123),foot(.323,y-.023),foot(.358,y+.101)],
        [.088,.127,.092,0],[dark,stone,base_tone,metal],6)
  arc([foot(.509,.027),foot(.489,.12),foot(.389,y+.016)],.034,brass,edge)
 shield([(0,.059,.46),(-.153,y-.075,.315),(0,y+.135,.296),(.153,y-.075,.315)],base_tone,metal,.086)
 crystal((0,.118,.438),.057,y-.038,c,4)
 if not base:
  for s in [-1,1]:
   arc([(0,.107,.443),(s*.121,.182,.41),(s*.243,y-.047,.269)],.023,metal,edge)
   arc([(s*.132,.164,.377),(s*.159,.267,.36),(s*.209,y+.027,.329)],.024,brass,metal)
 if shape in ['war','knight','giant']:
  # Guardian rising from a stone reliquary.
  ball((0,y+.229,0),(.262,.241,.218),base_tone)
  shield([(0,y-.028,.274),(-.239,y+.341,.131),(0,y+.245,.222),(.239,y+.341,.131)],shade(c,.29),metal,.102)
  crystal((0,y+.014,.295),.082,.239,c)
  mask(y+.502,.024,c,steel if shape=='knight' else shade(c,.36),metal)
  for s in [-1,1]:
   pauldron(s,(s*.304,y+.246,0),.168 if shape!='giant' else .215,shade(c,.31),metal,c)
   sweep([(s*.294,y+.295,-.124),(s*.412,y+.152,-.203),(s*.483,y-.144,-.226)],[.094,.11,0],[c,shade(c,.36),dark])
   if shape=='giant' or t=='warrior_r':horns(.164,y+.587,0,s,metal)
   elif t=='warrior_y' or shape=='knight':
    for i in range(3):
     arc([(s*.168,y+.583-i*.056,.021),(s*.302,y+.661-i*.061,-.021),(s*(.377+i*.047),y+.886-i*.127,-.208)],.062,metal,edge)
   else:crystal((s*.142,y+.586,0),.08,.245,c,6,s*.496)
  if t in ['warrior_d','warrior_b']:loop((0,y+.514,-.176),.392,.022,metal,20,1.44)
  if t in ['warrior_p','warrior_e','gem_giant']:
   for j in [-1,0,1]:crystal((j*.238,y+.347,-.201),.112,.609-.079*abs(j),c,5,j*.36)
  export('combos/'+t);return
 # Towers have a continuous sculpted silhouette behind a moving, faceted core.
 for s in [-1,1]:
  def v(x,h,z=0):return (s*x,y+h,z)
  if shape in ['wings','fan','crest','royal','oct']:
   for j in range(4 if high else 3):
    h=.217+j*(.163 if high else .143)
    x=.576-j*.061 if not base else .465-j*.047
    sweep([v(.156,-.013,-.086),v(.305,h*.36,-.144),v(x-.046,h*.74,-.145),v(x,h,-.136)],
          [.064,.104,.059,0],[base_tone,shade(c,.42),c,edge] if shape in ['oct','fan'] else [base_tone,metal,edge,white],6,.63)
   arc([v(.181,.01,.117),v(.313,.119,.16),v(.421,.191,.021)],.063,brass,edge)
  if shape in ['coral','tree','thorn','shrimp','fire'] or t=='ruby':
   wood=bark if shape=='tree' else base_tone
   for k in [-1,1]:
    h=.44-k*.176
    sweep([v(.159,-.091,k*.124),v(.312,.108,k*.196),v(.39,.245,k*.172),v(.368,h-.053,k*.121),v(.428,h,k*.118)],
          [.103,.081,.078,.052,0],[wood,shade(wood,1.6),wood,metal,edge])
    if shape=='tree':
     arc([v(.354,.239,k*.172),v(.396,h,k*.161),v(.24,h+.151,k*.144)],.083,bark,gold)
     for i in range(5):
      ball(v(.312+sin(i*2.4)*.103,h+.129+.083*cos(i*2.4),k*.157+.113*sin(i*3.1)),(.145,.105,.129),mix('276638','aadb38',i*.23),7,4)
    elif shape in ['coral','shrimp']:
     arc([v(.38,.225,k*.157),v(.52,h-.043,k*.124),v(.46,h+.129,k*.113)],.06,brass,c)
     ball(v(.428,h,k*.118),.046,c,7,4)
    else:
     arc([v(.365,.203,k*.165),v(.488,h-.096,k*.13),v(.454,h+.039,k*.13)],.063,shade(c,.36),sun)
  if shape in ['luna','rose','eye','orbit','cluster','blade'] and t!='ruby':
   # Paired crescent arms and hanging keystones.
   h=.75 if shape in ['luna','blade'] else .474
   sweep([v(.094,-.044,-.037),v(.285,.068,-.086),v(.411,.25,-.087),v(.418,h*.8,-.117),v(.314,h,-.144)],
         [.104,.093,.062,.042,0],[base_tone,metal,edge,metal,edge],6,.75)
   crystal(v(.347,.035,.085),.063,.231,c,4,s*.267)
   if shape=='blade':
    crystal(v(.261,.073,-.205),.095,.714,metal,4,s*.327)
    arc([v(.013,.199,-.051),v(.219,.211,-.096),v(.471,.144,-.164)],.068,brass,edge)
 if shape in ['flower','shell','crown','magma','frost','obelisk']:
  for j in range(9):
   a=j*T/9
   h=(.415 if j%2 else .73)*(.76-.457*cos(a))
   if shape=='magma':h*=1.19
   w=.143 if shape in ['flower','magma','shell'] else .106
   def stem(r,b):return (sin(a)*r,y+b,cos(a)*r)
   tip_color={'crown':metal,'magma':iron,'shell':white,'frost':ice,'obelisk':iron}.get(shape,c)
   sweep([stem(.22,-.06),stem(.328,h*.27),stem(.381,h*.56),stem(.437,h)],
         [.074,w,w*.73,0],[base_tone,shade(tip_color,.38),tip_color,edge],6,.75)
   if shape in ['obelisk','magma','frost']:
    crystal(stem(.353,.056),.041,h*.69,c,4,sin(a)*.18)
   if shape=='crown':ball(stem(.437,h),.049,c)
 if shape in ['eye','orbit','royal']:
  loop((0,y+.416,-.077),.419,.027,metal,22,1.32)
  if shape!='eye':loop((0,y+.438,0),.469,.017,c,24,-.61,.22)
  for s in [-1,1]:crystal((s*.423,y+.325,0),.079,.204,c)
 if t=='star_ruby':
  for j in range(9):
   a=j*T/9
   arc([(.199*cos(a),y+.376+.195*sin(a),-.172),(.383*cos(a),y+.377+.383*sin(a),-.167),
        (.528*cos(a+.216),y+.376+.557*sin(a+.216),-.111)],.083,'bc2f1e',sun)
 if t=='bloodstone':
  for s in [-1,1]:
   for k in range(3):
    arc([(s*.211,y-.06,-.12),(s*(.358-.048*k),y+.387,-.18),(s*(.577-.136*k),y+.679+.149*k,-.177)],.115,'401e30','ac2432')
 if t=='burning_stone':
  for j in [-1,0,1]:
   crystal((j*.207,y+.301,-.218),.137,.829-abs(j)*.264,'ff9122',5,.295*j-.143)
 if t in ['world_tree','great_malachite']:
  for s in [-1,1]:
   for j in range(2):
    sweep([(s*.241,y-.025,.067),(s*.283,.298,.209),(s*(.4-j*.166),.15,.249+j*.046),
           (s*(.522-j*.259),.016,.246+j*.242)],[.092,.067,.055,0],[bark,'996443',bark,brass],6)
 if t=='sea_pearl':
  for s in [-1,1]:
   for j in range(3):
    arc([(s*.234,y+.038,-.069),(s*.317,y+.133,-.081),(s*(.453-j*.046),y+.231+j*.085,-.177)],.058,metal,white)
 if shape=='tree':
  for s in [-1,0,1]:
   ball((s*.191,y+.853-.039*abs(s),-.168),(.227,.151,.183),'80b533')
 if shape=='eye':
  ball((0,y+.409,0),(.319,.218,.223),c,14,8)
  ball((0,y+.442,.203),(.066,.176,.037),dark)
  ball((-.033,y+.517,.248),.036,sun,7,4)
 else:
  part('Prism',(0,y+.424,0))
  if shape=='cluster':
   for s in [-1,1]:crystal((s*.112,y+.11,.086),.127,.466,c,5,s*.423,2)
   crystal((0,y+.066,-.055),.214,.789,c,6,0,2)
  elif shape in ['shell','luna','orbit']:
   ball((0,y+.419,0),.262 if shape!='luna' else .296,c,14,10)
   loop((0,y+.403,0),.275 if shape!='luna' else .306,.016,edge,21,-.7,.46)
   ball((-.101,y+.551,.195),.034,white,7,4)
  elif shape=='blade':
   crystal((0,y+.071,0),.157,1.184,c,4,0,2)
   disk((0,y+.301,0),.199,.078,metal,6)
  else:
   w=.336 if shape in ['rose','oct','wings'] else .287
   h=.69 if base else (.942 if royal else .802)
   style={'rose':1,'oct':1,'obelisk':2,'fire':0,'wings':1,'royal':3}.get(shape,index%4)
   crystal((0,y+.078,0),w,h,c,6+index%3,0,style)
 if high:
  part('Orbit',(0,y+.506,0))
  for j in range(3 if royal else 2):
   a=j*T/(3 if royal else 2)
   crystal((.448*sin(a),y+.653,.448*cos(a)),.045,.136,edge if j%2 else c,4)
 export(('' if base else 'combos/')+t)
for j,t in enumerate(json.load(open('data/gems.json'))):jewel(t,'',j,True)
for j,rec in enumerate(json.load(open('data/combo_recipes.json'))['combos']):
 jewel(rec['id'],''.join('%02x'%round(k*255) for k in rec['color']),j)
reset()
# Slanted slate outcrop with moss, veins, and small scree.
def crag(p,r,h,rock,moss,rot):
 lat(p,[(-h*.6,r*.83,dark),(h*.13,r,shade(rock,.62)),(h*.64,r*.894,rock,.06),
        (h*.93,r*.67,mix(rock,moss,.27),-.112),(h,r*.52,moss),(h*1.04,0,mix(rock,moss,.49))],7,.84,rot,.155)
crag((-.087,0,.027),.371,.432,'5b6060','88856a',.45)
crag((.176,0,-.123),.259,.373,'686e69','646f49',.17)
crag((.173,0,.196),.199,.193,'515c58','999479',.24)
for j in range(8):
 a=T*j/8
 crag((cos(a)*.385,0,sin(a)*.389),.061+.033*cos(7*a),.084+.039*sin(5*a),'4f5452','767964',a)
export('block')
# Valleyside cliffs, trees and braziers are batched into one mesh.
rng=random.Random(721)
u=rng.uniform
reset()
def crown(p,r,c):
 # Irregular lobes with a brighter, offset crown and shaded underhang.
 a=u(0,T)
 for i in range(5):
  ang=a+2.38*i
  rr=r*(.58 if i<4 else .69)
  o=add(p,(r*.51*sin(ang) if i<4 else -.07,r*(i*.086 if i<4 else .51),r*.47*cos(ang) if i<4 else 0))
  color=mix(c,'ccc04b' if p[0]<17 else 'ffad35',.022*i)
  lat(o,[(-rr*.76,0,dark),(-rr*.268,rr,shade(c,.48)),(rr*.051,rr*.987,shade(color,.76),.16),
         (rr*.483,rr*.697,color,-.22),(rr*.662,0,shade(color,1.31))],7,.94,ang,-.08)
for i in range(4):
 a=T*i/4;v=(sin(a),0,cos(a));q=(cos(a),0,-sin(a))
 def at(x,y,r):return add((16,y,16),add(mul(v,r),mul(q,x)))
 for j in range(44):
  for k in range(3):
   x=j-21.5+u(-.65,.65);dist=u(17.03,18.06)+k*1.98
   p=at(x,u(-1.295,-.53),dist)
   r=min(u(1.08,2.02),dist-16.16)
   c=rng.choice(['2e383f','383741','323f42','4b4546','43494f'])
   crag(p,r,u(.441,1.1),c,'404c3b',u(0,T))
   if (k>0 and j%2==0) or (k==0 and j%4==0 and abs(x)>2):
    h=u(1.44,3.09) if k!=0 else u(.65,1.76)
    if i==0:h*=.66
    if k==0 and i==0:h*=.47
    top=add(p,(u(-.29,.28),h,u(-.22,.36)))
    sweep([p,add(p,(.21,h*.57,-.051)),top],[.33,.164,.116],[dark,bark,brass],6)
    co=rng.choice(['13403b','194734','285338','253c39','375c37']) if p[0]<16 else rng.choice(['69252b','952e1e','ae4624','682529','8e4930'])
    crown(top,min(dist-16.42,u(1.03,1.781)),co)
   if k==0 and j%4==2:
    for l in range(3):
     crystal(add(p,(u(-.29,.29),.413,u(-.301,.35))),u(.18,.331),u(.66,1.526),'47c6bb' if p[0]<16 else 'ff7338',5,u(-.31,.31),2)
 for j in range(32):
  x=j-15.5
  p=at(x,-.315,16.19)
  for off,r,col in [(0,.352,'404441'),(.184,.168,'757261')]:
   rod(at(x-.494,-.315+off,16.19),at(x+.494,-.315+off,16.19),r,col,n=6)
  if j%3==0:
   for k in range(5):
    arc([p,at(x+u(-.27,.27),.13,16.391),at(x+u(-.388,.388),u(.26,.52),16.535)],.125,'193838','7e9244')
 for s in [-1,1]:
  for x in [5.9,12.45,16.4]:
   p=at(s*x,-1,16.64)
   for h,r,z,c in [(0,.542,1.36,stone),(.59,.516,.137,brass),(.73,.46,.148,navy),(.875,.408,.139,gold)]:
    disk(add(p,(0,h,0)),r,z,c,8)
   for k in range(5):
    a=k*T/5
    pos=add(p,(.179*cos(a),.857,.179*sin(a)))
    arc([pos,add(pos,(0,.241,.019)),add(pos,(-.112,.472+.158*cos(a),.078))],.172,'ff8c0e',sun)
   crystal(add(p,(0,.862,0)),.221,.831,sun,5,.131)
for s,c in [(-1,'ff5e17'),(1,'42ecff')]:
 p=(16+s*16.966,0,16.5)
 disk(add(p,(0,-.232,0)),1.11,.45,stone,8)
 loop(add(p,(0,.701,0)),1.078,.214,navy,14,1.4,s*.975)
 loop(add(p,(0,.701,0)),.947,.091,gold,18,1.4,s*.975)
 loop(add(p,(0,.701,0)),.853,.086,c,22,1.4,s*.975)
 for k in [-1,1]:
  pp=add(p,(0,0,k*1.006))
  crag(pp,.44,.789,'606169','837460',0)
  crystal(add(pp,(0,.688,0)),.237,1.03,c,5,k*.172,2)
 crystal(add(p,(0,1.557,0)),.227,.677,c,5,s*.219)
export('valley')
# Lightweight tile LODs. Baked a thousand times at runtime, 10 faces per tile.
for j,which in enumerate("abc"):
 reset()
 def corner(r,h):
  return [(-r,h,-r),(r,h,-r),(r,h,r),(-r,h,r)]
 a=corner(.5,.102);b=corner(.477+j*.004,.12)
 strip(a,b,stone,(0,.03,0))
 tri(b[0],b[1],b[2],stone,(0,0,0))
 tri(b[0],b[2],b[3],stone,(0,0,0))
 export('tile_'+which)
