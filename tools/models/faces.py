"""Gemalte Gesichter in einem Bild: python tools/models/faces.py"""
from PIL import Image,ImageDraw,ImageFilter
import random,math
S=640
IDS=['1d','2d','3l','4l','5d','6d','7d','8l','9d','10l','11d','12l','13d','14l','15d','16l','17d','18l','19d','20d']; ATLAS=Image.new('RGBA',(1600,1024),(0,0,0,0))  # 5 mal 4, d = dunkles, l = helles Schild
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
    im.putalpha(ImageChops.multiply(a,n).filter(ImageFilter.GaussianBlur(.7))); ATLAS.paste(im.resize((320,256)),((IDS.index(name)%5)*320,(IDS.index(name)//5)*256))
W=(246,241,230,255);K=(30,30,36,255);O=(240,110,44,255);R=(214,54,48,255);T=(60,190,190,255);Y=(247,196,60,255);P=(232,90,140,255)
face('1d',lambda d,r:(brush(d,arc(200,235,62,55,185,355),30,W,r),brush(d,arc(440,235,62,55,185,355),30,W,r),brush(d,arc(320,290,90,60,25,155),24,W,r)),1)
face('2d',lambda d,r:(d.ellipse([150,130,260,270],fill=W),d.ellipse([380,130,490,270],fill=W),brush(d,[(250,350),(390,350)],22,W,r),brush(d,[(140,95),(260,125)],20,O,r),brush(d,[(380,125),(500,95)],20,O,r)),2)
face('3l',lambda d,r:(d.ellipse([165,140,245,260],fill=K),d.ellipse([395,140,475,260],fill=K),d.ellipse([185,160,212,192],fill=W),d.ellipse([415,160,442,192],fill=W),brush(d,arc(320,300,55,38,10,170),18,K,r),d.ellipse([85,275,155,325],fill=P),d.ellipse([485,275,555,325],fill=P)),3)
face('4l',lambda d,r:(brush(d,[(130,150),(270,260)],28,K,r),brush(d,[(270,150),(130,260)],28,K,r),d.ellipse([380,130,500,270],fill=K),brush(d,arc(320,310,110,70,20,160),22,R,r),brush(d,[(230,345),(410,345)],10,R,r)),4,(R,[(250,360,50),(385,360,75)]))
face('5d',lambda d,r:(brush(d,[(120,200),(270,200)],38,T,r),brush(d,[(370,200),(520,200)],38,T,r),brush(d,[(230,340),(270,320),(310,345),(350,320),(410,345)],18,T,r)),5)
face('6d',lambda d,r:(brush(d,arc(320,215,95,95,0,360,60),30,Y,r),d.ellipse([285,180,355,250],fill=Y),*[brush(d,[(320+130*math.cos(a),215+125*math.sin(a)),(320+175*math.cos(a),215+165*math.sin(a))],20,Y,r) for a in [i*math.pi/4 for i in range(8)]]),6)
def eyes(d,c,x=205,y=200,rx=42,ry=60):
    for s in (-1,1): d.ellipse([320+s*(320-x)-rx,y-ry,320+s*(320-x)+rx,y+ry],fill=c)
G=(120,205,110,255);B=(90,150,240,255);V=(170,120,235,255)
# 6 Summermead: Sonnenblumenaugen
face('7d',lambda d,r:([brush(d,[(x+34*math.cos(a),200+34*math.sin(a)),(x+66*math.cos(a),200+66*math.sin(a))],20,Y,r) for x in(200,440) for a in [i*math.pi/4 for i in range(8)]],brush(d,arc(320,300,70,40,20,160),20,Y,r)),7)
# 7 Cranestead: Fliegerbrille
face('8l',lambda d,r:(brush(d,arc(205,205,80,72,0,360,50),24,K,r),brush(d,arc(435,205,80,72,0,360,50),24,K,r),brush(d,[(285,200),(355,200)],20,K,r),brush(d,[(170,235),(230,170)],14,B,r),brush(d,[(400,235),(460,170)],14,B,r),brush(d,arc(320,330,60,30,15,165),18,K,r)),8)
# 8 Silverfield: schmale Augen gegen den Sand
face('9d',lambda d,r:(brush(d,[(130,215),(265,190)],26,O,r),brush(d,[(375,190),(510,215)],26,O,r),[brush(d,[(180+i*70,320+(i%2)*26),(250+i*70,320+((i+1)%2)*26)],16,Y,r) for i in range(4)]),9)
# 9 Farview: Schnurrbart
face('10l',lambda d,r:(eyes(d,K,ry=48,y=180),brush(d,arc(250,290,75,50,190,350),32,K,r),brush(d,arc(390,290,75,50,190,350),32,K,r),brush(d,[(175,290),(130,250)],16,K,r),brush(d,[(465,290),(510,250)],16,K,r)),10)
# 10 Wellsdale: Wassertropfen
face('11d',lambda d,r:(eyes(d,B),[d.polygon([(x,255),(x-24,320),(x+24,320)],fill=B) or d.ellipse([x-26,300,x+26,352],fill=B) for x in(130,)],brush(d,arc(330,340,60,45,200,340),20,B,r)),11)
# 11 Eastermill: Zahnraeder
face('12l',lambda d,r:([brush(d,arc(x,200,48,48,0,360,40),20,O,r) or [brush(d,[(x+55*math.cos(a),200+55*math.sin(a)),(x+74*math.cos(a),200+74*math.sin(a))],16,O,r) for a in [i*math.pi/3 for i in range(6)]] for x in(200,440)],brush(d,[(240,340),(400,340)],20,K,r),[brush(d,[(x,322),(x,358)],8,K,r) for x in(280,320,360)]),12)
# 12 Falconreed: Falke
face('13d',lambda d,r:(brush(d,[(130,140),(275,205)],30,W,r),brush(d,[(510,140),(365,205)],30,W,r),d.ellipse([195,195,255,255],fill=Y),d.ellipse([385,195,445,255],fill=Y),d.polygon([(320,250),(270,320),(320,400),(370,320)],fill=O)),13)
# 13 Honeyham: Biene
face('14l',lambda d,r:(eyes(d,K),d.ellipse([190,155,215,185],fill=W),d.ellipse([420,155,445,185],fill=W),brush(d,arc(320,280,90,65,15,165),20,K,r),[d.polygon([(x+30*math.cos(a),300+30*math.sin(a)) for a in [i*math.pi/3 for i in range(6)]],fill=Y) for x in(110,530)]),14)
# 14 Birchrest: Bär
face('15d',lambda d,r:(eyes(d,W,x=215,rx=26,ry=30,y=180),d.ellipse([275,235,365,300],fill=W),brush(d,[(320,300),(320,340)],14,W,r),brush(d,arc(280,335,40,30,10,170),14,W,r),brush(d,arc(360,335,40,30,10,170),14,W,r)),15)
# 15 Mistwalk: Gespenst
face('16l',lambda d,r:(eyes(d,V,rx=48,ry=74),d.ellipse([285,290,355,390],fill=V)),16)
# 16 Pebbleport: Seebär mit Augenklappe
face('17d',lambda d,r:(brush(d,[(90,110),(550,150)],16,R,r),d.ellipse([130,135,270,265],fill=R),d.ellipse([400,150,480,260],fill=W),brush(d,[(220,330),(420,345)],20,W,r),brush(d,[(400,325),(440,370)],12,W,r)),17)
# 17 Starmeadow: Sternaugen
def star(d,x,y,q,c): d.polygon([(x+(q if i%2==0 else q*.42)*math.sin(i*math.pi/5),y-(q if i%2==0 else q*.42)*math.cos(i*math.pi/5)) for i in range(10)],fill=c)
face('18l',lambda d,r:(star(d,200,205,85,V),star(d,440,205,85,V),brush(d,arc(320,300,70,55,15,165),22,K,r)),18)
# Meisterprüfung und vollständiges Logbuch
face('19d',lambda d,r:(brush(d,arc(200,215,70,50,200,340),20,Y,r),brush(d,arc(440,215,70,50,200,340),20,Y,r),star(d,320,110,48,Y),brush(d,arc(320,290,70,40,25,155),18,Y,r)),19)
face('20d',lambda d,r:(brush(d,[(140,150),(140,260)],28,T,r),brush(d,[(140,150),(260,150)],28,T,r),brush(d,[(500,150),(500,260)],28,T,r),brush(d,[(500,150),(380,150)],28,T,r),brush(d,[(210,340),(430,340)],20,T,r)),20)
import os; ATLAS.save(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/models/faces.png'))
