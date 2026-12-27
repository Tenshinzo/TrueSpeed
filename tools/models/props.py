from robot import *
CO='concrete:#8d857c'
def lamp(h=5.2,c='#ffb35a',e=9):
    cyl(.14,.35,DK,(0,0,.17),n=8); tube([(0,0,.2),(0,0,h*.8),(0,-.15,h*.92),(0,-.6,h),(0,-1.0,h-.05)],[.07,.055,.05,.045,.04],DK,8)
    loft([(-.12,.21,.21),(.0,.17,.17),(.1,.06,.06)],DK,8,(0,-1.05,h-.08),bevel=.01); cyl(.15,.05,f'glow:{c}:{e}',(0,-1.05,h-.21),n=10,bevel=0)
def lantern(c='#ffb35a',e=8):
    cyl(.16,.03,BR,(0,0,-.14),n=8); loft([(-.12,.11,.11),(.1,.14,.14)],f'glow:{c}:{e}',6,bevel=0); loft([(.1,.19,.19),(.2,.05,.05)],BR,6,bevel=.006)
    for i in range(6): a=math.radians(60*i+30); tube([(.115*math.cos(a),.115*math.sin(a),-.12),(.15*math.cos(a),.15*math.sin(a),.11)],.009,DK,4)
def rail(L,m='steel:#4a4640',h=1.05,step=2.0):
    n=int(L/step)
    for i in range(n+1): box((.09,.09,h+.08),m,(i*L/n,0,h/2)); 
    for z in (h,h*.55): tube([(0,0,z),(L,0,z)],.035,m,6)
def crate(s=.8,m='wood:#8a5f38'):
    box((s,s,s),m,(0,0,s/2),bevel=.01)
    for x in(-1,1):
        for y in(-1,1): box((.08,.08,s+.03),DK,(x*s/2,y*s/2,s/2),bevel=.01)
    for z in(.05,s-.05):
        for a in(0,90): 
            with at(r=(0,0,a)): box((s+.03,.03,.07),DK,(0,s/2+.005,z),bevel=.005); box((s+.03,.03,.07),DK,(0,-s/2-.005,z),bevel=.005)
def barrel(m='rust:#a4552c'):
    cyl(.3,.9,m,(0,0,.45),n=12,bevel=.03)
    for z in(.3,.6): ring(.3,.02,m,(0,0,z),n=12,k=5)
def shard(h=1.0,seed=0,e=3.0,c='#ffa630'):
    r=random.Random(seed)
    for i in range(6):
        q=(1 if i==0 else r.uniform(.35,.7))*h; a=r.uniform(0,360)
        with at((0 if i==0 else math.cos(a)*.16*h,0 if i==0 else math.sin(a)*.16*h,-.08*h),(r.uniform(-28,28) if i else 4,r.uniform(-28,28) if i else 0,a)):
            loft([(0,.07*q,.07*q),(q*.65,.115*q,.1*q),(q,.012*q,.012*q)],f'crystal:{c}:{e*(1 if i%2==0 else .55)}',6,bevel=0)
def anchor(on=True):
    """Lichtanker: Schale auf drei Beinen mit drehbarer Linse"""
    loft([(0,1.25,1.25),(.25,1.2,1.2),(.32,1.05,1.05)],CO,8,bevel=.04)
    for i in range(3):
        a=math.tau*i/3+.5; tube([(math.cos(a)*.95,math.sin(a)*.95,.3),(math.cos(a)*.42,math.sin(a)*.42,1.5),(math.cos(a)*.5,math.sin(a)*.5,1.95)],.07,DK,6); box((.3,.3,.1),BR,(math.cos(a)*.95,math.sin(a)*.95,.34),(0,0,math.degrees(a)))
    loft([(1.45,.2,.2),(1.6,.48,.48),(1.85,.66,.66),(1.92,.62,.62)],BR,12,bevel=.015)
    ball(.4,'glow:#ffb040:6' if on else 'glass:#39424d:.9',(0,0,2.12),12,smooth=True)
    for r,t in((.72,(90,0,20)),(.82,(70,40,0))): ring(r,.03,BR,(0,0,2.12),t,24,6)
def tower(on=True):
    """Leuchtturm: Betonfuß, Stahlschaft, Laternenhaus aus Messing. Rund 38 m hoch."""
    loft([(0,8.2,8.2),(1.2,8,8),(1.6,7.2,7.2)],CO,10,bevel=.12)
    loft([(1.6,4.6,4.6),(9,3.7,3.7)],'concrete:#a39a8c',10,bevel=.1)
    loft([(9,3.95,3.95),(9.5,3.95,3.95)],BR,10,bevel=.05)
    loft([(9.5,3.5,3.5),(17,2.9,2.9)],'corr:#c4502d',10,bevel=.06); loft([(17,3.05,3.05),(17.35,3.05,3.05)],BR,10,bevel=.03)
    loft([(17.35,2.85,2.85),(25,2.4,2.4)],'corr:#e2d8c4',10,bevel=.06)
    for i in range(5):
        a=math.tau*(i+.5)/5; tube([(math.cos(a)*6.9,math.sin(a)*6.9,1.4),(math.cos(a)*4.5,math.sin(a)*4.5,8.5),(math.cos(a)*3.1,math.sin(a)*3.1,20)],.2,DK,6)
    for z in(4,6.5,12,15,20,23): 
        a=-math.pi/2+ (z*.35); r=4.45-z*.085; 
        with at((math.cos(a)*r,math.sin(a)*r,z),(0,0,math.degrees(a)+90)): box((.9,.35,1.3),DK); box((.65,.42,1.0),'glow:#ffb35a:3',bevel=0)
    loft([(25,2.6,2.6),(25.7,4.6,4.6),(26.1,4.7,4.7)],'steel:#54504c',12,bevel=.05)
    for i in range(16):
        a=math.tau*i/16; box((.09,.09,1.1),DK,(math.cos(a)*4.45,math.sin(a)*4.45,26.6),bevel=0)
    for z in(26.7,27.15): ring(4.45,.05,DK,(0,0,z),n=16,k=5)
    loft([(26.1,2.4,2.4),(27.2,2.3,2.3)],BR,12,bevel=.05)
    for i in range(12): a=math.tau*(i+.5)/12; box((.14,.14,3.9),DK,(math.cos(a)*2.2,math.sin(a)*2.2,29.1),bevel=0)
    loft([(27.2,2.1,2.1),(31,2.1,2.1)],'glass:#ffd9a0:.16',12,bevel=0)
    ball(1.25,'glow:#ffb85c:9' if on else 'glass:#39424d:.9',(0,0,29.1),14,smooth=True); ring(1.6,.09,BR,(0,0,29.1),(90,0,30),20,6); ring(1.6,.09,BR,(0,0,29.1),(90,0,120),20,6)
    loft([(31,2.7,2.7),(31.4,2.75,2.75),(33,1.5,1.5),(34.2,.45,.45)],BR,12,bevel=.05); cyl(.08,3.6,DK,(0,0,35.8),n=6)
    ball(.28,BR,(0,0,36.6),n=8)
def dome(r=9):
    loft([(0,r,r),(r*.35,r,r)],'concrete:#8f8780',14,bevel=.12); loft([(r*.35,r*1.03,r*1.03),(r*.42,r*1.03,r*1.03)],DK,14,bevel=.05)
    loft([(r*.42,r*.97,r*.97),(r*.72,r*.84,r*.84),(r*.95,r*.58,r*.58),(r*1.08,r*.22,r*.22)],'rust:#8e5a3a',14,bevel=.05)
    for i in range(14):
        a=math.tau*(i+.5)/14; tube([(math.cos(a)*r*q,math.sin(a)*r*q,z*r) for q,z in((1.0,.42),(.87,.72),(.61,.95),(.24,1.09))],.13,DK,5)
    cyl(r*.2,r*.22,DK,(0,0,r*1.15),n=10); 
    for i in range(4): box((r*.12,.3,r*.14),'glow:#ffb35a:3',(r*.985*math.cos(-1.9+i*.45),r*.985*math.sin(-1.9+i*.45),r*.18),(0,0,math.degrees(-1.9+i*.45)+90),bevel=0)
def refinery(seed=0):
    r=random.Random(seed)
    loft([(0,5,5),(14,4.6,4.6),(16,3,3),(17,2.4,2.4),(24,2.2,2.2),(25,3,3),(27,3,3),(28,1.6,1.6),(33,1.4,1.4)],'rust:#8b6148',12,bevel=.1)
    for z in(5,10,14,20,26): ring(5.1 if z<15 else 2.7,.18,DK,(0,0,z),n=12,k=5)
    for i in range(4):
        a=i*1.5+.4; x,y=math.cos(a)*8,math.sin(a)*8; h=r.uniform(9,19); cyl(2.1,h,['rust:#7a5644','corr:#8c8477'][i%2],(x,y,h/2),n=10,bevel=.1); ball(2.1,'rust:#7a5644',(x,y,h),10,(1,1,.5)); tube([(x,y,h*.6),(x*.6,y*.6,h*.62),(x*.4,y*.4,h*.8)],.5,BR,8)
        for k in range(3): box((.7,.2,.5),'glow:#ffb35a:4',(x*1.265,y*1.265,2+k*2.5),(0,0,math.degrees(a)+90),bevel=0)
    for a in range(6): tube([(math.cos(a)*5.2,math.sin(a)*5.2,0),(math.cos(a)*5.2,math.sin(a)*5.2,12),(math.cos(a+.5)*4,math.sin(a+.5)*4,15)],.28,DK,6)
def crane(h=16,L=13,ang=20):
    with at(r=(0,0,ang)):
        for x in(-.7,.7):
            for y in(-.7,.7): box((.18,.18,h),DK,(x,y,h/2),bevel=0)
        for i in range(int(h/1.6)):
            for x in(-.7,.7): tube([(x,-.7,i*1.6),(x,.7,i*1.6+1.6)],.05,DK,4); tube([(-.7,x,i*1.6),(.7,x,i*1.6+1.6)],.05,DK,4)
        box((2,2,1.8),'rust:#a4552c',(0,0,h+.8)); 
        for y in(-.4,.4): tube([(-4,y,h+1.6),(L,y,h+3.5)],.09,DK,5)
        tube([(-4,0,h+2.8),(0,0,h+4),(L,0,h+3.7)],.08,DK,5)
        for i in range(12): x=-4+i*(L+4)/12; tube([(x,-.4,h+1.7+(x+4)*.11),(x+1.4,0,h+3.6),(x+1.4,.4,h+1.8+(x+4)*.11)],.05,DK,4)
        tube([(L-1,0,h+3.3),(L-1,0,h-4)],.03,DK,4); box((.5,.5,.5),DK,(L-1,0,h-4.2))
def house(w=7,d=6,fl=2,c='#9a6a4a',seed=0,roof='corr:#6e4a3a',glow='#ffb35a',shop=False):
    """Haus aus Beton, Wellblech und Messingrohren, wie aus Resten gebaut"""
    r=random.Random(seed); H=3.0
    box((w,d,H),'concrete:#857c74',(0,0,H/2),bevel=.05)
    for f in range(1,fl):
        k=1+r.uniform(-.02,.1); box((w*k,d*k,H-.25),'corr:'+c,(0,0,H*f+(H-.25)/2),bevel=.04); box((w*k+.25,d*k+.25,.22),DK,(0,0,H*f),bevel=.02)
        nr=int(w*k/.42)
        for i in range(nr): box((.09,.09,H-.35),'corr:'+c,((i+.5)*w*k/nr-w*k/2,-d*k/2-.02,H*f+H/2),bevel=0)
    T=H*fl
    loft([(0,w*.62,d*.66),(.18,w*.62,d*.66),(1.5,w*.40,d*.05)],roof,4,(0,0,T-.12),bevel=.03,turn=math.pi/4,sq=1)
    for f in range(fl):
        n=max(2,int(w/2.4))
        for i in range(n):
            x=(i+.5)*w/n-w/2
            if f==0 and i==n//2: 
                box((1.25,.25,2.3),DK,(x,-d/2,1.15)); box((1.0,.3,2.05),'wood:#6d4126',(x,-d/2,1.1)); box((1.8,1.0,.08),'rust:#a4552c',(x,-d/2-.5,2.62),(14,0,0)); continue
            y=-d/2*(1.05 if f else 1)
            box((1.35,.28,1.35),DK,(x,y,H*f+1.65)); on=r.random()<.75
            box((1.12,.34,1.12),f'glow:{glow}:{r.uniform(1.4,3):.1f}' if on else 'glass:#2a3a48:.95',(x,y,H*f+1.65),bevel=0); box((.06,.38,1.12),DK,(x,y,H*f+1.65),bevel=0); box((1.12,.38,.06),DK,(x,y,H*f+1.75),bevel=0)
    x=w/2+.2; tube([(x,-d*.3,0),(x,-d*.3,T-.5),(x-.3,-d*.3,T+.4),(x-.3,-d*.3,T+2.2)],.16,BR,8); cyl(.24,.3,DK,(x-.3,-d*.3,T+2.2),n=8)
    if shop:
        box((w*.9,1.7,.07),'cloth:#c8502e',(0,-d/2-.9,2.75),(16,0,0),bevel=0)
        for i in range(5): box((w*.09,1.72,.08),'cloth:#eadfc8',((i-2)*w*.18,-d/2-.9,2.757),(16,0,0),bevel=0)
def tubeway(L=60,rad=4.2,done=1.0):
    """Highway-Röhre: Beton-Fahrbahn, Messingringe, Glas darüber"""
    n=int(L/6)
    box((L,rad*1.55,.5),'concrete:#7d766f',(L/2,0,-.25),bevel=.05)
    for y in(-rad*.72,rad*.72): box((L,.35,.55),DK,(L/2,y,.2)); box((L,.1,.12),'glow:#ffb04a:4',(L/2,y*.94,.42),bevel=0)
    for i in range(int(L/3)): box((1.5,.14,.02),'glow:#ffe0a8:1.4',(i*3+1,0,.012),bevel=0)
    for i in range(n+1):
        if i/n<=done: ring(rad,.2,BR,(i*6,0,1.2),(90,0,90),20,6,)
    if done>.5:
        V=[];F=[];k=14
        for x in(0,L*done): V+=[(x,math.cos(math.radians(-25+230*j/k))*rad*.97,1.2+math.sin(math.radians(-25+230*j/k))*rad*.97) for j in range(k+1)]
        for j in range(k): F.append((j,j+1,k+2+j,k+1+j))
        obj(V,F,'glass:#bfe3ff:.10',0,'open')
def pillar(h): loft([(0,1.7,1.7),(h*.1,1.2,1.2),(h*.85,1.0,1.0),(h,2.6,1.6)],'concrete:#8a827a',8,(0,0,-h),bevel=.05)
def bike(P='#d9502a',A='#f3e9d2'):
    """Bike: kantiger Tank, zwei breite Räder, Auspuffpaar aus Messing. Fahrtrichtung -Y"""
    p='paint:'+P;a='paint:'+A
    for y,r,w in((-.95,.40,.24),(.80,.46,.36)):
        with at((0,y,r),(0,90,0)):
            loft([(-w/2,r*.86,r*.86),(-w*.36,r,r),(w*.36,r,r),(w/2,r*.86,r*.86)],RB,18,bevel=0); cyl(r*.62,w*1.02,DK,n=14); cyl(r*.5,w*1.06,BR,n=10); ball(r*.24,'glow:#ffad3d:3',(0,0,w*.5),10,(1,1,.4),smooth=True); ball(r*.24,'glow:#ffad3d:3',(0,0,-w*.5),10,(1,1,.4),smooth=True)
            for i in range(18):
                with at(r=(0,0,i*20)): box((.04,.07,w*.7),RB,(r,0,0),bevel=0)
    loft([(-1.05,.05,.04,0,.63),(-.8,.17,.13,0,.7),(-.35,.25,.2,0,.78),(.1,.22,.16,0,.76),(.5,.17,.09,0,.72)],p,8,(0,0,0),(90,0,180),bevel=.02,sq=.4) if False else None
    V=[(-1.12,.06,.60,.74),(-.85,.17,.55,.95),(-.45,.24,.50,1.06),(-.05,.23,.46,1.02),(.25,.17,.5,.84),(.75,.16,.62,.82),(1.2,.09,.80,.94)]
    vs=[];fs=[]
    for y,w,z0,z1 in V:
        zm=(z0+z1)/2; vs+=[(-w*.55,y,z0),(w*.55,y,z0),(w,y,zm),(w*.6,y,z1),(-w*.6,y,z1),(-w,y,zm)]
    for i in range(len(V)-1):
        for j in range(6): fs.append((i*6+j,i*6+(j+1)%6,(i+1)*6+(j+1)%6,(i+1)*6+j))
    fs+=[tuple(range(6))[::-1],tuple(36+j for j in range(6))]; obj(vs,fs,p,.016,ang=15)
    box((.3,.62,.07),'leather:#2a2328',(0,.42,.875),(-3,0,0),bevel=.02); box((.1,.5,.03),a,(0,-.48,1.055),(-6,0,0),bevel=.008)
    box((.36,.62,.36),DK,(0,-.1,.42)); cyl(.17,.44,JT,(0,-.12,.42),(0,90,0),n=10); cyl(.1,.48,BR,(0,-.12,.42),(0,90,0),n=10)
    for s in(-1,1):
        tube([(s*.14,-.95,.42),(s*.15,-.72,.86),(s*.17,-.62,1.05)],.035,JT,6); tube([(s*.17,-.62,1.05),(s*.36,-.52,1.12),(s*.42,-.42,1.10)],.026,DK,6)
        tube([(s*.2,-.2,.3),(s*.27,.15,.26),(s*.30,.55,.5),(s*.30,1.15,.68)],[.05,.065,.075,.095],BR,8); cyl(.075,.02,'glow:#ff8a3a:3',(s*.30,1.16,.683),(80,0,0),n=8)
        box((.05,.5,.12),a,(s*.235,.55,.68),(6,0,0),bevel=.01); tube([(s*.1,.15,.42),(s*.2,.8,.46)],.045,DK,6)
    ball(.1,'glow:#fff0cf:7',(0,-1.1,.7),10,(1,.6,1)); box((.2,.04,.05),'glow:#ff4a2a:4',(0,1.2,.86),bevel=0)
def outpost():
    cyl(.5,.12,DK,(0,0,.06),n=8); 
    for i in range(3): a=math.tau*i/3; tube([(math.cos(a)*.75,math.sin(a)*.75,0),(math.cos(a)*.12,math.sin(a)*.12,1.0)],.035,DK,5)
    tube([(0,0,.1),(0,0,2.0)],.05,JT,8); 
    with at((0,0,2.2),k=1.7): lantern(e=6)
def stump_tree(h=4,seed=0):
    r=random.Random(seed); tube([(0,0,-.3),(.1,0,h*.3),(-.1,.1,h*.62)],[.2,.15,.09],'wood:#5a4030',7)
    for i in range(7):
        a=i*2.4; q=.25+.6*(i%3)/3; ball(h*r.uniform(.19,.27),'grass:#6d7a34' if i%2 else 'grass:#7f8a3a',(math.cos(a)*q*h*.3,math.sin(a)*q*h*.3,h*(.62+.09*(i%4))),7,(1,1,.72),bevel=.0,rows=5,r=(r.uniform(-15,15),r.uniform(-15,15),0))
