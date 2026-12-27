"""Baut alle Modelle mit Blender (pip install bpy) und schreibt sie roh nach /tmp/ts_models.
Danach: godot --headless --path . -s tools/bake_models.gd
Aufruf: python tools/models/build.py [Name ...]"""
import os, sys, struct, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mk import *
import robot as rb
OUT='/tmp/ts_models'
KINDS=['matte','shell','deck','paint','edge','steel','brass','rust','concrete','asphalt','plaster','corr','rubber','leather','cloth','wood','rock','sand','snow','grass','crystal','glow']
SAME={'straw':'cloth','sea':'deck','shadow':'crystal'}
FACES=['1d','2d','3l','4l','5d','6d']   # weitere Gesichter wechselt nur das Spiel, siehe faces.py
CASE,ACC='#ece4dc','#ff6236'
def rgb(h): return tuple(int(h[i:i+2],16)/255 for i in(1,3,5))
def collect(flip):
    """Alle Teile nach Oberfläche: solid, glass, leaf, facade"""
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); S={}
    for o in list(bpy.data.objects):
        me=o.evaluated_get(dg).to_mesh(); M=o.matrix_world; N3=M.to_3x3().inverted().transposed(); neg=M.determinant()<0
        me.calc_loop_triangles(); names=[m.name if m else 'matte:#888888' for m in me.materials]; uv=me.uv_layers.active
        vs=[M@v.co for v in me.vertices]; cn=me.corner_normals
        for t in me.loop_triangles:
            p=names[t.material_index].split(':'); k=SAME.get(p[0],p[0]); col=p[1] if len(p)>1 and p[1][0]=='#' else '#ffffff'
            s='face' if k=='decal' else k if k in('glass','leaf','facade') else 'solid'
            c=list(rgb(col))+[1.0]; x=[0,0,0,0]
            if s=='face':
                if p[1] not in FACES: continue
                x[0]=FACES.index(p[1])
            elif s=='solid':
                x[0]=KINDS.index(k); x[1]=1 if col==CASE else 2 if col==ACC else 0
                if k in('glow','crystal'): x[2]=min(255,int(float(p[2])*12))
            elif s=='glass': c[3]=float(p[2]) if len(p)>2 else .3; x[2]=min(255,int(float(p[3])*12)) if len(p)>3 else 0
            elif s=='facade': c=list(rgb(p[3]))+[float(p[1])]; x[2]=int(float(p[2])*12)
            elif s=='leaf': tip=rgb(p[2]); mid=float(p[3]); gh=float(p[4]); x[:3]=[int(q*255) for q in tip]
            V=S.setdefault(s,[])
            for li in (reversed(t.loops) if neg else t.loops):
                v=vs[me.loops[li].vertex_index]; n=(N3@cn[li].vector).normalized(); u=tuple(uv.data[li].uv) if uv else (0,0); cc=list(c)
                if s=='leaf':
                    if mid>0: n=(Vector((v.x,v.y,v.z-mid*.8+.6))).normalized()*.7+n*.3; n.normalize(); cc[3]=random.Random(t.polygon_index).random()
                    else: n=Vector((0,0,1)); cc[3]=min(1,max(0,v.z/gh))
                f=-1 if flip else 1
                V.append((v.x*f,v.z,-v.y*f,n.x*f,n.z,-n.y*f,u[0],u[1],*cc,*x))
        o.evaluated_get(dg).to_mesh_clear()
    return S
def write(name,flip=False):
    S=collect(flip); os.makedirs(OUT,exist_ok=True); tot=0
    with open(f'{OUT}/{name}.raw','wb') as f:
        f.write(struct.pack('<I',len(S)))
        for s,V in S.items():
            a=np.array(V,dtype=np.float32).round(5); q,inv=np.unique(a,axis=0,return_inverse=True); idx=inv.reshape(-1).astype(np.int32); tot+=len(idx)//3
            # Godot erwartet die Vorderseite im Uhrzeigersinn
            idx=idx.reshape(-1,3)[:,::-1].reshape(-1); b=s.encode(); f.write(struct.pack('<I',len(b))+b+struct.pack('<II',len(q),len(idx)))
            f.write(q[:,0:3].tobytes()+q[:,3:6].tobytes()+q[:,6:8].tobytes()+q[:,8:12].tobytes()+q[:,12:16].astype(np.uint8).tobytes()+idx.tobytes())
    print(name,{s:len(v)//3 for s,v in S.items()},tot,flush=True)
JOBS={}
def job(name,flip=False):
    def w(fn): JOBS[name]=(fn,flip); return fn
    return w
P='paint:'+CASE; A='paint:'+ACC
def add(name,fn,flip=False): JOBS[name]=(fn,flip)
# --- Runner in Gelenken, jedes Teil um sein Gelenk
KL,KU=1.2,1.15
def hips():
    with at(k=KU): loft([(-.07,.10,.085),(-.01,.15,.115),(.05,.13,.105)],rb.DK,8,bevel=.012,sq=.5); box((.12,.03,.07),A,(0,-.118,-.0),bevel=.008); [cyl(.09-.004*(i%2),.022,rb.RB,(0,0,.062+i*.026),n=10) for i in range(3)]
def chest():
    with at(k=KU): rb.torso(P,A,'laeufer')
def headp():
    with at(k=KU*1.18): rb.head(P,A,'1d','laeufer')
def thigh():
    with at(k=KL): ball(.065,rb.DK,n=8); L=.35; loft([(-.03,.05,.055),(-L*.55,.062,.066),(-L+.02,.045,.05)],P,6,bevel=.008)
def shin():
    with at(k=KL):
        cyl(.052,.115,rb.DK,r=(0,90,0),n=10); box((.075,.035,.085),A,(0,-.055,0),bevel=.01); S=.222
        loft([(-.045,.052,.056),(-.10,.082,.09,0,.008),(-S*.75,.075,.078),(-S,.05,.054)],P,8,bevel=.012,sq=.4); box((.05,.015,S*.45),rb.DK,(0,-.083,-S*.5),bevel=.004)
        with at((0,0,-S-.17)): rb.shoe(P,A,1.05)
def upper(s):
    def f():
        with at(k=KU):
            ball(.075,rb.DK,n=8); loft([(-.045,.085,.09),(.02,.10,.10),(.075,.075,.08),(.10,.03,.035)],P,6,(s*.02,0,.0),bevel=.014); cyl(.036,.2,rb.JT,(0,0,-.13),n=8); cyl(.05,.05,rb.RB,(0,0,-.11),n=8)
    return f
def fore(s):
    def f():
        k=1.08
        with at(k=KU):
            cyl(.047,.10,rb.DK,r=(0,90,0),n=8); loft([(-.03,.045,.048),(-.075,.07*k,.075*k),(-.2,.092*k,.095*k),(-.225,.08*k,.085*k)],P,8,bevel=.012,sq=.5); loft([(-.165,.1*k,.103*k),(-.195,.102*k,.105*k)],A,8,bevel=.005,sq=.5)
            with at((0,0,-.225),k=1.3*k): rb.hand(P,-s,.3)
    return f
for n,f in dict(r_hips=hips,r_chest=chest,r_head=headp,r_thigh=thigh,r_shin=shin,r_arm_l=upper(1),r_arm_r=upper(-1),r_fore_l=fore(1),r_fore_r=fore(-1)).items(): add(n,f,True)
def relic():
    loft([(-.5,.75,.6),(.1,.7,.55),(.16,.62,.48)],'rock:#8d8678',8,bevel=.03,sq=.5)
    with at((0,.05,.12),(-14,0,0)):
        box((.82,.14,1.05),'rock:#a39b8a',(0,0,.55),bevel=.03); box((.62,.02,.78),'rock:#7c7568',(0,-.075,.56),bevel=.008)
        for i in range(6): box((.44-.05*(i%3),.012,.022),'glow:#ffc35a:2.2',(-.03*(i%2),-.09,.86-i*.105),bevel=0)
        cyl(.05,.03,'glow:#ffb347:3.0',(0,-.08,.985),(90,0,0),n=8)
add('relic',relic)
# --- Hüte, je Ort einer, in der Lage des Kopfes
import hats
for k in hats.ALL: add('hat_'+k,(lambda k: lambda: hats.put(k,A,KU*1.18))(k),True)
add('board',lambda:board2(CASE,ACC),True); add('bike',lambda:bike2(CASE,ACC),True); add('jet',lambda:jet2(CASE,ACC),True)
# --- Stadt
B=[(11,10,3,1,0),(12,12,5,2,3),(14,10,4,3,0),(13,13,8,4,1),(12,11,6,5,2),(16,11,3,6,0),(11,11,10,7,3)]
for i,(w,d,fl,seed,st) in enumerate(B):
    add(f'block{i}',lambda w=w,d=d,fl=fl,seed=seed,st=st:block(w,d,fl,seed,st)); add(f'block{i}_far',lambda w=w,d=d,fl=fl,seed=seed,st=st:block(w,d,fl,seed,st,far=True))
add('lighthouse',lambda:lighthouse(True)); add('gate',lambda:gate(True)); add('lamp',lambda:lamp2())
def bench():
    for z,y in((.45,0),(.75,.28)): box((2.0,.42 if z<.5 else .06,.07 if z<.5 else .3),'wood:#8a5f42',(0,y,z),bevel=.02)
    for x in(-.8,.8): box((.12,.5,.45),SM,(x,.05,.22),bevel=.03)
def plantbox():
    box((2.6,1.0,.6),SM,(0,0,.3),bevel=.08); r=random.Random(4)
    for i in range(6): bush(-1+i*.4,r.uniform(-.2,.2),.55,r.uniform(.35,.6),r)
def stand():
    box((3.2,1.2,1.0),SM,(0,0,.5),bevel=.1); box((3.3,1.35,.1),SH,(0,0,1.05),bevel=.03); box((3.0,.05,.06),GL,(0,-.63,.85),bevel=0)
    for x in(-1.45,1.45): tube([(x,.45,0),(x,.45,2.9)],.05,SH,8)
    box((3.8,2.2,.12),AC,(0,-.1,2.95),(-7,0,0),bevel=.04); box((3.4,.05,.05),GW,(0,-1.0,2.78),bevel=0)
def plinth(): box((1,1,6),'concrete:#8d8791',(0,0,-2.88),bevel=0)
add('plinth',plinth)
def dish():
    lathe([(4.2,0),(4.0,.5),(3.2,.6)],SH,40); lathe([(1.1,.6),(.9,1.4),(.7,5.5),(.9,6.2)],SH,32); 
    with at((0,0,6.8),(38,0,0)): lathe([(.3,-.3),(2.6,.5),(3.6,1.4),(3.5,1.4),(2.5,.62),(.2,-.15)],SH,48); tube([(0,0,0),(0,0,2.2)],.05,SM,8); ball(.22,GL,(0,0,2.25),12); ring(3.55,.05,GL,(0,0,1.4),n=48,k=6)
add('bench',bench); add('plantbox',plantbox); add('stand',stand); add('dish',dish)
def hut():
    P_=rr(9,7,2.4,8); wall(P_,0,3.4,'facade:0.6:1.6:#4b5478:3.2'); band(P_,[(-.1,3.0),(.5,3.0),(.6,3.15),(.6,3.4),(.4,3.55),(-.8,3.55)],SH,(0,1)); band(P_,[(.35,2.98),(.25,2.98)],GL); band(P_,[(.25,-1.5),(.3,.12),(.1,.2)],SD)
    with at((1,0,3.5)): cyl(1.3,.7,SM,(0,0,.35),n=24,bevel=.1); tube([(0,0,.6),(0,0,2.6)],.05,SH,8); ball(.1,RD,(0,0,2.6),8)
add('hut',hut)
# --- Natur: je drei Stufen
# Bewohner: ruhige Haltung, der winkende Arm ist ein eigenes Teil
V_=[('#d9b25f','#c8372d','3l','stroh','kessel'),('#7fa6a0','#e8a531','1d','kappe','kurier'),('#c8b8d8','#7a5bb0','5d','propeller','kurier'),('#e9b93b','#2c5f8a','4l','zylinder','kessel'),('#b8c79a','#d9502a','2d','muetze','kurier'),('#d8a48f','#4a7f4e','6d','kegel','kessel')]
KV=1.12
def vill(i):
    def f():
        c,a,fa,h_,st=V_[i]; old=rb.limb_arm
        rb.limb_arm=lambda P,A,s,*r: old(P,A,s,*r) if s<0 else None
        with at(k=KV): rb.robot(c,a,fa,h_,st,'stolz' if i%2 else 'lässig')
        rb.limb_arm=old
    return f
def vill_arm(i):
    def f():
        c,a,fa,h_,st=V_[i]
        with at(k=KV): rb.limb_arm('paint:'+c,'paint:'+a,1,0,0,-25,st,.2)
    return f
for i in range(6): add(f'vill{i}',vill(i)); add(f'vill{i}_arm',vill_arm(i))
def tree_(seed,h,c,n,big):
    def f():
        global tree
        r=random.Random(seed); C=[]; W='wood:#5b463c'; q=12 if n>200 else 6 if n>100 else 4
        tube([(0,0,-.5),(.08,.03,h*.2),(-.05,.05,h*.42),(.05,0,h*.6)],[h*.034,h*.026,h*.02,h*.012],W,q)
        for i in range(9):
            a=i*2.4+r.random();l=h*r.uniform(.14,.3);z=h*r.uniform(.55,.88);e=Vector((math.cos(a)*l,math.sin(a)*l,z))
            if n>100: tube([(0,0,h*r.uniform(.3,.5)),e*.55+Vector((0,0,h*.2)),e],[h*.013,h*.008,h*.003],W,5 if n>200 else 3)
            C.append((e,h*r.uniform(.13,.19)))
        C.append((Vector((0,0,h*.9)),h*.17));V=[];F=[]
        for i in range(n):
            e,q_=r.choice(C);d=Vector((r.gauss(0,1),r.gauss(0,1),r.gauss(0,1))).normalized();c_=e+Vector((d.x,d.y,d.z*.72))*q_*(r.random()**.35);u=(d.cross(Vector((r.uniform(-1,1),r.uniform(-1,1),r.uniform(-1,1)))).normalized());w=(d*.55+Vector((r.uniform(-1,1),r.uniform(-1,1),r.uniform(-1,1)))*.6).cross(u).normalized();L=h*r.uniform(.014,.023)*big;k=len(V)
            V+=[c_-u*L,c_-w*L*.55,c_+u*L,c_+w*L*.55];F.append((k,k+1,k+2,k+3))
        obj(V,F,f'leaf:{c[0]}:{c[1]}:{h*.7}:1',0,'open')
    return f
for nm,seed,h,c in(('tree',3,8.5,('#5f7d33','#b3b44e')),('maple',8,8,('#c4552a','#f0a04a'))):
    for i,(n,b) in enumerate(((520,2.2),(90,4.8))): add(f'{nm}{i}',tree_(seed,h,c,n,b))
def pine_(q):
    def f():
        r=random.Random(6);h=10;tube([(0,0,-.5),(0,0,h*.95)],[.2,.03],'wood:#4d3a30',7 if q<1 else 3);V=[];F=[]
        for i in range((260,44)[q]):
            t=r.random()**.8;z=1.4+t*(h-1.5);R=(1-t)*2.5+.2;a=r.uniform(0,6.3);L=R*r.uniform(.6,1.05);w=((.24,.7)[q])*(1.2-t*.6);dx,dy=math.cos(a),math.sin(a);k=len(V)
            V+=[(-dy*w*.4,dx*w*.4,z+.15),(dy*w*.4,-dx*w*.4,z+.15),(dx*L*.6+dy*w,dy*L*.6-dx*w,z-L*.18),(dx*L,dy*L,z-L*.42),(dx*L*.6-dy*w,dy*L*.6+dx*w,z-L*.18)];F.append((k,k+1,k+2,k+3,k+4))
        obj(V,F,f'leaf:#2c4a35:#6f8f58:{h*.4}:1',0,'open')
    return f
for q in range(2): add(f'pine{q}',pine_(q))
for q,sub in enumerate((3,1)): add(f'rock{q}',lambda sub=sub:drock(1.6,'rock:#8d8088:#6c6270',(0,0,.2),3,sub=sub))
def tuft_(n,w0,sp,h=.62):
    def f():
        r=random.Random(9);V=[];F=[]
        for i in range(n):
            a=r.uniform(0,6.3);q=sp*r.random()**.5;x,y=math.cos(a)*q,math.sin(a)*q;b=r.uniform(0,6.3);l=h*r.uniform(.45,1.1);dx,dy=math.cos(b),math.sin(b);le=l*r.uniform(.15,.55);k=len(V)
            for t,ww in((0,1),(.55,.8)): X=x+dx*le*t*t;Y=y+dy*le*t*t;V+=[(X-dy*w0*ww,Y+dx*w0*ww,l*t),(X+dy*w0*ww,Y-dx*w0*ww,l*t)]
            V.append((x+dx*le,y+dy*le,l*.98));F+=[(k,k+1,k+3,k+2),(k+2,k+3,k+4)]
        obj(V,F,f'leaf:#ffffff:#ffffff:0:{h}',0,'open')
    return f
add('tuft0',tuft_(22,.016,.6)); add('tuft1',tuft_(7,.045,.6))
def spike():
    r=random.Random(5)
    for i in range(5):
        a=r.uniform(0,360);q=1 if i==0 else r.uniform(.4,.75)
        with at((0 if i==0 else math.cos(a)*1.1,0 if i==0 else math.sin(a)*1.1,-.5),(r.uniform(-20,20),r.uniform(-20,20),a)): loft([(0,.5*q,.5*q),(3.5*q,.42*q,.36*q),(7*q,.02,.02)],'crystal:#6a2cff:1.2',5,bevel=0)
add('spike',spike)
# --- Rohstoffe zum Sammeln, dazu Werkstatt und Hilfsmittel
from props import crate,barrel,shard,lantern
def logs():
    r=random.Random(2)
    for i,(x,z) in enumerate(((-.42,.2),(0,.2),(.42,.2),(-.2,.55),(.22,.55),(0,.9))):
        L=r.uniform(1.5,1.9); cyl(.2,L,'wood:#6b4a33',(x,r.uniform(-.1,.1),z),(90,0,0),n=9); 
        for s in(-1,1): cyl(.17,.02,'wood:#d8a565',(x,s*L/2+(0),z),(90,0,0),n=9,bevel=0)
    for y in(-.5,.5): tube([(-.68,y,0),(-.62,y,.42),(0,y,1.12),(.62,y,.42),(.68,y,0)],.03,AC,6)
def stones():
    for i,(x,y,z,q) in enumerate(((-.5,0,.3,.55),(.45,.2,.28,.5),(.05,-.45,.22,.4),(0,.1,.75,.42))): drock(q,'rock:#b3aab0:#8c8290',(x,y,z),i+4,sub=2)
def ore():
    drock(.8,'rock:#5d4a52:#3f343e',(0,0,.35),3,sub=2); r=random.Random(5)
    for i in range(9):
        a=r.uniform(0,6.3);e=r.uniform(.2,1.1); drock(r.uniform(.12,.22),'brass:#e08a3c',(math.cos(a)*.72*math.cos(e),math.sin(a)*.72*math.cos(e),.35+.6*math.sin(e)),i,sub=1)
def dune():
    loft([(-.1,1.1,1.0),(.15,.85,.75),(.42,.45,.4),(.6,.1,.1)],'sand:#f0c98a',12,bevel=0,smooth=True); r=random.Random(7)
    for i in range(6):
        a=i*1.05; 
        with at((math.cos(a)*.6,math.sin(a)*.5,.22),(r.uniform(-30,30),r.uniform(-30,30),0)): loft([(0,.07,.07),(.3,.09,.08),(.42,.01,.01)],'glass:#bff0ff:.5:1.2',5,bevel=0)
def scrap():
    r=random.Random(8); barrel('rust:#a4552c')
    with at((.55,.1,.3),(20,60,10)): cyl(.42,.18,SM,n=14,bevel=.03); ring(.3,.05,'brass:#d9a04a',(0,0,.1),n=14,k=6)
    with at((-.5,.2,.2),(10,-30,40)): box((.9,.6,.08),AC,bevel=.02); box((.5,.3,.1),SD,(0,0,.06),bevel=.02)
    tube([(-.2,-.5,.05),(.2,-.55,.4),(.6,-.4,.2),(.8,-.2,.02)],.05,RD,7); box((.3,.3,.3),SH,(.1,-.6,.15),(0,0,25),bevel=.04); ball(.07,GL,(.1,-.76,.17),8)
def sunshard(): shard(1.5,3,4.0,'#ffa630'); drock(.55,'rock:#6c6270:#4a4250',(0,0,.02),2,k=(1.2,1.1,.35),sub=1)
for n_,f_ in dict(logs=logs,stones=stones,ore=ore,dune=dune,scrap=scrap,sunshard=sunshard).items(): add('f_'+n_,f_)
def workshop():
    P_=rr(8,5.5,1.2,6); band(P_,[(.3,0),(.3,.16),(.1,.2)],SD,(0,1)); 
    for x in(-3.7,3.7):
        for y in(-2.4,2.4): tube([(x,y,.1),(x,y,3.3)],.1,SM,8)
    with at((0,0,3.35),(-5,0,0)): box((8.6,6.2,.22),SH,bevel=.09); box((8.7,.14,.12),AC,(0,-3.1,0),bevel=.03); box((7.8,.06,.05),GW,(0,-2.6,-.14),bevel=0)
    box((7.4,.16,2.8),'corr:#b9b2b8',(0,2.35,1.6),bevel=.02); box((3.6,1.1,.95),SM,(-1.7,-.4,.65),bevel=.05); box((3.8,1.25,.1),'wood:#8a5f42',(-1.7,-.4,1.16),bevel=.02)
    with at((-2.4,-.4,1.22)): tube([(0,0,0),(0,.1,.6),(.35,-.05,.95),(.7,-.15,.7)],.06,AC,8); ball(.09,GL,(.7,-.15,.66),8)
    box((.6,.5,.4),SH,(-.7,-.35,1.4),bevel=.06); box((.45,.02,.26),GL,(-.7,-.61,1.42),bevel=0)
    with at((2.2,.3,.2)): loft([(0,1.0,1.0),(1.5,.95,.95),(2.0,.5,.5),(4.4,.34,.34)],SM,14,bevel=.05); box((.9,.1,.6),'glow:#ff8a3c:7',(0,-.97,.7),bevel=0); ring(.98,.05,AC,(0,0,1.2),n=20,k=6)
    for i,(x,y) in enumerate(((3.1,-1.6),(3.2,-.8))):
        with at((x,y,.18)): crate(.75)
def store():
    for i,x in enumerate((-2.4,0,2.4)):
        with at((x,0,0)): box((2.1,2.1,2.0),(SH,SM,SH)[i],(0,0,1.0),bevel=.09); box((1.7,.06,1.4),SD,(0,-1.05,1.0),bevel=.03); box((1.3,.04,.12),(GL,AC,GW)[i],(0,-1.09,1.5),bevel=0); box((2.15,2.15,.12),AC,(0,0,2.03),bevel=.03)
def flare(): cyl(.09,.5,AC,(0,0,.25),n=10); cyl(.07,.08,'glow:#ff5a3c:12',(0,0,.54),n=10,bevel=0); ring(.2,.03,SM,(0,0,.03),n=14,k=5)
def camplight():
    loft([(0,.7,.7),(.2,.62,.62),(.3,.3,.3)],SM,10,bevel=.04); tube([(0,0,.2),(0,0,2.6)],.07,SH,8); ball(.34,'glow:#ffc56a:9',(0,0,2.9),14,smooth=True); ring(.5,.04,AC,(0,0,2.9),(0,0,0),n=20,k=6); ring(.5,.03,SM,(0,0,2.9),(90,0,0),n=20,k=6)
    for a in range(3): tube([(math.cos(a*2.09)*.55,math.sin(a*2.09)*.55,.1),(0,0,1.2)],.04,SM,6)
def kicker():
    V=[(-2,-3,0),(2,-3,0),(2,0,.62),(-2,0,.62),(2,2.2,1.7),(-2,2.2,1.7),(-2,2.2,0),(2,2.2,0),(-2,0,0),(2,0,0)]
    obj(V,[(0,1,2,3),(3,2,4,5),(5,4,7,6),(0,3,8),(3,5,6,8),(1,9,2),(2,9,7,4)],SH,.03)
    for i in range(3): box((2.2-i*.4,.25,.06),AC,(0,-1.9+i*.8,.27+i*.17),(12,0,0),bevel=0)
    for x in(-1.95,1.95): tube([(x,-3,.05),(x,0,.67),(x,2.2,1.76)],.07,GL,6)
for n_,f_ in dict(workshop=workshop,store=store,flare=flare,camplight=camplight,kicker=kicker).items(): add(n_,f_)
if __name__=='__main__':
    for n in sys.argv[1:] or JOBS:
        fn,flip=JOBS[n]; reset(); fn(); write(n,flip)
