
from props import *
import json
SH='shell:#efe7e0';SM='shell:#b9b0bd';SD='shell:#3b3748';AC='shell:#ff6236';GL='glow:#ffb35a:6';GW='glow:#ffe6bd:7';RD='glow:#ff5a36:5'
def cat(P,k):
    """weiche Zwischenschritte (Catmull-Rom) für feine Rümpfe"""
    P=[np.array(p,float) for p in P];Q=[P[0]*2-P[1]]+P+[P[-1]*2-P[-2]];o=[]
    for i in range(1,len(Q)-2):
        for j in range(k):
            t=j/k;a,b,c,d=Q[i-1:i+3];o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return o+[P[-1]]
def hull(S,m,n=28,k=6,e=2.6,p=(0,0,0),r=(0,0,0)):
    """S: (y, z-Mitte, halbe Breite, halbe Höhe). Superellipse als Querschnitt"""
    S=cat(S,k);V=[];F=[]
    for y,z,w,h in S:
        w=max(w,.002);h=max(h,.002)
        for i in range(n):
            a=math.tau*i/n;c,s=math.cos(a),math.sin(a);V.append((math.copysign(abs(c)**(2/e),c)*w,y,z+math.copysign(abs(s)**(2/e),s)*h))
    for j in range(len(S)-1):
        for i in range(n):F.append((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i))
    F+=[tuple(range(n))[::-1],tuple((len(S)-1)*n+i for i in range(n))]
    with at(p,r): return obj(V,F,m,0,True)
def lathe(P,m,n=48,k=1,p=(0,0,0)):
    P=cat(P,k) if k>1 else P;V=[];F=[]
    for r,z in P:V+=[(math.cos(math.tau*i/n)*r,math.sin(math.tau*i/n)*r,z) for i in range(n)]
    for j in range(len(P)-1):
        for i in range(n):F.append((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i))
    with at(p): return obj(V,F,m,0,'open')
def rr(w,d,r,s=8):
    P=[]
    for cx,cy,a0 in((1,1,0),(-1,1,1),(-1,-1,2),(1,-1,3)):
        for i in range(s+1):t=(a0+i/s)*math.pi/2;P.append((cx*(w/2-r)+r*math.cos(t),cy*(d/2-r)+r*math.sin(t),math.cos(t),math.sin(t)))
    return P
def band(P,prof,m,cap=(0,0),tw=0,k=1):
    """Ring entlang Grundriss P, prof: (Versatz, z)"""
    n=len(P);V=[];F=[]
    for o,z in prof:V+=[((x+nx*o)*k,(y+ny*o)*k,z) for x,y,nx,ny in P]
    for j in range(len(prof)-1):
        for i in range(n):F.append((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i))
    if cap[0]:F.append(tuple(range(n))[::-1])
    if cap[1]:F.append(tuple((len(prof)-1)*n+i for i in range(n)))
    with at(r=(0,0,tw)):return obj(V,F,m,0,False)
def wall(P,z0,z1,m,tw=0,k=1,u0=0):
    n=len(P);V=[];F=[];U=[];u=u0
    for i in range(n+1):
        x,y,*_=P[i%n]
        if i:u+=math.hypot(x-P[i-1][0],y-P[i-1][1])*k
        V+=[(x*k,y*k,z0),(x*k,y*k,z1)];U+=[(u,z0),(u,z1)]
    for i in range(n):F.append((2*i,2*i+2,2*i+3,2*i+1))
    me=None
    with at(r=(0,0,tw)):return obj(V,F,m,0,'open',uv=U)
def planter(P,z,o,seed,dens=1.0):
    r=random.Random(seed);n=len(P)
    for i in range(n):
        a,b=P[i-1],P[i];L=math.hypot(a[0]-b[0],a[1]-b[1])
        for _ in range(int(L*dens*2)+ (r.random()<dens)):
            t=r.random();x=a[0]+(b[0]-a[0])*t+b[2]*o;y=a[1]+(b[1]-a[1])*t+b[3]*o;bush(x,y,z,r.uniform(.25,.5),r)
def bush(x,y,z,s,r,m='leaf:#4d6b2c:#9fae4f:0.8:1'):
    V=[];F=[]
    for i in range(22):
        a,b=r.uniform(0,6.3),r.uniform(0,1.4);c=Vector((x+math.cos(a)*math.cos(b)*s*.7,y+math.sin(a)*math.cos(b)*s*.7,z+math.sin(b)*s));u=Vector((r.uniform(-1,1),r.uniform(-1,1),r.uniform(-1,1))).normalized()*s*.26;v=u.cross(Vector((r.uniform(-1,1),r.uniform(-1,1),1))).normalized()*s*.17
        k=len(V);V+=[c-u,c-v*.9,c+u,c+v*.9];F.append((k,k+1,k+2,k+3))
    obj(V,F,m,0,'open')
def block(w,d,fl,seed=0,style=0,lit=.35,glow=1.6,tint='#4b5478',plants=.6,fh=3.6,far=False,shop=True):
    r=random.Random(seed);R=min(w,d)*(.5 if style==3 else r.uniform(.18,.34));P=rr(w,d,R,4 if far else 9);fm=f'facade:{lit}:{glow}:{tint}:3.2';H=fl*fh
    for f in range(fl):
        z=f*fh;tw=f*2.2 if style==1 else 0;k=1-.35*(f/fl)**2 if style==2 else 1
        bal=(not far) and f>0 and (f+seed)%3==0;o=1.5 if bal else .42
        if style in(1,2) or f==0:wall(P,z,z+fh,fm,tw,k)
        elif f==1:wall(P,z,H,fm)
        band(P,[(-.1,z+fh-.42),(o-.12,z+fh-.42),(o,z+fh-.30),(o,z+fh-.08),(o-.10,z+fh),(-.6,z+fh)],SH,(0,f==fl-1 or style in(1,2)),tw,k)
        if not far:
            band(P,[(o-.2,z+fh-.44),(o-.32,z+fh-.44)],'glow:#ffc47a:2.2' if f%2==0 else SM,tw=tw,k=k)
            if bal:
                band(P,[(o-.12,z+fh),(o-.12,z+fh+1.0)],'glass:#cfe0ff:.16',tw=tw,k=k);band(P,[(o-.15,z+fh+1.0),(o-.09,z+fh+1.0),(o-.09,z+fh+1.06),(o-.15,z+fh+1.06)],SM,tw=tw,k=k);band(P,[(.75,z+fh),(.75,z+fh+.35),(1.15,z+fh+.35),(1.15,z+fh)],SM,tw=tw,k=k)
                planter(P,z+fh+.35,.95,seed*31+f,plants)
    if style==0 and not far:
        u=0
        for i in range(len(P)):
            a,b=P[i-1],P[i];L=math.hypot(a[0]-b[0],a[1]-b[1])
            if L<2:continue
            for j in range(int(L/3.2)+1):
                t=(j*3.2)/L;x=a[0]+(b[0]-a[0])*t;y=a[1]+(b[1]-a[1])*t;box((.12,.5,H-fh-.4),SM,(x+b[2]*.12,y+b[3]*.12,fh+(H-fh)/2-.2),(0,0,math.degrees(math.atan2(b[3],b[2]))-90),bevel=.03)
    k=.65 if style==2 else 1;tw=(fl-1)*2.2 if style==1 else 0
    band(P,[(.3,H),(.3,H+.9),(.05,H+.9),(.05,H)],SH,tw=tw,k=k)
    with at((0,0,H),(0,0,tw)):
        box((w*.3*k,d*.3*k,2.2),SM,(w*.12*k,0,1.1),bevel=.15);box((w*.31*k,.1,1.2),'glow:#ffc47a:1.5',(w*.12*k,-d*.15*k,1.2),bevel=0)
        for i in range(3):cyl(.5,.9,SH,(-w*.2*k,(i-1)*1.6*k,.5),n=20,bevel=.08);cyl(.36,.92,SD,(-w*.2*k,(i-1)*1.6*k,.52),n=16)
        tube([(w*.2*k,0,2),(w*.2*k,0,2+w*.4)],.07,SH,8);ball(.14,RD,(w*.2*k,0,2+w*.4),8)
        if not far:
            for i in range(int(6*plants*w/8)):bush(r.uniform(-w*.4,w*.4)*k,-d*.42*k,.3,r.uniform(.5,1.0),r)
    if shop and not far:
        for i in range(-1,2):
            x=i*w*.29;box((w*.2,.5,.16),AC if i%2 else SH,(x,-d/2-.65,3.0),(-6,0,0),bevel=.05);box((w*.2,1.2,.07),SH,(x,-d/2-.8,3.12),(-6,0,0),bevel=.03);box((w*.18,.06,.05),GW,(x,-d/2-.6,2.9),bevel=0)
        for i in(-1,1):box((1.7,.5,.5),SD,(i*w*.33,-d/2-.9,.25),bevel=.08);[bush(i*w*.33+q*.5,-d/2-.9,.45,.45,r) for q in(-1,0,1)]
def lighthouse(on=True,h=42):
    k=h/42;R=lambda t:(1-t)**2.1*3.1+1.75
    with at(k=k):
        lathe([(7.5,0),(7.5,.5),(7.2,.7),(6.3,.75),(6.3,1.3),(6.0,1.5),(5.1,1.55)],SH,64)
        lathe([(6.32,.95),(6.34,1.02),(6.32,1.09)],GL,64)
        for i in range(11):
            a,b=i/11,(i+1)/11;lathe([(R(a)-.12,1.5+a*30),(R(a),1.6+a*30)]+[(R(a+(b-a)*q/5),1.6+(a+(b-a)*q/5)*30) for q in range(1,5)]+[(R(b),1.4+b*30),(R(b)-.12,1.5+b*30)],SH if i not in(4,8) else AC,64);lathe([(R(b)-.1,1.38+b*30),(R(b)-.1,1.62+b*30)],SD,64)
        for s in(0,math.pi):
            P=[]
            for i in range(90):t=i/89;a=t*5.2+s;P.append((math.cos(a)*(R(t)+.03),math.sin(a)*(R(t)+.03),1.8+t*29.4))
            tube(P,.075,GL,6)
        for i in range(9):
            t=.08+i*.1;a=-math.pi/2+t*5.2+.9
            with at((math.cos(a)*R(t),math.sin(a)*R(t),1.6+t*30),(0,0,math.degrees(a)+90)):box((.8,.3,1.5),SD,bevel=.1);box((.6,.36,1.25),'glow:#ffc98a:3',bevel=.08)
        lathe([(1.75,31.3),(2.4,31.6),(4.0,32.3),(4.35,32.6),(4.35,32.9),(4.2,33),(0,33)],SH,64);lathe([(4.37,32.68),(4.40,32.75),(4.37,32.82)],GL,64)
        lathe([(4.2,33),(4.2,34.1)],'glass:#cfe0ff:.18',64);ring(4.2,.05,SM,(0,0,34.1),n=64,k=6)
        lathe([(2.3,33),(2.3,33.5),(2.15,33.6)],SM,48);lathe([(2.15,33.6),(2.15,37.2)],'glass:#ffe2b0:.14',48)
        for i in range(8):a=math.tau*i/8;tube([(math.cos(a)*2.15,math.sin(a)*2.15,33.5),(math.cos(a)*2.15,math.sin(a)*2.15,37.3)],.05,SD,6)
        for i in range(7):q=abs(i-3)/3;ring(1.15*(1-.35*q*q),.09,'glass:#fff0cc:.5:1.5',(0,0,34.2+i*.4),n=40,k=8)
        ball(.75,'glow:#ffc25e:14' if on else SD,(0,0,35.4),24,rows=12,smooth=True)
        lathe([(2.9,37.1),(3.05,37.25),(2.9,37.45),(2.1,38.1),(1.0,38.7),(.25,39.2),(.1,40),(.06,42)],SH,64,4)
        ring(5.4,.16,SH,(0,0,35.4),(8,0,0),96,12);ring(5.27,.06,'glow:#ffd07a:9',(0,0,35.4),(8,0,0),96,8)
        for a in(0,120,240):
            with at(r=(0,0,a)):tube([(2.9,0,37.2),(4.2,0,36.6),(5.3,0,35.45)],.07,SH,8)
def path(P,k=8):return [Vector(p) for p in cat(P,k)]
def tubew(P,R=5.6,inside=False,pil=None,step=1):
    """Highway-Röhre entlang P"""
    n=len(P);fr=[]
    for i,p in enumerate(P):
        d=(P[min(i+1,n-1)]-P[max(i-1,0)]).normalized();s=d.cross(Vector((0,0,1))).normalized();fr.append((p,d,s,s.cross(d)))
    def sweep(prof,m,sm='open',a=0,b=None,close=False):
        V=[];F=[];k=len(prof);b=b or n
        for i in range(a,b):p,d,s,u=fr[i];V+=[p+s*x+u*z for x,z in prof]
        for i in range(b-a-1):
            for j in range(k if close else k-1):F.append((i*k+j,i*k+(j+1)%k,(i+1)*k+(j+1)%k,(i+1)*k+j))
        return obj(V,F,m,0,sm)
    A=lambda r,a0=-12,a1=192,q=36:[(math.cos(math.radians(a0+(a1-a0)*i/q))*r,math.sin(math.radians(a0+(a1-a0)*i/q))*r*.92+.9) for i in range(q+1)]
    W=R*.985
    sweep([(-W,-.02),(W,-.02)][::1],'deck:#5d5768')
    sweep([(-W-.5,.3),(-W-.7,-.5),(-W*.55,-1.5),(W*.55,-1.5),(W+.7,-.5),(W+.5,.3)],SH,False)
    for s in(-1,1):
        sweep([(s*(W-.05),0),(s*(W-.05),.75),(s*(W-.3),.95),(s*(W-.55),.5),(s*(W-.75),0)][::s],SH,False);sweep([(s*(W-.50),.50),(s*(W-.57),.42)][::s],'glow:#ffc26a:5');sweep([(s*(W+.71),-.35),(s*(W+.71),-.5)][::-s],'glow:#ffb35a:5')
    sweep([(-.42,0),(-.3,.55),(.3,.55),(.42,0)][::-1],SH,False);sweep([(-.06,.56),(.06,.56)][::-1],'glow:#ffc26a:5')
    for s in(-1,1):
        for i in range(0,n-1,2):sweep([(s*W*.52-.08,.0),(s*W*.52+.08,.0)][::1],'glow:#ffe9c8:1.3',a=i,b=i+2) if i%4==0 else None
    sweep(A(R*1.0),'glass:#cfe0ff:.07')
    for i in range(0,n,step):
        p,d,s,u=fr[i];big=(i//step)%2==0;w=.42 if big else .14;t=.34 if big else .16;pr=A(R)
        V=[];F=[];q=len(pr);sec=[(0,-w),(-t*.6,-w*.7),(-t,-w*.25),(-t,w*.25),(-t*.6,w*.7),(0,w),(t,w*.8),(t,-w*.8)]
        for x,z in pr:
            l=math.hypot(x,z-.9);nx,nz=x/l,(z-.9)/l
            V+=[p+d*b+s*(x+nx*a)+u*(z+nz*a) for a,b in sec]
        for j in range(q-1):
            for c in range(8):F.append((j*8+c,j*8+(c+1)%8,(j+1)*8+(c+1)%8,(j+1)*8+c))
        obj(V,F,SH,0,True)
        if big:tube([p+d*0+s*(x*(1-(t+.02)/R))+u*((z-.9)*(1-(t+.02)/R)+.9) for x,z in pr[2:-2]],.05,'glow:#ffc98a:5',5)
    if pil:
        for i in range(step*2,n,step*pil):
            p,d,s,u=fr[i];z=p.z
            with at((p.x,p.y,0),(0,0,math.degrees(math.atan2(d.y,d.x)))):
                V=[];F=[]
                lathe([(2.6,0),(2.2,.6),(1.2,z*.35),(1.05,z*.7),(1.5,z-3.2),(3.6,z-1.5)],SH,40,5)
def gate(on=True,w=8.6,h=8.2):
    c='glow:#ffc25e:9' if on else 'glow:#ff5232:6';N=48;P=[(math.cos(math.pi*i/N)*w,0,(math.sin(math.pi*i/N)**.8)*h) for i in range(N+1)]
    for i in range(8):
        a=[Vector(p) for p in P[i*6:i*6+7]];tube([a[0].lerp(a[1],.12)]+a[1:-1]+[a[-1].lerp(a[-2],.12)],[.40]+[.48]*5+[.40],SH if i not in(3,4) else AC,14)
    tube([(x*1.0,0,z) for x,_,z in P],.36,SD,12);tube([(x*.945,-.12,z*.945) for x,_,z in P],.09,c,8);tube([(x*.945,.12,z*.945) for x,_,z in P],.09,c,8)
    for s in(-1,1):
        loft([(0,1.15,1.35),(.5,1.1,1.3),(1.6,.7,.8),(1.9,.6,.7)],SH,32,(s*w,0,0),bevel=.05,smooth=True);box((.1,1.0,.5),c,(s*(w-1.05),0,.8),bevel=.02)
    with at((0,0,h+.75)):ring(.8,.08,SH,(0,0,.6),(90,0,0),40,10);ball(.42,c,(0,0,.6),16,rows=9,smooth=True)
def lamp2(h=6.2,L=2.0,e=9):
    lathe([(.32,0),(.30,.12),(.16,.3),(.12,.9)],SH,24);P=path([(0,0,.3),(0,0,h*.7),(0,-L*.18,h*.93),(0,-L*.6,h),(0,-L,h-.02)],8);tube(P,[.1-.05*i/(len(P)-1) for i in range(len(P))],SH,12)
    hull([(-L-.25,h,.02,.02),(-L-.1,h,.15,.06),(-L*.5,h+.02,.17,.07),(-L*.35,h+.02,.04,.03)],SH,16,4);box((.2,L*.5,.03),f'glow:#ffd9a0:{e}',(0,-L*.78,h-.065),bevel=0);ring(.115,.02,GL,(0,0,1.0),n=20,k=6)
def wheel2(y,r,w):
    with at((0,y,r),(0,90,0)):
        ring(r-w*.42,w*.42,RB,n=56,k=14);ring(r-w*.86,w*.13,'steel:#8a8794',n=56,k=8);ring(r-w*1.02,w*.05,'glow:#ffb040:7',(0,0,w*.12),n=56,k=6);ring(r-w*1.02,w*.05,'glow:#ffb040:7',(0,0,-w*.12),n=56,k=6)
        for i in range(44):
            with at(r=(0,0,i*360/44)):box((.022,.02,w*.62),RB,(r-.004,0,0),(0,0,24),bevel=0)
        for i in range(5):
            with at(r=(0,0,i*72)):box((r*.6,.05,.05),SM,(r*.38,0,0),bevel=.015)
        cyl(r*.2,w*.9,SD,n=24)
def bike2(c='#efe7e0',a='#ff6236'):
    S='shell:'+c;A='shell:'+a
    wheel2(-.98,.42,.22);wheel2(.86,.47,.34)
    hull([(-1.28,.80,.02,.02),(-1.12,.86,.10,.07),(-.8,.93,.19,.13),(-.4,.92,.25,.19),(0,.84,.22,.16),(.35,.78,.17,.09),(.6,.8,.15,.07)],S,32)
    hull([(.25,.80,.13,.05),(.6,.86,.17,.08),(1.0,.98,.13,.06),(1.38,1.12,.04,.02)],S,28);hull([(-.05,.93,.12,.05),(.3,.9,.16,.06),(.7,.96,.14,.04),(.95,1.02,.05,.02)],'leather:#2a2530',24)
    hull([(-.62,.55,.05,.06),(-.4,.52,.17,.18),(0,.48,.2,.21),(.35,.5,.15,.16),(.5,.52,.04,.06)],SD,24);ball(.12,'glow:#ffb040:8',(0,-.02,.5),20,(1.75,1,1),rows=10,smooth=True)
    for s in(-1,1):
        ring(.15,.025,SM,(s*.2,-.02,.5),(0,90,0),32,8);hull([(-.75,.84,.012,.012),(-.45,.86,.02,.03),(.0,.78,.02,.035),(.3,.72,.012,.012)],A,12,p=(s*.235,0,0))
        tube([(s*.15,-.98,.42),(s*.16,-.86,.68),(s*.13,-.74,.92)],.036,SM,10);tube([(s*.16,.86,.47),(s*.17,.45,.5),(s*.12,.15,.52)],[.055,.06,.05],SM,10);tube([(s*.08,-.72,.98),(s*.24,-.66,1.07),(s*.40,-.55,1.05)],.024,SD,10);tube([(s*.29,-.62,1.066),(s*.43,-.535,1.045)],.034,RB,10)
        hull([(.5,.62,.02,.02),(.7,.66,.06,.055),(1.05,.74,.07,.06),(1.22,.78,.055,.05)],SM,16,p=(s*.2,0,0));cyl(.045,.03,'glow:#ff8a3a:9',(s*.2,1.215,.78),(80,0,0),n=16)
        tube([(s*.1,1.0,.985),(s*.07,1.3,1.09)],.012,'glow:#ff4028:9',6)
    hull([(-.72,.30,.02,.02),(-.5,.33,.12,.02),(.3,.3,.13,.02),(.5,.33,.02,.02)],S,16)
    for y,r,z in((-.98,.45,.42),(.86,.50,.47)):
        V=[];F=[];n=18;w=.13 if y<0 else .19
        for i in range(n+1):
            t=math.radians((-10 if y<0 else 20)+(120 if y<0 else 110)*i/n)
            for x,q in((-w,.0),(-w*.8,.03),(0,.045),(w*.8,.03),(w,.0),(w*.8,.015),(0,.028),(-w*.8,.015)):V.append((x,y-math.cos(t)*(r+q)*(1 if y<0 else -1),z+math.sin(t)*(r+q)))
        for i in range(n):
            for j in range(8):F.append((i*8+j,i*8+(j+1)%8,(i+1)*8+(j+1)%8,(i+1)*8+j))
        obj(V,F,S,0,True)
    hull([(-1.24,.8,.09,.012),(-1.1,.82,.13,.014)],'glow:#fff0d0:12',12)
def board2(c='#efe7e0',a='#ff6236'):
    S='shell:'+c;A='shell:'+a
    hull([(-.92,.12,.01,.01),(-.82,.09,.11,.018),(-.55,.045,.175,.03),(0,.035,.19,.035),(.5,.045,.175,.03),(.78,.075,.12,.02),(.88,.1,.02,.012)],S,36,8,3)
    hull([(-.5,-.005,.02,.01),(-.35,-.012,.11,.025),(.35,-.012,.11,.025),(.5,-.005,.02,.01)],SD,24);box((.13,.62,.012),'glow:#ffb040:7',(0,0,-.037),bevel=0)
    for y in(-.36,.36):hull([(y-.11,.069,.02,.004),(y-.08,.071,.12,.006),(y+.08,.071,.12,.006),(y+.11,.069,.02,.004)],'rubber:#26232c',16)
    for s in(-1,1):tube([(s*.10,-.72,.083),(s*.155,-.4,.069),(s*.165,0,.064),(s*.155,.4,.069),(s*.1,.7,.083)],.007,'glow:#ffb040:6',6);hull([(.3,.03,.01,.01),(.42,.03,.04,.03),(.62,.04,.045,.035),(.72,.05,.034,.028)],A,14,p=(s*.17,0,0));cyl(.022,.02,'glow:#ffd07a:12',(s*.17,.725,.05),(90,0,0),n=14)
def wing(R0,R1,m):
    """R0/R1: (x, y vorn, y hinten, z, Dicke)"""
    V=[];F=[];k=16;S=[[a+(b-a)*t/6 for a,b in zip(R0,R1)] for t in range(7)]
    for x,y0,y1,z,t in S:
        for i in range(k):
            a=math.tau*i/k;q=.5-.5*math.cos(a);V.append((x,y0+(y1-y0)*q,z+math.sin(a)*t*(1-q*.6)))
    for j in range(6):
        for i in range(k):F.append((j*k+i,j*k+(i+1)%k,(j+1)*k+(i+1)%k,(j+1)*k+i))
    F+=[tuple(range(k)),tuple(6*k+i for i in range(k))[::-1]];obj(V,F,m,0,True)
def jet2(c='#efe7e0',a='#ff6236'):
    S='shell:'+c;A='shell:'+a
    hull([(-2.5,.0,.01,.01),(-2.1,.02,.09,.05),(-1.3,.05,.24,.13),(-.5,.08,.34,.19),(.4,.08,.34,.18),(1.1,.09,.25,.17),(1.5,.1,.19,.15)],S,36);hull([(-1.5,.17,.02,.02),(-1.2,.2,.13,.07),(-.8,.26,.17,.07),(-.5,.28,.1,.03)],'glass:#26283c:.92',24)
    for s in(-1,1):
        wing((s*.25,-.9,1.15,.05,.075),(s*1.1,-.05,1.2,.05,.05),S);wing((s*1.12,-.02,1.2,.05,.05),(s*2.5,1.0,1.5,.16,.018),S);wing((s*2.5,1.0,1.5,.16,.018),(s*2.74,1.2,1.58,.34,.008),A);wing((s*.2,.75,1.5,.2,.04),(s*.62,1.45,1.9,.85,.012),A)
        tube([(s*1.1,1.21,.05),(s*2.45,1.505,.155)],.014,'glow:#ffb040:8',6);tube([(s*.3,-.7,.13),(s*.5,.2,.115),(s*.6,1.0,.09)],.012,'glow:#ffb040:6',6)
        hull([(-.5,0,.02,.02),(-.35,-.03,.13,.09),(.6,-.03,.15,.1),(1.3,.0,.11,.09)],SD,20,p=(s*.42,0,0));cyl(.09,.03,'glow:#ffd07a:14',(s*.42,1.3,0),(90,0,0),n=20)
    cyl(.17,.12,SD,(0,1.54,.1),(90,0,0),n=32);cyl(.13,.02,'glow:#ffd9a0:16',(0,1.61,.1),(90,0,0),n=32)
def drock(s,m,p,seed=0,k=(1,1,.75),sub=5,amp=.42):
    """Fels mit echtem Displacement"""
    import bmesh
    b=bmesh.new();bmesh.ops.create_icosphere(b,subdivisions=sub,radius=1);V=[]
    o=Vector((seed*7.3,seed*3.1,0))
    for v in b.verts:
        q=v.co;d=1+amp*noise.fractal(q*1.1+o,1,2,4)+amp*.55*(abs(noise.noise(q*2.3+o))-.3)-amp*.35*noise.voronoi(q*1.8+o)[0][0];z=q*d;V.append((z.x*s*k[0],z.y*s*k[1],max(z.z,-.35)*s*k[2]))
    F=[tuple(v.index for v in f.verts) for f in b.faces];b.free()
    with at(p):return obj(V,F,m,0,'open')
def tree(seed,h=8,c=('#5f7d33','#b3b44e'),n=2600):
    r=random.Random(seed);C=[]
    tube([(0,0,-.3),(.08,.03,h*.2),(-.05,.05,h*.42),(.05,0,h*.6)],[h*.032,h*.025,h*.02,h*.012],'wood:#5b463c',12)
    for i in range(9):
        a=i*2.4+r.random();l=h*r.uniform(.14,.3);z=h*r.uniform(.55,.88);e=Vector((math.cos(a)*l,math.sin(a)*l,z));tube([(0,0,h*r.uniform(.3,.5)),e*.55+Vector((0,0,h*.2)),e],[h*.013,h*.008,h*.003],'wood:#5b463c',7);C.append((e,h*r.uniform(.13,.19)))
    C.append((Vector((0,0,h*.9)),h*.17));V=[];F=[]
    for i in range(n):
        e,q=r.choice(C);d=Vector((r.gauss(0,1),r.gauss(0,1),r.gauss(0,1))).normalized();c_=e+Vector((d.x,d.y,d.z*.72))*q*(r.random()**.35);u=(d.cross(Vector((r.uniform(-1,1),r.uniform(-1,1),r.uniform(-1,1)))).normalized());w=(d*.55+Vector((r.uniform(-1,1),r.uniform(-1,1),r.uniform(-1,1)))*.6).cross(u).normalized();L=h*r.uniform(.014,.023);k=len(V)
        V+=[c_-u*L,c_-w*L*.55,c_+u*L,c_+w*L*.55];F.append((k,k+1,k+2,k+3))
    obj(V,F,f'leaf:{c[0]}:{c[1]}:{h*.7}:1',0,'open')
def tuft(seed,c=('#4f6b2b','#b9b765'),h=.55,n=26,sp=.32):
    r=random.Random(seed);V=[];F=[]
    for i in range(n):
        a=r.uniform(0,6.3);q=sp*r.random()**.5;x,y=math.cos(a)*q,math.sin(a)*q;b=r.uniform(0,6.3);l=h*r.uniform(.45,1.1);dx,dy=math.cos(b),math.sin(b);w=.011;le=l*r.uniform(.15,.55);k=len(V)
        for t,ww in((0,1),(.5,.8),(.8,.5)):
            X=x+dx*le*t*t;Y=y+dy*le*t*t;V+=[(X-dy*w*ww,Y+dx*w*ww,l*t),(X+dy*w*ww,Y-dx*w*ww,l*t)]
        V.append((x+dx*le,y+dy*le,l*.98));F+=[(k,k+1,k+3,k+2),(k+2,k+3,k+5,k+4),(k+4,k+5,k+6)]
        if i%13==0:
            k=len(V);c_=(x+dx*le,y+dy*le,l);V+=[(c_[0]-.025,c_[1],c_[2]),(c_[0],c_[1]-.025,c_[2]+.02),(c_[0]+.025,c_[1],c_[2]),(c_[0],c_[1]+.025,c_[2]+.02)];F.append((k,k+1,k+2,k+3))
    obj(V,F,f'leaf:{c[0]}:{c[1]}:0:{h}',0,'open')
def runner(c='#ece4dc',a='#ff6236',face='1d',hat=None,pose='lässig',k=1.12,**kw):
    with at(k=k):
        robot(c,a,face,hat,'laeufer',pose,**kw)
def backcore(z,y,lean=0,k=1.0):
    with at((0,y,z),(lean,0,180),k):sun_core(.06)
def one(n,f):reset();f();return save(n)
