"""Gemalte Gesichter in einem Bild: python tools/models/faces.py"""
from PIL import Image,ImageDraw,ImageFilter
import random,math
S=640
IDS=['1d','2d','3l','4l','5d','6d']; ATLAS=Image.new('RGBA',(960,512),(0,0,0,0))
def brush(d,P,w,c,rnd):
    for i in range(len(P)-1):
        a,b=P[i],P[i+1]; n=max(2,int(math.dist(a,b)/3))
        for k in range(n):
            t=k/n; x=a[0]+(b[0]-a[0])*t+rnd.uniform(-1.5,1.5); y=a[1]+(b[1]-a[1])*t+rnd.uniform(-1.5,1.5); r=w*(.5+.05*math.sin(k*.4+i)); d.ellipse([x-r,y-r,x+r,y+r],fill=c)
def arc(cx,cy,rx,ry,a0,a1,n=24): return [(cx+rx*math.cos(math.radians(a0+(a1-a0)*i/n)),cy+ry*math.sin(math.radians(a0+(a1-a0)*i/n))) for i in range(n+1)]
def face(name,draw,seed=1,drip=None):
    im=Image.new('RGBA',(S,int(S*.8)),(0,0,0,0)); d=ImageDraw.Draw(im); r=random.Random(seed); draw(d,r)
    if drip:
        for x,y,l in drip[1]: brush(d,[(x,y),(x+2,y+l)],9,drip[0],r); d.ellipse([x-6,y+l-6,x+10,y+l+10],fill=drip[0])
    # trockene Pinselspuren
    a=im.getchannel('A'); n=Image.effect_noise((S//3,int(S*.8)//14),90).resize(im.size).point(lambda v:255 if v>58 else 150); 
    from PIL import ImageChops
    im.putalpha(ImageChops.multiply(a,n).filter(ImageFilter.GaussianBlur(.7))); ATLAS.paste(im.resize((320,256)),((IDS.index(name)%3)*320,(IDS.index(name)//3)*256))
W=(246,241,230,255);K=(30,30,36,255);O=(240,110,44,255);R=(214,54,48,255);T=(60,190,190,255);Y=(247,196,60,255);P=(232,90,140,255)
face('1d',lambda d,r:(brush(d,arc(200,235,62,55,185,355),30,W,r),brush(d,arc(440,235,62,55,185,355),30,W,r),brush(d,arc(320,290,90,60,25,155),24,W,r)),1)
face('2d',lambda d,r:(d.ellipse([150,130,260,270],fill=W),d.ellipse([380,130,490,270],fill=W),brush(d,[(250,350),(390,350)],22,W,r),brush(d,[(140,95),(260,125)],20,O,r),brush(d,[(380,125),(500,95)],20,O,r)),2)
face('3l',lambda d,r:(d.ellipse([165,140,245,260],fill=K),d.ellipse([395,140,475,260],fill=K),d.ellipse([185,160,212,192],fill=W),d.ellipse([415,160,442,192],fill=W),brush(d,arc(320,300,55,38,10,170),18,K,r),d.ellipse([85,275,155,325],fill=P),d.ellipse([485,275,555,325],fill=P)),3)
face('4l',lambda d,r:(brush(d,[(130,150),(270,260)],28,K,r),brush(d,[(270,150),(130,260)],28,K,r),d.ellipse([380,130,500,270],fill=K),brush(d,arc(320,310,110,70,20,160),22,R,r),brush(d,[(230,345),(410,345)],10,R,r)),4,(R,[(250,360,50),(385,360,75)]))
face('5d',lambda d,r:(brush(d,[(120,200),(270,200)],38,T,r),brush(d,[(370,200),(520,200)],38,T,r),brush(d,[(230,340),(270,320),(310,345),(350,320),(410,345)],18,T,r)),5)
face('6d',lambda d,r:(brush(d,arc(320,215,95,95,0,360,60),30,Y,r),d.ellipse([285,180,355,250],fill=Y),*[brush(d,[(320+130*math.cos(a),215+125*math.sin(a)),(320+175*math.cos(a),215+165*math.sin(a))],20,Y,r) for a in [i*math.pi/4 for i in range(8)]]),6)
import os; ATLAS.save(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/models/faces.png'))
